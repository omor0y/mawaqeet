import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

struct Root: View {
    @ObservedObject var m: Model
    var body: some View {
        let skin = Skin(m.store)
        ZStack(alignment: .bottom) {
            if !m.store.asked { First(m: m, skin: skin) } else {
                TabView(selection: $m.tab) {
                    Today(m: m, skin: skin).tabItem { Label(Words.t("اليوم"), systemImage: "sun.max") }.tag(0)
                    Alerts(m: m, skin: skin).tabItem { Label(Words.t("التنبيهات"), systemImage: "bell") }.tag(1)
                    Look(m: m, skin: skin).tabItem { Label(Words.t("الشكل"), systemImage: "paintpalette") }.tag(2)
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
                    VStack(alignment: .leading, spacing: 9) { Text(verbatim: Words.t("تبي التطبيق يذكرك بالصلاة؟")).font(.title3.bold()).foregroundColor(.white); Text(verbatim: Words.t("ينبهك قبل الأذان ووقته وقبل الإقامة، وهذي أهم فايدة فيه.")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading)
                    Chip(skin: skin, text: Words.t("فعّلها"), on: true) { Task { await m.turnOn() } }; Chip(skin: skin, text: Words.t("لا تذكرني")) { m.store.silence = true; m.asking = false }
                }
            }
        }.animation(.easeOut(duration: 0.25), value: m.offered || m.asking).environment(\.layoutDirection, Words.rtl ? .rightToLeft : .leftToRight).id(Words.lang.rawValue)
    }
}

/// A window over the foot of the page.
struct Sheet<C: View>: View {
    let skin: Skin, away: () -> Void; @ViewBuilder let content: () -> C
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture(perform: away)
            VStack(spacing: 14) { content() }.fixedSize(horizontal: false, vertical: true).padding(22).background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Tone(0.26, 0.05 * skin.k, skin.hue).color)).frame(maxWidth: 460).padding(.horizontal, 14).padding(.bottom, 14)
        }.transition(.opacity)
    }
}

// THE FIRST DAY in four short steps: the language, the place, the alerts, the look. All of it can be changed later.
struct First: View {
    @ObservedObject var m: Model; let skin: Skin
    static let titles = ["اختر لغتك", "وين أنت؟", "وش التنبيهات اللي تبيها؟", "اختر شكلك"], why = ["كل التطبيق والتنبيهات تصير بلغتك", "عشان نحسب المواقيت لمكانك", "تقدر تغيّرها أو توقفها أي وقت", "اللون والطابع للتطبيق والودجت"]
    private var s: Store { m.store }
    private func to(_ n: Int) {
        if n == 2 && !s.placed { m.say("اختر مدينتك أول، أو استخدم موقعك"); return }
        m.quiet(); if n == First.titles.count { m.change { s.asked = true }; m.tab = 0; m.offer() } else { withAnimation(.easeOut(duration: 0.2)) { m.step = max(0, n) } }
    }
    var body: some View {
        ZStack(alignment: .bottom) {
            Page(skin: skin, title: Words.t(First.titles[m.step]), about: [Words.t(First.why[m.step])], low: 110) {
                switch m.step {
                case 0: Language(m: m, skin: skin)
                case 1: City(m: m, skin: skin)
                case 2:
                    if m.allowed == .denied { Denied(skin: skin) }
                    Card(skin: skin) { ForEach([(Alert.Kind.before, "قبله بعشر دقائق"), (.adhan, "وقت الأذان بالضبط"), (.near, "قبلها بخمس دقائق")], id: \.1) { k, w in
                        Toggle(isOn: Binding(get: { s.runs(k) }, set: { v in m.change { s.runs(k, v) } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t(k.name)).font(.body.weight(.semibold)).foregroundColor(.white); Text(verbatim: Words.t(w)).font(.footnote).foregroundColor(skin.soft.color) } }.toggleStyle(Switch(skin: skin))
                    } }
                    Card(skin: skin, title: "صوت الأذان", about: "اضغط الصوت تسمعه") { Cells(least: 130) { ForEach([Sounds.first, Sounds.say, "adhan_makkah_short", "adhan_makkah"], id: \.self) { id in Chip(skin: skin, text: Words.t(Sounds.find(id).name), on: s.sound(.adhan) == id) { if s.sound(.adhan) != id { m.change { s.sound(.adhan, id) } }; m.hear(id, .adhan) } } } }
                default: Styles(m: m, skin: skin); Hues(m: m, skin: skin)
                }
            }
            HStack {
                Chip(skin: skin, text: Words.t("رجوع"), wide: false) { to(m.step - 1) }.opacity(m.step == 0 ? 0 : 1).disabled(m.step == 0)
                Spacer(); HStack(spacing: 6) { ForEach(0..<First.titles.count, id: \.self) { i in Capsule().fill(i == m.step ? skin.accent.color : .white.opacity(0.3)).frame(width: i == m.step ? 22 : 8, height: 8) } }.accessibilityElement(children: .ignore).accessibilityLabel("\(m.step + 1) / \(First.titles.count)"); Spacer()
                Chip(skin: skin, text: Words.t(m.step == First.titles.count - 1 ? "ابدأ" : "التالي"), on: m.step != 1 || s.placed, wide: false) { to(m.step + 1) }
            }.padding(10).pane(skin, 28).padding(.horizontal, 20).padding(.bottom, 6).frame(maxWidth: 480)
        }
    }
}
struct Denied: View {
    let skin: Skin
    var body: some View { Card(skin: skin, title: "ما بتسمع التنبيه", about: "إشعارات التطبيق مقفولة من إعدادات الجهاز.") { Chip(skin: skin, text: Words.t("افتح الإعدادات"), on: true) { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) } } }
}
struct Language: View {
    @ObservedObject var m: Model; let skin: Skin
    var body: some View { Card(skin: skin, title: "اللغة") { Cells(least: 92) { ForEach(Words.Lang.allCases, id: \.rawValue) { l in Chip(skin: skin, text: l.name, on: Words.lang == l) { m.change { m.store.lang = l } } } } } }
}
struct City: View {
    @ObservedObject var m: Model; let skin: Skin
    @State private var open = false
    var body: some View {
        Card(skin: skin) {
            HStack { VStack(alignment: .leading, spacing: 6) { Text(verbatim: Words.t("المدينة")).font(.headline).foregroundColor(.white); Text(verbatim: m.store.placed ? m.store.place : Words.t("حدد موقعك، أو اختر مدينتك من القائمة")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 8); if m.store.placed { Chip(skin: skin, text: Words.t(open ? "إغلاق" : "تغيير"), wide: false) { open.toggle() } } }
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
        Page(skin: skin, title: m.store.place, about: [Times.hijriText(day, year: true) + "  ·  " + Times.gregorianText(day)]) {
            if let n = m.news { Card(skin: skin) { NewsWords(n: n, skin: skin); Chip(skin: skin, text: Words.t("نزّل التحديث"), on: true) { UIApplication.shared.open(n.url) } } }
            if m.allowed == .denied { Card(skin: skin) { HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) { Text(verbatim: Words.t("التنبيهات مقفولة")).font(.headline).foregroundColor(.white); Text(verbatim: Words.t("ما بيوصلك تنبيه الأذان ولا الإقامة")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0)
                Chip(skin: skin, text: Words.t("فعّلها"), on: true, wide: false) { Task { await m.turnOn() } }
            } } }
            TimelineView(.periodic(from: .now, by: 1)) { x in Hero(t: t, n: t.now(Demo.on ? Demo.now : x.date), skin: skin) }
            City(m: m, skin: skin); Language(m: m, skin: skin)
            Card(skin: skin, title: "تعديل المواقيت", about: "قدّم أو أخّر وقت الأذان نفسه عشان يطابق مسجدك") {
                ForEach(t.of(day), id: \.index) { a in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) { Text(verbatim: Words.t(Times.names[a.index])).font(.body.weight(.semibold)).foregroundColor(.white); Text(verbatim: t.clock(a.at, half: true)).font(.footnote).foregroundColor(skin.soft.color) }; Spacer()
                        Steps(skin: skin, name: Words.t(Times.names[a.index]), value: signed(m.store.shift(a.index)), lit: m.store.shift(a.index) != 0) { d in m.change { m.store.shift(a.index, m.store.shift(a.index) + d) } }
                    }
                }
            }
            About(m: m, skin: skin)
        }
    }
}
func signed(_ v: Int) -> String { v == 0 ? "0" : (v > 0 ? "\u{200E}+" : "\u{200E}−") + "\(abs(v))" }
struct Hero: View {
    let t: Times, n: Times.Now, skin: Skin
    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: Words.t("باقي على %s", n.next.name)).font(.title3.weight(.semibold)).foregroundColor(.white)
                Text(verbatim: Times.span(n.next.at.timeIntervalSince(n.now).rounded(.up))).font(.system(size: 62, weight: .bold)).monospacedDigit().foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.5)
                GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Color.white.opacity(0.24)); Capsule().fill(Color.white).frame(width: max(7, g.size.width * n.share)) } }.frame(height: 7)
                HStack { Text(verbatim: Words.t("مضى على %s", n.prev.name)).font(.subheadline).foregroundColor(.white.opacity(0.84)); Spacer(); Text(verbatim: Times.span(n.now.timeIntervalSince(n.prev.at))).font(.headline).monospacedDigit().foregroundColor(.white) }
            }.padding(22).frame(maxWidth: .infinity, alignment: .leading).pane(skin, 30).accessibilityElement(children: .combine)
            VStack(spacing: 12) {
                HStack(spacing: 4) { ForEach(n.five, id: \.index) { a in
                    let next = a == n.next, c = next ? skin.onMain.color : a.at <= n.now ? skin.soft.color : Color.white
                    VStack(spacing: 7) { Line(a.name, 14, c, next ? .semibold : .regular); Line(t.clock(a.at), 17, c, .bold) }.padding(.vertical, 13).frame(maxWidth: .infinity).background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(next ? skin.main.color : .clear)).accessibilityElement(children: .combine)
                } }
                HStack(spacing: 4) { ForEach([("الشروق", n.sunrise), ("نصف الليل", n.midnight), ("الثلث الأخير", n.lastThird)], id: \.0) { x in VStack(spacing: 3) { Line(Words.t(x.0), 12, skin.soft.color); Line(t.clock(x.1), 14, .white, .semibold) }.frame(maxWidth: .infinity) } }
            }.padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 14).pane(skin)
        }
    }
}
struct NewsWords: View {
    let n: Model.News, skin: Skin
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(verbatim: Words.t("تحديث جديد %s", n.name)).font(.title3.bold()).foregroundColor(.white)
            if !n.about.isEmpty { Text(verbatim: n.about).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }
            Text(verbatim: Words.t("ينزل الملف من المتصفح، وثبّته من نفس متجرك")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct About: View {
    @ObservedObject var m: Model; let skin: Skin
    private let sources = ["2ndFeb2011MakkahMaghribAzanBySheikhNaif", "12thAug2009MakkahFajrAzan", "MadinahAzanByFaisalNoman", "MadinahFajrAzan", "Iqamah-makkah"]
    var body: some View {
        Card(skin: skin, title: "عن التطبيق", about: "التطبيق ما يجمع عنك شي. النت للتحديث، ولاسم مكانك إذا استخدمت موقعك.") {
            HStack { Text(verbatim: Words.t("الإصدار %s", Model.version)).font(.subheadline).foregroundColor(.white); Spacer(); Chip(skin: skin, text: m.news.map { Words.t("حدّث إلى %s", $0.name) } ?? Words.t(m.looking ? "أبحث…" : "ابحث عن تحديث"), on: m.news != nil, wide: false) { if m.news != nil { m.offered = true } else { Task { await m.look(true) } } } }
            Toggle(isOn: Binding(get: { m.store.beta }, set: { v in m.objectWillChange.send(); m.store.beta = v; m.store.news = nil; m.known(); Task { await m.look(true) } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("النسخ التجريبية")).font(.body.weight(.semibold)).foregroundColor(.white); Text(verbatim: Words.t("يوصلك الجديد قبل غيرك، وممكن تلقى فيه أخطاء")).font(.footnote).foregroundColor(skin.soft.color) } }.toggleStyle(Switch(skin: skin))
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: Words.t("المصادر")).font(.footnote.weight(.semibold)).foregroundColor(skin.soft.color)
                ForEach(sources, id: \.self) { Link($0, destination: URL(string: "https://archive.org/details/" + $0)!).font(.caption2).lineLimit(1).tint(skin.accent.color) }
                Text(verbatim: "Piper: kareem, john, fasih").font(.caption2).foregroundColor(skin.soft.color)
            }
        }
    }
}

// ALERTS
struct Alerts: View {
    @ObservedObject var m: Model; let skin: Skin
    @State private var k = Alert.Kind.adhan
    @State private var picking = false
    private var s: Store { m.store }
    private func value(_ i: Int) -> String {
        let g = s.gap(k, i)
        switch k { case .before, .near: return Words.count(g); case .iqama: return Words.count(g); case .adhan: return g == 0 ? Words.t("بوقته") : g < 0 ? Words.t("قبل %s", Words.count(-g)) : Words.t("بعد %s", Words.count(g)) }
    }
    var body: some View {
        let t = s.times(), five = t.of(t.day(of: Demo.now))
        Page(skin: skin, title: Words.t("التنبيهات"), about: [Words.t("قبل الأذان والإقامة، وعندهم")]) {
            if m.allowed == .denied { Denied(skin: skin) }
            Card(skin: skin) {
                Cells(least: 76) { ForEach(Alert.Kind.order, id: \.rawValue) { x in Chip(skin: skin, text: Words.t(x.name), on: k == x) { m.quiet(); k = x } } }
                Toggle(isOn: Binding(get: { s.runs(k) }, set: { v in m.change { s.runs(k, v) } })) { Text(verbatim: Words.t(k.title)).font(.headline).foregroundColor(.white) }.toggleStyle(Switch(skin: skin))
                if s.runs(k) { ForEach(five, id: \.index) { a in
                    let on = s.on(k, a.index)
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) { Line(Words.t(Times.names[a.index]), 16, .white, .semibold); Line(t.clock(Alert(s, k, a).at, half: true), 13, skin.soft.color) }; Spacer(minLength: 2)
                        Steps(skin: skin, name: Words.t(k.title) + " " + Words.t(Times.names[a.index]), value: value(a.index), lit: k == .adhan && s.gap(k, a.index) != 0) { d in m.change { s.gap(k, a.index, s.gap(k, a.index) + d) } }.opacity(on ? 1 : 0.4).disabled(!on)
                        Toggle("", isOn: Binding(get: { on }, set: { v in m.change { s.on(k, a.index, v) } })).toggleStyle(Switch(skin: skin, word: false)).accessibilityLabel(Words.t(Times.names[a.index]))
                    }
                } }
            }
            Card(skin: skin, about: "اضغط الصوت تسمعه، واضغطه مرة ثانية يوقف.") {
                ForEach(Sounds.Group.allCases, id: \.rawValue) { g in
                    let l = Sounds.of(g, k)
                    if !l.isEmpty { VStack(alignment: .leading, spacing: 9) {
                        Text(verbatim: Words.t(g.name)).font(.subheadline.weight(.semibold)).foregroundColor(skin.soft.color)
                        Cells(least: g == .voice ? 200 : 98) { ForEach(l) { x in Chip(skin: skin, text: (m.playing == x.id ? "■ " : "") + (x.id == Sounds.file ? s.ownName(k) ?? Words.t(x.name) : Words.t(x.name)), on: s.sound(k) == x.id) {
                            if x.id == Sounds.file && (s.sound(k) == x.id || s.ownName(k) == nil) { m.quiet(); picking = true; return }
                            if s.sound(k) != x.id { m.change { s.sound(k, x.id) } }
                            m.hear(x.id, k)
                        } } }
                        if g == .adhan || g == .iqama { Text(verbatim: Words.t("الآيفون يشغّل نص دقيقة بالكثير. اضغط الإشعار ويكمل كامل داخل التطبيق.")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }
                    } }
                }
                Chip(skin: skin, text: Words.t("جرّب التنبيه كامل")) { Task { await m.attempt(k) } }
            }
            Card(skin: skin) {
                Toggle(isOn: Binding(get: { s.alarm && Alarms.can }, set: { v in
                    if !v { m.change { s.alarm = false }; return }
                    Task { if await Alarms.ask() { m.change { s.alarm = true } } else { m.objectWillChange.send(); m.say("المنبّه يحتاج إذنك من إعدادات التطبيق") } }
                })) { Text(verbatim: Words.t("الأذان مثل المنبّه")).font(.headline).foregroundColor(.white) }.toggleStyle(Switch(skin: skin)).disabled(!Alarms.can)
                Text(verbatim: Words.t(Alarms.can ? "يطلع حتى لو الجوال صامت، ويستمر لين توقفه" : "يحتاج نظام iOS 26 أو أحدث")).font(.subheadline).foregroundColor(skin.soft.color)
            }
            if let u = m.until { Card(skin: skin) {
                Text(verbatim: Words.t("التنبيهات جاهزة إلى %s", Words.day(Times.weekday(t.day(of: u))) + " " + Times.gregorianText(t.day(of: u)))).font(.headline).foregroundColor(.white)
                Text(verbatim: Words.t("الآيفون يحفظ عدد محدود من التنبيهات. افتح التطبيق مرة كل كم يوم وتتجدد لحالها.")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
            } }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.audio]) { r in if case .success(let u) = r { m.keep(u, k) } }
        .onDisappear { if m.playing != "full" { m.quiet() } }
    }
}

// LOOK
struct Styles: View { @ObservedObject var m: Model; let skin: Skin
    var body: some View { Card(skin: skin, title: "الطابع") { Cells(least: 90) { ForEach(Skin.Style.allCases, id: \.rawValue) { x in Chip(skin: skin, text: Words.t(x.name), on: skin.style == x) { m.change { m.store.style = x } } } } } }
}
struct Hues: View { @ObservedObject var m: Model; let skin: Skin
    var body: some View { Card(skin: skin, title: "اللون") { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 12) { ForEach(Array(Skin.hues.enumerated()), id: \.offset) { i, h in
                Button { m.change { m.store.hue = h } } label: { Circle().fill(Skin.sample(h)).frame(width: 42, height: 42).overlay(Circle().strokeBorder(.white, lineWidth: m.store.hue == h ? 3 : 0).padding(-5)).frame(maxWidth: .infinity, minHeight: 54) }.buttonStyle(.plain).accessibilityLabel(Words.t("لون %d").replacingOccurrences(of: "%d", with: "\(i + 1)")).accessibilityAddTraits(m.store.hue == h ? .isSelected : [])
            } } } }
}
struct Look: View {
    @ObservedObject var m: Model; let skin: Skin
    private func sample<V: View>(_ w: CGFloat, _ h: CGFloat, _ name: String, _ v: V) -> some View {
        VStack(spacing: 8) { v.frame(width: w, height: h).background(skin.back).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.14))).words(); Text(verbatim: Words.t(name)).font(.footnote).foregroundColor(skin.soft.color) }.allowsHitTesting(false)
    }
    var body: some View {
        let t = m.store.times(), f = Face(t: t, n: t.now(Demo.now), skin: skin, place: m.store.place)
        Page(skin: skin, title: Words.t("الشكل"), about: [Words.t("لونك للتطبيق والودجت")]) {
            Styles(m: m, skin: skin); Hues(m: m, skin: skin)
            Card(skin: skin, title: "الودجت", about: "اضغط مطوّل على الشاشة الرئيسية، ثم «تعديل»، ثم «إضافة ودجت»، وابحث عن مواقيت الصلاة. ولشاشة القفل: اضغط عليها مطوّل، ثم «تخصيص».") {
                ScrollView(.horizontal, showsIndicators: false) { HStack(alignment: .top, spacing: 14) {
                    sample(338, 158, "كلاسيك", Classic(f: f, family: .systemMedium)); sample(158, 158, "التسبيح", ZStack(alignment: .bottomTrailing) { Tally(count: m.store.count, sure: false, skin: skin); ZeroButton(sure: false, skin: skin) }); sample(158, 158, "زهرة", Flower(f: f)); sample(338, 158, "قوس اليوم", ArcFace(f: f, family: .systemMedium)); sample(158, 158, "كلاسيك", Classic(f: f, family: .systemSmall)); sample(158, 158, "قوس اليوم", ArcFace(f: f, family: .systemSmall))
                } }.padding(.horizontal, -20).padding(.leading, 0)
                Text(verbatim: Words.t(Store.group == nil ? "متجرك ما ربط الودجت بالتطبيق. لتغيير المدينة أو اللون: اضغط الودجت مطوّل، ثم «تعديل الودجت»." : "الودجت يتبع مدينتك ولونك. ولو تبي ودجت لمدينة ثانية: اضغطه مطوّل، ثم «تعديل الودجت».")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
