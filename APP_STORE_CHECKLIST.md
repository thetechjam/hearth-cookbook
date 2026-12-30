# Hearth — Solo-Developer App Store Launch Checklist

A practical, end-to-end launch playbook tailored to **Hearth's zero-backend architecture** (native iOS 17+, SwiftData + private CloudKit, StoreKit 2, on-device Vision OCR, Share Extension, and zero third-party SDKs).

---

## 1. Apple Developer Program & Small Business Program

- [ ] **Enroll as an Individual in the Apple Developer Program ($99/year)**
  - Enroll at [developer.apple.com/programs](https://developer.apple.com/programs/) using your personal Apple Account.
  - **No LLC, EIN, D-U-N-S number, or business insurance is required** to publish paid/subscription apps as an individual developer (your personal legal name appears as the Seller on the App Store).
- [ ] **Complete Paid Applications Agreement, Banking & Tax Forms**
  - In **App Store Connect → Business**, sign the **Paid Applications Agreement** and enter your bank account and tax information. StoreKit 2 subscriptions will not load in Sandbox or Production until this agreement is **Active**.
- [ ] **Apply for the Apple Small Business Program (15% Commission)**
  - Apply at [developer.apple.com/app-store/small-business-program](https://developer.apple.com/app-store/small-business-program/) as soon as your enrollment is active.
  - Drops Apple's commission from **30% to 15%** on all subscription proceeds while earning under $1 million/year in calendar-year proceeds.

---

## 2. Apple Developer Portal & App Store Connect Setup

### A. Identifiers & Capabilities
Verify that every identifier below matches `Hearth/App/AppConfig.swift`, `Hearth/Resources/Hearth.entitlements`, and `HearthShareExtension/HearthShareExtension.entitlements` verbatim (or update all files together if you choose a custom reverse-DNS prefix):

- [ ] **App Group**: `group.com.hearthcookbook.app`
- [ ] **iCloud Container**: `iCloud.com.hearthcookbook.app`
- [ ] **Main App ID**: `com.hearthcookbook.app`
  - Enabled capabilities: **iCloud (CloudKit)** linked to `iCloud.com.hearthcookbook.app`, **App Groups** linked to `group.com.hearthcookbook.app`, **Push Notifications** (required for CloudKit silent sync notifications), and **In-App Purchase**.
- [ ] **Share Extension App ID**: `com.hearthcookbook.app.ShareExtension`
  - Enabled capability: **App Groups** linked to `group.com.hearthcookbook.app`.

### B. CloudKit Production Schema Deployment (Critical!)
- [ ] Launch a debug build of Hearth signed into iCloud on a simulator or test device so SwiftData automatically generates its CloudKit Development schema in `iCloud.com.hearthcookbook.app`.
- [ ] Open [CloudKit Console](https://icloud.developer.apple.com/dashboard/), select container **`iCloud.com.hearthcookbook.app`**, go to **Schema → Deploy Schema Changes...**, and deploy from **Development → Production**.
  - *Note:* `ModelContainerFactory` safely falls back to local-only SwiftData if CloudKit is unavailable, so the app won't crash—but deploying the schema to Production is mandatory for App Store / TestFlight users to sync across devices.

### C. App Record in App Store Connect
- [ ] Create a new iOS app in **App Store Connect → Apps**:
  - **Name**: `Hearth: Private Cookbook` (or your preferred name ≤ 30 chars)
  - **Primary Language**: English (U.S.)
  - **Bundle ID**: `com.hearthcookbook.app`
  - **SKU**: e.g., `hearth-cookbook-ios-01`
  - **Category**: Primary **Food & Drink**, Secondary **Lifestyle** (optional)
  - **Age Rating**: Complete questionnaire → **4+** (no objectionable content, no web browser, no user-generated public feeds)

### D. StoreKit 2 Subscriptions (`Hearth Pro`)
In **App Store Connect → Your App → Monetization → Subscriptions**:

- [ ] Create Subscription Group with Reference Name: **`Hearth Pro`**
  - Add at least one **App Store Localization** (e.g., English (U.S.)) for the subscription group display name (`Hearth Pro`).
- [ ] Create **Annual Subscription**:
  - **Reference Name**: `Hearth Pro Annual`
  - **Product ID**: `com.hearthcookbook.pro.annual` *(must match `AppConfig.annualProductID`)*
  - **Subscription Duration**: `1 Year`
  - **Price**: **$19.99 USD** (auto-scaled across storefronts)
  - **Introductory Offer**: **Free Trial — 1 Week (7 days)**, eligible for all new subscribers across all territories
  - **Localization (`en-US`)**: Display Name `Hearth Pro Annual`, Description `Unlimited recipes and unlimited on-device cookbook scans.`
  - **App Store Review Screenshot**: Upload a clear screenshot of the Hearth Pro paywall showing the annual option.
- [ ] Create **Monthly Subscription**:
  - **Reference Name**: `Hearth Pro Monthly`
  - **Product ID**: `com.hearthcookbook.pro.monthly` *(must match `AppConfig.monthlyProductID`)*
  - **Subscription Duration**: `1 Month`
  - **Price**: **$2.99 USD** (auto-scaled across storefronts)
  - **Localization (`en-US`)**: Display Name `Hearth Pro Monthly`, Description `Unlimited recipes and unlimited on-device cookbook scans, billed monthly.`
  - **App Store Review Screenshot**: Upload a clear screenshot of the Hearth Pro paywall showing the monthly option.
- [ ] **Attach Subscriptions to Your First Version**:
  - On the App Store version submission page, scroll to **In-App Purchases and Subscriptions** and select both `com.hearthcookbook.pro.annual` and `com.hearthcookbook.pro.monthly` so Apple reviews them together with the binary.
- [ ] **Set Up a Sandbox Tester**:
  - In **App Store Connect → Users and Access → Sandbox**, create a Sandbox Apple Account to test real StoreKit 2 purchase/trial/restore flows on a physical device (Archive/TestFlight builds ignore `Hearth.storekit` automatically and talk to Apple Sandbox/Production).

---

## 3. Legal & Guideline 3.1.2 (Auto-Renewable Subscriptions) Compliance

### A. Hosted Legal Pages & Support Contact
- [x] **Privacy Policy (Required)**:
  - Published via GitHub Pages (`docs/privacy.html`) at `https://thetechjam.github.io/hearth-cookbook/privacy.html` explaining that Hearth collects no personal data, stores recipes on-device and in the user's private iCloud container, runs Vision OCR on-device, and sends direct on-device HTTP requests only to recipe URLs the user chooses to clip.
  - Preconfigured in `AppConfig.privacyPolicyURL` inside `Hearth/App/AppConfig.swift`.
  - [ ] Enter that exact URL in **App Store Connect → App Privacy → Privacy Policy URL** and link it in your App Description.
- [ ] **Terms of Use / EULA (Required for Subscriptions)**:
  - Hearth is preconfigured with **Apple's Standard EULA** (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`) in `AppConfig.termsOfUseURL`.
  - Include that exact link in your **App Store Description** (per Guideline 3.1.2(c), functional links to both Privacy Policy and Terms of Use must appear in the app binary *and* in the App Store metadata).
- [x] **Support URL**:
  - Published via GitHub Pages (`docs/support.html`) at `https://thetechjam.github.io/hearth-cookbook/support.html` and preconfigured in `AppConfig.supportURL`.
  - [ ] Enter that exact HTTPS **Support URL** in App Store Connect.

### B. Guideline 3.1.2 Paywall Pre-Flight Audit
Before submitting, verify every item on the in-app paywall screen:
- [ ] **Dynamic StoreKit 2 Prices**: Prices and durations are pulled live from `Product.displayPrice` (never hardcoded strings that diverge across currencies).
- [ ] **Clear Trial & Billing Hierarchy**: Clearly states what unlocks (`Hearth Pro`: unlimited recipes + unlimited cookbook OCR scans), exact price per period (`$19.99/year` after 7-day free trial when eligible; `$2.99/month`), and does not obscure the recurring price.
- [ ] **Auto-Renewal Disclosure**: Explicitly states that payment is charged to the Apple ID account at confirmation of purchase (or at the end of the 7-day free trial), subscriptions automatically renew unless canceled at least 24 hours before the end of the current period, and subscriptions can be managed or canceled in Apple ID Account Settings.
- [ ] **Restore Purchases Button**: Visible, tappable, and triggers `SubscriptionManager.restorePurchases()` (`AppStore.sync()` + entitlement refresh).
- [ ] **Functional Legal Links**: Both **Privacy Policy** and **Terms of Use** open live, working web pages directly from the paywall and from Settings.
- [ ] **Non-Hostile Lapse Behavior**: Existing recipes remain readable and exportable (JSON backup) even if a user stays on the free tier or cancels Pro; limits only gate creating/importing beyond `15` recipes or scanning beyond `3` free OCR scans.

---

## 4. App Privacy Nutrition Labels ("Data Not Collected")

Hearth is architected to qualify cleanly for Apple's **"Data Not Collected"** privacy badge:

- **Zero Analytics / Tracking / Ad SDKs**: Zero third-party packages; no telemetry, no IDFA, no crash-reporting SDKs.
- **Zero Developer Servers**: No user accounts, no cloud API operated by you, and no server-side logging of recipes or grocery lists.
- **Private On-Device & Private iCloud Storage**: All SwiftData records stay on the user's device and—if the user enables iCloud—sync exclusively within Apple's **private CloudKit database** (`iCloud.com.hearthcookbook.app`), which is inaccessible to the developer.
- **On-Device OCR**: `CookbookOCRService` runs Apple's Vision framework (`VNRecognizeTextRequest`) locally on-device; no cookbook photos are uploaded anywhere.
- **Direct On-Device Web Clipping**: `WebRecipeImporter` fetches the exact URL requested by the user directly from their device via `URLSession` with no intermediary proxy.
- **Apple-Managed Purchases**: All billing and subscription entitlements are handled directly by Apple via StoreKit 2.

### App Store Connect Privacy Questionnaire Steps
- [ ] Go to **App Store Connect → App Privacy → Get Started**.
- [ ] Select **"No, we do not collect data from this app."**
- [ ] Publish the privacy details so **"Data Not Collected"** displays on your App Store product page.
- [ ] On the build's **Export Compliance** prompt, confirm the app uses only standard Apple OS encryption (HTTPS / iCloud / StoreKit) and no custom/non-exempt encryption.

---

## 5. App Review Notes Template

Paste and customize the template below into **App Store Connect → App Review Information → Notes** to prevent avoidable rejections or back-and-forth delays:

```text
Thank you for reviewing Hearth!

1. Account & Privacy:
- No account, sign-in, or demo credentials are required. All recipes, meal plans, and grocery lists are stored privately on-device via SwiftData and optionally sync through the user's own private iCloud account.

2. Free Tier vs. Hearth Pro Subscriptions:
- Free tier includes up to 15 saved recipes (4 editable/deletable starter recipes are preloaded on first launch), 3 free on-device Vision OCR cookbook scans, web URL clipping, Safari Share Extension, hands-free Cooking Mode with automatic step timers, weekly meal planning, aisle-sorted grocery list, iCloud sync, and JSON backup export/import.
- Hearth Pro unlocks unlimited recipes and unlimited Vision OCR cookbook scans via two auto-renewable subscriptions in the "Hearth Pro" group:
  • Annual (com.hearthcookbook.pro.annual): $19.99/year with a 7-day free trial
  • Monthly (com.hearthcookbook.pro.monthly): $2.99/month
- You can view the paywall from Settings → Hearth Pro, or by attempting to add a 16th recipe or 4th OCR scan. Purchases and Restore Purchases can be tested using a standard App Store Sandbox tester account.

3. Testing Camera / Vision OCR Cookbook Scanning:
- Tap "+" → Scan Cookbook to open the on-device Vision OCR importer.
- Camera permission (NSCameraUsageDescription) is used to photograph printed cookbook pages or recipe cards.
- Photo Library permission (NSPhotoLibraryUsageDescription) allows selecting an existing recipe photo or dish thumbnail from Photos. All text recognition runs 100% on-device via Apple Vision.

4. Testing the Safari Share Extension:
- Open any recipe webpage in Safari, tap the iOS Share button, and choose "Hearth".
- The Share Extension saves the URL to the shared App Group container (group.com.hearthcookbook.app) and hands off to the main app via hearth://import to extract and preview the recipe.

5. Notifications:
- Local notification permission is requested only when the user starts a Cooking Mode timer, so the app can alert them when a timer finishes in the background.
```

---

## 6. App Store Optimization (ASO) & Screenshot Shot-List

### Naming & Subtitle Ideas (Apple Limit: 30 Characters Each)
- **App Name** (24/30 chars): `Hearth: Private Cookbook`
- **Subtitle Options** (pick one; avoid repeating words already in the App Name):
  - `Recipe Keeper & Shopping List` *(29/30 chars)*
  - `Scan Cookbooks & Meal Plan` *(26/30 chars)*
  - `Private Recipe & Grocery Box` *(28/30 chars — pair with Name `Hearth — Cookbook & Planner`)*
  - `Ad-Free Cookbook & Groceries` *(28/30 chars — pair with Name `Hearth: Recipe Box`)*

### Keywords Field (Apple Limit: 100 Characters, Comma-Separated, No Spaces After Commas)
Paired with Name `Hearth: Private Cookbook` + Subtitle `Recipe Keeper & Shopping List` (zero duplicated words, **exact 100/100 characters**):
```text
meal,planner,grocery,organizer,scanner,ocr,clipper,cooking,timer,offline,icloud,box,import,menu,food
```

### Promotional Text Idea (Editable Anytime Without a New Build — 170 Chars Max)
> Clip recipes from any website, scan printed cookbooks on-device, plan your week, and shop by aisle—completely private, ad-free, and synced via your own iCloud.

### High-Converting Editorial Screenshot Shot-List (6 Screens)
Capture on a **6.9" (or 6.7") iPhone Simulator** using clean warm-paper framing (`#FAF6F0`), bold serif headlines, and zero cluttered device chrome:

1. **Hero Library — *"Your calm, private cookbook."***
   - Main Cookbook view populated with the 4 editorial starter recipes (plus 2–3 appetizing dish photos), search bar, and tag chips visible.
2. **Web Clipper & Share Extension — *"Clip recipes. Skip the life stories."***
   - Split or focused view showing Safari's Share Sheet → Hearth extracting clean ingredients, prep/cook times, and steps from a web recipe.
3. **Vision OCR Cookbook Scanner — *"Scan printed cookbooks on-device."***
   - Cookbook Scan result showing a photographed printed recipe cleanly parsed into structured ingredients and numbered instructions.
4. **Hands-Free Cooking Mode — *"Cook with smart step timers."***
   - Full-screen Cooking Mode displaying a large serif step, scaled ingredient reference, and a live countdown timer pill extracted automatically from the step.
5. **Meal Planner & Smart Grocery List — *"Plan your week. Shop by aisle."***
   - Weekly Meal Planner paired with the aisle-grouped Grocery List showing merged quantities (e.g., Produce, Dairy & Eggs, Pantry & Grains).
6. **Private by Design — *"Zero ads. Zero tracking. Your iCloud."***
   - Clean Settings / Backup highlight showcasing Private iCloud Sync active, JSON Export/Import, and a clear *"Data Not Collected"* trust badge.

---

## 7. Light Ongoing Maintenance Plan

Because Hearth has **no backend servers, no databases to patch, and zero third-party packages**, ongoing maintenance stays remarkably light:

- **Monthly (15–30 min)**:
  - Check **App Store Connect → Ratings and Reviews** and reply thoughtfully to early users (especially 4-star and 5-star reviews or feature requests).
  - Check **Xcode Organizer → Crashes & Hangs** and **App Store Connect → Analytics** (conversion from Trial → Paid Annual).
  - Respond to support emails and log recurring user requests.
- **Quarterly**:
  - Spot-check `WebRecipeImporter` against 5–10 popular recipe sites in case common `schema.org/Recipe` JSON-LD patterns shift, and add regression fixtures to `HearthTests`.
  - Ship a focused quality-of-life release (new grocery aisle keywords, parser edge cases, or seasonal polish) to keep App Store momentum strong.
- **Annually (June–September, New iOS Beta Cycle)**:
  - Build and run `HearthTests` (`Cmd + U`) on the new Xcode / iOS beta.
  - Smoke-test SwiftData + CloudKit sync, StoreKit 2 paywall/restore, Vision OCR, and the Safari Share Extension before public iOS launch day.
  - Renew Apple Developer Program membership ($99/yr).
