import Foundation
import UserNotifications

/// All sounds that an alert can have. The system plays them, and only up to thirty seconds each: longer ones have a second file, which the app plays when the alert is tapped.
/// To add one: put its file into ios/Sounds and a line into all.
enum Sounds {
    enum Group: Int { case tones, voice, adhan, iqama, own
        /// The order on the page: the iPhone's own sound comes first, as it rings before anyone chooses.
        static let order: [Group] = [.own, .tones, .voice, .adhan, .iqama]
        var name: String { ["نغمات بسيطة", "صوت يقول اسم الصلاة", "أصوات الأذان", "أصوات الإقامة", "من جهازك"][rawValue] }
    }
    /// The old ones show only to those who chose them.
    struct Sound: Identifiable { let id: String, group: Group, name: String; var old = false }
    static let first = "tone_simple", say = "say", system = "system", file = "file", one = "adhan_makkah_one"
    static let all = [
        Sound(id: "tone_simple", group: .tones, name: "بسيطة"), Sound(id: "tone_suhail", group: .tones, name: "سهيل"), Sound(id: "tone_thurayya", group: .tones, name: "الثريا"), Sound(id: "tone_jady", group: .tones, name: "الجدي"), Sound(id: "tone_simak", group: .tones, name: "السماك"), Sound(id: "tone_zuhra", group: .tones, name: "الزهرة"), Sound(id: "tone_farqad", group: .tones, name: "الفرقد"), Sound(id: "tone_nasr", group: .tones, name: "النسر"), Sound(id: "tone_mirzam", group: .tones, name: "المرزم"), Sound(id: "tone_ring", group: .tones, name: "قطرة"), Sound(id: "tone_long", group: .tones, name: "طويلة"),
        Sound(id: "tone_tap", group: .tones, name: "نقرة", old: true), Sound(id: "tone_calm", group: .tones, name: "هادئة", old: true), Sound(id: "tone_twice", group: .tones, name: "نقرتين", old: true),
        Sound(id: say, group: .voice, name: "صوت رجل"), Sound(id: "say2", group: .voice, name: "صوت رجل ثاني"), Sound(id: "say3", group: .voice, name: "صوت امرأة"),
        Sound(id: "adhan_makkah", group: .adhan, name: "الحرم المكي"), Sound(id: "adhan_makkah_one", group: .adhan, name: "مكة، تكبيرة وحدة"), Sound(id: "adhan_makkah_short", group: .adhan, name: "مكة، تكبيرتين"),
        Sound(id: "adhan_madinah", group: .adhan, name: "الحرم النبوي"), Sound(id: "adhan_madinah_one", group: .adhan, name: "المدينة، تكبيرة وحدة"), Sound(id: "adhan_madinah_short", group: .adhan, name: "المدينة، تكبيرتين"),
        Sound(id: "iqama_makkah", group: .iqama, name: "إقامة الحرم المكي"), Sound(id: "iqama_makkah_short", group: .iqama, name: "الإقامة، بدايتها بس"),
        Sound(id: system, group: .own, name: "نغمة الآيفون الأساسية"), Sound(id: file, group: .own, name: "ملف صوت")]

    static func find(_ id: String) -> Sound { all.first { $0.id == id } ?? all[0] }
    /// The sounds of a group that suit this alert: an adhan only at the adhan, an iqama only at the iqama.
    static func of(_ g: Group, _ k: Alert.Kind, now: String = "") -> [Sound] { g == .adhan && k != .adhan || g == .iqama && k != .iqama ? [] : all.filter { $0.group == g && (!$0.old || $0.id == now) && (g != .voice || url(said($0.id, k, 1)) != nil) } }
    private static func said(_ id: String, _ k: Alert.Kind, _ n: Int) -> String { id + "_" + ["ar", "en", "ur", "ur", "en"][Words.lang.rawValue] + "_" + ["before", "adhan", "iqama", "near"][k.rawValue] + "_\(n)" }

    /// The name of the file for this prayer, without its ending.
    static func name(_ id: String, _ k: Alert.Kind, _ a: Times.Adhan) -> String {
        if find(id).group == .adhan && a.index == 0 { return id + "_fajr" }   // with "prayer is better than sleep"
if find(id).group == .voice { let n = a.friday ? 5 : a.index, own = said(id, k, n); return url(own) != nil ? own : said(say, k, n) }   // not every voice speaks every language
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
