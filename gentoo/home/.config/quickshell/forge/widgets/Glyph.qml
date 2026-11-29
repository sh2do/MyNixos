// A Symbols Nerd Font icon.
import QtQuick
import qs

Text {
    property int size: 15
    property bool muted: false

    color: muted ? Theme.textMuted : Theme.text
    font.family: Theme.iconFont
    font.pixelSize: size
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
}
