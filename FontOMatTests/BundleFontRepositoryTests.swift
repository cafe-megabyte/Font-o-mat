import XCTest
@testable import FontOMat

final class BundleFontRepositoryTests: XCTestCase {
    /// The repository silently skips files it cannot read, so a damaged font would just be missing.
    func testEveryBundledFontFileIsReadable() throws {
        let folder = try XCTUnwrap(Bundle.main.url(forResource: "Fonts", withExtension: nil))
        let files = try FileManager.default.subpathsOfDirectory(atPath: folder.path)
            .map { URL(fileURLWithPath: $0) }
            .filter { ["otf", "ttf"].contains($0.pathExtension.lowercased()) }
            .map(\.lastPathComponent)
        let fonts = try BundleFontRepository().loadFonts()

        XCTAssertFalse(files.isEmpty)
        XCTAssertEqual(Set(files).subtracting(fonts.map(\.fileName)), [], "Unreadable font files")
        XCTAssertEqual(fonts.filter { $0.displayName.isEmpty || $0.familyName.isEmpty }.map(\.fileName), [])
    }

    func testFontURLsAreUnique() throws {
        let fonts = try BundleFontRepository().loadFonts()
        XCTAssertEqual(Set(fonts.map(\.url)).count, fonts.count)
    }

    func testRepositoryScansRecursivelyAndSkipsInvalidFiles() throws {
        let sampleFont = try XCTUnwrap(BundleFontRepository().loadFonts().first)
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let nested = root.appendingPathComponent("Nested", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let copiedFont = nested.appendingPathComponent(sampleFont.fileName)
        try FileManager.default.copyItem(at: sampleFont.url, to: copiedFont)
        try Data("not a font".utf8).write(to: root.appendingPathComponent("Broken.otf"))
        try Data("ignored".utf8).write(to: root.appendingPathComponent("Notes.txt"))

        let discovered = try BundleFontRepository(fontsDirectoryURL: root).loadFonts()
        XCTAssertEqual(discovered.count, 1)
        XCTAssertEqual(discovered[0].fileName, sampleFont.fileName)
    }

    func testOperationResultSummaries() {
        let font = BundledFont(
            url: URL(fileURLWithPath: "/Fonts/Test.otf"),
            postScriptNames: ["Test-Regular"],
            displayName: "Test",
            familyName: "Test",
            styleName: "Regular"
        )
        let result = FontOperationResult(
            kind: .install,
            files: [FontFileOperationResult(font: font, outcome: .succeeded)]
        )

        XCTAssertTrue(result.isCompleteSuccess)
        XCTAssertEqual(result.succeededCount, 1)
        XCTAssertEqual(result.cancelledCount, 0)
        XCTAssertTrue(result.failures.isEmpty)
    }
}
