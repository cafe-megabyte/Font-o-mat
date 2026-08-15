import CoreText
import Foundation

struct CoreTextFontService: Sendable {
    func install(_ fonts: [BundledFont]) async -> FontOperationResult {
        await perform(.install, fonts: fonts)
    }

    func uninstall(_ fonts: [BundledFont]) async -> FontOperationResult {
        await perform(.uninstall, fonts: fonts)
    }

    func registeredPostScriptNames() -> Set<String> {
        let descriptors = CTFontManagerCopyRegisteredFontDescriptors(.persistent, true)
            as! [CTFontDescriptor]
        return Set(descriptors.compactMap { descriptor in
            return CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String
        })
    }

    private func perform(
        _ kind: FontOperationKind,
        fonts: [BundledFont]
    ) async -> FontOperationResult {
        guard !fonts.isEmpty else {
            return FontOperationResult(kind: kind, files: [])
        }

        return await withCheckedContinuation { continuation in
            let accumulator = FontOperationAccumulator(kind: kind, fonts: fonts)
            let urls = fonts.map(\.url) as CFArray

            let handler: (CFArray, Bool) -> Bool = { errors, done in
                accumulator.append(errors: errors)
                if done, let result = accumulator.finish() {
                    continuation.resume(returning: result)
                }
                // User cancellation is reported as an error. Returning true ensures Core
                // Text can finish the batch and report every affected file.
                return true
            }

            switch kind {
            case .install:
                CTFontManagerRegisterFontURLs(urls, .persistent, true, handler)
            case .uninstall:
                CTFontManagerUnregisterFontURLs(urls, .persistent, handler)
            }
        }
    }
}

private final class FontOperationAccumulator: @unchecked Sendable {
    private let lock = NSLock()
    private let kind: FontOperationKind
    private let fonts: [BundledFont]
    private var errors: [NSError] = []
    private var didFinish = false

    init(kind: FontOperationKind, fonts: [BundledFont]) {
        self.kind = kind
        self.fonts = fonts
    }

    func append(errors rawErrors: CFArray) {
        let newErrors = (rawErrors as NSArray).compactMap { item -> NSError? in
            if let error = item as? NSError { return error }
            if let error = item as? Error { return error as NSError }
            return nil
        }

        lock.withLock {
            errors.append(contentsOf: newErrors)
        }
    }

    func finish() -> FontOperationResult? {
        lock.withLock {
            guard !didFinish else { return nil }
            didFinish = true

            var errorsByURL: [URL: [NSError]] = [:]
            var generalErrors: [NSError] = []

            for error in errors {
                let affectedURLs = Self.fontURLs(from: error)
                if affectedURLs.isEmpty {
                    generalErrors.append(error)
                } else {
                    for url in affectedURLs {
                        errorsByURL[url.standardizedFileURL, default: []].append(error)
                    }
                }
            }

            let fileResults = fonts.map { font in
                let matchingErrors = errorsByURL[font.url.standardizedFileURL, default: []]
                    + generalErrors
                let outcome: FontFileOutcome

                if matchingErrors.isEmpty {
                    outcome = .succeeded
                } else if matchingErrors.contains(where: Self.isCancellation) {
                    outcome = .cancelled
                } else {
                    let messages = matchingErrors.map(\.localizedDescription).uniqued()
                    outcome = .failed(message: messages.joined(separator: "\n"))
                }

                return FontFileOperationResult(font: font, outcome: outcome)
            }

            return FontOperationResult(kind: kind, files: fileResults)
        }
    }

    private static func fontURLs(from error: NSError) -> [URL] {
        let key = kCTFontManagerErrorFontURLsKey as String
        guard let values = error.userInfo[key] as? NSArray else { return [] }
        return values.compactMap { value in
            if let url = value as? URL { return url }
            if let url = value as? NSURL { return url as URL }
            return nil
        }
    }

    private static func isCancellation(_ error: NSError) -> Bool {
        error.domain == (kCTFontManagerErrorDomain as String)
            && error.code == CTFontManagerError.cancelledByUser.rawValue
    }
}

private extension NSLock {
    func withLock<T>(_ operation: () -> T) -> T {
        lock()
        defer { unlock() }
        return operation()
    }
}

private extension Sequence where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
