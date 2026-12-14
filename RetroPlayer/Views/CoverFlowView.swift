//
//  CoverFlowView.swift
//  RetroPlayer
//
//  iPod Classic 风格的 Cover Flow：3D 旋转封面，中心封面可点击播放。
//  性能要点：只渲染中心附近 3 张；封面缩略图预生成并缓存，
//  避免 3D 动画每帧都解码原始大图导致掉帧。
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
            let spacing = cardW * 0.9

            ZStack {
                ForEach(songs.indices, id: \.self) { index in
                    let offset = index - selection
                    // 只渲染中心 ±1 张，其余用淡出的小卡片暗示，大幅减少每帧合成开销
                    if abs(offset) <= 2 {
                        let x = CGFloat(offset) * spacing
                        let isCenter = offset == 0
                        let scale: CGFloat = isCenter ? 1.0 : 0.78
                        let angle: Double = Double(-offset) * 62
                        let opacity: Double = abs(offset) == 2 ? 0.35 : 1.0

                        Button {
                            if isCenter {
                                onSelect?(songs[index])
                            } else {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                    selection = index
                                }
                            }
                        } label: {
                            CoverCard(song: songs[index], isCenter: isCenter)
                                .frame(width: cardW, height: cardW)
                                .scaleEffect(scale)
                                .rotation3DEffect(
                                    .degrees(angle),
                                    axis: (x: 0, y: 1, z: 0),
                                    perspective: 0.7
                                )
                                .opacity(opacity)
                                .shadow(color: .black.opacity(isCenter ? 0.35 : 0.18),
                                        radius: isCenter ? 12 : 6, y: isCenter ? 6 : 3)
                                .zIndex(Double(10 - abs(offset)))
                        }
                        .buttonStyle(.plain)
                        .position(x: width / 2 + x, y: height / 2)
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

    var body: some View {
        ZStack {
            if let art = CoverThumbnailCache.shared.thumbnail(for: song) {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [Color.gray.opacity(0.5), Color.gray.opacity(0.25)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                Image(systemName: "music.note")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: isCenter ? 8 : 5))
        .overlay(
            RoundedRectangle(cornerRadius: isCenter ? 8 : 5)
                .stroke(.white.opacity(isCenter ? 0.3 : 0.12), lineWidth: 1)
        )
    }
}

/// 缩略图缓存：把大封面一次性缩到 420×420，避免每帧重复解码原图。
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
