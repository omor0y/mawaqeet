import CoreLocation
import SwiftUI

/// Where the Kaaba is from here, where the sun is, and how sure that is. Degrees from true north, clockwise.
enum Qibla {
    static let lat = 21.422487, lng = 39.826206
    private static func sin(_ a: Double) -> Double { Foundation.sin(a * .pi / 180) }
    private static func cos(_ a: Double) -> Double { Foundation.cos(a * .pi / 180) }
    static func turn(_ a: Double) -> Double { let x = a.truncatingRemainder(dividingBy: 360); return x < 0 ? x + 360 : x }
    /// From -180 to 180: how far to turn from a to b, to the right above zero.
    static func apart(_ a: Double, _ b: Double) -> Double { let d = turn(b - a); return d > 180 ? d - 360 : d }

    /// On the earth as it is, not on a ball (WGS 84).
    private static func point(_ lat: Double, _ lng: Double) -> (Double, Double, Double) {
        let e = 0.00669437999014, n = 6378137 / sqrt(1 - e * sin(lat) * sin(lat)); return (n * cos(lat) * cos(lng), n * cos(lat) * sin(lng), n * (1 - e) * sin(lat))
    }
    /// The direction in which the straight line to the Kaaba leaves.
    static func from(_ la: Double, _ lo: Double) -> Double {
        let k = point(lat, lng), p = point(la, lo), x = k.0 - p.0, y = k.1 - p.1, z = k.2 - p.2
        let east = -sin(lo) * x + cos(lo) * y, flat = cos(lo) * x + sin(lo) * y, north = -sin(la) * flat + cos(la) * z
        return turn(atan2(east, north) * 180 / .pi)
    }
    static func far(_ la: Double, _ lo: Double) -> Double { Store.far(la, lo, lat, lng) }
    /// By how many degrees the direction may be wrong when the place is known only to within so many km.
    static func doubt(_ la: Double, _ lo: Double, _ km: Double) -> Double { asin(min(1, km / max(0.001, far(la, lo)))) * 180 / .pi }

    /// How far the needle of a compass stands from true north in and around Arabia: the World Magnetic Model of 2025, to a quarter of a degree until 2030. Elsewhere the phone itself must say it.
    static func needle(_ la: Double, _ lo: Double) -> Double? {
        guard la >= 12, la <= 33, lo >= 34, lo <= 60 else { return nil }
        let a = la - 23, b = lo - 46, straight = 2.90953 + 0.14801 * a - 0.10916 * b, bent = 0.00139 * a * a + 0.00427 * a * b + 0.00004 * b * b
        return straight + bent
    }
    /// The sun's direction and its height over the horizon.
    static func sun(_ la: Double, _ lo: Double, _ at: Date) -> (way: Double, high: Double) {
        let d = at.timeIntervalSince1970 / 86400 - 10957.5, g = 357.529 + 0.98560028 * d, q = 280.459 + 0.98564736 * d, l = q + 1.915 * sin(g) + 0.02 * sin(2 * g), e = 23.439 - 0.00000036 * d
        let right = atan2(cos(e) * sin(l), cos(l)) * 180 / .pi, up = asin(sin(e) * sin(l)) * 180 / .pi, h = 280.46061837 + 360.98564736629 * d + lo - right
        let high = asin(sin(la) * sin(up) + cos(la) * cos(up) * cos(h)) * 180 / .pi, east = -cos(up) * sin(h), north = sin(up) * cos(la) - cos(up) * sin(la) * cos(h)
        return (turn(atan2(east, north) * 180 / .pi), high)
    }
}

/// The phone's compass and place, only while the page is open. True north comes from the phone itself, which needs its place for that.
@MainActor final class Compass: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State { case good, weak, none, placeless }
    struct Spot: Equatable { let lat: Double, lng: Double, km: Double }
    @Published var state = State.good
    /// It grows past 360, so that the dial never turns the long way round.
    @Published var heading: Double?
    @Published var spot: Spot?
    @Published var bySun = false
    /// By how much the sun was used to turn the compass. It lasts as long as the page is open, and can be taken back.
    @Published private(set) var turned = 0.0
    @Published var refused = false
    /// The place that the qibla is worked out for. With it the compass stands on true north even while the phone may not say where it is.
    var home: (lat: Double, lng: Double)?
    private var offset = 0.0
    private let m = CLLocationManager()

    var may: Bool { m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways }
    func start() {
        if Demo.on { heading = Demo.heading; return }
        m.delegate = self; m.desiredAccuracy = kCLLocationAccuracyBest; m.headingFilter = 0.5
        if CLLocationManager.headingAvailable() { m.startUpdatingHeading() } else { state = .none }
        if may { m.startUpdatingLocation() }
    }
    func stop() { m.stopUpdatingHeading(); m.stopUpdatingLocation() }
    func ask() {
        switch m.authorizationStatus {
        case .notDetermined: m.requestWhenInUseAuthorization()
        case .denied, .restricted: refused = true
        default: if m.accuracyAuthorization == .reducedAccuracy { m.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "Qibla") { _ in Task { @MainActor in self.m.startUpdatingLocation() } } } else { m.startUpdatingLocation() }
        }
    }
    func take(_ now: Double, _ s: State) { let to = Qibla.turn(now + offset); heading = (heading ?? to) + Qibla.apart(Qibla.turn(heading ?? to), to); if state != s { state = s } }
    /// The phone's head points at the sun now: from here on that is what counts.
    func sun(_ la: Double, _ lo: Double) { guard let h = heading else { return }; let d = off(la, lo); offset = Qibla.turn(offset + d); heading = h + d; bySun = true; turned = Qibla.apart(0, offset) }
    /// How far the compass and the sun are apart, if the phone's head points at the sun now.
    func off(_ la: Double, _ lo: Double) -> Double { Qibla.apart(Qibla.turn(heading ?? 0), Qibla.sun(la, lo, Demo.now).way) }
    /// Back to the phone's own compass.
    func back() { if let h = heading { heading = h - turned }; offset = 0; turned = 0; bySun = false }
    var known: Bool { heading != nil && (state != .none || bySun) }
    var sure: Bool { known && (bySun || state == .good) }

    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ m: CLLocationManager) -> Bool { true }
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { Task { @MainActor in if self.may { self.refused = false; self.m.startUpdatingLocation() } } }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateHeading h: CLHeading) {
        let real = h.trueHeading, plain = h.magneticHeading, off = h.headingAccuracy
        Task { @MainActor in
            let o = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.interfaceOrientation ?? .portrait
            self.m.headingOrientation = o == .landscapeLeft ? .landscapeRight : o == .landscapeRight ? .landscapeLeft : o == .portraitUpsideDown ? .portraitUpsideDown : .portrait
            let turn = real < 0 ? self.home.flatMap { Qibla.needle($0.lat, $0.lng) } : nil
            self.take(real >= 0 ? real : plain + (turn ?? 0), real < 0 && turn == nil ? .placeless : off < 0 || off > 25 ? .weak : .good)
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        guard let x = l.last, x.horizontalAccuracy >= 0 else { return }; let s = Spot(lat: x.coordinate.latitude, lng: x.coordinate.longitude, km: max(0.01, x.horizontalAccuracy / 1000))
        Task { @MainActor in if self.spot == nil || s.km < self.spot!.km || Store.far(s.lat, s.lng, self.spot!.lat, self.spot!.lng) > 0.2 { self.spot = s } }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
}

/// A knock in the hand once the phone points at the qibla. It comes again only after the phone was turned away, not with every tremble at the edge.
@MainActor final class Knock {
    private(set) var on = false
    private let done = UINotificationFeedbackGenerator(), hard = UIImpactFeedbackGenerator(style: .heavy); private var warm = Date.distantPast
    /// How far off it is, in degrees. True at the moment of arriving.
    @discardableResult func at(_ off: Double) -> Bool {
        if on { if off > 5 { on = false }; return false }
        if off < 25, Date().timeIntervalSince(warm) > 1 { warm = Date(); done.prepare(); hard.prepare() }
        guard off < 3 else { return false }
        on = true; hard.impactOccurred(intensity: 1); done.notificationOccurred(.success); return true
    }
}

/// The Kaaba and the sun stand on the dial where they really are, and it turns with the phone.
struct Dial: View {
    let skin: Skin, heading: Double, kaaba: Double, sun: (way: Double, high: Double), sure: Bool, there: Bool
    private var marks: some View {
        Canvas { c, s in
            let r = s.width / 2
            for i in 0..<72 {
                let big = i % 18 == 0, a = Double(i) * 5 * .pi / 180, x = CGFloat(Foundation.sin(a)), y = CGFloat(-Foundation.cos(a)); var p = Path()
                p.move(to: CGPoint(x: r + x * (r - 9), y: r + y * (r - 9))); p.addLine(to: CGPoint(x: r + x * (r - (big ? 20 : 15)), y: r + y * (r - (big ? 20 : 15))))
                c.stroke(p, with: .color(skin.ink.color.opacity(big ? 1 : i % 6 == 0 ? 0.5 : 0.22)), style: StrokeStyle(lineWidth: big ? 2.6 : 1.5, lineCap: .round))
            }
        }
    }
    private func at<V: View>(_ way: Double, _ r: CGFloat, _ v: V) -> some View { v.rotationEffect(.degrees(heading)).offset(x: r * CGFloat(Foundation.sin(way * .pi / 180)), y: -r * CGFloat(Foundation.cos(way * .pi / 180))) }
    private var house: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 11, style: .continuous).fill(sure ? skin.accent.color : skin.ink.color.opacity(0.28)).frame(width: 48, height: 48)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.08, green: 0.086, blue: 0.1)); Rectangle().fill(Color(red: 0.906, green: 0.765, blue: 0.416)).frame(width: 38, height: 4.5).offset(y: 9); Rectangle().fill(Color(red: 0.906, green: 0.765, blue: 0.416)).frame(width: 7, height: 17).offset(x: 23, y: 21)
            }.frame(width: 38, height: 38).offset(y: 5)
        }
    }
    var body: some View {
        let size = CGFloat(290), r = size / 2, names = Words.rtl ? ["ش", "ق", "ج", "غ"] : ["N", "E", "S", "W"]
        VStack(spacing: 6) {
            Image(systemName: "arrowtriangle.down.fill").font(.system(size: 17)).foregroundColor(there ? skin.accent.color : skin.ink.color)
            ZStack {
                Circle().fill(skin.ink.color.opacity(0.07)); marks
                ForEach(0..<4, id: \.self) { i in at(Double(i) * 90, r - 36, Text(verbatim: names[i]).font(.system(size: 15, weight: .bold)).foregroundColor(i == 0 ? skin.accent.color : skin.soft.color)) }
                if sun.high > 0 { at(sun.way, r - 36, Image(systemName: "sun.max.fill").font(.system(size: 26)).foregroundColor(skin.day ? Color(red: 0.80, green: 0.50, blue: 0.05) : Color(red: 0.969, green: 0.776, blue: 0.447))) }
                Capsule().fill(sure ? skin.accent.color : skin.ink.color.opacity(0.28)).frame(width: 6, height: r - 50).offset(y: -(r - 98) / 2).rotationEffect(.degrees(kaaba))
                at(kaaba, r - 54, house)
                Circle().fill(sure ? skin.accent.color : skin.soft.color).frame(width: 12, height: 12)
            }.frame(width: size, height: size).rotationEffect(.degrees(-heading)).animation(.linear(duration: 0.12), value: heading)
        }.environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
    }
}
struct QiblaPage: View {
    @ObservedObject var m: Model; let skin: Skin
    @StateObject private var c = Compass()
    @State private var knock = Knock()
    /// The sun and the compass are so far apart that the person is asked first.
    @State private var doubt: Double?
    private struct Base { let lat: Double, lng: Double, km: Double, own: Bool }
    private var base: Base? {
        if let s = c.spot { return Base(lat: s.lat, lng: s.lng, km: s.km, own: true) }
        guard m.store.placed else { return nil }; let o = m.store.spot; return Base(lat: o.lat, lng: o.lng, km: m.store.city == Store.here ? 2 : 25, own: false)
    }
    private func place(_ title: String, _ about: String, _ button: Bool = true) -> some View {
        Card(skin: skin, title: title, about: about) { if button { Chip(skin: skin, text: Words.t("استخدم موقعي الحالي"), on: true) { c.ask() } }; if c.refused { Text(verbatim: Words.t("القبلة تحتاج إذن الموقع من إعدادات التطبيق")).font(.footnote).foregroundColor(skin.soft.color); Chip(skin: skin, text: Words.t("افتح الإعدادات")) { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) } } }
    }
    private func big(_ d: Double, _ there: Bool) -> String { !c.known ? Words.t(c.state == .none ? "اضبطها بالشمس" : "حرّك الجوال شوي") : there ? Words.t("هذي القبلة") : abs(d) < 3 ? Words.t("هنا تقريباً") : Words.t(d > 0 ? "لف يمين %s" : "لف يسار %s", "\u{200E}\(Int(abs(d).rounded()))°") }
    private var small: String {
        if c.bySun { return "مضبوطة بالشمس. خل الجوال مسطّح." }
        switch c.state {
        case .none: return "جهازك ما فيه بوصلة. الشمس تكفي: شوف الطريقة تحت."
        case .placeless: return "شغّل الموقع عشان البوصلة تصير على الشمال الصحيح."
        case .weak: return "البوصلة مو مضبوطة الحين. حرّك الجوال على شكل 8، وبعّده عن المعدن والمغناطيس."
        case .good: return "خل الجوال مسطّح، وبعيد عن المعدن والمغناطيس."
        }
    }
    @ViewBuilder private func sunny(_ b: Base, _ kaaba: Double, _ sun: (way: Double, high: Double)) -> some View {
        let fit = sun.high > 4 && sun.high < 72, off = Qibla.apart(kaaba, sun.way)
        Card(skin: skin, title: "تأكد بالشمس") {
            Text(verbatim: fit ? Words.t(off > 0 ? "الحين الشمس على يمين القبلة بـ %s." : "الحين الشمس على يسار القبلة بـ %s.", "\u{200E}\(Int(abs(off).rounded()))°") + " " + Words.t("إذا علامة الشمس في الدائرة باتجاه الشمس الحقيقية، فالبوصلة صحيحة. وإذا لا: وجّه راس الجوال للشمس، عكس ظلك، واضغط الزر. لا تطالع الشمس بعينك.")
                 : Words.t(sun.high <= 0 ? "الشمس غايبة الحين. جرّبها في النهار." : sun.high < 10 ? "الشمس قريبة من الأفق الحين. جرّبها في النهار." : "الشمس فوق راسك الحين. جرّبها بعد العصر أو الصباح.")).font(.subheadline).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
            if let d = doubt, fit {
                Text(verbatim: Words.t("الفرق بين البوصلة والشمس %s، وهذا كبير. متأكد إن راس الجوال للشمس؟", "\u{200E}\(Int(abs(d).rounded()))°")).font(.subheadline.weight(.semibold)).foregroundColor(skin.ink.color).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) { Chip(skin: skin, text: Words.t("إيه، صحّحها"), on: true) { fix(b) }; Chip(skin: skin, text: Words.t("لا")) { doubt = nil } }.fixedSize(horizontal: false, vertical: true)
            } else if fit && c.heading != nil { Chip(skin: skin, text: Words.t("راس الجوال باتجاه الشمس")) { let d = c.off(b.lat, b.lng); if abs(d) > 20 { doubt = d } else { fix(b) } } }
        }
    }
    private func fix(_ b: Base) { doubt = nil; c.sun(b.lat, b.lng); UINotificationFeedbackGenerator().notificationOccurred(.success) }
    @ViewBuilder private func compass(_ b: Base) -> some View {
        let kaaba = Qibla.from(b.lat, b.lng), d = Qibla.apart(Qibla.turn(c.heading ?? 0), kaaba), there = c.sure && abs(d) < 3, sun = Qibla.sun(b.lat, b.lng, Demo.now)
        VStack(spacing: 12) {
            Dial(skin: skin, heading: c.heading ?? 0, kaaba: kaaba, sun: sun, sure: c.sure, there: there)
            Text(verbatim: big(d, there)).font(.title.bold()).foregroundColor(there ? skin.accent.color : skin.ink.color); Text(verbatim: Words.t(small)).font(.subheadline).foregroundColor(skin.soft.color).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if c.bySun {
                Text(verbatim: Words.t("لفّينا البوصلة %s عشان تطابق الشمس. إذا ما كان راس الجوال للشمس فعلاً، ألغه.", "\u{200E}\(Int(abs(c.turned).rounded()))°")).font(.footnote).foregroundColor(skin.soft.color).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Chip(skin: skin, text: Words.t("ألغ تصحيح الشمس")) { withAnimation(.easeOut(duration: 0.25)) { c.back() } }
            }
            if c.state == .placeless && !c.bySun { Chip(skin: skin, text: Words.t("استخدم موقعي الحالي"), on: true) { c.ask() } }
        }.padding(18).frame(maxWidth: .infinity).pane(skin).onChange(of: c.heading) { h in knock.at(h != nil && c.known ? abs(Qibla.apart(Qibla.turn(h ?? 0), kaaba)) : 180) }
        sunny(b, kaaba, sun)
        Card(skin: skin) { HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(verbatim: b.own ? Words.t("محسوبة من موقعك بالضبط") : m.store.city == Store.here ? Words.t("محسوبة من موقعك") : Words.t("محسوبة من وسط %s", m.store.place)).font(.headline).foregroundColor(skin.ink.color)
                Text(verbatim: Words.t("القبلة على %s درجة من الشمال، والمسافة %s كم", [String(format: "%.1f", kaaba), "\(Int(Qibla.far(b.lat, b.lng).rounded()))"])).font(.footnote).foregroundColor(skin.soft.color).fixedSize(horizontal: false, vertical: true)
            }; Spacer(minLength: 0); if !b.own { Chip(skin: skin, text: Words.t("موقعي"), wide: false) { c.ask() } }
        } }
    }
    var body: some View {
        Page(skin: skin, title: Words.t("القبلة"), back: { m.qibla = false }) {
            if let b = base {
                if Qibla.doubt(b.lat, b.lng, b.km) <= 3 { compass(b) }   // near the Kaaba a few streets change the direction
                else if b.own && Qibla.far(b.lat, b.lng) < 0.4 { place("أنت عند الكعبة", "استقبلها مباشرة.", false) }
                else { place("نحتاج موقعك بالضبط", b.own ? "الموقع اللي وصلنا تقريبي، وأنت قريب من مكة. فعّل «الموقع الدقيق» للتطبيق وجرّب مرة ثانية." : "أنت قريب من مكة، وكم شارع يغيّر اتجاه القبلة. موقعك يبقى في جوالك.") }
            } else { place("حدد موقعك", "عشان نعرف اتجاه القبلة من مكانك. موقعك يبقى في جوالك.") }
        }.onAppear { c.home = base.map { ($0.lat, $0.lng) }; c.start() }.onDisappear { c.stop() }
    }
}
