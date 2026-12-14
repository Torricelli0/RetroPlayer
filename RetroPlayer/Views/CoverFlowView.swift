//
//  CoverFlowView.swift
//  RetroPlayer
//
//  iPod Classic 风格的 Cover Flow：3D 旋转封面，中心封面可点击播放。
//  保留上一版的饱满布局（中心 ±4 张、紧凑间距、大阴影），
//  同时保留缩略图缓存与彩色占位封面，避免全灰显得单调。
//

import SwiftUI

struct CoverFlowView: View {
    let songs: [Song]
    @Binding var selection: Int
    var onSelect: ((Song) -> Void)?

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let cardW = min(width * 0.46, 210)
            let spacing = cardW * 0.78

            ZStack {
                ForEach(songs.indices, id: \.self) { index in
                    let offset = index - selection
                    if abs(offset) <= 4 {
                        let x = CGFloat(offset) * spacing
                        let isCenter = offset == 0
                        let scale: CGFloat = isCenter ? 1.0 : max(0.55, 1.0 - 0.13 * CGFloat(abs(offset)))
                        let angle: Double = Double(-min(max(offset, -3), 3)) * 58
                        let edgeOpacity: Double = abs(offset) >= 3 ? 0.45 : 1.0

                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                selection = index
                            }
                            if isCenter, let onSelect { onSelect(songs[index]) }
                        } label: {
                            CoverCard(song: songs[index], isCenter: isCenter)
                                .frame(width: cardW, height: cardW)
                                .scaleEffect(scale)
                                .rotation3DEffect(
                                    .degrees(angle),
                                    axis: (x: 0, y: 1, z: 0),
                                    anchor: .center,
                                    anchorZ: 0,
                                    perspective: 0.8
                                )
                                .opacity(edgeOpacity)
                                .shadow(color: .black.opacity(isCenter ? 0.45 : 0.25),
                                        radius: isCenter ? 18 : 10,
                                        y: isCenter ? 10 : 5)
                                .zIndex(Double(10 - abs(offset)))
                        }
                        .buttonStyle(.plain)
                        .position(x: width / 2 + x, y: height / 2)
                        .animation(.spring(response: 0.4, dampingFraction: 0.82), value: selection)
                    }
                }
            }
            .clipped()
        }
    }
}

private struct CoverCard: View {
    let song: Song
    let isCenter: Bool

    /// 无封面时的配色，按歌曲 id 稳定选择，让每首歌颜色不同
    private static let palettes: [[Color]] = [
        [Color(red: 0.20, green: 0.42, blue: 0.85), Color(red: 0.48, green: 0.28, blue: 0.78)],
        [Color(red: 0.92, green: 0.42, blue: 0.30), Color(red: 0.72, green: 0.18, blue: 0.36)],
        [Color(red: 0.16, green: 0.58, blue: 0.55), Color(red: 0.10, green: 0.34, blue: 0.42)],
        [Color(red: 0.85, green: 0.55, blue: 0.18), Color(red: 0.62, green: 0.28, blue: 0.20)],
        [Color(red: 0.42, green: 0.36, blue: 0.78), Color(red: 0.20, green: 0.18, blue: 0.46)],
        [Color(red: 0.30, green: 0.62, blue: 0.38), Color(red: 0.12, green: 0.36, blue: 0.30)]
    ]

    private var fallbackGradient: [Color] {
        let raw = song.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return Self.palettes[abs(raw) % Self.palettes.count]
    }

    var body: some View {
        ZStack {
            if let art = CoverThumbnailCache.shared.thumbnail(for: song) {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(colors: fallbackGradient,
                               startPoint: .topLeading,
                               endPoint: .bottomTrailing)
                // 斜向光泽，模拟唱片封面的反光
                LinearGradient(colors: [.white.opacity(0.22), .clear, .white.opacity(0.06)],
                               startPoint: .topLeading,
                               endPoint: .bottomTrailing)
                Image(systemName: "music.note")
                    .font(.system(size: 46, weight: .light))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: isCenter ? 8 : 5))
        .overlay(
            RoundedRectangle(cornerRadius: isCenter ? 8 : 5)
                .stroke(.white.opacity(isCenter ? 0.25 : 0.1), lineWidth: 1)
        )
    }
}

/// 缩略图缓存：把大封面一次性缩到 420×420，避免 3D 动画每帧重复解码原图。
private final class CoverThumbnailCache {
    static let shared = CoverThumbnailCache()
    private var cache: [String: UIImage] = [:]

    func thumbnail(for song: Song) -> UIImage? {
        if let cached = cache[song.id] { return cached }
        guard let art = song.artwork else { return nil }
        let target = CGSize(width: 420, height: 420)
        let renderer = UIGraphicsImageRenderer(size: target)
        let thumb = renderer.image { _ in
            art.draw(in: CGRect(origin: .zero, size: target))
        }
        cache[song.id] = thumb
        return thumb
    }
}
