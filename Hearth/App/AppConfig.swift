import Foundation

/// Central configuration shared by the Hearth iOS app and Share Extension.
enum AppConfig {
    static let appName = "Hearth"
    static let appSubtitle = "Private Cookbook & Grocery Planner"
    static let bundleID = "com.hearthcookbook.app"
    static let shareExtensionBundleID = "com.hearthcookbook.app.ShareExtension"
    static let appGroupID = "group.com.hearthcookbook.app"
    static let cloudKitContainerID = "iCloud.com.hearthcookbook.app"
    static let urlScheme = "hearth"

    /// Set to `true` after enabling iCloud + CloudKit in Signing & Capabilities in Xcode.
    /// `ModelContainerFactory` also safely falls back to local-only storage when iCloud is unavailable.
    static let cloudKitEnabled = true

    // MARK: - StoreKit 2 Product Identifiers

    static let annualProductID = "com.hearthcookbook.pro.annual"
    static let monthlyProductID = "com.hearthcookbook.pro.monthly"
    static let allProductIDs = [annualProductID, monthlyProductID]

    // MARK: - Free Tier Allowances

    static let freeRecipeLimit = 15
    static let freeOCRScanLimit = 3

    // MARK: - Shared Storage Keys

    static let pendingSharedURLsKey = "pendingSharedRecipeURLs"
    static let hasSeededStarterRecipesKey = "hasSeededStarterRecipes"
    static let freeOCRScansUsedKey = "freeOCRScansUsed"
    static let measurementPreferenceKey = "measurementPreference"
    static let keepScreenAwakeKey = "keepScreenAwakeInCookingMode"

    // MARK: - Legal & Support URLs (Hosted on GitHub Pages)

    static let privacyPolicyURL = URL(string: "https://thetechjam.github.io/hearth-cookbook/privacy.html")!
    static let supportURL = URL(string: "https://thetechjam.github.io/hearth-cookbook/support.html")!
    static let termsOfUseURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}
