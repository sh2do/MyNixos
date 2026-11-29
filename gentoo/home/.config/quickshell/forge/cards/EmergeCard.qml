// Portage progress: "n of m", the package and a thin bar. Shown only while
// an emerge runs. Log parsing ported from qtile's widgets/emerge.py
// (lib/emerge.js); /var/log/emerge.log is root:portage 0660, so the user must
// be in the portage group. Checks every 10 s when idle, every 4 s while busy.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.widgets
import "../lib/emerge.js" as E

Card {
    id: card

    label: "emerge"
    note: state && state.total ? Math.round(100 * (state.n - 1) / state.total) + "%" : ""
    shown: state !== null

    // null when idle, else { n, total, name, version, atom }.
    property var state: null

    Timer {
        interval: card.state ? 4000 : 10000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: if (!probe.running) probe.running = true
    }

    // Only read the log when an emerge process exists: a run killed hard
    // leaves no "terminating" line. The pattern matches `emerge ...` and
    // `python3.x .../emerge ...` (python-exec), as emerge.py does.
    Process {
        id: probe
        command: ["sh", "-c", "pgrep -f '^([^ ]*/)?(python[0-9.]* +([^ ]*/)?)?emerge( |$)' >/dev/null && tail -c 32768 /var/log/emerge.log"]
        stdout: StdioCollector {
            onStreamFinished: card.state = text ? E.parseTail(text) : null
        }
    }

    ColumnLayout {
        width: parent.width
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Txt {
                text: card.state && card.state.total ? card.state.n + " of " + card.state.total : "resolving"
                color: Theme.ember
            }
            Txt {
                Layout.fillWidth: true
                text: card.state?.name ?? ""
            }
            Txt {
                text: card.state?.version ?? ""
                small: true
                muted: true
            }
        }
        Meter {
            Layout.fillWidth: true
            visible: (card.state?.total ?? 0) > 0
            value: card.state && card.state.total ? (card.state.n - 1) / card.state.total : 0
            hot: true
        }
    }
}
