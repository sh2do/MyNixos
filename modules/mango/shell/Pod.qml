// One floating island: the rounded plum surface the pods sit on. Frosted at
// 0.82 so mango's layer blur shows through, with a 1 px line around it. The
// window around it is the same size, so mango's layer shadow (drawn on the
// window's box with the 12 px window radius) hugs it exactly.
import QtQuick
import "." as M

Rectangle {
    radius: M.Palette.radius
    color: Qt.alpha(M.Palette.surface, M.Palette.frost)
    border.width: 1
    border.color: M.Palette.line
}
