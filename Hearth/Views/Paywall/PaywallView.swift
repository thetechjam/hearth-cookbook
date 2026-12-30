import StoreKit
import SwiftUI

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SubscriptionManager.self) private var subscriptionManager

    @State private var selectedProductID: String = AppConfig.annualProductID
    @State private var isRestoring = false
    @State private var statusNotice: String? = nil

    init() {}

    private struct BenefitItem: Identifiable {
        let id: String
        let symbol: String
        let title: String
        let detail: String
    }

    private static let benefits: [BenefitItem] = [
        BenefitItem(
            id: "recipes",
            symbol: "books.vertical.fill",
            title: "Unlimited Recipes",
            detail: "Build a lifelong personal cookbook beyond the \(AppConfig.freeRecipeLimit)-recipe free limit."
        ),
        BenefitItem(
            id: "ocr",
            symbol: "doc.text.viewfinder",
            title: "Unlimited Cookbook OCR Scans",
            detail: "Digitize heirloom cards and printed cookbook pages beyond \(AppConfig.freeOCRScanLimit) free scans."
        ),
        BenefitItem(
            id: "icloud",
            symbol: "icloud.fill",
            title: "Private iCloud Sync",
            detail: "Keep your recipes, meal plans, and groceries seamlessly synced across your Apple devices."
        ),
        BenefitItem(
            id: "mealplan",
            symbol: "calendar.badge.plus",
            title: "Weekly Meal Planner & Auto-Merged Groceries",
            detail: "Plan every day of the week and combine ingredients into aisle-sorted lists in one tap."
        ),
        BenefitItem(
            id: "units",
            symbol: "scalemass.fill",
            title: "US ↔ Metric Unit Conversion",
            detail: "Switch any recipe effortlessly between Original, US, and Metric measurements."
        )
    ]

    private var selectedProduct: Product? {
        if let exact = subscriptionManager.products.first(where: { $0.id == selectedProductID }) {
            return exact
        }
        return subscriptionManager.annualProduct ?? subscriptionManager.products.first
    }

    private var isAnnualSelected: Bool {
        selectedProduct?.id == AppConfig.annualProductID
    }

    private var isEligibleForSelectedTrial: Bool {
        isAnnualSelected &&
            subscriptionManager.isEligibleForIntroOffer &&
            selectedProduct?.subscription?.introductoryOffer != nil
    }

    private var primaryButtonTitle: String {
        if isEligibleForSelectedTrial,
           let introOffer = selectedProduct?.subscription?.introductoryOffer {
            return trialCTALabel(for: introOffer)
        }
        return "Subscribe Now"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        headerSection
                        benefitsSection
                        planSelectionSection
                        primaryCTASection
                        legalAndRestoreSection
                    }
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.mutedInk)
                            .frame(width: 30, height: 30)
                            .background(Theme.sand, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
            }
            .task {
                if subscriptionManager.products.isEmpty && !subscriptionManager.isLoadingProducts {
                    await subscriptionManager.loadProducts()
                }
                syncDefaultSelectedProduct()
            }
            .onChange(of: subscriptionManager.products.map(\.id)) { _, _ in
                syncDefaultSelectedProduct()
            }
            .onChange(of: subscriptionManager.isPro) { _, isPro in
                if isPro {
                    dismiss()
                }
            }
            .alert(
                "Subscription Notice",
                isPresented: Binding(
                    get: { subscriptionManager.errorMessage != nil },
                    set: { isPresented in
                        if !isPresented {
                            subscriptionManager.errorMessage = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {
                    subscriptionManager.errorMessage = nil
                }
            } message: {
                Text(subscriptionManager.errorMessage ?? "")
            }
            .alert(
                "Restore Purchases",
                isPresented: Binding(
                    get: { statusNotice != nil },
                    set: { isPresented in
                        if !isPresented {
                            statusNotice = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {
                    statusNotice = nil
                }
            } message: {
                Text(statusNotice ?? "")
            }
        }
        .tint(Theme.terracotta)
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.terracotta.opacity(0.14))
                    .frame(width: 82, height: 82)

                Circle()
                    .fill(Theme.terracotta)
                    .frame(width: 64, height: 64)
                    .shadow(color: Theme.terracotta.opacity(0.28), radius: 10, x: 0, y: 4)

                Image(systemName: "flame.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
            }

            VStack(spacing: 8) {
                Text("HEARTH PRO")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(Theme.terracotta)

                Text("Cook without limits")
                    .font(Theme.editorialTitle(30))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)

                Text("Keep every family recipe, cookbook scan, and weekly plan private on your devices with automatic iCloud sync—no accounts or ads.")
                    .font(Theme.editorialSubheadline(14))
                    .foregroundStyle(Theme.mutedInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            }
        }
    }

    // MARK: - Benefits

    private var benefitsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Self.benefits) { benefit in
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.sand)
                            .frame(width: 34, height: 34)

                        Image(systemName: benefit.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.terracotta)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(benefit.title)
                            .font(Theme.editorialSubheadline(15))
                            .foregroundStyle(Theme.ink)

                        Text(benefit.detail)
                            .font(Theme.editorialCaption())
                            .foregroundStyle(Theme.mutedInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)
                }
            }
        }
        .editorialCard(padding: 16)
    }

    // MARK: - Plan Cards

    private var planSelectionSection: some View {
        VStack(spacing: 12) {
            if subscriptionManager.products.isEmpty && subscriptionManager.isLoadingProducts {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(Theme.terracotta)

                    Text("Loading App Store plans…")
                        .font(Theme.editorialSubheadline(14))
                        .foregroundStyle(Theme.mutedInk)
                }
                .frame(maxWidth: .infinity)
                .editorialCard(padding: 24)
            } else if subscriptionManager.products.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 24))
                        .foregroundStyle(Theme.terracotta)

                    Text("Unable to Load Plans")
                        .font(Theme.editorialHeadline(17))
                        .foregroundStyle(Theme.ink)

                    Text("Check your App Store connection and try loading subscription options again.")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)
                        .multilineTextAlignment(.center)

                    Button("Retry") {
                        Task {
                            await subscriptionManager.loadProducts()
                            syncDefaultSelectedProduct()
                        }
                    }
                    .buttonStyle(SecondarySandButtonStyle())
                }
                .frame(maxWidth: .infinity)
                .editorialCard(padding: 20)
            } else {
                if let annual = subscriptionManager.annualProduct {
                    planCard(for: annual, isAnnual: true)
                }
                if let monthly = subscriptionManager.monthlyProduct {
                    planCard(for: monthly, isAnnual: false)
                }
                // Display any additional configured products gracefully if product IDs expand
                ForEach(
                    subscriptionManager.products.filter {
                        $0.id != AppConfig.annualProductID && $0.id != AppConfig.monthlyProductID
                    },
                    id: \.id
                ) { extraProduct in
                    planCard(for: extraProduct, isAnnual: false)
                }
            }
        }
    }

    private func planCard(for product: Product, isAnnual: Bool) -> some View {
        let isSelected = selectedProduct?.id == product.id
        let periodSuffix = subscriptionPeriodSuffix(for: product.subscription?.subscriptionPeriod)

        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                selectedProductID = product.id
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(isSelected ? Theme.terracotta : Theme.hairline, lineWidth: 2)
                        .frame(width: 22, height: 22)

                    if isSelected {
                        Circle()
                            .fill(Theme.terracotta)
                            .frame(width: 12, height: 12)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(product.displayName.isEmpty ? (isAnnual ? "Annual" : "Monthly") : product.displayName)
                            .font(Theme.editorialHeadline(17))
                            .foregroundStyle(Theme.ink)

                        if isAnnual {
                            Text("Best Value")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Theme.terracotta, in: Capsule())
                        }
                    }

                    Text(planSubtitle(for: product, isAnnual: isAnnual, periodSuffix: periodSuffix))
                        .font(Theme.editorialCaption())
                        .foregroundStyle(isAnnual && subscriptionManager.isEligibleForIntroOffer ? Theme.sage : Theme.mutedInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(product.displayPrice)
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(Theme.ink)

                    if !periodSuffix.isEmpty {
                        Text(periodSuffix)
                            .font(Theme.editorialCaption())
                            .foregroundStyle(Theme.mutedInk)
                    }
                }
            }
            .padding(16)
            .background(
                isSelected ? Theme.card : Theme.card.opacity(0.75),
                in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(isSelected ? Theme.terracotta : Theme.hairline, lineWidth: isSelected ? 2 : 1)
            )
            .shadow(
                color: isSelected ? Theme.terracotta.opacity(0.10) : Color.black.opacity(0.03),
                radius: isSelected ? 10 : 6,
                x: 0,
                y: 3
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Primary CTA

    private var primaryCTASection: some View {
        VStack(spacing: 10) {
            Button {
                purchaseSelectedPlan()
            } label: {
                HStack(spacing: 10) {
                    if subscriptionManager.isPurchasing {
                        ProgressView()
                            .tint(Color(red: 0.99, green: 0.98, blue: 0.96))
                    }
                    Text(subscriptionManager.isPurchasing ? "Processing…" : primaryButtonTitle)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(TerracottaButtonStyle())
            .disabled(
                selectedProduct == nil ||
                subscriptionManager.isPurchasing ||
                subscriptionManager.isLoadingProducts
            )

            if let product = selectedProduct {
                let periodSuffix = subscriptionPeriodSuffix(for: product.subscription?.subscriptionPeriod)
                if isEligibleForSelectedTrial, let introOffer = product.subscription?.introductoryOffer {
                    Text("\(introOfferDurationText(for: introOffer)) free, then \(product.displayPrice)\(periodSuffix.isEmpty ? "" : " \(periodSuffix)"). Cancel anytime.")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)
                        .multilineTextAlignment(.center)
                } else {
                    Text("Billed at \(product.displayPrice)\(periodSuffix.isEmpty ? "" : " \(periodSuffix)"). Cancel anytime in Settings.")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    // MARK: - Legal & Restore (App Store Guideline 3.1.2)

    private var legalAndRestoreSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                Button {
                    restorePurchases()
                } label: {
                    HStack(spacing: 6) {
                        if isRestoring {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(Theme.terracotta)
                        }
                        Text("Restore Purchases")
                    }
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.terracotta)
                }
                .buttonStyle(.plain)
                .disabled(isRestoring || subscriptionManager.isPurchasing)

                Text("·")
                    .foregroundStyle(Theme.mutedInk)

                Link("Privacy Policy", destination: AppConfig.privacyPolicyURL)
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)

                Text("·")
                    .foregroundStyle(Theme.mutedInk)

                Link("Terms of Use", destination: AppConfig.termsOfUseURL)
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
            }

            Text(
                "Payment will be charged to your Apple ID account at confirmation of purchase, or at the end of the free trial period if eligible. Subscriptions automatically renew unless canceled at least 24 hours before the end of the current period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage and cancel your subscription anytime in your Apple ID Account Settings."
            )
            .font(.system(size: 11, weight: .regular))
            .foregroundStyle(Theme.mutedInk.opacity(0.85))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
        }
        .padding(.top, 4)
    }

    // MARK: - Actions & Formatting Helpers

    private func syncDefaultSelectedProduct() {
        if subscriptionManager.products.contains(where: { $0.id == selectedProductID }) {
            return
        }
        if let annual = subscriptionManager.annualProduct {
            selectedProductID = annual.id
        } else if let first = subscriptionManager.products.first {
            selectedProductID = first.id
        }
    }

    private func purchaseSelectedPlan() {
        guard let product = selectedProduct else { return }
        Task {
            let succeeded = await subscriptionManager.purchase(product)
            if succeeded {
                dismiss()
            }
        }
    }

    private func restorePurchases() {
        guard !isRestoring else { return }
        isRestoring = true
        Task {
            await subscriptionManager.restorePurchases()
            isRestoring = false
            if subscriptionManager.isPro {
                dismiss()
            } else if subscriptionManager.errorMessage == nil {
                statusNotice = "No active Hearth Pro subscription was found for this Apple ID."
            }
        }
    }

    private func planSubtitle(for product: Product, isAnnual: Bool, periodSuffix: String) -> String {
        if isAnnual,
           subscriptionManager.isEligibleForIntroOffer,
           let introOffer = product.subscription?.introductoryOffer {
            return "\(introOfferDurationText(for: introOffer)) free trial, then \(product.displayPrice)\(periodSuffix.isEmpty ? "" : " \(periodSuffix)")"
        }
        if isAnnual {
            return "Full access billed annually at \(product.displayPrice)"
        }
        return "Flexible monthly access. Cancel anytime."
    }

    private func subscriptionPeriodSuffix(for period: Product.SubscriptionPeriod?) -> String {
        guard let period else { return "" }
        let unitLabel: String
        switch period.unit {
        case .day:
            unitLabel = period.value == 1 ? "day" : "\(period.value) days"
        case .week:
            unitLabel = period.value == 1 ? "week" : "\(period.value) weeks"
        case .month:
            unitLabel = period.value == 1 ? "month" : "\(period.value) months"
        case .year:
            unitLabel = period.value == 1 ? "year" : "\(period.value) years"
        @unknown default:
            return ""
        }
        return "per \(unitLabel)"
    }

    private func introOfferDurationText(for offer: Product.SubscriptionOffer) -> String {
        let count = offer.period.value
        switch offer.period.unit {
        case .day:
            return count == 1 ? "1-day" : "\(count)-day"
        case .week:
            if count == 1 {
                return "7-day"
            }
            return "\(count)-week"
        case .month:
            return count == 1 ? "1-month" : "\(count)-month"
        case .year:
            return count == 1 ? "1-year" : "\(count)-year"
        @unknown default:
            return "Free"
        }
    }

    private func trialCTALabel(for offer: Product.SubscriptionOffer) -> String {
        let count = offer.period.value
        switch offer.period.unit {
        case .day:
            return "Start \(count)-Day Free Trial"
        case .week:
            return count == 1 ? "Start 7-Day Free Trial" : "Start \(count)-Week Free Trial"
        case .month:
            return count == 1 ? "Start 1-Month Free Trial" : "Start \(count)-Month Free Trial"
        case .year:
            return count == 1 ? "Start 1-Year Free Trial" : "Start \(count)-Year Free Trial"
        @unknown default:
            return "Start Free Trial"
        }
    }
}
