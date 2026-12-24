import CoreText
import Foundation

enum BundleFontRepositoryError: LocalizedError {
    case fontsDirectoryMissing

    var errorDescription: String? {
        switch self {
        case .fontsDirectoryMissing:
            String(localized: "The bundle folder “Fonts” was not found.")
        }
    }
}

struct BundleFontRepository: Sendable {
    private let fontsDirectoryURL: URL?

    init(bundle: Bundle = .main) {
        fontsDirectoryURL = bundle.url(forResource: "Fonts", withExtension: nil)
    }

    init(fontsDirectoryURL: URL) {
        self.fontsDirectoryURL = fontsDirectoryURL
    }

    func loadFonts() throws -> [BundledFont] {
        guard let fontsDirectoryURL else {
            throw BundleFontRepositoryError.fontsDirectoryMissing
        }

        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isHiddenKey]
        guard let enumerator = FileManager.default.enumerator(
            at: fontsDirectoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            throw BundleFontRepositoryError.fontsDirectoryMissing
        }

        var fonts: [BundledFont] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: keys)
            guard values?.isRegularFile == true, values?.isHidden != true else { continue }
            guard ["otf", "ttf"].contains(url.pathExtension.lowercased()) else { continue }

            // CTFontManagerIsSupportedFont is unavailable on iOS. Creating descriptors
            // validates both the format and the actual font data on the target platform.
            guard let font = fontMetadata(at: url) else { continue }
            fonts.append(font)
        }

        return fonts.sorted {
            let familyOrder = $0.familyName.localizedStandardCompare($1.familyName)
            if familyOrder != .orderedSame { return familyOrder == .orderedAscending }
            return $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
    }

    private func fontMetadata(at url: URL) -> BundledFont? {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        let descriptors = CTFontManagerCreateFontDescriptorsFromData(data as CFData)
            as! [CTFontDescriptor]
        guard let primaryDescriptor = descriptors.first else { return nil }

        let postScriptNames = descriptors.compactMap {
            stringAttribute($0, key: kCTFontNameAttribute)
        }.uniqued()
        guard !postScriptNames.isEmpty else { return nil }

        let displayName = stringAttribute(primaryDescriptor, key: kCTFontDisplayNameAttribute)
            ?? postScriptNames[0]
        let familyName = stringAttribute(primaryDescriptor, key: kCTFontFamilyNameAttribute)
            ?? displayName
        let styleName = stringAttribute(primaryDescriptor, key: kCTFontStyleNameAttribute)
            ?? "Regular"

        return BundledFont(
            url: url,
            postScriptNames: postScriptNames,
            displayName: displayName,
            familyName: familyName,
            styleName: styleName
        )
    }

    private func stringAttribute(_ descriptor: CTFontDescriptor, key: CFString) -> String? {
        CTFontDescriptorCopyAttribute(descriptor, key) as? String
    }
}

private extension Sequence where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
