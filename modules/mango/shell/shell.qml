// The mango shell ("qs -c mango"), started by mango's exec_once. Floating
// islands over the top gap with the wallpaper between them: tags on the
// left, status on the right. Everything sits on the panel monitor
// (Mango.monitor: the first screen, or $MANGO_PANEL).
import QtQuick
import Quickshell
import "." as M

ShellRoot {
    id: root

    readonly property var panel: Quickshell.screens.find(s => s.name === M.Mango.monitor) ?? Quickshell.screens[0]

    Background {
        id: wallpaper
        screen: root.panel
    }

    TagsPod {
        screen: root.panel
    }

    StatusPod {
        screen: root.panel
    }

    Picker {
        background: wallpaper
    }
}
