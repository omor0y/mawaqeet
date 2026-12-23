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
    enum Style: Int, CaseIterable { case glass = 0, colored = 2   // these numbers are what is saved
        var name: String { self == .glass ? "زجاجي" : "ملوّن" }
    }
    /// The first is what everybody starts with. New ones at the end: the widget saves the place in this list.
    static let swatches: [(name: String, hue: Double, k: Double)] = [
        ("أزرق هادي", 250, 0.72), ("أزرق", 258, 1), ("أزرق غيمي", 264, 0.42), ("سماوي", 230, 0.8), ("فيروزي", 200, 0.9), ("زمردي", 168, 0.9),
        ("أخضر", 150, 1), ("نعناعي", 172, 0.45), ("زيتي", 118, 0.6), ("ليموني", 125, 1), ("ذهبي", 90, 1), ("رملي", 82, 0.4),
        ("عسلي", 70, 0.9), ("برتقالي", 52, 1), ("بني", 52, 0.42), ("مرجاني", 34, 0.75), ("أحمر", 26, 1), ("وردي ترابي", 14, 0.55),
        ("وردي", 352, 0.75), ("فوشي", 332, 1), ("بنفسجي", 300, 1), ("لافندر", 294, 0.5), ("نيلي", 278, 1), ("فضي", 255, 0)]

    let style: Style, hue: Double, k: Double, black: Bool, ornament: Int
    /// The light look: dark words on milk or on a pale tone of the color.
    let day: Bool
    /// Behind everything, from top to bottom.
    let ground: [Tone]
    let main, onMain, softMain, second, pill, ink, soft, accent, track, card, chip, rim, sheet, bar, red: Tone

    /// light: whether the phone itself is in its light look now.
    init(_ s: Store = .shared, light: Bool = false) { self.init(style: s.style, hue: s.hue, k: s.strength, black: s.black, ornament: s.ornament, day: s.day(light)) }
    init(style: Style, hue h: Double, k: Double, black: Bool = false, ornament: Int = 0, day: Bool = false) {
        if day { self.init(day: style, h, k, ornament) } else { self.init(night: style, h, k, black, ornament) }
    }
    private init(night style: Style, _ h: Double, _ k: Double, _ black: Bool, _ ornament: Int) {
        let deep = Tone.deep(0.23 * k, h)
        self.style = style; self.hue = h; self.k = k; self.black = black; self.ornament = ornament; self.day = false; sheet = Tone(0.26, 0.05 * k, h); bar = .white; red = Tone(r: 0.957, g: 0.451, b: 0.431)
        ink = .white; onMain = style == .colored ? Tone(0.25, 0.10 * k, h) : .white
        switch style {
        case .glass:
            ground = black ? [.black, .black, .black] : [Tone(0.27, 0.085 * k, h), Tone(0.19, 0.06 * k, h - 12), Tone(0.13, 0.035 * k, h - 24)]
            main = deep; softMain = Tone.white.alpha(0.86); second = black ? Tone(0.21, 0.04 * k, h) : Tone.white.alpha(0.11); pill = black ? Tone(0.36, 0.12 * k, h) : deep.alpha(0.72); soft = Tone(0.84, 0.035 * k, h)
            accent = Tone(0.83, 0.115 * k, h); track = black ? Tone(0.34, 0.05 * k, h) : Tone.white.alpha(0.24); card = Tone.white.alpha(0.08); chip = Tone.white.alpha(0.12); rim = Tone.white.alpha(0.28)
        case .colored:
            ground = black ? [.black, .black] : [Tone(0.30, 0.115 * k, h), Tone(0.23, 0.095 * k, h)]
            main = Tone(0.86, 0.085 * k, h); softMain = Tone(0.36, 0.10 * k, h); second = Tone(black ? 0.30 : 0.38, 0.13 * k, h); pill = main; soft = Tone(0.88, 0.05 * k, h)
            accent = main; track = Tone(0.47, 0.12 * k, h); card = Tone(black ? 0.25 : 0.33, 0.115 * k, h); chip = Tone(black ? 0.36 : 0.43, 0.13 * k, h); rim = Tone.white.alpha(0)
        }
    }
    /// By day. Pure black has no place in it.
    private init(day style: Style, _ h: Double, _ k: Double, _ ornament: Int) {
        let glass = style == .glass, deep = Tone.deep((glass ? 0.23 : 0.21) * k, h), dark = Tone(0.35, 0.08 * k, h)
        self.style = style; hue = h; self.k = k; black = false; self.ornament = ornament; day = true
        ink = Tone(glass ? 0.20 : 0.22, (glass ? 0.035 : 0.06) * k, h); soft = Tone(0.36, (glass ? 0.045 : 0.075) * k, h); accent = Tone(glass ? 0.42 : 0.40, 0.15 * k, h); bar = accent; red = Tone(r: 0.73, g: 0.10, b: 0.10)
        main = deep; onMain = .white; softMain = Tone.white.alpha(0.9); pill = deep; sheet = Tone(0.985, 0.008 * k, h); rim = Tone.white.alpha(0.8)
        ground = glass ? [Tone(0.92, 0.055 * k, h), Tone(0.96, 0.028 * k, h - 12), Tone(0.985, 0.012 * k, h - 24)] : [Tone(0.92, 0.05 * k, h), Tone(0.88, 0.065 * k, h)]
        second = glass ? dark.alpha(0.085) : Tone(0.835, 0.08 * k, h); track = glass ? dark.alpha(0.20) : Tone(0.79, 0.07 * k, h); card = glass ? Tone.white.alpha(0.66) : Tone(0.955, 0.03 * k, h); chip = glass ? dark.alpha(0.10) : Tone(0.87, 0.06 * k, h)
    }
    static func sample(_ hue: Double, _ k: Double) -> Color { Tone(0.80 - 0.18 * min(1, k * 1.6), 0.20 * k, hue).color }
    var back: LinearGradient { LinearGradient(colors: ground.map(\.color), startPoint: .topLeading, endPoint: .bottomTrailing) }
}
