import SwiftUI

struct CookingIngredientsSheet: View {
    let recipe: Recipe
    let scale: Double
    let preference: MeasurementPreference
    @Binding var checkedIDs: Set<UUID>

    @Environment(\.dismiss) private var dismiss

    init(
        recipe: Recipe,
        scale: Double,
        preference: MeasurementPreference,
        checkedIDs: Binding<Set<UUID>>
    ) {
        self.recipe = recipe
        self.scale = scale
        self.preference = preference
        _checkedIDs = checkedIDs
    }

    private var ingredients: [IngredientItem] {
        recipe.sortedIngredients
    }

    private var scaledServingsLabel: String {
        let scaled = Double(max(1, recipe.servings)) * scale
        let formatted = IngredientParser.formatQuantity(scaled)
        return formatted.isEmpty ? "\(recipe.servings) servings" : "\(formatted) servings"
    }

    private var scaleBadgeLabel: String {
        if abs(scale - 1.0) < 0.01 {
            return "1×"
        }
        let formatted = IngredientParser.formatQuantity(scale)
        return "\(formatted.isEmpty ? String(format: "%.1f", scale) : formatted)×"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                if ingredients.isEmpty {
                    EditorialEmptyStateView(
                        symbol: "basket",
                        title: "No Ingredients Listed",
                        subtitle: "This recipe doesn’t have any ingredients recorded yet."
                    )
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            metadataHeader

                            VStack(spacing: 0) {
                                ForEach(Array(ingredients.enumerated()), id: \.element.id) { index, item in
                                    ingredientRow(item)

                                    if index < ingredients.count - 1 {
                                        Divider()
                                            .overlay(Theme.hairline)
                                            .padding(.leading, 44)
                                    }
                                }
                            }
                            .editorialCard(padding: 6)
                        }
                        .padding(Theme.pagePadding)
                    }
                }
            }
            .navigationTitle("Ingredients")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !checkedIDs.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Reset") {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                checkedIDs.removeAll()
                            }
                        }
                        .foregroundStyle(Theme.mutedInk)
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.terracotta)
                }
            }
        }
    }

    // MARK: - Subviews

    private var metadataHeader: some View {
        HStack(spacing: 8) {
            TagChipView(title: scaledServingsLabel, isSelected: false)

            if abs(scale - 1.0) >= 0.01 {
                TagChipView(title: scaleBadgeLabel, isSelected: true)
            }

            if preference != .original {
                TagChipView(title: preference.displayName, isSelected: false)
            }

            Spacer(minLength: 0)

            Text("\(checkedIDs.count)/\(ingredients.count) ready")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.sage)
        }
    }

    private func ingredientRow(_ item: IngredientItem) -> some View {
        let isChecked = checkedIDs.contains(item.id)
        let amountText = IngredientParser.formatDisplay(
            quantity: item.quantity,
            quantityMax: item.quantityMax,
            unit: item.unit,
            scale: scale,
            preference: preference
        )
        let displayName = item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? item.rawText
            : item.name
        let trimmedNotes = item.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        return Button {
            toggleChecked(item.id)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(isChecked ? Theme.sage : Theme.hairline)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if !amountText.isEmpty {
                            Text(amountText)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(isChecked ? Theme.mutedInk : Theme.terracotta)
                                .strikethrough(isChecked, color: Theme.mutedInk)
                        }

                        Text(displayName)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(isChecked ? Theme.mutedInk : Theme.ink)
                            .strikethrough(isChecked, color: Theme.mutedInk)
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    if !trimmedNotes.isEmpty {
                        Text(trimmedNotes)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.mutedInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }

    // MARK: - Actions

    private func toggleChecked(_ id: UUID) {
        withAnimation(.easeOut(duration: 0.16)) {
            if checkedIDs.contains(id) {
                checkedIDs.remove(id)
            } else {
                checkedIDs.insert(id)
            }
        }
    }
}
