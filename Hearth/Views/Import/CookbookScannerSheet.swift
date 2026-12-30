import PhotosUI
import SwiftUI
import UIKit
import VisionKit

struct CookbookScannerSheet: View {
    let onImportedDraft: (DraftRecipe) -> Void
    let onRequestPaywall: () -> Void

    @Environment(SubscriptionManager.self) private var subscriptionManager
    @Environment(\.dismiss) private var dismiss

    @State private var isPresentingCameraScanner = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var isProcessing = false
    @State private var processingPageCount = 0
    @State private var errorMessage: String? = nil
    @State private var isShowingErrorAlert = false

    init(
        onImportedDraft: @escaping (DraftRecipe) -> Void,
        onRequestPaywall: @escaping () -> Void
    ) {
        self.onImportedDraft = onImportedDraft
        self.onRequestPaywall = onRequestPaywall
    }

    private var isCameraScanSupported: Bool {
        VNDocumentCameraViewController.isSupported
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection

                        if !subscriptionManager.isPro {
                            allowancePillButton
                        }

                        if !subscriptionManager.canUseOCRScan() {
                            upgradeNoticeCard
                        }

                        cameraScanCard

                        photoLibraryCard

                        privacyNote
                    }
                    .padding(Theme.pagePadding)
                }

                if isProcessing {
                    processingOverlay
                }
            }
            .navigationTitle("Cookbook Scanner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.mutedInk)
                    .disabled(isProcessing)
                }
            }
            .fullScreenCover(isPresented: $isPresentingCameraScanner) {
                DocumentScannerRepresentable(
                    onScanCompleted: { images in
                        isPresentingCameraScanner = false
                        Task {
                            await runOCR(on: images)
                        }
                    },
                    onCancel: {
                        isPresentingCameraScanner = false
                    },
                    onError: { error in
                        isPresentingCameraScanner = false
                        presentError(error.localizedDescription)
                    }
                )
                .ignoresSafeArea()
            }
            .onChange(of: selectedPhotoItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                let picked = newItems
                selectedPhotoItems = []
                Task {
                    await handlePickedPhotos(picked)
                }
            }
            .alert("Unable to Scan Recipe", isPresented: $isShowingErrorAlert) {
                Button("OK", role: .cancel) {
                    errorMessage = nil
                }
            } message: {
                Text(errorMessage ?? "Please try again with a clearer photo.")
            }
        }
    }

    // MARK: - Subviews

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Scan Printed Recipes")
                .font(Theme.editorialTitle(26))
                .foregroundStyle(Theme.ink)

            Text("Turn cookbook pages, index cards, or magazine clippings into clean, structured recipes using private on-device OCR.")
                .font(Theme.editorialSubheadline(14))
                .foregroundStyle(Theme.mutedInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var allowancePillButton: some View {
        Button {
            openPaywall()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: subscriptionManager.remainingFreeOCRScans > 0 ? "sparkles" : "lock.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.terracotta)

                Text("\(subscriptionManager.remainingFreeOCRScans) of \(AppConfig.freeOCRScanLimit) free scans left")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.ink)

                Spacer(minLength: 8)

                Text("Upgrade")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.terracotta)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.terracotta)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Theme.sand,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .stroke(Theme.terracotta.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isProcessing)
    }

    private var upgradeNoticeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "book.closed.fill")
                    .foregroundStyle(Theme.terracotta)

                Text("Free Scan Allowance Reached")
                    .font(Theme.editorialHeadline(17))
                    .foregroundStyle(Theme.ink)
            }

            Text("Unlock unlimited multi-page cookbook scanning and unlimited saved recipes with Hearth Pro.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.mutedInk)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                openPaywall()
            } label: {
                Text("Unlock Unlimited Scans")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(TerracottaButtonStyle())
            .padding(.top, 2)
        }
        .editorialCard()
    }

    private var cameraScanCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.sand)
                        .frame(width: 44, height: 44)

                    Image(systemName: "doc.viewfinder")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(isCameraScanSupported ? Theme.terracotta : Theme.mutedInk)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Camera Document Scanner")
                        .font(Theme.editorialHeadline(17))
                        .foregroundStyle(Theme.ink)

                    Text("Automatically crops and flattens one or more cookbook pages.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.mutedInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                handleCameraScanTapped()
            } label: {
                Label("Scan Cookbook Pages with Camera", systemImage: "camera")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(TerracottaButtonStyle())
            .disabled(!isCameraScanSupported || isProcessing)

            if !isCameraScanSupported {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.mutedInk)
                        .padding(.top, 1)

                    Text("Camera scanning isn’t available on this device or iOS Simulator. Choose a recipe photo from your Photo Library below instead.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.mutedInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .editorialCard()
    }

    private var photoLibraryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.sand)
                        .frame(width: 44, height: 44)

                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(Theme.sage)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Import from Photos")
                        .font(Theme.editorialHeadline(17))
                        .foregroundStyle(Theme.ink)

                    Text("Select up to 5 pages of a recipe from your Photo Library.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.mutedInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if subscriptionManager.canUseOCRScan() {
                PhotosPicker(
                    selection: $selectedPhotoItems,
                    maxSelectionCount: 5,
                    matching: .images
                ) {
                    Label("Choose Recipe Photo from Library", systemImage: "photo.stack")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(
                            Theme.sand,
                            in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                                .stroke(Theme.hairline, lineWidth: 1)
                        )
                }
                .disabled(isProcessing)
            } else {
                Button {
                    openPaywall()
                } label: {
                    Label("Choose Recipe Photo from Library", systemImage: "photo.stack")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondarySandButtonStyle())
                .disabled(isProcessing)
            }
        }
        .editorialCard()
    }

    private var privacyNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.shield")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.sage)
                .padding(.top, 1)

            Text("100% on-device recognition powered by Apple Vision. Your cookbook photos never leave your iPhone.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.mutedInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    private var processingOverlay: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(Theme.terracotta)

                Text(processingPageCount > 1 ? "Reading \(processingPageCount) Pages…" : "Reading Cookbook Page…")
                    .font(Theme.editorialHeadline(18))
                    .foregroundStyle(Theme.ink)

                Text("Recognizing text and organizing ingredients & steps.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.mutedInk)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: 290)
            .editorialCard(padding: 0)
        }
        .transition(.opacity)
    }

    // MARK: - Actions

    private func openPaywall() {
        dismiss()
        onRequestPaywall()
    }

    private func handleCameraScanTapped() {
        guard subscriptionManager.canUseOCRScan() else {
            openPaywall()
            return
        }
        guard isCameraScanSupported else { return }
        isPresentingCameraScanner = true
    }

    private func handlePickedPhotos(_ items: [PhotosPickerItem]) async {
        guard subscriptionManager.canUseOCRScan() else {
            openPaywall()
            return
        }

        withAnimation(.easeInOut(duration: 0.2)) {
            isProcessing = true
            processingPageCount = items.count
        }

        var loadedImages: [UIImage] = []
        loadedImages.reserveCapacity(items.count)

        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                loadedImages.append(image)
            }
        }

        guard !loadedImages.isEmpty else {
            withAnimation(.easeInOut(duration: 0.2)) {
                isProcessing = false
            }
            presentError("Could not load the selected photo. Please try another image.")
            return
        }

        await runOCR(on: loadedImages)
    }

    private func runOCR(on images: [UIImage]) async {
        guard subscriptionManager.canUseOCRScan() else {
            isProcessing = false
            openPaywall()
            return
        }

        withAnimation(.easeInOut(duration: 0.2)) {
            isProcessing = true
            processingPageCount = images.count
        }

        do {
            let draft = try await CookbookOCRService.recognizeAndParse(images: images)
            subscriptionManager.recordOCRScanUsage()
            isProcessing = false
            dismiss()
            onImportedDraft(draft)
        } catch {
            withAnimation(.easeInOut(duration: 0.2)) {
                isProcessing = false
            }
            presentError(error.localizedDescription)
        }
    }

    private func presentError(_ message: String) {
        errorMessage = message
        isShowingErrorAlert = true
    }
}
