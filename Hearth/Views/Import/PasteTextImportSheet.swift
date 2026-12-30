import SwiftUI
import UIKit

struct PasteTextImportSheet: View {
    let onImportedDraft: (DraftRecipe) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var rawText = ""
    @State private var clipboardNotice: String? = nil
    @FocusState private var isEditorFocused: Bool

    init(onImportedDraft: @escaping (DraftRecipe) -> Void) {
        self.onImportedDraft = onImportedDraft
    }

    private var trimmedText: String {
        rawText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 16) {
                    headerSection

                    editorCard

                    if let clipboardNotice {
                        Text(clipboardNotice)
                            .font(Theme.editorialCaption())
                            .foregroundStyle(Theme.terracotta)
                            .padding(.horizontal, 4)
                    }

                    actionButtons
                }
                .padding(Theme.pagePadding)
            }
            .navigationTitle("Paste Recipe Text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.mutedInk)
                }

                if !rawText.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Clear") {
                            rawText = ""
                            clipboardNotice = nil
                        }
                        .foregroundStyle(Theme.terracotta)
                    }
                }
            }
        }
    }

    // MARK: - Subviews

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Import from Notes or Messages")
                .font(Theme.editorialTitle(24))
                .foregroundStyle(Theme.ink)

            Text("Paste any recipe from Apple Notes, emails, or texts. Hearth automatically separates ingredients, steps, and cooking times.")
                .font(Theme.editorialSubheadline(14))
                .foregroundStyle(Theme.mutedInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var editorCard: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $rawText)
                .scrollContentBackground(.hidden)
                .focused($isEditorFocused)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Theme.ink)
                .padding(12)
                .frame(minHeight: 220, maxHeight: .infinity)

            if rawText.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Example:")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)

                    Text("Roast Garlic Tomato Soup\nServes 4 | Prep: 15 min | Cook: 35 min\n\nIngredients\n2 lbs ripe Roma tomatoes\n4 cloves garlic\n2 tbsp olive oil\n\nDirections\n1. Roast tomatoes and garlic at 400°F for 30 minutes.\n2. Blend until silky and season to taste.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.mutedInk.opacity(0.65))
                        .lineSpacing(3)
                }
                .padding(18)
                .allowsHitTesting(false)
            }
        }
        .background(
            Theme.card,
            in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .stroke(isEditorFocused ? Theme.terracotta : Theme.hairline, lineWidth: 1)
        )
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                pasteFromClipboard()
            } label: {
                Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondarySandButtonStyle())

            Button {
                parseAndContinue()
            } label: {
                Label("Parse Recipe", systemImage: "text.badge.checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(TerracottaButtonStyle())
            .disabled(trimmedText.isEmpty)
        }
    }

    // MARK: - Actions

    private func pasteFromClipboard() {
        if let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !pasted.isEmpty {
            rawText = pasted
            clipboardNotice = nil
            isEditorFocused = false
        } else {
            clipboardNotice = "Your clipboard is currently empty."
        }
    }

    private func parseAndContinue() {
        let textToParse = trimmedText
        guard !textToParse.isEmpty else { return }

        let draft = RecipeTextParser.parse(text: textToParse, source: .pastedText)
        dismiss()
        onImportedDraft(draft)
    }
}
