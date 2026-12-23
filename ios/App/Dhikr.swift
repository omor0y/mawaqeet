import SwiftUI

/// The two doors on the first page: the adhkar of this hour, and the qibla.
struct Doors: View {
    @ObservedObject var m: Model; let skin: Skin
    static func progress(_ m: Model, _ list: Int) -> String? {
        let t = m.store.times(), said = Adhkar.said(m.store, list, Adhkar.stamp(list, t, t.now(Demo.now))), done = Adhkar.done(list, said)
        return done == 0 ? nil : done == said.count ? Words.t("خلصتها") : Words.t("قلت %d من %d", ["\(done)", "\(said.count)"])
    }
    var body: some View {
        let list = Adhkar.now(m.store, m.store.times().now(Demo.now))
        HStack(alignment: .top, spacing: 12) {
            Door(skin: skin, icon: "book.fill", name: Words.t(Adhkar.names[list]), says: Doors.progress(m, list) ?? Words.t("صحيحة، مع مصادرها")) { m.list = list; m.dhikr = true }
            Door(skin: skin, icon: "location.north.circle.fill", name: Words.t("القبلة"), says: Words.t("اتجاهها من مكانك")) { m.qibla = true }
        }.fixedSize(horizontal: false, vertical: true)
    }
}
struct Door: View {
    let skin: Skin, icon: String, name: String, says: String, tap: () -> Void
    var body: some View {
        Button(action: tap) {
            VStack(alignment: .leading, spacing: 5) {
                Image(systemName: icon).font(.title3).foregroundColor(skin.accent.color).padding(.bottom, 4)
                Text(verbatim: name).font(.headline).foregroundColor(.white).multilineTextAlignment(.leading); Text(verbatim: says).font(.footnote).foregroundColor(skin.soft.color).multilineTextAlignment(.leading)
            }.fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(Rectangle()).pane(skin, 24)
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}

/// All lists, and each of them.
struct DhikrPage: View {
    @ObservedObject var m: Model; let skin: Skin
    var body: some View { if let l = m.list { DhikrList(m: m, skin: skin, list: l).id(l) } else { all } }
    private func rows(_ title: String, _ r: Range<Int>) -> some View {
        Card(skin: skin, title: title) { VStack(spacing: 0) { ForEach(Array(r), id: \.self) { i in
            Button { m.list = i } label: { HStack(spacing: 10) { Text(verbatim: Words.t(Adhkar.names[i])).font(.body).foregroundColor(.white); Spacer(minLength: 6); Text(verbatim: "\(Adhkar.lists[i].count)").font(.subheadline).foregroundColor(skin.soft.color); Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundColor(skin.soft.color) }.frame(minHeight: 48).contentShape(Rectangle()) }.buttonStyle(.plain)
            if i < r.upperBound - 1 { Rectangle().fill(.white.opacity(0.1)).frame(height: 0.7) }
        } } }
    }
    private func door(_ i: Int) -> some View { Door(skin: skin, icon: ["sun.max.fill", "sunset.fill", "book.fill", "moon.fill"][i], name: Words.t(Adhkar.names[i]), says: Doors.progress(m, i) ?? "\(Adhkar.lists[i].count)") { m.list = i } }
    private var all: some View {
        Page(skin: skin, title: Words.t("الأذكار"), about: [Words.t("صحيحة، مع مصادرها")], back: { m.dhikr = false }) {
            HStack(alignment: .top, spacing: 12) { door(Adhkar.first[0]); door(Adhkar.first[1]) }.fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 12) { door(Adhkar.first[2]); door(Adhkar.first[3]) }.fixedSize(horizontal: false, vertical: true)
            rows("كل يوم", Adhkar.daily..<Adhkar.other); rows("في وقتها", Adhkar.other..<Adhkar.names.count)
            Card(skin: skin, title: "المصادر") { Text(verbatim: Words.t("النصوص من كتب الحديث الستة، ومصدر كل ذكر تحته. والصوت قراءة حمد الدريهم، من موقع دار الإسلام IslamHouse.com")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) }
        }
    }
}
/// A dhikr to a page. A press counts it, the last press leads on to the next that is not said yet, and a sweep or the buttons turn the pages.
struct DhikrList: View {
    @ObservedObject var m: Model; let skin: Skin, list: Int
    @State private var said: [Int] = []
    @State private var stamp = 0
    @State private var at = 0
    @State private var ahead = true
    @State private var pull = CGFloat(0)
    /// True while a finger draws the page aside. (The phone sets it back by itself, also when the scrolling takes the finger over and the sweep never ends.)
    @GestureState private var sweeping = false
    @State private var swept = Date.distantPast
    @State private var calm = Date.distantPast
    /// The dhikr that is said, but still heard: the page turns when the recording ends.
    @State private var waits: Int?
    static let sizes: [CGFloat] = [21, 24, 28, 32, 37, 43, 50]
    private var items: [Adhkar.Item] { Adhkar.lists[list] }
    private var all: Bool { !said.isEmpty && Adhkar.done(list, said) == items.count }
    /// A press is a press, not the end of a sweep.
    private var still: Bool { !sweeping && Date().timeIntervalSince(swept) > 0.15 }
    private func left(_ i: Int) -> Int { items[i].times - (i < said.count ? said[i] : 0) }
    private var before: Int? { at > 0 ? at - 1 : nil }
    private var after: Int? { if at >= items.count { return nil }; if at + 1 < items.count { return at + 1 }; if all { return items.count }; let n = Adhkar.next(list, said, at); return n == at ? nil : n }
    /// Which page this is, and how often its dhikr is still to be said: a long one hides the number at its foot.
    private var place: String { at >= items.count ? " " : Words.t("%d من %d", ["\(at + 1)", "\(items.count)"]) + (items[at].times > 1 && left(at) > 0 ? "  ·  " + Words.t("باقي %d", ["\(left(at))"]) : "") }
    private func turn(_ to: Int?) {
        guard let to = to else { return }
        waits = nil; if m.playing?.hasPrefix("voice") == true { m.quiet() }
        ahead = to > at; withAnimation(.easeOut(duration: 0.22)) { at = to }
    }
    private func keep() { m.objectWillChange.send(); m.store.dhikr(list, [stamp] + said) }
    private func tap(_ i: Int) {
        guard i == at, i < said.count, still, Date() > calm else { return }
        if left(i) <= 0 { said[i] = 0 }   // said already: it begins again
        said[i] += 1; keep()
        guard left(i) == 0 else { UIImpactFeedbackGenerator(style: .light).impactOccurred(); return }
        UINotificationFeedbackGenerator().notificationOccurred(.success); calm = Date().addingTimeInterval(0.7)
        if m.playing == "voice\(items[i].text)" { waits = i; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { if at == i { turn(Adhkar.next(list, said, i)) } }
    }
    /// The letter that makes the adhkar larger or smaller.
    private func size(_ by: Int) -> some View {
        let end = by > 0 ? DhikrList.sizes.count - 1 : 0
        return Button { m.objectWillChange.send(); m.store.reading += by } label: { Text(verbatim: "أ").font(.system(size: by > 0 ? 22 : 15, weight: .bold)).foregroundColor(.white).frame(width: 48, height: 44).background(Capsule().fill(skin.chip.color)).contentShape(Capsule()) }
            .buttonStyle(.plain).opacity(m.store.reading == end ? 0.4 : 1).disabled(m.store.reading == end).accessibilityLabel(Words.t(by > 0 ? "كبّر الخط" : "صغّر الخط"))
    }
    /// Two suras stand apart by less than an empty line.
    private func words(_ x: Adhkar.Item) -> some View {
        VStack(alignment: .leading, spacing: 14) { ForEach(Array(x.words.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, t in
            Text(verbatim: t).font(.custom("AwanNaskh-Regular", size: DhikrList.sizes[m.store.reading])).foregroundColor(.white).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        } }.environment(\.layoutDirection, .rightToLeft).environment(\.locale, Locale(identifier: "ar"))
    }
    private func voice(_ x: Adhkar.Item) -> some View {
        let on = m.playing == "voice\(x.text)"
        return Button { if still { m.hear(x) } } label: { Image(systemName: on ? "stop.fill" : "play.fill").font(.headline).foregroundColor(.white).frame(width: 48, height: 48).background(Circle().fill(skin.chip.color)).contentShape(Circle()) }.buttonStyle(.plain).accessibilityLabel(Words.t(on ? "وقّف" : "استمع")).padding(14)
    }
    private func card(_ i: Int) -> some View {
        let x = items[i], n = max(0, left(i))
        return Button { tap(i) } label: {
            VStack(alignment: .leading, spacing: 10) {
                if n == 0 { Label { Text(verbatim: Words.t("قلته كامل")) } icon: { Image(systemName: "checkmark.circle.fill") }.font(.subheadline.weight(.semibold)).foregroundColor(skin.accent.color) }
                if !x.note.isEmpty { Text(verbatim: Words.t(x.note)).font(.footnote.weight(.semibold)).foregroundColor(skin.accent.color).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                words(x).opacity(n == 0 ? 0.6 : 1)
                Spacer(minLength: 6)
                HStack(spacing: 10) {
                    if x.voice != nil { Color.clear.frame(width: 44, height: 44) }
                    Text(verbatim: x.source).font(.caption).foregroundColor(skin.soft.color).multilineTextAlignment(.leading); Spacer(minLength: 6)
                    if n == 0 { Color.clear.frame(width: 72, height: 44) } else { Text(verbatim: "\(n)").font(.title3.bold()).monospacedDigit().foregroundColor(skin.onMain.color).frame(minWidth: 66, minHeight: 46).background(Capsule().fill(skin.main.color)) }
                }
            }.padding(18).frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height * 0.42, alignment: .topLeading).contentShape(Rectangle()).pane(skin, 24)
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(x.words).accessibilityValue(n == 0 ? Words.t("قلته كامل") : Words.t("باقي %d", ["\(n)"])).accessibilityAddTraits(.isButton)
            .overlay(alignment: .bottomLeading) { if x.voice != nil { voice(x) } }
            .overlay(alignment: .bottomTrailing) { if n == 0 { Button { if still && Date() > calm { waits = nil; said[i] = 0; keep() } } label: { Text(verbatim: Words.t("أعده")).font(.subheadline.weight(.semibold)).foregroundColor(.white).padding(.horizontal, 16).frame(minHeight: 46).background(Capsule().fill(skin.chip.color)).contentShape(Capsule()) }.buttonStyle(.plain).padding(16) } }
    }
    private var bars: some View {
        HStack(spacing: 4) { ForEach(items.indices, id: \.self) { i in Capsule().fill(left(i) <= 0 ? skin.accent.color : i == at ? .white : .white.opacity(0.22)).frame(height: i == at ? 8 : 5) } }.frame(height: 8).padding(.horizontal, 6).accessibilityHidden(true)
    }
    private func aside(_ g: DragGesture.Value) -> Bool { abs(g.translation.width) > 1.5 * abs(g.translation.height) }
    private var sweep: some Gesture {
        DragGesture(minimumDistance: 18, coordinateSpace: .global)
            .updating($sweeping) { g, on, _ in if aside(g) { on = true } }
            .onChanged { g in if sweeping || aside(g) { pull = g.translation.width * 0.5 } }
            .onEnded { g in
                let w = g.translation.width; guard pull != 0 || aside(g) else { return }
                swept = Date(); if abs(w) > 56 { turn(Words.rtl == (w > 0) ? after : before) }
                withAnimation(.easeOut(duration: 0.2)) { pull = 0 }
            }
    }
    var body: some View {
        ScrollViewReader { p in
            Page(skin: skin, title: Words.t(Adhkar.names[list]), about: [place], back: { m.list = nil }, tools: AnyView(HStack(spacing: 8) { size(-1); size(1) })) {
                bars
                Group {
                    if at < items.count { card(at) } else {
                        Card(skin: skin, title: "خلصت، تقبّل الله منك") { Chip(skin: skin, text: Words.t("ابدأ من جديد")) { said = items.map { _ in 0 }; keep(); turn(0) } }
                    }
                }.id(at).transition(.asymmetric(insertion: .move(edge: ahead ? .trailing : .leading).combined(with: .opacity), removal: .opacity)).offset(x: pull)
                HStack(spacing: 12) {
                    Chip(skin: skin, text: Words.t("السابق")) { turn(before) }.opacity(before == nil ? 0.35 : 1).disabled(before == nil)
                    Chip(skin: skin, text: Words.t("التالي")) { turn(after) }.opacity(after == nil ? 0.35 : 1).disabled(after == nil)
                }.fixedSize(horizontal: false, vertical: true)
                if Adhkar.done(list, said) == 0 { Text(verbatim: Words.t("اضغط الذكر كل ما قلته، واسحب يمين أو يسار للتقليب")).font(.footnote).foregroundColor(skin.soft.color).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
            }.simultaneousGesture(sweep).onChange(of: at) { _ in p.scrollTo("head", anchor: .top) }.onChange(of: sweeping) { on in if !on { swept = Date(); withAnimation(.easeOut(duration: 0.2)) { pull = 0 } } }
        }
        .onAppear { let t = m.store.times(); stamp = Adhkar.stamp(list, t, t.now(Demo.now)); said = Adhkar.said(m.store, list, stamp); at = Adhkar.next(list, said, -1) }
        .onChange(of: m.playing) { v in if v == nil, let i = waits { waits = nil; if at == i { turn(Adhkar.next(list, said, i)) } } }
        .onDisappear { if m.playing?.hasPrefix("voice") == true { m.quiet() } }
    }
}

/// Which days the app reminds of.
struct DaysCard: View {
    @ObservedObject var m: Model; let skin: Skin
    private func line(_ g: Int, _ name: String, _ says: String) -> some View {
        Toggle(isOn: Binding(get: { m.store.days(g) }, set: { v in m.change { m.store.days(g, v) } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t(name)).font(.body.weight(.semibold)).foregroundColor(.white); Text(verbatim: Words.t(says)).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) } }.toggleStyle(Switch(skin: skin))
    }
    var body: some View {
        Card(skin: skin) { Fold(skin: skin, title: "تذكيرات الصيام والجمعة") {
            Text(verbatim: Words.t("تذكير هادي في الليلة اللي قبل، ومعه الحديث. حسب تقويم أم القرى، والعبرة بالإعلان الرسمي.")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
            line(Days.white, "الأيام البيض", "13 و14 و15 من كل شهر هجري"); line(Days.seasons, "المواسم", "رمضان، وست شوال، وعشر ذي الحجة، وعرفة، وعاشوراء، والعيدين")
            line(Days.week, "الاثنين والخميس", "صيام التطوع كل أسبوع"); line(Days.friday, "الجمعة", "تذكير الصبح بالصلاة على النبي ﷺ")
        } }
    }
}
