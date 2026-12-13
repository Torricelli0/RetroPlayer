//
//  AudioPlayer.swift
//  RetroPlayer
//
//  基于 AVFoundation 的本地音频播放器，提供播放/暂停/切歌/进度/音量。
//

import Foundation
import AVFoundation
import Combine

@MainActor
final class AudioPlayer: ObservableObject {
    private var player: AVPlayer?
    private var timeObserver: Any?
    private var statusObserver: NSObjectProtocol?

    @Published private(set) var currentSong: Song?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published var volume: Float = 1.0 {
        didSet { player?.volume = volume }
    }

    /// 歌曲播放结束后的回调（由外部设置，用于自动下一首）
    var onFinished: (() -> Void)?

    // MARK: - 播放控制

    func play(song: Song) {
        // 同一首歌只切换播放状态，避免重复创建 player
        if currentSong?.id == song.id, player != nil {
            toggle()
            return
        }
        stop()
        currentSong = song
        duration = song.duration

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
                self?.currentTime = time.seconds
                if let d = newPlayer.currentItem?.duration.seconds, d.isFinite, d > 0 {
                    self?.duration = d
                }
            }
        }

        newPlayer.play()
        isPlaying = true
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
    }

    func pause() {
        player?.pause()
        isPlaying = false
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
        currentTime = 0
        duration = 0
        isPlaying = false
    }

    func seek(to seconds: TimeInterval) {
        guard let player else { return }
        let time = CMTime(seconds: max(0, min(seconds, duration)), preferredTimescale: 600)
        player.seek(to: time)
        currentTime = time.seconds
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return currentTime / duration
    }
}
