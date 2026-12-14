//
//  ClickWheelView.swift
//  RetroPlayer
//
//  iPod Classic Click Wheel：外圈沿圆周滑动滚动/调节进度，
//  MENU=返回，中键=播放，下=上一首/下一首。
//  性能要点：拖拽过程中的角度状态用普通变量（非 @State），
//  避免手指每移动 1 像素就触发 SwiftUI 整页重建。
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

    @State private var pressedButton: String?
    // 拖拽中间量不用 @State：手势的 onChanged 每秒调用几十次，
    // 若写成 @State 会让整个轮盘视图每帧重建，这是卡顿的主因。
    private var angleState = AngleState()
    private let feedback = UIImpactFeedbackGenerator(style: .light)

    /// 用引用类型持有可变角度，绕过 @State 的重绘开销
    private final class AngleState {
        var last: Double?
        var accumulated: Double = 0
    }

    init(onMenu: @escaping () -> Void,
         onCenter: @escaping () -> Void,
         onPrevious: @escaping () -> Void,
         onNext: @escaping () -> Void,
         onScroll: ((Int) -> Void)? = nil) {
        self.onMenu = onMenu
        self.onCenter = onCenter
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onScroll = onScroll
    }

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                // 外圈（可滑动）
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(white: 0.98), Color(white: 0.88), Color(white: 0.8)],
                            center: .center,
                            startRadius: s * 0.2,
                            endRadius: s * 0.5
                        )
                    )
                    .overlay(Circle().stroke(Color(white: 0.62), lineWidth: 1))
                    .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
                    .gesture(
                        DragGesture(minimumDistance: 1)
                            .onChanged { value in
                                let center = CGPoint(x: s / 2, y: s / 2)
                                let angle = atan2(value.location.y - center.y,
                                                  value.location.x - center.x) * 180 / .pi
                                if let last = angleState.last {
                                    var delta = angle - last
                                    if delta > 180 { delta -= 360 }
                                    if delta < -180 { delta += 360 }
                                    angleState.accumulated += delta
                                    let steps = Int(angleState.accumulated / 16)
                                    if steps != 0 {
                                        angleState.accumulated -= Double(steps) * 16
                                        onScroll?(steps)
                                        feedback.impactOccurred()
                                    }
                                }
                                angleState.last = angle
                            }
                            .onEnded { _ in
                                angleState.last = nil
                                angleState.accumulated = 0
                            }
                    )

                // 内圈：略微凹陷的视觉效果
                Circle()
                    .fill(Color(white: 0.97))
                    .frame(width: s * 0.57, height: s * 0.57)
                    .overlay(
                        Circle().stroke(
                            LinearGradient(colors: [.white, Color(white: 0.6)],
                                           startPoint: .top, endPoint: .bottom),
                            lineWidth: 1.5
                        )
                    )
                    .shadow(color: .black.opacity(0.1), radius: 4, y: 2)

                // MENU
                wheelButton(label: "MENU", systemImage: nil, s: s, y: -s * 0.29, key: "menu", action: onMenu)

                // 上一首 / 下一首
                wheelButton(label: nil, systemImage: "backward.fill", s: s, x: -s * 0.14, y: s * 0.29, key: "prev", action: onPrevious)
                wheelButton(label: nil, systemImage: "forward.fill", s: s, x: s * 0.14, y: s * 0.29, key: "next", action: onNext)

                // 中央播放键
                Button(action: onCenter) {
                    Circle()
                        .fill(
                            LinearGradient(colors: [.white, Color(white: 0.93)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: s * 0.28, height: s * 0.28)
                        .overlay(Circle().stroke(Color(white: 0.68), lineWidth: 1))
                        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                        .scaleEffect(pressedButton == "center" ? 0.96 : 1)
                }
                .buttonStyle(.plain)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in pressedButton = "center" }
                        .onEnded { _ in pressedButton = nil }
                )
            }
            .frame(width: s, height: s)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func wheelButton(label: String?, systemImage: String?, s: CGFloat,
                             x: CGFloat = 0, y: CGFloat, key: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: {
            feedback.impactOccurred()
            action()
        }) {
            ZStack {
                if let label {
                    Text(label)
                        .font(.system(size: max(9, 15), weight: .semibold))
                        .foregroundStyle(.black.opacity(0.72))
                }
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15))
                        .foregroundStyle(.black.opacity(0.68))
                }
            }
            .frame(width: 46, height: 30)
            .contentShape(Rectangle())
            .scaleEffect(pressedButton == key ? 0.94 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressedButton = key }
                .onEnded { _ in pressedButton = nil }
        )
        .position(x: s / 2 + x, y: s / 2 + y)
    }
}
