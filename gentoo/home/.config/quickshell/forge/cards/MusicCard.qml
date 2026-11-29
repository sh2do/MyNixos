// The active MPRIS player (Media.qml): art, title, artist · album, a seek bar
// you can click, elapsed / length, and prev · play/pause · next. Shown only
// while a player exists.
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs
import qs.widgets
import "../lib/fmt.js" as Fmt

Card {
    id: card

    readonly property var player: Media.player
    label: "music"
    note: Media.name.toLowerCase()
    shown: player !== null

    readonly property real length: player?.length ?? 0
    readonly property real position: player?.position ?? 0

    ColumnLayout {
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            ClippingRectangle {
                implicitWidth: 96
                implicitHeight: 96
                radius: 8
                color: Theme.containerHigh

                Glyph {
                    anchors.centerIn: parent
                    text: "\u{F0387}"
                    size: 32
                    color: Theme.outline
                    visible: art.status !== Image.Ready
                }

                Image {
                    id: art
                    anchors.fill: parent
                    source: card.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(192, 192)
                    asynchronous: true
                    cache: true
                    visible: status === Image.Ready
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 3

                Txt {
                    Layout.fillWidth: true
                    text: Media.title || Media.name || "nothing playing"
                    font.weight: Font.DemiBold
                }
                Txt {
                    Layout.fillWidth: true
                    text: [Media.artist, Media.album].filter(s => s).join(" · ")
                    muted: true
                    visible: text !== ""
                }
                Item { Layout.fillHeight: true }

                RowLayout {
                    spacing: 2
                    Layout.leftMargin: -7
                    IconButton {
                        glyph: "\u{F04AE}"
                        size: 18
                        enabledAction: card.player?.canGoPrevious ?? false
                        onClicked: Media.previous()
                    }
                    IconButton {
                        glyph: Media.isPlaying ? "\u{F03E4}" : "\u{F040A}"
                        size: 22
                        enabledAction: card.player?.canTogglePlaying ?? false
                        onClicked: Media.toggle()
                    }
                    IconButton {
                        glyph: "\u{F04AD}"
                        size: 18
                        enabledAction: card.player?.canGoNext ?? false
                        onClicked: Media.next()
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            visible: card.length > 0

            Meter {
                Layout.fillWidth: true
                value: Fmt.progress(card.position, card.length)
                fill: Media.isPlaying ? Theme.ember : Theme.textMuted
                interactive: card.player?.canSeek ?? false
                onPick: frac => Media.seekTo(frac)
            }
            RowLayout {
                Layout.fillWidth: true
                Txt {
                    text: Fmt.duration(Math.min(card.position, card.length))
                    small: true
                    muted: true
                }
                Item { Layout.fillWidth: true }
                Txt {
                    text: Fmt.duration(card.length)
                    small: true
                    muted: true
                }
            }
        }
    }
}
