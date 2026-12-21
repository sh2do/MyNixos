pragma Singleton

// "Plum, overgrown": the mango shell's eight colours and its few sizes. The
// same hexes as config.conf, Vicinae and the terminal stack. Lichen is focus
// (the current tag, the picker's cursor); rose is the second voice (tags with
// windows, urgent, the wallpaper on screen now). No night shift: Plum is the
// same at all hours.
//
// QtQuick has a `Palette` type of its own that wins over this one, so use it
// through a qualified import of this directory: `import "." as M`, then
// `M.Palette.bg`.
import QtQuick
import Quickshell

Singleton {
    readonly property color bg: "#171216"
    readonly property color surface: "#1f181d"
    readonly property color line: "#3a2d36"
    readonly property color faint: "#6b5563"
    readonly property color muted: "#a8939f"
    readonly property color text: "#f2e4e1"
    readonly property color rose: "#e8a0b4"
    readonly property color lichen: "#a8c47a"

    // The pods: frosted plum (mango blurs what's under a layer), 12 px corners
    // like the windows, and the same 10 px gap the windows keep.
    readonly property real frost: 0.82
    readonly property int radius: 12
    readonly property int podHeight: 30
    readonly property int gap: 10

    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12
}
