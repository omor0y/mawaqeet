import AVFoundation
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
    func testColorsHoldTheirWords() {
        for s in Skin.Style.allCases { for h in Skin.hues {
            let k = Skin(style: s, hue: h)
            XCTAssertGreaterThan(Tone.contrast(k.onMain, k.main), 4.5, "\(s) \(h)")
            for g in k.ground { XCTAssertGreaterThan(Tone.contrast(.white, g), 7, "\(s) \(h)"); XCTAssertGreaterThan(Tone.contrast(k.soft, g), 4.5, "\(s) \(h)"); XCTAssertGreaterThan(Tone.contrast(k.accent, g), 4.5, "\(s) \(h)") }
        } }
    }
    func testAlertsAreOnFromTheStart() {
        let s = store(); XCTAssertTrue(s.runs(.before)); XCTAssertTrue(s.runs(.adhan)); XCTAssertTrue(s.runs(.near)); XCTAssertFalse(s.runs(.iqama))
        XCTAssertEqual(s.at(.before, 0), -10); XCTAssertEqual(s.at(.near, 0), 20); XCTAssertEqual(s.at(.iqama, 3), 10); XCTAssertEqual(s.sound(.adhan), "tone_simple")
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
    /// Every sound is there for every prayer and language, and short enough: the system plays its own sound for one of thirty seconds.
    func testSounds() throws {
        let t = store().times(), day = t.of(20811) + [t.of(20812)[1]]
        for l in Words.Lang.allCases { Words.lang = l; for k in Alert.Kind.allCases { for g in Sounds.Group.allCases where g != .own { for s in Sounds.of(g, k) { for a in day {
            let n = Sounds.name(s.id, k, a); let u = try XCTUnwrap(Sounds.url(n), n), f = try AVAudioFile(forReading: u); let long = Double(f.length) / f.fileFormat.sampleRate
            XCTAssertLessThan(long, 29.5, n); XCTAssertGreaterThan(long, 0.3, n)
        } } } } }
        Words.lang = .ar
        for id in ["adhan_makkah", "adhan_madinah"] { for i in [0, 1] { let n = try XCTUnwrap(Sounds.full(id, .adhan, day[i])); XCTAssertGreaterThan(try AVAudioPlayer(contentsOf: Sounds.url(n, "m4a")!).duration, 120) } }
        XCTAssertNil(Sounds.full("tone_simple", .adhan, day[1]))
    }
    @MainActor func testNews() {
        let d = Data(#"{"code":9,"ios":{"code":2,"name":"1.1","url":"https://github.com/omor0y/mawaqeet/raw/main/a.ipa","about":{"en":"New","ar":"جديد"}}}"#.utf8); Words.lang = .ar
        XCTAssertEqual(Model.read(d)?.about, "جديد"); XCTAssertEqual(Model.read(d)?.code, 2)
        XCTAssertNil(Model.read(Data(#"{"ios":{"code":2,"name":"1.1","url":"https://example.com/a.ipa"}}"#.utf8))); XCTAssertNil(Model.read(nil)); XCTAssertNil(Model.read(Data(#"{"code":5}"#.utf8)))
    }
}
