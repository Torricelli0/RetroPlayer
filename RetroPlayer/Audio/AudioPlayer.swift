//
//  AudioPlayer.swift
//  RetroPlayer
//
//  基于 AVFoundation 的本地音频播放器，提供播放/暂停/切歌/进度/音量。
//  支持后台播放、锁屏/灵动岛媒体信息、控制中心远程控制。
//

import Foundation
import AVFoundation
import Combine
import MediaPlayer

@MainActor
final class AudioPlayer: ObservableObject {
    private var player: AVPlayer?
    private var timeObserver: Any?
    private var statusObserver: NSObjectProtocol?

    @Published private(set) var currentSong: Song?
    @Published private(set) var isPlaying = false
    @Published var volume: Float = 1.0 {
        didSet { player?.volume = volume }
    }

    /// 高频进度单独放在这个对象里，再由小视图订阅，避免整页重绘。
    let progress = PlaybackProgress()

    /// 歌曲播放结束后的回调（由外部设置，用于自动下一首）
    var onFinished: (() -> Void)?
    /// 控制中心/灵动岛的上一首/下一首命令回调
    var onNext: (() -> Void)?
    var onPrevious: (() -> Void)?

    init() {
        configureAudioSession()
        setupRemoteCommands()
    }

    // MARK: - 音频会话与媒体中心

    /// 激活播放类别的音频会话：这是退到后台/锁屏后仍能播放的前提。
    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("音频会话激活失败: \(error)")
        }
    }

    /// 把当前歌曲信息写入系统媒体中心，锁屏/灵动岛/控制中心才会显示。
    private func updateNowPlayingInfo() {
        guard let song = currentSong else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.displayTitle,
            MPMediaItemPropertyArtist: song.displayArtist,
            MPMediaItemPropertyAlbumTitle: song.displayAlbum,
            MPMediaItemPropertyPlaybackDuration: song.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: progress.currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let art = song.artwork {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: art.size) { _ in art }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// 注册控制中心/耳机线控的播放、暂停、切歌命令。
    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onNext?() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onPrevious?() }
            return .success
        }
    }

    /// 没有 currentSong 时，play 命令只恢复播放
    private func play() {
        guard player != nil else { return }
        toggle()
    }

    // MARK: - 播放控制

    func play(song: Song) {
        // 同一首歌只切换播放状态，避免重复创建 player
        if currentSong?.id == song.id, player != nil {
            toggle()
            return
        }
        stop()
        configureAudioSession()
        currentSong = song
        progress.duration = song.duration

        let item = AVPlayerItem(url: song.url)
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.volume = volume
        player = newPlayer

        // 监听播放结束
        statusObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isPlaying = false
                self?.onFinished?()
            }
        }

        // 每 0.2 秒刷新进度
        let interval = CMTime(value: 1, timescale: 5)
        timeObserver = newPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                // 只有时间确实变化了半秒以上才通知，进一步减少刷新次数
                if abs(self.progress.currentTime - time.seconds) >= 0.45 {
                    self.progress.currentTime = time.seconds
                    self.updateNowPlayingInfo()
                }
                if let d = newPlayer.currentItem?.duration.seconds, d.isFinite, d > 0,
                   abs(self.progress.duration - d) > 0.1 {
                    self.progress.duration = d
                }
            }
        }

        newPlayer.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    func toggle() {
        guard player != nil else { return }
        if isPlaying {
            player?.pause()
            isPlaying = false
        } else {
            player?.play()
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    func pause() {
        player?.pause()
        isPlaying = false
        updateNowPlayingInfo()
    }

    func stop() {
        if let observer = timeObserver, let p = player {
            p.removeTimeObserver(observer)
        }
        if let statusObserver {
            NotificationCenter.default.removeObserver(statusObserver)
        }
        timeObserver = nil
        statusObserver = nil
        player?.pause()
        player = nil
        currentSong = nil
        progress.currentTime = 0
        progress.duration = 0
        isPlaying = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func seek(to seconds: TimeInterval) {
        guard let player else { return }
        let clamped = max(0, min(seconds, progress.duration))
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time)
        progress.currentTime = clamped
        updateNowPlayingInfo()
    }
}
