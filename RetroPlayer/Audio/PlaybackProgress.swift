//
//  PlaybackProgress.swift
//  RetroPlayer
//
//  把高频变化的播放进度单独隔离出来，避免每次刷新都让整个 ContentView 重绘。
//  这是解决 SwiftUI 播放器卡顿的关键：只有真正显示进度的那一小块视图会重建。
//

import Foundation

final class PlaybackProgress: ObservableObject {
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0

    var fraction: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, currentTime / duration))
    }

    var currentText: String { Self.format(currentTime) }
    var durationText: String { Self.format(duration) }

    static func format(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
