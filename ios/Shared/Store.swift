import Foundation

/// All that the person chose, for the app, the widgets and the alerts alike.
/// App and widget share it through an app group. Some stores sign the app without one: then the widget keeps to its own choices.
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
        var names = [own] + (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? [])
        if let u = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), let d = try? Data(contentsOf: u),
           let a = d.range(of: Data("<?xml".utf8)), let z = d.range(of: Data("</plist>".utf8)), a.lowerBound < z.upperBound,
           let p = try? PropertyListSerialization.propertyList(from: d[a.lowerBound..<z.upperBound], format: nil) as? [String: Any],
           let e = p["Entitlements"] as? [String: Any], let g = e["com.apple.security.application-groups"] as? [String] { names += g.filter { !$0.contains("*") } }
        return names.first { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
    }()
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
    var style: Skin.Style { get { Skin.Style(rawValue: int("style", 0)) ?? .glass } set { set("style", newValue.rawValue) } }
    /// A hue in degrees, or below zero for silver.
    var hue: Double { get { p.object(forKey: key("hue")) as? Double ?? Skin.violet } set { set("hue", newValue) } }

    // PLACE AND TIMES
    /// The city's place in the list, or -1 for the device's own place.
    var city: Int { get { let c = int("city", 0); return c < -1 || c >= Store.cities.count ? 0 : c } set { set("city", newValue) } }
    func here(_ lat: Double, _ lng: Double) { set("lat", lat); set("lng", lng); city = -1 }
    static func name(_ city: Int) -> String { Words.t(city < 0 ? "موقعي" : cities[city].name) }
    var place: String { Store.name(city) }
    func shift(_ i: Int) -> Int { int("shift\(i)", 0) }
    func shift(_ i: Int, _ v: Int) { set("shift\(i)", max(-30, min(30, v))) }
    func times(city c: Int? = nil) -> Times {
        let c = c ?? city
        return Times(lat: c < 0 ? p.double(forKey: key("lat")) : Store.cities[c].lat, lng: c < 0 ? p.double(forKey: key("lng")) : Store.cities[c].lng, shift: (0..<5).map(shift), zone: .current)
    }

    // ALERTS
    var asked: Bool { get { bool("asked", false) } set { if newValue { lang = lang }; set("asked", newValue) } }
    func runs(_ k: Alert.Kind) -> Bool { bool("runs\(k.rawValue)", k != .iqama) }
    func runs(_ k: Alert.Kind, _ v: Bool) { set("runs\(k.rawValue)", v) }
    func on(_ k: Alert.Kind, _ i: Int) -> Bool { bool("on\(k.rawValue)_\(i)", true) }
    func on(_ k: Alert.Kind, _ i: Int, _ v: Bool) { set("on\(k.rawValue)_\(i)", v) }
    /// The minutes that the person sets: before the adhan, off the adhan, from the adhan to the iqama, or before the iqama.
    func gap(_ k: Alert.Kind, _ i: Int) -> Int { int("gap\(k.rawValue)_\(i)", [10, 0, [25, 20, 20, 10, 20][i], 5][k.rawValue]) }
    func gap(_ k: Alert.Kind, _ i: Int, _ v: Int) { let r = [1...90, -60...60, 1...90, 1...45][k.rawValue]; set("gap\(k.rawValue)_\(i)", max(r.lowerBound, min(r.upperBound, v))) }
    /// Minutes from the adhan to the alert: below zero is before it.
    func at(_ k: Alert.Kind, _ i: Int) -> Int { k == .before ? -gap(k, i) : k == .near ? max(1, gap(.iqama, i) - gap(.near, i)) : gap(k, i) }
    func sound(_ k: Alert.Kind) -> String { p.string(forKey: key("sound\(k.rawValue)")) ?? Sounds.first }
    func sound(_ k: Alert.Kind, _ id: String) { set("sound\(k.rawValue)", id) }
    func ownName(_ k: Alert.Kind) -> String? { p.string(forKey: key("own\(k.rawValue)")) }
    func ownName(_ k: Alert.Kind, _ v: String) { set("own\(k.rawValue)", v) }
    /// The adhan as an alarm, which sounds on a silent phone too. iOS 26 and later.
    var alarm: Bool { get { bool("alarm", false) } set { set("alarm", newValue) } }

    // UPDATES
    var news: Data? { get { p.data(forKey: key("news")) } set { set("news", newValue) } }
    var looked: Date { get { p.object(forKey: key("looked")) as? Date ?? .distantPast } set { set("looked", newValue) } }
}
