// The desktop cards: one column at the right edge of each screen, on the
// bottom layer (under windows), namespace "forge-desktop" (mango has a
// layer_rule for it). Never takes keyboard focus; only the cards take input.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.cards

PanelWindow {
    id: desktop

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "forge-desktop"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        right: true
    }
    margins {
        top: Session.barSpace + Theme.gap
        right: Theme.gap + 6
        bottom: Theme.gap
    }
    implicitWidth: 340
    color: "transparent"

    // Clicks outside the cards fall through to whatever is below.
    mask: Region {
        item: column
    }

    ColumnLayout {
        id: column
        width: parent.width
        spacing: Theme.gap

        MusicCard {}
        ClockCard {}
        SystemCard {}
        WeatherCard {}
        EmergeCard {}
    }
}
