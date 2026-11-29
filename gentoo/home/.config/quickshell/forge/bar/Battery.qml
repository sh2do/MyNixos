// The laptop battery (UPower's display device): glyph and percent; ember when
// low and discharging. No click action.
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs
import qs.widgets

RowLayout {
    id: bat

    readonly property var dev: UPower.displayDevice
    readonly property bool present: dev?.isLaptopBattery ?? false
    readonly property real pct: dev?.percentage ?? 0
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging || dev?.state === UPowerDeviceState.FullyCharged
        || dev?.state === UPowerDeviceState.PendingCharge
    readonly property bool low: !charging && pct <= 0.15
    spacing: 5
    visible: present

    Glyph {
        size: 15
        color: bat.low ? Theme.ember : Theme.text
        text: {
            if (bat.charging)
                return "\u{F0084}";
            const steps = ["\u{F008E}", "\u{F007A}", "\u{F007B}", "\u{F007C}", "\u{F007D}", "\u{F007E}",
                "\u{F007F}", "\u{F0080}", "\u{F0081}", "\u{F0082}", "\u{F0079}"];
            return steps[Math.max(0, Math.min(10, Math.round(bat.pct * 10)))];
        }
    }
    Txt {
        text: Math.round(bat.pct * 100) + "%"
        color: bat.low ? Theme.ember : Theme.text
    }
}
