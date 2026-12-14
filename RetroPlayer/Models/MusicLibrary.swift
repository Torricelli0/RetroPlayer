//
//  MusicLibrary.swift
//  RetroPlayer
//
//  扫描 App 沙盒 Documents 中的本地音乐文件，
//  用 AVAsset 读取元数据与封面。支持 mp3 / m4a / aac / wav / aiff 等。
//

import Foundation
import AVFoundation
import UIKit

/// 文件扫描在后台线程完成，模型本身不隔离 actor。
private let supportedAudioExtensions: Set<String> = [
    "mp3", "m4a", "aac", "wav", "flac", "ogg", "aiff", "aif", "alac"
]

@MainActor
final class MusicLibrary: ObservableObject {
    @Published private(set) var songs: [Song] = []
    @Published private(set) var isLoading = false

    /// 扫描用户通过「文件」App 导入到本 App Documents 目录的音频。
    func loadLocalSongs() async {
        isLoading = true
        defer { isLoading = false }

        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            songs = []
            return
        }

        let scanned = await Task.detached(priority: .userInitiated) {
            MusicLibrary.scan(directory: documents)
        }.value

        songs = scanned.sorted {
            $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending
        }
    }

    /// 外部直接注入 URL 列表。
    func load(urls: [URL]) async {
        isLoading = true
        defer { isLoading = false }
        let found = await Task.detached(priority: .userInitiated) {
            urls.filter { supportedAudioExtensions.contains($0.pathExtension.lowercased()) }
                .compactMap { MusicLibrary.extractSong(from: $0) }
        }.value
        songs = found.sorted {
            $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending
        }
    }

    /// 把用户从「文件」App 选中的歌曲复制进 App 的 Documents，然后重新扫描。
    /// 返回成功导入的歌曲数量，用于给用户明确反馈。
    @discardableResult
    func importSongs(from urls: [URL]) async -> Int {
        let fm = FileManager.default
        guard let documents = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return 0 }

        var importedSongs = 0
        var importedLyrics = 0
        for url in urls {
            let secured = url.startAccessingSecurityScopedResource()
            defer { if secured { url.stopAccessingSecurityScopedResource() } }
            let ext = url.pathExtension.lowercased()
            let isAudio = supportedAudioExtensions.contains(ext)
            let isLyrics = (ext == "lrc")
            guard isAudio || isLyrics else { continue }

            let destination = documents
                .appendingPathComponent(url.deletingPathExtension().lastPathComponent)
                .appendingPathExtension(ext)
            do {
                if fm.fileExists(atPath: destination.path) { try fm.removeItem(at: destination) }
                try fm.copyItem(at: url, to: destination)
                if isAudio { importedSongs += 1 } else { importedLyrics += 1 }
            } catch {
                print("导入失败 \(url.lastPathComponent): \(error)")
            }
        }
        // 重新扫描：extractSong 会自动读取同目录同名 .lrc 歌词
        await loadLocalSongs()
        importedLyrics += 0   // 歌词不计入"首数"提示，但已写入沙盒
        return importedSongs
    }

    /// 从系统音乐库导出的 URL（属于 Music App 沙盒）转存到本 App Documents。
    /// 只有转存后才能用 AVPlayer 播放。返回成功数量。
    @discardableResult
    func importFromMediaLibrary(urls: [URL]) async -> Int {
        let fm = FileManager.default
        guard let documents = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return 0 }

        var imported = 0
        for sourceURL in urls {
            let asset = AVURLAsset(url: sourceURL)
            let exportName = sourceURL.deletingPathExtension().lastPathComponent + ".m4a"
            let destination = documents.appendingPathComponent(exportName)

            guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
                print("无法创建导出会话: \(sourceURL.lastPathComponent)")
                continue
            }
            exporter.outputURL = destination
            exporter.outputFileType = .m4a
            if fm.fileExists(atPath: destination.path) { try? fm.removeItem(at: destination) }

            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                exporter.exportAsynchronously {
                    continuation.resume()
                }
            }
            if exporter.status == .completed { imported += 1 }
            else if let error = exporter.error {
                print("导出失败 \(sourceURL.lastPathComponent): \(error)")
            }
        }
        await loadLocalSongs()
        return imported
    }

    /// 为指定歌曲联网匹配歌词，成功则缓存为同名 .lrc 并更新内存中的歌词。
    /// 返回 nil 表示成功，否则返回失败原因。
    @discardableResult
    func downloadLyrics(for song: Song) async -> String? {
        let results: [LyricsSearchResult]
        do {
            results = try await LyricsDownloader.search(title: song.displayTitle,
                                                        artist: song.displayArtist)
        } catch let error as LocalizedError {
            return error.errorDescription ?? "匹配失败"
        } catch {
            return "匹配失败"
        }

        // 优先取带同步歌词的结果
        let best = results.first { $0.syncedLyrics != nil }
            ?? results.first { $0.plainLyrics != nil }
        guard let chosen = best else { return "网上没找到这首歌的歌词" }

        var parsed: [LyricLine] = []
        if let synced = chosen.syncedLyrics, !synced.isEmpty {
            parsed = LyricsParser.parse(synced)
        } else if let plain = chosen.plainLyrics, !plain.isEmpty {
            // 纯文本歌词：按行均匀分配时间轴，让它也能滚动显示
            let rawLines = plain.split(separator: "\n").map(String.init)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            let total = chosen.duration ?? song.duration
            let step = total / Double(max(rawLines.count, 1))
            parsed = rawLines.enumerated().map { i, text in
                LyricLine(time: Double(i) * step, text: text)
            }
        }
        guard !parsed.isEmpty else { return "歌词内容为空" }

        // 缓存为同名 .lrc，下次扫描自动读取
        if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let lrcURL = documents
                .appendingPathComponent(song.url.deletingPathExtension().lastPathComponent)
                .appendingPathExtension("lrc")
            let lrcText = LyricsParser.serialize(parsed)
            try? lrcText.write(to: lrcURL, atomically: true, encoding: .utf8)
        }

        // 更新内存中的歌曲
        if let index = songs.firstIndex(where: { $0.id == song.id }) {
            var updated = songs[index]
            updated.lyrics = parsed
            songs[index] = updated
        }
        return nil
    }

    // MARK: - 扫描（后台线程）

    private nonisolated static func scan(directory: URL) -> [Song] {
        let fm = FileManager.default
        var result: [Song] = []
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return result }

        for case let url as URL in enumerator {
            guard supportedAudioExtensions.contains(url.pathExtension.lowercased()) else { continue }
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey]),
                  values.isRegularFile == true else { continue }
            if let song = extractSong(from: url) { result.append(song) }
        }
        return result
    }

    private nonisolated static func extractSong(from url: URL) -> Song? {
        let asset = AVURLAsset(url: url)

        // 同步读取元数据：本地文件不会阻塞太久，放在 detached 后台任务中。
        let sem = DispatchSemaphore(value: 0)
        var title = ""
        var artist = ""
        var album = ""
        var artwork: UIImage?
        var lyricsText: String?

        Task.detached {
            var metadata: [AVMetadataItem] = []
            do {
                // commonMetadata 不含 MP3 的 USLT 歌词，需合并全部 metadata
                let all = try await asset.load(.metadata)
                let common = try await asset.load(.commonMetadata)
                var seen: [String] = []
                metadata = common
                for item in all {
                    let k = "\(item.commonKey?.rawValue ?? "")-\(item.identifier.map { String(describing: $0) } ?? "")"
                    if !seen.contains(k) { metadata.append(item); seen.append(k) }
                }
            } catch { sem.signal(); return }
            for item in metadata {
                let key = item.commonKey?.rawValue ?? ""
                // 也识别歌词专用 identifier（©lyr）
                let idKey = item.identifier.map { String(describing: $0) } ?? ""
                let value: Any?
                do { value = try await item.load(.value) } catch { continue }
                switch key {
                case "title":
                    title = (value as? String) ?? ""
                case "artist":
                    artist = (value as? String) ?? ""
                case "albumName":
                    album = (value as? String) ?? ""
                case "artwork":
                    if let data = value as? Data {
                        artwork = UIImage(data: data)
                    } else if let data = value as? NSData {
                        artwork = UIImage(data: data as Data)
                    }
                default:
                    break
                }
                // 内嵌歌词：common key "lyrics" 或 identifier 包含 lyr
                if key == "lyrics" || idKey.contains("lyr"), let s = value as? String {
                    lyricsText = s
                }
            }
            sem.signal()
        }
        sem.wait()

        // 若文件内没有歌词，尝试读取同目录同名 .lrc 文件
        if lyricsText == nil {
            let lrcURL = url.deletingPathExtension().appendingPathExtension("lrc")
            lyricsText = try? String(contentsOf: lrcURL, encoding: .utf8)
        }
        let lyrics = LyricsParser.parse(lyricsText ?? "")

        let duration: TimeInterval = {
            let sem = DispatchSemaphore(value: 0)
            var result: TimeInterval = 0
            Task.detached {
                do {
                    let d = try await asset.load(.duration)
                    result = d.seconds
                } catch {
                    result = 0
                }
                sem.signal()
            }
            sem.wait()
            return result
        }()

        return Song(
            id: url.path,
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            url: url,
            artwork: artwork,
            lyrics: lyrics
        )
    }
}
