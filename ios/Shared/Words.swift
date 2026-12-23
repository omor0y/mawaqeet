import Foundation

/// All words in the language that the person chose. The Arabic text is the key, so the code reads as the Arabic app does.
enum Words {
    enum Lang: Int, CaseIterable { case ar, en, ur, hi, fil
        var name: String { ["العربية", "English", "اردو", "हिन्दी", "Filipino"][rawValue] }
        var code: String { ["ar", "en", "ur", "hi", "fil"][rawValue] }
    }
    static var lang = Lang.ar
    static var rtl: Bool { lang == .ar || lang == .ur }
    private static let all: [String: [String]] = Dictionary(uniqueKeysWithValues: (Table.rows + more).map { ($0[0], $0) })
    /// The words of the adhkar. Only the app has them, not the widgets: it sets them before the first word is asked for.
    static var more: [[String]] = []

    /// The first of the device's languages that the app speaks, or English.
    static func device(_ preferred: [String] = Locale.preferredLanguages) -> Lang {
        for p in preferred { switch p.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? "" {
            case "ar": return .ar; case "en": return .en; case "ur": return .ur; case "hi": return .hi; case "fil", "tl": return .fil; default: continue } }
        return .en
    }
    static func knows(_ ar: String) -> Bool { all[ar] != nil }
    /// The name of a version ("1.0 Beta 5") keeps its order inside Arabic words.
    static func ltr(_ s: String) -> String { "\u{2066}" + s + "\u{2069}" }
    static func t(_ ar: String) -> String { lang == .ar ? ar : all[ar]?[lang.rawValue] ?? ar }
    /// Fills %s and %d one after the other.
    static func t(_ ar: String, _ with: [String]) -> String { with.reduce(t(ar)) { s, x in guard let r = s.range(of: "%[sd]", options: .regularExpression) else { return s }; return s.replacingCharacters(in: r, with: x) } }
    static func t(_ ar: String, _ with: String) -> String { t(ar).replacingOccurrences(of: "%s", with: with) }
    /// "دقيقة", "دقيقتين", "5 دقائق", "20 دقيقة"; "20 min".
    static func count(_ n: Int) -> String {
        if lang != .ar { return t("%d دقيقة").replacingOccurrences(of: "%d", with: "\(n)") }
        return n == 1 ? "دقيقة" : n == 2 ? "دقيقتين" : "\(n)" + (n >= 3 && n <= 10 ? " دقائق" : " دقيقة")
    }
    static func half(_ morning: Bool) -> String { lang == .ar ? morning ? " ص" : " م" : morning ? " AM" : " PM" }

    private static let hijris = [
        ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"],
        ["Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani", "Jumada al-Ula", "Jumada al-Akhirah", "Rajab", "Shaban", "Ramadan", "Shawwal", "Dhul-Qadah", "Dhul-Hijjah"],
        ["محرم", "صفر", "ربیع الاول", "ربیع الثانی", "جمادی الاول", "جمادی الثانی", "رجب", "شعبان", "رمضان", "شوال", "ذوالقعدہ", "ذوالحجہ"],
        ["मुहर्रम", "सफ़र", "रबीउल अव्वल", "रबीउल आख़िर", "जुमादल ऊला", "जुमादल आख़िरा", "रजब", "शाबान", "रमज़ान", "शव्वाल", "ज़ुल क़ादा", "ज़ुल हिज्जा"],
        ["Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani", "Jumada al-Ula", "Jumada al-Akhirah", "Rajab", "Shaban", "Ramadan", "Shawwal", "Dhul-Qadah", "Dhul-Hijjah"]]
    private static let months = [
        ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"],
        ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"],
        ["جنوری", "فروری", "مارچ", "اپریل", "مئی", "جون", "جولائی", "اگست", "ستمبر", "اکتوبر", "نومبر", "دسمبر"],
        ["जनवरी", "फ़रवरी", "मार्च", "अप्रैल", "मई", "जून", "जुलाई", "अगस्त", "सितंबर", "अक्टूबर", "नवंबर", "दिसंबर"],
        ["Enero", "Pebrero", "Marso", "Abril", "Mayo", "Hunyo", "Hulyo", "Agosto", "Setyembre", "Oktubre", "Nobyembre", "Disyembre"]]
    private static let days = [
        ["الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"],
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"],
        ["پیر", "منگل", "بدھ", "جمعرات", "جمعہ", "ہفتہ", "اتوار"],
        ["सोमवार", "मंगलवार", "बुधवार", "गुरुवार", "शुक्रवार", "शनिवार", "रविवार"],
        ["Lunes", "Martes", "Miyerkules", "Huwebes", "Biyernes", "Sabado", "Linggo"]]
    static func hijri(_ month: Int) -> String { hijris[lang.rawValue][month - 1] }
    static func month(_ month: Int) -> String { months[lang.rawValue][month - 1] }
    static func day(_ day: Int) -> String { days[lang.rawValue][day - 1] }
}
