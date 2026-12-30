import Foundation
import OSLog
import SwiftData

enum ModelContainerFactory {
    private static let logger = Logger(subsystem: AppConfig.bundleID, category: "Persistence")

    static let schema = Schema([
        Recipe.self,
        IngredientItem.self,
        RecipeStep.self,
        GroceryItem.self,
        MealPlanEntry.self
    ])

    /// Creates the app's `ModelContainer`, attempting CloudKit private-database sync first
    /// and falling back cleanly to local storage when iCloud is not signed in or unconfigured.
    static func makeContainer() -> (container: ModelContainer, isCloudSyncActive: Bool) {
        let shouldAttemptCloudKit = AppConfig.cloudKitEnabled &&
            FileManager.default.ubiquityIdentityToken != nil

        if shouldAttemptCloudKit {
            do {
                let cloudConfig = ModelConfiguration(
                    schema: schema,
                    isStoredInMemoryOnly: false,
                    cloudKitDatabase: .automatic
                )
                let container = try ModelContainer(for: schema, configurations: [cloudConfig])
                logger.info("Initialized SwiftData container with CloudKit automatic sync.")
                return (container, true)
            } catch {
                logger.warning("CloudKit container unavailable (\(error.localizedDescription)); falling back to local storage.")
            }
        } else {
            logger.info("iCloud identity token unavailable or CloudKit disabled; using local SwiftData store.")
        }

        do {
            let localConfig = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .none
            )
            let container = try ModelContainer(for: schema, configurations: [localConfig])
            return (container, false)
        } catch {
            logger.fault("Persistent store initialization failed (\(error.localizedDescription)); using in-memory fallback.")
            let memoryConfig = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
            do {
                let container = try ModelContainer(for: schema, configurations: [memoryConfig])
                return (container, false)
            } catch {
                fatalError("Unable to initialize SwiftData ModelContainer: \(error)")
            }
        }
    }
}
