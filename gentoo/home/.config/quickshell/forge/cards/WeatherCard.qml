// Open-Meteo (no key), Nairobi: now, feels-like, and the next three periods
// of the day. Fetched every 20 min with curl; the last good reading is kept in
// ~/.cache/forge/weather.json, so offline (or at login) the card shows that
// with its age. Click to refresh.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.widgets
import "../lib/weather.js" as W

Card {
    id: card

    readonly property real lat: -1.2864
    readonly property real lon: 36.8172
    readonly property int every: 20 * 60 * 1000

    label: "weather"
    note: reading ? (stale ? "offline · " : "") + W.age(reading.updated, nowMs) : ""
    shown: reading !== null

    property var reading: null
    property bool stale: false
    property real nowMs: Date.now()

    FileView {
        id: cache
        path: Quickshell.env("HOME") + "/.cache/forge/weather.json"
        printErrors: false
        onLoaded: {
            const w = W.parseCache(text());
            if (w && (!card.reading || w.updated > card.reading.updated))
                card.reading = w;
            // A fresh enough cache spares a fetch at startup.
            if (!w || Date.now() / 1000 - w.updated > card.every / 1000)
                card.refresh();
        }
        onLoadFailed: card.refresh()
    }

    function refresh() {
        if (!fetch.running)
            fetch.running = true;
    }

    Process {
        id: fetch
        command: ["curl", "-fsS", "--max-time", "20", W.url(card.lat, card.lon)]
        stdout: StdioCollector {
            onStreamFinished: {
                let w = null;
                try {
                    w = W.reduce(JSON.parse(text), Date.now());
                } catch (e) {}
                if (w) {
                    card.reading = w;
                    card.stale = false;
                    cache.setText(JSON.stringify(w) + "\n");
                } else {
                    card.stale = true;
                    retry.restart();
                }
            }
        }
        onExited: code => {
            if (code !== 0) {
                card.stale = true;
                retry.restart();
            }
        }
    }

    Timer {
        interval: card.every
        repeat: true
        running: true
        onTriggered: card.refresh()
    }

    // Offline: try again sooner than the next 20-minute fetch.
    Timer {
        id: retry
        interval: 3 * 60 * 1000
        onTriggered: card.refresh()
    }

    // The age in the corner; once a minute is plenty.
    Timer {
        interval: 60 * 1000
        repeat: true
        running: card.visible
        onTriggered: card.nowMs = Date.now()
    }

    MouseArea {
        parent: card
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: card.refresh()
    }

    ColumnLayout {
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Glyph {
                text: card.reading ? W.glyph(card.reading.code, card.reading.isDay) : ""
                size: 34
                muted: true
                Layout.preferredWidth: 40
            }
            Txt {
                text: card.reading ? card.reading.temp + "°" : ""
                font.pixelSize: 34
                font.weight: Font.Medium
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Txt {
                    Layout.fillWidth: true
                    text: card.reading ? W.describe(card.reading.code) : ""
                }
                Txt {
                    Layout.fillWidth: true
                    muted: true
                    text: {
                        const r = card.reading;
                        if (!r)
                            return "";
                        const parts = ["feels " + r.feels + "°"];
                        if (r.humidity >= 0)
                            parts.push(r.humidity + "% rh");
                        return parts.join(" · ");
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.outline
            visible: periods.count > 0
        }

        Row {
            id: periodRow
            Layout.fillWidth: true
            visible: periods.count > 0

            Repeater {
                id: periods
                model: card.reading?.periods ?? []

                Column {
                    required property var modelData
                    width: periodRow.width / 3
                    spacing: 4

                    Txt {
                        text: modelData.name
                        small: true
                        muted: true
                    }
                    Row {
                        spacing: 6
                        Glyph {
                            text: W.glyph(modelData.code, modelData.name !== "night" && modelData.name !== "evening")
                            size: 15
                            muted: true
                        }
                        Txt {
                            text: modelData.temp + "°"
                        }
                        Txt {
                            text: modelData.rain >= 30 ? modelData.rain + "%" : ""
                            visible: text !== ""
                            small: true
                            muted: true
                        }
                    }
                }
            }
        }
    }
}
