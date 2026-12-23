import BackgroundTasks
import SwiftUI
import UserNotifications

final class Delegate: NSObject, UIApplicationDelegate {
    func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = Model.shared
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Model.refresh, using: .main) { task in
            let work = Task { @MainActor in await Model.shared.plan(); await Model.shared.look(false); task.setTaskCompleted(success: true) }
            task.expirationHandler = { work.cancel() }
        }
        return true
    }
}

@main struct MawaqeetApp: App {
    @UIApplicationDelegateAdaptor(Delegate.self) private var delegate
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var m = Model.shared
    init() { Words.more = AppWords.rows }
    var body: some Scene {
        WindowGroup {
            Root(m: m).preferredColorScheme(.dark)
                .task { m.known(); if Demo.on { await Demo.run(m) } else { m.store.opens += 1; await m.ask(); m.offer(); m.remind(); await m.look(false); await m.name() } }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in Task { await m.plan() } }
        }
        .onChange(of: phase) { p in if p == .active, !Demo.on { if Bridge.needed { m.share() } else { m.count() }; Task { await m.plan(); m.offer(); await m.look(false); await m.name() } } else if p == .background { Model.wake() } }
    }
}
