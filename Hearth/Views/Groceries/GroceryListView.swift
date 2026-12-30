import SwiftData
import SwiftUI

struct GroceryListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \GroceryItem.createdAt, order: .forward) private var items: [GroceryItem]

    @State private var quickAddText = ""
    @State private var isCompletedExpanded = true
    @FocusState private var isQuickAddFocused: Bool

    init() {}

    private var uncheckedItems: [GroceryItem] {
        items.filter { !$0.isChecked }
    }

    private var checkedItems: [GroceryItem] {
        items.filter { $0.isChecked }
    }

    private var groupedUnchecked: [(aisle: GroceryAisle, items: [GroceryItem])] {
        let grouped = Dictionary(grouping: uncheckedItems, by: \.aisle)
        return GroceryAisle.allCases
            .sorted { $0.sortOrder < $1.sortOrder }
            .compactMap { aisle in
                guard let aisleItems = grouped[aisle], !aisleItems.isEmpty else { return nil }
                return (aisle: aisle, items: aisleItems)
            }
    }

    private var shareableGroceryText: String {
        var lines: [String] = ["Hearth Grocery List", ""]

        for group in groupedUnchecked {
            lines.append(group.aisle.displayName.uppercased())
            for item in group.items {
                let qty = item.formattedQuantityLine
                if qty.isEmpty {
                    lines.append("• \(item.name)")
                } else {
                    lines.append("• \(qty) \(item.name)")
                }
            }
            lines.append("")
        }

        if groupedUnchecked.isEmpty && !checkedItems.isEmpty {
            lines.append("COMPLETED")
            for item in checkedItems {
                let qty = item.formattedQuantityLine
                if qty.isEmpty {
                    lines.append("✓ \(item.name)")
                } else {
                    lines.append("✓ \(qty) \(item.name)")
                }
            }
        }

        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                VStack(spacing: 0) {
                    quickAddBar
                        .padding(.horizontal, Theme.pagePadding)
                        .padding(.top, 10)
                        .padding(.bottom, 12)

                    if items.isEmpty {
                        ScrollView {
                            EditorialEmptyStateView(
                                symbol: "basket",
                                title: "Your Grocery List Is Clear",
                                subtitle: "Quick-add pantry staples above, send ingredients from any recipe, or merge an entire week from your meal plan."
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.top, 24)
                        }
                    } else {
                        List {
                            ForEach(groupedUnchecked, id: \.aisle) { group in
                                Section {
                                    ForEach(group.items) { item in
                                        groceryRow(item)
                                            .listRowInsets(EdgeInsets(top: 4, leading: Theme.pagePadding, bottom: 4, trailing: Theme.pagePadding))
                                            .listRowBackground(Color.clear)
                                            .listRowSeparator(.hidden)
                                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                                Button(role: .destructive) {
                                                    deleteItem(item)
                                                } label: {
                                                    Label("Delete", systemImage: "trash")
                                                }
                                            }
                                    }
                                } header: {
                                    aisleHeader(aisle: group.aisle, count: group.items.count)
                                }
                            }

                            if !checkedItems.isEmpty {
                                Section {
                                    if isCompletedExpanded {
                                        ForEach(checkedItems) { item in
                                            groceryRow(item)
                                                .listRowInsets(EdgeInsets(top: 4, leading: Theme.pagePadding, bottom: 4, trailing: Theme.pagePadding))
                                                .listRowBackground(Color.clear)
                                                .listRowSeparator(.hidden)
                                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                                    Button(role: .destructive) {
                                                        deleteItem(item)
                                                    } label: {
                                                        Label("Delete", systemImage: "trash")
                                                    }
                                                }
                                        }
                                    }
                                } header: {
                                    completedHeader
                                }
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle("Groceries")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(
                        item: shareableGroceryText,
                        subject: Text("Hearth Grocery List")
                    ) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(items.isEmpty ? Theme.mutedInk : Theme.terracotta)
                    }
                    .disabled(items.isEmpty)
                    .accessibilityLabel("Share grocery list")
                }
            }
        }
        .tint(Theme.terracotta)
    }

    // MARK: - Quick Add Bar

    private var quickAddBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.mutedInk)

                TextField("Add item (e.g. 2 avocados, 1 lb pasta)", text: $quickAddText)
                    .font(Theme.editorialSubheadline(15))
                    .foregroundStyle(Theme.ink)
                    .submitLabel(.done)
                    .focused($isQuickAddFocused)
                    .onSubmit {
                        addQuickItem()
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )

            Button {
                addQuickItem()
            } label: {
                Text("Add")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(
                        Theme.terracotta,
                        in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                    )
                    .opacity(quickAddText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1.0)
            }
            .buttonStyle(.plain)
            .disabled(quickAddText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: - Section Headers & Rows

    private func aisleHeader(aisle: GroceryAisle, count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: aisle.sfSymbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.terracotta)

            Text(aisle.displayName)
                .font(Theme.editorialHeadline(16))
                .foregroundStyle(Theme.ink)

            Text("\(count)")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Theme.sand, in: Capsule())

            Spacer()
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
        .textCase(nil)
    }

    private var completedHeader: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isCompletedExpanded.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isCompletedExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.mutedInk)

                    Text("Completed")
                        .font(Theme.editorialHeadline(16))
                        .foregroundStyle(Theme.mutedInk)

                    Text("\(checkedItems.count)")
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Theme.sand, in: Capsule())
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button("Clear Checked") {
                clearCheckedItems()
            }
            .font(Theme.editorialCaption())
            .foregroundStyle(Theme.terracotta)
            .buttonStyle(.plain)
        }
        .padding(.top, 10)
        .padding(.bottom, 2)
        .textCase(nil)
    }

    private func groceryRow(_ item: GroceryItem) -> some View {
        let quantityLine = item.formattedQuantityLine

        return HStack(spacing: 12) {
            Button {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
                    item.isChecked.toggle()
                    try? modelContext.save()
                }
            } label: {
                ZStack {
                    Circle()
                        .stroke(item.isChecked ? Theme.sage : Theme.hairline, lineWidth: 2)
                        .frame(width: 24, height: 24)

                    if item.isChecked {
                        Circle()
                            .fill(Theme.sage)
                            .frame(width: 24, height: 24)

                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isChecked ? "Mark \(item.name) as needed" : "Check off \(item.name)")

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(Theme.editorialSubheadline(15))
                    .foregroundStyle(item.isChecked ? Theme.mutedInk : Theme.ink)
                    .strikethrough(item.isChecked, color: Theme.mutedInk)

                if let source = item.sourceRecipeTitle, !source.isEmpty {
                    Text(source)
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.mutedInk)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if !quantityLine.isEmpty {
                Text(quantityLine)
                    .font(Theme.editorialCaption())
                    .foregroundStyle(item.isChecked ? Theme.mutedInk : Theme.ink)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Theme.sand, in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            item.isChecked ? Theme.card.opacity(0.65) : Theme.card,
            in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: - Actions

    private func addQuickItem() {
        let trimmed = quickAddText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let parsed = IngredientParser.parse(trimmed)
        let classifiedAisle = GroceryClassifier.classify(parsed.name)
        let actions = GroceryClassifier.mergeIngredients(
            [parsed],
            sourceRecipeTitle: nil,
            into: items
        )

        withAnimation(.easeOut(duration: 0.2)) {
            for action in actions {
                switch action {
                case let .updateExisting(existingItem, newQuantity, newUnit, appendedSource):
                    existingItem.quantity = newQuantity
                    existingItem.unit = newUnit
                    existingItem.sourceRecipeTitle = appendedSource
                case let .insertNew(name, quantity, unit, _, sourceRecipeTitle):
                    let newItem = GroceryItem(
                        name: name,
                        quantity: quantity,
                        unit: unit,
                        aisle: classifiedAisle,
                        isChecked: false,
                        sourceRecipeTitle: sourceRecipeTitle
                    )
                    modelContext.insert(newItem)
                }
            }
            try? modelContext.save()
        }

        quickAddText = ""
    }

    private func deleteItem(_ item: GroceryItem) {
        withAnimation(.easeOut(duration: 0.2)) {
            modelContext.delete(item)
            try? modelContext.save()
        }
    }

    private func clearCheckedItems() {
        withAnimation(.easeOut(duration: 0.2)) {
            for item in checkedItems {
                modelContext.delete(item)
            }
            try? modelContext.save()
        }
    }
}
