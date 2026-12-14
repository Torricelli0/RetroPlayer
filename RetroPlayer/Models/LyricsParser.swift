//
//  LyricsParser.swift
//  RetroPlayer
//
//  解析 LRC 歌词：支持标准 [mm:ss.xx] 时间戳，以及多个时间戳叠加一行。
//

import Foundation

struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let time: TimeInterval
    let text: String
}

enum LyricsParser {
    /// 解析 lrc 字符串，返回按时间排序的歌词行。
    static func parse(_ lrc: String) -> [LyricLine] {
        var lines: [LyricLine] = []

        // 匹配所有 [mm:ss.xx] 或 [mm:ss] 时间戳（一行可能有多个）
        let pattern = #"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]"#
        let regex = try? NSRegularExpression(pattern: pattern)

        for rawLine in lrc.split(separator: "\n") {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            guard let regex else { break }

            let nsRange = NSRange(line.startIndex..., in: line)
            let matches = regex.matches(in: line, range: nsRange)
            guard !matches.isEmpty else { continue }

            // 歌词正文 = 去掉所有时间戳后的剩余内容
            var text = line
            for match in matches.reversed() {
                if let range = Range(match.range, in: text) {
                    text.removeSubrange(range)
                }
            }
            text = text.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }

            for match in matches {
                guard let minR = Range(match.range(at: 1), in: line),
                      let secR = Range(match.range(at: 2), in: line) else { continue }
                let minutes = Double(line[minR]) ?? 0
                let seconds = Double(line[secR]) ?? 0
                var fraction = 0.0
                if match.range(at: 3).location != NSNotFound,
                   let fracR = Range(match.range(at: 3), in: line) {
                    let fracStr = line[fracR]
                    fraction = (Double(fracStr) ?? 0) / pow(10, Double(fracStr.count))
                }
                let time = minutes * 60 + seconds + fraction
                lines.append(LyricLine(time: time, text: text))
            }
        }

        return lines.sorted { $0.time < $1.time }
    }

    /// 把歌词行序列化回 LRC 文本，用于缓存到磁盘。
    static func serialize(_ lines: [LyricLine]) -> String {
        lines.map { line in
            let total = Int(line.time)
            let min = total / 60
            let sec = total % 60
            let centi = Int((line.time - Double(total)) * 100)
            return String(format: "[%02d:%02d.%02d]%@", min, sec, centi, line.text)
        }.joined(separator: "\n")
    }

    /// 根据当前播放时间找到应该高亮的歌词行索引。
    static func index(at time: TimeInterval, in lines: [LyricLine]) -> Int? {
        guard !lines.isEmpty else { return nil }
        var result: Int?
        for (i, line) in lines.enumerated() {
            if time >= line.time - 0.3 { result = i } else { break }
        }
        return result
    }
}
