// The right island: what the machine and the day are doing. Focus mode and a
// game (only while on; lichen, a state you chose, and rose), the weather (the
// shared Weather.qml), the paired phone, the power profile and fan boost,
// battery, and ⏻ for the power menu. Glyphs are muted and quiet; hovering a
// clickable one gives it a faint patch. Hidden under a fullscreen window.
//
//   focus     click: end it (rice-focus toggle)
//   phone     click: ring it; right-click: send it a file
//   profile   click: next profile (power.js); boost: click hands the fans back
//   ⏻        click: rice-menu power
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import "." as M
import "power.js" as Pw

PanelWindow {
    id: root

    readonly property int pad: 8

    visible: !M.Mango.fullscreen
    anchors {
        top: true
        right: true
    }
    margins {
        top: M.Palette.gap
        right: M.Palette.gap
    }
    implicitWidth: row.implicitWidth + 2 * pad
    implicitHeight: M.Palette.podHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "mango-pod"
    color: "transparent"

    // The weather's kind as a glyph; the clear sky has a moon at night.
    readonly property var weatherGlyphs: ({
        clear: "󰖙",
        cloudy: "󰖐",
        fog: "󰖑",
        drizzle: "󰖗",
        rain: "󰖖",
        storm: "󰖓",
        snow: "󰖘"
    })
    readonly property string weather: M.Weather.kind === "clear" && M.Weather.current && !M.Weather.current.isDay
        ? "󰖔" : (weatherGlyphs[M.Weather.kind] ?? "")

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property real pct: (battery?.percentage ?? 0) * 100
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging

    readonly property var profileNames: ({
        [PowerProfile.PowerSaver]: "power-saver",
        [PowerProfile.Balanced]: "balanced",
        [PowerProfile.Performance]: "performance"
    })
    readonly property var profileValues: ({
        "power-saver": PowerProfile.PowerSaver,
        "balanced": PowerProfile.Balanced,
        "performance": PowerProfile.Performance
    })
    readonly property string profile: profileNames[PowerProfiles.profile] ?? ""

    // One glyph (and an optional label) on the pod.
    component Chip: Rectangle {
        id: chip

        property string icon: ""
        property string label: ""
        property color tint: M.Palette.muted
        property bool clickable: false
        signal clicked
        signal rightClicked

        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: chipRow.implicitWidth + 10
        implicitHeight: 22
        radius: 8
        color: clickable && chipHover.hovered ? Qt.alpha(M.Palette.text, 0.08) : "transparent"

        Behavior on color {
            ColorAnimation { duration: 160 }
        }

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                text: chip.icon
                color: chip.tint
                font.family: M.Palette.font
                font.pixelSize: M.Palette.fontSize + 2
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                visible: chip.label.length > 0
                text: chip.label
                color: M.Palette.text
                opacity: 0.85
                font.family: M.Palette.font
                font.pixelSize: M.Palette.fontSize
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        HoverHandler {
            id: chipHover
            enabled: chip.clickable
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            enabled: chip.clickable
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTapped: (point, button) => button === Qt.RightButton ? chip.rightClicked() : chip.clicked()
        }
    }

    M.Pod {
        anchors.fill: parent

        Row {
            id: row
            x: root.pad
            height: parent.height
            spacing: 2

            Chip {
                visible: M.Focus.on
                icon: "󰽥"
                label: M.Focus.label
                tint: M.Palette.lichen
                clickable: true
                onClicked: M.Focus.toggle()
            }

            Chip {
                visible: M.Game.on
                icon: "󰊗"
                label: M.Game.label
                tint: M.Palette.rose
            }

            Chip {
                visible: root.weather !== ""
                icon: root.weather
            }

            // Its battery while reachable, a crossed-out phone when away.
            Chip {
                visible: M.Phone.paired
                icon: M.Phone.reachable ? "󰄜" : "󰥐"
                label: M.Phone.battery
                tint: M.Phone.reachable ? M.Palette.muted : M.Palette.faint
                clickable: true
                onClicked: M.Phone.ring()
                onRightClicked: M.Phone.sendFile()
            }

            // Fan boost (Fan.qml), only while the fans are held at max.
            Chip {
                visible: M.Fan.boost
                icon: "󰈐"
                tint: M.Palette.lichen
                clickable: true
                onClicked: M.Fan.toggle()
            }

            // Lichen off the middle road: saving, or flat out.
            Chip {
                icon: Pw.glyph(root.profile)
                tint: root.profile === "balanced" ? M.Palette.muted : M.Palette.lichen
                clickable: true
                onClicked: PowerProfiles.profile = root.profileValues[Pw.next(root.profile, PowerProfiles.hasPerformanceProfile)]
            }

            // Rose when low and not charging.
            Chip {
                visible: root.hasBattery
                icon: root.charging ? "󰂄" : root.pct > 80 ? "󰁹" : root.pct > 50 ? "󰁾" : root.pct > 20 ? "󰁼" : "󰁺"
                label: Math.round(root.pct) + "%"
                tint: !root.charging && root.pct <= 20 ? M.Palette.rose : M.Palette.muted
            }

            Chip {
                icon: "⏻"
                tint: M.Palette.rose
                clickable: true
                onClicked: Quickshell.execDetached(["rice-menu", "power"])
            }
        }
    }
}
