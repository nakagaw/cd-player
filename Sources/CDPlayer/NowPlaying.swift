import AppKit
import MediaPlayer

/// キーボードの再生・曲送りキー(メディアキー)を CD Player に来させる。
/// macOS はメディアキーを「Now Playing」のアプリに送る。CD を見つけた時点で
/// 一時停止中として Now Playing 情報を出しておくと、まだ再生してへんくても
/// Spotify やミュージックやなくてこのアプリに来るようになる。
/// CD がなくなったら情報を消してコマンドを無効にし、キーを他のアプリに返す。
extension CDPlayerModel {
    func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        func handle(_ command: MPRemoteCommand, _ action: @escaping @MainActor (CDPlayerModel) -> Void) {
            command.addTarget { [weak self] _ in
                guard let self else { return .commandFailed }
                return onMain {
                    guard !self.tracks.isEmpty else { return .noActionableNowPlayingItem }
                    action(self)
                    return .success
                }
            }
        }

        handle(center.playCommand) { $0.resume() }
        handle(center.pauseCommand) { $0.pause() }
        handle(center.togglePlayPauseCommand) { $0.togglePlayPause() }
        handle(center.nextTrackCommand) { $0.next() }
        handle(center.previousTrackCommand) { $0.previous() }

        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            return onMain {
                guard self.currentTrack != nil else { return .noActionableNowPlayingItem }
                self.seek(to: event.positionTime)
                return .success
            }
        }

        // 使わへんコマンドは切っとく(コントロールセンターに出えへんように)
        for command in [center.stopCommand, center.skipForwardCommand, center.skipBackwardCommand,
                        center.seekForwardCommand, center.seekBackwardCommand,
                        center.changeRepeatModeCommand, center.changeShuffleModeCommand,
                        center.ratingCommand, center.likeCommand, center.dislikeCommand, center.bookmarkCommand] {
            command.isEnabled = false
        }
    }

    /// 曲の切り替え・再生/一時停止・シーク・CDの出し入れのたびに呼ぶ。
    /// 経過時間は elapsed と rate を渡しとけばシステムが進めてくれるので、タイマーごとには呼ばへん。
    func updateNowPlaying() {
        let info = MPNowPlayingInfoCenter.default()
        let commands = MPRemoteCommandCenter.shared()
        let hasDisc = !tracks.isEmpty

        for command in [commands.playCommand, commands.pauseCommand, commands.togglePlayPauseCommand,
                        commands.nextTrackCommand, commands.previousTrackCommand] {
            command.isEnabled = hasDisc
        }
        commands.changePlaybackPositionCommand.isEnabled = currentTrack != nil

        guard hasDisc else {
            info.nowPlayingInfo = nil
            info.playbackState = .stopped
            return
        }

        // まだ何もかけてへんときは1曲目を「一時停止中」として出す
        let index = currentIndex ?? 0
        let track = tracks[index]
        var dict: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyAlbumTitle: discName ?? "Audio CD",
            MPMediaItemPropertyAlbumTrackNumber: track.id,
            MPMediaItemPropertyAlbumTrackCount: tracks.count,
            MPMediaItemPropertyPlaybackDuration: track.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentIndex == nil ? 0 : elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: index,
            MPNowPlayingInfoPropertyPlaybackQueueCount: tracks.count,
        ]
        if let icon = NSApp?.applicationIconImage {
            dict[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: icon.size) { _ in icon }
        }
        info.nowPlayingInfo = dict
        info.playbackState = isPlaying ? .playing : .paused
    }
}

/// コマンドのハンドラはふつうメインスレッドで呼ばれるけど、念のためそうでないときはメインで実行する。
private func onMain(_ body: @MainActor () -> MPRemoteCommandHandlerStatus) -> MPRemoteCommandHandlerStatus {
    if Thread.isMainThread {
        return MainActor.assumeIsolated(body)
    }
    return DispatchQueue.main.sync { MainActor.assumeIsolated(body) }
}
