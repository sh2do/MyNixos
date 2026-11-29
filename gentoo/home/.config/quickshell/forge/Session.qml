pragma Singleton

// Which session the shell runs in, and the little state shared between the
// bar and the desktop cards.
import QtQuick
import Quickshell

Singleton {
    readonly property string desktop: (Quickshell.env("XDG_CURRENT_DESKTOP") ?? "").toLowerCase()
    readonly property bool mango: desktop.indexOf("mango") >= 0
    readonly property bool qtile: desktop.indexOf("qtile") >= 0

    // Space the cards leave at the top for the session's bar: ours on mango
    // (6 margin + 32), qtile's own (6 margin + 28).
    readonly property int barSpace: mango ? 38 : qtile ? 34 : 0

    // The month grid on the clock card; the bar's clock toggles it.
    property bool calendarOpen: true
}
