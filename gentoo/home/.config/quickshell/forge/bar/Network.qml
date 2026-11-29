// The connection (Quickshell.Networking, i.e. NetworkManager): ethernet when
// wired, else the wifi network's name and strength, else "offline".
// Click: nmtui.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs
import qs.widgets

MouseArea {
    id: net

    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
    readonly property var wifi: wifiDevice ? (wifiDevice.networks.values.find(n => n.connected) ?? null) : null
    readonly property real strength: wifi?.signalStrength ?? 0
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    cursorShape: Qt.PointingHandCursor
    onClicked: Quickshell.execDetached(["kitty", "-e", "nmtui"])

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 5

        Glyph {
            size: 15
            muted: !net.wired && !net.wifi
            text: net.wired ? "\u{F0200}"
                : !net.wifi ? "\u{F092E}"
                : net.strength > 0.75 ? "\u{F0928}"
                : net.strength > 0.5 ? "\u{F0925}"
                : net.strength > 0.25 ? "\u{F0922}" : "\u{F091F}"
        }
        Txt {
            text: net.wired ? "wired" : net.wifi ? net.wifi.name : "offline"
            muted: !net.wired && !net.wifi
            Layout.maximumWidth: 120
        }
    }
}
