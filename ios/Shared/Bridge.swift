import Foundation
import notify
import Security

/// The way from the app to its widgets where the signing store left the two without a common group.
/// Two ways at once, as neither is sure: numbers that the phone keeps beside the name of a notice, which work while the app is alive,
/// and an entry in the keychain, which most stores sign as common to both. The widget keeps what it took.
enum Bridge {
    static let look = "com.mawaqeet.app.link.look", place = "com.mawaqeet.app.link.place", seen = "com.mawaqeet.app.link.seen"
    static var needed: Bool { Store.group == nil }

    // WHAT GOES OVER: two numbers of 64 bits
    static func looks(_ s: Store) -> UInt64 {
        var v: UInt64 = 1
        func add(_ x: Int, _ bits: UInt64) { v = v << bits | UInt64(max(0, min((1 << Int(bits)) - 1, x))) }
        add([2, 3, 1][s.mode.rawValue], 2)   // 1 is what an app sent that knew no light look
        add(s.style == .colored ? 1 : 0, 1); add(s.black ? 1 : 0, 1); add(s.lang.rawValue, 3); add(s.city + 2, 7); add(Int(s.hue), 9); add(Int((s.strength * 20).rounded()), 5); add(s.ornament, 5)
        for i in 0..<5 { add(s.shift(i) + 30, 6) }
        return v
    }
    static func places(_ s: Store) -> UInt64 { let o = s.spot; return UInt64(UInt32(bitPattern: Int32((o.lat * 1e5).rounded()))) << 32 | UInt64(UInt32(bitPattern: Int32((o.lng * 1e5).rounded()))) }
    static func read(_ look: UInt64, _ place: UInt64, into s: Store) {
        var v = look
        func next(_ bits: UInt64) -> Int { let x = Int(v & (1 << bits - 1)); v >>= bits; return x }
        for i in (0..<5).reversed() { let x = next(6) - 30; if s.shift(i) != x { s.shift(i, x) } }
        s.ornament = next(5); let k = Double(next(5)) / 20; s.color(Double(next(9)), k); let city = next(7) - 2
        s.lang = Words.Lang(rawValue: next(3)) ?? .ar; let black = next(1) == 1; s.style = next(1) == 1 ? .colored : .glass; s.black = black; let look = next(2); s.mode = look == 2 ? .auto : look == 3 ? .day : .night
        if city == Store.here { s.here(Double(Int32(bitPattern: UInt32(place >> 32))) / 1e5, Double(Int32(bitPattern: UInt32(place & 0xFFFF_FFFF))) / 1e5) } else { s.city = city }
    }

    // THE PHONE'S NUMBERS: they stay while somebody holds the name
    private static let lock = NSLock()
    private static var held: [String: Int32] = [:]
    private static func hold(_ n: String) -> Int32? {
        lock.lock(); defer { lock.unlock() }
        if let t = held[n] { return t }
        var t: Int32 = 0; guard notify_register_check(n, &t) == 0 else { return nil }
        held[n] = t; return t
    }
    static func number(_ n: String) -> UInt64 { var v: UInt64 = 0; if let t = hold(n) { notify_get_state(t, &v) }; return v }
    static func number(_ n: String, _ v: UInt64) { if let t = hold(n) { notify_set_state(t, v) } }

    // THE KEYCHAIN
    private static func entry(_ group: String?) -> [CFString: Any] { var q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.mawaqeet.app.link", kSecAttrAccount: "choices"]; if let g = group { q[kSecAttrAccessGroup] = g }; return q }
    private static func keep(_ d: Data) {
        SecItemDelete(entry(nil) as CFDictionary)
        let l = Store.rights("keychain-access-groups").filter { !$0.hasPrefix("com.apple") }
        for g in [nil] + Array(Set(l + l.map { $0.replacingOccurrences(of: "*", with: "com.mawaqeet.app") })) as [String?] { var q = entry(g); q[kSecValueData] = d; q[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock; SecItemAdd(q as CFDictionary, nil) }
    }
    private static func kept() -> [String: Any]? {
        var q = entry(nil), o: CFTypeRef?; q[kSecReturnData] = true; q[kSecMatchLimit] = kSecMatchLimitOne
        guard SecItemCopyMatching(q as CFDictionary, &o) == errSecSuccess, let d = o as? Data else { return nil }
        return try? PropertyListSerialization.propertyList(from: d, format: nil) as? [String: Any]
    }

    /// In the app, after every choice and at every opening.
    static func send(_ s: Store) {
        guard needed, s.asked else { return }
        let a = looks(s), b = places(s); number(place, b); number(look, a); _ = number(seen)
        var o: [String: Any] = ["look": "\(a)", "place": "\(b)"]; if let n = s.label { o["name"] = n.name; o["in"] = n.lang }
        if let d = try? PropertyListSerialization.data(fromPropertyList: o, format: .binary, options: 0) { keep(d) }
    }
    /// Whether the widget has said that it holds these very choices.
    static func answered(_ s: Store) -> Bool { !needed || number(seen) == looks(s) }
    /// In the widget, before it draws.
    static func take(_ s: Store) {
        guard needed else { return }
        let o = kept(), old = (o?["look"] as? String).flatMap { UInt64($0) } ?? 0, now = number(look), a = now != 0 ? now : old
        guard a != 0 else { return }
        let b = now != 0 ? number(place) : (o?["place"] as? String).flatMap { UInt64($0) } ?? 0
        if looks(s) != a || s.city == Store.here && places(s) != b { read(a, b, into: s) }
        if old == a, let n = o?["name"] as? String, let l = o?["in"] as? Int, s.label?.name != n || s.label?.lang != l { s.label = (n, l) }
        number(seen, a)
    }
}
