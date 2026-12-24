//
//  SansuiLandscape.swift
//  KnowledgeBase
//
//  spec 109 — トピックを山、思い出せた回数 (0〜5) を墨の濃さで描く山水。
//  形は ID から決まる種で描くので、起動し直しても同じ山になる (hashValue は起動ごとに変わるため使わない)。
//

import SwiftUI

nonisolated struct SansuiMountain: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let level: Int
    let articleCount: Int
    var isSample = false
}

/// 再現できる擬似乱数 (SplitMix64)。
nonisolated struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed }
    init(_ text: String) {
        var h: UInt64 = 14695981039346656037
        for b in text.utf8 { h ^= UInt64(b); h = h &* 1099511628211 }
        state = h
    }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

nonisolated struct SansuiPalette: Sendable {
    typealias RGB = (r: Double, g: Double, b: Double)
    let skyTop, skyBottom, moon, pale, dark, far, tree: RGB

    static let light = SansuiPalette(
        skyTop: (0.70, 0.77, 0.84), skyBottom: (0.969, 0.961, 0.941), moon: (1, 0.995, 0.97),
        pale: (0.77, 0.81, 0.84), dark: (0.07, 0.14, 0.23), far: (0.72, 0.78, 0.83), tree: (0.05, 0.10, 0.16))
    static let night = SansuiPalette(
        skyTop: (0.04, 0.09, 0.15), skyBottom: (0.12, 0.19, 0.26), moon: (0.95, 0.92, 0.82),
        pale: (0.19, 0.26, 0.33), dark: (0.73, 0.83, 0.92), far: (0.13, 0.20, 0.28), tree: (0.89, 0.93, 0.97))

    static func of(_ scheme: ColorScheme) -> SansuiPalette { scheme == .dark ? night : light }

    static func color(_ c: RGB) -> Color { Color(red: c.r, green: c.g, blue: c.b) }
    func ink(_ level: Double) -> Color {
        let t = 0.08 + min(5, max(0, level)) * 0.18
        return Color(red: pale.r + (dark.r - pale.r) * t, green: pale.g + (dark.g - pale.g) * t, blue: pale.b + (dark.b - pale.b) * t)
    }
}

struct SansuiLandscape: View {
    let mountains: [SansuiMountain]
    /// 名前を出す山の ID。nil なら全部。
    var namedIDs: Set<String>? = nil
    /// 月の高さ (0 = 上端)。ステータスバーの下まで描く画面では下げる。
    var moonY: Double = 0.17
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let slots = Self.slots(mountains)
            ZStack(alignment: .topLeading) {
                SansuiBackdrop(palette: .of(scheme), moonY: moonY).zIndex(-2)
                ForEach(slots, id: \.mountain.id) { slot in
                    SansuiPeak(slot: slot, level: Double(slot.mountain.level), palette: .of(scheme))
                        .zIndex(-slot.height)
                }
                SansuiWater(palette: .of(scheme)).zIndex(2)
                ForEach(slots.filter { namedIDs?.contains($0.mountain.id) ?? true }, id: \.mountain.id) { slot in
                    label(slot, size: size).zIndex(3)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
    }

    private func label(_ slot: Slot, size: CGSize) -> some View {
        let width = max(54, size.width / CGFloat(max(1, mountains.count)) * 0.98)
        let peak = size.height * (0.86 - slot.height * 0.72)
        let x = min(size.width - width / 2 - 2, max(width / 2 + 2, size.width * slot.x))
        return Text(slot.mountain.name)
            .font(.caption2.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .foregroundStyle(DS.Color.sumiInk)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .multilineTextAlignment(.center)
            .shadow(color: SansuiPalette.color(SansuiPalette.of(scheme).skyBottom), radius: 2)
            .shadow(color: SansuiPalette.color(SansuiPalette.of(scheme).skyBottom), radius: 2)
            .frame(width: width, height: 32, alignment: .bottom)
            .position(x: x, y: max(18, peak - 22))
    }

    private var accessibilityText: String {
        mountains.filter { namedIDs?.contains($0.id) ?? true }
            .map { String(format: String(localized: "sansui.a11y.level"), $0.name, $0.level) }
            .joined(separator: ", ")
    }

    // MARK: 配置

    struct Slot: Equatable {
        let mountain: SansuiMountain
        let x: Double
        let height: Double
        let width: Double
    }

    /// 並びは ID の種で固定 (濃さや記事数が変わっても山は動かない)。
    static func slots(_ mountains: [SansuiMountain]) -> [Slot] {
        let n = Double(max(1, mountains.count))
        func key(_ m: SansuiMountain) -> UInt64 { var r = SeededRandom(m.id); return r.next() }
        return mountains.sorted { key($0) < key($1) }.enumerated().map { i, m in
            var r = SeededRandom(m.id + "#slot")
            let grown = min(1, log(1 + Double(m.articleCount)) / log(16))
            return Slot(
                mountain: m,
                x: (Double(i) + 0.5 + (r.unit() - 0.5) * 0.18) / n,
                height: min(0.92, 0.42 + grown * 0.36 + r.unit() * 0.14),
                width: min(0.42, 0.98 / n))
        }
    }
}

private struct SansuiBackdrop: View {
    let palette: SansuiPalette
    let moonY: Double
    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)
            ctx.fill(Path(rect), with: .linearGradient(
                Gradient(colors: [SansuiPalette.color(palette.skyTop), SansuiPalette.color(palette.skyBottom)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.9)))
            let r = min(size.width * 0.05, size.height * 0.1) + 4
            ctx.fill(Path(ellipseIn: CGRect(x: size.width * 0.72 - r, y: size.height * moonY - r, width: r * 2, height: r * 2)),
                     with: .color(SansuiPalette.color(palette.moon)))
            let base = size.height * 0.86
            for (h, seed, opacity) in [(0.34, UInt64(41), 0.4), (0.24, UInt64(57), 0.7)] {
                var rng = SeededRandom(seed)
                var p = Path()
                p.move(to: CGPoint(x: 0, y: base))
                var prev = CGPoint(x: 0, y: base - size.height * h * 0.6)
                p.addLine(to: prev)
                for k in 1...12 {
                    let next = CGPoint(x: size.width * Double(k) / 12, y: base - size.height * h * (0.4 + rng.unit() * 0.6))
                    let mid = (prev.x + next.x) / 2
                    p.addCurve(to: next, control1: CGPoint(x: mid, y: prev.y), control2: CGPoint(x: mid, y: next.y))
                    prev = next
                }
                p.addLine(to: CGPoint(x: size.width, y: base))
                p.closeSubpath()
                ctx.fill(p, with: .color(SansuiPalette.color(palette.far).opacity(opacity)))
            }
        }
    }
}

private struct SansuiWater: View {
    let palette: SansuiPalette
    var body: some View {
        Canvas { ctx, size in
            let line = SansuiPalette.color(palette.dark).opacity(0.4)
            for (x, y, w) in [(0.05, 0.90, 0.14), (0.25, 0.95, 0.10), (0.58, 0.91, 0.14), (0.79, 0.96, 0.12)] {
                var p = Path()
                p.move(to: CGPoint(x: size.width * x, y: size.height * y))
                p.addLine(to: CGPoint(x: size.width * (x + w), y: size.height * y))
                ctx.stroke(p, with: .color(line), lineWidth: 1)
            }
            let b = CGPoint(x: size.width * 0.45, y: size.height * 0.94)
            let s = min(14, size.height * 0.05)
            var hull = Path()
            hull.move(to: CGPoint(x: b.x - s, y: b.y - s * 0.2))
            hull.addQuadCurve(to: CGPoint(x: b.x + s, y: b.y - s * 0.2), control: CGPoint(x: b.x, y: b.y + s * 0.4))
            hull.addLine(to: CGPoint(x: b.x + s * 0.7, y: b.y + s * 0.25))
            hull.addLine(to: CGPoint(x: b.x - s * 0.7, y: b.y + s * 0.25))
            hull.closeSubpath()
            ctx.fill(hull, with: .color(SansuiPalette.color(palette.tree)))
            var mast = Path()
            mast.move(to: b)
            mast.addLine(to: CGPoint(x: b.x, y: b.y - s * 0.95))
            mast.addLine(to: CGPoint(x: b.x + s * 0.5, y: b.y - s * 0.2))
            ctx.stroke(mast, with: .color(SansuiPalette.color(palette.tree)), lineWidth: 1.2)
        }
        .accessibilityHidden(true)
    }
}

/// 山 1 座。`level` を補間して、濃くなる様子と松が増える様子を動かす。
private struct SansuiPeak: View, @MainActor Animatable {
    let slot: SansuiLandscape.Slot
    var level: Double
    let palette: SansuiPalette

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    var body: some View {
        Canvas { ctx, size in
            var rng = SeededRandom(slot.mountain.id)
            let base = size.height * 0.86
            let half = max(size.width * slot.width, 44)
            let peakH = size.height * slot.height * 0.72
            let cx = size.width * slot.x
            let n = 44
            var pts: [CGPoint] = []
            for k in 0...n {
                let u = Double(k) / Double(n) * 2 - 1
                let e = pow(cos(u * .pi / 2), 1.5) * (1 - 0.32 * pow(abs(u), 0.6))
                let j = k == n / 2 ? 0.02 : (rng.unit() - 0.5) * 0.075 * (1 - abs(u))
                pts.append(CGPoint(x: cx + u * half, y: base - peakH * max(0, e + j)))
            }
            var shape = Path()
            shape.addLines(pts)
            shape.closeSubpath()
            let ink = palette.ink(level)
            let tree = SansuiPalette.color(palette.tree)
            let top = pts[n / 2]
            ctx.fill(shape, with: .linearGradient(
                Gradient(stops: [.init(color: ink, location: 0), .init(color: ink.opacity(0.92), location: 0.5), .init(color: ink.opacity(0.15), location: 1)]),
                startPoint: CGPoint(x: 0, y: top.y), endPoint: CGPoint(x: 0, y: base)))

            var inner = ctx
            inner.clip(to: shape)
            let drop = base - top.y
            var shade = Path()
            shade.addLines([top, CGPoint(x: pts[27].x, y: top.y + drop * 0.3), CGPoint(x: pts[25].x, y: top.y + drop * 0.5),
                            CGPoint(x: pts[31].x, y: base), CGPoint(x: pts[n].x, y: base), CGPoint(x: pts[n].x, y: top.y)])
            shade.closeSubpath()
            inner.fill(shade, with: .color(tree.opacity(0.05 + level * 0.03)))
            for _ in 0..<12 {
                let q = pts[8 + Int(rng.unit() * 28)]
                let len = (base - q.y) * (0.18 + rng.unit() * 0.35)
                let lean = (q.x - top.x) * 0.22
                var s = Path()
                s.move(to: CGPoint(x: q.x, y: q.y + 3))
                s.addQuadCurve(to: CGPoint(x: q.x + lean, y: q.y + 3 + len), control: CGPoint(x: q.x + lean * 0.2 + 3, y: q.y + 3 + len / 2))
                inner.stroke(s, with: .color(tree.opacity(0.08 + level * 0.055)), style: StrokeStyle(lineWidth: 0.7 + rng.unit(), lineCap: .round))
            }

            // 松: 濃さ 1 につき 3 本
            let order = [13, 31, 16, 29, 11, 33, 18, 27, 14, 32, 10, 34, 17, 30, 12]
            let unit = min(1.2, max(0.55, size.height / 280))
            for k in 0..<min(order.count, Int((level * 3).rounded())) {
                let q = pts[order[k]]
                let s = (5 + rng.unit() * 4) * unit
                var p = Path()
                p.move(to: CGPoint(x: q.x, y: q.y + 2)); p.addLine(to: CGPoint(x: q.x, y: q.y - s * 1.5))
                for (w, y) in [(0.6, 0.45), (0.42, 0.95), (0.2, 1.4)] {
                    p.move(to: CGPoint(x: q.x - s * w, y: q.y - s * y)); p.addLine(to: CGPoint(x: q.x + s * w, y: q.y - s * y))
                }
                ctx.stroke(p, with: .color(tree), style: StrokeStyle(lineWidth: 1.6 * unit, lineCap: .round))
            }
            // 描き上がった山には庵
            if level > 4.5 {
                let q = pts[25], s = 10 * unit
                var h = Path()
                h.addLines([CGPoint(x: q.x - s, y: q.y - s), CGPoint(x: q.x, y: q.y - s * 1.8), CGPoint(x: q.x + s, y: q.y - s)])
                h.closeSubpath()
                h.addRect(CGRect(x: q.x - s * 0.6, y: q.y - s, width: s * 1.2, height: s + 3))
                ctx.fill(h, with: .color(tree))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 写真のない記事に使う小さな墨絵。灰色の仮アイコンの代わり。
struct SansuiThumbnail: View {
    let seed: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { ctx, size in
            var rng = SeededRandom(seed)
            let p = SansuiPalette.of(scheme)
            let skies: [SansuiPalette.RGB] = scheme == .dark
                ? [(0.10, 0.16, 0.23), (0.15, 0.14, 0.13), (0.10, 0.17, 0.17), (0.18, 0.14, 0.12)]
                : [(0.74, 0.80, 0.86), (0.85, 0.83, 0.79), (0.76, 0.83, 0.81), (0.89, 0.82, 0.74)]
            let sky = skies[Int(rng.unit() * 4) % 4]
            let rect = CGRect(origin: .zero, size: size)
            ctx.fill(Path(rect), with: .linearGradient(
                Gradient(colors: [SansuiPalette.color(sky), SansuiPalette.color(p.skyBottom)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            let r = size.height * 0.11
            let mx = size.width * (0.2 + rng.unit() * 0.6), my = size.height * (0.2 + rng.unit() * 0.1)
            ctx.fill(Path(ellipseIn: CGRect(x: mx - r, y: my - r, width: r * 2, height: r * 2)), with: .color(SansuiPalette.color(p.moon)))
            for (depth, level) in [(0.45, 0.6), (0.7, 2.4), (0.95, 4.4)] {
                let cx = size.width * (0.1 + rng.unit() * 0.8)
                let h = size.height * (0.72 - depth * 0.28 + rng.unit() * 0.12)
                let w = size.width * (0.45 + rng.unit() * 0.25)
                var path = Path()
                path.move(to: CGPoint(x: cx - w, y: size.height))
                for k in 0...18 {
                    let u = Double(k) / 9 - 1
                    let e = pow(cos(u * .pi / 2), 1.4) + (rng.unit() - 0.5) * 0.07 * (1 - abs(u))
                    path.addLine(to: CGPoint(x: cx + u * w, y: size.height - h * max(0, e)))
                }
                path.closeSubpath()
                let ink = p.ink(level)
                ctx.fill(path, with: .linearGradient(Gradient(colors: [ink, ink.opacity(0.35)]),
                    startPoint: CGPoint(x: 0, y: size.height - h), endPoint: CGPoint(x: 0, y: size.height)))
            }
        }
        .accessibilityHidden(true)
    }
}
