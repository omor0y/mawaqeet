import SwiftUI
import WidgetKit

/// What the widgets draw. The app shows the same views as samples.
struct Face {
    let t: Times, n: Times.Now, skin: Skin, place: String
    /// The system draws the widget in one color: tinted or clear Home Screens, and the Lock Screen.
    var flat = false

    var next: Range<Date> { n.now..<max(n.now.addingTimeInterval(1), n.next.at) }
    var main: Color { flat ? .white.opacity(0.22) : skin.main.color }
    var ink: Color { flat ? .white : skin.ink.color }
    var pill: Color { flat ? .white.opacity(0.22) : skin.pill.color }
    var second: Color { flat ? .white.opacity(0.10) : skin.second.color }
    var onMain: Color { flat ? .white : skin.onMain.color }
    var softMain: Color { flat ? .white.opacity(0.85) : skin.softMain.color }
    var soft: Color { flat ? .white.opacity(0.75) : skin.soft.color }
    var accent: Color { flat ? .white : skin.accent.color }
    var track: Color { flat ? .white.opacity(0.25) : skin.track.color }
    var label: String { Words.t("باقي على %s", n.next.name) }
    func color(_ a: Times.Adhan) -> Color { a == n.next ? onMain : a.at <= n.now ? soft : ink }
}

/// The widget's ground: iOS takes it away by itself where it draws in one color.
extension View {
    @ViewBuilder func ground<B: View>(_ b: B) -> some View {
        if #available(iOS 17.0, *) { containerBackground(for: .widget) { b } } else { frame(maxWidth: .infinity, maxHeight: .infinity).background(b) }
    }
    func words() -> some View { environment(\.layoutDirection, Words.rtl ? .rightToLeft : .leftToRight).environment(\.locale, Locale(identifier: "en_US")) }
}

/// Counts down to the next adhan by itself.
struct Left: View {
    let f: Face, size: CGFloat, color: Color; var align = TextAlignment.leading
    var body: some View {
        Text(timerInterval: f.n.now...max(f.n.now.addingTimeInterval(1), f.n.next.at), countsDown: true).font(.system(size: size, weight: .bold)).monospacedDigit().foregroundColor(color).multilineTextAlignment(align).lineLimit(1).minimumScaleFactor(0.5)
    }
}
/// Counts up from the last one.
struct Gone: View {
    let f: Face, size: CGFloat, color: Color; var align = TextAlignment.leading
    var body: some View {
        Text(timerInterval: f.n.prev.at...max(f.n.prev.at.addingTimeInterval(1), f.n.next.at), countsDown: false).font(.system(size: size, weight: .bold)).monospacedDigit().foregroundColor(color).multilineTextAlignment(align).lineLimit(1).minimumScaleFactor(0.5)
    }
}
/// How long ago the last adhan was, with its name before it. A running text takes all the room that it gets, so it is given its own width.
struct Since: View {
    let f: Face; var size = CGFloat(12), long = false, apart = false; var words: Color?, number: Color?
    var body: some View {
        HStack(spacing: 5) {
            Line(Words.t(long ? "مضى على %s" : "منذ %s", f.n.prev.name), size, words ?? f.soft); if apart { Spacer(minLength: 0) }
            Gone(f: f, size: size, color: number ?? f.ink, align: apart ? .trailing : .leading).frame(width: size * 4.15, alignment: apart ? .trailing : .leading)
        }.accessibilityElement(children: .combine)
    }
}
struct Way: View {
    let f: Face, color: Color
    var body: some View {
        ProgressView(timerInterval: f.n.prev.at...max(f.n.prev.at.addingTimeInterval(1), f.n.next.at), countsDown: false, label: { EmptyView() }, currentValueLabel: { EmptyView() }).progressViewStyle(.linear).tint(color)
    }
}
struct Line: View {
    let s: String, size: CGFloat, color: Color; var weight = Font.Weight.regular
    init(_ s: String, _ size: CGFloat, _ color: Color, _ weight: Font.Weight = .regular) { self.s = s; self.size = size; self.color = color; self.weight = weight }
    var body: some View { Text(verbatim: s).font(.system(size: size, weight: weight)).foregroundColor(color).lineLimit(1).minimumScaleFactor(0.6) }
}
struct Head: View {
    let f: Face; var size = CGFloat(12)
    var body: some View { HStack { Line(f.place, size, f.ink, .semibold); Spacer(minLength: 6); Line(Times.hijriText(f.n.next.day), size, f.soft) } }
}
/// The five prayers side by side.
struct Five: View {
    let f: Face; var name = CGFloat(12), time = CGFloat(15)
    var body: some View {
        HStack(spacing: 4) { ForEach(f.n.five, id: \.index) { a in
            let next = a == f.n.next
            VStack(spacing: 4) { Line(a.name, name, f.color(a), next ? .semibold : .regular); Line(f.t.clock(a.at), time, f.color(a), .bold) }
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(next ? f.pill : .clear)).widgetAccentable(next)
        } }
    }
}
/// The five prayers one below the other.
struct Rows: View {
    let f: Face; var size = CGFloat(13)
    var body: some View {
        VStack(spacing: 2) { ForEach(f.n.five, id: \.index) { a in
            let next = a == f.n.next
            HStack { Line(a.name, size, f.color(a), next ? .semibold : .regular); Spacer(minLength: 4); Line(f.t.clock(a.at), size, f.color(a), .bold) }
                .padding(.horizontal, 10).frame(maxHeight: .infinity).background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(next ? f.pill : .clear)).widgetAccentable(next)
        } }
    }
}
struct Extras: View {
    let f: Face; var size = CGFloat(11)
    var body: some View {
        HStack(spacing: 4) { ForEach([("الشروق", f.n.sunrise), ("نصف الليل", f.n.midnight), ("الثلث الأخير", f.n.lastThird)], id: \.0) { x in
            Line(Words.t(x.0) + "  " + f.t.clock(x.1), size, f.soft).frame(maxWidth: .infinity)
        } }
    }
}

// CLASSIC
struct Classic: View {
    let f: Face, family: WidgetFamily
    private func boxes(_ number: CGFloat) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) { Line(f.label, 12, f.softMain, .semibold); Left(f: f, size: number, color: f.onMain) }
                .padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(f.main)).widgetAccentable()
            VStack(alignment: .leading, spacing: 2) { Line(Words.t("مضى على %s", f.n.prev.name), 12, f.soft); Gone(f: f, size: number, color: f.ink) }
                .padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(f.second))
        }
    }
    private func small(_ city: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Line(f.label, 14, f.soft, .semibold)
            Left(f: f, size: 31, color: f.ink).padding(.top, 2)
            Way(f: f, color: f.accent).padding(.top, 4)
            Since(f: f, apart: true).padding(.top, 5)
            Spacer(minLength: 4)
            HStack { Line(f.n.next.name, 15, f.ink, .semibold); Spacer(minLength: 4); Line(f.t.clock(f.n.next.at), 17, f.accent, .bold).widgetAccentable() }
            if city { Line(f.place, 11, f.soft).padding(.top, 4) }
        }
    }
    var body: some View {
        switch family {
        case .systemSmall: ViewThatFits(in: .vertical) { small(true); small(false) }.padding(14)   // the smallest phones have no room for the city
        case .systemMedium:
            VStack(spacing: 7) { Head(f: f); boxes(21).frame(height: 50); Five(f: f) }.padding(13)
        default:
            VStack(spacing: 10) { Head(f: f, size: 14); boxes(27).frame(height: 70); Way(f: f, color: f.accent); Rows(f: f, size: 16); Extras(f: f) }.padding(16)
        }
    }
}

// THE DATE, with the next prayer under it
struct DateFace: View {
    let f: Face, family: WidgetFamily
    private var date: some View {
        let d = f.t.day(of: f.n.now), h = Times.hijri(d)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) { Line(Words.day(Times.weekday(d)), 14, f.accent, .semibold).widgetAccentable(); Spacer(minLength: 0); Line(f.place, 11, f.soft) }
            Line("\(h.day) " + Words.hijri(h.month), 24, f.ink, .bold).padding(.top, 2)
            Line(Times.gregorianText(d), 12, f.soft).padding(.top, 2)
            Spacer(minLength: 6)
            VStack(alignment: .leading, spacing: 1) {
                HStack { Line(f.n.next.name, 14, f.ink, .semibold); Spacer(minLength: 4); Line(f.t.clock(f.n.next.at), 14, f.ink, .bold) }
                Left(f: f, size: 19, color: f.accent)
            }.padding(.horizontal, 10).padding(.vertical, 7).background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(f.second))
            Since(f: f, size: 11.5, apart: true).padding(.top, 6)
        }
    }
    var body: some View { if family == .systemSmall { date.padding(14) } else { HStack(spacing: 14) { date.frame(maxWidth: .infinity); Rows(f: f).frame(width: 140) }.padding(14) } }
}

// THE DAY AS AN ARC: the sun goes from Fajr to Isha
struct Arc: View {
    let f: Face
    private func place(_ d: Date) -> Double { let a = f.n.five[0].at, z = f.n.five[4].at; return max(0, min(1, d.timeIntervalSince(a) / z.timeIntervalSince(a))) }
    var body: some View {
        GeometryReader { g in
            let w: CGFloat = 5, r = min((g.size.width - 14) / 2, g.size.height - 14), c = CGPoint(x: g.size.width / 2, y: g.size.height - 6), flip: CGFloat = Words.rtl ? -1 : 1
            let at = { (s: Double) in CGPoint(x: c.x - flip * r * CGFloat(cos(s * .pi)), y: c.y - r * CGFloat(sin(s * .pi))) }
            let way = { (from: Double, to: Double) in Path { p in for i in 0...60 { let q = at(from + (to - from) * Double(i) / 60); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } } } }
            let sun = place(f.n.now)
            ZStack {
                way(0, 1).stroke(f.track, style: StrokeStyle(lineWidth: w, lineCap: .round))
                if sun > 0 { way(0, sun).stroke(f.accent, style: StrokeStyle(lineWidth: w, lineCap: .round)).widgetAccentable() }
                ForEach(f.n.five, id: \.index) { a in Circle().fill(a.at <= f.n.now ? f.accent : a == f.n.next ? f.ink : f.skin.ground[0].color).overlay(Circle().stroke(a.at <= f.n.now ? f.accent : f.ink.opacity(0.6), lineWidth: 1.5)).frame(width: 10, height: 10).position(at(place(a.at))) }
                Circle().fill(f.ink).frame(width: 14, height: 14).background(Circle().fill(f.ink.opacity(0.3)).frame(width: 24, height: 24)).position(at(sun))
            }
        }
    }
}
struct ArcFace: View {
    let f: Face, family: WidgetFamily
    /// words: whether the name stands under the arc too. In a low arc it would touch the line, and stands over it instead.
    private func inside(_ number: CGFloat, _ text: CGFloat, words: Bool = false) -> some View {
        VStack(spacing: 1) { if words { Line(f.label, text, f.soft, .semibold) }; Left(f: f, size: number, color: f.ink, align: .center); Line(f.t.clock(f.n.next.at, half: true), text, f.accent, .semibold) }
    }
    var body: some View {
        switch family {
        case .systemSmall: VStack(spacing: 6) { Line(f.label, 13, f.soft, .semibold); ZStack(alignment: .bottom) { Arc(f: f).frame(height: 78); inside(22, 12).padding(.horizontal, 24) }; Since(f: f) }.frame(maxHeight: .infinity).padding(12)
        case .systemMedium: HStack(spacing: 12) { VStack(spacing: 6) { Line(f.label, 13, f.soft, .semibold); ZStack(alignment: .bottom) { Arc(f: f).frame(height: 80); inside(23, 12).padding(.horizontal, 26) }; Since(f: f, long: true) }.frame(maxWidth: .infinity, maxHeight: .infinity); Rows(f: f).frame(width: 128) }.padding(13)
        default: VStack(spacing: 10) { Head(f: f, size: 14); ZStack(alignment: .bottom) { Arc(f: f); inside(38, 15, words: true).padding(.horizontal, 50) }; Since(f: f, size: 14, long: true); Five(f: f, name: 13, time: 16).frame(height: 62); Extras(f: f) }.padding(16)
        }
    }
}

// A WAVY SHAPE AROUND THE COUNTDOWN
struct Petals: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            let c = CGPoint(x: r.midX, y: r.midY), s = min(r.width, r.height) / 2
            for i in 0...240 { let a = Double(i) / 240 * 2 * .pi, d = s * CGFloat(0.94 + 0.06 * cos(12 * a)), q = CGPoint(x: c.x + d * CGFloat(sin(a)), y: c.y - d * CGFloat(cos(a))); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            p.closeSubpath()
        }
    }
}
struct Flower: View {
    let f: Face
    var body: some View {
        ZStack {
            Petals().fill(f.main).widgetAccentable()
            VStack(spacing: 2) { Line(f.label, 13, f.softMain, .semibold).padding(.horizontal, 8); Left(f: f, size: 26, color: f.onMain, align: .center); Line(f.t.clock(f.n.next.at, half: true), 12, f.softMain); Since(f: f, size: 10.5, words: f.softMain, number: f.onMain).padding(.top, 1) }.padding(.horizontal, 20)
        }.padding(7)
    }
}

// TASBIH
struct Tally: View {
    let count: Int, sure: Bool, skin: Skin; var flat = false
    var body: some View {
        VStack(spacing: 4) {
            Line(Words.t(sure ? "اضغط مرة ثانية" : "التسبيح"), 13, sure ? (flat ? .white : skin.accent.color) : flat ? .white.opacity(0.75) : skin.soft.color, .semibold)
            Text(verbatim: "\(count)").font(.system(size: 66, weight: .bold)).monospacedDigit().foregroundColor(flat ? .white : skin.ink.color).lineLimit(1).minimumScaleFactor(0.3).frame(maxWidth: .infinity, maxHeight: .infinity).widgetAccentable()
            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(flat ? .white.opacity(0.25) : skin.track.color); Capsule().fill(flat ? .white : skin.accent.color).frame(width: count == 0 ? 0 : max(5, g.size.width * CGFloat((count - 1) % 33 + 1) / 33)) } }.frame(height: 5).padding(.trailing, 46).frame(height: 34)
        }.padding(.horizontal, 15).padding(.top, 13).padding(.bottom, 9).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
struct ZeroButton: View {
    let sure: Bool, skin: Skin; var flat = false
    var body: some View {
        Image(systemName: sure ? "checkmark" : "arrow.counterclockwise").font(.system(size: 14, weight: .bold)).foregroundColor(sure ? (flat ? .white : skin.onMain.color) : flat ? .white : skin.soft.color)
            .frame(width: 34, height: 34).background(Circle().fill(sure ? (flat ? .white.opacity(0.35) : skin.main.color) : flat ? .white.opacity(0.12) : skin.second.color)).padding(.trailing, 10).padding(.bottom, 9).padding(.leading, 8).padding(.top, 8).contentShape(Rectangle())
    }
}

// NO CITY YET: no times, as those of another city would be wrong
struct Placeless: View {
    let family: WidgetFamily, skin: Skin
    var body: some View {
        switch family {
        case .accessoryInline, .accessoryCircular, .accessoryRectangular: Text(verbatim: Words.t("اختر مدينتك")).font(.system(size: 14, weight: .semibold)).multilineTextAlignment(.center).minimumScaleFactor(0.6)
        default: VStack(spacing: 7) { Image(systemName: "location.circle.fill").font(.system(size: 30)).foregroundColor(skin.accent.color); Text(verbatim: Words.t("اختر مدينتك")).font(.system(size: 16, weight: .bold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t("افتح التطبيق وحدد مدينتك، أو اضغط هنا مطوّل ثم «تعديل الأداة»")).font(.system(size: 12)).foregroundColor(skin.soft.color).multilineTextAlignment(.center).minimumScaleFactor(0.7) }.padding(12)
        }
    }
}

// LOCK SCREEN
/// The prayer that was, the next one, and the one after it.
struct LockThree: View {
    let f: Face
    var body: some View {
        let d = f.t.day(of: f.n.now), l = (-1...2).flatMap { f.t.of(d + $0) }, k = max(1, l.firstIndex(of: f.n.next) ?? 1)
        VStack(spacing: 1) { ForEach(l[(k - 1)...min(l.count - 1, k + 1)].map { $0 }, id: \.at) { a in
            let next = a == f.n.next
            HStack(spacing: 6) { Image(systemName: next ? "circle.fill" : "circle").font(.system(size: 8)); Line(a.name, 15, .white, next ? .bold : .regular); Spacer(minLength: 4); Line(f.t.clock(a.at), 15, .white, next ? .bold : .regular) }.opacity(next ? 1 : 0.65).widgetAccentable(next)
        } }
    }
}
/// The time since the last adhan where there is no room for its name.
struct Passed: View {
    let f: Face; var size = CGFloat(12)
    var body: some View { HStack(spacing: 3) { Line(Words.t("مضى"), size, .white.opacity(0.75)); Gone(f: f, size: size, color: .white.opacity(0.9)).frame(width: size * 4.15, alignment: .leading) }.fixedSize(horizontal: true, vertical: false) }
}
struct LockDate: View {
    let f: Face
    var body: some View {
        let d = f.t.day(of: f.n.now)
        VStack(alignment: .leading, spacing: 1) { Line(Times.hijriText(d), 15, .white, .semibold).widgetAccentable(); Line(f.n.next.name + "  " + f.t.clock(f.n.next.at, half: true), 15, .white.opacity(0.85)); HStack(alignment: .firstTextBaseline, spacing: 4) { Left(f: f, size: 19, color: .white).frame(width: 82, alignment: .leading); Spacer(minLength: 0); Passed(f: f) } }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct Lock: View {
    let f: Face, family: WidgetFamily
    var body: some View {
        switch family {
        case .accessoryInline: Text(verbatim: f.n.next.name + " " + f.t.clock(f.n.next.at, half: true))
        case .accessoryCircular:
            ProgressView(timerInterval: f.n.prev.at...max(f.n.prev.at.addingTimeInterval(1), f.n.next.at), countsDown: false, label: { EmptyView() }, currentValueLabel: {
                VStack(spacing: 0) { Line(f.n.next.name, 11, .white, .semibold); Line(f.t.clock(f.n.next.at), 14, .white, .bold) }.padding(.horizontal, 3)
            }).progressViewStyle(.circular).widgetAccentable()
        default:
            VStack(alignment: .leading, spacing: 1) {
                HStack { Line(f.label, 14, .white, .semibold).widgetAccentable(); Spacer(minLength: 4); Line(f.t.clock(f.n.next.at), 14, .white.opacity(0.8), .semibold) }
                Left(f: f, size: 25, color: .white)
                HStack(spacing: 6) { Passed(f: f); Way(f: f, color: .white) }
            }
        }
    }
}
