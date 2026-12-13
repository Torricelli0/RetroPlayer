//
//  CoverFlowView.swift
//  RetroPlayer
//
//  iPod Classic 风格的 Cover Flow：3D 旋转封面，中心封面可点击播放，
//  左右滑动或 Click Wheel 外圈切换。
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
            let cardH = cardW
            let spacing = cardW * 0.78

            ZStack {
                ForEach(songs.indices, id: \.self) { index in
                    let offset = index - selection
                    // 只渲染附近几张，避免offscreen过多
                    if abs(offset) <= 4 {
                        let x = CGFloat(offset) * spacing
                        let isCenter = offset == 0
                        let scale: CGFloat = isCenter ? 1.0 : max(0.55, 1.0 - 0.13 * CGFloat(abs(offset)))
                        let angle: Double = Double(-min(max(offset, -3), 3)) * 58

                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                selection = index
                            }
                            if isCenter, let onSelect { onSelect(songs[index]) }
                        } label: {
                            CoverCard(song: songs[index], isCenter: isCenter)
                                .frame(width: cardW, height: cardH)
                                .scaleEffect(scale)
                                .rotation3DEffect(
                                    .degrees(angle),
                                    axis: (x: 0, y: 1, z: 0),
                                    anchor: .center,
                                    anchorZ: 0,
                                    perspective: 0.8
                                )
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

    var body: some View {
        ZStack {
            if let art = song.artwork {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFill()
            } else {
                // 无封面时生成一张渐变占位图
                LinearGradient(
                    colors: [.gray.opacity(0.55), .gray.opacity(0.25)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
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
