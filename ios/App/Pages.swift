import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

struct Root: View {
    @ObservedObject var m: Model
    @Environment(\.colorScheme) private var scheme
    @State private var ticks = 0
    var body: some View {
        let skin = Skin(m.store, light: scheme == .light)
        ZStack(alignment: .bottom) {
            if !m.store.asked { First(m: m, skin: skin) } else {
                TabView(selection: $m.tab) {
                    Today(m: m, skin: skin).tabItem { Label(Words.t("اليوم"), systemImage: "sun.max") }.tag(0)
                    Alerts(m: m, skin: skin).tabItem { Label(Words.t("التنبيهات"), systemImage: "bell") }.tag(1)
                    Settings(m: m, skin: skin).tabItem { Label(Words.t("الإعدادات"), systemImage: "gearshape") }.tag(2)
                }.tint(skin.accent.color)
            }
            VStack(spacing: 8) {
                if m.playing == "full" { Button { m.quiet() } label: { Label(Words.t("الأذان كامل") + " · " + Words.t("وقّف"), systemImage: "stop.fill").font(.subheadline.bold()).foregroundColor(skin.onMain.color).padding(.horizontal, 18).padding(.vertical, 13).pane(skin, 24, lit: true) }.buttonStyle(.plain) }
                if let w = m.word { Text(verbatim: w).font(.subheadline.weight(.semibold)).foregroundColor(.white).multilineTextAlignment(.center).padding(.horizontal, 18).padding(.vertical, 12).background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Tone(0.30, 0.05 * skin.k, skin.hue).color)).transition(.opacity) }
            }.padding(.horizontal, 24).padding(.bottom, 84).animation(.easeOut(duration: 0.2), value: m.word)
            if m.offered, let n = m.news {
                Sheet(skin: skin, away: { m.offered = false }) { NewsWords(n: n, skin: skin); Chip(skin: skin, text: Words.t("نزّل التحديث"), on: true) { m.offered = false; UIApplication.shared.open(n.url) }; Chip(skin: skin, text: Words.t("بعدين")) { m.store.wait(n.code); m.offered = false } }
            } else if m.asking {
                Sheet(skin: skin, away: { m.asking = false }) {
                    VStack(alignment: .leading, spacing: 9) { Text(verbatim: Words.t("تبي التطبيق يذكرك بالصلاة؟")).font(.title3.bold()).foregroundColor(skin.ink.color); Text(verbatim: Words.t("ينبهك قبل الأذان ووقته وقبل الإقامة، وهذي أهم فايدة فيه.")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading)
                    Chip(skin: skin, text: Words.t("فعّلها"), on: true) { Task { await m.turnOn() } }; Chip(skin: skin, text: Words.t("لا تذكرني")) { m.store.silence = true; m.asking = false }
                }
            }
        }.animation(.easeOut(duration: 0.25), value: m.offered || m.asking).sheet(item: $m.over) { o in
            Group { switch o { case .dhikr: DhikrPage(m: m, skin: skin); case .qibla: QiblaPage(m: m, skin: skin); case .adding: Adding(m: m, skin: skin) } }.environment(\.layoutDirection, Words.rtl ? .rightToLeft : .leftToRight)
        }.environment(\.layoutDirection, Words.rtl ? .rightToLeft : .leftToRight).id(Words.lang.rawValue).background { if !CommandLine.arguments.contains("-nodress") { Dress(mode: m.store.mode) } }.onReceive(Timer.publish(every: 3, on: .main, in: .common).autoconnect()) { _ in let w = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first; if CommandLine.arguments.contains("-then") { ticks += 1; if ticks == 5 { m.change { m.store.mode = .auto } } }; NSLog("LOOK mode %d scheme %@ screen %d scene %d windows %@", m.store.mode.rawValue, "\(scheme)", UIScreen.main.traitCollection.userInterfaceStyle.rawValue, w?.traitCollection.userInterfaceStyle.rawValue ?? -1, (w?.windows ?? []).map { "\(type(of: $0)) over \($0.overrideUserInterfaceStyle.rawValue) is \($0.traitCollection.userInterfaceStyle.rawValue) root \($0.rootViewController?.overrideUserInterfaceStyle.rawValue ?? -1)" }.joined(separator: "; ")) }
    }
}
/// Puts the window, with its bars and sheets, into the light or the dark look, or leaves that to the phone.
struct Dress: UIViewRepresentable {
    let mode: Store.Mode
    final class Hook: UIView {
        var look = UIUserInterfaceStyle.unspecified
        func dress() { if let w = window, w.overrideUserInterfaceStyle != look { w.overrideUserInterfaceStyle = look } }
        override func didMoveToWindow() { super.didMoveToWindow(); dress() }
    }
    func makeUIView(context: Context) -> Hook { let v = Hook(); v.isUserInteractionEnabled = false; updateUIView(v, context: context); return v }
    func updateUIView(_ v: Hook, context: Context) { v.look = mode == .auto ? .unspecified : mode == .day ? .light : .dark; DispatchQueue.main.async { v.dress() } }
}

/// A window over the foot of the page.
struct Sheet<C: View>: View {
    let skin: Skin, away: () -> Void; @ViewBuilder let content: () -> C
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(skin.day ? 0.35 : 0.55).ignoresSafeArea().onTapGesture(perform: away)
            VStack(spacing: 14) { content() }.fixedSize(horizontal: false, vertical: true).padding(22).background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(skin.sheet.color)).frame(maxWidth: 460).padding(.horizontal, 14).padding(.bottom, 14)
        }.transition(.opacity)
    }
}

// THE FIRST DAY in short steps: the language, the place, the alerts, the look, and one page on what the app does. All of it can be changed later.
struct First: View {
    @ObservedObject var m: Model; let skin: Skin
    static let titles = ["اختر لغتك", "وين أنت؟", "وش التنبيهات اللي تبيها؟", "اختر شكلك", "وش يسوي لك أوان؟"], why = ["كل التطبيق والتنبيهات تصير بلغتك", "عشان نحسب المواقيت لمكانك", "تقدر تغيّرها أو توقفها أي وقت", "لونك للتطبيق والودجت", "أهم المزايا في صفحة وحدة"]
    @State private var heard: Alert.Kind?
    /// The alert whose list of sounds is open.
    @State private var open: Alert.Kind?
    private var s: Store { m.store }
    private func to(_ n: Int) {
        if n == 2 && !s.placed { m.say("اختر مدينتك أول، أو استخدم موقعك"); return }
        m.quiet(); if n == First.titles.count { m.change { s.asked = true }; m.tab = 0; m.offer() } else { open = nil; withAnimation(.easeOut(duration: 0.2)) { m.step = max(0, n) } }
    }
    var body: some View {
        ZStack(alignment: .bottom) {
            Page(skin: skin, title: Words.t(First.titles[m.step]), about: [Words.t(First.why[m.step])], low: 110) {
                switch m.step {
                case 0: Card(skin: skin) { Language(m: m, skin: skin) }
                case 1: City(m: m, skin: skin)
                case 2:
                    if m.allowed == .denied { Denied(skin: skin) }
                    Card(skin: skin) { ForEach([(Alert.Kind.before, "قبله بعشر دقائق"), (.adhan, "وقت الأذان بالضبط"), (.near, "قبلها بخمس دقائق"), (.iqama, "وقت الإقامة بالضبط")], id: \.1) { k, w in
                        // Each of the four: whether it comes, and how it sounds
                        let id = s.sound(k), name = Words.t(Sounds.find(id).name), on = heard == k && m.playing == id
                        VStack(spacing: 10) {
                            Toggle(isOn: Binding(get: { s.runs(k) }, set: { v in m.quiet(); m.change { s.runs(k, v) } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t(k.name)).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t(w)).font(.footnote).foregroundColor(skin.soft.color) } }.toggleStyle(Switch(skin: skin))
                            if s.runs(k) {
                                HStack(spacing: 8) {
                                    Chip(skin: skin, text: (on ? "■  " : "▶  ") + name) { if on { m.quiet() } else { m.quiet(); heard = k; m.hear(id, k) } }.accessibilityLabel(Words.t(on ? "وقّف" : "استمع") + ": " + name)
                                    Chip(skin: skin, text: Words.t(open == k ? "تم" : "غيّر الصوت"), on: open == k, wide: false) { m.quiet(); withAnimation(.easeOut(duration: 0.2)) { open = open == k ? nil : k } }.accessibilityLabel(Words.t(open == k ? "تم" : "غيّر الصوت") + ": " + Words.t(k.name))
                                }.fixedSize(horizontal: false, vertical: true)
                                if open == k { SoundList(m: m, skin: skin, k: k) { heard = k }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4) }   // the whole list, right where it is asked for
                            }
                        }
                    } }
                case 3: Looks(m: m, skin: skin); Colors(m: m, skin: skin); Ornaments(m: m, skin: skin)
                default: Card(skin: skin) { Features(m: m, skin: skin) }
                }
            }
            Floor(skin: skin)
            HStack {
                Chip(skin: skin, text: Words.t("رجوع"), wide: false) { to(m.step - 1) }.opacity(m.step == 0 ? 0 : 1).disabled(m.step == 0)
                Spacer(); HStack(spacing: 6) { ForEach(0..<First.titles.count, id: \.self) { i in Capsule().fill(i == m.step ? skin.accent.color : skin.ink.color.opacity(0.3)).frame(width: i == m.step ? 22 : 8, height: 8) } }.accessibilityElement(children: .ignore).accessibilityLabel("\(m.step + 1) / \(First.titles.count)"); Spacer()
                Chip(skin: skin, text: Words.t(m.step == First.titles.count - 1 ? "ابدأ" : "التالي"), on: m.step != 1 || s.placed, wide: false) { to(m.step + 1) }
            }.padding(10).pane(skin, 28).padding(.horizontal, 20).padding(.bottom, 6).frame(maxWidth: 480)
        }
    }
}
/// What the app does: the widget as it looks here, then a line for each thing that a person may not find by himself.
struct Features: View {
    @ObservedObject var m: Model; let skin: Skin
    private func line(_ icon: String, _ name: String, _ says: String) -> some View {
        HStack(spacing: 14) { Image(systemName: icon).font(.title3).foregroundColor(skin.accent.color).frame(width: 30).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t(name)).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t(says)).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0) }.accessibilityElement(children: .combine)
    }
    private var face: some View {
        let t = m.store.times(), f = Face(t: t, n: t.now(Demo.now), skin: skin, place: m.store.place), edge = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Classic(f: f, family: .systemMedium).frame(width: 338, height: 158).background(Back(skin: skin)).clipShape(edge).overlay(edge.strokeBorder(skin.ink.color.opacity(0.14))).words()
    }
    /// As wide as the card.
    private var sample: some View {
        GeometryReader { g in face.scaleEffect(g.size.width / 338, anchor: .topLeading).frame(width: g.size.width, height: g.size.height, alignment: .topLeading) }
            .aspectRatio(338.0 / 158, contentMode: .fit).environment(\.layoutDirection, .leftToRight).allowsHitTesting(false).accessibilityHidden(true)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            sample
            HStack(spacing: 12) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("الودجت")).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t("المواقيت والعداد على شاشتك")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 4); Chip(skin: skin, text: Words.t("أضف ودجت"), wide: false) { m.adding = true } }
            line("bell.fill", "تنبيه الأذان والإقامة", "قبلهم وبوقتهم، بنغمة أو بصوت الأذان")
            line("book.fill", "الأذكار والقبلة", "أذكار صحيحة بمصادرها، والقبلة من مكانك")
            line("lock.fill", "شاشة القفل", "الصلاة الجاية والعداد تحت الساعة")
            line("hand.tap.fill", "ودجت التسبيح", "سبّح من شاشتك، والعدد ينحفظ لحاله")
            line("building.2.fill", "ودجت لمدينة ثانية", "تابع مواقيت مدينة أهلك مع مدينتك")
            line("wifi.slash", "يشتغل بدون نت", "المواقيت تنحسب داخل جوالك")
        }
    }
}
struct Denied: View {
    let skin: Skin
    var body: some View { Card(skin: skin, title: "ما بتسمع التنبيه", about: "إشعارات التطبيق مقفولة من إعدادات الجهاز.") { Chip(skin: skin, text: Words.t("افتح الإعدادات"), on: true) { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) } } }
}
struct Language: View {
    @ObservedObject var m: Model; let skin: Skin
    var body: some View { Cells(least: 92) { ForEach(Words.Lang.allCases, id: \.rawValue) { l in Chip(skin: skin, text: l.name, on: Words.lang == l) { m.change { m.store.lang = l } } } } }
}
struct City: View {
    @ObservedObject var m: Model; let skin: Skin
    @State private var open = false
    var body: some View {
        Card(skin: skin) {
            HStack { VStack(alignment: .leading, spacing: 6) { Text(verbatim: Words.t("المدينة")).font(.headline).foregroundColor(skin.ink.color); Text(verbatim: m.store.placed ? m.store.place : Words.t("حدد موقعك، أو اختر مدينتك من القائمة")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 8); if m.store.placed { Chip(skin: skin, text: Words.t(open ? "إغلاق" : "تغيير"), wide: false) { open.toggle() } } }
            if open || !m.store.placed {
                Chip(skin: skin, text: Words.t("استخدم موقعي الحالي"), on: m.store.city == Store.here || !m.store.placed) { m.here() }
                Cells { ForEach(Store.cities.indices, id: \.self) { i in Chip(skin: skin, text: m.store.name(i), on: m.store.city == i) { m.word = nil; m.change { m.store.city = i }; open = false } } }
            }
        }
    }
}

// TODAY
struct Today: View {
    @ObservedObject var m: Model; let skin: Skin
    var body: some View {
        let t = m.store.times(), day = t.day(of: Demo.now)
        Page(skin: skin, title: m.store.place, about: [Times.hijriText(day, year: true) + "  ·  " + Times.gregorianText(day)] + (Days.of(m.store, day + 1).map { [Words.t($0.title)] } ?? [])) {
            if let n = m.news { Card(skin: skin) { NewsWords(n: n, skin: skin); Chip(skin: skin, text: Words.t("نزّل التحديث"), on: true) { UIApplication.shared.open(n.url) } } }
            if m.allowed == .denied { Card(skin: skin) { HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) { Text(verbatim: Words.t("التنبيهات مقفولة")).font(.headline).foregroundColor(skin.ink.color); Text(verbatim: Words.t("ما بيوصلك تنبيه الأذان ولا الإقامة")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0)
                Chip(skin: skin, text: Words.t("فعّلها"), on: true, wide: false) { Task { await m.turnOn() } }
            } } }
            TimelineView(.periodic(from: .now, by: 1)) { x in Hero(t: t, n: t.now(Demo.on ? Demo.now : x.date), skin: skin) }
            Doors(m: m, skin: skin)
            Card(skin: skin) { HStack(spacing: 12) {
                Image(systemName: "square.grid.2x2.fill").font(.title3).foregroundColor(skin.accent.color)
                VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("الودجت")).font(.headline).foregroundColor(skin.ink.color); Text(verbatim: Words.t("المواقيت والعداد على شاشتك")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 4)
                Chip(skin: skin, text: Words.t("أضف ودجت"), on: m.widgets == 0, wide: false) { m.adding = true }
            } }
            City(m: m, skin: skin)
        }
    }
}
func signed(_ v: Int) -> String { v == 0 ? "0" : (v > 0 ? "\u{200E}+" : "\u{200E}−") + "\(abs(v))" }
struct Hero: View {
    let t: Times, n: Times.Now, skin: Skin
    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: Words.t("باقي على %s", n.next.name)).font(.title3.weight(.semibold)).foregroundColor(skin.ink.color)
                Text(verbatim: Times.span(n.next.at.timeIntervalSince(n.now).rounded(.up))).font(.system(size: 62, weight: .bold)).monospacedDigit().foregroundColor(skin.ink.color).lineLimit(1).minimumScaleFactor(0.5)
                GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(skin.bar.color.opacity(0.24)); Capsule().fill(skin.bar.color).frame(width: max(7, g.size.width * n.share)) } }.frame(height: 7)
                HStack { Text(verbatim: Words.t("مضى على %s", n.prev.name)).font(.subheadline).foregroundColor(skin.ink.color.opacity(0.84)); Spacer(); Text(verbatim: Times.span(n.now.timeIntervalSince(n.prev.at))).font(.headline).monospacedDigit().foregroundColor(skin.ink.color) }
            }.padding(22).frame(maxWidth: .infinity, alignment: .leading).pane(skin, 30).accessibilityElement(children: .combine)
            VStack(spacing: 12) {
                HStack(spacing: 4) { ForEach(n.five, id: \.index) { a in
                    let next = a == n.next, c = next ? skin.onMain.color : a.at <= n.now ? skin.soft.color : skin.ink.color
                    VStack(spacing: 7) { Line(a.name, 14, c, next ? .semibold : .regular); Line(t.clock(a.at), 17, c, .bold) }.padding(.vertical, 13).frame(maxWidth: .infinity).background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(next ? skin.main.color : .clear)).accessibilityElement(children: .combine)
                } }
                HStack(spacing: 4) { ForEach([("الشروق", n.sunrise), ("نصف الليل", n.midnight), ("الثلث الأخير", n.lastThird)], id: \.0) { x in VStack(spacing: 3) { Line(Words.t(x.0), 12, skin.soft.color); Line(t.clock(x.1), 14, skin.ink.color, .semibold) }.frame(maxWidth: .infinity) } }
            }.padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 14).pane(skin)
        }
    }
}
struct NewsWords: View {
    let n: Model.News, skin: Skin
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(verbatim: Words.t("تحديث جديد %s", Words.ltr(n.name))).font(.title3.bold()).foregroundColor(skin.ink.color)
            if !n.about.isEmpty { Text(verbatim: n.about).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }
            Text(verbatim: Words.t("ينزل الملف من المتصفح، وثبّته من نفس متجرك")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct About: View {
    @ObservedObject var m: Model; let skin: Skin
    private let sources = ["2ndFeb2011MakkahMaghribAzanBySheikhNaif", "12thAug2009MakkahFajrAzan", "MadinahAzanByFaisalNoman", "MadinahFajrAzan", "Iqamah-makkah"]
    var body: some View {
        Fold(skin: skin, title: "عن التطبيق", value: Words.ltr(Model.version)) {
            Text(verbatim: Words.t("التطبيق ما يجمع عنك شي. النت للتحديث، ولاسم مكانك إذا استخدمت موقعك.")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
            HStack { Text(verbatim: Words.t("الإصدار %s", Words.ltr(Model.version))).font(.subheadline).foregroundColor(skin.ink.color); Spacer(); Chip(skin: skin, text: m.news.map { Words.t("حدّث إلى %s", Words.ltr($0.name)) } ?? Words.t(m.looking ? "أبحث…" : "ابحث عن تحديث"), on: m.news != nil, wide: false) { if m.news != nil { m.offered = true } else { Task { await m.look(true) } } } }
            Toggle(isOn: Binding(get: { m.store.beta }, set: { v in m.objectWillChange.send(); m.store.beta = v; m.store.news = nil; m.known(); Task { await m.look(true) } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("النسخ التجريبية")).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t("يوصلك الجديد قبل غيرك، وممكن تلقى فيه أخطاء")).font(.footnote).foregroundColor(skin.soft.color) } }.toggleStyle(Switch(skin: skin))
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: Words.t("المصادر")).font(.footnote.weight(.semibold)).foregroundColor(skin.soft.color)
                ForEach(sources, id: \.self) { Link($0, destination: URL(string: "https://archive.org/details/" + $0)!).font(.caption2).lineLimit(1).tint(skin.accent.color) }
                Text(verbatim: "Voices, made by a computer: Piper (kareem, john, fasih), Supertonic 3 (Supertone Inc., OpenRAIL-M)\nTones: Android Open Source Project, Apache License 2.0, made equally loud\nAwan Naskh: a font of SIL Global, trimmed, OFL 1.1").font(.caption2).foregroundColor(skin.soft.color)
            }
        }
    }
}

// THE SOUNDS that an alert can have. A press chooses one and plays it, a second press stops it.
struct SoundList: View {
    @ObservedObject var m: Model; let skin: Skin, k: Alert.Kind; var chosen: () -> Void = {}
    @State private var picking = false
    private var s: Store { m.store }
    private func press(_ x: Sounds.Sound) {
        chosen()
        if x.id == Sounds.file && (s.sound(k) == x.id || s.ownName(k) == nil) { m.quiet(); picking = true; return }
        if s.sound(k) != x.id { m.change { s.sound(k, x.id) } }
        m.hear(x.id, k)
    }
    private func about(_ g: Sounds.Group) -> String? { g == .adhan || g == .iqama ? "الآيفون يشغّل نص دقيقة بالكثير. اضغط الإشعار ويكمل كامل داخل التطبيق." : g == .voice ? "أصوات مصنوعة بالكمبيوتر، مو تسجيل شخص." : g == .own && s.sound(k) == Sounds.system ? "هي النغمة المختارة في إعدادات الآيفون، من «الأصوات والاهتزازات»." : nil }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: Words.t("اضغط الصوت تسمعه، واضغطه مرة ثانية يوقف.")).font(.footnote).foregroundColor(skin.soft.color)
            ForEach(Sounds.Group.order, id: \.rawValue) { g in
                let l = Sounds.of(g, k, now: s.sound(k))
                if !l.isEmpty { VStack(alignment: .leading, spacing: 9) {
                    Text(verbatim: Words.t(g.name)).font(.subheadline.weight(.semibold)).foregroundColor(skin.soft.color)
                    Cells(least: g == .voice || g == .own ? 200 : g == .tones ? 84 : 98) { ForEach(l) { x in Chip(skin: skin, text: (m.playing == x.id ? "■ " : "") + (x.id == Sounds.file ? s.ownName(k) ?? Words.t(x.name) : Words.t(x.name)), on: s.sound(k) == x.id) { press(x) } } }
                    if let w = about(g) { Text(verbatim: Words.t(w)).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }
                } }
            }
        }.fileImporter(isPresented: $picking, allowedContentTypes: [.audio]) { r in if case .success(let u) = r { m.keep(u, k) } }
    }
}

// ALERTS: the adhan and the iqama, each with its own time and a little before it. What few people change lies in the folds.
struct Alerts: View {
    @ObservedObject var m: Model; let skin: Skin
    @State private var late = false
    @State private var early = false
    private var s: Store { m.store }
    private var main: Alert.Kind { late ? .iqama : .adhan }
    private var before: Alert.Kind { late ? .near : .before }
    private var both: Bool { s.runs(main) && s.runs(before) }
    /// What the folds are about.
    private var k: Alert.Kind { both ? early ? before : main : s.runs(before) ? before : main }

    private func value(_ k: Alert.Kind, _ i: Int) -> String { let g = s.gap(k, i); return k != .adhan ? Words.count(g) : g == 0 ? Words.t("بوقته") : g < 0 ? Words.t("قبل %s", Words.count(-g)) : Words.t("بعد %s", Words.count(g)) }
    private func switchOf(_ x: Alert.Kind, _ about: String) -> some View {
        Toggle(isOn: Binding(get: { s.runs(x) }, set: { v in m.change { s.runs(x, v) } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t(x.title)).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t(about)).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) } }.toggleStyle(Switch(skin: skin))
    }
    @ViewBuilder private var which: some View { if both { HStack(spacing: 8) { ForEach([main, before], id: \.rawValue) { x in Chip(skin: skin, text: Words.t(x.name), on: k == x) { m.quiet(); early = x == before } } } } }
    private func rows(_ k: Alert.Kind, minutes: Bool, switches: Bool) -> some View {
        let t = s.times(), five = t.of(t.day(of: Demo.now))
        return VStack(spacing: 14) { ForEach(five, id: \.index) { a in
            let on = s.on(k, a.index) || !switches
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) { Line(Words.t(Times.names[a.index]), 16, skin.ink.color, .semibold); Line(t.clock(Alert(s, k, a).at, half: true), 13, skin.soft.color) }; Spacer(minLength: 2)
                if minutes { Steps(skin: skin, name: Words.t(k.title) + " " + Words.t(Times.names[a.index]), value: value(k, a.index), lit: k == .adhan && s.gap(k, a.index) != 0) { d in m.change { s.gap(k, a.index, s.gap(k, a.index) + d) } }.opacity(on ? 1 : 0.4).disabled(!on) }
                if switches { Toggle("", isOn: Binding(get: { on }, set: { v in m.change { s.on(k, a.index, v) } })).toggleStyle(Switch(skin: skin, word: false)).accessibilityLabel(Words.t(Times.names[a.index])) }
            }
        }
        if minutes && !s.plain(k) { Chip(skin: skin, text: Words.t("رجّع الأوقات الأصلية")) { m.change { for i in 0..<5 { s.gap(k, i, Store.first(k, i)) } } }.fixedSize(horizontal: false, vertical: true) } }
    }
    var body: some View {
        let gaps = Set((0..<5).map { s.gap(before, $0) }), id = s.sound(k)
        Page(skin: skin, title: Words.t("التنبيهات")) {
            if m.allowed == .denied { Denied(skin: skin) }
            HStack(spacing: 8) { Chip(skin: skin, text: Words.t("الأذان"), on: !late) { m.quiet(); late = false; early = false }; Chip(skin: skin, text: Words.t("الإقامة"), on: late) { m.quiet(); late = true; early = false } }.padding(8).pane(skin, 24)
            Card(skin: skin) {
                switchOf(main, late ? "وقت الإقامة بالضبط" : "وقت الأذان بالضبط")
                switchOf(before, late ? "تذكير قبل الإقامة بشوي" : "تذكير قبل الأذان بشوي")
                if s.runs(before) { HStack { Text(verbatim: Words.t("قبلها بكم؟")).font(.subheadline).foregroundColor(skin.soft.color); Spacer(minLength: 4); Steps(skin: skin, name: Words.t(before.title), value: gaps.count == 1 ? Words.count(gaps.first!) : Words.t("متفرقة"), lit: false) { d in m.change { for i in 0..<5 { s.gap(before, i, s.gap(before, i) + d) } } } } }
            }
            if late { Card(skin: skin) { Fold(skin: skin, title: "وقت الإقامة بعد الأذان") { rows(.iqama, minutes: true, switches: false) } } }
            if s.runs(main) || s.runs(before) {
                Card(skin: skin) { Fold(skin: skin, title: "الصوت", value: id == Sounds.file ? s.ownName(k) ?? "" : Words.t(Sounds.find(id).name)) { which; SoundList(m: m, skin: skin, k: k) } }
                Card(skin: skin) { Fold(skin: skin, title: "كل صلاة لحالها") { which; rows(k, minutes: k != .iqama, switches: true) } }
                Chip(skin: skin, text: Words.t("جرّب التنبيه كامل")) { Task { await m.attempt(k) } }.fixedSize(horizontal: false, vertical: true).pane(skin, 18)
            }
            if !late { Card(skin: skin) {
                Toggle(isOn: Binding(get: { s.alarm && Alarms.can }, set: { v in
                    if !v { m.change { s.alarm = false }; return }
                    Task { if await Alarms.ask() { m.change { s.alarm = true } } else { m.objectWillChange.send(); m.say("المنبّه يحتاج إذنك من إعدادات التطبيق") } }
                })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("الأذان مثل المنبّه")).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t(Alarms.can ? "يطلع حتى لو الجوال صامت، ويستمر لين توقفه" : "يحتاج نظام iOS 26 أو أحدث")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) } }.toggleStyle(Switch(skin: skin)).disabled(!Alarms.can)
                if s.alarm && Alarms.can {   // for the sleeper's Fajr, and not for the hours at work
                    Text(verbatim: Words.t("للصلوات المختارة بس، والباقي تنبيه عادي.")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
                    Cells(least: 88) { ForEach(0..<5, id: \.self) { i in Chip(skin: skin, text: Words.t(Times.names[i]), on: s.alarm(i)) { m.change { s.alarm(i, !s.alarm(i)) } }.accessibilityLabel(Words.t("الأذان مثل المنبّه") + ": " + Words.t(Times.names[i])).accessibilityAddTraits(s.alarm(i) ? .isSelected : []) } }
                }
            } }
            if !late { DaysCard(m: m, skin: skin) }
            if let u = m.until { let d = s.times().day(of: u)
                VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("التنبيهات جاهزة إلى %s", Words.day(Times.weekday(d)) + " " + Times.gregorianText(d))).font(.footnote.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t("الآيفون يحفظ عدد محدود من التنبيهات. افتح التطبيق مرة كل كم يوم وتتجدد لحالها.")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }.padding(.horizontal, 8)
            }
        }
        .onDisappear { if m.playing != "full" { m.quiet() } }
    }
}

// SETTINGS: the look first, then what is set once
/// Light, dark, or with the phone: for the app and its widgets.
struct Looks: View { @ObservedObject var m: Model; let skin: Skin
    var body: some View { Card(skin: skin, title: "المظهر") { HStack(spacing: 8) { ForEach(Store.Mode.allCases, id: \.rawValue) { x in Chip(skin: skin, text: Words.t(x.name), on: m.store.mode == x, lines: 1) { m.change { m.store.mode = x } }.accessibilityIdentifier("mode\(x.rawValue)") } } } }
}
struct Colors: View { @ObservedObject var m: Model; let skin: Skin
    var body: some View {
        let s = m.store
        Card(skin: skin, title: "اللون") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 10) { ForEach(Array(Skin.swatches.enumerated()), id: \.offset) { _, c in
                let on = abs(s.hue - c.hue) < 0.6 && abs(s.strength - c.k) < 0.026
                Button { m.change { s.color(c.hue, c.k) } } label: { Circle().fill(Skin.sample(c.hue, c.k)).frame(width: 38, height: 38).overlay(Circle().strokeBorder(skin.ink.color, lineWidth: on ? 3 : 0).padding(-5)).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(.plain).accessibilityLabel(Words.t(c.name)).accessibilityAddTraits(on ? .isSelected : [])
            } }
            Fold(skin: skin, title: "لون من اختيارك") {
                Rail(name: Words.t("اللون"), colors: stride(from: 0.0, through: 360, by: 15).map { Skin.sample($0, max(0.35, s.strength)) }, at: s.hue / 360) { v in m.change { s.color(min(359, v * 360), s.strength < 0.05 ? 0.7 : s.strength) } }
                HStack { Text(verbatim: Words.t("هادي")); Spacer(); Text(verbatim: Words.t("قوي")) }.font(.footnote).foregroundColor(skin.soft.color).environment(\.layoutDirection, .leftToRight)
                Rail(name: Words.t("قوة اللون"), colors: stride(from: 0.0, through: 1, by: 0.1).map { Skin.sample(s.hue, $0) }, at: s.strength) { v in m.change { s.color(s.hue, v) } }
            }
            HStack(spacing: 8) { ForEach(Skin.Style.allCases, id: \.rawValue) { x in Chip(skin: skin, text: Words.t(x.name), on: skin.style == x) { m.change { s.style = x } } } }
            if !skin.day { Toggle(isOn: Binding(get: { s.black }, set: { v in m.change { s.black = v } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("خلفية سوداء")).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t("أسود كامل لشاشات AMOLED، مع أي لون تختاره")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) } }.toggleStyle(Switch(skin: skin)) }
        }
    }
}
struct Ornaments: View { @ObservedObject var m: Model; let skin: Skin
    var body: some View { Card(skin: skin, title: "الزينة") { Cells(least: 92) { ForEach(0...Ornament.all.count, id: \.self) { i in
        let on = skin.ornament == i, name = Words.t(i == 0 ? "بدون" : Ornament.all[i - 1].name)
        Button { m.change { m.store.ornament = i } } label: { VStack(spacing: 6) {
            ZStack { skin.back; Adorn(i: i, color: skin.accent.color.opacity(0.8), both: false, size: 88) }.frame(height: 62).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(skin.ink.color.opacity(on ? 1 : 0.16), lineWidth: on ? 3 : 1))
            Text(verbatim: name).font(.footnote.weight(on ? .bold : .regular)).foregroundColor(on ? skin.ink.color : skin.soft.color).lineLimit(1).minimumScaleFactor(0.7)
        } }.buttonStyle(.plain).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    } } } }
}
struct Settings: View {
    @ObservedObject var m: Model; let skin: Skin
    var body: some View {
        let t = m.store.times(), day = t.day(of: Demo.now)
        Page(skin: skin, title: Words.t("الإعدادات")) {
            Looks(m: m, skin: skin); Colors(m: m, skin: skin); Ornaments(m: m, skin: skin)
            Card(skin: skin) { Fold(skin: skin, title: "أيقونة التطبيق") { Icons(m: m, skin: skin) } }
            Card(skin: skin) { Fold(skin: skin, title: "اللغة", value: Words.lang.name) { Language(m: m, skin: skin) } }
            Card(skin: skin) { Fold(skin: skin, title: "تعديل المواقيت") {
                Text(verbatim: Words.t("قدّم أو أخّر وقت الأذان نفسه عشان يطابق مسجدك")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
                ForEach(t.of(day), id: \.index) { a in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) { Text(verbatim: Words.t(Times.names[a.index])).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: t.clock(a.at, half: true)).font(.footnote).foregroundColor(skin.soft.color) }; Spacer()
                        Steps(skin: skin, name: Words.t(Times.names[a.index]), value: signed(m.store.shift(a.index)), lit: m.store.shift(a.index) != 0) { d in m.change { m.store.shift(a.index, m.store.shift(a.index) + d) } }
                    }
                }
                if (0..<5).contains(where: { m.store.shift($0) != 0 }) { Chip(skin: skin, text: Words.t("رجّع الأوقات الأصلية")) { m.change { for i in 0..<5 { m.store.shift(i, 0) } } }.fixedSize(horizontal: false, vertical: true) }
            } }
            Card(skin: skin) { Fold(skin: skin, title: "مزايا التطبيق") { Features(m: m, skin: skin) } }
            Card(skin: skin) { About(m: m, skin: skin) }
        }
    }
}

/// The icon on the Home Screen. The phone itself says that it has changed.
struct Icons: View {
    @ObservedObject var m: Model; let skin: Skin
    static let own = 17, all = [own] + (1...27).filter { $0 != own }
    @State private var chosen = Icons.now
    static var now: Int { UIApplication.shared.alternateIconName.flatMap { Int($0.dropFirst(4)) } ?? own }
    /// The phone may refuse for a moment, while it still shows its word on the last change, or tell of an error though the icon did change.
    private func choose(_ n: Int, _ left: Int = 3) {
        guard n != Icons.now else { chosen = n; return }
        UIApplication.shared.setAlternateIconName(n == Icons.own ? nil : "Icon\(n)") { e in DispatchQueue.main.async {
            if e == nil || Icons.now == n { chosen = Icons.now } else if left > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { choose(n, left - 1) } } else { chosen = Icons.now; m.say("متجرك ما يسمح بتغيير الأيقونة") }
            if let e = e, Demo.on { NSLog("ICON %d now %d: %@", n, Icons.now, "\(e)") }
        } }
    }
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: UIDevice.current.userInterfaceIdiom == .pad ? 9 : 5), spacing: 10) { ForEach(Icons.all, id: \.self) { n in
            Button { choose(n) } label: {
                Group { if let i = UIImage(named: "Icon\(n)") { Image(uiImage: i).resizable() } else { Color.black } }.aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(skin.ink.color.opacity(n == chosen ? 1 : 0.18), lineWidth: n == chosen ? 3 : 1)).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(Words.t("الأيقونة رقم %d", ["\(n)"])).accessibilityAddTraits(n == chosen ? [.isButton, .isSelected] : .isButton)
        } }.onAppear { chosen = Icons.now }
    }
}

// HOW A WIDGET GETS ON THE SCREEN: iOS lets no app put it there by itself
struct Adding: View {
    @ObservedObject var m: Model; let skin: Skin
    private func sample<V: View>(_ w: CGFloat, _ h: CGFloat, _ name: String, _ v: V) -> some View {
        VStack(spacing: 8) { v.frame(width: w, height: h).background(Back(skin: skin)).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(skin.ink.color.opacity(0.14))).words(); Text(verbatim: Words.t(name)).font(.footnote).foregroundColor(skin.soft.color) }.allowsHitTesting(false)
    }
    private func lock<V: View>(_ v: V) -> some View { v.frame(width: 160, height: 66).padding(10).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.black.opacity(0.55))).words().allowsHitTesting(false) }
    private func step(_ n: Int, _ s: String) -> some View { HStack(alignment: .top, spacing: 12) { Text(verbatim: "\(n)").font(.subheadline.bold()).foregroundColor(skin.onMain.color).frame(width: 28, height: 28).background(Circle().fill(skin.main.color)); Text(verbatim: Words.t(s)).font(.body).foregroundColor(skin.ink.color).fixedSize(horizontal: false, vertical: true).padding(.top, 3) } }
    var body: some View {
        let t = m.store.times(), f = Face(t: t, n: t.now(Demo.now), skin: skin, place: m.store.place)
        Page(skin: skin, title: Words.t("أضف ودجت"), back: { m.adding = false }) {
            ScrollView(.horizontal, showsIndicators: false) { HStack(alignment: .top, spacing: 14) {
                sample(338, 158, "كلاسيك", Classic(f: f, family: .systemMedium)); sample(158, 158, "التاريخ", DateFace(f: f, family: .systemSmall)); sample(158, 158, "التسبيح", ZStack(alignment: .bottomTrailing) { Tally(count: m.store.count, sure: false, skin: skin); ZeroButton(sure: false, skin: skin) }); sample(338, 158, "قوس اليوم", ArcFace(f: f, family: .systemMedium)); sample(158, 158, "زهرة", Flower(f: f)); sample(338, 158, "التاريخ", DateFace(f: f, family: .systemMedium))
            }.padding(.horizontal, 16) }.padding(.horizontal, -16)
            Card(skin: skin, title: "الشاشة الرئيسية") { step(1, "اضغط مطوّل على مكان فاضي في الشاشة"); step(2, "اضغط «تعديل» فوق، ثم «إضافة أداة»"); step(3, "ابحث عن «أوان»، واختر الشكل والحجم") }
            Card(skin: skin, title: "شاشة القفل") { step(1, "اضغط مطوّل على شاشة القفل، ثم «تخصيص»"); step(2, "اضغط المكان اللي تحت الساعة، واختر «أوان»")
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) { lock(LockThree(f: f)); lock(LockDate(f: f)); lock(Lock(f: f, family: .accessoryRectangular)) }.padding(.horizontal, 20) }.padding(.horizontal, -20)
            }
            Text(verbatim: Words.t(Bridge.needed && !m.store.linked && m.widgets > 0 ? "متجرك ما ربط الودجت بالتطبيق. إذا ما تغيرت مدينته لحالها: اضغطه مطوّل، ثم «تعديل الأداة»." : "الودجت يتبع مدينتك ولونك. ولو تبي واحد لمدينة ثانية: اضغطه مطوّل، ثم «تعديل الأداة».")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 8)
            Chip(skin: skin, text: Words.t("إغلاق"), on: true) { m.adding = false }
        }
    }
}
