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
        }
    }
}
struct DhikrList: View {
    @ObservedObject var m: Model; let skin: Skin, list: Int
    @State private var said: [Int] = []
    @State private var stamp = 0
    private var items: [Adhkar.Item] { Adhkar.lists[list] }
    private func left(_ i: Int) -> Int { items[i].times - (i < said.count ? said[i] : 0) }
    private func tap(_ i: Int, _ p: ScrollViewProxy) {
        guard i < said.count, left(i) > 0 else { return }
        said[i] += 1; m.objectWillChange.send(); m.store.dhikr(list, [stamp] + said)
        guard left(i) == 0 else { UIImpactFeedbackGenerator(style: .light).impactOccurred(); return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let next = (i + 1..<items.count).first { left($0) > 0 } ?? items.count
        withAnimation(.easeOut(duration: 0.3)) { p.scrollTo(next, anchor: .top) }
    }
    private func card(_ i: Int, _ p: ScrollViewProxy) -> some View {
        let x = items[i], n = left(i)
        return Button { tap(i, p) } label: {
            VStack(alignment: .leading, spacing: 10) {
                if !x.note.isEmpty { Text(verbatim: Words.t(x.note)).font(.footnote.weight(.semibold)).foregroundColor(skin.accent.color).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                Text(verbatim: x.words).font(.system(.title2)).lineSpacing(9).foregroundColor(.white).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).environment(\.layoutDirection, .rightToLeft)
                HStack(spacing: 10) {
                    Text(verbatim: x.source).font(.caption).foregroundColor(skin.soft.color).multilineTextAlignment(.leading); Spacer(minLength: 6)
                    Group { if n == 0 { Image(systemName: "checkmark").font(.headline) } else { Text(verbatim: "\(n)").font(.headline).monospacedDigit() } }.foregroundColor(n == 0 ? skin.soft.color : skin.onMain.color).padding(.horizontal, 14).frame(minWidth: 54, minHeight: 36).background(Capsule().fill(n == 0 ? skin.chip.color : skin.main.color))
                }
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).pane(skin, 24).opacity(n == 0 ? 0.55 : 1)
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(x.words).accessibilityValue(n == 0 ? Words.t("تم") : Words.t("باقي %d", ["\(n)"])).accessibilityAddTraits(.isButton)
    }
    var body: some View {
        ScrollViewReader { p in
            Page(skin: skin, title: Words.t(Adhkar.names[list]), about: [Words.t("اضغط الذكر كل ما قلته")], back: { m.list = nil }) {
                ForEach(items.indices, id: \.self) { card($0, p).id($0) }
                if !said.isEmpty && Adhkar.done(list, said) == items.count {
                    Card(skin: skin, title: "خلصت، تقبّل الله منك") { Chip(skin: skin, text: Words.t("ابدأ من جديد")) { said = items.map { _ in 0 }; m.objectWillChange.send(); m.store.dhikr(list, [stamp] + said); withAnimation { p.scrollTo(0, anchor: .bottom) } } }.id(items.count)
                }
            }
        }.onAppear { let t = m.store.times(); stamp = Adhkar.stamp(list, t, t.now(Demo.now)); said = Adhkar.said(m.store, list, stamp) }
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
