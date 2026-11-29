pragma Singleton

// The MPRIS player the bar and the music card follow: the one playing, else
// the last one that played, else the first one present.
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: media

    readonly property var players: Mpris.players.values

    readonly property MprisPlayer playing: {
        for (const p of players)
            if (p.playbackState === MprisPlaybackState.Playing)
                return p;
        return null;
    }

    property MprisPlayer held: null
    onPlayingChanged: if (playing) held = playing

    readonly property MprisPlayer player: playing
        ?? (held && players.indexOf(held) >= 0 ? held : (players.length ? players[0] : null))

    readonly property bool isPlaying: player?.playbackState === MprisPlaybackState.Playing

    readonly property string title: player?.trackTitle || ""
    readonly property string artist: player?.trackArtist || ""
    readonly property string album: player?.trackAlbum || ""
    readonly property string name: player?.identity || ""

    // MPRIS only refreshes the position when asked: once a second while
    // playing (the bar and the music card both show it then), never when idle.
    Timer {
        interval: 1000
        repeat: true
        running: media.isPlaying
        onTriggered: media.player?.positionChanged()
    }

    function toggle() {
        if (player?.canTogglePlaying)
            player.togglePlaying();
    }

    function next() {
        if (player?.canGoNext)
            player.next();
    }

    function previous() {
        if (player?.canGoPrevious)
            player.previous();
    }

    // `frac` 0..1 of the track.
    function seekTo(frac) {
        if (!player?.canSeek || !(player.length > 0))
            return;
        player.position = Math.max(0, Math.min(1, frac)) * player.length;
    }
}
