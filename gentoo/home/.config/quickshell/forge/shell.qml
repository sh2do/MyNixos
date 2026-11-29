// The Forge shell: the bar (mango only; qtile draws its own) and the desktop
// cards (both sessions). Started by ~/.config/session/autostart.sh as
// `qs -c forge`. Colours: Theme.qml, from ~/.cache/forge/colors.json.
import QtQuick
import Quickshell
import qs

ShellRoot {
    Variants {
        model: Quickshell.screens
        Desktop {}
    }

    Loader {
        active: Session.mango
        sourceComponent: Variants {
            model: Quickshell.screens
            Bar {}
        }
    }
}
