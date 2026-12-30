import SwiftData
import SwiftUI

@main
struct HearthApp: App {
    private let modelContainer: ModelContainer
    private let isCloudSyncActive: Bool

    @State private var subscriptionManager = SubscriptionManager()
    @State private var timerManager = CookingTimerManager()

    init() {
        let persistence = ModelContainerFactory.makeContainer()
        self.modelContainer = persistence.container
        self.isCloudSyncActive = persistence.isCloudSyncActive
        SampleDataSeeder.seedIfNeeded(in: persistence.container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(isCloudSyncActive: isCloudSyncActive)
                .modelContainer(modelContainer)
                .environment(subscriptionManager)
                .environment(timerManager)
                .task {
                    subscriptionManager.start()
                }
        }
    }
}
