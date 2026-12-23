import AppIntents
import SwiftUI
import WidgetKit
#if canImport(AlarmKit)
import ActivityKit
import AlarmKit
#endif

struct Entry: TimelineEntry { let date: Date; var city: Int?, color: Int?, sample = false }

/// A picture for now, for each adhan to come and for each new day, and for the sun on its arc one every twenty minutes. The numbers run by themselves.
func entries(_ city: Int?, _ color: Int?, sun: Bool, _ now: Date = Date()) -> [Entry] {
    let t = Store.shared.times(city: city), end = now.addingTimeInterval(sun ? 14 * 3600 : 40 * 3600), today = t.day(of: now)
    var d: [Date] = sun ? stride(from: 0.0, to: 14 * 3600, by: 1200).map { now.addingTimeInterval($0) } : [now]
    for i in 0...2 { for a in t.of(today + i) { d.append(a.at.addingTimeInterval(1)) } }
    let zone = Double(t.zone.secondsFromGMT(for: now)); for i in 1...2 { d.append(Date(timeIntervalSince1970: Double(today + i) * 86400 - zone + 1)) }
    d = d.filter { $0 >= now && $0 < end }
    return d.sorted().map { Entry(date: $0, city: city, color: color) }
}
func face(_ e: Entry, flat: Bool, light: Bool) -> Face {
    let s = Store.shared, city = e.city ?? (e.sample && !s.placed ? 1 : nil), c = e.color.map { Skin.swatches[$0] }
    Words.lang = s.lang; let t = s.times(city: city)
    return Face(t: t, n: t.now(e.date), skin: Skin(style: s.style, hue: c?.hue ?? s.hue, k: c?.k ?? s.strength, black: s.black, ornament: s.ornament, day: s.day(light)), place: s.name(city ?? s.city), flat: flat)
}

struct Plain: TimelineProvider {
    let sun: Bool
    func placeholder(in c: Context) -> Entry { Entry(date: Date(), sample: true) }
    func getSnapshot(in c: Context, completion: @escaping (Entry) -> Void) { Bridge.take(.shared); completion(Entry(date: Date(), sample: c.isPreview)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entry>) -> Void) { Bridge.take(.shared); completion(Timeline(entries: entries(nil, nil, sun: sun), policy: .atEnd)) }
}

// THE WIDGET'S OWN CHOICES, for iOS 17 and later: hold the widget, then "Edit Widget"
@available(iOS 17.0, *)
struct CityChoice: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "City"
    static var defaultQuery = CityQuery()
    let id: Int
    var displayRepresentation: DisplayRepresentation { _ = Store.shared; return DisplayRepresentation(title: "\(id < 0 ? Words.t("مثل التطبيق") : Store.shared.name(id))") }
    struct CityQuery: EntityQuery {
        func entities(for ids: [Int]) async throws -> [CityChoice] { ids.map(CityChoice.init) }
        func suggestedEntities() async throws -> [CityChoice] { (-1..<Store.cities.count).map(CityChoice.init) }
        func defaultResult() async -> CityChoice? { CityChoice(id: -1) }
    }
}
@available(iOS 17.0, *)
struct ColorChoice: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Color"
    static var defaultQuery = ColorQuery()
    let id: Int
    var displayRepresentation: DisplayRepresentation { _ = Store.shared; return DisplayRepresentation(title: "\(Words.t(id < 0 ? "مثل التطبيق" : Skin.swatches[id].name))") }
    struct ColorQuery: EntityQuery {
        func entities(for ids: [Int]) async throws -> [ColorChoice] { ids.map(ColorChoice.init) }
        func suggestedEntities() async throws -> [ColorChoice] { (-1..<Skin.swatches.count).map(ColorChoice.init) }
        func defaultResult() async -> ColorChoice? { ColorChoice(id: -1) }
    }
}
@available(iOS 17.0, *)
struct Choices: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Prayer Times"
    @Parameter(title: "City") var city: CityChoice?
    @Parameter(title: "Color") var color: ColorChoice?
}
@available(iOS 17.0, *)
struct Chosen: AppIntentTimelineProvider {
    let sun: Bool
    private func own(_ c: Choices) -> (Int?, Int?) { (c.city.flatMap { Store.cities.indices.contains($0.id) ? $0.id : nil }, c.color.flatMap { Skin.swatches.indices.contains($0.id) ? $0.id : nil }) }
    func placeholder(in c: Context) -> Entry { Entry(date: Date(), sample: true) }
    func snapshot(for c: Choices, in x: Context) async -> Entry { Bridge.take(.shared); let o = own(c); return Entry(date: Date(), city: o.0, color: o.1, sample: x.isPreview) }
    func timeline(for c: Choices, in x: Context) async -> Timeline<Entry> { Bridge.take(.shared); let o = own(c); return Timeline(entries: entries(o.0, o.1, sun: sun), policy: .atEnd) }
}

struct FaceView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.colorScheme) private var scheme
    let kind: String, e: Entry
    var body: some View {
        let f = face(e, flat: mode != .fullColor, light: scheme == .light)
        Group { if e.city == nil && !e.sample && !Store.shared.placed { Placeless(family: family, skin: f.skin) } else { switch kind {
            case "arc": ArcFace(f: f, family: family)
            case "flower": Flower(f: f)
            case "date": DateFace(f: f, family: family)
            case "lock": Lock(f: f, family: family)
            case "lock3": LockThree(f: f)
            case "lockdate": LockDate(f: f)
            default: Classic(f: f, family: family)
        } } }.frame(maxWidth: .infinity, maxHeight: .infinity).words().ground(Back(skin: f.skin)).widgetURL(URL(string: "mawaqeet://today"))
    }
}
func make(_ kind: String, _ name: String, _ about: String, _ sizes: [WidgetFamily]) -> some WidgetConfiguration {
    _ = Store.shared
    if #available(iOSApplicationExtension 17.0, *) {
        return AppIntentConfiguration(kind: kind, intent: Choices.self, provider: Chosen(sun: kind == "arc")) { FaceView(kind: kind, e: $0) }.configurationDisplayName(Words.t(name)).description(Words.t(about)).supportedFamilies(sizes).contentMarginsDisabled()
    } else {
        return StaticConfiguration(kind: kind, provider: Plain(sun: kind == "arc")) { FaceView(kind: kind, e: $0) }.configurationDisplayName(Words.t(name)).description(Words.t(about)).supportedFamilies(sizes).contentMarginsDisabled()
    }
}

struct ClassicWidget: Widget { var body: some WidgetConfiguration { make("classic", "كلاسيك", "العدادات والصلوات الخمس", [.systemSmall, .systemMedium, .systemLarge]) } }
struct ArcWidget: Widget { var body: some WidgetConfiguration { make("arc", "قوس اليوم", "الشمس على طريق اليوم", [.systemSmall, .systemMedium, .systemLarge]) } }
struct DateWidget: Widget { var body: some WidgetConfiguration { make("date", "التاريخ", "الهجري والميلادي مع الصلاة الجاية", [.systemSmall, .systemMedium]) } }
struct FlowerWidget: Widget { var body: some WidgetConfiguration { make("flower", "زهرة", "شكل متموج وسطه العداد", [.systemSmall]) } }
struct LockWidget: Widget { var body: some WidgetConfiguration { make("lock", "شاشة القفل", "الصلاة الجاية وكم باقي عليها", [.accessoryRectangular, .accessoryCircular, .accessoryInline]) } }

struct LockThreeWidget: Widget { var body: some WidgetConfiguration { make("lock3", "ثلاث صلوات", "اللي راحت والجاية واللي بعدها", [.accessoryRectangular]) } }
struct LockDateWidget: Widget { var body: some WidgetConfiguration { make("lockdate", "التاريخ والصلاة", "الهجري مع الصلاة الجاية", [.accessoryRectangular]) } }

// TASBIH: the whole widget counts, and the small button in the corner starts again
@available(iOS 17.0, *) struct Count: AppIntent {
    static var title: LocalizedStringResource = "Count"
    static var isDiscoverable = false
    func perform() async throws -> some IntentResult { let s = Store.shared; s.count += 1; s.armed = .distantPast; return .result() }
}
@available(iOS 17.0, *) struct Zero: AppIntent {
    static var title: LocalizedStringResource = "Reset"
    static var isDiscoverable = false
    func perform() async throws -> some IntentResult { let s = Store.shared, now = Date(); if s.sure(now) { s.count = 0; s.armed = .distantPast } else if s.count > 0 { s.armed = now }; return .result() }
}
struct Beads: TimelineEntry { let date: Date, count: Int, sure: Bool }
@available(iOS 17.0, *) struct BeadsProvider: TimelineProvider {
    private var now: Beads { let s = Store.shared; Bridge.take(s); return Beads(date: Date(), count: s.count, sure: s.sure(Date())) }
    func placeholder(in c: Context) -> Beads { Beads(date: Date(), count: 33, sure: false) }
    func getSnapshot(in c: Context, completion: @escaping (Beads) -> Void) { completion(c.isPreview ? placeholder(in: c) : now) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Beads>) -> Void) {
        let n = now; completion(Timeline(entries: n.sure ? [n, Beads(date: Store.shared.armed.addingTimeInterval(Store.sure), count: n.count, sure: false)] : [n], policy: .never))
    }
}
@available(iOS 17.0, *) struct BeadsView: View {
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.colorScheme) private var scheme
    let e: Beads
    var body: some View {
        let s = Store.shared, skin = Skin(s, light: scheme == .light), flat = mode != .fullColor
        let _ = (Words.lang = s.lang)
        ZStack(alignment: .bottomTrailing) {
            Button(intent: Count()) { Tally(count: e.count, sure: e.sure, skin: skin, flat: flat).contentShape(Rectangle()) }.buttonStyle(.plain)
            Button(intent: Zero()) { ZeroButton(sure: e.sure, skin: skin, flat: flat) }.buttonStyle(.plain).accessibilityLabel(Words.t(e.sure ? "اضغط مرة ثانية" : "تصفير العدد"))
        }.words().ground(Back(skin: skin))
    }
}
@available(iOS 17.0, *) struct TasbihWidget: Widget {
    var body: some WidgetConfiguration { _ = Store.shared; return StaticConfiguration(kind: "tasbih", provider: BeadsProvider()) { BeadsView(e: $0) }.configurationDisplayName(Words.t("التسبيح")).description(Words.t("اضغط عليه يزيد واحد، والزر الصغير يصفّر بضغطتين")).supportedFamilies([.systemSmall, .systemMedium]).contentMarginsDisabled() }
}

// THE RINGING ADHAN on the Lock Screen and in the island
#if canImport(AlarmKit)
@available(iOS 26.0, *) struct RingingWidget: Widget {
    private func words(_ c: ActivityViewContext<AlarmAttributes<Ringing>>) -> some View { Text(verbatim: c.attributes.metadata?.title ?? "").font(.headline).foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.7) }
    private func stop(_ c: ActivityViewContext<AlarmAttributes<Ringing>>) -> some View {
        Button(intent: Hush(c.state.alarmID)) { Text(verbatim: c.attributes.metadata?.stop ?? "").font(.subheadline.bold()).padding(.horizontal, 6) }.buttonStyle(.borderedProminent).tint(c.attributes.tintColor).foregroundStyle(.black)
    }
    private func moon(_ c: ActivityViewContext<AlarmAttributes<Ringing>>) -> some View { Image(systemName: "moon.stars.fill").foregroundStyle(c.attributes.tintColor) }
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<Ringing>.self) { c in
            HStack(spacing: 12) { moon(c).font(.title2); words(c); Spacer(); stop(c) }.padding(16).activityBackgroundTint(.black.opacity(0.6)).activitySystemActionForegroundColor(.white)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { moon(c).font(.title2).padding(8) }
                DynamicIslandExpandedRegion(.center) { words(c) }
                DynamicIslandExpandedRegion(.trailing) { stop(c) }
            } compactLeading: { moon(c) } compactTrailing: { Image(systemName: "bell.fill").foregroundStyle(c.attributes.tintColor) } minimal: { moon(c) }
        }
    }
}
#endif

@main struct Widgets: WidgetBundle {
    var body: some Widget {
        ClassicWidget(); DateWidget(); ArcWidget(); FlowerWidget(); LockWidget(); LockThreeWidget(); LockDateWidget()
        if #available(iOSApplicationExtension 17.0, *) { TasbihWidget() }
        #if canImport(AlarmKit)
        if #available(iOSApplicationExtension 26.0, *) { RingingWidget() }
        #endif
    }
}
