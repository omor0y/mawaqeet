import AVFoundation
import SwiftUI
import WidgetKit
import XCTest
@testable import Mawaqeet

final class MawaqeetTests: XCTestCase {
    private func store() -> Store { let n = "test"; UserDefaults().removePersistentDomain(forName: n); let s = Store(UserDefaults(suiteName: n)!); s.lang = .ar; s.city = 0; return s }
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    /// Minute for minute the times of the Android app, in eight cities over a year.
    func testTimesAreThoseOfTheAndroidApp() throws {
        Words.lang = .ar
        let rows = try JSONSerialization.jsonObject(with: Data(contentsOf: Bundle(for: Self.self).url(forResource: "times", withExtension: "json")!)) as! [[Any]]
        XCTAssertGreaterThan(rows.count, 200)
        for r in rows {
            let n = r.dropLast().map { ($0 as! NSNumber).doubleValue }, t = Times(lat: n[0], lng: n[1], shift: [0, 0, 3, 0, -2], zone: riyadh), day = Int(n[2]), five = t.of(day)
            for i in 0..<5 { XCTAssertEqual(five[i].at.timeIntervalSince1970 / 60, n[3 + i], "\(r)") }
            XCTAssertEqual(t.sunrise(day).timeIntervalSince1970 / 60, n[8]); let late = t.now(five[4].at.addingTimeInterval(3600))
            XCTAssertEqual(late.midnight.timeIntervalSince1970 / 60, n[9]); XCTAssertEqual(late.lastThird.timeIntervalSince1970 / 60, n[10])
            XCTAssertEqual(Times.hijriText(day, year: true), r.last as? String)
        }
    }
    func testNowAndNext() {
        let t = store().times(), five = t.of(20811)
        for i in 0..<5 { XCTAssertEqual(t.now(five[i].at.addingTimeInterval(-1)).next, five[i]); XCTAssertEqual(t.now(five[i].at).prev, five[i]) }
        XCTAssertEqual(t.now(five[4].at).next, t.of(20812)[0]); XCTAssertEqual(t.of(20812)[1].name, "الجمعة")
        XCTAssertEqual(t.clock(five[0].at, half: true, is24: false).suffix(2), " ص"); XCTAssertEqual(Times.span(3725), "1:02:05"); XCTAssertEqual(Times.span(65), "1:05")
    }
    func testWords() {
        XCTAssertEqual(Words.device(["fr-FR", "ur-PK"]), .ur); XCTAssertEqual(Words.device(["fr-FR"]), .en); XCTAssertEqual(Words.device(["ar-SA"]), .ar); XCTAssertEqual(Words.device(["fil-PH"]), .fil)
        for r in Table.rows { XCTAssertEqual(r.count, 5); XCTAssertFalse(r.contains("")) }
        for c in Store.cities { XCTAssertTrue(Words.knows(c.name), c.name) }
        Words.lang = .ar; XCTAssertEqual(Words.count(5), "5 دقائق"); XCTAssertEqual(Words.count(20), "20 دقيقة")
        Words.lang = .en; XCTAssertEqual(Words.count(5), "5 min"); XCTAssertEqual(Words.t("اقترب وقت صلاة %s", "Isha"), "Isha prayer is near")
    }
    /// Every icon that the app offers is known to the phone, and its picture is there. The app's own stays beside them.
    func testIcons() throws {
        for k in ["CFBundleIcons", "CFBundleIcons~ipad"] {
            let i = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: k) as? [String: Any] ?? Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any]), other = try XCTUnwrap(i["CFBundleAlternateIcons"] as? [String: Any])
            XCTAssertNotNil(i["CFBundlePrimaryIcon"]); XCTAssertEqual(Set(other.keys), Set(Icons.all.filter { $0 != Icons.own }.map { "Icon\($0)" }))
        }
        XCTAssertEqual(Icons.all.count, 27); for n in Icons.all { XCTAssertEqual(try XCTUnwrap(UIImage(named: "Icon\(n)"), "\(n)").size.width, 60) }
    }
    /// Next counts a dhikr as finished; one that is left backwards or begun again is not, until it is.
    @MainActor func testReading() {
        let m = Model(), l = Adhkar.after; m.store.dhikr(l, []); let r = Reading(m, l), all = r.items[0].times
        XCTAssertEqual(r.at, 0); XCTAssertEqual(all, 3); r.press(); r.press(); XCTAssertEqual(r.count(0), 2); XCTAssertFalse(r.open(0))
        r.turn(1); XCTAssertTrue(r.done(0)); XCTAssertEqual(r.at, 1); XCTAssertEqual(r.left, r.items.count - 1)
        r.turn(0); XCTAssertFalse(r.open(1), "not begun, not red"); r.again(); XCTAssertTrue(r.open(0)); XCTAssertEqual(r.count(0), 0); r.press(); XCTAssertTrue(r.open(0)); XCTAssertEqual(r.count(0), 1); XCTAssertEqual(r.left, r.items.count)
        XCTAssertEqual(Reading(m, l).said, r.said, "kept"); XCTAssertEqual(Reading(m, l).at, 0)
        r.turn(1); for i in 2...r.items.count { r.turn(i) }; XCTAssertEqual(r.left, 0); XCTAssertEqual(r.at, r.items.count); XCTAssertEqual(Reading(m, l).at, r.items.count)
        r.restart(); XCTAssertEqual(r.left, r.items.count); XCTAssertEqual(r.at, 0); m.store.dhikr(l, [])
    }
    /// One page for one sweep, whichever way the language runs, and at rest the page is the one that was told.
    @MainActor func testLeaves() {
        for rtl in [false, true] {
            var told: [Int] = []; let c = LeavesController(10, 1, rtl, { told.append($0) }) { i in Text(verbatim: "\(i)") }, w = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 500)); w.rootViewController = c; w.isHidden = false; w.layoutIfNeeded()
            let s = c.view.subviews[0] as! UIScrollView, on: CGFloat = rtl ? -1 : 1, x = { (i: Int) in CGFloat(rtl ? 9 - i : i) * 390 }
            let go = { (speed: CGFloat, moved: CGFloat) -> CGFloat in s.contentOffset.x += moved * 390; var t = CGPoint(x: s.contentOffset.x + speed * 900, y: 0); c.scrollViewWillEndDragging(s, withVelocity: CGPoint(x: speed, y: 0), targetContentOffset: &t); return t.x }
            XCTAssertEqual(s.contentOffset.x, x(1)); XCTAssertEqual(go(on * 6, on * 0.6), x(2)); XCTAssertEqual(told, [2])
            let mid = s.contentOffset.x; w.frame.size.height = 540; w.layoutIfNeeded(); XCTAssertEqual(s.contentOffset.x, mid, "a new height does not disturb it"); s.contentOffset.x = x(2)
            XCTAssertEqual(go(0, on * 0.2), x(2), "not far enough"); s.contentOffset.x = x(2); XCTAssertEqual(go(0, on * 0.5), x(3)); s.contentOffset.x = x(3)
            XCTAssertEqual(go(on * 2, on * -0.3), x(3), "thrown back"); s.contentOffset.x = x(3); XCTAssertEqual(go(on * -2, on * -0.3), x(2)); s.contentOffset.x = x(2); XCTAssertEqual(told, [2, 3, 2])
            for i in 3...9 { XCTAssertEqual(go(on * 9, on * 0.7), x(i)); s.contentOffset.x = x(i) }; XCTAssertEqual(go(on * 9, on * 0.2), x(9), "the last one"); XCTAssertEqual(told.last, 9); XCTAssertEqual(told.count, 10)
            s.contentOffset.x = x(9); c.ask(1); XCTAssertEqual(s.contentOffset.x, x(9), "an old wish told again changes nothing"); c.ask(4); XCTAssertEqual(s.contentOffset.x, x(4)); XCTAssertEqual(told.count, 10, "a button is not told again"); w.isHidden = true
        }
    }
    /// The sun's correction and the way back.
    @MainActor func testSun() {
        let c = Compass(); c.take(200, .good); let way = Qibla.sun(23.5, 46.8, Demo.now).way; c.sun(23.5, 46.8); XCTAssertEqual(Qibla.turn(c.heading!), way, accuracy: 0.01); c.take(210, .good); XCTAssertEqual(Qibla.turn(c.heading!), Qibla.turn(way + 10), accuracy: 0.01)
        c.back(); XCTAssertFalse(c.bySun); XCTAssertEqual(Qibla.turn(c.heading!), 210, accuracy: 0.01); c.take(215, .good); XCTAssertEqual(Qibla.turn(c.heading!), 215, accuracy: 0.01)
    }
    func testColorsHoldTheirWords() {
        for s in Skin.Style.allCases { for c in Skin.swatches.map({ ($0.hue, $0.k) }) + stride(from: 0.0, to: 360, by: 24).flatMap({ [($0, 0.5), ($0, 1.0)] }) { for black in [false, true] {
            let h = "\(c) \(black)", k = Skin(style: s, hue: c.0, k: c.1, black: black)
            XCTAssertGreaterThan(Tone.contrast(.white, k.card.a < 1 ? k.ground[0] : k.card), 6, "\(s) \(h)"); if black { XCTAssertTrue(k.ground.allSatisfy { $0 == .black }) }
            XCTAssertGreaterThan(Tone.contrast(k.onMain, k.main), 4.5, "\(s) \(h)")
            for g in k.ground { XCTAssertGreaterThan(Tone.contrast(.white, g), 7, "\(s) \(h)"); XCTAssertGreaterThan(Tone.contrast(k.soft, g), 4.5, "\(s) \(h)"); XCTAssertGreaterThan(Tone.contrast(k.accent, g), 4.5, "\(s) \(h)") }
        } } }
    }
    /// The light look: dark words, on its cards and on the ground of a widget alike.
    func testTheLightLookHoldsItsWords() {
        for s in Skin.Style.allCases { for c in Skin.swatches.map({ ($0.hue, $0.k) }) + stride(from: 0.0, to: 360, by: 24).flatMap({ [($0, 0.5), ($0, 1.0)] }) {
            let h = "\(s) \(c)", k = Skin(style: s, hue: c.0, k: c.1, black: true, day: true); XCTAssertFalse(k.black, "no black by day"); XCTAssertGreaterThan(Tone.contrast(k.onMain, k.main), 4.5, h)
            for g in k.ground + [k.sheet] + (k.card.a < 1 ? [] : [k.card]) { XCTAssertGreaterThan(Tone.contrast(k.ink, g), 10, h); XCTAssertGreaterThan(Tone.contrast(k.soft, g), 5, h); XCTAssertGreaterThan(Tone.contrast(k.accent, g), 4.5, h); XCTAssertGreaterThan(Tone.contrast(k.red, g), 4.2, h) }
            if k.chip.a == 1 { XCTAssertGreaterThan(Tone.contrast(k.ink, k.chip), 8, h); XCTAssertGreaterThan(Tone.contrast(k.ink, k.second), 8, h) }
        } }
    }
    /// A new phone follows the phone's own look; who had the app before keeps the dark one until he chooses.
    func testLightOrDark() {
        let s = store(); XCTAssertEqual(s.mode, .auto); XCTAssertTrue(s.day(true)); XCTAssertFalse(s.day(false)); s.asked = true; XCTAssertEqual(s.mode, .auto, "and it stays so")
        XCTAssertNil(Bundle.main.object(forInfoDictionaryKey: "UIUserInterfaceStyle"), "a fixed look here would hide from the app what the phone looks like")
        s.mode = .day; XCTAssertTrue(s.day(false)); XCTAssertTrue(Skin(s).day); s.mode = .night; XCTAssertFalse(s.day(true)); XCTAssertFalse(Skin(s, light: true).day)
        let n = "oldlook"; UserDefaults().removePersistentDomain(forName: n); let u = UserDefaults(suiteName: n)!; u.set(true, forKey: "mawaqeet.asked"); XCTAssertEqual(Store(u).mode, .night)
    }
    func testAlertsAreOnFromTheStart() {
        let s = store(); XCTAssertTrue(s.runs(.before)); XCTAssertTrue(s.runs(.adhan)); XCTAssertTrue(s.runs(.near)); XCTAssertFalse(s.runs(.iqama))
        XCTAssertEqual(s.at(.before, 0), -10); XCTAssertEqual(s.at(.near, 0), 20); XCTAssertEqual(s.at(.iqama, 3), 10); for k in Alert.Kind.allCases { XCTAssertEqual(s.sound(k), Sounds.system, "the iPhone's own sound until someone chooses") }; s.asked = true; for k in Alert.Kind.allCases { XCTAssertEqual(s.sound(k), Sounds.system, "and it stays so") }
        let n = "old"; UserDefaults().removePersistentDomain(forName: n); let u = UserDefaults(suiteName: n)!; u.set(true, forKey: "mawaqeet.asked"); for k in Alert.Kind.allCases { XCTAssertEqual(Store(u).sound(k), "tone_simple", "who had the app before keeps his sound") }
    }
    func testAnAlarmForChosenPrayers() {
        let s = store(); XCTAssertFalse((0..<5).contains { s.alarm($0) }); s.alarm = true; XCTAssertEqual((0..<5).map { s.alarm($0) }, [true, false, false, false, false], "Fajr alone at first")
        s.alarm(4, true); s.alarm(0, false); XCTAssertEqual((0..<5).map { s.alarm($0) }, [false, false, false, false, true]); s.alarm(4, false); XCTAssertFalse(s.alarm, "without a prayer it is off"); s.alarm = true; XCTAssertEqual((0..<5).map { s.alarm($0) }, [true, false, false, false, false])
        let n = "oldalarm"; UserDefaults().removePersistentDomain(forName: n); let u = UserDefaults(suiteName: n)!; u.set(true, forKey: "mawaqeet.asked"); u.set(true, forKey: "mawaqeet.alarm"); let o = Store(u); XCTAssertTrue((0..<5).allSatisfy { o.alarm($0) }, "who had it keeps it for all"); o.alarm(1, false); XCTAssertEqual((0..<5).map { o.alarm($0) }, [true, false, true, true, true])
    }
    /// Never more than the phone keeps, nothing missing in the next day, and the adhan itself for most of a week.
    func testPlanFitsIntoThePhone() {
        for all in [false, true] {
            let s = store(); if all { s.runs(.iqama, true) }
            let t = s.times(), now = Date(timeIntervalSince1970: 1_798_096_800), l = Alert.plan(s, t, now), day = now.addingTimeInterval(86400)
            XCTAssertEqual(l.count, Alert.room); XCTAssertEqual(Set(l.map(\.id)).count, l.count); XCTAssertTrue(l.allSatisfy { $0.at > now }); XCTAssertEqual(l.map(\.at), l.map(\.at).sorted())
            XCTAssertEqual(l.filter { $0.at <= day }.count, all ? 20 : 15)
            let adhans = l.filter { $0.kind == .adhan }; XCTAssertGreaterThan(adhans.last!.at.timeIntervalSince(now), 6 * 86400)
            for (a, b) in zip(adhans, adhans.dropFirst()) { XCTAssertLessThan(b.at.timeIntervalSince(a.at), 11.5 * 3600) }
        }
        let s = store(); for k in Alert.Kind.allCases { s.runs(k, false) }; XCTAssertTrue(Alert.plan(s, s.times(), Date()).isEmpty)
        s.runs(.iqama, true); s.on(.iqama, 0, false); let l = Alert.plan(s, s.times(), Date()); XCTAssertFalse(l.isEmpty); XCTAssertTrue(l.allSatisfy { $0.kind == .iqama && $0.adhan.index != 0 })
    }
    /// An alarm keeps its name while it stays the same, so that it is not set again; another sound gives it a new one.
    @MainActor func testAnAlarmKeepsItsName() {
        let s = store(), t = s.times(), l = Alert.plan(s, t, Date()).filter { $0.kind == .adhan }, a = l.map { Alarms.name($0, s) }
        XCTAssertEqual(Set(a).count, l.count); XCTAssertEqual(a, Alert.plan(s, t, Date()).filter { $0.kind == .adhan }.prefix(l.count).map { Alarms.name($0, s) }); s.sound(.adhan, "adhan_makkah"); XCTAssertNotEqual(a[0], Alarms.name(l[0], s))
    }
    /// What the app sends arrives in the widget as it was, whatever was chosen.
    func testTheWidgetGetsWhatWasChosen() {
        let u = "widget"; UserDefaults().removePersistentDomain(forName: u); let w = Store(UserDefaults(suiteName: u)!)
        for i in 0..<Skin.swatches.count {
            let s = store(); s.lang = Words.Lang(rawValue: i % 5)!; s.style = i % 2 == 0 ? .glass : .colored; s.black = i % 3 == 0; s.color(Skin.swatches[i].hue, Skin.swatches[i].k); s.ornament = i % (Ornament.all.count + 1); s.mode = Store.Mode(rawValue: i % 3)!
            for p in 0..<5 { s.shift(p, p * 13 - 30 + i % 3) }; if i % 4 == 0 { s.here(23.52 - Double(i) * 3, 46.85 - Double(i) * 7) } else { s.city = i % Store.cities.count }
            Bridge.read(Bridge.looks(s), Bridge.places(s), into: w)
            XCTAssertEqual(Bridge.looks(w), Bridge.looks(s)); XCTAssertEqual(w.city, s.city); XCTAssertEqual(w.lang, s.lang); XCTAssertEqual(w.style, s.style); XCTAssertEqual(w.black, s.black); XCTAssertEqual(w.hue, s.hue); XCTAssertEqual(w.strength, s.strength, accuracy: 0.026); XCTAssertEqual(w.ornament, s.ornament); XCTAssertEqual(w.mode, s.mode)
            XCTAssertEqual((0..<5).map(w.shift), (0..<5).map(s.shift)); XCTAssertEqual(w.spot.lat, s.spot.lat, accuracy: 0.0001); XCTAssertEqual(w.spot.lng, s.spot.lng, accuracy: 0.0001)
        }
        Words.lang = .ar
    }
    /// The black style of the first versions is glass on black now, and silver is a color without strength.
    func testOldChoicesStay() {
        let s = store(); s.p.set(1, forKey: "mawaqeet.style"); s.p.set(-1.0, forKey: "mawaqeet.hue"); XCTAssertEqual(s.style, .glass); XCTAssertTrue(s.black); XCTAssertEqual(s.strength, 0); s.style = .colored; XCTAssertTrue(s.black)
        s.p.set(155.0, forKey: "mawaqeet.hue"); XCTAssertEqual(s.hue, 155); XCTAssertEqual(s.strength, 1); let n = store(); XCTAssertEqual(n.hue, Skin.swatches[0].hue); XCTAssertEqual(n.strength, Skin.swatches[0].k); XCTAssertFalse(n.black)
    }
    func testOrnaments() { for (o, p) in zip(Ornament.all, Ornament.paths) { let b = p.fill.boundingRect.union(p.line.boundingRect); XCTAssertGreaterThan(b.width, o.w * 0.5, o.name); XCTAssertGreaterThan(b.height, o.h * 0.5, o.name); XCTAssertLessThan(b.width, o.w * 1.8, o.name); XCTAssertTrue(Words.knows(o.name), o.name) }; for c in Skin.swatches { XCTAssertTrue(Words.knows(c.name), c.name) } }
    /// Nobody is put into a city that they did not choose.
    func testNoCityUntilOneIsChosen() {
        let n = "test2"; UserDefaults().removePersistentDomain(forName: n); let s = Store(UserDefaults(suiteName: n)!); s.lang = .ar
        XCTAssertFalse(s.placed); XCTAssertTrue(Alert.plan(s, s.times(), Date()).isEmpty); s.city = 1; XCTAssertTrue(s.placed); XCTAssertEqual(s.place, "الرياض"); XCTAssertFalse(Alert.plan(s, s.times(), Date()).isEmpty)
    }
    func testThePlaceHasAName() {
        let s = store(); s.here(23.52, 46.85); XCTAssertEqual(s.place, "حوطة بني تميم"); XCTAssertTrue(s.nameless); s.here(24.05, 47.10); XCTAssertEqual(s.place, "قرب الخرج"); s.here(48.85, 2.35); XCTAssertEqual(s.place, "موقعي")
        s.named("الحلوة"); XCTAssertEqual(s.place, "الحلوة"); XCTAssertFalse(s.nameless); s.lang = .en; XCTAssertTrue(s.nameless); XCTAssertEqual(s.place, "My location"); s.lang = .ar; s.city = 4; XCTAssertEqual(s.place, "جدة"); XCTAssertEqual(s.times().lat, 21.5433)
    }
    func testZeroNeedsTwoPressesAndLaterIsADay() {
        let s = store(), now = Date(); s.count = 7; XCTAssertFalse(s.sure(now)); s.armed = now; XCTAssertTrue(s.sure(now.addingTimeInterval(3.9))); XCTAssertFalse(s.sure(now.addingTimeInterval(4.1))); XCTAssertEqual(s.count, 7)
        XCTAssertFalse(s.waits(2)); s.wait(2); XCTAssertTrue(s.waits(2)); XCTAssertFalse(s.waits(3))
    }
    func testRemindsAtTheSecondAndFifthOpeningOnly() {
        let s = store(); var at: [Int] = []; for i in 1...20 { s.opens = i; if s.reminds() { at.append(i); s.reminded = i } }; XCTAssertEqual(at, [2, 5])
        let t = store(); t.silence = true; t.opens = 2; XCTAssertFalse(t.reminds())
    }
    func testWordsOfAlerts() {
        let s = store(), t = s.times(), a = t.of(20811)[4]
        XCTAssertEqual(Alert(s, .before, a).title, "اقترب وقت صلاة العشاء"); XCTAssertEqual(Alert(s, .before, a).about(t), "باقي 10 دقائق على الأذان"); XCTAssertEqual(Alert(s, .near, a).title, "اقترب وقت إقامة العشاء"); XCTAssertEqual(Alert(s, .near, a).about(t), "باقي 5 دقائق على الإقامة"); XCTAssertEqual(Alert(s, .adhan, a).title, "حان وقت صلاة العشاء")
    }
    /// The trigger must ring at exactly this moment, wherever the phone is.
    @MainActor func testTriggers() { let d = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 60).rounded() * 60 + 7260); XCTAssertEqual(Model.trigger(d).nextTriggerDate(), d) }
    /// The needle of the compass against the World Magnetic Model itself, and nothing where the short formula was not made for.
    func testNeedle() throws {
        for (la, lo, d) in [(23.52, 46.84, 2.88), (24.71, 46.68, 3.08), (21.42, 39.83, 3.49), (25.2, 55.3, 2.24), (28.4, 36.6, 4.52)] { XCTAssertEqual(try XCTUnwrap(Qibla.needle(la, lo)), d, accuracy: 0.25) }
        XCTAssertNil(Qibla.needle(51.5, 0)); XCTAssertNil(Qibla.needle(-6, 107))
    }
    /// One knock at arriving, none while it trembles there, and one again after turning away.
    @MainActor func testKnock() {
        let k = Knock(); XCTAssertEqual([180, 40, 12, 3.4, 2.8, 0.2, 3.6, 2.5, 4.9, 1, 7, 4, 2.9, 180, 1].map { k.at($0) }, [false, false, false, false, true, false, false, false, false, false, false, false, true, false, true])
    }
    @MainActor private static func tile<V: View>(_ w: CGFloat, _ h: CGFloat, _ skin: Skin, _ v: V) -> AnyView { AnyView(v.frame(width: w, height: h).background(Back(skin: skin)).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).words()) }
    @MainActor private static func column(_ f: Face, _ z: CGFloat) -> AnyView {
        AnyView(VStack(spacing: 10) { tile(z, z, f.skin, Classic(f: f, family: .systemSmall)); tile(z, z, f.skin, DateFace(f: f, family: .systemSmall)); tile(z, z, f.skin, ArcFace(f: f, family: .systemSmall)); tile(z, z, f.skin, Flower(f: f)) })
    }
    @MainActor private static func wide(_ f: Face) -> AnyView {
        let dark = Skin(style: .glass, hue: 250, k: 0.8), g = Face(t: f.t, n: f.n, skin: f.skin, place: f.place, flat: true), lock = HStack(spacing: 10) { tile(160, 72, dark, Lock(f: g, family: .accessoryRectangular)); tile(160, 72, dark, LockDate(f: g)) }
        return AnyView(VStack(alignment: .leading, spacing: 10) { tile(338, 158, f.skin, Classic(f: f, family: .systemMedium)); tile(338, 158, f.skin, DateFace(f: f, family: .systemMedium)); tile(321, 148, f.skin, ArcFace(f: f, family: .systemMedium)); lock })
    }
    /// Every widget as the phone would draw it, for the eye: also in the sizes of the smallest and the largest phones.
    @MainActor func testFaces() {
        let s = store()
        for (l, m, day, c) in [(Words.Lang.ar, 620.0, false, 0), (.ar, 1090, true, 0), (.fil, 400, false, 1), (.en, 620, true, 2)] {
            Words.lang = l; let t = s.times(), now = Date(timeIntervalSince1970: 1_798_096_800 + (m - 620) * 60), f = Face(t: t, n: t.now(now), skin: Skin(style: c == 2 ? .colored : .glass, hue: 250, k: 0.8, ornament: c * 3, day: day), place: "حوطة بني تميم"); var bad = [String]()
            let small = HStack(alignment: .top, spacing: 10) { MawaqeetTests.column(f, 148); MawaqeetTests.column(f, 158); MawaqeetTests.column(f, 170) }
            let all = VStack(alignment: .leading, spacing: 10) { small; MawaqeetTests.wide(f); MawaqeetTests.tile(338, 354, f.skin, ArcFace(f: f, family: .systemLarge)) }.padding(12).background(Color(red: 0.35, green: 0.45, blue: 0.3)).environment(\.colorScheme, day ? .light : .dark)
            let r = ImageRenderer(content: all); r.scale = 2; if let i = r.uiImage { let a = XCTAttachment(image: i); a.name = "faces_\(l.rawValue)_\(Int(m))"; a.lifetime = .keepAlways; add(a) } else { bad.append("\(l)") }; XCTAssertEqual(bad, [])
        }
        Words.lang = .ar
    }
    /// Every sound is there for every prayer and language, and short enough: the system plays its own sound for one of thirty seconds.
    func testSounds() throws {
        let t = store().times(), day = t.of(20811) + [t.of(20812)[1]]
        for l in Words.Lang.allCases { Words.lang = l; for k in Alert.Kind.allCases { for g in Sounds.Group.order where g != .own { for s in Sounds.of(g, k) { for a in day {
            let n = Sounds.name(s.id, k, a); let u = try XCTUnwrap(Sounds.url(n), n), f = try AVAudioFile(forReading: u); let long = Double(f.length) / f.fileFormat.sampleRate
            XCTAssertLessThan(long, 29.5, n); XCTAssertGreaterThan(long, 0.3, n)
        } } } } }
        Words.lang = .ar
        for id in ["adhan_makkah", "adhan_madinah"] { for i in [0, 1] { let n = try XCTUnwrap(Sounds.full(id, .adhan, day[i])); XCTAssertGreaterThan(try AVAudioPlayer(contentsOf: Sounds.url(n, "m4a")!).duration, 120) } }
        XCTAssertNil(Sounds.full("tone_simple", .adhan, day[1]))
        for k in Alert.Kind.allCases { XCTAssertEqual(Sounds.of(.voice, k).map(\.id), ["say", "say2", "say3"]) }; XCTAssertFalse(Sounds.of(.tones, .near).contains { $0.old }); XCTAssertTrue(Sounds.of(.tones, .near, now: "tone_calm").contains { $0.id == "tone_calm" }, "who chose an old one still finds it")
        Words.lang = .ur; XCTAssertEqual(Sounds.of(.voice, .near).map(\.id), ["say"]); XCTAssertEqual(Sounds.name("say2", .near, day[1]), "say_ur_near_\(day[1].index)", "a voice that lacks the language gives way to one that has it"); Words.lang = .ar
    }
    @MainActor func testNews() {
        let d = Data(#"{"code":9,"ios":{"code":2,"name":"1.1","url":"https://github.com/omor0y/mawaqeet/raw/main/a.ipa","about":{"en":"New","ar":"جديد"}}}"#.utf8); Words.lang = .ar
        XCTAssertEqual(Model.read(d)?.about, "جديد"); XCTAssertEqual(Model.read(d)?.code, 2)
        XCTAssertNil(Model.read(Data(#"{"ios":{"code":2,"name":"1.1","url":"https://example.com/a.ipa"}}"#.utf8))); XCTAssertNil(Model.read(nil)); XCTAssertNil(Model.read(Data(#"{"code":5}"#.utf8)))
    }

    // Against two libraries that have nothing to do with the app: PROJ for the direction, and an astronomer's almanac (PyEphem) for the sun.
    private static let kaaba: [[Double]] = [[23.496, 46.878, 253.816, 761.15], [24.7136, 46.6753, 243.931, 790.64], [24.4686, 39.6142, 176.27, 338.04], [21.5433, 39.1728, 101.055, 69.02], [26.4207, 50.0888, 244.243, 1181.79], [26.2172, 50.1971, 245.489, 1182.0], [25.3833, 49.586, 248.263, 1089.33], [26.5196, 50.0115, 243.574, 1179.69], [27.0046, 49.646, 240.302, 1172.89], [24.1554, 47.3346, 250.054, 828.06], [22.2833, 46.7333, 263.692, 720.24], [20.4607, 44.7849, 282.545, 526.61], [21.2703, 40.4158, 285.511, 63.44], [26.326, 43.975, 218.746, 687.99], [26.0843, 43.9935, 220.308, 668.51], [27.5219, 41.6907, 196.025, 701.51], [28.3838, 36.555, 156.093, 838.82], [24.0895, 38.0618, 148.122, 346.5], [18.2164, 42.5053, 322.108, 452.46], [18.3, 42.7333, 319.109, 460.61], [16.8892, 42.5511, 330.701, 577.85], [17.4933, 44.1277, 314.619, 626.95], [20.0129, 41.4677, 312.675, 231.49], [29.9697, 40.2064, 182.393, 947.67], [30.9753, 41.0381, 186.805, 1065.26], [28.4328, 45.9708, 219.976, 993.68], [17.017, 43.15, 324.904, 599.91], [51.5074, -0.1278, 118.868, 4794.76], [14.5995, 120.9842, 289.023, 8537.27], [24.8607, 67.0011, 267.785, 2804.34], [28.6139, 77.209, 266.662, 3840.24], [23.8103, 90.4125, 277.587, 5180.22], [30.0444, 31.2357, 135.982, 1285.6], [25.2048, 55.2708, 258.312, 1633.17], [41.0082, 28.9784, 151.514, 2400.33], [3.139, 101.6869, 292.442, 6979.15], [15.5007, 32.5599, 48.399, 1008.92]]
    private static let suns: [[Double]] = [[23.496, 46.878, 1798007400000, 141.31, 31.851], [23.496, 46.878, 1798027200000, 227.615, 24.464], [23.496, 46.878, 1813554000000, 77.474, 36.697], [23.496, 46.878, 1805547600000, 256.914, 27.237], [24.7136, 46.6753, 1798007400000, 141.601, 30.783], [24.7136, 46.6753, 1798027200000, 227.075, 23.775], [24.7136, 46.6753, 1813554000000, 78.309, 36.772], [24.7136, 46.6753, 1805547600000, 256.201, 27.134], [21.4225, 39.8262, 1798007400000, 134.943, 29.039], [21.4225, 39.8262, 1798027200000, 223.304, 30.564], [21.4225, 39.8262, 1813554000000, 74.494, 29.873], [21.4225, 39.8262, 1805547600000, 254.451, 34.064], [24.4686, 39.6142, 1798007400000, 135.918, 26.731], [24.4686, 39.6142, 1798027200000, 221.972, 28.455], [24.4686, 39.6142, 1813554000000, 76.153, 30.456], [24.4686, 39.6142, 1805547600000, 252.382, 33.381], [51.5074, -0.1278, 1798007400000, 110.66, -13.613], [51.5074, -0.1278, 1798027200000, 180.103, 15.063], [51.5074, -0.1278, 1813554000000, 63.53, 9.099], [51.5074, -0.1278, 1805547600000, 196.399, 37.213], [14.5995, 120.9842, 1798007400000, 225.459, 36.316], [14.5995, 120.9842, 1798027200000, 251.348, -34.09], [14.5995, 120.9842, 1813554000000, 303.373, 72.861], [14.5995, 120.9842, 1805547600000, 283.574, -42.381], [24.8607, 67.0011, 1798007400000, 161.792, 39.5], [24.8607, 67.0011, 1798027200000, 238.92, 8.913], [24.8607, 67.0011, 1813554000000, 84.124, 55.023], [24.8607, 67.0011, 1805547600000, 265.701, 8.9]]
    func testQibla() {
        for r in Self.kaaba { XCTAssertEqual(Qibla.apart(r[2], Qibla.from(r[0], r[1])), 0, accuracy: r[3] < 5000 ? 0.02 : 0.1); XCTAssertEqual(Qibla.far(r[0], r[1]), r[3], accuracy: r[3] * 0.006) }
        for r in Self.suns { let s = Qibla.sun(r[0], r[1], Date(timeIntervalSince1970: r[2] / 1000)); XCTAssertEqual(s.high, r[4], accuracy: 0.1); if r[4] < 80 { XCTAssertEqual(Qibla.apart(r[3], s.way), 0, accuracy: 0.15) } }
        XCTAssertLessThan(Qibla.doubt(24.7136, 46.6753, 25), 2); XCTAssertGreaterThan(Qibla.doubt(21.5433, 39.1728, 25), 15); XCTAssertEqual(Qibla.apart(350, 10), 20, accuracy: 1e-9)
    }
    @MainActor func testTheDialGoesTheShortWay() { let c = Compass(); c.take(350, .good); c.take(10, .good); XCTAssertEqual(c.heading!, 370, accuracy: 1e-9); c.take(355, .weak); XCTAssertEqual(c.heading!, 355, accuracy: 1e-9); XCTAssertFalse(c.sure); c.sun(24.7, 46.7); XCTAssertTrue(c.sure); XCTAssertEqual(Qibla.apart(Qibla.turn(c.heading!), Qibla.sun(24.7, 46.7, Date()).way), 0, accuracy: 0.1) }
    func testAdhkar() {
        XCTAssertEqual(Adhkar.names.count, Adhkar.lists.count); XCTAssertEqual(Adhkar.lists.joined().count, 133); for x in Adhkar.lists.joined() where !Adhkar.voices[x.text].isEmpty { XCTAssertGreaterThan((try? AVAudioPlayer(contentsOf: x.voice!))?.duration ?? 0, 0.8, x.words) }
        for n in Adhkar.names { XCTAssertTrue(Words.knows(n), n) }; for x in Adhkar.lists.joined() { XCTAssertTrue(x.note.isEmpty || Words.knows(x.note), x.note); XCTAssertFalse(x.words.contains("\u{FFFD}")) }; for d in Days.all { XCTAssertTrue(Words.knows(d.title), d.title) }
        let s = Store(UserDefaults(suiteName: "adhkar")!); s.city = 0; s.dhikr(2, [77] + Adhkar.lists[2].map { _ in 1 }); XCTAssertEqual(Adhkar.said(s, 2, 77).reduce(0, +), Adhkar.lists[2].count); XCTAssertEqual(Adhkar.said(s, 2, 78).reduce(0, +), 0)
        XCTAssertEqual(Words.t("قلت %d من %d", ["3", "11"]).filter(\.isNumber), "311")
    }
    /// By the Umm al-Qura calendar of 1448.
    func testDays() {
        let u = UserDefaults(suiteName: "days")!; u.removePersistentDomain(forName: "days"); let s = Store(u); s.city = 1; s.days(Days.week, true); let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "UTC"); f.locale = Locale(identifier: "en_US_POSIX")
        let on = { (d: String) in Days.of(s, Int(f.date(from: d)!.timeIntervalSince1970 / 86400))?.title }
        XCTAssertEqual(on("2026-12-22"), "بكرة أول الأيام البيض"); XCTAssertEqual(on("2027-02-08"), "بكرة أول رمضان"); XCTAssertNil(on("2027-02-11")); XCTAssertEqual(on("2027-03-09"), "بكرة عيد الفطر"); XCTAssertEqual(on("2027-05-15"), "بكرة صيام يوم عرفة")
        XCTAssertNil(on("2027-05-17")); XCTAssertNil(on("2027-05-19")); XCTAssertEqual(on("2027-05-20"), "بكرة أول الأيام البيض"); XCTAssertEqual(on("2026-12-28"), "بكرة صيام الاثنين")
        let n = Days.next(s, s.times(), Date(timeIntervalSince1970: 1_798_096_800), 3); XCTAssertEqual(n.count, 3); XCTAssertEqual(n[0].day.group, Days.friday)
    }
}
