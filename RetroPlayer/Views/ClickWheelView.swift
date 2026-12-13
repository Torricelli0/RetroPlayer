//
//  ClickWheelView.swift
//  RetroPlayer
//
//  iPod Classic Click Wheel：外圈沿圆周滑动滚动/调节进度，
//  上=MENU，中=播放/暂停，下=上一首/下一首。
//

import SwiftUI
import UIKit

struct ClickWheelView: View {
    var onMenu: () -> Void
    var onCenter: () -> Void
    var onPrevious: () -> Void
    var onNext: () -> Void
    /// 外圈滑动：正值顺时针，负值逆时针
    var onScroll: ((Int) -> Void)?

    @State private var lastAngle: Double?
    @State private var accumulated: Double = 0
    @State private var size: CGFloat = 280

    private let feedback = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                // 外圈（可滑动）
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.93), Color(white: 0.82)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(Circle().stroke(Color(white: 0.65), lineWidth: 1))
                    .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                    .gesture(
                        DragGesture(minimumDistance: 2)
                            .onChanged { value in
                                let center = CGPoint(x: s / 2, y: s / 2)
                                let dx = value.location.x - center.x
                                let dy = value.location.y - center.y
                                let angle = atan2(dy, dx) * 180 / .pi

                                if let last = lastAngle {
                                    var delta = angle - last
                                    if delta > 180 { delta -= 360 }
                                    if delta < -180 { delta += 360 }
                                    accumulated += delta
                                    let steps = Int(accumulated / 14)
                                    if steps != 0 {
                                        accumulated -= Double(steps) * 14
                                        onScroll?(steps)
                                        feedback.impactOccurred()
                                    }
                                }
                                lastAngle = angle
                            }
                            .onEnded { _ in
                                lastAngle = nil
                                accumulated = 0
                            }
                    )

                // 内圈凹陷
                Circle()
                    .fill(Color(white: 0.97))
                    .frame(width: s * 0.58, height: s * 0.58)
                    .overlay(Circle().stroke(Color(white: 0.72), lineWidth: 1))
                    .shadow(color: .black.opacity(0.12), radius: 3, y: 1)

                // MENU
                wheelButton(label: "MENU", systemImage: nil, y: -s * 0.29, action: onMenu)

                // 上一首 / 下一首
                wheelButton(label: nil, systemImage: "backward.fill", x: -s * 0.14, y: s * 0.29, action: onPrevious)
                wheelButton(label: nil, systemImage: "forward.fill", x: s * 0.14, y: s * 0.29, action: onNext)

                // 中央播放键
                Button(action: onCenter) {
                    Circle()
                        .fill(Color(white: 0.99))
                        .frame(width: s * 0.29, height: s * 0.29)
                        .overlay(Circle().stroke(Color(white: 0.7), lineWidth: 1))
                        .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                }
                .buttonStyle(.plain)
            }
            .frame(width: s, height: s)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .onAppear { size = s }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func wheelButton(label: String?, systemImage: String?, x: CGFloat = 0, y: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: {
            feedback.impactOccurred()
            action()
        }) {
            ZStack {
                if let label {
                    Text(label)
                        .font(.system(size: max(9, size * 0.037), weight: .semibold))
                        .foregroundStyle(.black.opacity(0.75))
                }
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: max(11, size * 0.05)))
                        .foregroundStyle(.black.opacity(0.7))
                }
            }
            .frame(width: size * 0.16, height: size * 0.12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: size / 2 + x, y: size / 2 + y)
    }
}
