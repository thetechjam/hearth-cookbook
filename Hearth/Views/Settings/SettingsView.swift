import StoreKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct JSONBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let fileData = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = fileData
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    let isCloudSyncActive: Bool
    let onRequestPaywall: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(SubscriptionManager.self) private var subscriptionManager
    @Query(sort: \Recipe.updatedAt, order: .reverse) private var recipes: [Recipe]

    @AppStorage(AppConfig.measurementPreferenceKey)
    private var measurementPreferenceRaw: String = MeasurementPreference.original.rawValue

    @AppStorage(AppConfig.keepScreenAwakeKey)
    private var keepScreenAwake: Bool = true

    @State private var showManageSubscriptions = false
    @State private var isRestoring = false
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDocument = JSONBackupDocument()

    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    init(isCloudSyncActive: Bool, onRequestPaywall: @escaping () -> Void) {
        self.isCloudSyncActive = isCloudSyncActive
        self.onRequestPaywall = onRequestPaywall
    }

    private var measurementPreferenceBinding: Binding<MeasurementPreference> {
        Binding(
            get: {
                MeasurementPreference(rawValue: measurementPreferenceRaw) ?? .original
            },
            set: { newValue in
                if newValue != .original && !subscriptionManager.isPro {
                    onRequestPaywall()
                } else {
                    measurementPreferenceRaw = newValue.rawValue
                }
            }
        )
    }

    private var appVersionText: String {
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        if let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String,
           !buildNumber.isEmpty,
           buildNumber != shortVersion {
            return "\(shortVersion) (\(buildNumber))"
        }
        return shortVersion
    }

    private var defaultBackupFilename: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let stamp = formatter.string(from: Date())
        return "Hearth-Cookbook-\(stamp).json"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                List {
                    hearthProSection
                    preferencesSection
                    syncAndDataSection
                    aboutAndLegalSection
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
            .fileExporter(
                isPresented: $showExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: defaultBackupFilename
            ) { result in
                handleExportResult(result)
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImportResult(result)
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
        .tint(Theme.terracotta)
    }

    // MARK: - Hearth Pro Section

    private var hearthProSection: some View {
        Section {
            if subscriptionManager.isPro {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Theme.sage.opacity(0.16))
                            .frame(width: 40, height: 40)

                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 19))
                            .foregroundStyle(Theme.sage)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hearth Pro Active")
                            .font(Theme.editorialHeadline(17))
                            .foregroundStyle(Theme.ink)

                        Text("Unlimited recipes, OCR scans, meal planning & unit conversion.")
                            .font(Theme.editorialCaption())
                            .foregroundStyle(Theme.mutedInk)
                    }
                }
                .padding(.vertical, 4)
                .listRowBackground(Theme.card)

                Button {
                    showManageSubscriptions = true
                } label: {
                    Label("Manage Subscription", systemImage: "creditcard")
                        .foregroundStyle(Theme.ink)
                }
                .listRowBackground(Theme.card)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Theme.terracotta)
                                .frame(width: 42, height: 42)

                            Image(systemName: "flame.fill")
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Upgrade to Hearth Pro")
                                .font(Theme.editorialHeadline(18))
                                .foregroundStyle(Theme.ink)

                            Text("Unlimited recipes, cookbook scans, weekly meal planning & US/Metric conversion.")
                                .font(Theme.editorialCaption())
                                .foregroundStyle(Theme.mutedInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Button {
                        onRequestPaywall()
                    } label: {
                        Text("Explore Hearth Pro")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(TerracottaButtonStyle())
                }
                .padding(.vertical, 6)
                .listRowBackground(Theme.card)
            }

            Button {
                restorePurchases()
            } label: {
                HStack {
                    Label("Restore Purchases", systemImage: "arrow.clockwise")
                        .foregroundStyle(Theme.ink)

                    Spacer()

                    if isRestoring {
                        ProgressView()
                            .tint(Theme.terracotta)
                    }
                }
            }
            .disabled(isRestoring)
            .listRowBackground(Theme.card)
        } header: {
            Text("Hearth Pro")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
        }
    }

    // MARK: - Preferences Section

    private var preferencesSection: some View {
        Section {
            Picker(selection: measurementPreferenceBinding) {
                ForEach(MeasurementPreference.allCases) { option in
                    Text(option.displayName).tag(option)
                }
            } label: {
                HStack(spacing: 8) {
                    Label("Default Measurements", systemImage: "scalemass")
                        .foregroundStyle(Theme.ink)

                    if !subscriptionManager.isPro {
                        Text("PRO")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Theme.terracotta, in: Capsule())
                    }
                }
            }
            .listRowBackground(Theme.card)

            Toggle(isOn: $keepScreenAwake) {
                Label("Keep Screen Awake in Cooking Mode", systemImage: "sun.max")
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.terracotta)
            .listRowBackground(Theme.card)
        } header: {
            Text("Preferences")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
        } footer: {
            if !subscriptionManager.isPro {
                Text("Original recipe units are always free. Switching to US or Metric conversion requires Hearth Pro.")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
            }
        }
    }

    // MARK: - Sync & Data Section

    private var syncAndDataSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: isCloudSyncActive ? "icloud.fill" : "icloud.slash")
                    .font(.system(size: 17))
                    .foregroundStyle(isCloudSyncActive ? Theme.sage : Theme.mutedInk)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text("iCloud Sync")
                        .font(Theme.editorialSubheadline(15))
                        .foregroundStyle(Theme.ink)

                    Text(isCloudSyncActive ? "Active (Private iCloud)" : "Local Only — Sign in to iCloud")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(isCloudSyncActive ? Theme.sage : Theme.mutedInk)
                }

                Spacer()
            }
            .padding(.vertical, 2)
            .listRowBackground(Theme.card)

            Button {
                prepareExportBackup()
            } label: {
                HStack {
                    Label("Export Cookbook Backup (JSON)", systemImage: "square.and.arrow.up")
                        .foregroundStyle(Theme.ink)

                    Spacer()

                    Text("\(recipes.count)")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)
                }
            }
            .listRowBackground(Theme.card)

            Button {
                showImporter = true
            } label: {
                Label("Import Cookbook Backup (JSON)", systemImage: "square.and.arrow.down")
                    .foregroundStyle(Theme.ink)
            }
            .listRowBackground(Theme.card)
        } header: {
            Text("Sync & Data")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
        } footer: {
            Text("Your recipes belong to you. Export a portable JSON archive anytime or restore from a saved backup.")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
        }
    }

    // MARK: - About & Legal Section

    private var aboutAndLegalSection: some View {
        Section {
            Link(destination: AppConfig.privacyPolicyURL) {
                HStack {
                    Label("Privacy Policy", systemImage: "hand.raised")
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.mutedInk)
                }
            }
            .listRowBackground(Theme.card)

            Link(destination: AppConfig.termsOfUseURL) {
                HStack {
                    Label("Terms of Use", systemImage: "doc.text")
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.mutedInk)
                }
            }
            .listRowBackground(Theme.card)

            Link(destination: AppConfig.supportURL) {
                HStack {
                    Label("Help & Support", systemImage: "questionmark.circle")
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.mutedInk)
                }
            }
            .listRowBackground(Theme.card)

            HStack {
                Label("App Version", systemImage: "info.circle")
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(appVersionText)
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
            }
            .listRowBackground(Theme.card)
        } header: {
            Text("About & Legal")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
        }
    }

    // MARK: - Actions

    private func restorePurchases() {
        guard !isRestoring else { return }
        isRestoring = true
        Task {
            await subscriptionManager.restorePurchases()
            isRestoring = false

            if let error = subscriptionManager.errorMessage {
                alertTitle = "Restore Failed"
                alertMessage = error
                subscriptionManager.errorMessage = nil
            } else if subscriptionManager.isPro {
                alertTitle = "Purchases Restored"
                alertMessage = "Your Hearth Pro membership is active on this device."
            } else {
                alertTitle = "No Subscription Found"
                alertMessage = "No active Hearth Pro subscription was found for this Apple ID."
            }
            showAlert = true
        }
    }

    private func prepareExportBackup() {
        do {
            let data = try RecipeBackupService.exportJSON(recipes: recipes)
            exportDocument = JSONBackupDocument(data: data)
            showExporter = true
        } catch {
            alertTitle = "Export Failed"
            alertMessage = "Could not prepare cookbook backup: \(error.localizedDescription)"
            showAlert = true
        }
    }

    private func handleExportResult(_ result: Result<URL, Error>) {
        switch result {
        case .success:
            alertTitle = "Backup Exported"
            alertMessage = "Saved \(recipes.count) \(recipes.count == 1 ? "recipe" : "recipes") to your JSON backup."
            showAlert = true
        case .failure(let error):
            alertTitle = "Export Failed"
            alertMessage = error.localizedDescription
            showAlert = true
        }
    }

    @MainActor
    private func handleImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let didStartAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let data = try Data(contentsOf: url)
                let importedCount = try RecipeBackupService.importJSON(data, into: modelContext)
                alertTitle = "Backup Imported"
                if importedCount == 0 {
                    alertMessage = "The selected backup file did not contain any recipes."
                } else {
                    alertMessage = "Imported \(importedCount) \(importedCount == 1 ? "recipe" : "recipes") into your Hearth cookbook."
                }
            } catch {
                alertTitle = "Import Failed"
                alertMessage = error.localizedDescription
            }
            showAlert = true

        case .failure(let error):
            alertTitle = "Import Failed"
            alertMessage = error.localizedDescription
            showAlert = true
        }
    }
}
