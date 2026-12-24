import SwiftUI

struct ContentView: View {
    @State private var store = FontStore()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showsInfo = false
    @State private var isSearching = false
    /// Shared by all layouts, so folding or resizing keeps the reader's place in the list.
    @State private var scrolledSection: String?

    private static let controlsID = "controls"

    /// A narrow, tall window scrolls everything together. Any other window has room for two panes.
    private var usesPanes: Bool {
        horizontalSizeClass == .regular || verticalSizeClass == .compact
    }

    var body: some View {
        @Bindable var store = store

        NavigationStack {
            Group {
                if store.isLoading {
                    loadingView
                } else if let loadError = store.loadError {
                    ContentUnavailableView(
                        "Fonts Could Not Be Loaded",
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadError)
                    )
                } else if store.fonts.isEmpty {
                    ContentUnavailableView(
                        "No Fonts",
                        systemImage: "textformat",
                        description: Text("Copy your fonts into the folder “FontOMat/Fonts” and build the app again.")
                    )
                } else {
                    fontLibrary
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Color(.systemGroupedBackground).ignoresSafeArea() }
            .navigationTitle("Font-o-mat")
            .searchable(
                text: $store.searchQuery,
                isPresented: $isSearching,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search fonts"
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Info", systemImage: "info.circle") {
                        showsInfo = true
                    }
                }
            }
        }
        .tint(.indigo)
        .task { await store.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshRegistrationStatus() }
        }
        .onChange(of: usesPanes) { _, usesPanes in
            // In one column the first family sits below the controls. Show both.
            if !usesPanes, scrolledSection == groupedFonts.first?.family {
                scrolledSection = Self.controlsID
            }
        }
        .sheet(isPresented: $showsInfo) {
            FontInfoView(fontCount: store.fonts.count)
        }
        .sheet(item: $store.lastResult) { result in
            OperationResultView(result: result)
        }
    }

    @ViewBuilder
    private var fontLibrary: some View {
        if !usesPanes {
            fontList(includesControls: true)
        } else if #available(iOS 27.1, *), verticalSizeClass != .compact {
            FoldingPanes {
                controlsPane
            } list: {
                fontList(includesControls: false)
            }
        } else {
            HStack(spacing: 0) {
                controlsPane
                fontList(includesControls: false)
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("Reading fonts…")
                .foregroundStyle(.secondary)
        }
    }

    private var controlsPane: some View {
        ScrollView {
            controls(showsSummary: true)
                .scenePadding(.horizontal)
                .padding(.bottom)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func controls(showsSummary: Bool) -> some View {
        @Bindable var store = store

        return VStack(spacing: 18) {
            if showsSummary {
                SummaryCard(
                    installedCount: store.installedCount,
                    totalCount: store.fonts.count,
                    isBusy: store.activeOperation != nil,
                    canInstall: !store.fontsToInstall.isEmpty,
                    canUninstall: !store.fontsToUninstall.isEmpty,
                    installAll: {
                        Task { await store.install(store.fontsToInstall) }
                    },
                    uninstallAll: {
                        Task { await store.uninstall(store.fontsToUninstall) }
                    }
                )
            }

            Picker("Filter", selection: $store.selectedFilter) {
                ForEach(FontFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private func fontList(includesControls: Bool) -> some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                if includesControls {
                    // While searching, a short screen needs its space for the results.
                    controls(showsSummary: !isSearching)
                        .id(Self.controlsID)
                }

                if store.filteredFonts.isEmpty {
                    ContentUnavailableView.search(text: store.searchQuery)
                        .padding(.top, includesControls ? 52 : 12)
                } else {
                    ForEach(groupedFonts, id: \.family) { group in
                        FontFamilySection(
                            family: group.family,
                            fonts: group.fonts,
                            store: store
                        )
                    }
                }
            }
            .scrollTargetLayout()
            .scenePadding(.horizontal)
            .padding(.top, includesControls ? 0 : 8)
            .padding(.bottom, 28)
        }
        .scrollPosition(id: $scrolledSection, anchor: .top)
    }

    private var groupedFonts: [(family: String, fonts: [BundledFont])] {
        let groups = Dictionary(grouping: store.filteredFonts, by: \.familyName)
        return groups.map { (family: $0.key, fonts: $0.value) }
            .sorted { $0.family.localizedStandardCompare($1.family) == .orderedAscending }
    }
}

/// Two panes along the axis the system prefers, kept clear of a partially folded hinge.
@available(iOS 27.1, *)
private struct FoldingPanes<Controls: View, List: View>: View {
    @ViewBuilder let controls: Controls
    @ViewBuilder let list: List
    @State private var isFolded = false

    var body: some View {
        ArrangementView {
            // Above the list the controls only take the height they need. On a folded device they
            // fill the half above the hinge, so the list gets the whole half below it.
            controls
                .splitArrangementFixedLayoutSize(horizontal: false, vertical: !isFolded)
        } secondary: {
            list
        }
        .arrangementViewStyle(.split)
        .onGeometryChange(for: Bool.self) { proxy in
            !proxy.reservedRegions(kind: .division).isEmpty
        } action: { isFolded in
            self.isFolded = isFolded
        }
    }
}

private struct SummaryCard: View {
    let installedCount: Int
    let totalCount: Int
    let isBusy: Bool
    let canInstall: Bool
    let canUninstall: Bool
    let installAll: () -> Void
    let uninstallAll: () -> Void
    @State private var confirmsRemoveAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) {
                    progressRing
                    description(title: "Your Font Collection")
                }
                HStack(spacing: 18) {
                    progressRing
                    description(title: "Your\nFont Collection")
                }
                VStack(alignment: .leading, spacing: 12) {
                    progressRing
                    description(title: "Your Font Collection")
                }
            }

            HStack(spacing: 10) {
                Button(action: installAll) {
                    ViewThatFits(in: .horizontal) {
                        Label("Install All", systemImage: "square.and.arrow.down")
                        Text("Install All")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isBusy || !canInstall)

                Menu {
                    Button("Remove Installed", systemImage: "trash", role: .destructive) {
                        confirmsRemoveAll = true
                    }
                    .disabled(!canUninstall)
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 24)
                }
                .buttonStyle(.bordered)
                .disabled(isBusy)
                .accessibilityLabel("More Actions")
                .confirmationDialog(
                    "Remove all installed fonts?",
                    isPresented: $confirmsRemoveAll,
                    titleVisibility: .visible
                ) {
                    Button("Remove All", role: .destructive, action: uninstallAll)
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("iOS may ask for your permission again before removing them.")
                }
            }

            if isBusy {
                ProgressView("Waiting for the system dialog…")
                    .font(.footnote)
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color.indigo.opacity(0.12), Color.purple.opacity(0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.indigo.opacity(0.12))
        }
        .padding(.top, 8)
    }

    private var progressRing: some View {
        ZStack {
            Circle()
                .stroke(.indigo.opacity(0.14), lineWidth: 9)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(colors: [.indigo, .purple], center: .center),
                    style: StrokeStyle(lineWidth: 9, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text(installedCount, format: .number)
                .font(.title2.bold())
                .contentTransition(.numericText())
        }
        .frame(width: 72, height: 72)
        .accessibilityLabel("\(installedCount) of \(totalCount) installed")
    }

    private func description(title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            Text("\(totalCount) fonts in the app bundle")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("\(installedCount) installed")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.indigo)
        }
    }

    private var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(installedCount) / Double(totalCount)
    }
}

private struct FontFamilySection: View {
    let family: String
    let fonts: [BundledFont]
    let store: FontStore

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(family)
                    .font(.headline)
                Spacer()
                Text(fonts.count, format: .number)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(fonts.enumerated()), id: \.element.id) { index, font in
                    FontRow(
                        font: font,
                        state: store.installationState(for: font),
                        isBusy: store.activeFontIDs.contains(font.id),
                        isDisabled: store.activeOperation != nil,
                        action: {
                            Task {
                                if store.installationState(for: font) == .installed {
                                    await store.uninstall([font])
                                } else {
                                    await store.install([font])
                                }
                            }
                        }
                    )

                    if index < fonts.count - 1 {
                        Divider().padding(.leading, 52)
                    }
                }
            }
            .background(
                Color(.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
        }
    }
}

private struct FontRow: View {
    let font: BundledFont
    let state: FontInstallationState
    let isBusy: Bool
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(iconColor.opacity(0.12))
                Image(systemName: state == .installed ? "checkmark" : "textformat")
                    .font(.headline)
                    .foregroundStyle(iconColor)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(font.displayName)
                    .font(.body.weight(.medium))
                    .lineLimit(3)
                ViewThatFits(in: .horizontal) {
                    Text(verbatim: "\(font.styleName) · \(font.fileName)")
                    Text(font.fileName)
                        .truncationMode(.middle)
                }
                .lineLimit(1)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)

            Button(action: action) {
                if isBusy {
                    ProgressView()
                        .frame(width: 24, height: 24)
                } else {
                    Image(systemName: buttonIcon)
                        .frame(width: 24, height: 24)
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .tint(state == .installed ? .red : .indigo)
            .disabled(isDisabled)
            .accessibilityLabel(buttonLabel)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var iconColor: Color {
        switch state {
        case .available: .indigo
        case .partiallyInstalled: .orange
        case .installed: .green
        }
    }

    private var buttonIcon: String {
        state == .installed ? "trash" : "arrow.down"
    }

    private var buttonLabel: String {
        state == .installed
            ? String(localized: "Remove \(font.displayName)")
            : String(localized: "Install \(font.displayName)")
    }
}
