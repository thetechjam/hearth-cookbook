import SwiftUI
import UIKit

struct URLImportSheet: View {
    let initialURL: String?
    let onImportedDraft: (DraftRecipe) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var urlText: String
    @State private var isImporting = false
    @State private var errorMessage: String? = nil
    @State private var hasAutoImported = false
    @FocusState private var isURLFieldFocused: Bool

    init(
        initialURL: String? = nil,
        onImportedDraft: @escaping (DraftRecipe) -> Void
    ) {
        self.initialURL = initialURL
        self.onImportedDraft = onImportedDraft
        _urlText = State(initialValue: initialURL ?? "")
    }

    private var trimmedURL: String {
        urlText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection

                        urlInputCard

                        if let errorMessage {
                            errorBanner(message: errorMessage)
                        }

                        if isImporting {
                            loadingCard
                        }

                        importButton

                        tipsCard
                    }
                    .padding(Theme.pagePadding)
                }
            }
            .navigationTitle("Import from Web")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.mutedInk)
                    .disabled(isImporting)
                }
            }
            .task {
                guard !hasAutoImported else { return }
                hasAutoImported = true

                if let initial = initialURL?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !initial.isEmpty {
                    urlText = initial
                    await performImport()
                }
            }
        }
    }

    // MARK: - Subviews

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Clip a Recipe Link")
                .font(Theme.editorialTitle(26))
                .foregroundStyle(Theme.ink)

            Text("Paste any recipe webpage URL. Hearth extracts the ingredients, directions, and photo without the clutter.")
                .font(Theme.editorialSubheadline(14))
                .foregroundStyle(Theme.mutedInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var urlInputCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("RECIPE WEB ADDRESS")
                .font(Theme.editorialCaption())
                .tracking(0.8)
                .foregroundStyle(Theme.mutedInk)

            HStack(spacing: 10) {
                Image(systemName: "link")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.terracotta)

                TextField("https://example.com/recipe", text: $urlText)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($isURLFieldFocused)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.ink)
                    .disabled(isImporting)
                    .onSubmit {
                        triggerImport()
                    }

                if !urlText.isEmpty && !isImporting {
                    Button {
                        urlText = ""
                        errorMessage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.mutedInk)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear URL")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                Theme.paper,
                in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                    .stroke(isURLFieldFocused ? Theme.terracotta : Theme.hairline, lineWidth: 1)
            )

            Button {
                pasteFromClipboard()
            } label: {
                Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondarySandButtonStyle())
            .disabled(isImporting)
        }
        .editorialCard()
    }

    private var loadingCard: some View {
        HStack(spacing: 14) {
            ProgressView()
                .tint(Theme.terracotta)

            VStack(alignment: .leading, spacing: 2) {
                Text("Reading recipe…")
                    .font(Theme.editorialHeadline(16))
                    .foregroundStyle(Theme.ink)

                Text("Parsing ingredients, instructions, and cooking times.")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
            }

            Spacer(minLength: 0)
        }
        .editorialCard()
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundStyle(Theme.terracotta)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text("Couldn’t Import Recipe")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)

                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            Theme.terracotta.opacity(0.1),
            in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                .stroke(Theme.terracotta.opacity(0.35), lineWidth: 1)
        )
    }

    private var importButton: some View {
        Button {
            triggerImport()
        } label: {
            HStack(spacing: 8) {
                if isImporting {
                    ProgressView()
                        .tint(Color(red: 0.99, green: 0.98, blue: 0.96))
                } else {
                    Image(systemName: "arrow.down.doc")
                }
                Text(isImporting ? "Reading recipe…" : "Import Recipe")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(TerracottaButtonStyle())
        .disabled(trimmedURL.isEmpty || isImporting)
    }

    private var tipsCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.sage)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text("Tip: Clip directly from Safari")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)

                Text("Tap Share on any recipe webpage and choose Hearth to send links straight into your cookbook.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.sand.opacity(0.65),
            in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: - Actions

    private func pasteFromClipboard() {
        if let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !pasted.isEmpty {
            urlText = pasted
            errorMessage = nil
        } else {
            errorMessage = "Your clipboard does not contain a web address."
        }
    }

    private func triggerImport() {
        guard !trimmedURL.isEmpty, !isImporting else { return }
        isURLFieldFocused = false
        Task {
            await performImport()
        }
    }

    private func performImport() async {
        let candidate = trimmedURL
        guard !candidate.isEmpty else { return }

        withAnimation(.easeInOut(duration: 0.2)) {
            isImporting = true
            errorMessage = nil
        }

        do {
            let draft = try await WebRecipeImporter.importRecipe(from: candidate)
            isImporting = false
            dismiss()
            onImportedDraft(draft)
        } catch {
            withAnimation(.easeInOut(duration: 0.2)) {
                isImporting = false
                errorMessage = error.localizedDescription
            }
        }
    }
}
