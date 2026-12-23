import Foundation

/// The adhkar: which suit the hour, and how far the person has come.
enum Adhkar {
    static let morning = 0, evening = 1, after = 2, sleep = 3
    /// The first four go by the hour. Then those of every day, then those for their own time, each by how often they are needed.
    static let first = [after, morning, evening, sleep], daily = 4, other = 14
    struct Item { let text: Int, times: Int, source: String, note: String; var words: String { Adhkar.texts[text] }
        /// Its recording in Voices, if there is one.
        var voice: URL? { let v = Adhkar.voices[text]; return v.isEmpty ? nil : Bundle.main.url(forResource: v, withExtension: "m4a") }
    }

    /// Those of this hour. After each iqamah come those of the prayer; else morning from Fajr, evening from Asr, sleep from Isha.
    static func now(_ s: Store, _ n: Times.Now) -> Int {
        let i = n.prev.index, since = n.now.timeIntervalSince(n.prev.at) / 60 - Double(s.gap(.iqama, i))
        if since >= 5 && since < 45 || i == 1 { return after }
        return i == 0 ? morning : i < 4 || since < 5 ? evening : sleep
    }
    /// What the count belongs to: this prayer, or this day.
    static func stamp(_ list: Int, _ t: Times, _ n: Times.Now) -> Int { list == after ? Int(n.prev.at.timeIntervalSince1970 / 60) : t.day(of: n.now.addingTimeInterval(list == morning ? 0 : -6 * 3600)) }
    /// How many times each has been said. One that was left or begun again without being finished is kept below zero: -1 is none, -2 is one. An old count starts again.
    static func said(_ s: Store, _ list: Int, _ stamp: Int) -> [Int] {
        let l = s.dhikr(list), items = lists[list]; guard l.count == items.count + 1, l[0] == stamp else { return items.map { _ in 0 } }
        return zip(items, l.dropFirst()).map { max(-$0.times, min($0.times, $1)) }
    }
    static func count(_ v: Int) -> Int { v < 0 ? -v - 1 : v }
    /// The next that is not said yet, after this one and then from the start. When all are said: the end of the list.
    static func next(_ list: Int, _ l: [Int], _ from: Int) -> Int { let n = lists[list].count; for i in 1...n { let k = (from + i) % n; if (k < l.count ? l[k] : 0) < lists[list][k].times { return k } }; return n }
    static func done(_ list: Int, _ said: [Int]) -> Int { zip(lists[list], said).filter { $1 >= $0.times }.count }
}

/// The days of fasting and the seasons, by the Umm al-Qura calendar: one quiet reminder on the evening before, and on Friday in the morning.
enum Days {
    static let white = 0, seasons = 1, week = 2, friday = 3
    struct Day { let group: Int, month: Int, day: Int, title: String, text: String, source: String
        var says: String { (text.hasPrefix("كَانَ") ? "" : "قال النبي ﷺ: ") + "«" + text + "» " + source }
    }
    struct Note { let day: Day, at: Date }

    /// What this day is, or nil. A season comes before the white days, and these before Monday and Thursday. No fast is named for a day on which none is kept.
    static func of(_ s: Store, _ d: Int) -> Day? {
        let h = Times.hijri(d), none = h.month == 9 || h.month == 10 && h.day == 1 || h.month == 12 && (10...13).contains(h.day)
        for g in [seasons, white, week] where s.days(g) { for x in all where x.group == g {
            if g == seasons && x.month == h.month && x.day == h.day { return x }
            if g == white && !none && h.day == (h.month == 12 ? 14 : 13) { return x }
            if g == week && !none && Times.weekday(d) == x.day { return x }
        } }
        return nil
    }
    static func evening(_ s: Store, _ t: Times, _ d: Int) -> Note? { of(s, d + 1).map { Note(day: $0, at: t.of(d)[4].at.addingTimeInterval(45 * 60)) } }
    static func morning(_ s: Store, _ t: Times, _ d: Int) -> Note? {
        guard Times.weekday(d) == 5, s.days(friday), let x = all.first(where: { $0.group == friday }) else { return nil }
        return Note(day: x, at: t.of(d)[1].at.addingTimeInterval(-180 * 60))
    }
    /// The first ones after this moment.
    static func next(_ s: Store, _ t: Times, _ now: Date, _ count: Int) -> [Note] {
        guard s.placed else { return [] }; var l: [Note] = []; let d = t.day(of: now)
        for i in 0..<40 where l.count < count { for n in [morning(s, t, d + i), evening(s, t, d + i)] { if let n = n, n.at.timeIntervalSince(now) > 2 { l.append(n) } } }
        return Array(l.prefix(count))
    }
}
