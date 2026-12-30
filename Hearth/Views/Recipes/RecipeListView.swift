import SwiftData
import SwiftUI

struct RecipeListView: View {
    @Binding var pendingImportURL: String?
    let onRequestPaywall: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(SubscriptionManager.self) private var subscriptionManager
    @Query(sort: \Recipe.createdAt, order: .reverse) private var recipes: [Recipe]

    @State private var searchText: String = ""
    @State private var selectedFilter: RecipeFilter = .all
    @State private var sortOption: RecipeSortOption = .newest
    @State private var activeSheet: ActiveSheet? = nil
    @State private var queuedDraft: DraftRecipe? = nil

    private enum RecipeFilter: Hashable {
        case all
        case favorites
        case quick
        case tag(String)
    }

    private enum ActiveSheet: Identifiable {
        case urlImport(initialURL: String?)
        case scanner
        case pasteText
        case editor(draft: DraftRecipe?)

        var id: String {
            switch self {
            case .urlImport(let url):
                return "urlImport_\(url ?? "empty")"
            case .scanner:
                return "scanner"
            case .pasteText:
                return "pasteText"
            case .editor(let draft):
                return "editor_\(draft?.id.uuidString ?? "blank")"
            }
        }
    }

    private let gridColumns: [GridItem] = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    init(
        pendingImportURL: Binding<String?>,
        onRequestPaywall: @escaping () -> Void
    ) {
        self._pendingImportURL = pendingImportURL
        self.onRequestPaywall = onRequestPaywall
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    editorialHeader
                    filterChipBar

                    if recipes.isEmpty {
                        EditorialEmptyStateView(
                            symbol: "book.closed",
                            title: "Your Cookbook Awaits",
                            subtitle: "Clip recipes from any website, scan a cookbook page, or jot down a family favorite.",
                            actionTitle: "Add Your First Recipe"
                        ) {
                            presentAddAction(.editor(draft: nil))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                    } else if filteredRecipes.isEmpty {
                        EditorialEmptyStateView(
                            symbol: "magnifyingglass",
                            title: "No Matching Recipes",
                            subtitle: "Try a different search term or clear your active filter.",
                            actionTitle: "Reset Filters"
                        ) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                searchText = ""
                                selectedFilter = .all
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 20)
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 14) {
                            ForEach(filteredRecipes) { recipe in
                                NavigationLink {
                                    RecipeDetailView(
                                        recipe: recipe,
                                        onRequestPaywall: onRequestPaywall
                                    )
                                } label: {
                                    RecipeCardView(recipe: recipe) {
                                        toggleFavorite(recipe)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Theme.paper)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .automatic),
                prompt: "Search recipes, ingredients, or tags"
            )
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    sortMenu
                    addRecipeMenu
                }
            }
            .sheet(item: $activeSheet, onDismiss: handleSheetDismiss) { sheet in
                switch sheet {
                case .urlImport(let initialURL):
                    URLImportSheet(initialURL: initialURL) { draft in
                        enqueueDraftForEditor(draft)
                    }
                case .scanner:
                    CookbookScannerSheet(
                        onImportedDraft: { draft in
                            enqueueDraftForEditor(draft)
                        },
                        onRequestPaywall: onRequestPaywall
                    )
                case .pasteText:
                    PasteTextImportSheet { draft in
                        enqueueDraftForEditor(draft)
                    }
                case .editor(let draft):
                    RecipeEditorView(draft: draft)
                }
            }
            .onAppear {
                consumePendingImportURLIfNeeded()
            }
            .task {
                consumePendingImportURLIfNeeded()
            }
            .onChange(of: pendingImportURL) { _, _ in
                consumePendingImportURLIfNeeded()
            }
        }
        .tint(Theme.terracotta)
    }

    // MARK: - Editorial Header & Filters

    private var editorialHeader: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("My Cookbook")
                    .font(Theme.editorialTitle(30))
                    .foregroundStyle(Theme.ink)

                Text(recipeCountSubtitle)
                    .font(Theme.editorialSubheadline(14))
                    .foregroundStyle(Theme.mutedInk)
            }

            Spacer()

            if !subscriptionManager.isPro {
                let atLimit = !subscriptionManager.canSaveNewRecipe(currentCount: recipes.count)
                Button(action: onRequestPaywall) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .semibold))
                        Text("\(recipes.count) / \(AppConfig.freeRecipeLimit) free")
                            .font(Theme.editorialCaption())
                    }
                    .foregroundStyle(atLimit ? Theme.terracotta : Theme.mutedInk)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        atLimit ? Theme.terracotta.opacity(0.12) : Theme.sand,
                        in: Capsule()
                    )
                    .overlay(
                        Capsule()
                            .stroke(atLimit ? Theme.terracotta.opacity(0.35) : Theme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(recipes.count) of \(AppConfig.freeRecipeLimit) free recipes used. Upgrade to Hearth Pro.")
            }
        }
        .padding(.horizontal, Theme.pagePadding)
    }

    private var filterChipBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                TagChipView(
                    title: "All",
                    isSelected: selectedFilter == .all
                ) {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedFilter = .all
                    }
                }

                TagChipView(
                    title: "Favorites",
                    isSelected: selectedFilter == .favorites
                ) {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedFilter = .favorites
                    }
                }

                TagChipView(
                    title: "Quick (<30m)",
                    isSelected: selectedFilter == .quick
                ) {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedFilter = .quick
                    }
                }

                ForEach(availableTags, id: \.self) { tag in
                    TagChipView(
                        title: tag,
                        isSelected: selectedFilter == .tag(tag)
                    ) {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selectedFilter = .tag(tag)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Toolbar Menus

    private var sortMenu: some View {
        Menu {
            ForEach(RecipeSortOption.allCases) { option in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        sortOption = option
                    }
                } label: {
                    if sortOption == option {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Label(option.displayName, systemImage: option.sfSymbol)
                    }
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.ink)
        }
        .accessibilityLabel("Sort Recipes")
    }

    private var addRecipeMenu: some View {
        Menu {
            Button {
                presentAddAction(.urlImport(initialURL: nil))
            } label: {
                Label("Clip from Website", systemImage: "globe")
            }

            Button {
                presentAddAction(.scanner)
            } label: {
                Label("Scan Cookbook Page", systemImage: "doc.viewfinder")
            }

            Button {
                presentAddAction(.pasteText)
            } label: {
                Label("Paste Recipe Text", systemImage: "doc.on.clipboard")
            }

            Divider()

            Button {
                presentAddAction(.editor(draft: nil))
            } label: {
                Label("New Blank Recipe", systemImage: "square.and.pencil")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.terracotta)
        }
        .accessibilityLabel("Add Recipe")
    }

    // MARK: - Filtering, Sorting & Data

    private var recipeCountSubtitle: String {
        if filteredRecipes.count == recipes.count {
            return "\(recipes.count) \(recipes.count == 1 ? "recipe" : "recipes")"
        }
        return "Showing \(filteredRecipes.count) of \(recipes.count) recipes"
    }

    private var availableTags: [String] {
        var seen = Set<String>()
        var collected: [String] = []
        for recipe in recipes {
            for tag in recipe.tags {
                let key = tag.lowercased()
                if seen.insert(key).inserted {
                    collected.append(tag)
                }
            }
        }
        return collected.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var filteredRecipes: [Recipe] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let matching = recipes.filter { recipe in
            if !matchesSelectedFilter(recipe) {
                return false
            }
            guard !query.isEmpty else { return true }
            return matchesSearch(recipe, query: query)
        }

        return matching.sorted(by: sortComparator)
    }

    private func matchesSelectedFilter(_ recipe: Recipe) -> Bool {
        switch selectedFilter {
        case .all:
            return true
        case .favorites:
            return recipe.isFavorite
        case .quick:
            return recipe.totalMinutes > 0 && recipe.totalMinutes < 30
        case .tag(let selectedTag):
            return recipe.tags.contains {
                $0.caseInsensitiveCompare(selectedTag) == .orderedSame
            }
        }
    }

    private func matchesSearch(_ recipe: Recipe, query: String) -> Bool {
        if recipe.title.lowercased().contains(query) {
            return true
        }
        if recipe.summary.lowercased().contains(query) {
            return true
        }
        if recipe.tags.contains(where: { $0.lowercased().contains(query) }) {
            return true
        }
        if let ingredients = recipe.ingredients {
            for ingredient in ingredients {
                if ingredient.name.lowercased().contains(query)
                    || ingredient.rawText.lowercased().contains(query) {
                    return true
                }
            }
        }
        return false
    }

    private func sortComparator(_ lhs: Recipe, _ rhs: Recipe) -> Bool {
        switch sortOption {
        case .newest:
            return lhs.createdAt > rhs.createdAt
        case .alphabetical:
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        case .quickest:
            let lhsMinutes = lhs.totalMinutes > 0 ? lhs.totalMinutes : Int.max
            let rhsMinutes = rhs.totalMinutes > 0 ? rhs.totalMinutes : Int.max
            if lhsMinutes != rhsMinutes {
                return lhsMinutes < rhsMinutes
            }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        case .favoritesFirst:
            if lhs.isFavorite != rhs.isFavorite {
                return lhs.isFavorite
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    // MARK: - Actions & Sheet Coordination

    private func presentAddAction(_ targetSheet: ActiveSheet) {
        guard subscriptionManager.canSaveNewRecipe(currentCount: recipes.count) else {
            onRequestPaywall()
            return
        }
        activeSheet = targetSheet
    }

    private func enqueueDraftForEditor(_ draft: DraftRecipe) {
        queuedDraft = draft
        if activeSheet != nil {
            activeSheet = nil
        } else {
            presentQueuedDraftIfNeeded()
        }
    }

    private func handleSheetDismiss() {
        presentQueuedDraftIfNeeded()
    }

    private func presentQueuedDraftIfNeeded() {
        guard let draft = queuedDraft else { return }
        queuedDraft = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            activeSheet = .editor(draft: draft)
        }
    }

    private func consumePendingImportURLIfNeeded() {
        guard let rawURL = pendingImportURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawURL.isEmpty else {
            return
        }
        pendingImportURL = nil

        guard subscriptionManager.canSaveNewRecipe(currentCount: recipes.count) else {
            onRequestPaywall()
            return
        }

        if activeSheet != nil {
            activeSheet = nil
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                activeSheet = .urlImport(initialURL: rawURL)
            }
        } else {
            activeSheet = .urlImport(initialURL: rawURL)
        }
    }

    private func toggleFavorite(_ recipe: Recipe) {
        withAnimation(.easeInOut(duration: 0.16)) {
            recipe.isFavorite.toggle()
            recipe.updatedAt = Date()
        }
        try? modelContext.save()
    }
}
