pragma Singleton

// Tags, layout and the focused client from `mmsg watch` (JSON lines). Each
// line is a full snapshot, so the newest simply replaces the last.
import QtQuick
import Quickshell
import Quickshell.Io
import "mango-state.js" as State

Singleton {
    id: ipc

    // The panel's monitor: the first screen, or $MANGO_PANEL.
    property string monitor: Quickshell.env("MANGO_PANEL") || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")

    property var allTags: []
    property var focusedClient: null

    readonly property var tags: State.tagsFor(allTags, monitor)
    readonly property string layoutGlyph: State.glyph(State.activeLayout(allTags, monitor))
    readonly property bool fullscreen: State.fullscreen(focusedClient, monitor)
    readonly property string focusedTitle: focusedClient && focusedClient.title ? focusedClient.title : ""

    // Show tag `index` on the panel monitor.
    function focusTag(index) {
        Quickshell.execDetached(["mmsg", "dispatch", "view," + index + ",0"]);
    }

    function cycleLayout() {
        Quickshell.execDetached(["mmsg", "dispatch", "switch_layout"]);
    }

    Process {
        id: tagStream
        command: ["mmsg", "watch", "all-tags"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const o = State.parse(line);
                if (o && o.all_tags)
                    ipc.allTags = o.all_tags;
            }
        }
        onRunningChanged: if (!running) {
            ipc.allTags = [];
            tagRestart.start();
        }
    }

    Process {
        id: focusStream
        command: ["mmsg", "watch", "focusing-client"]
        running: true
        stdout: SplitParser {
            // {"error":"no focused client"} parses to null: nothing focused.
            onRead: line => ipc.focusedClient = State.parse(line)
        }
        onRunningChanged: if (!running) {
            ipc.focusedClient = null;
            focusRestart.start();
        }
    }

    // Mango restarted or a stream broke (or never started): retry in a second.
    Timer {
        id: tagRestart
        interval: 1000
        onTriggered: tagStream.running = true
    }

    Timer {
        id: focusRestart
        interval: 1000
        onTriggered: focusStream.running = true
    }
}
