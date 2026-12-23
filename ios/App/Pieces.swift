import SwiftUI

/// A pane of glass. From iOS 26 it is Apple's own Liquid Glass; before that, the blur that the phone has.
struct Pane: ViewModifier {
    let skin: Skin; var radius = CGFloat(26), lit = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if skin.style != .glass { content.background(shape.fill(lit ? skin.main.color : skin.card.color)) }
        else if #available(iOS 26.0, *) { content.glassEffect(lit ? .regular.tint(skin.main.color.opacity(0.75)) : (skin.day ? .regular.tint(Tone.white.alpha(0.55).color) : .clear.tint(skin.black ? Tone(0.30, 0.07 * skin.k, skin.hue).color.opacity(0.5) : skin.ground[2].color.opacity(0.35))), in: .rect(cornerRadius: radius)) }
        else { content.background(shape.fill(lit ? AnyShapeStyle(skin.main.color.opacity(0.85)) : skin.day ? AnyShapeStyle(skin.card.color) : AnyShapeStyle(.ultraThinMaterial))).overlay(shape.strokeBorder(LinearGradient(colors: skin.day ? [.white, .white.opacity(0.5), .white.opacity(0.9)] : [.white.opacity(0.45), .white.opacity(0.08), .white.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)) }
    }
}
extension View { func pane(_ s: Skin, _ r: CGFloat = 26, lit: Bool = false) -> some View { modifier(Pane(skin: s, radius: r, lit: lit)) } }

/// What stands behind a page: the person's color or pure black, and the ornament at its head.
struct Night: View {
    let skin: Skin; var calm = false   // calm: nothing at the head, where words and buttons stand close together
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .top) {
                if skin.day && skin.style == .glass {
                    Tone(0.975, 0.012 * skin.k, skin.hue).color
                    RadialGradient(colors: [Tone(0.86, 0.10 * skin.k, skin.hue).color, .clear], center: UnitPoint(x: Words.rtl ? 0.2 : 0.85, y: 0.05), startRadius: 0, endRadius: w * 0.95)
                    RadialGradient(colors: [Tone(0.90, 0.07 * skin.k, skin.hue - 38).color, .clear], center: UnitPoint(x: Words.rtl ? 1.05 : -0.05, y: 0.5), startRadius: 0, endRadius: h * 0.42)
                    RadialGradient(colors: [Tone(0.90, 0.075 * skin.k, skin.hue + 38).color, .clear], center: UnitPoint(x: 0.7, y: 1), startRadius: 0, endRadius: h * 0.45)
                } else if skin.style == .glass && !skin.black {
                    Tone(0.13, 0.035 * skin.k, skin.hue).color
                    RadialGradient(colors: [Tone(0.42, 0.20 * skin.k, skin.hue).color, .clear], center: UnitPoint(x: Words.rtl ? 0.2 : 0.85, y: 0.05), startRadius: 0, endRadius: w * 0.95)
                    RadialGradient(colors: [Tone(0.36, 0.13 * skin.k, skin.hue - 38).color, .clear], center: UnitPoint(x: Words.rtl ? 1.05 : -0.05, y: 0.5), startRadius: 0, endRadius: h * 0.42)
                    RadialGradient(colors: [Tone(0.36, 0.15 * skin.k, skin.hue + 38).color, .clear], center: UnitPoint(x: 0.7, y: 1), startRadius: 0, endRadius: h * 0.45)
                } else { skin.back }
                let low = skin.ornament > 0 && [.band, .foot].contains(Ornament.all[skin.ornament - 1].kind)   // at the foot of the page, or at its head
                if low || !calm { Adorn(i: skin.ornament, color: skin.accent.color.opacity((low ? 0.26 : 0.30) * (skin.day ? 0.8 : 1)), both: false, size: low ? 300 : 190).frame(height: low ? 260 : 164).padding(.top, low ? max(0, h - 260) : 46) }
            }
        }.ignoresSafeArea().environment(\.layoutDirection, .leftToRight)
    }
}

struct Card<C: View>: View {
    let skin: Skin; var title: String? = nil, about: String? = nil; @ViewBuilder let content: () -> C
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if title != nil || about != nil { VStack(alignment: .leading, spacing: 6) {
                if let t = title { Text(verbatim: Words.t(t)).font(.headline).foregroundColor(skin.ink.color) }
                if let a = about { Text(verbatim: Words.t(a)).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }
            } }
            content()
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).pane(skin)
    }
}
/// A line of a card that opens to show what few people need.
struct Fold<C: View>: View {
    let skin: Skin, title: String; var value = ""; @ViewBuilder let content: () -> C
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { withAnimation(.easeOut(duration: 0.2)) { open.toggle() } } label: {
                HStack(spacing: 10) { Text(verbatim: Words.t(title)).font(.headline).foregroundColor(skin.ink.color); Spacer(minLength: 6); Text(verbatim: value).font(.subheadline).foregroundColor(skin.soft.color).lineLimit(1); Image(systemName: "chevron.down").font(.footnote.bold()).foregroundColor(skin.accent.color).rotationEffect(.degrees(open ? 180 : 0)) }.frame(minHeight: 34).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if open { content() }
        }
    }
}
/// A bar of colors: slide along it, or tap.
struct Rail: View {
    let name: String, colors: [Color], at: Double, set: (Double) -> Void
    var body: some View {
        GeometryReader { g in
            let w = max(1, g.size.width - 32)
            ZStack(alignment: .leading) {
                Capsule().fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)).frame(height: 24)
                Circle().fill(.white).frame(width: 32, height: 32).overlay(Circle().fill(colors[max(0, min(colors.count - 1, Int((at * Double(colors.count - 1)).rounded())))]).padding(5)).shadow(color: .black.opacity(0.35), radius: 3, y: 1).offset(x: CGFloat(at) * w)
            }.frame(height: 40).contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { v in set(max(0, min(1, Double((v.location.x - 16) / w)))) })
        }.frame(height: 40).environment(\.layoutDirection, .leftToRight).accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue("\(Int(at * 100))%").accessibilityAdjustableAction { set(max(0, min(1, at + ($0 == .increment ? 0.05 : -0.05)))) }
    }
}
struct Chip: View {
    let skin: Skin, text: String; var on = false, wide = true, lines = 2; let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(verbatim: text).font(.subheadline.weight(.semibold)).foregroundColor(on ? skin.onMain.color : skin.ink.color).lineLimit(lines).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                .padding(.horizontal, lines == 1 ? 7 : 12).padding(.vertical, 8).frame(maxWidth: wide ? .infinity : nil, minHeight: 44, maxHeight: wide ? .infinity : nil)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? skin.main.color : skin.chip.color)).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}
struct Cells: Layout {
    /// As many equal columns as fit, each at least this wide.
    var least = CGFloat(98), gap = CGFloat(8)
    private func columns(_ w: CGFloat, _ n: Int) -> Int { max(1, min(n, Int((w + gap) / (least + gap)))) }
    private func heights(_ w: CGFloat, _ s: Subviews) -> [CGFloat] { let c = columns(w, s.count), cell = (w - gap * CGFloat(c - 1)) / CGFloat(c); return stride(from: 0, to: s.count, by: c).map { r in s[r..<min(s.count, r + c)].map { $0.sizeThatFits(ProposedViewSize(width: cell, height: nil)).height }.max() ?? 0 } }
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize { let w = p.width ?? 320, h = heights(w, s); return CGSize(width: w, height: h.reduce(0, +) + gap * CGFloat(max(0, h.count - 1))) }
    func placeSubviews(in b: CGRect, proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) {
        let c = columns(b.width, s.count), cell = (b.width - gap * CGFloat(c - 1)) / CGFloat(c), h = heights(b.width, s); var y = b.minY
        for (r, tall) in h.enumerated() { for i in 0..<c where r * c + i < s.count { s[r * c + i].place(at: CGPoint(x: b.minX + CGFloat(i) * (cell + gap), y: y), proposal: ProposedViewSize(width: cell, height: tall)) }; y += tall + gap }
    }
}
/// On and off differ in more than color and side: on is filled and has a check on a large knob, off is an empty outline with a small gray one.
struct Switch: ToggleStyle {
    let skin: Skin; var word = true
    func makeBody(configuration c: Configuration) -> some View {
        Button { withAnimation(.easeOut(duration: 0.16)) { c.isOn.toggle() } } label: {
            HStack(spacing: 10) {
                if word { c.label.multilineTextAlignment(.leading); Spacer(minLength: 6); Text(verbatim: Words.t(c.isOn ? "شغال" : "مطفي")).font(.footnote.weight(c.isOn ? .semibold : .regular)).foregroundColor(c.isOn ? skin.ink.color : skin.soft.color) }
                ZStack(alignment: c.isOn ? .trailing : .leading) {
                    Capsule().fill(c.isOn ? skin.main.color : skin.ink.color.opacity(0.05)); Capsule().strokeBorder(skin.ink.color.opacity(c.isOn ? 0.25 : 0.42), lineWidth: c.isOn ? 1 : 2)
                    ZStack { Circle().fill(c.isOn ? skin.onMain.color : skin.ink.color.opacity(0.55)); if c.isOn { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundColor(skin.main.color) } }.frame(width: c.isOn ? 26 : 16, height: c.isOn ? 26 : 16).padding(.horizontal, c.isOn ? 4 : 9)
                }.frame(width: 60, height: 34)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isToggle17).accessibilityValue(Words.t(c.isOn ? "شغال" : "مطفي"))
    }
}
extension AccessibilityTraits { static var isToggle17: AccessibilityTraits { if #available(iOS 17.0, *) { return .isToggle } else { return .isButton } } }
struct Steps: View {
    let skin: Skin, name: String, value: String, lit: Bool, step: (Int) -> Void
    private func button(_ icon: String, _ d: Int) -> some View {
        Button { step(d) } label: { Image(systemName: icon).font(.body.weight(.bold)).foregroundColor(skin.ink.color).frame(width: 40, height: 40).background(Circle().fill(skin.chip.color)).contentShape(Circle()) }.buttonStyle(.plain).buttonRepeatBehavior17()
    }
    var body: some View {
        HStack(spacing: 4) {
            button("minus", -1)
            Text(verbatim: value).font(.footnote.weight(.semibold)).foregroundColor(lit ? skin.accent.color : skin.ink.color).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7).frame(width: 66)
            button("plus", 1)
        }.accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue(value).accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
    }
}
extension View {
    /// Holding plus or minus goes on counting, where the phone can.
    @ViewBuilder func buttonRepeatBehavior17() -> some View { if #available(iOS 17.0, *) { buttonRepeatBehavior(.enabled) } else { self } }
}
extension View {
    /// What scrolls up fades away under the clock of the phone.
    @ViewBuilder func fades() -> some View {
        if #available(iOS 26.0, *) { self } else { mask(Fade().ignoresSafeArea()) }   // a mask would take the ground away from under the glass: there a veil lies over it
    }
}
struct Fade: View {
    var body: some View { GeometryReader { g in VStack(spacing: 0) { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: 0.45), .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: max(20, g.safeAreaInsets.top + 6)); Color.black } } }
}
/// The page's own ground once more, over what scrolls, and only behind the clock of the phone.
struct Veil: View {
    let skin: Skin
    var body: some View {
        if #available(iOS 26.0, *) { GeometryReader { g in
            Night(skin: skin).mask(alignment: .top) { VStack(spacing: 0) { LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.6), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: max(16, g.safeAreaInsets.top + 8)); Spacer(minLength: 0) }.ignoresSafeArea() }
        }.allowsHitTesting(false).accessibilityHidden(true) }
    }
}
/// The same at the foot, behind buttons that stand there: what scrolls by would show around them.
struct Floor: View {
    let skin: Skin
    var body: some View {
        GeometryReader { g in
            Night(skin: skin).mask(alignment: .bottom) { VStack(spacing: 0) { Spacer(minLength: 0); LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.4), .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: 96 + g.safeAreaInsets.bottom) }.ignoresSafeArea() }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
/// A page of cards that keeps a readable width on an iPad.
struct Page<C: View>: View {
    let skin: Skin, title: String; var about: [String] = [], low = CGFloat(28), back: (() -> Void)? = nil, tools: AnyView? = nil; @ViewBuilder let content: () -> C
    var body: some View {
        ZStack {
            Night(skin: skin)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let b = back { HStack(spacing: 8) { Button(action: b) { Image(systemName: "chevron.backward").font(.headline).foregroundColor(skin.ink.color).frame(width: 44, height: 44).background(Circle().fill(skin.chip.color)).contentShape(Circle()) }.buttonStyle(.plain).accessibilityLabel(Words.t("رجوع")); Spacer(); if let t = tools { t } }.padding(.top, 14).id("head") }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(verbatim: title).font(.largeTitle.bold()).foregroundColor(skin.ink.color).lineLimit(1).minimumScaleFactor(0.6).padding(.trailing, skin.ornament > 0 ? 72 : 0)
                        ForEach(about, id: \.self) { Text(verbatim: $0).font(.subheadline).foregroundColor(skin.soft.color) }
                    }.padding(.horizontal, 6).padding(.top, back == nil ? 14 : 0)
                    content()
                }.padding(.horizontal, 16).padding(.bottom, low).frame(maxWidth: 620).frame(maxWidth: .infinity)
            }.fades()
            Veil(skin: skin)
        }
    }
}
