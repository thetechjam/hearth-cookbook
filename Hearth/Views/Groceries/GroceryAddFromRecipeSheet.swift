import SwiftData
import SwiftUI

struct GroceryAddFromRecipeSheet: View {
    let recipe: Recipe
    let scale: Double

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \GroceryItem.createdAt, order: .forward) private var existingItems: [GroceryItem]

    @State private var selectedIDs: Set<UUID> = []
    @State private var hasInitialized = false

    init(recipe: Recipe, scale: Double) {
        self.recipe = recipe
        self.scale = scale
    }

    private var ingredients: [IngredientItem] {
        recipe.sortedIngredients
    }

    private var allSelected: Bool {
        !ingredients.isEmpty && selectedIDs.count == ingredients.count
    }

    private var selectedCount: Int {
        selectedIDs.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                if ingredients.isEmpty {
                    EditorialEmptyStateView(
                        symbol: "list.bullet",
                        title: "No Ingredients Listed",
                        subtitle: "Edit this recipe to add ingredients before sending them to your grocery list."
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            headerRow

                            LazyVStack(spacing: 8) {
                                ForEach(ingredients) { ingredient in
                                    ingredientSelectionRow(ingredient)
                                }
                            }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                        .padding(.vertical, 16)
                    }
                    .safeAreaInset(edge: .bottom) {
                        bottomActionBar
                    }
                }
            }
            .navigationTitle("Add to Groceries")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.terracotta)
                }
            }
            .onAppear {
                if !hasInitialized {
                    selectedIDs = Set(ingredients.map(\.id))
                    hasInitialized = true
                }
            }
        }
        .tint(Theme.terracotta)
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(recipe.title)
                    .font(Theme.editorialHeadline(18))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)

                let scaledServings = max(1, Int((Double(recipe.servings) * scale).rounded()))
                Text(
                    abs(scale - 1.0) > 0.01
                        ? "Scaled to \(IngredientParser.formatQuantity(scale))× (\(scaledServings) servings)"
                        : "\(recipe.servings) \(recipe.servings == 1 ? "serving" : "servings")"
                )
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
            }

            Spacer()

            Button(allSelected ? "Deselect All" : "Select All") {
                withAnimation(.easeOut(duration: 0.16)) {
                    if allSelected {
                        selectedIDs.removeAll()
                    } else {
                        selectedIDs = Set(ingredients.map(\.id))
                    }
                }
            }
            .font(Theme.editorialCaption())
            .foregroundStyle(Theme.terracotta)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Theme.sand, in: Capsule())
            .buttonStyle(.plain)
        }
        .padding(.bottom, 4)
    }

    private func ingredientSelectionRow(_ ingredient: IngredientItem) -> some View {
        let isSelected = selectedIDs.contains(ingredient.id)
        let formattedQty = IngredientParser.formatDisplay(
            quantity: ingredient.quantity,
            quantityMax: ingredient.quantityMax,
            unit: ingredient.unit,
            scale: scale
        )
        let displayName = ingredient.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ingredient.rawText
            : ingredient.name

        return Button {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                if isSelected {
                    selectedIDs.remove(ingredient.id)
                } else {
                    selectedIDs.insert(ingredient.id)
                }
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(isSelected ? Theme.sage : Theme.hairline, lineWidth: 2)
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Circle()
                            .fill(Theme.sage)
                            .frame(width: 24, height: 24)

                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName)
                        .font(Theme.editorialSubheadline(15))
                        .foregroundStyle(isSelected ? Theme.ink : Theme.mutedInk)
                        .multilineTextAlignment(.leading)

                    if let notes = ingredient.notes, !notes.isEmpty {
                        Text(notes)
                            .font(Theme.editorialCaption())
                            .foregroundStyle(Theme.mutedInk)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                if !formattedQty.isEmpty {
                    Text(formattedQty)
                        .font(Theme.editorialCaption())
                        .foregroundStyle(isSelected ? Theme.ink : Theme.mutedInk)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Theme.sand, in: Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                Theme.card,
                in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                    .stroke(isSelected ? Theme.sage.opacity(0.45) : Theme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var bottomActionBar: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(Theme.hairline)

            Button {
                addSelectedToGroceries()
            } label: {
                Text(
                    selectedCount == 1
                        ? "Add 1 Item to Groceries"
                        : "Add \(selectedCount) Items to Groceries"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(TerracottaButtonStyle())
            .disabled(selectedIDs.isEmpty)
            .padding(.horizontal, Theme.pagePadding)
            .padding(.vertical, 14)
        }
        .background(Theme.paper.opacity(0.96))
    }

    private func addSelectedToGroceries() {
        let chosen = ingredients.filter { selectedIDs.contains($0.id) }
        guard !chosen.isEmpty else { return }

        let parsedBatch: [ParsedIngredient] = chosen.map { item in
            let trimmedName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedName = trimmedName.isEmpty ? item.rawText : trimmedName
            return ParsedIngredient(
                rawText: item.rawText.isEmpty ? resolvedName : item.rawText,
                quantity: item.quantity.map { $0 * scale },
                quantityMax: item.quantityMax.map { $0 * scale },
                unit: item.unit,
                name: resolvedName,
                notes: item.notes
            )
        }

        let actions = GroceryClassifier.mergeIngredients(
            parsedBatch,
            sourceRecipeTitle: recipe.title,
            into: existingItems
        )

        for action in actions {
            switch action {
            case let .updateExisting(existingItem, newQuantity, newUnit, appendedSource):
                existingItem.quantity = newQuantity
                existingItem.unit = newUnit
                existingItem.sourceRecipeTitle = appendedSource
            case let .insertNew(name, quantity, unit, aisle, sourceRecipeTitle):
                let newItem = GroceryItem(
                    name: name,
                    quantity: quantity,
                    unit: unit,
                    aisle: aisle,
                    isChecked: false,
                    sourceRecipeTitle: sourceRecipeTitle
                )
                modelContext.insert(newItem)
            }
        }

        try? modelContext.save()
        dismiss()
    }
}
