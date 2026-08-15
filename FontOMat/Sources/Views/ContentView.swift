import SwiftUI

struct ContentView: View {
    @State private var store = FontStore()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsInfo = false
    @State private var confirmsRemoveAll = false

    var body: some View {
        @Bindable var store = store

        NavigationStack {
            Group {
                if store.isLoading {
                    loadingView
                } else if let loadError = store.loadError {
                    ContentUnavailableView(
                        "Schriften konnten nicht geladen werden",
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadError)
                    )
                } else {
                    fontLibrary
                }
            }
            .navigationTitle("Font-o-mat")
            .searchable(
                text: $store.searchQuery,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Schriften durchsuchen"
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
        .sheet(isPresented: $showsInfo) {
            FontInfoView(fontCount: store.fonts.count)
        }
        .sheet(item: $store.lastResult) { result in
            OperationResultView(result: result)
        }
        .confirmationDialog(
            "Alle installierten Schriften entfernen?",
            isPresented: $confirmsRemoveAll,
            titleVisibility: .visible
        ) {
            Button("Alle entfernen", role: .destructive) {
                Task { await store.uninstall(store.fontsToUninstall) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("iOS fragt vor der Deinstallation möglicherweise noch einmal nach deiner Zustimmung.")
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("Schriften werden eingelesen …")
                .foregroundStyle(.secondary)
        }
    }

    private var fontLibrary: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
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
                        confirmsRemoveAll = true
                    }
                )

                Picker("Filter", selection: Binding(
                    get: { store.selectedFilter },
                    set: { store.selectedFilter = $0 }
                )) {
                    ForEach(FontFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                if store.filteredFonts.isEmpty {
                    ContentUnavailableView.search(text: store.searchQuery)
                        .padding(.top, 52)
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
            .padding(.horizontal)
            .padding(.bottom, 28)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var groupedFonts: [(family: String, fonts: [BundledFont])] {
        let groups = Dictionary(grouping: store.filteredFonts, by: \.familyName)
        return groups.map { (family: $0.key, fonts: $0.value) }
            .sorted { $0.family.localizedStandardCompare($1.family) == .orderedAscending }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 18) {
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
                    Text("\(installedCount)")
                        .font(.title2.bold())
                        .contentTransition(.numericText())
                }
                .frame(width: 72, height: 72)
                .accessibilityLabel("\(installedCount) von \(totalCount) installiert")

                VStack(alignment: .leading, spacing: 4) {
                    Text("Deine Schriftensammlung")
                        .font(.headline)
                    Text("\(totalCount) Schriften im App-Bundle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(installedCount) installiert")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.indigo)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                Button(action: installAll) {
                    Label("Alle installieren", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isBusy || !canInstall)

                Menu {
                    Button("Installierte entfernen", systemImage: "trash", role: .destructive) {
                        uninstallAll()
                    }
                    .disabled(!canUninstall)
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 24)
                }
                .buttonStyle(.bordered)
                .disabled(isBusy)
                .accessibilityLabel("Weitere Aktionen")
            }

            if isBusy {
                ProgressView("Systemdialog wird bearbeitet …")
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
                Text("\(fonts.count)")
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
            .background(.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(font.styleName)
                    Text("·")
                    Text(font.fileName)
                        .lineLimit(1)
                }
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
        state == .installed ? "\(font.displayName) entfernen" : "\(font.displayName) installieren"
    }
}
