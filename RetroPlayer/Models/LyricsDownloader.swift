//
//  LyricsDownloader.swift
//  RetroPlayer
//
//  从 LRCLIB 公开歌词库（免费、无需 API Key）按歌名/歌手匹配歌词。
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
    case offline
    case badResponse(String)

    var errorDescription: String? {
        switch self {
        case .noResult: return "网上没找到匹配歌词"
        case .offline: return "网络不可用，请检查联网"
        case .badResponse(let detail): return "歌词服务异常：\(detail)"
        }
    }
}

enum LyricsDownloader {
    private static let ua = "RetroPlayer/1.0 (https://example.com/retroplayer)"

    /// 按歌名和歌手搜索。先精确匹配（歌名+歌手），失败则只用歌名再搜一次。
    static func search(title: String, artist: String) async throws -> [LyricsSearchResult] {
        let cleanedArtist = ["未知艺术家", "", "Unknown Artist", "unknown"].contains(artist) ? "" : artist
        let results = try await request(track: title, artist: cleanedArtist)
        if !results.isEmpty { return results }
        // 兜底：只用歌名搜
        if !cleanedArtist.isEmpty {
            return try await request(track: title, artist: "")
        }
        return []
    }

    private static func request(track: String, artist: String) async throws -> [LyricsSearchResult] {
        var components = URLComponents(string: "https://lrclib.net/api/search")
        var items = [URLQueryItem(name: "track_name", value: track)]
        if !artist.isEmpty {
            items.append(URLQueryItem(name: "artist_name", value: artist))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw LyricsDownloadError.noResult }

        var request = URLRequest(url: url)
        request.setValue(ua, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw LyricsDownloadError.offline
        }
        guard let http = response as? HTTPURLResponse else {
            throw LyricsDownloadError.badResponse("无响应")
        }
        guard http.statusCode == 200 else {
            throw LyricsDownloadError.badResponse("HTTP \(http.statusCode)")
        }
        do {
            return try JSONDecoder().decode([LyricsSearchResult].self, from: data)
        } catch {
            throw LyricsDownloadError.badResponse("数据解析失败")
        }
    }
}
