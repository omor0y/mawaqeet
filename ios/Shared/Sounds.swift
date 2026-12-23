import Foundation
import UserNotifications

/// All sounds that an alert can have. The system plays them, and only up to thirty seconds each: longer ones have a second file, which the app plays when the alert is tapped.
/// To add one: put its file into ios/Sounds and a line into all.
enum Sounds {
    enum Group: Int, CaseIterable { case tones, voice, adhan, iqama, own
        var name: String { ["نغمات بسيطة", "صوت يتكلم", "أصوات الأذان", "أصوات الإقامة", "من جهازك"][rawValue] }
    }
    struct Sound: Identifiable { let id: String, group: Group, name: String }
    static let first = "tone_simple", say = "say", system = "system", file = "file", one = "adhan_makkah_one"
    /// What rings as long as nobody has chosen: one takbir at the adhan, words before the iqama, a plain tone for the others.
    static func first(_ k: Alert.Kind) -> String { k == .adhan ? one : k == .near ? say : first }
    static let all = [
        Sound(id: "tone_simple", group: .tones, name: "بسيطة"), Sound(id: "tone_ring", group: .tones, name: "قطرة"), Sound(id: "tone_tap", group: .tones, name: "نقرة"), Sound(id: "tone_calm", group: .tones, name: "هادئة"), Sound(id: "tone_twice", group: .tones, name: "نقرتين"),
        Sound(id: say, group: .voice, name: "يقول اسم الصلاة"),
        Sound(id: "adhan_makkah", group: .adhan, name: "الحرم المكي"), Sound(id: "adhan_makkah_one", group: .adhan, name: "مكة، تكبيرة وحدة"), Sound(id: "adhan_makkah_short", group: .adhan, name: "مكة، تكبيرتين"),
        Sound(id: "adhan_madinah", group: .adhan, name: "الحرم النبوي"), Sound(id: "adhan_madinah_one", group: .adhan, name: "المدينة، تكبيرة وحدة"), Sound(id: "adhan_madinah_short", group: .adhan, name: "المدينة، تكبيرتين"),
        Sound(id: "iqama_makkah", group: .iqama, name: "إقامة الحرم المكي"), Sound(id: "iqama_makkah_short", group: .iqama, name: "الإقامة، بدايتها بس"),
        Sound(id: system, group: .own, name: "نغمة الآيفون"), Sound(id: file, group: .own, name: "ملف صوت")]

    static func find(_ id: String) -> Sound { all.first { $0.id == id } ?? all[0] }
    /// The sounds of a group that suit this alert: an adhan only at the adhan, an iqama only at the iqama.
    static func of(_ g: Group, _ k: Alert.Kind) -> [Sound] { g == .adhan && k != .adhan || g == .iqama && k != .iqama ? [] : all.filter { $0.group == g } }

    /// The name of the file for this prayer, without its ending.
    static func name(_ id: String, _ k: Alert.Kind, _ a: Times.Adhan) -> String {
        if find(id).group == .adhan && a.index == 0 { return id + "_fajr" }   // with "prayer is better than sleep"
        if id == say { return "say_" + ["ar", "en", "ur", "ur", "en"][Words.lang.rawValue] + "_" + ["before", "adhan", "iqama", "near"][k.rawValue] + "_\(a.friday ? 5 : a.index)" }
        return id
    }
    static func url(_ name: String, _ ending: String = "caf") -> URL? { Bundle.main.url(forResource: name, withExtension: ending) }
    static var folder: URL { FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Sounds") }
    static func ownFile(_ k: Alert.Kind) -> URL { folder.appendingPathComponent("own_\(k.rawValue).wav") }

    /// The file that the system is to play, or nothing for its own sound.
    static func fileName(_ id: String, _ k: Alert.Kind, _ a: Times.Adhan) -> String? {
        if id == system { return nil }
        if id == file { return FileManager.default.fileExists(atPath: ownFile(k).path) ? ownFile(k).lastPathComponent : nil }
        let n = name(id, k, a); return (url(n) != nil ? n : first) + ".caf"
    }
    static func sound(_ id: String, _ k: Alert.Kind, _ a: Times.Adhan) -> UNNotificationSound { fileName(id, k, a).map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default }
    static func full(_ id: String, _ k: Alert.Kind, _ a: Times.Adhan) -> String? { let n = name(id, k, a) + "_full"; return url(n, "m4a") != nil ? n : nil }
}
