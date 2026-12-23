import Foundation

/// One alert: before or at the adhan, before or at the iqama, at the minutes that the person set.
struct Alert {
    enum Kind: Int, CaseIterable { case before, adhan, iqama, near   // these numbers are what is saved
        static let order: [Kind] = [.before, .adhan, .near, .iqama]
        var name: String { ["قبل الأذان", "الأذان", "الإقامة", "قبل الإقامة"][rawValue] }
        var title: String { ["تنبيه قبل الأذان", "تنبيه الأذان", "تنبيه الإقامة", "تنبيه قبل الإقامة"][rawValue] }
    }
    let kind: Kind, adhan: Times.Adhan, minutes: Int, iqama: Int
    var at: Date { adhan.at.addingTimeInterval(Double(minutes) * 60) }
    var id: String { "\(kind.rawValue)-\(adhan.day)-\(adhan.index)" }

    init(_ s: Store, _ k: Kind, _ a: Times.Adhan) { kind = k; adhan = a; minutes = s.at(k, a.index); iqama = s.gap(.iqama, a.index) }

    var title: String {
        let n = adhan.name
        return kind == .iqama ? Words.t("حان وقت إقامة %s", n) : kind == .near ? Words.t("اقترب وقت إقامة %s", n) : minutes < 0 ? Words.t("اقترب وقت صلاة %s", n) : Words.t("حان وقت صلاة %s", n)
    }
    /// When exactly, in a few words.
    func about(_ t: Times) -> String {
        kind == .near ? Words.t("باقي %s على الإقامة", Words.count(iqama - minutes)) : minutes < 0 ? Words.t("باقي %s على الأذان", Words.count(-minutes)) : minutes > 0 ? Words.t("مضى %s على الأذان", Words.count(minutes)) : Words.t("الأذان %s", t.clock(adhan.at, half: true))
    }

    /// An iPhone keeps only 64 alerts of an app at a time. So the coming days get all kinds, and the days after them only the most important one.
    static let room = 62
    static func plan(_ s: Store, _ t: Times, _ now: Date, less: Int = 0) -> [Alert] {
        let kinds = Kind.order.filter(s.runs); guard s.placed, let chief = kinds.contains(.adhan) ? .adhan : kinds.first else { return [] }
        let today = t.day(of: now)
        var l: [(Alert, Double)] = []
        for d in -1...21 { for a in t.of(today + d) { for k in kinds where s.on(k, a.index) {
            let x = Alert(s, k, a), left = x.at.timeIntervalSince(now)
            if left > 2 { l.append((x, k == chief ? left : left * 3)) }
        } } }
        return l.sorted { $0.1 < $1.1 }.prefix(room - less).map(\.0).sorted { $0.at < $1.at }
    }
}
