import SwiftUI

/// A pane of glass. From iOS 26 it is Apple's own Liquid Glass; before that, the blur that the phone has.
struct Pane: ViewModifier {
    let skin: Skin; var radius = CGFloat(26), lit = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if skin.style != .glass { content.background(shape.fill(lit ? skin.main.color : skin.card.color)) }
        else if #available(iOS 26.0, *) { content.glassEffect(lit ? .regular.tint(skin.main.color.opacity(0.75)) : .clear.tint(skin.ground[2].color.opacity(0.35)), in: .rect(cornerRadius: radius)) }
        else { content.background(shape.fill(lit ? AnyShapeStyle(skin.main.color.opacity(0.85)) : AnyShapeStyle(.ultraThinMaterial))).overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.08), .white.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)) }
    }
}
extension View { func pane(_ s: Skin, _ r: CGFloat = 26, lit: Bool = false) -> some View { modifier(Pane(skin: s, radius: r, lit: lit)) } }

/// The night behind the glass, in the person's color.
struct Night: View {
    let skin: Skin
    var body: some View {
        if skin.style == .glass {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                ZStack {
                    Tone(0.13, 0.035 * skin.k, skin.hue).color
                    RadialGradient(colors: [Tone(0.42, 0.20 * skin.k, skin.hue).color, .clear], center: UnitPoint(x: Words.rtl ? 0.2 : 0.85, y: 0.05), startRadius: 0, endRadius: w * 0.95)
                    RadialGradient(colors: [Tone(0.36, 0.13 * skin.k, skin.hue - 38).color, .clear], center: UnitPoint(x: Words.rtl ? 1.05 : -0.05, y: 0.5), startRadius: 0, endRadius: h * 0.42)
                    RadialGradient(colors: [Tone(0.36, 0.15 * skin.k, skin.hue + 38).color, .clear], center: UnitPoint(x: 0.7, y: 1), startRadius: 0, endRadius: h * 0.45)
                    Moon().fill(Tone(0.90, 0.04 * skin.k, skin.hue).color.opacity(0.85)).frame(width: 58, height: 58).position(x: Words.rtl ? 58 : w - 58, y: 96)
                }
            }.ignoresSafeArea().environment(\.layoutDirection, .leftToRight)
        } else { skin.back.ignoresSafeArea() }
    }
}
struct Moon: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            let c = CGPoint(x: r.midX, y: r.midY), a = r.width / 2
            p.addArc(center: c, radius: a, startAngle: .degrees(-70), endAngle: .degrees(20), clockwise: true)
            p.addArc(center: CGPoint(x: c.x + a * 0.42, y: c.y - a * 0.30), radius: a * 0.83, startAngle: .degrees(47), endAngle: .degrees(-97), clockwise: false)
            p.closeSubpath()
        }
    }
}

struct Card<C: View>: View {
    let skin: Skin; var title: String? = nil, about: String? = nil; @ViewBuilder let content: () -> C
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if title != nil || about != nil { VStack(alignment: .leading, spacing: 6) {
                if let t = title { Text(verbatim: Words.t(t)).font(.headline).foregroundColor(.white) }
                if let a = about { Text(verbatim: Words.t(a)).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }
            } }
            content()
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).pane(skin)
    }
}
struct Chip: View {
    let skin: Skin, text: String; var on = false, wide = true; let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(verbatim: text).font(.subheadline.weight(.semibold)).foregroundColor(on ? skin.onMain.color : .white).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                .padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: wide ? .infinity : nil, minHeight: 44, maxHeight: wide ? .infinity : nil)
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
                if word { c.label.multilineTextAlignment(.leading); Spacer(minLength: 6); Text(verbatim: Words.t(c.isOn ? "شغال" : "مطفي")).font(.footnote.weight(c.isOn ? .semibold : .regular)).foregroundColor(c.isOn ? .white : skin.soft.color) }
                ZStack(alignment: c.isOn ? .trailing : .leading) {
                    Capsule().fill(c.isOn ? skin.main.color : .white.opacity(0.05)); Capsule().strokeBorder(.white.opacity(c.isOn ? 0.25 : 0.42), lineWidth: c.isOn ? 1 : 2)
                    ZStack { Circle().fill(c.isOn ? skin.onMain.color : .white.opacity(0.55)); if c.isOn { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundColor(skin.main.color) } }.frame(width: c.isOn ? 26 : 16, height: c.isOn ? 26 : 16).padding(.horizontal, c.isOn ? 4 : 9)
                }.frame(width: 60, height: 34)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isToggle17).accessibilityValue(Words.t(c.isOn ? "شغال" : "مطفي"))
    }
}
extension AccessibilityTraits { static var isToggle17: AccessibilityTraits { if #available(iOS 17.0, *) { return .isToggle } else { return .isButton } } }
struct Steps: View {
    let skin: Skin, name: String, value: String, lit: Bool, step: (Int) -> Void
    private func button(_ icon: String, _ d: Int) -> some View {
        Button { step(d) } label: { Image(systemName: icon).font(.body.weight(.bold)).foregroundColor(.white).frame(width: 40, height: 40).background(Circle().fill(skin.chip.color)).contentShape(Circle()) }.buttonStyle(.plain).buttonRepeatBehavior17()
    }
    var body: some View {
        HStack(spacing: 4) {
            button("minus", -1)
            Text(verbatim: value).font(.footnote.weight(.semibold)).foregroundColor(lit ? skin.accent.color : .white).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7).frame(width: 66)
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
        if #available(iOS 26.0, *) { safeAreaBar(edge: .top, spacing: 0) { Color.clear.frame(height: 1) }.scrollEdgeEffectStyle(.soft, for: .top) } else { mask(Fade().ignoresSafeArea()) }
    }
}
struct Fade: View {
    var body: some View { GeometryReader { g in VStack(spacing: 0) { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: 0.45), .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: max(20, g.safeAreaInsets.top + 6)); Color.black } } }
}
/// A page of cards that keeps a readable width on an iPad.
struct Page<C: View>: View {
    let skin: Skin, title: String; var about: [String] = [], low = CGFloat(28); @ViewBuilder let content: () -> C
    var body: some View {
        ZStack {
            Night(skin: skin)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(verbatim: title).font(.largeTitle.bold()).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6).padding(.trailing, skin.style == .glass ? 72 : 0)
                        ForEach(about, id: \.self) { Text(verbatim: $0).font(.subheadline).foregroundColor(skin.soft.color) }
                    }.padding(.horizontal, 6).padding(.top, 14)
                    content()
                }.padding(.horizontal, 16).padding(.bottom, low).frame(maxWidth: 620).frame(maxWidth: .infinity)
            }.fades()
        }
    }
}
