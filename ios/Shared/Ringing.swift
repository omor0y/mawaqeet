import AppIntents
import SwiftUI
#if canImport(AlarmKit)
import AlarmKit

/// What a ringing alarm says. Another process draws it, so the words are ready when the alarm is set.
@available(iOS 26.0, *) struct Ringing: AlarmMetadata { var title = "", stop = "" }

/// The stop button on the Lock Screen and in the island. It stays there if the person unlocks the phone without stopping the alarm.
@available(iOS 26.0, *) struct Hush: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop"
    static var isDiscoverable = false
    @Parameter(title: "Alarm") var alarm: String
    init() {}
    init(_ id: UUID) { alarm = id.uuidString }
    func perform() async throws -> some IntentResult { if let id = UUID(uuidString: alarm) { try? AlarmManager.shared.stop(id: id) }; return .result() }
}
#endif
