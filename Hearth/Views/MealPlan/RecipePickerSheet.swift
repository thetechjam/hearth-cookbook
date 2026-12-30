import SwiftData
import SwiftUI

struct RecipePickerSheet: View {
    let date: Date
    let slot: MealSlot
    let onSelect: (Recipe) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Recipe.updatedAt, order: .reverse) private var recipes: [Recipe]

    @State private var searchText = ""

    init(date: Date, slot: MealSlot, onSelect: @escaping (Recipe) -> Void) {
        self.date = date
        self.slot = slot
        self.onSelect = onSelect
    }

    private var filteredRecipes: [Recipe] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return recipes }
        return recipes.filter { recipe in
            recipe.title.localizedCaseInsensitiveContains(query) ||
            recipe.summary.localizedCaseInsensitiveContains(query) ||
            recipe.tags.contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                if recipes.isEmpty {
                    EditorialEmptyStateView(
                        symbol: "book.closed",
                        title: "No Recipes Yet",
                        subtitle: "Save or import recipes in your cookbook first, then choose them here to plan your meals."
                    )
                } else if filteredRecipes.isEmpty {
                    EditorialEmptyStateView(
                        symbol: "magnifyingglass",
                        title: "No Matching Recipes",
                        subtitle: "Try searching by another dish name or tag."
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            slotBanner

                            ForEach(filteredRecipes) { recipe in
                                Button {
                                    onSelect(recipe)
                                    dismiss()
                                } label: {
                                    recipeRow(recipe)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                        .padding(.vertical, 16)
                    }
                }
            }
            .navigationTitle("Add to \(slot.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search recipes or tags"
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.terracotta)
                }
            }
        }
        .tint(Theme.terracotta)
    }

    private var slotBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: slot.sfSymbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.terracotta)

            Text("\(slot.displayName) · \(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.sand, in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func recipeRow(_ recipe: Recipe) -> some View {
        HStack(spacing: 14) {
            RecipeThumbnailView(imageData: recipe.imageData, title: recipe.title)
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                        .stroke(Theme.hairline, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 6) {
                Text(recipe.title)
                    .font(Theme.editorialHeadline(17))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 12) {
                    Label(recipe.formattedTotalTime, systemImage: "clock")
                    Label(
                        recipe.servings == 1 ? "1 serving" : "\(recipe.servings) servings",
                        systemImage: "person.2"
                    )
                }
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            Image(systemName: "plus.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(Theme.terracotta)
        }
        .editorialCard(padding: 12)
    }
}
