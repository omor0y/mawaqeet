import SwiftUI

/// Colors by what the eye sees: lightness 0 to 1, chroma, and a hue in degrees (OKLCH). One hue makes a whole set that keeps its contrast.
struct Tone: Equatable {
    var r: Double, g: Double, b: Double, a = 1.0
    static let white = Tone(r: 1, g: 1, b: 1), black = Tone(r: 0, g: 0, b: 0)

    init(r: Double, g: Double, b: Double, a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }
    init(_ l: Double, _ chroma: Double, _ h: Double, _ alpha: Double = 1) {
        var c = chroma, v = Tone.linear(l, c, h), n = 0
        while n < 40, v.contains(where: { $0 < -0.0008 || $0 > 1.0008 }) { c *= 0.93; v = Tone.linear(l, c, h); n += 1 }
        self.init(r: Tone.gamma(v[0]), g: Tone.gamma(v[1]), b: Tone.gamma(v[2]), a: alpha)
    }
    private static func linear(_ l: Double, _ c: Double, _ h: Double) -> [Double] {
        let turn: Double = h * Double.pi / 180, a: Double = c * cos(turn), b: Double = c * sin(turn)
        let x: Double = pow(l + 0.3963377774 * a + 0.2158037573 * b, 3), y: Double = pow(l - 0.1055613458 * a - 0.0638541728 * b, 3), z: Double = pow(l - 0.0894841775 * a - 1.2914855480 * b, 3)
        let red: Double = 4.0767416621 * x - 3.3077115913 * y + 0.2309699292 * z
        let green: Double = 2.6097574011 * y - 1.2684380046 * x - 0.3413193965 * z
        let blue: Double = 1.7076147010 * z - 0.0041960863 * x - 0.7034186147 * y
        return [red, green, blue]
    }
    private static func gamma(_ v: Double) -> Double { let v = max(0, min(1, v)); if v <= 0.0031308 { return 12.92 * v }; let w: Double = pow(v, 1 / 2.4); return 1.055 * w - 0.055 }
    private static func plain(_ v: Double) -> Double { if v <= 0.04045 { return v / 12.92 }; return pow((v + 0.055) / 1.055, 2.4) }
    var light: Double { let x: Double = 0.2126 * Tone.plain(r), y: Double = 0.7152 * Tone.plain(g), z: Double = 0.0722 * Tone.plain(b); return x + y + z }
    static func contrast(_ a: Tone, _ b: Tone) -> Double { (max(a.light, b.light) + 0.05) / (min(a.light, b.light) + 0.05) }
    func alpha(_ a: Double) -> Tone { Tone(r: r, g: g, b: b, a: a) }
    /// The lightest tone of the hue that still holds white words well.
    static func deep(_ c: Double, _ h: Double) -> Tone { var t = Tone(0.54, c, h), l = 0.54; while l > 0.3, contrast(.white, t) < 5.6 { l -= 0.01; t = Tone(l, c, h) }; return t }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
}

/// The colors of one look.
struct Skin {
    enum Style: Int, CaseIterable { case glass, black, colored
        var name: String { ["زجاجي", "أسود OLED", "ملوّن"][rawValue] }
    }
    static let violet = 292.0, silver = -1.0
    static let hues: [Double] = [292, 322, 255, 225, 185, 155, 92, 52, 25, silver]

    let style: Style, hue: Double, k: Double
    /// Behind everything, from top to bottom.
    let ground: [Tone]
    let main, onMain, softMain, second, pill, ink, soft, accent, track, card, chip, rim: Tone

    init(_ s: Store = .shared) { self.init(style: s.style, hue: s.hue) }
    init(style: Style, hue: Double) {
        let h = hue < 0 ? 270 : hue, k = hue < 0 ? 0.0 : 1.0, deep = Tone.deep(0.23 * k, h)
        self.style = style; self.hue = h; self.k = k
        ink = .white; onMain = style == .colored ? Tone(0.25, 0.10 * k, h) : .white
        switch style {
        case .glass:
            ground = [Tone(0.27, 0.085 * k, h), Tone(0.19, 0.06 * k, h - 12), Tone(0.13, 0.035 * k, h - 24)]
            main = deep; softMain = Tone.white.alpha(0.86); second = Tone.white.alpha(0.11); pill = deep.alpha(0.72); soft = Tone(0.86, 0.03 * k, h)
            accent = Tone(0.83, 0.115 * k, h); track = Tone.white.alpha(0.24); card = Tone.white.alpha(0.08); chip = Tone.white.alpha(0.12); rim = Tone.white.alpha(0.28)
        case .black:
            ground = [.black, .black]
            main = deep; softMain = Tone.white.alpha(0.86); second = Tone(0.20, 0.035 * k, h); pill = Tone(0.34, 0.10 * k, h); soft = Tone(0.79, 0.035 * k, h)
            accent = Tone(0.83, 0.115 * k, h); track = Tone(0.34, 0.05 * k, h); card = Tone(0.18, 0.014 * k, h); chip = Tone(0.27, 0.03 * k, h); rim = Tone.white.alpha(0)
        case .colored:
            ground = [Tone(0.30, 0.115 * k, h), Tone(0.23, 0.095 * k, h)]
            main = Tone(0.86, 0.085 * k, h); softMain = Tone(0.36, 0.10 * k, h); second = Tone(0.38, 0.13 * k, h); pill = main; soft = Tone(0.88, 0.05 * k, h)
            accent = main; track = Tone(0.47, 0.12 * k, h); card = Tone(0.33, 0.115 * k, h); chip = Tone(0.43, 0.13 * k, h); rim = Tone.white.alpha(0)
        }
    }
    static func sample(_ hue: Double) -> Color { hue < 0 ? Tone(0.80, 0, 0).color : Tone(0.62, 0.20, hue).color }
    var back: LinearGradient { LinearGradient(colors: ground.map(\.color), startPoint: .topLeading, endPoint: .bottomTrailing) }
}
