//
//  MistCover.swift
//  KnowledgeBase
//
//  spec 110 — 答えにかかる霧。指でなぞった所から晴れ、ある程度晴れたら全部消える。
//

import SwiftUI

/// なぞった範囲を粗い升目で数える (描画とは独立にテストできる)。
nonisolated struct MistGrid: Equatable, Sendable {
    static let clearRatio = 0.42
    private(set) var columns = 14, rows = 6
    private(set) var wiped: Set<Int> = []

    var ratio: Double { Double(wiped.count) / Double(columns * rows) }
    var isClear: Bool { ratio >= Self.clearRatio }

    /// 升は筆より小さく保つ (大きな文字でカードが高くなっても、なぞった分が必ず数えられる)。
    private mutating func fit(_ size: CGSize, _ radius: CGFloat) {
        let c = max(8, Int((size.width / radius).rounded(.up))), r = max(4, Int((size.height / radius).rounded(.up)))
        if c != columns || r != rows { columns = c; rows = r; wiped = [] }
    }

    mutating func wipe(at p: CGPoint, radius: CGFloat, in size: CGSize) {
        guard size.width > 0, size.height > 0, radius > 0 else { return }
        fit(size, radius)
        let w = size.width / CGFloat(columns), h = size.height / CGFloat(rows)
        for r in 0..<rows {
            for c in 0..<columns {
                let dx = (CGFloat(c) + 0.5) * w - p.x, dy = (CGFloat(r) + 0.5) * h - p.y
                if dx * dx + dy * dy <= radius * radius { wiped.insert(r * columns + c) }
            }
        }
    }
}

struct MistCover: View {
    let onClear: () -> Void

    @State private var strokes: [[CGPoint]] = []
    @State private var grid = MistGrid()
    /// いま引いている線の始点。中断されても次の線とつながらない。
    @State private var strokeStart: CGPoint?
    @Environment(\.colorScheme) private var scheme

    private let brush: CGFloat = 58

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Canvas { ctx, size in
                    let p = SansuiPalette.of(scheme)
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(SansuiPalette.color(p.skyTop)))
                    if scheme == .dark { ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(0.10))) }
                    // 横に流れる霧の帯
                    var rng = SeededRandom(11)
                    for _ in 0..<9 {
                        let w = size.width * CGFloat.random(in: 0.5...1.0, using: &rng)
                        let h = CGFloat.random(in: 16...34, using: &rng)
                        let rect = CGRect(x: CGFloat.random(in: -0.2...0.6, using: &rng) * size.width,
                                          y: CGFloat.random(in: 0...1, using: &rng) * size.height - h / 2, width: w, height: h)
                        ctx.drawLayer { l in
                            l.addFilter(.blur(radius: 10))
                            l.fill(Path(ellipseIn: rect), with: .color(.white.opacity(scheme == .dark ? 0.16 : 0.55)))
                        }
                    }
                    // なぞった所を消す
                    ctx.blendMode = .destinationOut
                    ctx.addFilter(.blur(radius: 5))
                    for s in strokes {
                        var path = Path()
                        path.addLines(s.count == 1 ? [s[0], CGPoint(x: s[0].x + 0.1, y: s[0].y)] : s)
                        ctx.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: brush, lineCap: .round, lineJoin: .round))
                    }
                }
                .compositingGroup()
                if strokes.isEmpty {
                    Label("sansui.mist.hint", systemImage: "hand.draw")
                        .font(.body.weight(.medium))
                        .foregroundStyle(DS.Color.sumiInk)
                        .padding(DS.Spacing.xl)
                        .multilineTextAlignment(.center)
                }
            }
            #if DEBUG
            // ストア用の撮影: 払っている途中を見せる
            .onAppear {
                guard ScreenshotDemo.isEnabled, ScreenshotDemo.screen == .quiz else { return }
                strokes = [(0...20).map { i in
                    let t = CGFloat(i) / 20
                    return CGPoint(x: geo.size.width * 0.72 * t, y: 34 + 5 * sin(t * 7))
                }]
            }
            #endif
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { v in
                        if strokeStart != v.startLocation { strokes.append([]); strokeStart = v.startLocation }
                        let last = strokes[strokes.count - 1].last
                        strokes[strokes.count - 1].append(v.location)
                        // 速くなぞっても途中が抜けないよう、点の間も数える
                        let from = last ?? v.location
                        let steps = max(1, Int(hypot(v.location.x - from.x, v.location.y - from.y) / 12))
                        for i in 1...steps {
                            let t = CGFloat(i) / CGFloat(steps)
                            grid.wipe(at: CGPoint(x: from.x + (v.location.x - from.x) * t, y: from.y + (v.location.y - from.y) * t),
                                      radius: brush / 2, in: geo.size)
                        }
                        if grid.isClear { onClear() }
                    }
                    .onEnded { _ in strokeStart = nil }
            )
        }
        .accessibilityHidden(true)   // 読み上げ・スイッチ操作では「答えを見る」を使う
    }
}
