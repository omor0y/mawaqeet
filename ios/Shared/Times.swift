import Foundation

/// The prayer times of one place by the Umm al-Qura method: Fajr at 18.5 degrees, Isha 90 minutes after Maghrib (120 in Ramadan).
/// The same steps as in the Android app, so both show the same minute. Works with no network.
struct Times {
    static let names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]

    struct Adhan: Equatable {
        let index: Int, day: Int, at: Date
        var friday: Bool { index == 1 && Times.weekday(day) == 5 }
        var name: String { Words.t(friday ? "الجمعة" : Times.names[index]) }
    }

    let lat: Double, lng: Double, shift: [Int], zone: TimeZone

    private static func sin(_ a: Double) -> Double { Foundation.sin(a * .pi / 180) }
    private static func cos(_ a: Double) -> Double { Foundation.cos(a * .pi / 180) }
    private static func round(_ v: Double) -> Double { (v + 0.5).rounded(.down) }

    /// The sun's declination in degrees and the equation of time in hours. d: days since J2000.
    private static func sun(_ d: Double) -> (Double, Double) {
        let g = 357.529 + 0.98560028 * d, q = 280.459 + 0.98564736 * d, l = q + 1.915 * sin(g) + 0.02 * sin(2 * g), e = 23.439 - 0.00000036 * d
        let gap = q / 15 - atan2(cos(e) * sin(l), cos(l)) * 180 / .pi / 15
        return (asin(sin(e) * sin(l)) * 180 / .pi, gap - 24 * round(gap / 24))
    }

    /// In minutes since 1970. kind 0: Fajr, 1: noon, 2: Asr, 3: sunset, 4: sunrise.
    private func minute(_ day: Int, _ kind: Int) -> Double {
        var t = [5.0, 12, 15, 18, 6][kind]
        let base = Double(day) - 10957.5 - lng / 360
        for _ in 0..<3 {
            let s = Times.sun(base + t / 24)
            t = 12 - s.1
            if kind == 1 { continue }
            let depth = kind == 0 ? 18.5 : kind == 2 ? -atan(1 / (1 + tan(abs(lat - s.0) * .pi / 180))) * 180 / .pi : 0.833
            let c = (-Times.sin(depth) - Times.sin(s.0) * Times.sin(lat)) / (Times.cos(s.0) * Times.cos(lat))
            let turn = acos(max(-1, min(1, c))) * 180 / .pi / 15
            t += kind == 0 || kind == 4 ? -turn : turn
        }
        return Times.round((Double(day) * 24 + t - lng / 15) * 60)
    }

    func of(_ day: Int) -> [Adhan] {
        let maghrib = minute(day, 3)
        let raw = [minute(day, 0), minute(day, 1), minute(day, 2), maghrib, maghrib + (Times.hijri(day).month == 9 ? 120 : 90)]
        return (0..<5).map { Adhan(index: $0, day: day, at: Date(timeIntervalSince1970: (raw[$0] + Double(shift[$0])) * 60)) }
    }
    func sunrise(_ day: Int) -> Date { Date(timeIntervalSince1970: minute(day, 4) * 60) }
    func day(of date: Date) -> Int { Int(((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))) / 86400).rounded(.down)) }

    /// What a picture at this moment shows.
    struct Now {
        let now: Date, prev: Adhan, next: Adhan
        let five: [Adhan]   // of the day that the next adhan belongs to: after Isha these are tomorrow's
        let sunrise: Date, midnight: Date, lastThird: Date
        /// How far the way from the last adhan to the next is, 0 to 1.
        var share: Double { max(0, min(1, now.timeIntervalSince(prev.at) / max(1, next.at.timeIntervalSince(prev.at)))) }
    }
    func now(_ now: Date) -> Now {
        let today = day(of: now)
        let near = (-1...1).flatMap { of(today + $0) }
        let k = near.firstIndex { $0.at > now } ?? near.count - 1
        let next = near[k], prev = near[max(0, k - 1)], eve = next.index == 0 ? next.day - 1 : next.day
        let dusk = of(eve)[3].at.timeIntervalSince1970, dawn = of(eve + 1)[0].at.timeIntervalSince1970
        return Now(now: now, prev: prev, next: next, five: of(next.day), sunrise: sunrise(next.day),
                   midnight: Date(timeIntervalSince1970: Times.round((dusk + dawn) / 120) * 60), lastThird: Date(timeIntervalSince1970: Times.round((dawn - (dawn - dusk) / 3) / 60) * 60))
    }

    // DAYS: a day is a number, the days since 1970, as it stands on the wall calendar
    private static let utc = TimeZone(identifier: "UTC")!
    private static func calendar(_ id: Calendar.Identifier) -> Calendar { var c = Calendar(identifier: id); c.timeZone = utc; return c }
    private static let umm = calendar(.islamicUmmAlQura), plain = calendar(.gregorian)
    private static func noon(_ day: Int) -> Date { Date(timeIntervalSince1970: Double(day) * 86400 + 43200) }
    static func hijri(_ day: Int) -> (year: Int, month: Int, day: Int) { let c = umm.dateComponents([.year, .month, .day], from: noon(day)); return (c.year!, c.month!, c.day!) }
    /// 1 is Monday, 7 is Sunday.
    static func weekday(_ day: Int) -> Int { (((day + 3) % 7) + 7) % 7 + 1 }
    static func hijriText(_ day: Int, year: Bool = false) -> String { let h = hijri(day); return Words.day(weekday(day)) + " \(h.day) " + Words.hijri(h.month) + (year ? " \(h.year)" : "") }
    static func gregorianText(_ day: Int) -> String { let c = plain.dateComponents([.year, .month, .day], from: noon(day)); return "\(c.day!) " + Words.month(c.month!) + " \(c.year!)" }

    static var is24: Bool { !(DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "h").contains("a") }
    func clock(_ at: Date, half: Bool = false, is24: Bool = Times.is24) -> String {
        let m = (Int(at.timeIntervalSince1970) + zone.secondsFromGMT(for: at)) / 60, hour = m / 60 % 24, minute = m % 60
        if is24 { return String(format: "%02d:%02d", hour, minute) }
        let turned = half && Words.lang == .ur   // Latin AM and PM among words from right to left
        return (turned ? "\u{2066}" : "") + String(format: "%d:%02d", hour % 12 == 0 ? 12 : hour % 12, minute) + (half ? Words.half(hour < 12) : "") + (turned ? "\u{2069}" : "")
    }
    static func span(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
