import SwiftUI

struct RecipeCardView: View {
    let recipe: Recipe
    let onToggleFavorite: () -> Void

    init(recipe: Recipe, onToggleFavorite: @escaping () -> Void) {
        self.recipe = recipe
        self.onToggleFavorite = onToggleFavorite
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                RecipeThumbnailView(
                    imageData: recipe.imageData,
                    title: recipe.title,
                    aspectRatio: 4.0 / 3.0
                )

                Button(action: onToggleFavorite) {
                    Image(systemName: recipe.isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(recipe.isFavorite ? Theme.terracotta : Theme.ink)
                        .frame(width: 32, height: 32)
                        .background(
                            Theme.card.opacity(0.92),
                            in: Circle()
                        )
                        .overlay(
                            Circle()
                                .stroke(Theme.hairline.opacity(0.9), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
                }
                .buttonStyle(.plain)
                .padding(8)
                .accessibilityLabel(recipe.isFavorite ? "Remove from Favorites" : "Add to Favorites")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(displayTitle)
                    .font(Theme.editorialHeadline(16))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)

                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.system(size: 11, weight: .medium))
                        Text(recipe.formattedTotalTime)
                            .lineLimit(1)
                    }

                    Text("·")
                        .accessibilityHidden(true)

                    HStack(spacing: 4) {
                        Image(systemName: "person.2")
                            .font(.system(size: 11, weight: .medium))
                        Text("\(recipe.servings)")
                            .lineLimit(1)
                    }
                }
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
            }
            .padding(12)
        }
        .background(
            Theme.card,
            in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
        .accessibilityElement(children: .combine)
    }

    private var displayTitle: String {
        let trimmed = recipe.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Recipe" : trimmed
    }
}
