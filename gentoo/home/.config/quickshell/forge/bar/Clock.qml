// "sun 29 nov  14:05". Click: fold or unfold the calendar on the clock card.
import QtQuick
import Quickshell
import qs
import qs.widgets

Txt {
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    text: Qt.formatDateTime(clock.date, "ddd dd MMM").toLowerCase() + "  " + Qt.formatDateTime(clock.date, "HH:mm")
    font.weight: Font.Medium

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Session.calendarOpen = !Session.calendarOpen
    }
}
