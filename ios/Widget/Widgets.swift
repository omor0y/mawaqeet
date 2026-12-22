import AppIntents
import SwiftUI
import WidgetKit

struct Entry: TimelineEntry { let date: Date; var city: Int?; var hue: Double? }

/// A picture for now and for each adhan to come, and for the sun on its arc one every twenty minutes. The numbers run by themselves.
func entries(_ city: Int?, _ hue: Double?, sun: Bool, _ now: Date = Date()) -> [Entry] {
    let t = Store.shared.times(city: city), end = now.addingTimeInterval(sun ? 14 * 3600 : 40 * 3600)
    var d = sun ? stride(from: now, to: end, by: 1200).map { $0 } : [now]
    let today = t.day(of: now); d += (0...2).flatMap { t.of(today + $0) }.map { $0.at.addingTimeInterval(1) }.filter { $0 > now && $0 < end }
    return d.sorted().map { Entry(date: $0, city: city, hue: hue) }
}
func face(_ e: Entry, flat: Bool) -> Face {
    let s = Store.shared; Words.lang = s.lang; let t = s.times(city: e.city)
    return Face(t: t, n: t.now(e.date), skin: Skin(style: s.style, hue: e.hue ?? s.hue), place: Store.name(e.city ?? s.city), flat: flat)
}

struct Plain: TimelineProvider {
    let sun: Bool
    func placeholder(in c: Context) -> Entry { Entry(date: Date()) }
    func getSnapshot(in c: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: Date())) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: entries(nil, nil, sun: sun), policy: .atEnd)) }
}

// THE WIDGET'S OWN CHOICES, for iOS 17 and later: hold the widget, then "Edit Widget"
@available(iOS 17.0, *)
struct CityChoice: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "City"
    static var defaultQuery = CityQuery()
    let id: Int
    var displayRepresentation: DisplayRepresentation { _ = Store.shared; return DisplayRepresentation(title: "\(id < 0 ? Words.t("مثل التطبيق") : Store.name(id))") }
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
    static let names = ["بنفسجي", "وردي", "أزرق", "سماوي", "تركوازي", "أخضر", "ذهبي", "برتقالي", "أحمر", "فضي"]
    var displayRepresentation: DisplayRepresentation { _ = Store.shared; return DisplayRepresentation(title: "\(Words.t(id < 0 ? "مثل التطبيق" : ColorChoice.names[id]))") }
    struct ColorQuery: EntityQuery {
        func entities(for ids: [Int]) async throws -> [ColorChoice] { ids.map(ColorChoice.init) }
        func suggestedEntities() async throws -> [ColorChoice] { (-1..<Skin.hues.count).map(ColorChoice.init) }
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
    private func own(_ c: Choices) -> (Int?, Double?) { (c.city.flatMap { $0.id < 0 ? nil : $0.id }, c.color.flatMap { $0.id < 0 ? nil : Skin.hues[$0.id] }) }
    func placeholder(in c: Context) -> Entry { Entry(date: Date()) }
    func snapshot(for c: Choices, in x: Context) async -> Entry { let o = own(c); return Entry(date: Date(), city: o.0, hue: o.1) }
    func timeline(for c: Choices, in x: Context) async -> Timeline<Entry> { let o = own(c); return Timeline(entries: entries(o.0, o.1, sun: sun), policy: .atEnd) }
}

struct FaceView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let kind: String, e: Entry
    var body: some View {
        let f = face(e, flat: mode != .fullColor)
        Group { switch kind {
            case "arc": ArcFace(f: f, family: family)
            case "flower": Flower(f: f)
            case "lock": Lock(f: f, family: family)
            default: Classic(f: f, family: family)
        } }.frame(maxWidth: .infinity, maxHeight: .infinity).words().ground(f.skin.back).widgetURL(URL(string: "mawaqeet://today"))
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
struct FlowerWidget: Widget { var body: some WidgetConfiguration { make("flower", "زهرة", "شكل متموج وسطه العداد", [.systemSmall]) } }
struct LockWidget: Widget { var body: some WidgetConfiguration { make("lock", "شاشة القفل", "الصلاة الجاية وكم باقي عليها", [.accessoryRectangular, .accessoryCircular, .accessoryInline]) } }

@main struct Widgets: WidgetBundle { var body: some Widget { ClassicWidget(); ArcWidget(); FlowerWidget(); LockWidget() } }
