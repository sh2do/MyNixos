// The default sink's volume (PipeWire). Click: pulsemixer. Scroll: ±5%.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs
import qs.widgets

MouseArea {
    id: vol

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real level: sink?.audio?.volume ?? 0
    visible: sink !== null
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            if (vol.sink?.audio)
                vol.sink.audio.muted = !vol.sink.audio.muted;
        } else {
            Quickshell.execDetached(["kitty", "-e", "pulsemixer"]);
        }
    }
    onWheel: wheel => {
        if (!vol.sink?.audio)
            return;
        const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
        vol.sink.audio.volume = Math.max(0, Math.min(1, vol.level + step));
    }

    PwObjectTracker {
        objects: vol.sink ? [vol.sink] : []
    }

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 5

        Glyph {
            text: vol.muted || vol.level <= 0 ? "\u{F0581}" : vol.level < 0.34 ? "\u{F057F}" : vol.level < 0.67 ? "\u{F0580}" : "\u{F057E}"
            size: 15
            muted: vol.muted
        }
        Txt {
            text: Math.round(vol.level * 100) + "%"
            muted: vol.muted
        }
    }
}
