import XCTest
@testable import SoupOfTheDay

final class SoupTests: XCTestCase {
    func testGroupNameFollowsXtoolRenaming() {
        XCTAssertEqual(AppGroup.identifier(forBundleID: "com.soupoftheday.app"), "group.com.soupoftheday.app")
        XCTAssertEqual(
            AppGroup.identifier(forBundleID: "XTL-AB12CD34EF.com.soupoftheday.app"),
            "group.XTL-AB12CD34EF.com.soupoftheday.app"
        )
        XCTAssertEqual(
            AppGroup.identifier(forBundleID: "XTL-AB12CD34EF.com.soupoftheday.app.widget"),
            "group.XTL-AB12CD34EF.com.soupoftheday.app"
        )
    }

    func testAppCanReachSharedStorage() {
        XCTAssertNotNil(AppGroup.containerURL)
    }

    func testSavedTaskSurvivesReload() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        XCTAssertNil(try TaskStore(directory: directory, isShared: false).load())
        let task = SavedTask(title: "Chop carrots", savedAt: Date(timeIntervalSince1970: 1_800_000_000))
        try TaskStore(directory: directory, isShared: false).save(task)
        XCTAssertEqual(try TaskStore(directory: directory, isShared: false).load(), task)
    }

    func testReadsRenewalDateFromProfile() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["ExpirationDate": date], format: .xml, options: 0
        )
        let profile = Data([0x30, 0x82, 0xFF]) + plist + Data([0x00, 0xA0])
        XCTAssertEqual(InstallInfo.expirationDate(fromProfile: profile), date)
        XCTAssertNil(InstallInfo.expirationDate(fromProfile: Data([1, 2, 3])))
    }
}
