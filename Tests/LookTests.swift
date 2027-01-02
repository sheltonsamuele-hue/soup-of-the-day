import CoreText
import XCTest
@testable import SoupOfTheDay

final class LookTests: XCTestCase {
    private func items(_ count: Int, _ shift: Int = 0) -> [Ingredient] {
        (0..<count).map { Ingredient.allCases[($0 * 5 + shift) % 6] }
    }

    func testEveryPictureIsFullyUnderstood() throws {
        for look in Look.allCases where look != .soup {
            for count in 0...14 {
                for seed in [0, 7, 1234, 50_001, 99_998] {
                    for size in [Artist.Size.live, .small, .cover] {
                        let picture = try XCTUnwrap(
                            Artist.shared.picture(look, items: items(count, seed), seed: seed, isAsleep: seed == 7, size: size),
                            "\(look) \(count) \(seed) \(size)"
                        )
                        XCTAssertEqual(picture.unknown, [], "\(look) \(count) \(seed)")
                        XCTAssertFalse(picture.pieces.isEmpty)
                    }
                }
            }
        }
    }

    func testEveryLookHasItsOwnWords() {
        let day = Day(year: 2027, month: 1, day: 15)
        for look in Look.allCases {
            var soup = Soup(day: day)
            for ingredient in items(9) {
                soup.items.append(Finished(title: "a", ingredient: ingredient, at: .now))
                XCTAssertFalse(look.added(soup).contains("undefined"))
                XCTAssertFalse(look.itemName(soup).contains("undefined"))
            }
            XCTAssertFalse(look.dayName(day).isEmpty)
        }
        XCTAssertEqual(Look.soup.dayName(day), "Friday’s soup")
        XCTAssertEqual(Look.reef.dayName(day), "Friday’s reef")
        XCTAssertEqual(Look.reef.added(Soup(day: day, items: [Finished(title: "a", ingredient: .potato, at: .now)])), "Seahorse arrived")
    }

    func testEveryFontIsInstalled() {
        for look in Look.allCases {
            for name in [look.details.head, look.details.body, look.details.bold] {
                let font = CTFontCreateWithName(name as CFString, 17, nil)
                XCTAssertEqual(CTFontCopyPostScriptName(font) as String, name)
            }
        }
    }

    func testTextIsReadable() {
        func light(_ hex: UInt32) -> Double {
            func part(_ shift: UInt32) -> Double {
                let value = Double(hex >> shift & 0xFF) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * part(16) + 0.7152 * part(8) + 0.0722 * part(0)
        }
        func contrast(_ a: UInt32, _ b: UInt32) -> Double {
            (max(light(a), light(b)) + 0.05) / (min(light(a), light(b)) + 0.05)
        }
        for look in Look.allCases {
            let p = look.details.palette
            let pairs: [(String, UInt32, UInt32)] = [
                ("ink on page", p.ink, p.page), ("ink on field", p.ink, p.field), ("ink on selected", p.ink, p.selected),
                ("muted on page", p.muted, p.page), ("muted on field", p.muted, p.field), ("main button", p.onPrimary, p.primary),
                ("link on page", look.details.accent ?? p.primary, p.page), ("link on field", look.details.accent ?? p.primary, p.field),
            ]
            for (name, a, b) in pairs { XCTAssertGreaterThanOrEqual(contrast(a, b), 4.5, "\(look) \(name)") }
        }
    }

    func testPathsFollowTheSVGRules() throws {
        func box(_ text: String) throws -> CGRect { try XCTUnwrap(PathReader.path(text)).boundingRect }
        // Half circles, over the top and underneath.
        XCTAssertEqual(try box("M0 0A10 10 0 0 1 20 0").minY, -10, accuracy: 0.05)
        XCTAssertEqual(try box("M0 0A10 10 0 0 0 20 0").maxY, 10, accuracy: 0.05)
        // The long way around and the short way.
        XCTAssertEqual(try box("M0 0a10 10 0 1 1 10 10").height, 20, accuracy: 0.05)
        XCTAssertEqual(try box("M0 0a10 10 0 0 1 10 10").height, 10, accuracy: 0.05)
        XCTAssertEqual(try box("M5,5L10,10 20 30h-5v.5l-1e-7-2"), CGRect(x: 5, y: 5, width: 15, height: 25.5))
        XCTAssertNil(PathReader.path("M5"))
        XCTAssertNil(PathReader.path("5 5"))
    }

    func testUnknownLooksFallBackToSoup() throws {
        var kitchen = Kitchen()
        kitchen.look = .reef
        let data = try KitchenStore.encode(kitchen)
        XCTAssertEqual(try KitchenStore.decode(data).look, .reef)
        let text = try XCTUnwrap(String(data: data, encoding: .utf8)).replacingOccurrences(of: "reef", with: "someday")
        XCTAssertEqual(try KitchenStore.decode(Data(text.utf8)).look, .soup)
    }

    func testADayKeepsItsPicture() {
        // The same numbers as the preview page.
        XCTAssertEqual(Day(year: 1970, month: 1, day: 1).seed, 0)
        XCTAssertEqual(Day(year: 2027, month: 1, day: 15).seed, 51727)
        XCTAssertEqual(Day(year: 2026, month: 12, day: 31).seed, 29207)
    }
}
