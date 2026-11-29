// CPU, memory and disk as thin bars with numbers, the CPU package
// temperature, and whether the NVIDIA card is awake. Parsing ported from
// qtile's widgets/heat.py and gpu.py (lib/sys.js). Polls every 4 s, only
// while the card is on screen. The GPU's state comes from PCI runtime PM,
// which never wakes the card (nvidia-smi would).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.widgets
import "../lib/sys.js" as Sys
import "../lib/fmt.js" as Fmt

Card {
    id: card

    label: "system"

    // Hot from here (°C), as in qtile's heat widget.
    readonly property int hotTemp: 80

    property var prevStat: null
    property int cpu: -1
    property var mem: null
    property var disk: null
    property int temp: -1
    property string tempPath: ""
    property string gpuDir: ""
    property string gpu: ""
    property int ticks: 0

    Timer {
        interval: 4000
        repeat: true
        triggeredOnStart: true
        running: card.visible
        onTriggered: {
            stat.reload();
            meminfo.reload();
            if (card.tempPath)
                tempFile.reload();
            if (card.gpuDir)
                gpuFile.reload();
            // The disk barely moves: every 30 s or so.
            if (card.ticks++ % 8 === 0)
                df.running = true;
        }
    }

    FileView {
        id: stat
        path: "/proc/stat"
        printErrors: false
        onLoaded: {
            const cur = Sys.procStat(text());
            card.cpu = Sys.cpuPercent(card.prevStat, cur);
            card.prevStat = cur;
        }
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        printErrors: false
        onLoaded: card.mem = Sys.memInfo(text())
    }

    Process {
        id: df
        command: ["df", "-B1", "--output=size,used", "/home"]
        stdout: StdioCollector {
            onStreamFinished: card.disk = Sys.df(text)
        }
    }

    // Sensor and GPU paths, found once by name (as heat.py / gpu.py do).
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do [ \"$(cat $d/name 2>/dev/null)\" = coretemp ] || continue; "
            + "for l in $d/temp*_label; do case \"$(cat $l)\" in 'Package id'*) echo \"${l%_label}_input\"; exit;; esac; done; done; "
            + "for z in /sys/class/thermal/thermal_zone*; do [ \"$(cat $z/type 2>/dev/null)\" = x86_pkg_temp ] && { echo $z/temp; exit; }; done"]
        stdout: StdioCollector {
            onStreamFinished: card.tempPath = text.trim()
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/bus/pci/devices/*; do [ \"$(cat $d/vendor)\" = 0x10de ] || continue; "
            + "case \"$(cat $d/class)\" in 0x03*) echo $d; exit;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: card.gpuDir = text.trim()
        }
    }

    FileView {
        id: tempFile
        path: card.tempPath
        printErrors: false
        onLoaded: card.temp = Sys.millidegrees(text())
        onLoadFailed: card.temp = -1
    }

    FileView {
        id: gpuFile
        path: card.gpuDir ? card.gpuDir + "/power/runtime_status" : ""
        printErrors: false
        onLoaded: card.gpu = Sys.runtimeStatus(text())
        onLoadFailed: card.gpu = ""
    }

    component Stat: RowLayout {
        id: row
        property string name
        property real value
        property string figure
        property bool hot: false
        Layout.fillWidth: true
        spacing: 10
        Txt {
            text: row.name
            muted: true
            Layout.preferredWidth: 34
        }
        Meter {
            Layout.fillWidth: true
            value: row.value
            hot: row.hot
        }
        Txt {
            text: row.figure
            color: row.hot ? Theme.ember : Theme.text
            horizontalAlignment: Text.AlignRight
            Layout.preferredWidth: 100
        }
    }

    ColumnLayout {
        width: parent.width
        spacing: 9

        Stat {
            name: "cpu"
            value: Math.max(0, card.cpu) / 100
            figure: card.cpu < 0 ? "…" : card.cpu + "%"
            hot: card.cpu >= 90
        }
        Stat {
            name: "mem"
            value: card.mem ? card.mem.used / card.mem.total : 0
            figure: card.mem ? Fmt.pair(card.mem.used, card.mem.total) : "…"
            hot: card.mem ? card.mem.used / card.mem.total >= 0.9 : false
        }
        Stat {
            name: "disk"
            value: card.disk ? card.disk.used / card.disk.total : 0
            figure: card.disk ? Fmt.pair(card.disk.used, card.disk.total) : "…"
            hot: card.disk ? card.disk.used / card.disk.total >= 0.9 : false
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 3
            implicitHeight: 1
            color: Theme.outline
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 1
            spacing: 6

            Glyph {
                text: "\u{F050F}"
                size: 14
                color: card.temp >= card.hotTemp ? Theme.ember : Theme.textMuted
            }
            Txt {
                text: card.temp < 0 ? "—" : card.temp + "°"
                color: card.temp >= card.hotTemp ? Theme.ember : Theme.text
            }
            Txt {
                text: "package"
                muted: true
                small: true
            }
            Item { Layout.fillWidth: true }
            Glyph {
                text: card.gpu === "off" ? "\u{F04B2}" : "\u{F08AE}"
                size: 14
                muted: true
                visible: card.gpu !== ""
            }
            Txt {
                visible: card.gpu !== ""
                text: card.gpu === "on" ? "gpu awake" : card.gpu === "waking" ? "gpu waking" : "gpu asleep"
                muted: card.gpu === "off"
            }
        }
    }
}
