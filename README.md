# Hearth — Private Cookbook & Grocery Planner

**Hearth** is a native iOS 17+ cookbook, recipe clipper, meal planner, and smart grocery list built exclusively with Apple frameworks. Designed with a warm editorial cookbook aesthetic, Hearth keeps every recipe, scan, meal plan, and shopping list private on-device and synced through the user's own iCloud account—with **zero third-party dependencies** and a **$0 backend**.

---

## Architecture & Tech Stack

| Layer | Technology | Notes |
| --- | --- | --- |
| **UI & Design System** | SwiftUI (iOS 17+, `@Observable`) | Warm adaptive Light/Dark editorial paper & terracotta palette |
| **Persistence & Sync** | SwiftData + CloudKit (`cloudKitDatabase: .automatic`) | Private iCloud sync with automatic fallback to local-only SwiftData when iCloud is unavailable |
| **Monetization** | StoreKit 2 | Auto-renewable subscriptions (`Hearth Pro`), verified `Transaction.updates`, `AppStore.sync()` restore |
| **Cookbook Scanning** | Apple Vision (`VNRecognizeTextRequest`) | 100% on-device accurate OCR with `PhotosPicker` fallback for Simulator & saved photos |
| **Web Recipe Clipping** | `URLSession` + JSON-LD (`schema.org/Recipe`) + OpenGraph | Parses structured web recipes directly on-device with HTML entity decoding & hero image compression |
| **Safari Integration** | iOS Share Extension + App Group + `hearth://import` | Queues shared URLs via `UserDefaults(suiteName:)` and hands off cleanly to the main app |
| **Cooking Timers** | Regex step timer extraction + `UNUserNotificationCenter` | Wall-clock accurate background timers with local completion alerts |
| **Dependencies** | **None (0 SPM/CocoaPods packages)** | Pure Apple SDK (`SwiftUI`, `SwiftData`, `CloudKit`, `StoreKit`, `Vision`, `PhotosUI`, `UserNotifications`, `UIKit`) |

---

## Key Features & Free vs. Pro Tiers

All central limits, identifiers, and URLs are defined in `Hearth/App/AppConfig.swift`:

- **Cookbook Library**: Ships with 4 curated starter recipes seeded on first launch (`SampleDataSeeder`), full-text search, tag filters, favorites, sorting, recipe scaling, and US / Metric measurement conversion.
- **Web Clipper & Share Extension**: Clip any recipe URL directly inside the app or from Safari via the Hearth Share Extension (`hearth://import`), or paste unstructured recipe text.
- **On-Device Cookbook OCR**: Photograph printed cookbook pages or pick images from Photos (`PhotosPicker`) to extract structured titles, servings, ingredients, and steps using Vision.
- **Hands-Free Cooking Mode**: Large editorial step layout, optional keep-screen-awake setting, and one-tap cooking timers automatically extracted from step text.
- **Weekly Meal Planner & Smart Grocery List**: Assign recipes to Breakfast, Lunch, Dinner, or Snack slots, then send ingredients to an aisle-classified (`GroceryClassifier`) grocery list that merges duplicate items automatically.
- **Portable JSON Backup**: Export and re-import your entire recipe collection as JSON (`RecipeBackupService`).
- **Generous Free Tier & Hearth Pro**:
  - **Free**: Up to **15** saved recipes (`AppConfig.freeRecipeLimit`) and **3** on-device Vision OCR cookbook scans (`AppConfig.freeOCRScanLimit`), plus full access to web clipping, Share Extension, Cooking Mode, timers, meal planning, grocery lists, iCloud sync, and JSON export/import.
  - **Hearth Pro**: Unlimited recipes and unlimited Vision OCR scans via `com.hearthcookbook.pro.annual` ($19.99/yr with 7-day free trial) or `com.hearthcookbook.pro.monthly` ($2.99/mo).

---

## Directory Layout

```text
Hearth/
├── Hearth.xcodeproj/                     # Ready-to-open Xcode project (app, Share Extension, unit tests)
├── project.yml                           # Optional XcodeGen spec for regenerating Hearth.xcodeproj
├── README.md                             # Project overview & Mac first-run guide
├── APP_STORE_CHECKLIST.md                # Solo-developer App Store launch playbook
│
├── Hearth/                               # Main iOS app target (com.hearthcookbook.app)
│   ├── App/
│   │   ├── AppConfig.swift               # Bundle IDs, App Group, CloudKit ID, StoreKit IDs, limits, URLs
│   │   ├── ModelContainerFactory.swift   # SwiftData + CloudKit container with safe local fallback
│   │   ├── SampleDataSeeder.swift        # First-launch seeding for 4 starter recipes
│   │   └── HearthApp.swift               # App entry point, scene lifecycle & hearth:// URL handling
│   ├── Models/
│   │   ├── DomainEnums.swift             # GroceryAisle, MealSlot, MeasurementPreference, RecipeSortOption, ImportSource
│   │   ├── Recipe.swift                  # Primary SwiftData recipe model
│   │   ├── IngredientItem.swift          # Structured ingredient model
│   │   ├── RecipeStep.swift              # Ordered instruction step model
│   │   ├── GroceryItem.swift             # Aisle-grouped grocery list item model
│   │   └── MealPlanEntry.swift           # Calendar day + meal slot assignment model
│   ├── Core/
│   │   ├── IngredientParser.swift        # Quantity, fraction, range, unit & note parser + scaling/conversion
│   │   ├── GroceryClassifier.swift       # Aisle classification & ingredient quantity merging
│   │   ├── StepTimerExtractor.swift      # Cooking duration regex extractor for step text
│   │   ├── RecipeTextParser.swift        # Pasted-text & OCR heuristic recipe parser (DraftRecipe)
│   │   ├── WebRecipeImporter.swift       # JSON-LD schema.org/Recipe + OpenGraph web scraper
│   │   ├── CookbookOCRService.swift      # On-device Vision text recognition pipeline
│   │   └── RecipeBackupService.swift     # Codable JSON archive export & import
│   ├── Services/
│   │   ├── SubscriptionManager.swift     # StoreKit 2 product loading, purchases, entitlements & restore
│   │   ├── CookingTimerManager.swift     # Multi-timer wall-clock manager + local notifications
│   │   └── ShareQueueBridge.swift        # Foundation-only App Group URL queue shared with Share Extension
│   ├── DesignSystem/
│   │   ├── Theme.swift                   # Adaptive Light/Dark editorial color tokens, serif typography & spacing
│   │   └── EditorialComponents.swift     # Cards, button styles, tag chips, empty states & thumbnails
│   ├── Views/                            # SwiftUI screens (Cookbook, Detail, Cooking Mode, Import/OCR, Meal Plan, Grocery, Settings, Paywall)
│   └── Resources/
│       ├── Info.plist                    # URL scheme (hearth), camera/photo descriptions, remote-notification mode
│       ├── Hearth.entitlements           # CloudKit container + App Group entitlements
│       ├── Hearth.storekit               # Local StoreKit 2 test configuration (Annual + Monthly)
│       └── Assets.xcassets/              # AccentColor & 1024×1024 RGB AppIcon
│
├── HearthShareExtension/                 # Share Extension target (com.hearthcookbook.app.ShareExtension)
│   ├── ShareViewController.swift         # UIKit Share Sheet controller queuing URLs to App Group
│   ├── Info.plist                        # Share activation rules (web URLs, web pages, text)
│   └── HearthShareExtension.entitlements # Shared App Group entitlement
│
└── HearthTests/                          # XCTest unit test target (parsers, importers, timers, grocery, backup)
```

---

## Opening the Project in Xcode

### Option 1: Open `Hearth.xcodeproj` Directly (Recommended)
1. Requires **Xcode 15.2+** (or Xcode 16+) on macOS with an **iOS 17.0+** SDK/Simulator runtime installed.
2. Double-click `Hearth.xcodeproj` or open it from Terminal:
   ```bash
   open Hearth.xcodeproj
   ```
3. Select the **`Hearth`** scheme and an iPhone Simulator (iOS 17.0+), then press **`Cmd + R`** to build and run.

### Option 2: Regenerate from `project.yml` with XcodeGen (Optional)
If you add or reorganize files and prefer managing the Xcode project declaratively via `project.yml`:
```bash
brew install xcodegen
xcodegen generate
open Hearth.xcodeproj
```

---

## First-Run Checklist on Mac

### 1. Set Signing & Capabilities Team (Both Targets)
1. Open `Hearth.xcodeproj` and select the root **Hearth** project in the Project Navigator.
2. Select the **`Hearth`** target → **Signing & Capabilities** → enable **Automatically manage signing** and choose your **Team**.
3. Select the **`HearthShareExtension`** target → **Signing & Capabilities** → enable **Automatically manage signing** and choose the **same Team**.

### 2. Customize Identifiers (Optional for Local Dev, Required Before App Store Release)
Default identifiers are preconfigured so everything works immediately:

| Setting | Default Value | Where to Update |
| --- | --- | --- |
| Main Bundle ID | `com.hearthcookbook.app` | Xcode target `Hearth`, `AppConfig.bundleID`, `project.yml` |
| Share Extension Bundle ID | `com.hearthcookbook.app.ShareExtension` | Xcode target `HearthShareExtension`, `AppConfig.shareExtensionBundleID`, `project.yml` |
| App Group ID | `group.com.hearthcookbook.app` | `AppConfig.appGroupID`, `Hearth/Resources/Hearth.entitlements`, `HearthShareExtension/HearthShareExtension.entitlements`, Xcode Signing & Capabilities |
| iCloud Container ID | `iCloud.com.hearthcookbook.app` | `AppConfig.cloudKitContainerID`, `Hearth/Resources/Hearth.entitlements`, Xcode Signing & Capabilities |
| URL Scheme | `hearth` | `AppConfig.urlScheme`, `Hearth/Resources/Info.plist` |
| Legal & Support | `https://thetechjam.github.io/hearth-cookbook/privacy.html`, `support.html` | `Hearth/App/AppConfig.swift` (`docs/`) |

> **Important:** Whenever you change the Bundle ID, App Group, or iCloud Container ID, keep `Hearth/App/AppConfig.swift`, both `.entitlements` files, and the Xcode target settings identical so CloudKit sync and the Share Extension queue stay linked.

### 3. Test StoreKit 2 Subscriptions Immediately in Simulator
Hearth ships with a ready-to-use `Hearth/Resources/Hearth.storekit` configuration file so you can test the full paywall flow locally before creating anything in App Store Connect:
1. In Xcode, open **Product → Scheme → Edit Scheme... → Run → Options**.
2. Confirm **StoreKit Configuration** is set to **`Hearth.storekit`**.
3. Launch the app in Simulator, open **Settings → Hearth Pro** (or hit the free-tier limit), and test:
   - Purchasing **Annual (`com.hearthcookbook.pro.annual`)** — $19.99/yr with 7-day free trial
   - Purchasing **Monthly (`com.hearthcookbook.pro.monthly`)** — $2.99/mo
   - Tapping **Restore Purchases**
4. Use **Debug → StoreKit → Manage Transactions** in Xcode to inspect receipts, simulate renewals, refund/revoke entitlements, or delete test transactions to re-test the free tier.

### 4. Test URL Clipping & Vision OCR
- **Web URL Clipping**: Open the Import sheet, paste any standard recipe blog URL (JSON-LD `schema.org/Recipe` or OpenGraph fallback), and verify ingredients, steps, timings, and hero photo populate into the draft editor. You can also test pasting raw recipe text directly.
- **On-Device Vision OCR**:
  - **In Simulator**: Hardware cameras are unavailable in the iOS Simulator, so Hearth provides a **`PhotosPicker` fallback**. Drag and drop a photo or screenshot of a printed recipe onto the Simulator window to add it to the Simulator's Photos library, then select it from the Cookbook Scan flow to run Vision OCR end-to-end.
  - **On Physical iPhone**: Test both live camera capture (`NSCameraUsageDescription`) and Photos library selection (`NSPhotoLibraryUsageDescription`).

### 5. Enable iCloud CloudKit & App Group Capabilities for Real-Device Sync & Share Extension
- Out of the box, `ModelContainerFactory` checks `AppConfig.cloudKitEnabled` and `FileManager.default.ubiquityIdentityToken != nil`. If iCloud is unavailable (such as a fresh Simulator not signed into an Apple Account), Hearth **safely falls back to local-only SwiftData storage** instead of crashing.
- To verify **real-device iCloud sync**:
  1. Sign into an Apple Account on your test iPhone/iPad (and/or Simulator via **Settings → Sign in to your iPhone**).
  2. In Xcode under the **`Hearth`** target → **Signing & Capabilities**, confirm **iCloud** (with **CloudKit** checked and container `iCloud.com.hearthcookbook.app` selected) and **Background Modes → Remote notifications** are active.
  3. Create or edit a recipe on one device and confirm it syncs privately to a second device signed into the same Apple Account.
- To verify the **Share Extension**:
  1. Confirm **App Groups** (`group.com.hearthcookbook.app`) is enabled on both `Hearth` and `HearthShareExtension`.
  2. Run the app once on device/Simulator, then open Safari, visit any recipe page, tap the **Share** button, and choose **Hearth**.
  3. Confirm the confirmation card appears, queues the URL through `ShareQueueBridge`, and opens Hearth via `hearth://import` with the clipped recipe ready to review.

### 6. Run Unit Tests (`Cmd + U`) & GitHub Actions CI
Repository: `https://github.com/thetechjam/hearth-cookbook` — every push and pull request to `main` automatically compiles `Hearth`, `HearthShareExtension`, and `HearthTests` and runs all 50 unit tests on `macos-latest` via `.github/workflows/ios-ci.yml`.

To run locally on Mac, select an iOS 17+ iPhone Simulator and press **`Cmd + U`** in Xcode (or run via CLI):
```bash
xcodebuild test \
  -project Hearth.xcodeproj \
  -scheme Hearth \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```
The `HearthTests` target verifies ingredient parsing/scaling/unit conversion, grocery aisle classification and merging, step timer extraction, JSON-LD/OpenGraph HTML parsing, unstructured recipe text parsing, and JSON backup export/import.

---

## Next Steps for Release

Ready to ship to the App Store? Follow the complete solo-developer launch playbook in [`APP_STORE_CHECKLIST.md`](APP_STORE_CHECKLIST.md).
