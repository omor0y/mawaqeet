import Foundation

/// All that the person chose, for the app, the widgets and the alerts alike.
/// App and widget share it through an app group. Some stores sign the app without one: then Bridge carries the choices over.
final class Store {
    static let cities: [(name: String, lat: Double, lng: Double)] = [
        ("حوطة بني تميم", 23.496, 46.878),
        ("الرياض", 24.7136, 46.6753),
        ("مكة المكرمة", 21.4225, 39.8262),
        ("المدينة المنورة", 24.4686, 39.6142),
        ("جدة", 21.5433, 39.1728),
        ("الدمام", 26.4207, 50.0888),
        ("الخبر", 26.2172, 50.1971),
        ("الأحساء", 25.3833, 49.5860),
        ("القطيف", 26.5196, 50.0115),
        ("الجبيل", 27.0046, 49.6460),
        ("الخرج", 24.1554, 47.3346),
        ("الأفلاج", 22.2833, 46.7333),
        ("وادي الدواسر", 20.4607, 44.7849),
        ("الطائف", 21.2703, 40.4158),
        ("بريدة", 26.3260, 43.9750),
        ("عنيزة", 26.0843, 43.9935),
        ("حائل", 27.5219, 41.6907),
        ("تبوك", 28.3838, 36.5550),
        ("ينبع", 24.0895, 38.0618),
        ("أبها", 18.2164, 42.5053),
        ("خميس مشيط", 18.3000, 42.7333),
        ("جازان", 16.8892, 42.5511),
        ("نجران", 17.4933, 44.1277),
        ("الباحة", 20.0129, 41.4677),
        ("سكاكا", 29.9697, 40.2064),
        ("عرعر", 30.9753, 41.0381),
        ("حفر الباطن", 28.4328, 45.9708),
        ("العارضة", 17.017, 43.150)
    ]   // new ones at the end: the place in this list is what is saved
    static let own = "group.com.mawaqeet.app"

    /// The group that this copy of the app may really use: its own, or the one that the signing store put in its place.
    static let group: String? = {
        #if ALONE
        return nil   // a check of what happens where the store took the group away
        #else
        let names = [own] + (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []) + rights("com.apple.security.application-groups").filter { !$0.contains("*") }
        return names.first { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        #endif
    }()
    /// What the store's own profile grants, from the app itself or from the app around the widget.
    static func rights(_ k: String) -> [String] {
        let m = Bundle.main.bundleURL
        return [m, m.deletingLastPathComponent().deletingLastPathComponent()].flatMap { b -> [String] in
            guard let d = try? Data(contentsOf: b.appendingPathComponent("embedded.mobileprovision")), let a = d.range(of: Data("<?xml".utf8)), let z = d.range(of: Data("</plist>".utf8)), a.lowerBound < z.upperBound,
                  let p = try? PropertyListSerialization.propertyList(from: d[a.lowerBound..<z.upperBound], format: nil) as? [String: Any] else { return [] }
            return (p["Entitlements"] as? [String: Any])?[k] as? [String] ?? []
        }
    }
    static let shared = Store(group.flatMap { UserDefaults(suiteName: $0) } ?? .standard)

    let p: UserDefaults
    init(_ p: UserDefaults) { self.p = p; Words.lang = lang }
    private func key(_ k: String) -> String { "mawaqeet." + k }
    private func bool(_ k: String, _ d: Bool) -> Bool { p.object(forKey: key(k)) as? Bool ?? d }
    private func int(_ k: String, _ d: Int) -> Int { p.object(forKey: key(k)) as? Int ?? d }
    private func set(_ k: String, _ v: Any?) { p.set(v, forKey: key(k)) }

    // LANGUAGE
    var lang: Words.Lang { get { Words.Lang(rawValue: int("lang", -1)) ?? Words.device() } set { set("lang", newValue.rawValue); Words.lang = newValue } }

    // LOOK
    var style: Skin.Style { get { Skin.Style(rawValue: int("style", 0)) ?? .glass } set { let b = black; set("style", newValue.rawValue); set("black", b) } }
    enum Mode: Int, CaseIterable { case auto = 0, day, night
        var name: String { ["حسب الجوال", "نهاري", "ليلي"][rawValue] }
    }
    /// Light, dark, or as the phone is. Who had the app before it knew the light look keeps the dark one.
    var mode: Mode { get { Mode(rawValue: int("mode", asked ? 2 : 0)) ?? .auto } set { set("mode", newValue.rawValue) } }
    /// Whether it is the light look now, where the phone itself is in its light look or not.
    func day(_ light: Bool) -> Bool { mode == .day || mode == .auto && light }
    /// Pure black behind any color and style, for screens that turn black pixels off.
    var black: Bool { get { bool("black", int("style", 0) == 1) } set { set("black", newValue) } }   // 1 was a style of its own once
    /// A hue in degrees, and how strong the color is: 0 is gray, 1 is full.
    var hue: Double { let h = p.object(forKey: key("hue")) as? Double ?? Skin.swatches[0].hue; return h < 0 ? 255 : h }
    var strength: Double { p.object(forKey: key("strength")) as? Double ?? (p.object(forKey: key("hue")) as? Double).map { $0 < 0 ? 0 : 1 } ?? Skin.swatches[0].k }
    func color(_ hue: Double, _ strength: Double) { set("hue", (hue + 360).truncatingRemainder(dividingBy: 360)); set("strength", max(0, min(1, strength))) }
    /// 0 is none, then the place in Ornament.all.
    var ornament: Int { get { let o = int("ornament", 1); return (0...Ornament.all.count).contains(o) ? o : 0 } set { set("ornament", newValue) } }

    // PLACE AND TIMES
    static let here = -1, none = -2
    /// The city's place in the list, here for the phone's own place, or none while nobody has chosen.
    var city: Int { get { let c = int("city", Store.none); return c < Store.here || c >= Store.cities.count ? Store.none : c } set { set("city", newValue) } }
    var placed: Bool { city != Store.none }
    func here(_ lat: Double, _ lng: Double) { set("lat", lat); set("lng", lng); set("named", nil); city = Store.here }
    /// The place's name as it is saved, for the way to the widget.
    var label: (name: String, lang: Int)? { get { p.string(forKey: key("named")).map { ($0, int("namedIn", -1)) } } set { set("named", newValue?.name); set("namedIn", newValue?.lang) } }
    /// The widget answered: it has what the app sent.
    var linked: Bool { get { bool("linked", false) } set { set("linked", newValue) } }
    var spot: (lat: Double, lng: Double) { spot(city) }
    private func spot(_ c: Int) -> (lat: Double, lng: Double) { c == Store.here ? (p.double(forKey: key("lat")), p.double(forKey: key("lng"))) : (Store.cities[max(0, c)].lat, Store.cities[max(0, c)].lng) }
    /// What the phone calls its own place, and the language in which it said so.
    func named(_ s: String) { set("named", s); set("namedIn", lang.rawValue) }
    private var ownName: String? { int("namedIn", -1) == lang.rawValue ? p.string(forKey: key("named")) : nil }
    var nameless: Bool { city == Store.here && ownName == nil }
    func name(_ c: Int) -> String { c >= 0 ? Words.t(Store.cities[c].name) : c == Store.none ? Words.t("اختر مدينتك") : ownName ?? Store.near(spot(c).lat, spot(c).lng) }
    var place: String { name(city) }
    /// In km.
    static func far(_ lat: Double, _ lng: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let r = Double.pi / 180, a = sin((lat2 - lat) / 2 * r), b = sin((lng2 - lng) / 2 * r); return 2 * 6371 * asin(sqrt(a * a + cos(lat * r) * cos(lat2 * r) * b * b))
    }
    /// By the app's own list, with no network: the city itself, near a city, or no name at all.
    static func near(_ lat: Double, _ lng: Double) -> String {
        let l = cities.map { (far(lat, lng, $0.lat, $0.lng), $0.name) }.min { $0.0 < $1.0 }!
        return l.0 <= 15 ? Words.t(l.1) : l.0 <= 120 ? Words.t("قرب %s", Words.t(l.1)) : Words.t("موقعي")
    }
    func shift(_ i: Int) -> Int { int("shift\(i)", 0) }
    func shift(_ i: Int, _ v: Int) { set("shift\(i)", max(-30, min(30, v))) }
    func times(city c: Int? = nil) -> Times {
        let o = spot(c ?? city)
        return Times(lat: o.lat, lng: o.lng, shift: (0..<5).map(shift), zone: .current)
    }

    // ALERTS
    var asked: Bool { get { bool("asked", false) } set { if newValue { lang = lang; if !asked { set("fresh", true); mode = mode } }; set("asked", newValue) } }
    /// Installed since the iPhone's own sound rings as long as nobody has chosen. Who had the app before hears what he always heard.
    private var fresh: Bool { bool("fresh", !asked) }
    func runs(_ k: Alert.Kind) -> Bool { bool("runs\(k.rawValue)", k != .iqama) }
    func runs(_ k: Alert.Kind, _ v: Bool) { set("runs\(k.rawValue)", v) }
    func on(_ k: Alert.Kind, _ i: Int) -> Bool { bool("on\(k.rawValue)_\(i)", true) }
    func on(_ k: Alert.Kind, _ i: Int, _ v: Bool) { set("on\(k.rawValue)_\(i)", v) }
    /// The minutes that the person sets: before the adhan, off the adhan, from the adhan to the iqama, or before the iqama.
    /// What the minutes were before anyone changed them.
    static func first(_ k: Alert.Kind, _ i: Int) -> Int { [10, 0, [25, 20, 20, 10, 20][i], 5][k.rawValue] }
    func plain(_ k: Alert.Kind) -> Bool { (0..<5).allSatisfy { gap(k, $0) == Store.first(k, $0) } }
    func gap(_ k: Alert.Kind, _ i: Int) -> Int { int("gap\(k.rawValue)_\(i)", Store.first(k, i)) }
    func gap(_ k: Alert.Kind, _ i: Int, _ v: Int) { let r = [1...90, -60...60, 1...90, 1...45][k.rawValue]; set("gap\(k.rawValue)_\(i)", max(r.lowerBound, min(r.upperBound, v))) }
    /// Minutes from the adhan to the alert: below zero is before it.
    func at(_ k: Alert.Kind, _ i: Int) -> Int { k == .before ? -gap(k, i) : k == .near ? max(1, gap(.iqama, i) - gap(.near, i)) : gap(k, i) }
    func sound(_ k: Alert.Kind) -> String { p.string(forKey: key("sound\(k.rawValue)")) ?? (fresh ? Sounds.system : Sounds.first) }
    func sound(_ k: Alert.Kind, _ id: String) { set("sound\(k.rawValue)", id) }
    func ownName(_ k: Alert.Kind) -> String? { p.string(forKey: key("own\(k.rawValue)")) }
    func ownName(_ k: Alert.Kind, _ v: String) { set("own\(k.rawValue)", v) }
    var opens: Int { get { int("opens", 0) } set { set("opens", newValue) } }
    /// The opening at which the window last asked to turn the alerts on, and whether the person wants to hear no more of it.
    var reminded: Int { get { int("reminded", 0) } set { set("reminded", newValue) } }
    var silence: Bool { get { bool("silence", false) } set { set("silence", newValue) } }
    /// Only at the second and the fifth opening, and never again after that.
    func reminds() -> Bool { [2, 5].contains(opens) && reminded < opens && !silence }
    /// The adhan as an alarm, which sounds on a silent phone too. iOS 26 and later.
    /// Fajr alone at first: who sleeps needs an alarm, who is at work does not. Who had it before prayers could be chosen keeps it for all.
    var alarm: Bool { get { bool("alarm", false) } set { if newValue && p.object(forKey: key("alarm0")) == nil { for i in 0..<5 { set("alarm\(i)", i == 0) } }; set("alarm", newValue) } }
    /// Whether the adhan of this prayer rings as an alarm.
    func alarm(_ i: Int) -> Bool { alarm && bool("alarm\(i)", true) }
    /// Without a single prayer it is off.
    func alarm(_ i: Int, _ v: Bool) { let l = (0..<5).map { $0 == i ? v : bool("alarm\($0)", true) }; for k in 0..<5 { set("alarm\(k)", l[k]) }; if !l.contains(true) { set("alarm0", true); set("alarm", false) } }

    // ADHKAR AND DAYS
    /// How far the person has come in a list: what the count belongs to, then how often each was said.
    func dhikr(_ list: Int) -> [Int] { p.array(forKey: key("dhikr\(list)")) as? [Int] ?? [] }
    func dhikr(_ list: Int, _ v: [Int]) { set("dhikr\(list)", v) }
    /// How large the adhkar are written: a place in DhikrList.sizes.
    var reading: Int { get { int("reading", 3) } set { set("reading", max(0, min(6, newValue))) } }
    /// Which reminders of days run: 0 the white days, 1 the seasons, 2 Monday and Thursday, 3 Friday. All but the third from the start.
    func days(_ group: Int) -> Bool { bool("days\(group)", group != 2) }
    func days(_ group: Int, _ v: Bool) { set("days\(group)", v) }

    // TASBIH
    var count: Int { get { int("count", 0) } set { set("count", max(0, min(999_999, newValue))) } }
    /// When the small button was pressed once: only a second press soon after it sets the count to zero.
    var armed: Date { get { p.object(forKey: key("armed")) as? Date ?? .distantPast } set { set("armed", newValue) } }
    static let sure = 4.0
    func sure(_ now: Date) -> Bool { let d = now.timeIntervalSince(armed); return d >= 0 && d < Store.sure }

    // UPDATES
    static let trial = true   // this copy is a trial version: who has it gets the next ones too, until they say otherwise
    var beta: Bool { get { bool("beta", Store.trial) } set { set("beta", newValue) } }
    /// "Later" was pressed for this version less than a day ago.
    func waits(_ code: Int) -> Bool { int("waits", 0) == code && Date().timeIntervalSince(p.object(forKey: key("waitsFrom")) as? Date ?? .distantPast) < 86400 }
    func wait(_ code: Int) { set("waits", code); set("waitsFrom", Date()) }
    var news: Data? { get { p.data(forKey: key("news")) } set { set("news", newValue) } }
    var looked: Date { get { p.object(forKey: key("looked")) as? Date ?? .distantPast } set { set("looked", newValue) } }
}
