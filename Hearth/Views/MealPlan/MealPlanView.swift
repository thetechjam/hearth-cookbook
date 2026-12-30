import SwiftData
import SwiftUI

struct MealPlanView: View {
    let onRequestPaywall: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(SubscriptionManager.self) private var subscriptionManager

    @Query(sort: \MealPlanEntry.date, order: .forward) private var entries: [MealPlanEntry]
    @Query(sort: \Recipe.title, order: .forward) private var recipes: [Recipe]
    @Query(sort: \GroceryItem.createdAt, order: .forward) private var existingGroceryItems: [GroceryItem]

    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var weekStartDate: Date = MealPlanView.startOfWeek(for: Date())
    @State private var activePickerSlot: MealSlot? = nil
    @State private var syncAlertTitle = ""
    @State private var syncAlertMessage = ""
    @State private var showSyncAlert = false

    private let calendar = Calendar.current

    init(onRequestPaywall: @escaping () -> Void) {
        self.onRequestPaywall = onRequestPaywall
    }

    private static func startOfWeek(for date: Date) -> Date {
        let cal = Calendar.current
        let normalized = cal.startOfDay(for: date)
        if let interval = cal.dateInterval(of: .weekOfYear, for: normalized) {
            return cal.startOfDay(for: interval.start)
        }
        return normalized
    }

    private var weekDates: [Date] {
        (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: weekStartDate)
                .map { calendar.startOfDay(for: $0) }
        }
    }

    private var weekRangeLabel: String {
        guard let first = weekDates.first, let last = weekDates.last else { return "" }
        let startText = first.formatted(.dateTime.month(.abbreviated).day())
        let endText = last.formatted(.dateTime.month(.abbreviated).day())
        return "\(startText) – \(endText)"
    }

    private var isSelectedDateToday: Bool {
        calendar.isDateInToday(selectedDate)
    }

    private var canEditSelectedDate: Bool {
        subscriptionManager.isPro || isSelectedDateToday
    }

    private var recipesByID: [UUID: Recipe] {
        Dictionary(recipes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var weekEntries: [MealPlanEntry] {
        guard let first = weekDates.first,
              let endExclusive = calendar.date(byAdding: .day, value: 7, to: first) else {
            return []
        }
        return entries.filter { entry in
            let day = calendar.startOfDay(for: entry.date)
            return day >= first && day < endExclusive
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                List {
                    Section {
                        weekPickerCard
                            .listRowInsets(EdgeInsets(top: 12, leading: Theme.pagePadding, bottom: 8, trailing: Theme.pagePadding))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        addWeekToGroceryCard
                            .listRowInsets(EdgeInsets(top: 4, leading: Theme.pagePadding, bottom: 8, trailing: Theme.pagePadding))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        if !canEditSelectedDate {
                            proDateLockBanner
                                .listRowInsets(EdgeInsets(top: 4, leading: Theme.pagePadding, bottom: 8, trailing: Theme.pagePadding))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                        }
                    }

                    ForEach(MealSlot.allCases) { slot in
                        let slotEntries = entriesFor(date: selectedDate, slot: slot)

                        Section {
                            if slotEntries.isEmpty {
                                emptySlotRow(slot: slot)
                                    .listRowInsets(EdgeInsets(top: 4, leading: Theme.pagePadding, bottom: 10, trailing: Theme.pagePadding))
                                    .listRowBackground(Color.clear)
                                    .listRowSeparator(.hidden)
                            } else {
                                ForEach(slotEntries) { entry in
                                    plannedEntryCard(entry)
                                        .listRowInsets(EdgeInsets(top: 4, leading: Theme.pagePadding, bottom: 6, trailing: Theme.pagePadding))
                                        .listRowBackground(Color.clear)
                                        .listRowSeparator(.hidden)
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            if canEditSelectedDate {
                                                Button(role: .destructive) {
                                                    deleteEntry(entry)
                                                } label: {
                                                    Label("Remove", systemImage: "trash")
                                                }
                                            }
                                        }
                                }
                            }
                        } header: {
                            slotSectionHeader(slot: slot, count: slotEntries.count)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Meal Plan")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !isSelectedDateToday {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Today") {
                            jumpToToday()
                        }
                        .font(Theme.editorialSubheadline(14))
                        .foregroundStyle(Theme.terracotta)
                    }
                }
            }
            .sheet(item: $activePickerSlot) { slot in
                RecipePickerSheet(date: selectedDate, slot: slot) { recipe in
                    addMealPlanEntry(recipe: recipe, slot: slot)
                }
            }
            .alert(syncAlertTitle, isPresented: $showSyncAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(syncAlertMessage)
            }
        }
        .tint(Theme.terracotta)
    }

    // MARK: - Week Picker

    private var weekPickerCard: some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    shiftWeek(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 34, height: 34)
                        .background(Theme.sand, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Previous week")

                Spacer()

                VStack(spacing: 2) {
                    Text(weekRangeLabel)
                        .font(Theme.editorialHeadline(17))
                        .foregroundStyle(Theme.ink)

                    Text(selectedDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)
                }

                Spacer()

                Button {
                    shiftWeek(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 34, height: 34)
                        .background(Theme.sand, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Next week")
            }

            HStack(spacing: 6) {
                ForEach(weekDates, id: \.self) { day in
                    dayPill(for: day)
                }
            }
        }
        .editorialCard(padding: 14)
    }

    private func dayPill(for date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(date)
        let hasMeals = hasMeals(on: date)
        let weekdayLabel = date.formatted(.dateTime.weekday(.abbreviated))
        let dayNumber = calendar.component(.day, from: date)

        return Button {
            withAnimation(.easeOut(duration: 0.18)) {
                selectedDate = date
            }
        } label: {
            VStack(spacing: 5) {
                Text(weekdayLabel)
                    .font(.system(size: 11, weight: .semibold, design: .default))
                    .foregroundStyle(isSelected ? Color(red: 0.99, green: 0.98, blue: 0.96).opacity(0.88) : Theme.mutedInk)
                    .lineLimit(1)

                Text("\(dayNumber)")
                    .font(.system(size: 16, weight: isSelected || isToday ? .bold : .medium, design: .serif))
                    .foregroundStyle(isSelected ? Color(red: 0.99, green: 0.98, blue: 0.96) : (isToday ? Theme.terracotta : Theme.ink))

                Circle()
                    .fill(hasMeals ? (isSelected ? Color(red: 0.99, green: 0.98, blue: 0.96) : Theme.terracotta) : Color.clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(
                isSelected ? Theme.terracotta : (isToday ? Theme.sand : Color.clear),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isSelected ? Theme.terracotta : (isToday ? Theme.terracotta.opacity(0.45) : Theme.hairline.opacity(0.6)),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))\(hasMeals ? ", has planned meals" : "")")
    }

    // MARK: - Weekly Grocery Sync & Pro Lock Banner

    private var addWeekToGroceryCard: some View {
        Button {
            if subscriptionManager.isPro {
                addWeekToGroceryList()
            } else {
                onRequestPaywall()
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.terracotta.opacity(0.14))
                        .frame(width: 38, height: 38)

                    Image(systemName: subscriptionManager.isPro ? "basket.fill" : "lock.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.terracotta)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Add Week to Grocery List")
                            .font(Theme.editorialSubheadline(15))
                            .foregroundStyle(Theme.ink)

                        if !subscriptionManager.isPro {
                            Text("PRO")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.terracotta, in: Capsule())
                        }
                    }

                    Text(
                        subscriptionManager.isPro
                            ? (weekEntries.isEmpty
                                ? "Plan meals this week to auto-merge ingredients"
                                : "Merge ingredients from \(weekEntries.count) planned \(weekEntries.count == 1 ? "meal" : "meals")")
                            : "Auto-merge your whole week into aisle-sorted groceries"
                    )
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
                    .lineLimit(2)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.mutedInk)
            }
            .editorialCard(padding: 13)
        }
        .buttonStyle(.plain)
    }

    private var proDateLockBanner: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.terracotta)

            VStack(alignment: .leading, spacing: 3) {
                Text("Plan Ahead with Hearth Pro")
                    .font(Theme.editorialSubheadline(14))
                    .foregroundStyle(Theme.ink)

                Text("Today's meal plan is free. Upgrade to schedule future and past days across your week.")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            Button("Unlock") {
                onRequestPaywall()
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Theme.terracotta, in: Capsule())
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(Theme.sand, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .stroke(Theme.terracotta.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Meal Slot Sections

    private func slotSectionHeader(slot: MealSlot, count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: slot.sfSymbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.terracotta)

            Text(slot.displayName)
                .font(Theme.editorialHeadline(18))
                .foregroundStyle(Theme.ink)

            if count > 0 {
                Text("\(count)")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Theme.sand, in: Capsule())
            }

            Spacer()

            Button {
                if canEditSelectedDate {
                    activePickerSlot = slot
                } else {
                    onRequestPaywall()
                }
            } label: {
                Image(systemName: canEditSelectedDate ? "plus.circle.fill" : "lock.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(canEditSelectedDate ? Theme.terracotta : Theme.mutedInk)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add recipe to \(slot.displayName)")
        }
        .padding(.top, 8)
        .padding(.bottom, 2)
        .textCase(nil)
    }

    private func emptySlotRow(slot: MealSlot) -> some View {
        Button {
            if canEditSelectedDate {
                activePickerSlot = slot
            } else {
                onRequestPaywall()
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: canEditSelectedDate ? "plus" : "lock")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.mutedInk)

                Text(canEditSelectedDate ? "Add a recipe for \(slot.displayName.lowercased())" : "Unlock Hearth Pro to plan this day")
                    .font(Theme.editorialSubheadline(14))
                    .foregroundStyle(Theme.mutedInk)

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(
                Theme.card.opacity(0.6),
                in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                    .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            )
        }
        .buttonStyle(.plain)
    }

    private func plannedEntryCard(_ entry: MealPlanEntry) -> some View {
        let liveRecipe = entry.recipeID.flatMap { recipesByID[$0] }
        let displayTitle = liveRecipe?.title ?? (entry.recipeTitleSnapshot.isEmpty ? "Untitled Recipe" : entry.recipeTitleSnapshot)

        return HStack(spacing: 12) {
            RecipeThumbnailView(imageData: liveRecipe?.imageData, title: displayTitle)
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                        .stroke(Theme.hairline, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 5) {
                Text(displayTitle)
                    .font(Theme.editorialHeadline(16))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text(entry.servings == 1 ? "1 serving" : "\(entry.servings) servings")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.sage)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.sage.opacity(0.14), in: Capsule())

                    if let liveRecipe {
                        Label(liveRecipe.formattedTotalTime, systemImage: "clock")
                            .font(Theme.editorialCaption())
                            .foregroundStyle(Theme.mutedInk)
                    }
                }
            }

            Spacer(minLength: 4)

            if canEditSelectedDate {
                HStack(spacing: 4) {
                    Button {
                        adjustServings(for: entry, delta: -1)
                    } label: {
                        Image(systemName: "minus.circle")
                            .font(.system(size: 19))
                            .foregroundStyle(entry.servings > 1 ? Theme.mutedInk : Theme.hairline)
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.servings <= 1)
                    .accessibilityLabel("Decrease servings")

                    Button {
                        adjustServings(for: entry, delta: 1)
                    } label: {
                        Image(systemName: "plus.circle")
                            .font(.system(size: 19))
                            .foregroundStyle(Theme.terracotta)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Increase servings")
                }
            }
        }
        .editorialCard(padding: 12)
    }

    // MARK: - Data Operations

    private func entriesFor(date: Date, slot: MealSlot) -> [MealPlanEntry] {
        entries.filter {
            calendar.isDate($0.date, inSameDayAs: date) && $0.mealSlot == slot
        }
    }

    private func hasMeals(on date: Date) -> Bool {
        entries.contains { calendar.isDate($0.date, inSameDayAs: date) }
    }

    private func shiftWeek(by weeks: Int) {
        guard let nextWeekStart = calendar.date(byAdding: .day, value: weeks * 7, to: weekStartDate) else {
            return
        }
        let normalizedWeekStart = calendar.startOfDay(for: nextWeekStart)
        let today = calendar.startOfDay(for: Date())

        withAnimation(.easeOut(duration: 0.2)) {
            weekStartDate = normalizedWeekStart
            if let weekEnd = calendar.date(byAdding: .day, value: 7, to: normalizedWeekStart),
               today >= normalizedWeekStart && today < weekEnd {
                selectedDate = today
            } else if let shiftedSelected = calendar.date(byAdding: .day, value: weeks * 7, to: selectedDate) {
                selectedDate = calendar.startOfDay(for: shiftedSelected)
            } else {
                selectedDate = normalizedWeekStart
            }
        }
    }

    private func jumpToToday() {
        let today = calendar.startOfDay(for: Date())
        withAnimation(.easeOut(duration: 0.2)) {
            weekStartDate = Self.startOfWeek(for: today)
            selectedDate = today
        }
    }

    private func addMealPlanEntry(recipe: Recipe, slot: MealSlot) {
        let entry = MealPlanEntry(
            date: selectedDate,
            mealSlot: slot,
            recipeID: recipe.id,
            recipeTitleSnapshot: recipe.title,
            servings: recipe.servings
        )
        modelContext.insert(entry)
        try? modelContext.save()
    }

    private func adjustServings(for entry: MealPlanEntry, delta: Int) {
        let updated = max(1, min(99, entry.servings + delta))
        guard updated != entry.servings else { return }
        entry.servings = updated
        try? modelContext.save()
    }

    private func deleteEntry(_ entry: MealPlanEntry) {
        modelContext.delete(entry)
        try? modelContext.save()
    }

    private func addWeekToGroceryList() {
        let planned = weekEntries
        guard !planned.isEmpty else {
            syncAlertTitle = "No Meals Planned"
            syncAlertMessage = "Add at least one recipe to this week before syncing to your grocery list."
            showSyncAlert = true
            return
        }

        let recipeMap = recipesByID
        var workingItems = existingGroceryItems
        var newlyInsertedIDs: Set<UUID> = []
        var updatedExistingIDs: Set<UUID> = []
        var processedRecipesCount = 0

        for entry in planned {
            guard let recipeID = entry.recipeID,
                  let recipe = recipeMap[recipeID] else { continue }

            let sortedIngredients = recipe.sortedIngredients
            guard !sortedIngredients.isEmpty else { continue }
            processedRecipesCount += 1

            let scale = Double(entry.servings) / Double(max(1, recipe.servings))
            let scaledIngredients: [ParsedIngredient] = sortedIngredients.map { item in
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
                scaledIngredients,
                sourceRecipeTitle: recipe.title,
                into: workingItems
            )

            for action in actions {
                switch action {
                case let .updateExisting(item, newQuantity, newUnit, appendedSource):
                    item.quantity = newQuantity
                    item.unit = newUnit
                    item.sourceRecipeTitle = appendedSource
                    if !newlyInsertedIDs.contains(item.id) {
                        updatedExistingIDs.insert(item.id)
                    }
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
                    workingItems.append(newItem)
                    newlyInsertedIDs.insert(newItem.id)
                }
            }
        }

        try? modelContext.save()

        let addedCount = newlyInsertedIDs.count
        let updatedCount = updatedExistingIDs.count

        if processedRecipesCount == 0 || (addedCount == 0 && updatedCount == 0) {
            syncAlertTitle = "Nothing to Sync"
            syncAlertMessage = "The planned recipes for this week do not have any ingredients to add yet."
        } else {
            syncAlertTitle = "Grocery List Updated"
            var parts: [String] = []
            if addedCount > 0 {
                parts.append("added \(addedCount) new \(addedCount == 1 ? "item" : "items")")
            }
            if updatedCount > 0 {
                parts.append("merged \(updatedCount) existing \(updatedCount == 1 ? "item" : "items")")
            }
            syncAlertMessage = "Synced \(processedRecipesCount) planned \(processedRecipesCount == 1 ? "meal" : "meals"): " + parts.joined(separator: " and ") + "."
        }
        showSyncAlert = true
    }
}
