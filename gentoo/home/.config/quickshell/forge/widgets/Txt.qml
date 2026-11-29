// Text in the shell's type: JetBrains Mono, tabular numbers, 13 px body or
// 11 px `small`, on_surface or on_surface_variant when `muted`.
import QtQuick
import qs

Text {
    property bool small: false
    property bool muted: false

    color: muted ? Theme.textMuted : Theme.text
    font.family: Theme.font
    font.pixelSize: small ? Theme.small : Theme.body
    font.features: { "tnum": 1 }
    elide: Text.ElideRight
    maximumLineCount: 1
    verticalAlignment: Text.AlignVCenter
}
