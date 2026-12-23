import SwiftUI
import UserNotifications

/// For the pictures and checks on the build machine. It does nothing unless the app is started with -demo.
enum Demo {
    static let on = CommandLine.arguments.contains("-demo")
    static var now: Date { on ? Date(timeIntervalSince1970: 1_798_096_800) : Date() }   // 24 December 2026, 10:20 in Riyadh
    static var heading: Double? { value("-qibla").flatMap(Double.init) }
    static let off = on && CommandLine.arguments.contains("-off")
    private static func value(_ k: String) -> String? { let a = CommandLine.arguments; return a.firstIndex(of: k).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
    @MainActor static func run(_ m: Model) async {
        let s = m.store
        m.change { if let l = value("-lang").flatMap(Int.init), let x = Words.Lang(rawValue: l) { s.lang = x }; s.mode = value("-mode").flatMap(Int.init).flatMap(Store.Mode.init) ?? .night; if let v = value("-style").flatMap(Int.init), let x = Skin.Style(rawValue: v) { s.style = x }; s.color(value("-hue").flatMap(Double.init) ?? Skin.swatches[0].hue, value("-k").flatMap(Double.init) ?? Skin.swatches[0].k); s.black = value("-black") != nil; s.ornament = value("-orn").flatMap(Int.init) ?? 1; s.asked = value("-first") == nil; if s.asked { s.city = value("-city").flatMap(Int.init) ?? 0 } else if (value("-first").flatMap(Int.init) ?? 0) < 2 { s.city = Store.none } }; m.step = value("-first").flatMap(Int.init) ?? 0; if value("-news") != nil { m.news = Model.News(code: 99, name: "1.1", url: URL(string: Model.from)!, about: ""); m.offered = true }; if value("-off") != nil { try? await Task.sleep(nanoseconds: 1_800_000_000); m.allowed = .denied; m.asking = value("-off") == "2" }
        m.adding = value("-adding") != nil; m.qibla = value("-qibla") != nil; if let d = value("-dhikr").flatMap(Int.init) { m.list = d < 0 ? nil : d; m.dhikr = true }
        m.tab = value("-tab").flatMap(Int.init) ?? 0
    }
}
