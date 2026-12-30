import SwiftData
import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe
    let onRequestPaywall: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(SubscriptionManager.self) private var subscriptionManager
    @AppStorage(AppConfig.measurementPreferenceKey) private var defaultMeasurementRaw = MeasurementPreference.original.rawValue

    @State private var scale: Double = 1.0
    @State private var activePreference: MeasurementPreference = .original
    @State private var hasInitializedPreference = false
    @State private var checkedIngredientIDs: Set<UUID> = []
    @State private var isShowingCookingMode = false
    @State private var activeSheet: DetailSheet? = nil
    @State private var isShowingDeleteAlert = false
    @State private var mealPlanToastMessage: String? = nil

    private let scaleOptions: [(value: Double, label: String)] = [
        (0.5, "0.5×"),
        (1.0, "1×"),
        (1.5, "1.5×"),
        (2.0, "2×"),
        (3.0, "3×")
    ]

    private enum DetailSheet: Identifiable {
        case edit
        case groceryAdd
        case mealPlan

        var id: String {
            switch self {
            case .edit: return "edit"
            case .groceryAdd: return "groceryAdd"
            case .mealPlan: return "mealPlan"
            }
        }
    }

    init(recipe: Recipe, onRequestPaywall: @escaping () -> Void) {
        self.recipe = recipe
        self.onRequestPaywall = onRequestPaywall
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroHeaderSection
                metadataStripSection

                if !recipe.tags.isEmpty {
                    tagsSection
                }

                ingredientsSection
                instructionsSection

                if !trimmedNotes.isEmpty {
                    notesSection
                }
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(Theme.paper)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            cookingDockBar
        }
        .overlay(alignment: .top) {
            if let mealPlanToastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.sage)
                    Text(mealPlanToastMessage)
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Theme.card, in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(Theme.hairline, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    toggleFavorite()
                } label: {
                    Image(systemName: recipe.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(recipe.isFavorite ? Theme.terracotta : Theme.ink)
                }
                .accessibilityLabel(recipe.isFavorite ? "Remove from Favorites" : "Add to Favorites")

                Menu {
                    Button {
                        toggleFavorite()
                    } label: {
                        Label(
                            recipe.isFavorite ? "Remove Favorite" : "Favorite Recipe",
                            systemImage: recipe.isFavorite ? "heart.slash" : "heart"
                        )
                    }

                    Button {
                        activeSheet = .edit
                    } label: {
                        Label("Edit Recipe", systemImage: "pencil")
                    }

                    Button {
                        activeSheet = .mealPlan
                    } label: {
                        Label("Add to Meal Plan", systemImage: "calendar.badge.plus")
                    }

                    ShareLink(
                        item: formattedShareText,
                        subject: Text(displayTitle)
                    ) {
                        Label("Share Recipe", systemImage: "square.and.arrow.up")
                    }

                    Divider()

                    Button(role: .destructive) {
                        isShowingDeleteAlert = true
                    } label: {
                        Label("Delete Recipe", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(Theme.ink)
                }
                .accessibilityLabel("Recipe Actions")
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .edit:
                RecipeEditorView(existingRecipe: recipe)
            case .groceryAdd:
                GroceryAddFromRecipeSheet(recipe: recipe, scale: scale)
            case .mealPlan:
                AddToMealPlanMiniSheet(
                    recipe: recipe,
                    initialServings: scaledServingsCount
                ) { selectedDate, selectedSlot in
                    showMealPlanConfirmation(date: selectedDate, slot: selectedSlot)
                }
            }
        }
        .fullScreenCover(isPresented: $isShowingCookingMode) {
            CookingModeView(
                recipe: recipe,
                scale: scale,
                preference: activePreference
            )
        }
        .alert("Delete Recipe?", isPresented: $isShowingDeleteAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                deleteRecipe()
            }
        } message: {
            Text("\"\(displayTitle)\" will be permanently removed from your cookbook.")
        }
        .onAppear {
            syncPreferenceOnAppear()
        }
        .onChange(of: defaultMeasurementRaw) { _, newValue in
            guard subscriptionManager.isPro else { return }
            activePreference = MeasurementPreference(rawValue: newValue) ?? .original
        }
        .onChange(of: subscriptionManager.isPro) { _, isPro in
            if !isPro && activePreference != .original {
                activePreference = .original
            }
        }
    }

    // MARK: - Hero & Metadata

    private var heroHeaderSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            RecipeThumbnailView(
                imageData: recipe.imageData,
                title: recipe.title,
                aspectRatio: 16.0 / 10.0
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 8) {
                Text(displayTitle)
                    .font(Theme.editorialTitle(28))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)

                let trimmedSummary = recipe.summary.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedSummary.isEmpty {
                    Text(trimmedSummary)
                        .font(.system(size: 16, weight: .regular, design: .default))
                        .foregroundStyle(Theme.mutedInk)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }

                sourceAttributionView
            }
        }
    }

    @ViewBuilder
    private var sourceAttributionView: some View {
        if let validURL = resolvedSourceURL {
            Link(destination: validURL) {
                HStack(spacing: 5) {
                    Image(systemName: "globe")
                        .font(.system(size: 12, weight: .medium))
                    Text(sourceDisplayLabel(for: validURL))
                        .font(Theme.editorialCaption())
                        .lineLimit(1)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(Theme.terracotta)
                .padding(.top, 2)
            }
        } else if let name = recipe.sourceName?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty {
            HStack(spacing: 5) {
                Image(systemName: "book.closed")
                    .font(.system(size: 12, weight: .medium))
                Text(name)
                    .font(Theme.editorialCaption())
            }
            .foregroundStyle(Theme.mutedInk)
            .padding(.top, 2)
        }
    }

    private var metadataStripSection: some View {
        HStack(spacing: 0) {
            metadataPill(
                label: "Prep",
                value: recipe.prepMinutes > 0 ? Recipe.formatDuration(minutes: recipe.prepMinutes) : "—"
            )
            verticalHairline
            metadataPill(
                label: "Cook",
                value: recipe.cookMinutes > 0 ? Recipe.formatDuration(minutes: recipe.cookMinutes) : "—"
            )
            verticalHairline
            metadataPill(
                label: "Total",
                value: recipe.formattedTotalTime
            )
            verticalHairline
            metadataPill(
                label: "Yield",
                value: "\(scaledServingsDisplay) serv."
            )
        }
        .editorialCard(padding: 12)
    }

    private func metadataPill(label: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .default))
                .tracking(0.6)
                .foregroundStyle(Theme.mutedInk)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .default))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private var verticalHairline: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(width: 1, height: 28)
    }

    private var tagsSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(recipe.tags, id: \.self) { tag in
                    TagChipView(title: tag)
                }
            }
        }
    }

    // MARK: - Ingredients Section

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Ingredients")
                    .font(Theme.editorialHeadline(22))
                    .foregroundStyle(Theme.ink)

                Spacer()

                if !checkedIngredientIDs.isEmpty {
                    Button("Clear (\(checkedIngredientIDs.count))") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            checkedIngredientIDs.removeAll()
                        }
                    }
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.terracotta)
                }
            }

            scaleAndUnitControlsCard

            let items = recipe.sortedIngredients
            if items.isEmpty {
                Text("No ingredients listed yet. Tap Edit to add ingredients.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.mutedInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .editorialCard(padding: 16)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, ingredient in
                        ingredientRow(ingredient)

                        if index < items.count - 1 {
                            Divider()
                                .overlay(Theme.hairline)
                                .padding(.leading, 36)
                        }
                    }
                }
                .editorialCard(padding: 14)

                Button {
                    activeSheet = .groceryAdd
                } label: {
                    Label("Add to Grocery List", systemImage: "cart.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondarySandButtonStyle())
            }
        }
    }

    private var scaleAndUnitControlsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Scale")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
                Spacer()
                Text("Serves \(scaledServingsDisplay)")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.terracotta)
            }

            HStack(spacing: 6) {
                ForEach(scaleOptions, id: \.value) { option in
                    let isSelected = abs(scale - option.value) < 0.001
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            scale = option.value
                        }
                    } label: {
                        Text(option.label)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isSelected ? Color(red: 0.99, green: 0.98, blue: 0.96) : Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? Theme.terracotta : Theme.sand,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            Divider()
                .overlay(Theme.hairline)

            HStack {
                Text("Units")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)

                Spacer()

                HStack(spacing: 4) {
                    ForEach(MeasurementPreference.allCases) { preference in
                        let isSelected = activePreference == preference
                        let isLocked = !subscriptionManager.isPro && preference != .original

                        Button {
                            handleUnitSelection(preference)
                        } label: {
                            HStack(spacing: 4) {
                                Text(preference.displayName)
                                if isLocked {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 9, weight: .semibold))
                                }
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(
                                isSelected
                                    ? Color(red: 0.99, green: 0.98, blue: 0.96)
                                    : (isLocked ? Theme.mutedInk : Theme.ink)
                            )
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Theme.terracotta : Theme.sand,
                                in: Capsule()
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            isLocked
                                ? "\(preference.displayName) units, Pro feature"
                                : "\(preference.displayName) units"
                        )
                    }
                }
            }
        }
        .editorialCard(padding: 14)
    }

    private func ingredientRow(_ ingredient: IngredientItem) -> some View {
        let isChecked = checkedIngredientIDs.contains(ingredient.id)
        let formattedAmount = IngredientParser.formatDisplay(
            quantity: ingredient.quantity,
            quantityMax: ingredient.quantityMax,
            unit: ingredient.unit,
            scale: scale,
            preference: activePreference
        )
        let ingredientName = ingredient.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let ingredientNotes = ingredient.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let fallbackRaw = ingredient.rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        return Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                if isChecked {
                    checkedIngredientIDs.remove(ingredient.id)
                } else {
                    checkedIngredientIDs.insert(ingredient.id)
                }
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(isChecked ? Theme.sage : Theme.mutedInk.opacity(0.45))
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 2) {
                    if !formattedAmount.isEmpty || !ingredientName.isEmpty {
                        ingredientAttributedLine(
                            amount: formattedAmount,
                            name: ingredientName,
                            notes: ingredientNotes,
                            isChecked: isChecked
                        )
                    } else {
                        Text(fallbackRaw)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(isChecked ? Theme.mutedInk : Theme.ink)
                            .strikethrough(isChecked, color: Theme.mutedInk)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(isChecked ? 0.6 : 1.0)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func ingredientAttributedLine(
        amount: String,
        name: String,
        notes: String,
        isChecked: Bool
    ) -> some View {
        let amountText: Text = Text(amount.isEmpty ? "" : amount + (name.isEmpty ? "" : " "))
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(isChecked ? Theme.mutedInk : Theme.terracotta)

        let nameText: Text = Text(name)
            .font(.system(size: 16, weight: .regular))
            .foregroundStyle(isChecked ? Theme.mutedInk : Theme.ink)

        let noteText: Text = Text(notes.isEmpty ? "" : ", \(notes)")
            .font(.system(size: 15, weight: .regular))
            .foregroundStyle(Theme.mutedInk)

        return Text("\(amountText)\(nameText)\(noteText)")
            .strikethrough(isChecked, color: Theme.mutedInk)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Instructions Section

    private var instructionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Instructions")
                .font(Theme.editorialHeadline(22))
                .foregroundStyle(Theme.ink)

            let steps = recipe.sortedSteps
            if steps.isEmpty {
                Text("No instructions added yet. Tap Edit to write your method.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.mutedInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .editorialCard(padding: 16)
            } else {
                VStack(spacing: 12) {
                    ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                        stepCard(number: index + 1, step: step)
                    }
                }
            }
        }
    }

    private func stepCard(number: Int, step: RecipeStep) -> some View {
        let detectedTimers = StepTimerExtractor.extractTimers(from: step.instruction)

        return HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.system(size: 15, weight: .bold, design: .serif))
                .foregroundStyle(Theme.terracotta)
                .frame(width: 30, height: 30)
                .background(Theme.sand, in: Circle())
                .overlay(
                    Circle()
                        .stroke(Theme.hairline, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 10) {
                Text(step.instruction)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)

                if !detectedTimers.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(detectedTimers) { timer in
                                HStack(spacing: 5) {
                                    Image(systemName: "timer")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(timer.label)
                                        .font(Theme.editorialCaption())
                                }
                                .foregroundStyle(Theme.terracotta)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    Theme.terracotta.opacity(0.11),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(Theme.terracotta.opacity(0.24), lineWidth: 1)
                                )
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .editorialCard(padding: 16)
    }

    // MARK: - Notes Section

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Cook's Notes", systemImage: "note.text")
                .font(Theme.editorialHeadline(18))
                .foregroundStyle(Theme.ink)

            Text(trimmedNotes)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Theme.mutedInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .editorialCard(padding: 16)
    }

    // MARK: - Sticky Bottom Cooking CTA

    private var cookingDockBar: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(Theme.hairline)

            Button {
                isShowingCookingMode = true
            } label: {
                Label("Start Cooking", systemImage: "flame.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(TerracottaButtonStyle())
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 12)
            .padding(.bottom, 10)
        }
        .background(Theme.paper.opacity(0.96))
    }

    // MARK: - Helpers & Actions

    private var displayTitle: String {
        let trimmed = recipe.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Recipe" : trimmed
    }

    private var trimmedNotes: String {
        recipe.notes.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var scaledServingsCount: Int {
        max(1, Int((Double(max(1, recipe.servings)) * scale).rounded()))
    }

    private var scaledServingsDisplay: String {
        let exact = Double(max(1, recipe.servings)) * scale
        let formatted = IngredientParser.formatQuantity(exact)
        return formatted.isEmpty ? "\(scaledServingsCount)" : formatted
    }

    private var resolvedSourceURL: URL? {
        guard let raw = recipe.sourceURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }
        if let direct = URL(string: raw),
           let scheme = direct.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           direct.host != nil {
            return direct
        }
        if !raw.contains("://"),
           let prefixed = URL(string: "https://\(raw)"),
           let host = prefixed.host,
           host.contains(".") {
            return prefixed
        }
        return nil
    }

    private func sourceDisplayLabel(for url: URL) -> String {
        if let name = recipe.sourceName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        if let host = url.host {
            return host.replacingOccurrences(of: "^www\\.", with: "", options: .regularExpression)
        }
        return url.absoluteString
    }

    private var formattedShareText: String {
        var lines: [String] = []
        lines.append(displayTitle)

        var metaParts: [String] = []
        if recipe.prepMinutes > 0 {
            metaParts.append("Prep: \(Recipe.formatDuration(minutes: recipe.prepMinutes))")
        }
        if recipe.cookMinutes > 0 {
            metaParts.append("Cook: \(Recipe.formatDuration(minutes: recipe.cookMinutes))")
        }
        metaParts.append("Servings: \(scaledServingsDisplay)")
        lines.append(metaParts.joined(separator: " · "))

        let trimmedSummary = recipe.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSummary.isEmpty {
            lines.append("")
            lines.append(trimmedSummary)
        }

        let ingredients = recipe.sortedIngredients
        if !ingredients.isEmpty {
            lines.append("")
            lines.append("Ingredients:")
            for item in ingredients {
                let amount = IngredientParser.formatDisplay(
                    quantity: item.quantity,
                    quantityMax: item.quantityMax,
                    unit: item.unit,
                    scale: scale,
                    preference: activePreference
                )
                let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                let note = item.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                var line = [amount, name].filter { !$0.isEmpty }.joined(separator: " ")
                if !note.isEmpty {
                    line = line.isEmpty ? note : "\(line), \(note)"
                }
                if line.isEmpty {
                    line = item.rawText
                }
                lines.append("• \(line)")
            }
        }

        let steps = recipe.sortedSteps
        if !steps.isEmpty {
            lines.append("")
            lines.append("Instructions:")
            for (index, step) in steps.enumerated() {
                lines.append("\(index + 1). \(step.instruction)")
            }
        }

        if !trimmedNotes.isEmpty {
            lines.append("")
            lines.append("Notes:")
            lines.append(trimmedNotes)
        }

        if let url = resolvedSourceURL {
            lines.append("")
            lines.append("Source: \(url.absoluteString)")
        }

        return lines.joined(separator: "\n")
    }

    private func syncPreferenceOnAppear() {
        guard !hasInitializedPreference else { return }
        hasInitializedPreference = true
        if subscriptionManager.isPro {
            activePreference = MeasurementPreference(rawValue: defaultMeasurementRaw) ?? .original
        } else {
            activePreference = .original
        }
    }

    private func handleUnitSelection(_ preference: MeasurementPreference) {
        if preference != .original && !subscriptionManager.isPro {
            onRequestPaywall()
            return
        }
        withAnimation(.easeInOut(duration: 0.15)) {
            activePreference = preference
        }
    }

    private func toggleFavorite() {
        withAnimation(.easeInOut(duration: 0.18)) {
            recipe.isFavorite.toggle()
            recipe.updatedAt = Date()
        }
        try? modelContext.save()
    }

    private func deleteRecipe() {
        modelContext.delete(recipe)
        try? modelContext.save()
        dismiss()
    }

    private func showMealPlanConfirmation(date: Date, slot: MealSlot) {
        let dayText = date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        withAnimation(.easeInOut(duration: 0.2)) {
            mealPlanToastMessage = "Added to \(slot.displayName) · \(dayText)"
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.4))
            withAnimation(.easeInOut(duration: 0.25)) {
                mealPlanToastMessage = nil
            }
        }
    }
}

// MARK: - Inline Add to Meal Plan Mini-Sheet

private struct AddToMealPlanMiniSheet: View {
    let recipe: Recipe
    let onAdded: (Date, MealSlot) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var selectedSlot: MealSlot = .dinner
    @State private var servings: Int

    init(
        recipe: Recipe,
        initialServings: Int,
        onAdded: @escaping (Date, MealSlot) -> Void
    ) {
        self.recipe = recipe
        self.onAdded = onAdded
        _servings = State(initialValue: max(1, initialServings))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 12) {
                        RecipeThumbnailView(
                            imageData: recipe.imageData,
                            title: recipe.title,
                            aspectRatio: 1
                        )
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(recipe.title.isEmpty ? "Untitled Recipe" : recipe.title)
                                .font(Theme.editorialHeadline(17))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(2)

                            Text(recipe.formattedTotalTime)
                                .font(Theme.editorialCaption())
                                .foregroundStyle(Theme.mutedInk)
                        }
                        Spacer()
                    }
                    .editorialCard(padding: 12)

                    VStack(alignment: .leading, spacing: 12) {
                        DatePicker(
                            "Date",
                            selection: $selectedDate,
                            displayedComponents: .date
                        )
                        .font(Theme.editorialSubheadline(15))
                        .foregroundStyle(Theme.ink)
                        .tint(Theme.terracotta)

                        Divider()
                            .overlay(Theme.hairline)

                        Text("Meal")
                            .font(Theme.editorialCaption())
                            .foregroundStyle(Theme.mutedInk)

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8)
                            ],
                            spacing: 8
                        ) {
                            ForEach(MealSlot.allCases) { slot in
                                let isSelected = selectedSlot == slot
                                Button {
                                    withAnimation(.easeInOut(duration: 0.15)) {
                                        selectedSlot = slot
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: slot.sfSymbol)
                                            .font(.system(size: 13, weight: .medium))
                                        Text(slot.displayName)
                                            .font(.system(size: 14, weight: .medium))
                                    }
                                    .foregroundStyle(
                                        isSelected ? Color(red: 0.99, green: 0.98, blue: 0.96) : Theme.ink
                                    )
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        isSelected ? Theme.terracotta : Theme.sand,
                                        in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Divider()
                            .overlay(Theme.hairline)

                        Stepper(value: $servings, in: 1...99) {
                            HStack {
                                Text("Servings")
                                    .font(Theme.editorialSubheadline(15))
                                    .foregroundStyle(Theme.ink)
                                Spacer()
                                Text("\(servings)")
                                    .font(Theme.editorialSubheadline(15))
                                    .foregroundStyle(Theme.terracotta)
                            }
                        }
                    }
                    .editorialCard(padding: 16)

                    Button {
                        addMealPlanEntry()
                    } label: {
                        Label("Add to Meal Plan", systemImage: "calendar.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(TerracottaButtonStyle())
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.vertical, 16)
            }
            .background(Theme.paper)
            .navigationTitle("Plan Meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.mutedInk)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .tint(Theme.terracotta)
    }

    private func addMealPlanEntry() {
        let entry = MealPlanEntry(
            date: selectedDate,
            mealSlot: selectedSlot,
            recipeID: recipe.id,
            recipeTitleSnapshot: recipe.title,
            servings: servings
        )
        modelContext.insert(entry)
        try? modelContext.save()
        onAdded(selectedDate, selectedSlot)
        dismiss()
    }
}
