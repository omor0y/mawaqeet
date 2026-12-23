import SwiftUI

/// A drawing for the ground of the widgets and the head of the pages.
struct Ornament {
    enum Kind { case corner, top, foot, band }
    let name: String, kind: Kind, w: CGFloat, h: CGFloat, fill: String, line: String

    /// M, L, C and Z with plain numbers, as tools/ornaments.py writes them.
    static func path(_ s: String) -> Path {
        var p = Path(), n: [CGFloat] = [], c: Character = "M", word = ""
        func number() { if !word.isEmpty { n.append(CGFloat(Double(word) ?? 0)); word = "" } }
        func end() {
            number(); let q = stride(from: 0, to: n.count - 1, by: 2).map { CGPoint(x: n[$0], y: n[$0 + 1]) }; n = []
            switch c { case "M": if let a = q.first { p.move(to: a) }; case "L": q.forEach { p.addLine(to: $0) }; case "C": for i in stride(from: 0, to: q.count - 2, by: 3) { p.addCurve(to: q[i + 2], control1: q[i], control2: q[i + 1]) }; default: p.closeSubpath() }
        }
        for x in s { if x == " " { number() } else if x.isLetter { if !(p.isEmpty && n.isEmpty && word.isEmpty) { end() }; c = x } else { word.append(x) } }
        if !s.isEmpty { end() }
        return p
    }
    static let paths: [(fill: Path, line: Path)] = all.map { (path($0.fill), path($0.line)) }
}
struct Adorn: View {
    let i: Int, color: Color; var both = true, size = CGFloat(0)
    var body: some View {
        if i > 0, i <= Ornament.all.count {
            Canvas { g, box in
                let o = Ornament.all[i - 1], p = Ornament.paths[i - 1], side = size > 0 ? size : min(box.width, box.height)
                if Words.rtl { g.translateBy(x: box.width, y: 0); g.scaleBy(x: -1, y: 1) }
                func draw(_ t: CGAffineTransform) { g.fill(p.fill.applying(t), with: .color(color)); g.stroke(p.line.applying(t), with: .color(color), style: StrokeStyle(lineWidth: t.a == 0 ? 1 : abs(t.a), lineCap: .round, lineJoin: .round)) }
                switch o.kind {
                case .band: let s = side * 0.27 / o.h; var x = CGFloat(0); while x < box.width { draw(CGAffineTransform(translationX: x, y: box.height - o.h * s).scaledBy(x: s, y: s)); x += o.w * s }
                case .foot: let s = side * 0.8 / o.h; draw(CGAffineTransform(translationX: box.width - o.w * s, y: box.height - o.h * s).scaledBy(x: s, y: s))
                default: let s = side * 0.72 / o.h; draw(CGAffineTransform(translationX: box.width - o.w * s, y: 0).scaledBy(x: s, y: s)); if o.kind == .corner && both { draw(CGAffineTransform(translationX: o.w * s, y: box.height).scaledBy(x: -s, y: -s)) }
                }
            }.environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
        }
    }
}
/// What stands behind a widget.
struct Back: View { let skin: Skin; var body: some View { ZStack { skin.back; Adorn(i: skin.ornament, color: skin.accent.color.opacity(skin.day ? 0.13 : 0.20)) } } }
