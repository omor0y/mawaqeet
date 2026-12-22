import CryptoKit
import Foundation
import SwiftUI
#if canImport(AlarmKit)
import ActivityKit
import AlarmKit
#endif

/// The adhan as an alarm: it sounds on a silent phone and in a Focus too, until the person stops it. iOS 26 and later.
enum Alarms {
    static var can: Bool { if #available(iOS 26.0, *) { return true } else { return false } }
    @MainActor static func ask() async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return (try? await AlarmManager.shared.requestAuthorization()) == .authorized }
        #endif
        return false
    }
    /// Whether the phone still allows them: a person can take that back in the settings at any time.
    static var may: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return AlarmManager.shared.authorizationState == .authorized }
        #endif
        return false
    }
    /// Sets these alarms and tells which of them the phone took. One that is there already stays untouched: phones miss alarms that are set again and again.
    @MainActor static func set(_ l: [Alert], _ s: Store) async -> Set<String> {
        var there = Set<String>()
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *) else { return there }
        let m = AlarmManager.shared, old = (try? m.alarms) ?? [], new = Dictionary(l.map { (name($0, s), $0) }, uniquingKeysWith: { a, _ in a })
        for a in old where a.state == .scheduled && a.id != trial && new[a.id] == nil {
            if case .fixed(let d)? = a.schedule, abs(d.timeIntervalSinceNow) < 2 * late + 2 { continue }   // about to ring
            try? m.cancel(id: a.id)
        }
        guard may else { return there }
        for (id, a) in new { if old.contains(where: { $0.id == id }) { there.insert(a.id) } else if await ring(id, a, a.at.addingTimeInterval(late), s) { there.insert(a.id) } }
        #endif
        return there
    }
    /// The usual alert comes first and wakes the phone: on one that sleeps deeply an alarm alone can be late.
    static let late = 3.0
    static let trial = UUID(uuidString: "4D415741-5145-4554-8000-545249414C00")!
    /// The same alarm always has the same name, and one that rings or looks different has another.
    @MainActor static func name(_ a: Alert, _ s: Store) -> UUID {
        let b = Array(SHA256.hash(data: Data("\(a.id) \(a.at.timeIntervalSince1970) \(a.title) \(Sounds.fileName(s.sound(a.kind), a.kind, a.adhan) ?? "") \(Words.t("وقّف")) \(s.hue) \(s.style)".utf8)))
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }
    /// The alarm of this adhan in five seconds. False where the phone allows no alarms.
    @MainActor static func attempt(_ a: Alert, _ s: Store) async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *), may { try? AlarmManager.shared.cancel(id: trial); return await ring(trial, a, Date().addingTimeInterval(5 + late), s) }
        #endif
        return false
    }
    #if canImport(AlarmKit)
    @available(iOS 26.0, *) @discardableResult @MainActor private static func ring(_ id: UUID, _ a: Alert, _ at: Date, _ s: Store) async -> Bool {
        let stop = AlarmButton(text: LocalizedStringResource(stringLiteral: Words.t("وقّف")), textColor: .white, systemImageName: "stop.fill")
        let look = AlarmAttributes<Nothing>(presentation: AlarmPresentation(alert: AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: a.title), stopButton: stop)), metadata: Nothing(), tintColor: Skin(s).accent.color)
        let f = Sounds.fileName(s.sound(a.kind), a.kind, a.adhan)
        return (try? await AlarmManager.shared.schedule(id: id, configuration: .alarm(schedule: .fixed(at), attributes: look, sound: f.map { .named($0) } ?? .default))) != nil
    }
    #endif
}
#if canImport(AlarmKit)
@available(iOS 26.0, *) struct Nothing: AlarmMetadata {}
#endif
