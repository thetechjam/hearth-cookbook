import SwiftUI

struct RootTabView: View {
    let isCloudSyncActive: Bool

    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedTab = 0
    @State private var pendingImportURL: String? = nil
    @State private var showPaywall = false

    init(isCloudSyncActive: Bool) {
        self.isCloudSyncActive = isCloudSyncActive
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            RecipeListView(
                pendingImportURL: $pendingImportURL,
                onRequestPaywall: { showPaywall = true }
            )
            .tabItem {
                Label("Recipes", systemImage: "book.pages")
            }
            .tag(0)

            MealPlanView(
                onRequestPaywall: { showPaywall = true }
            )
            .tabItem {
                Label("Meal Plan", systemImage: "calendar")
            }
            .tag(1)

            GroceryListView()
                .tabItem {
                    Label("Groceries", systemImage: "basket")
                }
                .tag(2)

            SettingsView(
                isCloudSyncActive: isCloudSyncActive,
                onRequestPaywall: { showPaywall = true }
            )
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
            .tag(3)
        }
        .tint(Theme.terracotta)
        .onAppear {
            consumeSharedQueueIfNeeded()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                consumeSharedQueueIfNeeded()
            }
        }
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    private func consumeSharedQueueIfNeeded() {
        guard ShareQueueBridge.hasPendingURLs else { return }
        let queuedURLs = ShareQueueBridge.dequeueAll()
        guard let firstURL = queuedURLs.first else { return }

        // Preserve any additional shared URLs so they are not lost if multiple links were queued.
        for remainingURL in queuedURLs.dropFirst() {
            ShareQueueBridge.enqueue(urlString: remainingURL)
        }

        selectedTab = 0
        pendingImportURL = firstURL
    }

    private func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == AppConfig.urlScheme.lowercased() else { return }

        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased()
        guard host == "import" || path == "/import" else { return }

        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let rawTarget = components.queryItems?.first(where: { $0.name == "url" })?.value {
            let trimmed = rawTarget.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                selectedTab = 0
                pendingImportURL = trimmed
                return
            }
        }

        let queuedURLs = ShareQueueBridge.dequeueAll()
        if let firstURL = queuedURLs.first {
            for remainingURL in queuedURLs.dropFirst() {
                ShareQueueBridge.enqueue(urlString: remainingURL)
            }
            selectedTab = 0
            pendingImportURL = firstURL
        }
    }
}
