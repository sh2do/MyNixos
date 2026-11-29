pragma Singleton

// mango's tags and focused windows, from `mmsg watch all-monitors`: one JSON
// line per change (the first one at connect), each holding every monitor with
// its tags and active client. Idle unless running under mango.
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: mango

    // name -> { active, tags: [{ index, active, occupied, urgent }], title, appId }
    property var monitors: ({})

    function monitor(name) {
        return monitors[name] ?? null;
    }

    function tagsOn(name) {
        return monitors[name]?.tags ?? [];
    }

    function titleOn(name) {
        return monitors[name]?.title ?? "";
    }

    function view(tag) {
        Quickshell.execDetached(["mmsg", "dispatch", "view," + tag]);
    }

    function handle(msg) {
        if (!Array.isArray(msg.monitors))
            return;
        const next = {};
        for (const m of msg.monitors) {
            next[m.name] = {
                active: !!m.active,
                tags: (m.tags ?? []).map(t => ({
                    index: t.index,
                    active: !!t.is_active,
                    occupied: (t.client_count ?? 0) > 0,
                    urgent: !!t.is_urgent
                })),
                title: m.active_client?.title ?? "",
                appId: m.active_client?.appid ?? ""
            };
        }
        monitors = next;
    }

    Process {
        id: stream
        command: ["mmsg", "watch", "all-monitors"]
        running: Session.mango
        stdout: SplitParser {
            onRead: line => {
                try {
                    mango.handle(JSON.parse(line));
                } catch (e) {}
            }
        }
        // mango restarted or the socket hiccupped: reconnect.
        onExited: if (Session.mango) restart.start()
    }

    Timer {
        id: restart
        interval: 2000
        onTriggered: stream.running = true
    }
}
