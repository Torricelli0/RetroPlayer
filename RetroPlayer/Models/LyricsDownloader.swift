//
//  LyricsDownloader.swift
//  RetroPlayer
//
//  从 LRCLIB 公开歌词库（免费、无需 API Key）按歌名/歌手匹配同步歌词。
//  返回带时间轴的 LRC 文本，直接交给 LyricsParser 解析。
//

import Foundation

struct LyricsSearchResult: Decodable {
    let id: Int
    let trackName: String
    let artistName: String
    let albumName: String?
    let duration: Double?
    let syncedLyrics: String?
    let plainLyrics: String?
}

enum LyricsDownloadError: LocalizedError {
    case noResult
    case badResponse

    var errorDescription: String? {
        switch self {
        case .noResult: return "没有找到匹配的歌词"
        case .badResponse: return "歌词服务返回异常"
        }
    }
}

enum LyricsDownloader {
    /// 按歌名和歌手搜索，返回候选列表（含同步歌词 syncedLyrics）。
    static func search(title: String, artist: String) async throws -> [LyricsSearchResult] {
        var components = URLComponents(string: "https://lrclib.net/api/search")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "artist_name", value: artist)
        ]
        guard let url = components?.url else { throw LyricsDownloadError.noResult }

        // LRCLIB 要求自定义 User-Agent（含联系方式格式），否则可能返回 403
        var request = URLRequest(url: url)
        request.setValue("RetroPlayer/1.0 (https://example.com/retroplayer)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 12
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw LyricsDownloadError.badResponse
        }
        return try JSONDecoder().decode([LyricsSearchResult].self, from: data)
    }
}
