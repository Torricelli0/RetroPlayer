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

    var durationText: String {
        guard duration.isFinite, duration > 0 else { return "0:00" }
        let total = Int(duration)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var displayTitle: String { title.isEmpty ? (url.deletingPathExtension().lastPathComponent) : title }
    var displayArtist: String { artist.isEmpty ? "未知艺术家" : artist }
    var displayAlbum: String { album.isEmpty ? "未知专辑" : album }
}
