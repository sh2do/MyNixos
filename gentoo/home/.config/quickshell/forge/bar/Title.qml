// The focused window's title on one output.
import QtQuick
import qs
import qs.widgets

Txt {
    property string output: ""
    text: Mango.titleOn(output)
    muted: true
}
