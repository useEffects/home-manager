import org.kde.plasma.private.mpris as Mpris

// The music or video playing now, as MediaRow wants it, or null.
Mpris.Mpris2Model {
    readonly property var player: currentPlayer?.track ? {
        track: currentPlayer.track, artist: currentPlayer.artist, identity: currentPlayer.identity, artUrl: currentPlayer.artUrl,
        playing: currentPlayer.playbackStatus === Mpris.PlaybackStatus.Playing,
        canControl: currentPlayer.canControl, canGoNext: currentPlayer.canGoNext, canGoPrevious: currentPlayer.canGoPrevious,
        control: action => currentPlayer[action]()
    } : null
}
