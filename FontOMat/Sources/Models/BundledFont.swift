import Foundation

struct BundledFont: Identifiable, Hashable, Sendable {
    let url: URL
    let postScriptNames: [String]
    let displayName: String
    let familyName: String
    let styleName: String

    var id: URL { url }
    var fileName: String { url.lastPathComponent }

    var searchableText: String {
        ([displayName, familyName, styleName, fileName] + postScriptNames)
            .joined(separator: " ")
    }
}

enum FontInstallationState: Sendable {
    case available
    case partiallyInstalled
    case installed
}

enum FontOperationKind: String, Sendable {
    case install
    case uninstall

    var title: String {
        switch self {
        case .install: String(localized: "Installation")
        case .uninstall: String(localized: "Removal")
        }
    }
}

enum FontFileOutcome: Equatable, Sendable {
    case succeeded
    case cancelled
    case failed(message: String)
}

struct FontFileOperationResult: Identifiable, Equatable, Sendable {
    let font: BundledFont
    let outcome: FontFileOutcome

    var id: URL { font.id }
}

struct FontOperationResult: Identifiable, Equatable, Sendable {
    let id = UUID()
    let kind: FontOperationKind
    let files: [FontFileOperationResult]

    var succeededCount: Int {
        files.count { $0.outcome == .succeeded }
    }

    var cancelledCount: Int {
        files.count { $0.outcome == .cancelled }
    }

    var failures: [FontFileOperationResult] {
        files.filter {
            if case .failed = $0.outcome { return true }
            return false
        }
    }

    var isCompleteSuccess: Bool {
        !files.isEmpty && succeededCount == files.count
    }
}
