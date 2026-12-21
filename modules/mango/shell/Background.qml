// The wallpaper: a still image cover-cropped to the screen, on the Background
// layer. Nothing moves, so it costs nothing between changes.
//
// The current id is mango-wall's state file; the picker writes it (through
// `mango-wall set`) and this crossfades to the new picture when it changes.
// walls.json (written at build time from walls.nix) maps each id to its file.
// An unknown id falls back to the default, as `mango-wall current` does.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "." as M

PanelWindow {
    id: bg

    readonly property string home: Quickshell.env("HOME")
    readonly property string wallDir: Quickshell.env("MANGO_WALL_DIR") || home + "/.local/share/wallpapers/mango"
    readonly property string stateDir: Quickshell.env("MANGO_STATE_DIR") || home + "/.local/state/mango"
    readonly property string defaultId: "xe9223"

    // id -> file name, e.g. {"xe9223": "xe9223.jpg"}.
    property var walls: ({})
    property string stateText: ""
    readonly property string wallId: walls[stateText.trim()] ? stateText.trim() : defaultId
    readonly property string source: walls[wallId] ? "file://" + wallDir + "/" + walls[wallId] : ""

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "mango-background"
    color: M.Palette.bg

    FileView {
        path: Quickshell.shellDir + "/walls.json"
        blockLoading: true
        onLoaded: bg.walls = JSON.parse(text())
    }

    FileView {
        id: state
        path: bg.stateDir + "/current"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            bg.stateText = text();
            if (bg.stateText.trim() === "")
                seed.once();
        }
        onLoadFailed: {
            bg.stateText = "";
            seed.once();
        }
    }

    // The watcher only sees a file that exists, so on the first login (no
    // state, or an empty one) write the default once and load that.
    Process {
        id: seed
        property bool tried: false
        function once() {
            if (tried)
                return;
            tried = true;
            running = true;
        }
        command: ["mango-wall", "set", bg.defaultId]
        onExited: state.reload()
    }

    // Two images: the old one stays underneath while the new one fades in
    // over it, once it has loaded (big files decode off the main thread).
    Image {
        id: under
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(bg.width, bg.height)
        asynchronous: true
        smooth: true
    }

    Image {
        id: over
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(bg.width, bg.height)
        asynchronous: true
        smooth: true
        opacity: 0

        onStatusChanged: if (status === Image.Ready) fadeIn.restart()
    }

    NumberAnimation {
        id: fadeIn
        target: over
        property: "opacity"
        from: 0
        to: 1
        duration: 600
        easing.type: Easing.OutCubic
        // Settled: the new picture moves underneath, ready for the next change.
        onFinished: under.source = over.source
    }

    // Whatever shows now (fully or half faded in) becomes the picture
    // underneath, and the new one starts again from clear.
    function show() {
        fadeIn.stop();
        if (over.opacity > 0)
            under.source = over.source;
        over.opacity = 0;
        over.source = bg.source;
    }

    onSourceChanged: show()
    Component.onCompleted: show()
}
