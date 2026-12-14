//
//  Song.swift
//  RetroPlayer
//
//  一首本地歌曲的元数据模型
//

import Foundation
import UIKit

struct Song: Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let url: URL
    var artwork: UIImage?
    var lyrics: [LyricLine] = []

    var durationText: String {
        guard duration.isFinite, duration > 0 else { return "0:00" }
        let total = Int(duration)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var displayTitle: String { title.isEmpty ? (url.deletingPathExtension().lastPathComponent) : title }
    var displayArtist: String { artist.isEmpty ? "未知艺术家" : artist }
    var displayAlbum: String { album.isEmpty ? "未知专辑" : album }

    // 只用稳定 id 判定相等与 hash，避免歌词/封面等可变字段影响
    static func == (lhs: Song, rhs: Song) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
