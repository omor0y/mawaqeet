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
    @MainActor static func set(_ l: [Alert], _ s: Store, _ t: Times) async {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *) else { return }
        let m = AlarmManager.shared
        for a in (try? m.alarms) ?? [] where a.state == .scheduled { try? m.cancel(id: a.id) }
        guard m.authorizationState == .authorized else { return }
        for a in l { await ring(a, a.at, s) }
        #endif
    }
    /// The alarm of this adhan in five seconds. False where the phone allows no alarms.
    @MainActor static func attempt(_ a: Alert, _ s: Store) async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *), AlarmManager.shared.authorizationState == .authorized { return await ring(a, Date().addingTimeInterval(5), s) }
        #endif
        return false
    }
    #if canImport(AlarmKit)
    @available(iOS 26.0, *) @discardableResult @MainActor private static func ring(_ a: Alert, _ at: Date, _ s: Store) async -> Bool {
        let stop = AlarmButton(text: LocalizedStringResource(stringLiteral: Words.t("وقّف")), textColor: .white, systemImageName: "stop.fill")
        let look = AlarmAttributes<Nothing>(presentation: AlarmPresentation(alert: AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: a.title), stopButton: stop)), metadata: Nothing(), tintColor: Skin(s).main.color)
        let f = Sounds.fileName(s.sound(a.kind), a.kind, a.adhan)
        return (try? await AlarmManager.shared.schedule(id: UUID(), configuration: .alarm(schedule: .fixed(at), attributes: look, sound: f.map { .named($0) } ?? .default))) != nil
    }
    #endif
}
#if canImport(AlarmKit)
@available(iOS 26.0, *) struct Nothing: AlarmMetadata {}
#endif
