import Foundation
import Observation
import StoreKit

/// Manages StoreKit 2 Hearth Pro subscriptions, entitlement verification,
/// and free-tier allowance tracking.
@MainActor
@Observable
final class SubscriptionManager {
    var products: [Product] = []
    var purchasedProductIDs: Set<String> = []
    var isLoadingProducts = false
    var isPurchasing = false
    var errorMessage: String? = nil
    var isEligibleForIntroOffer = false

    var freeOCRScansUsed: Int = 0 {
        didSet {
            defaults.set(freeOCRScansUsed, forKey: AppConfig.freeOCRScansUsedKey)
        }
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    @ObservationIgnored private var hasStarted = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.freeOCRScansUsed = max(0, defaults.integer(forKey: AppConfig.freeOCRScansUsedKey))
    }

    deinit {
        updatesTask?.cancel()
    }

    // MARK: - Computed State

    var isPro: Bool {
        !purchasedProductIDs.isEmpty
    }

    var annualProduct: Product? {
        products.first { $0.id == AppConfig.annualProductID }
    }

    var monthlyProduct: Product? {
        products.first { $0.id == AppConfig.monthlyProductID }
    }

    var remainingFreeOCRScans: Int {
        max(0, AppConfig.freeOCRScanLimit - freeOCRScansUsed)
    }

    // MARK: - Lifecycle

    /// Begins observing StoreKit transaction updates and performs an initial
    /// product fetch and entitlement refresh. Safe to call multiple times.
    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        updatesTask = Task.detached(priority: .background) { [weak self] in
            for await verificationResult in Transaction.updates {
                guard let self else { return }
                await self.handleTransactionUpdate(verificationResult)
            }
        }

        Task { [weak self] in
            guard let self else { return }
            await self.loadProducts()
            await self.refreshEntitlements()
        }
    }

    // MARK: - StoreKit 2 Operations

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        errorMessage = nil

        do {
            let fetched = try await Product.products(for: AppConfig.allProductIDs)
            products = fetched.sorted { lhs, rhs in
                if lhs.id == AppConfig.annualProductID { return true }
                if rhs.id == AppConfig.annualProductID { return false }
                return lhs.price < rhs.price
            }
            await refreshIntroOfferEligibility()
        } catch {
            errorMessage = "Unable to load subscription options. Please check your connection and try again."
        }
    }

    func refreshEntitlements() async {
        var activeIDs: Set<String> = []
        let now = Date()

        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard AppConfig.allProductIDs.contains(transaction.productID) else { continue }
            guard transaction.revocationDate == nil else { continue }
            guard !transaction.isUpgraded else { continue }

            if let expirationDate = transaction.expirationDate, expirationDate <= now {
                continue
            }

            activeIDs.insert(transaction.productID)
        }

        purchasedProductIDs = activeIDs
        await refreshIntroOfferEligibility()
    }

    func purchase(_ product: Product) async -> Bool {
        guard !isPurchasing else { return false }
        isPurchasing = true
        defer { isPurchasing = false }
        errorMessage = nil

        do {
            let result = try await product.purchase()
            switch result {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refreshEntitlements()
                return true
            case .success(.unverified(_, let verificationError)):
                errorMessage = "We could not verify this purchase (\(verificationError.localizedDescription))."
                return false
            case .userCancelled:
                return false
            case .pending:
                errorMessage = "Your purchase is pending approval and will unlock automatically once confirmed."
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = "Purchase failed: \(error.localizedDescription)"
            return false
        }
    }

    func restorePurchases() async {
        errorMessage = nil
        do {
            try await AppStore.sync()
            await refreshEntitlements()
        } catch {
            errorMessage = "Unable to restore purchases: \(error.localizedDescription)"
        }
    }

    // MARK: - Free Tier Allowances

    func canSaveNewRecipe(currentCount: Int) -> Bool {
        isPro || currentCount < AppConfig.freeRecipeLimit
    }

    func canUseOCRScan() -> Bool {
        isPro || freeOCRScansUsed < AppConfig.freeOCRScanLimit
    }

    func recordOCRScanUsage() {
        guard !isPro else { return }
        freeOCRScansUsed += 1
    }

    // MARK: - Private Helpers

    private func handleTransactionUpdate(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else { return }
        await transaction.finish()
        await refreshEntitlements()
    }

    private func refreshIntroOfferEligibility() async {
        guard let subscription = annualProduct?.subscription else {
            isEligibleForIntroOffer = false
            return
        }
        isEligibleForIntroOffer = await subscription.isEligibleForIntroOffer
    }
}
