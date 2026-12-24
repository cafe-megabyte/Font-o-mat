import CoreText
import Foundation
import Observation

enum FontFilter: CaseIterable, Identifiable {
    case all
    case available
    case installed

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .all: "All"
        case .available: "Available"
        case .installed: "Installed"
        }
    }
}

@MainActor
@Observable
final class FontStore {
    private let repository: BundleFontRepository
    private let service: CoreTextFontService
    private var notificationTask: Task<Void, Never>?
    private var didLoad = false

    var fonts: [BundledFont] = []
    var registeredNames: Set<String> = []
    var searchQuery = ""
    var selectedFilter: FontFilter = .all
    var isLoading = false
    var activeFontIDs: Set<URL> = []
    var activeOperation: FontOperationKind?
    var loadError: String?
    var lastResult: FontOperationResult?

    init(
        repository: BundleFontRepository = BundleFontRepository(),
        service: CoreTextFontService = CoreTextFontService()
    ) {
        self.repository = repository
        self.service = service
    }

    isolated deinit {
        notificationTask?.cancel()
    }

    var installedCount: Int {
        fonts.count { installationState(for: $0) == .installed }
    }

    var filteredFonts: [BundledFont] {
        fonts.filter { font in
            let matchesFilter: Bool = switch selectedFilter {
            case .all: true
            case .available: installationState(for: font) != .installed
            case .installed: installationState(for: font) != .available
            }

            let matchesSearch = searchQuery.isEmpty
                || font.searchableText.localizedCaseInsensitiveContains(searchQuery)
            return matchesFilter && matchesSearch
        }
    }

    var fontsToInstall: [BundledFont] {
        fonts.filter { installationState(for: $0) != .installed }
    }

    var fontsToUninstall: [BundledFont] {
        fonts.filter { installationState(for: $0) != .available }
    }

    func start() async {
        observeRegistrationChangesIfNeeded()
        guard !didLoad else {
            refreshRegistrationStatus()
            return
        }

        didLoad = true
        isLoading = true
        loadError = nil

        let repository = repository
        let result = await Task.detached(priority: .userInitiated) {
            Result { try repository.loadFonts() }
        }.value

        switch result {
        case .success(let fonts):
            self.fonts = fonts
            refreshRegistrationStatus()
        case .failure(let error):
            loadError = error.localizedDescription
        }
        isLoading = false
    }

    func refreshRegistrationStatus() {
        registeredNames = service.registeredPostScriptNames()
    }

    func installationState(for font: BundledFont) -> FontInstallationState {
        let matchingNameCount = font.postScriptNames.count { registeredNames.contains($0) }
        if matchingNameCount == 0 { return .available }
        if matchingNameCount == font.postScriptNames.count { return .installed }
        return .partiallyInstalled
    }

    func install(_ fonts: [BundledFont]) async {
        await perform(.install, fonts: fonts)
    }

    func uninstall(_ fonts: [BundledFont]) async {
        await perform(.uninstall, fonts: fonts)
    }

    private func perform(_ kind: FontOperationKind, fonts: [BundledFont]) async {
        guard activeOperation == nil, !fonts.isEmpty else { return }
        activeOperation = kind
        activeFontIDs = Set(fonts.map(\.id))
        defer {
            activeOperation = nil
            activeFontIDs = []
        }

        let result: FontOperationResult = switch kind {
        case .install: await service.install(fonts)
        case .uninstall: await service.uninstall(fonts)
        }

        refreshRegistrationStatus()
        lastResult = result
    }

    private func observeRegistrationChangesIfNeeded() {
        guard notificationTask == nil else { return }
        let name = Notification.Name(kCTFontManagerRegisteredFontsChangedNotification as String)
        notificationTask = Task { @MainActor [weak self] in
            for await _ in NotificationCenter.default.notifications(named: name) {
                guard !Task.isCancelled else { return }
                self?.refreshRegistrationStatus()
            }
        }
    }
}
