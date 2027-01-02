import SwiftUI

/// How the app is dressed. Tasks and finished days are the same in every look.
enum Look: String, Codable, CaseIterable, Identifiable {
    case soup, plain, trail, night, bold, garden, books, reef, records, handheld, blueprint

    var id: String { rawValue }

    struct Palette {
        let page, ink, muted, line, primary, onPrimary, selected, field: UInt32
    }

    struct Details {
        let name, about: String
        /// The tab and page that hold finished days.
        let tab, shelf: String
        let palette: Palette
        let radius: CGFloat
        let head, body, bold: String
        var isDark = false
        /// Links and switches, where the primary color wouldn't show up.
        var accent: UInt32?
    }

    var details: Details {
        switch self {
        case .soup:
            Details(name: "Soup of the Day", about: "The original farmhouse kitchen", tab: "Recipes", shelf: "Recipe book",
                    palette: Palette(page: 0xF6F1E6, ink: 0x3D3A35, muted: 0x655E52, line: 0x8F836D,
                                     primary: 0x59674F, onPrimary: 0xFDFAF2, selected: 0xDFE3D3, field: 0xFFFDF8),
                    radius: 8, head: "SoupKitchenHead", body: "SoupKitchenBody", bold: "SoupKitchenBold")
        case .plain:
            Details(name: "Plain", about: "Just today’s schedule", tab: "My week", shelf: "My week",
                    palette: Palette(page: 0xFFFFFF, ink: 0x1F1F1D, muted: 0x5C5C58, line: 0x1F1F1D,
                                     primary: 0x1F1F1D, onPrimary: 0xFFFFFF, selected: 0xE3E3DF, field: 0xF4F4F2),
                    radius: 8, head: "SoupPlainHead", body: "SoupPlainBody", bold: "SoupPlainBold")
        case .trail:
            Details(name: "Trail map", about: "See where today’s trail goes", tab: "Trails", shelf: "Trails",
                    palette: Palette(page: 0xFBF9EE, ink: 0x24402F, muted: 0x4E5F4C, line: 0x7D8C6E,
                                     primary: 0xA63A1E, onPrimary: 0xFFFFFF, selected: 0xDFE3C6, field: 0xFFFFFF),
                    radius: 6, head: "SoupTrailHead", body: "SoupTrailBody", bold: "SoupTrailBold")
        case .night:
            Details(name: "Night sky", about: "Add a star for every task", tab: "Star map", shelf: "Star map",
                    palette: Palette(page: 0x141A3C, ink: 0xF3F4FF, muted: 0xC0C8EC, line: 0x5A67A3,
                                     primary: 0xF6E7B4, onPrimary: 0x141A3C, selected: 0x3A4779, field: 0x1F2850),
                    radius: 22, head: "SoupNightHead", body: "SoupNightBody", bold: "SoupNightBold",
                    isDark: true, accent: 0xE0C46A)
        case .bold:
            Details(name: "Bold shapes", about: "Every task changes the poster", tab: "Posters", shelf: "Posters",
                    palette: Palette(page: 0xFFFFFF, ink: 0x161616, muted: 0x4A4A4A, line: 0x161616,
                                     primary: 0x14438C, onPrimary: 0xFFFFFF, selected: 0xF7D374, field: 0xF4F4F4),
                    radius: 0, head: "SoupPosterHead", body: "SoupPosterBody", bold: "SoupPosterBold")
        case .garden:
            Details(name: "Greenhouse", about: "Fill your shelves with plants", tab: "Gardens", shelf: "Gardens",
                    palette: Palette(page: 0xFDF3EF, ink: 0x2B3F33, muted: 0x5D5A52, line: 0xA87A69,
                                     primary: 0x2C5B3D, onPrimary: 0xFFFFFF, selected: 0xF3D3C7, field: 0xFFFFFF),
                    radius: 12, head: "SoupGardenHead", body: "SoupGardenBody", bold: "SoupGardenBold")
        case .books:
            Details(name: "Bookshelf", about: "Shelve a book for every task", tab: "Library", shelf: "Library",
                    palette: Palette(page: 0x17343A, ink: 0xF7EFDD, muted: 0xC3D0C8, line: 0x5F8084,
                                     primary: 0xD9A441, onPrimary: 0x1B2A2C, selected: 0x2F565C, field: 0x20444A),
                    radius: 4, head: "SoupBooksHead", body: "SoupNightBody", bold: "SoupNightBold", isDark: true)
        case .reef:
            Details(name: "Coral reef", about: "A new visitor for every task", tab: "Reefs", shelf: "Reefs",
                    palette: Palette(page: 0xEEFAF8, ink: 0x0D3A4A, muted: 0x3F6370, line: 0x55909A,
                                     primary: 0x0B6178, onPrimary: 0xFFFFFF, selected: 0xBFE6E4, field: 0xFFFFFF),
                    radius: 23, head: "SoupReefHead", body: "SoupReefBody", bold: "SoupReefBold")
        case .records:
            Details(name: "Record player", about: "Fill a record, track by track", tab: "Records", shelf: "Records",
                    palette: Palette(page: 0x3A1F3D, ink: 0xFDEEF0, muted: 0xDCBFD0, line: 0xA07A9F,
                                     primary: 0xF5BF4F, onPrimary: 0x3A1F3D, selected: 0x5D3760, field: 0x4A2A4D),
                    radius: 14, head: "SoupRecordHead", body: "SoupRecordBody", bold: "SoupRecordBold", isDark: true)
        case .handheld:
            Details(name: "Handheld", about: "Plant seeds across a pixel world", tab: "Walks", shelf: "Walks",
                    palette: Palette(page: 0xE4EAC9, ink: 0x20291A, muted: 0x465235, line: 0x5A6A42,
                                     primary: 0x3D4B2B, onPrimary: 0xF1F5DD, selected: 0xC3CF98, field: 0xF1F5DD),
                    radius: 0, head: "SoupPixelHead", body: "SoupPixelBody", bold: "SoupPixelBold")
        case .blueprint:
            Details(name: "Blueprint", about: "Design a building, part by part", tab: "Buildings", shelf: "Buildings",
                    palette: Palette(page: 0x123A6E, ink: 0xF2F7FF, muted: 0xC3D6F0, line: 0x6F97CC,
                                     primary: 0xFFFFFF, onPrimary: 0x123A6E, selected: 0x2B5A99, field: 0x1B4780),
                    radius: 3, head: "SoupDraftBold", body: "SoupDraftBody", bold: "SoupDraftBold",
                    isDark: true, accent: 0xA5C4EC)
        }
    }

    var name: String { details.name }
    var isDark: Bool { details.isDark }
    var radius: CGFloat { details.radius }
    /// For boxes too big for a button's round ends.
    var boxRadius: CGFloat { min(radius, 14) }
    var accent: Color { Color(hex: details.accent ?? details.palette.primary) }
    var isSoup: Bool { self == .soup }

    // MARK: Words

    /// What today is called, such as "Friday’s reef".
    func dayName(_ day: Day) -> String {
        let weekday = day.start().formatted(.dateTime.weekday(.wide))
        if isSoup { return "\(weekday)’s soup" }
        return Artist.shared.words("day", self, [weekday, day.seed]) ?? weekday
    }

    /// What a finished day is called on the shelf.
    func itemName(_ soup: Soup) -> String {
        if isSoup { return soup.name }
        let weekday = soup.day.start().formatted(.dateTime.weekday(.wide))
        return Artist.shared.words("item", self, [soup.day.seed, weekday, soup.items.map(\.ingredient.rawValue)]) ?? weekday
    }

    /// What finishing a task did, such as "Seahorse arrived".
    func added(_ pot: Soup) -> String {
        guard let last = pot.items.last?.ingredient else { return "Done" }
        if isSoup { return "\(last.name) added" }
        return Artist.shared.words("added", self, [last.rawValue, pot.items.count - 1, pot.day.seed]) ?? "Done"
    }

    var working: String { isSoup ? "Cooking" : "Working" }
    var finishButton: String { isSoup ? "Done, into the pot" : "Done" }
    var nothingLeft: String { isSoup ? "Nothing left to cook" : "Nothing left to do" }
}

extension Day {
    /// A number that looks random but never changes for a day, so its picture doesn't either.
    var seed: Int {
        let count = days(after: Day(year: 1970, month: 1, day: 1))
        var h = UInt32(truncatingIfNeeded: count) &* 2_654_435_761
        h = (h ^ (h >> 15)) &* 2_246_822_519
        return Int((h ^ (h >> 13)) % 100_003)
    }
}

// MARK: Colors and type

private struct LookKey: EnvironmentKey { static let defaultValue = Look.soup }

extension EnvironmentValues {
    var look: Look {
        get { self[LookKey.self] }
        set { self[LookKey.self] = newValue }
    }
}

/// A color that follows the look around it.
struct Tone: ShapeStyle {
    enum Part { case page, ink, muted, line, primary, onPrimary, selected, field, warning, clear }

    let part: Part

    static let page = Tone(part: .page), ink = Tone(part: .ink), muted = Tone(part: .muted), line = Tone(part: .line)
    static let primary = Tone(part: .primary), onPrimary = Tone(part: .onPrimary)
    static let selected = Tone(part: .selected), field = Tone(part: .field)
    static let warning = Tone(part: .warning), clear = Tone(part: .clear)

    func resolve(in environment: EnvironmentValues) -> Color { environment.look.color(part) }
}

extension Look {
    func color(_ part: Tone.Part) -> Color {
        let palette = details.palette
        return switch part {
        case .page: Color(hex: palette.page)
        case .ink: Color(hex: palette.ink)
        case .muted: Color(hex: palette.muted)
        case .line: Color(hex: palette.line)
        case .primary: Color(hex: palette.primary)
        case .onPrimary: Color(hex: palette.onPrimary)
        case .selected: Color(hex: palette.selected)
        case .field: Color(hex: palette.field)
        case .warning: Color(hex: isDark ? 0xFFC9AE : 0x8C3B22)
        case .clear: .clear
        }
    }

    func font(_ role: Lettering.Role) -> Font {
        // The pixel letters are hard to read in a long title.
        let taskFont = self == .handheld ? details.bold : details.head
        return switch role {
        case .title: .custom(details.head, size: 27, relativeTo: .title)
        case .task: .custom(taskFont, size: 27, relativeTo: .title)
        case .longTask: .custom(taskFont, size: 20, relativeTo: .title3)
        case .heading: .custom(details.head, size: 20, relativeTo: .title3)
        case .body: .custom(details.body, size: 17, relativeTo: .body)
        case .bold: .custom(details.bold, size: 17, relativeTo: .headline)
        case .small: .custom(details.body, size: 15, relativeTo: .subheadline)
        case .smallBold: .custom(details.bold, size: 15, relativeTo: .subheadline)
        case .tab: .custom(details.bold, size: 13, relativeTo: .footnote)
        case .caption: .custom(details.body, size: 12, relativeTo: .caption)
        case .widgetTask: .custom(taskFont, size: 17, relativeTo: .headline)
        }
    }
}

struct Lettering: ViewModifier {
    enum Role { case title, task, longTask, heading, body, bold, small, smallBold, tab, caption, widgetTask }

    let role: Role
    @Environment(\.look) private var look

    func body(content: Content) -> some View { content.font(look.font(role)) }
}

extension View {
    func lettering(_ role: Lettering.Role) -> some View { modifier(Lettering(role: role)) }

    /// Dresses everything inside.
    func dressed(in look: Look) -> some View {
        environment(\.look, look).font(look.font(.body)).tint(look.accent)
    }
}
