// The middle island: the day and the time ("Mon 21 · 14:05"), and while
// something plays its title in rose. It springs open into the new track, a
// notification card, or the volume / brightness OSD, then settles back.
// What shows when is pod-queue.js; this file only feeds it events and draws
// its views.
//
// It is the session's notification server (the niri bar's never runs in
// mango). The media keys stay plain wpctl / brightnessctl binds; the pod
// watches the values themselves. Hidden under a fullscreen window, except
// for a critical notification.
//
// While Focus or a game is calm (Focus.qml `calm`), or a fullscreen window
// hides the pod, only critical notices show: the rest are kept, silent, and
// summed up in one notice when that ends (focus.js).
//
// Two timers at most: the clock's, once a second while shown, and one
// wake-up for the end of whatever view is up (none on the clock).
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import "." as M
import "pod-queue.js" as Q
import "focus.js" as F
import "pod-levels.js" as L

PanelWindow {
    id: root

    readonly property int pad: 14
    readonly property int cardWidth: 360

    // The queue's state; `view` is what shows.
    property var queue: Q.initial()
    readonly property string view: queue.view
    readonly property var item: queue.item
    // The last notice and OSD shown, so their content stays while it fades.
    property var lastNotice: ({})
    property var lastOsd: ({ glyph: "", value: 0 })
    onItemChanged: {
        if (view === "notify")
            lastNotice = item;
        else if (view === "osd")
            lastOsd = item;
    }
    readonly property bool critical: view === "notify" && (item?.critical ?? false)
    // The card's voice: rose for critical, lichen otherwise.
    readonly property color accent: (lastNotice.critical ?? false) ? M.Palette.rose : M.Palette.lichen

    visible: !M.Mango.fullscreen || critical
    anchors.top: true
    margins.top: M.Palette.gap
    // The window is the pod's size (centred, as nothing anchors it sideways),
    // so mango's layer shadow follows the pod as it springs.
    implicitWidth: Math.ceil(pod.width)
    implicitHeight: Math.ceil(pod.height)
    exclusionMode: ExclusionMode.Ignore
    // Overlay, so a critical notice shows over a fullscreen window.
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mango-pod"
    color: "transparent"

    function push(type, payload) {
        const prev = queue;
        queue = Q.next(queue, { type: type, payload: payload }, Date.now());
        // A notice that has had its turn leaves the server too.
        if (prev.view === "notify" && !prev.item.life.closed && !Q.holds(queue, prev.item.id))
            prev.item.notification.expire();
        if (queue.until === Infinity) {
            expiry.stop();
        } else {
            expiry.interval = Math.max(1, queue.until - Date.now());
            expiry.restart();
        }
    }

    // One wake-up when the shown view runs out; nothing ticks in between.
    Timer {
        id: expiry
        onTriggered: root.push("tick")
    }

    // Notifications

    M.Sound {
        id: sound
    }

    NotificationServer {
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => {
            const critical = n.urgency === NotificationUrgency.Critical;
            // Held: copied, then let go (untracked) without a notice or sound.
            if (F.route(root.quiet, critical ? "critical" : "normal") === "hold") {
                root.heldWhy = M.Focus.why || "fullscreen";
                root.held = F.hold(root.held, {
                    app: n.appName || "unknown",
                    icon: n.appIcon,
                    summary: n.summary,
                    body: n.body,
                    time: Date.now()
                });
                return;
            }
            n.tracked = true;
            sound.play(critical ? "critical" : "notify");
            const id = n.id;
            const life = { closed: false };
            // Sent again on a replacement (replaces_id), which updates the
            // same object in place.
            const send = () => {
                if (!life.closed)
                    root.push("notify", root.entryFor(n, life));
            };
            n.closed.connect(() => {
                life.closed = true;
                root.push("dismiss", { id: id });
            });
            n.summaryChanged.connect(() => Qt.callLater(send));
            n.bodyChanged.connect(() => Qt.callLater(send));
            n.imageChanged.connect(() => Qt.callLater(send));
            n.appIconChanged.connect(() => Qt.callLater(send));
            send();
        }
    }

    // Calm or fullscreen: what it held, given as one notice when both end.
    // It stands in for a notification (nothing to expire, no actions).
    readonly property bool quiet: M.Focus.calm || M.Mango.fullscreen
    property var held: []
    property string heldWhy: ""
    property int summaries: 0
    onQuietChanged: {
        if (quiet || held.length === 0)
            return;
        const s = F.summary(held, heldWhy);
        held = [];
        const stub = { actions: [], expire() {}, dismiss() {} };
        summaries++;
        push("notify", {
            id: "focus-" + summaries,
            critical: false,
            summary: s.title,
            body: F.line(s),
            icon: "",
            notification: stub,
            life: { closed: false }
        });
    }

    // The text is copied, so the card can still fade it out after the
    // notification object is gone.
    function entryFor(n, life) {
        return {
            id: n.id,
            critical: n.urgency === NotificationUrgency.Critical,
            summary: n.summary,
            body: n.body,
            icon: iconSource(n.image) || iconSource(n.appIcon),
            notification: n,
            life: life
        };
    }

    // An image or icon hint is a path, a URL, or a theme icon name (which
    // the server may already have made "image://icon/<name>"). A name the
    // theme lacks gives "", so no broken-image square shows.
    function iconSource(s) {
        if (!s)
            return "";
        if (s.startsWith("image://icon/"))
            return Quickshell.iconPath(s.slice(13), true);
        if (s.startsWith("/"))
            return "file://" + s;
        return s.includes(":") ? s : Quickshell.iconPath(s, true);
    }

    // A click on a card runs its default action and dismisses it.
    function activate() {
        const entry = item;
        if (!entry || entry.life.closed)
            return;
        const action = entry.notification.actions.find(a => a.identifier === "default");
        if (action)
            action.invoke();
        entry.notification.dismiss();
        push("dismiss", { id: entry.id });
    }

    // A right-click dismisses a card without running its action, so a held
    // critical notice over a fullscreen game can be waved away.
    function dismissCard() {
        const entry = item;
        if (!entry || entry.life.closed)
            return;
        entry.notification.dismiss();
        push("dismiss", { id: entry.id });
    }

    // Music: whichever player is playing, else the first one. A new track
    // (or playback starting) opens the music view.

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: playing ? (player.trackTitle ?? "") : ""
    readonly property string artist: playing ? (player.trackArtist ?? "") : ""
    readonly property string track: playing ? [title, artist].join("\n") : ""
    onTrackChanged: if (track.length > 0) push("music", {})

    // Volume and brightness. The first value read is only remembered.

    readonly property var sink: Pipewire.defaultAudioSink
    property real lastVolume: -1
    property int lastMuted: -1
    property var brightness: L.initial()

    PwObjectTracker {
        objects: [root.sink]
    }

    // Not while fullscreen: it would only push a critical notice aside.
    function osd(glyph, value) {
        if (!M.Mango.fullscreen)
            push("osd", { glyph: glyph, value: Math.max(0, Math.min(1, value)) });
    }

    function volumeChanged() {
        const audio = sink?.audio;
        if (!audio)
            return;
        const v = audio.volume;
        const m = audio.muted ? 1 : 0;
        if (lastVolume >= 0 && (Math.abs(v - lastVolume) > 0.001 || m !== lastMuted))
            osd(audio.muted ? "󰝟" : (v > 0.5 ? "󰕾" : "󰖀"), audio.muted ? 0 : v);
        lastVolume = v;
        lastMuted = m;
    }

    onSinkChanged: {
        lastVolume = -1;
        lastMuted = -1;
        volumeChanged();
    }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() {
            root.volumeChanged();
        }
        function onMutedChanged() {
            root.volumeChanged();
        }
    }

    // Brightness only polls while the pod can show it. Shown again, the
    // current value is the baseline, and the first poll (catching up with a
    // change made while hidden) is only remembered (pod-levels.js).
    onVisibleChanged: if (visible) brightness = L.baseline(M.Brightness.value, Date.now())
    Binding {
        target: M.Brightness
        property: "watching"
        value: root.visible
    }

    Connections {
        target: M.Brightness
        function onCurrentChanged() {
            const r = L.read(root.brightness, M.Brightness.value, Date.now());
            root.brightness = r.state;
            if (r.show)
                root.osd("󰃠", M.Brightness.value);
        }
        // max_brightness read (maybe after brightness): a new scale.
        function onMaxChanged() {
            root.brightness = L.baseline(M.Brightness.value, Date.now());
        }
    }

    // The clock: once a second while the pod shows.
    property date now: new Date()
    Timer {
        running: root.visible
        repeat: true
        interval: 1000
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // The pod

    M.Pod {
        id: pod

        width: root.view === "notify" ? root.cardWidth
            : root.view === "osd" ? osdRow.implicitWidth + 2 * root.pad
            : root.view === "music" ? Math.min(root.cardWidth, musicRow.implicitWidth + 2 * root.pad)
            : clockRow.implicitWidth + 2 * root.pad
        height: root.view === "notify" ? Math.max(56, noticeText.implicitHeight + 24) : M.Palette.podHeight
        border.color: root.view === "notify" ? Qt.alpha(root.accent, 0.55) : M.Palette.line
        clip: true

        Behavior on width {
            NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        }
        Behavior on height {
            NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 160 }
        }

        HoverHandler {
            cursorShape: root.view === "notify" || root.player ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        // A card: its default action. Otherwise: play / pause.
        TapHandler {
            onTapped: {
                if (root.view === "notify")
                    root.activate();
                else if (root.player?.canTogglePlaying)
                    root.player.togglePlaying();
            }
        }

        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: if (root.view === "notify") root.dismissCard()
        }

        // Clock: "Mon 21 · 14:05", then the playing title in rose.
        View {
            shown: root.view === "clock"

            Row {
                id: clockRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(root.now, "ddd d · HH:mm")
                    color: M.Palette.text
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize
                }

                Text {
                    visible: root.title.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 180)
                    text: root.title
                    color: M.Palette.rose
                    elide: Text.ElideRight
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize
                }
            }
        }

        // Music: a new track, title in rose and the artist.
        View {
            shown: root.view === "music"

            Row {
                id: musicRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰎈"
                    color: M.Palette.lichen
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize + 2
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 200)
                    text: root.title
                    color: M.Palette.rose
                    elide: Text.ElideRight
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize
                }

                Text {
                    visible: root.artist.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 100)
                    text: root.artist
                    color: M.Palette.muted
                    elide: Text.ElideRight
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize - 1
                }
            }
        }

        // Notification: icon (or a bell in the accent), summary, body.
        View {
            id: notice
            shown: root.view === "notify"
            readonly property string icon: root.lastNotice.icon ?? ""

            IconImage {
                id: noticeIcon
                x: root.pad
                anchors.verticalCenter: parent.verticalCenter
                visible: notice.icon.length > 0
                source: notice.icon
                implicitSize: 32
            }

            Text {
                x: root.pad + 6
                anchors.verticalCenter: parent.verticalCenter
                visible: !noticeIcon.visible
                text: (root.lastNotice.critical ?? false) ? "󰀦" : "󰂚"
                color: root.accent
                font.family: M.Palette.font
                font.pixelSize: M.Palette.fontSize + 6
            }

            Column {
                id: noticeText
                x: root.pad + 32 + 12
                width: root.cardWidth - x - root.pad - 4
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Text {
                    width: parent.width
                    text: root.lastNotice.summary ?? ""
                    color: root.accent
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize
                    font.bold: true
                }

                Text {
                    width: parent.width
                    visible: text.length > 0
                    text: root.lastNotice.body ?? ""
                    color: M.Palette.muted
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize - 1
                }
            }
        }

        // OSD: glyph, a lichen bar, the value.
        View {
            shown: root.view === "osd"

            Row {
                id: osdRow
                anchors.centerIn: parent
                spacing: 10

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.lastOsd.glyph
                    color: M.Palette.text
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize + 2
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 120
                    height: 4
                    radius: 2
                    color: M.Palette.line

                    Rectangle {
                        width: parent.width * root.lastOsd.value
                        height: parent.height
                        radius: 2
                        color: M.Palette.lichen
                        Behavior on width {
                            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    text: Math.round(root.lastOsd.value * 100)
                    color: M.Palette.muted
                    horizontalAlignment: Text.AlignRight
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize - 1
                }
            }
        }
    }

    // A view's content: fades in as the pod opens, and is not drawn at all
    // while another view shows.
    component View: Item {
        property bool shown: false
        anchors.fill: parent
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: 160 }
        }
    }
}
