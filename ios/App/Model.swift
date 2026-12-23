import AVFoundation
import BackgroundTasks
import CoreLocation
import SwiftUI
import UserNotifications
import WidgetKit

/// Holds the page together: what changed, what may be heard, where the phone is, and which alerts are set.
@MainActor final class Model: NSObject, ObservableObject {
    static let shared = Model()
    static let refresh = "com.mawaqeet.app.refresh"
    let store = Store.shared

    @Published var allowed: UNAuthorizationStatus = .notDetermined
    /// Until when alerts are set, as the phone itself says.
    @Published var until: Date?
    @Published var playing: String?
    @Published var word: String?
    @Published var news: News?
    @Published var looking = false
    @Published var tab = 0
    /// Of the first day.
    @Published var step = 0

    // CHANGES
    private var work: Task<Void, Never>?
    /// After each choice. The alerts and widgets follow when the person is done tapping.
    func change(_ f: () -> Void) {
        objectWillChange.send(); f(); work?.cancel()
        work = Task { try? await Task.sleep(nanoseconds: 500_000_000); if Task.isCancelled { return }; self.share(); await self.plan() }
    }
    /// How many widgets of the app the person has put on the screens.
    @Published var widgets = 0
    @Published var adding = false
    /// The pages that open from the first one, and which list of adhkar is open.
    @Published var dhikr = false
    @Published var qibla = false
    @Published var list: Int?
    enum Over: String, Identifiable { case dhikr, qibla, adding; var id: String { rawValue } }
    /// The page that lies over the others now.
    var over: Over? {
        get { dhikr ? .dhikr : qibla ? .qibla : adding ? .adding : nil }
        set { if dhikr != (newValue == .dhikr) { dhikr.toggle() }; if qibla != (newValue == .qibla) { qibla.toggle() }; if adding != (newValue == .adding) { adding.toggle() } }
    }
    /// The widgets draw what was chosen. Where the store left them without a common group they get it over the Bridge, and answer when they have it.
    func share() {
        Bridge.send(store); WidgetCenter.shared.reloadAllTimelines(); count()
        guard Bridge.needed else { return }
        Task { for _ in 0..<8 { try? await Task.sleep(nanoseconds: 1_500_000_000); if Bridge.answered(store) { if !store.linked { objectWillChange.send(); store.linked = true }; return } } }
    }
    func count() { WidgetCenter.shared.getCurrentConfigurations { r in let n = (try? r.get().count) ?? 0; Task { @MainActor in if self.widgets != n { self.widgets = n } } } }
    func say(_ s: String) { word = Words.t(s); let w = word; Task { try? await Task.sleep(nanoseconds: 3_500_000_000); if self.word == w { self.word = nil } } }

    // ALERTS
    private let center = UNUserNotificationCenter.current()
    /// The phone's own question. It shows by itself at the first opening, as in most apps.
    func ask() async { _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge]); await plan() }

    private var planning = false, again = false
    /// Puts the alerts of the coming days into the phone, which then needs no app to ring them.
    func plan() async {
        if planning { again = true; return }
        planning = true; defer { planning = false }
        repeat {
            again = false
            allowed = Demo.off ? .denied : await center.notificationSettings().authorizationStatus
            let now = Date(), t = store.times(), days = Days.next(store, t, now, 3), l = Alert.plan(store, t, now, less: days.count)
            guard allowed == .authorized || allowed == .provisional || allowed == .ephemeral else { until = nil; center.removeAllPendingNotificationRequests(); _ = await Alarms.set([], store); continue }
            // Beside an alarm its alert makes no sound. If the phone takes no alarm, the alert sounds as ever.
            let alarms = await Alarms.set(store.alarm ? Array(l.filter { $0.kind == .adhan && store.alarm($0.adhan.index) }.prefix(20)) : [], store)
            var new = l.map { request($0, t, silent: alarms.contains($0.id)) }
            for d in days { let c = UNMutableNotificationContent(); c.title = Words.t(d.day.title); c.body = d.day.says; c.threadIdentifier = "days"; new.append(UNNotificationRequest(identifier: "day-\(Int(d.at.timeIntervalSince1970))", content: c, trigger: Model.trigger(d.at))) }   // these make no sound
            if let last = l.last?.at, last.timeIntervalSince(now) > 2 * 86400 {
                let c = UNMutableNotificationContent(); c.title = Words.t("افتح التطبيق عشان تستمر التنبيهات"); c.body = Words.t("فتحة وحدة تكفي لكم يوم"); c.sound = .default
                new.append(UNNotificationRequest(identifier: "open", content: c, trigger: Model.trigger(last.addingTimeInterval(-86400 + 2400))))
            }
            // One with the same name is replaced. Only what is no longer wanted is taken out: a removal runs later than it says, and could take a new one with it.
            let names = Set(new.map(\.identifier)), old = await center.pendingNotificationRequests().map(\.identifier)
            center.removePendingNotificationRequests(withIdentifiers: old.filter { $0 != "try" && !names.contains($0) })
            for r in new { try? await center.add(r) }
            let set = await center.pendingNotificationRequests().filter { $0.identifier != "open" && $0.identifier != "try" && !$0.identifier.hasPrefix("day-") }.compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }
            until = set.max()
        } while again
        Model.wake()
    }
    static func trigger(_ d: Date) -> UNCalendarNotificationTrigger {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        var p = c.dateComponents([.year, .month, .day, .hour, .minute, .second], from: d); p.timeZone = c.timeZone; p.calendar = c
        return UNCalendarNotificationTrigger(dateMatching: p, repeats: false)
    }
    private func content(_ a: Alert, _ t: Times, silent: Bool = false) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent(), id = store.sound(a.kind)
        c.title = a.title; c.body = a.about(t) + " · " + store.place; c.sound = silent ? nil : Sounds.sound(id, a.kind, a.adhan); c.interruptionLevel = .timeSensitive; c.threadIdentifier = "prayer"
        if let f = Sounds.full(id, a.kind, a.adhan) { c.userInfo = ["full": f] }
        return c
    }
    private func request(_ a: Alert, _ t: Times, silent: Bool) -> UNNotificationRequest { UNNotificationRequest(identifier: a.id, content: content(a, t, silent: silent), trigger: Model.trigger(a.at)) }
    /// The next alert of this kind, in five seconds.
    func attempt(_ k: Alert.Kind) async {
        quiet(); let t = store.times(), next = t.now(Date()).next, rings = k == .adhan && store.alarm
        // Where only some prayers ring as an alarm, the next one of those is tried
        let a = Alert(store, k, !rings || store.alarm(next.index) ? next : t.of(t.day(of: next.at) + 1).first { store.alarm($0.index) } ?? next)
        let silent = rings ? await Alarms.attempt(a, store) : false
        do { try await center.add(UNNotificationRequest(identifier: "try", content: content(a, t, silent: silent), trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))); say("بيطلع التنبيه بعد خمس ثواني، اقفل الشاشة إذا تبي") } catch { say("إشعارات التطبيق مقفولة من إعدادات الجهاز.") }
    }
    /// Asks the phone to wake the app now and then, so that new days are added. It may come late or never: the plan holds for days without it.
    nonisolated static func wake() { let r = BGAppRefreshTaskRequest(identifier: refresh); r.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 3600); try? BGTaskScheduler.shared.submit(r) }

    // SOUND
    private var player: AVAudioPlayer?
    func quiet() { if playing?.hasPrefix("voice") == true { UIApplication.shared.isIdleTimerDisabled = false }; player?.stop(); player = nil; playing = nil; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    func play(_ u: URL?, _ id: String) {
        quiet()
        guard let u = u, let p = try? AVAudioPlayer(contentsOf: u) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback); try? AVAudioSession.sharedInstance().setActive(true)
        p.delegate = self; p.play(); player = p; playing = id
    }
    /// The recording of a dhikr. The screen stays on as long as it is heard.
    func hear(_ d: Adhkar.Item) {
        let id = "voice\(d.text)"; if playing == id { quiet(); return }
        play(d.voice, id); if playing == id { UIApplication.shared.isIdleTimerDisabled = true } else { say("ما قدرت أشغّل الصوت") }
    }
    func hear(_ id: String, _ k: Alert.Kind) {
        if playing == id { quiet(); return }
        if id == Sounds.system { quiet(); AudioServicesPlayAlertSound(1007); return }
        play(id == Sounds.file ? Sounds.ownFile(k) : Sounds.url(Sounds.name(id, k, store.times().now(Date()).next)), id)
    }
    /// The person's own file becomes a sound of at most 29 seconds in the place where the system looks for sounds.
    func keep(_ from: URL, _ k: Alert.Kind) {
        let open = from.startAccessingSecurityScopedResource(); defer { if open { from.stopAccessingSecurityScopedResource() } }
        do {
            let i = try AVAudioFile(forReading: from), f = i.processingFormat, room = AVAudioFrameCount(min(Double(i.length), 29 * f.sampleRate))
            guard room > 0, let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: room) else { throw CocoaError(.fileReadCorruptFile) }
            try i.read(into: b, frameCount: room)
            try FileManager.default.createDirectory(at: Sounds.folder, withIntermediateDirectories: true)
            let u = Sounds.ownFile(k); try? FileManager.default.removeItem(at: u)
            try autoreleasepool { let o = try AVAudioFile(forWriting: u, settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: f.sampleRate, AVNumberOfChannelsKey: f.channelCount, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false], commonFormat: f.commonFormat, interleaved: f.isInterleaved); try o.write(from: b) }
            change { store.ownName(k, from.deletingPathExtension().lastPathComponent); store.sound(k, Sounds.file) }
            play(u, Sounds.file)
        } catch { say("ما قدرت أقرأ الملف، جرّب ملف ثاني") }
    }

    // PLACE
    private lazy var places: CLLocationManager = { let m = CLLocationManager(); m.delegate = self; m.desiredAccuracy = kCLLocationAccuracyKilometer; return m }()
    private var seeking = false
    func here() {
        seeking = true
        switch places.authorizationStatus {
        case .notDetermined: places.requestWhenInUseAuthorization()
        case .denied, .restricted: seeking = false; say("شغّل الموقع من إعدادات الجهاز وجرب مرة ثانية")
        default: say("أحدد موقعك…"); places.requestLocation()
        }
    }

    /// What the phone's own maps call the place. Until they answer, or without a network, the nearest city of the list stands there.
    func name() async {
        guard store.nameless else { return }
        let o = store.spot, l = Words.lang
        guard let p = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: o.lat, longitude: o.lng), preferredLocale: Locale(identifier: l.code)).first, let n = [p.locality, p.subAdministrativeArea, p.subLocality, p.administrativeArea].compactMap({ $0 }).first(where: { !$0.isEmpty && $0.count < 40 }), l == Words.lang, store.spot == o else { return }
        change { store.named(n) }
    }

    // ALERTS THAT ARE OFF
    @Published var asking = false
    func remind() { if store.asked, allowed == .denied, !offered, store.reminds() { store.reminded = store.opens; asking = true } }
    /// The phone asks only once. After a no, only its settings can turn the alerts on.
    func turnOn() async { asking = false; if allowed == .notDetermined { await ask() } else if let u = URL(string: UIApplication.openNotificationSettingsURLString) { await UIApplication.shared.open(u) } }

    // UPDATES
    struct News: Equatable { let code: Int, name: String, url: URL, about: String }
    static let file = "version.json", trial = "beta.json", from = "https://github.com/omor0y/mawaqeet/"
    static var mine: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? .max }
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "MawaqeetVersion") as? String ?? "" }
    static func read(_ d: Data?) -> News? {
        guard let d = d, let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let i = o["ios"] as? [String: Any], let code = i["code"] as? Int, let name = i["name"] as? String, let s = i["url"] as? String, s.hasPrefix(from), let u = URL(string: s) else { return nil }
        let a = i["about"] as? [String: String]; return News(code: code, name: name, url: u, about: a?[Words.lang.code] ?? a?["en"] ?? "")
    }
    func look(_ asked: Bool) async {
        if looking || !asked && Date().timeIntervalSince(store.looked) < 43200 { return }
        looking = true; defer { looking = false }
        do {
            var d = try await Model.get(Model.file)
            if store.beta, let b = try? await Model.get(Model.trial), let x = Model.read(b), x.code > Model.read(d)?.code ?? 0 { d = b }
            store.news = d; store.looked = Date(); known(); if asked && news == nil { say("عندك آخر إصدار") }
            if let n = news, asked || !store.waits(n.code) { offered = store.asked }
        } catch { if asked { say("ما قدرت أوصل للتحديث، تأكد من النت وجرب بعدين") } }
    }
    /// The same file in three places: a network that keeps one of them away seldom keeps all.
    static func places(_ f: String) -> [String] { ["https://raw.githubusercontent.com/omor0y/mawaqeet/main/" + f, "https://api.github.com/repos/omor0y/mawaqeet/contents/" + f + "?ref=main", "https://cdn.jsdelivr.net/gh/omor0y/mawaqeet@main/" + f] }
    private static func get(_ f: String) async throws -> Data {
        for u in places(f) {
            var r = URLRequest(url: URL(string: u)!); r.cachePolicy = .reloadIgnoringLocalCacheData; r.timeoutInterval = 12; r.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
            if let (d, a) = try? await URLSession.shared.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200, read(d) != nil || (try? JSONSerialization.jsonObject(with: d)) is [String: Any] { return d }
        }
        throw URLError(.badServerResponse)
    }
    /// A new version comes up over whatever page is open. "Later" keeps it away for a day.
    @Published var offered = false
    func offer() { known(); if let n = news, store.asked, !store.waits(n.code) { offered = true } }
    func known() { let n = Model.read(store.news); news = n.map { $0.code > Model.mine } == true ? n : nil }
}

extension Model: AVAudioPlayerDelegate, CLLocationManagerDelegate, UNUserNotificationCenterDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully ok: Bool) { Task { @MainActor in if self.player === p { self.quiet() } } }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { Task { @MainActor in if self.seeking, m.authorizationStatus != .notDetermined { self.here() } } }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        guard let c = l.last?.coordinate else { return }
        Task { @MainActor in guard self.seeking else { return }; self.seeking = false; self.word = nil; self.change { self.store.here((c.latitude * 100).rounded() / 100, (c.longitude * 100).rounded() / 100) }; await self.name() }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { Task { @MainActor in if self.seeking { self.seeking = false; self.say("ما قدرت أحدد موقعك، اختر مدينتك من القائمة") } } }

    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
    /// A tap on an adhan plays it to its end: the system itself stops at thirty seconds.
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        guard let f = r.notification.request.content.userInfo["full"] as? String, Date().timeIntervalSince(r.notification.date) < 600 else { return }
        await MainActor.run { self.tab = 0; self.play(Sounds.url(f, "m4a"), "full") }
    }
}
