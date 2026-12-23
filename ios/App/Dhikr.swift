import SwiftUI

/// The doors on the first page: the adhkar that are needed most, all the others, and the qibla.
struct Doors: View {
    @ObservedObject var m: Model; let skin: Skin
    static func progress(_ m: Model, _ list: Int) -> String? {
        let t = m.store.times(), said = Adhkar.said(m.store, list, Adhkar.stamp(list, t, t.now(Demo.now))), done = Adhkar.done(list, said)
        return done == 0 ? nil : done == said.count ? Words.t("خلصتها") : Words.t("قلت %d من %d", ["\(done)", "\(said.count)"])
    }
    var body: some View {
        let now = Adhkar.now(m.store, m.store.times().now(Demo.now))
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Door(skin: skin, icon: "book.fill", name: Words.t(Adhkar.names[Adhkar.after]), says: Doors.progress(m, Adhkar.after) ?? Words.t("صحيحة، مع مصادرها")) { m.list = Adhkar.after; m.dhikr = true }
                Door(skin: skin, icon: "books.vertical.fill", name: Words.t("كل الأذكار"), says: now == Adhkar.after ? Words.t("الصباح والمساء والنوم وغيرها") : Words.t("الحين وقت %s", Words.t(Adhkar.names[now]))) { m.list = nil; m.dhikr = true }
            }.fixedSize(horizontal: false, vertical: true)
            Button { m.qibla = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "location.north.circle.fill").font(.title2).foregroundColor(skin.accent.color)
                    VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t("القبلة")).font(.headline).foregroundColor(skin.ink.color); Text(verbatim: Words.t("اتجاهها من مكانك")).font(.footnote).foregroundColor(skin.soft.color) }; Spacer(minLength: 4)
                    Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundColor(skin.soft.color)
                }.padding(18).frame(maxWidth: .infinity).contentShape(Rectangle()).pane(skin, 24)
            }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        }
    }
}
struct Door: View {
    let skin: Skin, icon: String, name: String, says: String, tap: () -> Void
    var body: some View {
        Button(action: tap) {
            VStack(alignment: .leading, spacing: 5) {
                Image(systemName: icon).font(.title3).foregroundColor(skin.accent.color).padding(.bottom, 4)
                Text(verbatim: name).font(.headline).foregroundColor(skin.ink.color).multilineTextAlignment(.leading); Text(verbatim: says).font(.footnote).foregroundColor(skin.soft.color).multilineTextAlignment(.leading)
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
            Button { m.list = i } label: { HStack(spacing: 10) { Text(verbatim: Words.t(Adhkar.names[i])).font(.body).foregroundColor(skin.ink.color); Spacer(minLength: 6); Text(verbatim: "\(Adhkar.lists[i].count)").font(.subheadline).foregroundColor(skin.soft.color); Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundColor(skin.soft.color) }.frame(minHeight: 48).contentShape(Rectangle()) }.buttonStyle(.plain)
            if i < r.upperBound - 1 { Rectangle().fill(skin.ink.color.opacity(0.1)).frame(height: 0.7) }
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
/// One list while it is read: how often each dhikr was said, and which one is open. It keeps its own state, so that a press redraws the number and nothing else.
@MainActor final class Reading: ObservableObject {
    let list: Int, items: [Adhkar.Item]
    private let m: Model, stamp: Int
    /// All that the page shows, in one piece: what was said and where the reader is change together, or a page is drawn that never was.
    struct Now { var said: [Int], at: Int, pressed = 0 }   // pressed grows with every press: the number shows for a moment behind the words
    @Published private(set) var now: Now
    var said: [Int] { now.said }
    var at: Int { now.at }
    var pressed: Int { now.pressed }
    /// The dhikr that is said, but still heard: the page turns when the recording ends.
    private var waits: Int?
    private var calm = Date.distantPast
    private let light = UIImpactFeedbackGenerator(style: .light), full = UINotificationFeedbackGenerator()

    init(_ m: Model, _ list: Int) {
        let t = m.store.times(), s = Adhkar.stamp(list, t, t.now(Demo.now)); self.m = m; self.list = list; items = Adhkar.lists[list]; stamp = s
        let l = Adhkar.said(m.store, list, s); now = Now(said: l, at: Adhkar.next(list, l, -1)); light.prepare()
    }
    func count(_ i: Int) -> Int { Adhkar.count(said[i]) }
    func done(_ i: Int) -> Bool { said[i] >= items[i].times }
    /// Left or begun again, and not finished.
    func open(_ i: Int) -> Bool { said[i] < 0 }
    var begun: Bool { said.contains { $0 != 0 } }
    var left: Int { items.count - Adhkar.done(list, said) }

    private func become(_ n: Now, _ how: Animation) { withAnimation(how) { now = n }; m.store.dhikr(list, [stamp] + n.said) }
    private func hush() { waits = nil; if m.playing?.hasPrefix("voice") == true { m.quiet() } }
    func press() {
        guard at < items.count, Date() > calm else { return }; let i = at; var x = now
        if done(i) { x.said[i] = -1 }   // said already: it begins again
        let n = Adhkar.count(x.said[i]) + 1, all = n >= items[i].times
        x.said[i] = all ? items[i].times : x.said[i] < 0 ? -n - 1 : n; x.pressed += 1; become(x, .spring(response: 0.32, dampingFraction: 0.72))
        guard all else { light.impactOccurred(); light.prepare(); return }
        full.notificationOccurred(.success); calm = Date().addingTimeInterval(0.75)
        if m.playing == "voice\(items[i].text)" { waits = i; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { if self.at == i { self.on() } }
    }
    /// To the next that is not finished, and after the last to the end of the list.
    private func on() { let n = Adhkar.next(list, said, at); go(n > at ? n : items.count) }
    private func go(_ to: Int) { var x = now; x.at = to; become(x, .easeOut(duration: 0.25)); hush() }
    func again() { waits = nil; var x = now; x.said[at] = -1; become(x, .easeOut(duration: 0.2)) }
    /// The reader has gone on or back, by a button or by hand. Who goes on has said the dhikr; who goes back in the middle of one has not.
    func turn(_ to: Int) {
        guard to != at, to >= 0, to <= items.count else { return }; var x = now
        if at < items.count && !done(at) { if to > at { x.said[at] = items[at].times } else if count(at) > 0 && !open(at) { x.said[at] = -count(at) - 1 } }
        x.at = to; become(x, .easeOut(duration: 0.25)); hush()
    }
    func finish() { let n = Adhkar.next(list, said, -1); if n < items.count { go(n) } }
    func restart() { become(Now(said: items.map { _ in 0 }, at: 0, pressed: pressed), .easeOut(duration: 0.25)); hush() }
    func heard() { if let i = waits { waits = nil; if at == i { on() } } }
    func close() { hush(); m.objectWillChange.send() }
}

/// Pages side by side that follow the finger, as the phone's own do. The places are counted here and not left to the system: the language of the app may run the other way than that of the phone.
struct Leaves<L: View>: UIViewControllerRepresentable {
    let count: Int, at: Int, rtl: Bool, turned: (Int) -> Void; let leaf: (Int) -> L
    func makeUIViewController(context: Context) -> LeavesController<L> { LeavesController(count, at, rtl, turned, leaf) }
    func updateUIViewController(_ c: LeavesController<L>, context: Context) { c.ask(at) }
}
final class LeavesController<L: View>: UIViewController, UIScrollViewDelegate {
    private let count: Int, rtl: Bool, turned: (Int) -> Void, leaf: (Int) -> L, scroll = UIScrollView()
    private var at: Int, leaves: [Int: UIHostingController<L>] = [:]
    init(_ count: Int, _ at: Int, _ rtl: Bool, _ turned: @escaping (Int) -> Void, _ leaf: @escaping (Int) -> L) { self.count = count; self.at = at; asked = at; self.rtl = rtl; self.turned = turned; self.leaf = leaf; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad(); view.backgroundColor = .clear; view.semanticContentAttribute = .forceLeftToRight; scroll.semanticContentAttribute = .forceLeftToRight
        scroll.decelerationRate = .fast; scroll.showsHorizontalScrollIndicator = false; scroll.showsVerticalScrollIndicator = false; scroll.contentInsetAdjustmentBehavior = .never; scroll.isDirectionalLockEnabled = true; scroll.delegate = self; scroll.scrollsToTop = false
        view.addSubview(scroll)
    }
    private func x(_ i: Int) -> CGFloat { CGFloat(rtl ? count - 1 - i : i) * scroll.bounds.width }
    private func page(_ x: CGFloat) -> Int { let w = max(1, scroll.bounds.width), i = max(0, min(count - 1, Int((x / w).rounded()))); return rtl ? count - 1 - i : i }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews(); let size = view.bounds.size; guard scroll.frame.size != size, size.width > 0 else { return }
        // A new height leaves the scrolling alone: to put it anywhere while it glides sends it a page too far
        let wide = scroll.frame.width != size.width; scroll.frame = view.bounds; scroll.contentSize = CGSize(width: size.width * CGFloat(count), height: size.height)
        near(at); for (i, c) in leaves { c.view.frame = frame(i) }; if wide { scroll.contentOffset = CGPoint(x: x(at), y: 0) }
    }
    private func frame(_ i: Int) -> CGRect { CGRect(x: x(i), y: 0, width: scroll.bounds.width, height: scroll.bounds.height) }
    /// Only this page and its neighbours are drawn.
    private func near(_ n: Int) {
        guard scroll.bounds.width > 0 else { return }
        for (i, c) in leaves where abs(i - n) > 3 { c.willMove(toParent: nil); c.view.removeFromSuperview(); c.removeFromParent(); leaves[i] = nil }
        for i in max(0, n - 1)...min(count - 1, n + 1) where leaves[i] == nil {
            let c = UIHostingController(rootView: leaf(i)); c.view.backgroundColor = .clear; addChild(c); c.view.frame = frame(i); scroll.addSubview(c.view); c.didMove(toParent: self); leaves[i] = c
        }
        for (i, c) in leaves { c.view.accessibilityElementsHidden = i != n }
    }
    /// Only a new wish turns the page: the one before may be told again while the hand has already gone on.
    private var asked: Int
    func ask(_ to: Int) { if to != asked { asked = to; go(to) } }
    /// By a button. What the scrolling tells meanwhile is not the hand's doing.
    func go(_ to: Int) {
        guard to != at else { return }; let far = abs(to - at) > 1; at = to; near(to); guard scroll.bounds.width > 0 else { return }; busy = true; defer { busy = false }
        if far || UIAccessibility.isReduceMotionEnabled { UIView.transition(with: scroll, duration: 0.28, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.scroll.contentOffset.x = self.x(to) } }
        else { scroll.setContentOffset(CGPoint(x: x(to), y: 0), animated: true) }
    }
    private var busy = false
    /// At rest, the page in sight is the one that the number belongs to.
    private func settle() { guard !busy, !scroll.isDragging, !scroll.isDecelerating, abs(scroll.contentOffset.x - x(at)) > 0.5 else { return }; busy = true; scroll.setContentOffset(CGPoint(x: x(at), y: 0), animated: true); busy = false }
    func scrollViewDidEndDecelerating(_ s: UIScrollView) { settle() }
    func scrollViewDidEndDragging(_ s: UIScrollView, willDecelerate more: Bool) { if !more { DispatchQueue.main.async { self.settle() } } }
    func scrollViewDidEndScrollingAnimation(_ s: UIScrollView) { settle() }
    func scrollViewDidScroll(_ s: UIScrollView) { if s.isDragging { let n = page(s.contentOffset.x); if leaves[n] == nil || leaves[max(0, n - 1)] == nil || leaves[min(count - 1, n + 1)] == nil { near(n) } } }
    /// One page for one sweep, however quick it is: the place to come to rest is worked out here and given to the phone, which glides there. The number below follows as soon as the finger lets go.
    func scrollViewWillEndDragging(_ s: UIScrollView, withVelocity v: CGPoint, targetContentOffset t: UnsafeMutablePointer<CGPoint>) {
        let w = max(1, s.bounds.width), raw = s.contentOffset.x / w, pos = rtl ? CGFloat(count - 1) - raw : raw, speed = rtl ? -v.x : v.x, d = pos - CGFloat(at); var to = at
        if speed > 0.2 { if d > -0.02 { to = at + 1 } } else if speed < -0.2 { if d < 0.02 { to = at - 1 } } else if abs(d) > 0.35 { to = at + (d > 0 ? 1 : -1) }
        to = max(0, min(count - 1, to)); t.pointee.x = x(to); guard to != at, !busy else { return }; at = to; turned(to); near(to)
    }
}

/// A dhikr to a page. A press anywhere counts it, the last press leads on, and a sweep or the buttons turn the pages. The number stands still at the foot, however long the dhikr is.
struct DhikrList: View {
    @ObservedObject var m: Model; let skin: Skin
    @StateObject private var r: Reading
    @State private var sure = false
    static let sizes: [CGFloat] = [21, 24, 28, 32, 37, 43, 50]
    init(m: Model, skin: Skin, list: Int) { self.m = m; self.skin = skin; _r = StateObject(wrappedValue: Reading(m, list)) }

    /// The letter that makes the adhkar larger or smaller.
    private func size(_ by: Int) -> some View {
        let end = by > 0 ? DhikrList.sizes.count - 1 : 0
        return Button { m.objectWillChange.send(); m.store.reading += by } label: { Text(verbatim: "أ").font(.system(size: by > 0 ? 22 : 15, weight: .bold)).foregroundColor(skin.ink.color).frame(width: 46, height: 44).background(Capsule().fill(skin.chip.color)).contentShape(Capsule()) }
            .buttonStyle(.plain).opacity(m.store.reading == end ? 0.4 : 1).disabled(m.store.reading == end).accessibilityLabel(Words.t(by > 0 ? "كبّر الخط" : "صغّر الخط"))
    }
    private var head: some View {
        let again = r.begun && r.at < r.items.count   // it keeps its room when there is nothing to begin again: the pages below must not change their height in the middle of a sweep
        return VStack(spacing: 12) {
            HStack(spacing: 10) {
                Button { m.list = nil } label: { Image(systemName: "chevron.backward").font(.headline).foregroundColor(skin.ink.color).frame(width: 44, height: 44).background(Circle().fill(skin.chip.color)).contentShape(Circle()) }.buttonStyle(.plain).accessibilityLabel(Words.t("رجوع"))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: Words.t(Adhkar.names[r.list])).font(.title3.bold()).foregroundColor(skin.ink.color).lineLimit(1).minimumScaleFactor(0.65)
                    HStack(spacing: 10) {
                        Text(verbatim: r.at < r.items.count ? Words.t("%d من %d", ["\(r.at + 1)", "\(r.items.count)"]) : " ").font(.footnote.weight(.semibold)).monospacedDigit().foregroundColor(skin.soft.color)
                        Group {
                            Button { if sure { sure = false; r.restart() } else { sure = true; Task { try? await Task.sleep(nanoseconds: 3_500_000_000); sure = false } } } label: { Text(verbatim: Words.t(sure ? "متأكد؟ اضغط ثاني" : "من البداية")).font(.footnote.weight(.semibold)).foregroundColor(sure ? skin.red.color : skin.accent.color).lineLimit(1).minimumScaleFactor(0.7).frame(minHeight: 30).contentShape(Rectangle()) }.buttonStyle(.plain)
                        }.opacity(again ? 1 : 0).disabled(!again).accessibilityHidden(!again)
                    }
                }
                Spacer(minLength: 4); size(-1); size(1)
            }
            HStack(spacing: 4) { ForEach(r.items.indices, id: \.self) { i in Capsule().fill(r.done(i) ? skin.accent.color : r.open(i) ? skin.red.color : i == r.at ? skin.ink.color : skin.ink.color.opacity(0.22)).frame(height: i == r.at ? 9 : 5) } }.frame(height: 9).accessibilityHidden(true)
        }.padding(.horizontal, 18).padding(.top, 16)
    }
    private func turn(_ name: String, _ icon: String, _ to: Int, _ main: Bool) -> some View {
        Button { r.turn(to) } label: {
            VStack(spacing: 5) { Image(systemName: icon).font(.title3.bold()); Text(verbatim: Words.t(name)).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }
                .foregroundColor(skin.ink.color).padding(.horizontal, 6).frame(maxWidth: 104, minHeight: 72).background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(skin.chip.color)).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(Words.t(name))
    }
    private var dock: some View {
        let over = r.at >= r.items.count
        return VStack(spacing: 10) {
            HStack(spacing: 14) {
                turn("السابق", "chevron.backward", r.at - 1, false).opacity(r.at == 0 ? 0.35 : 1).disabled(r.at == 0); Spacer(minLength: 0)
                Ring(r: r, skin: skin).opacity(over ? 0 : 1).disabled(over).accessibilityHidden(over); Spacer(minLength: 0)
                turn("التالي", "chevron.forward", r.at + 1, true).opacity(over ? 0 : 1).disabled(over).accessibilityHidden(over)
            }
            Text(verbatim: Words.t("اضغط في أي مكان كل ما قلته. و«التالي» يحسبه مكتمل.")).font(.footnote).foregroundColor(skin.soft.color).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).opacity(over ? 0 : 1)
        }.padding(.horizontal, 18).padding(.bottom, 10)
    }
    var body: some View {
        ZStack {
            Night(skin: skin, calm: true)
            VStack(spacing: 12) {
                head
                Leaves(count: r.items.count + 1, at: r.at, rtl: Words.rtl, turned: r.turn) { i in Leaf(r: r, m: m, skin: skin, i: i) }
                dock
            }.frame(maxWidth: 680)
        }
        .onChange(of: m.playing) { v in if v == nil { r.heard() } }
        .onDisappear { r.close() }
    }
}

/// How often it was said: large, and round it how much of it is done.
struct Ring: View {
    @ObservedObject var r: Reading; let skin: Skin
    var body: some View {
        let i = min(r.at, r.items.count - 1), n = r.count(i), all = r.items[i].times, done = r.done(i), tone = done ? skin.accent.color : r.open(i) ? skin.red.color : skin.accent.color
        Button { r.press() } label: {
            ZStack {
                Circle().fill(skin.main.color); Circle().stroke(skin.ink.color.opacity(0.16), lineWidth: 8).padding(-9)
                Circle().trim(from: 0, to: CGFloat(done ? all : n) / CGFloat(all)).stroke(tone, style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90)).padding(-9)
                if done { Image(systemName: "checkmark").font(.system(size: 42, weight: .heavy)).transition(.scale(scale: 0.5).combined(with: .opacity)) }
                else {
                    VStack(spacing: -2) {
                        Text(verbatim: "\(n)").font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
                        Text(verbatim: Words.t("من %d", ["\(all)"])).font(.footnote.weight(.semibold)).opacity(0.85).lineLimit(1).minimumScaleFactor(0.7)
                    }.padding(.horizontal, 10).transition(.opacity)
                }
            }.foregroundColor(skin.onMain.color).frame(width: 104, height: 104).padding(12).contentShape(Circle())
        }.buttonStyle(Give()).accessibilityLabel(Words.t("عدّ")).accessibilityValue(done ? Words.t("قلته كامل") : Words.t("%d من %d", ["\(n)", "\(all)"]))
    }
}
/// Gives way a little under the finger.
struct Give: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.94 : 1).animation(.spring(response: 0.25, dampingFraction: 0.6), value: c.isPressed) } }

/// One page: the words, how it stands with them, and where they come from.
struct Leaf: View {
    @ObservedObject var r: Reading; @ObservedObject var m: Model; let skin: Skin, i: Int
    /// There is more of the dhikr under what is seen: it is said in words, so that nobody takes the last line in sight for its end.
    @State private var below = false
    private struct Foot: PreferenceKey { static let defaultValue = CGFloat(0); static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) } }
    /// Two suras stand apart by less than an empty line. A few words stand in the middle, many begin at the side.
    private func words(_ x: Adhkar.Item) -> some View {
        let few = x.words.count < 90
        return VStack(alignment: few ? .center : .leading, spacing: 14) { ForEach(Array(x.words.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, t in
            Text(verbatim: t).font(.custom("AwanNaskh-Regular", size: DhikrList.sizes[m.store.reading])).foregroundColor(skin.ink.color).multilineTextAlignment(few ? .center : .leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: few ? .center : .leading)
        } }.environment(\.layoutDirection, .rightToLeft).environment(\.locale, Locale(identifier: "ar"))
    }
    private func state(_ text: String, _ icon: String, _ c: Color) -> some View { Label { Text(verbatim: Words.t(text)) } icon: { Image(systemName: icon) }.font(.subheadline.weight(.semibold)).foregroundColor(c) }
    private func card(_ x: Adhkar.Item) -> some View {
        let done = r.done(i), open = r.open(i), on = m.playing == "voice\(x.text)"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if done { state("قلته كامل", "checkmark.circle.fill", skin.accent.color) } else if open { state("ما كمّلته", "circle.dashed", skin.red.color) }
                else if !x.note.isEmpty { note(x) }
                Spacer(minLength: 6)
                if done || r.count(i) > 0 { Button { if i == r.at { r.again() } } label: { Label { Text(verbatim: Words.t("أعده")) } icon: { Image(systemName: "arrow.counterclockwise") }.font(.subheadline.weight(.semibold)).foregroundColor(skin.ink.color).padding(.horizontal, 14).frame(minHeight: 40).background(Capsule().fill(skin.chip.color)).contentShape(Capsule()) }.buttonStyle(.plain).transition(.opacity) }
            }.frame(minHeight: 40)
            if (done || open) && !x.note.isEmpty { note(x) }
            GeometryReader { g in
                ScrollView(showsIndicators: false) { words(x).opacity(done ? 0.62 : 1).padding(.vertical, 8).frame(minHeight: g.size.height).background(GeometryReader { c in Color.clear.preference(key: Foot.self, value: c.frame(in: .named("leaf\(i)")).maxY - g.size.height) }) }
                    .coordinateSpace(name: "leaf\(i)").mask(edges).onPreferenceChange(Foot.self) { v in let m = v > 24; if m != below { below = m } }
                    .overlay(alignment: .bottom) { if below { Label { Text(verbatim: Words.t("كمّل تحت")) } icon: { Image(systemName: "chevron.down") }.font(.footnote.weight(.bold)).foregroundColor(skin.onMain.color).padding(.horizontal, 14).padding(.vertical, 8).background(Capsule().fill(skin.main.color)).allowsHitTesting(false).transition(.opacity) } }.animation(.easeOut(duration: 0.18), value: below)
            }
            HStack(spacing: 12) {
                if x.voice != nil { Button { m.hear(x) } label: { Image(systemName: on ? "stop.fill" : "play.fill").font(.headline).foregroundColor(skin.ink.color).frame(width: 46, height: 46).background(Circle().fill(skin.chip.color)).contentShape(Circle()) }.buttonStyle(.plain).accessibilityLabel(Words.t(on ? "وقّف" : "استمع")) }
                Text(verbatim: x.source).font(.caption).foregroundColor(skin.soft.color).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0)
            }
        }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity).background(Flash(r: r, i: i, skin: skin)).contentShape(Rectangle()).onTapGesture { if i == r.at { r.press() } }.pane(skin, 26)
    }
    private func note(_ x: Adhkar.Item) -> some View { Text(verbatim: Words.t(x.note)).font(.footnote.weight(.semibold)).foregroundColor(skin.accent.color).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
    private var edges: some View { VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 10); Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 18) } }
    private var end: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            Image(systemName: r.left == 0 ? "checkmark.circle.fill" : "circle.dashed").font(.system(size: 64)).foregroundColor(r.left == 0 ? skin.accent.color : skin.red.color)
            Text(verbatim: r.left == 0 ? Words.t("خلصت، تقبّل الله منك") : Words.t("باقي %d ما كمّلتها", ["\(r.left)"])).font(.title2.bold()).foregroundColor(skin.ink.color).multilineTextAlignment(.center)
            Spacer(minLength: 0)
            if r.left > 0 { Chip(skin: skin, text: Words.t("كمّلها"), on: true) { r.finish() }.fixedSize(horizontal: false, vertical: true) }
            Chip(skin: skin, text: Words.t("كل الأذكار"), on: r.left == 0) { m.list = nil }.fixedSize(horizontal: false, vertical: true)
            Chip(skin: skin, text: Words.t("ابدأ من جديد")) { r.restart() }.fixedSize(horizontal: false, vertical: true)
        }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity).pane(skin, 26)
    }
    var body: some View {
        Group { if i < r.items.count { card(r.items[i]) } else { end } }.padding(.horizontal, 16).padding(.vertical, 2).environment(\.layoutDirection, Words.rtl ? .rightToLeft : .leftToRight).environment(\.colorScheme, skin.day ? .light : .dark)
    }
}
/// The number, large for a moment behind the words.
struct Flash: View {
    @ObservedObject var r: Reading; let i: Int, skin: Skin
    @State private var shown = 0.0
    var body: some View {
        Text(verbatim: "\(i < r.items.count ? r.count(i) : 0)").font(.system(size: 230, weight: .bold, design: .rounded)).minimumScaleFactor(0.4).lineLimit(1).foregroundColor(skin.ink.color).opacity(shown * 0.2).scaleEffect(1.12 - 0.12 * shown).accessibilityHidden(true)
            .onChange(of: r.pressed) { _ in guard i == r.at else { return }; shown = 1; withAnimation(.easeOut(duration: 0.75)) { shown = 0 } }
    }
}

/// Which days the app reminds of.
struct DaysCard: View {
    @ObservedObject var m: Model; let skin: Skin
    private func line(_ g: Int, _ name: String, _ says: String) -> some View {
        Toggle(isOn: Binding(get: { m.store.days(g) }, set: { v in m.change { m.store.days(g, v) } })) { VStack(alignment: .leading, spacing: 4) { Text(verbatim: Words.t(name)).font(.body.weight(.semibold)).foregroundColor(skin.ink.color); Text(verbatim: Words.t(says)).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true) } }.toggleStyle(Switch(skin: skin))
    }
    var body: some View {
        Card(skin: skin) { Fold(skin: skin, title: "تذكيرات الصيام والجمعة") {
            Text(verbatim: Words.t("تذكير هادي في الليلة اللي قبل، ومعه الحديث. حسب تقويم أم القرى، والعبرة بالإعلان الرسمي.")).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
            line(Days.white, "الأيام البيض", "13 و14 و15 من كل شهر هجري"); line(Days.seasons, "المواسم", "رمضان، وست شوال، وعشر ذي الحجة، وعرفة، وعاشوراء، والعيدين")
            line(Days.week, "الاثنين والخميس", "صيام التطوع كل أسبوع"); line(Days.friday, "الجمعة", "تذكير الصبح بالصلاة على النبي ﷺ")
        } }
    }
}
