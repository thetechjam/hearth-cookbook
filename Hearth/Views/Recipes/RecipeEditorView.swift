import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct RecipeEditorView: View {
    let existingRecipe: Recipe?
    let draft: DraftRecipe?
    let onSave: ((Recipe) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var summary: String
    @State private var prepMinutes: Int
    @State private var cookMinutes: Int
    @State private var servings: Int
    @State private var isFavorite: Bool
    @State private var tags: [String]
    @State private var tagInput: String = ""
    @State private var ingredientRows: [EditableRow]
    @State private var stepRows: [EditableRow]
    @State private var notes: String
    @State private var sourceName: String
    @State private var sourceURL: String
    @State private var imageData: Data?
    @State private var importSource: ImportSource

    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var isProcessingPhoto = false
    @State private var photoErrorMessage: String? = nil
    @State private var isReorderingIngredients = false
    @State private var isReorderingSteps = false

    private struct EditableRow: Identifiable, Equatable {
        let id: UUID
        var text: String

        init(id: UUID = UUID(), text: String = "") {
            self.id = id
            self.text = text
        }
    }

    init(
        existingRecipe: Recipe? = nil,
        draft: DraftRecipe? = nil,
        onSave: ((Recipe) -> Void)? = nil
    ) {
        self.existingRecipe = existingRecipe
        self.draft = draft
        self.onSave = onSave

        if let existingRecipe {
            _title = State(initialValue: existingRecipe.title)
            _summary = State(initialValue: existingRecipe.summary)
            _prepMinutes = State(initialValue: max(0, existingRecipe.prepMinutes))
            _cookMinutes = State(initialValue: max(0, existingRecipe.cookMinutes))
            _servings = State(initialValue: max(1, existingRecipe.servings))
            _isFavorite = State(initialValue: existingRecipe.isFavorite)
            _tags = State(initialValue: existingRecipe.tags)

            let existingIngredients = existingRecipe.sortedIngredients.map { item -> EditableRow in
                EditableRow(text: Self.editableLine(for: item))
            }
            _ingredientRows = State(initialValue: existingIngredients.isEmpty ? [EditableRow()] : existingIngredients)

            let existingSteps = existingRecipe.sortedSteps.map { EditableRow(text: $0.instruction) }
            _stepRows = State(initialValue: existingSteps.isEmpty ? [EditableRow()] : existingSteps)

            _notes = State(initialValue: existingRecipe.notes)
            _sourceName = State(initialValue: existingRecipe.sourceName ?? "")
            _sourceURL = State(initialValue: existingRecipe.sourceURL ?? "")
            _imageData = State(initialValue: existingRecipe.imageData)
            _importSource = State(initialValue: existingRecipe.importSource)
        } else if let draft {
            _title = State(initialValue: draft.title)
            _summary = State(initialValue: draft.summary)
            _prepMinutes = State(initialValue: max(0, draft.prepMinutes))
            _cookMinutes = State(initialValue: max(0, draft.cookMinutes))
            _servings = State(initialValue: max(1, draft.servings))
            _isFavorite = State(initialValue: false)
            _tags = State(initialValue: Self.deduplicatedTags(draft.tags))

            let draftIngredients = draft.ingredients.map { parsed -> EditableRow in
                EditableRow(text: Self.editableLine(for: parsed))
            }
            _ingredientRows = State(initialValue: draftIngredients.isEmpty ? [EditableRow()] : draftIngredients)

            let draftSteps = draft.steps.map { EditableRow(text: $0) }
            _stepRows = State(initialValue: draftSteps.isEmpty ? [EditableRow()] : draftSteps)

            _notes = State(initialValue: draft.notes)
            _sourceName = State(initialValue: draft.sourceName ?? "")
            _sourceURL = State(initialValue: draft.sourceURL ?? "")
            _imageData = State(initialValue: draft.imageData)
            _importSource = State(initialValue: draft.importSource)
        } else {
            _title = State(initialValue: "")
            _summary = State(initialValue: "")
            _prepMinutes = State(initialValue: 15)
            _cookMinutes = State(initialValue: 20)
            _servings = State(initialValue: 4)
            _isFavorite = State(initialValue: false)
            _tags = State(initialValue: [])
            _ingredientRows = State(initialValue: [EditableRow()])
            _stepRows = State(initialValue: [EditableRow()])
            _notes = State(initialValue: "")
            _sourceName = State(initialValue: "")
            _sourceURL = State(initialValue: "")
            _imageData = State(initialValue: nil)
            _importSource = State(initialValue: .manual)
        }
    }

    private var navigationTitleText: String {
        if existingRecipe != nil {
            return "Edit Recipe"
        }
        if draft != nil {
            return "Review Import"
        }
        return "New Recipe"
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isProcessingPhoto
    }

    var body: some View {
        NavigationStack {
            List {
                photoSection
                basicsSection
                timingAndServingsSection
                tagsSection
                ingredientsSection
                stepsSection
                notesSection
                sourceSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.mutedInk)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveRecipe()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(canSave ? Theme.terracotta : Theme.mutedInk.opacity(0.5))
                    .disabled(!canSave)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                loadSelectedPhoto(from: newItem)
            }
        }
        .tint(Theme.terracotta)
    }

    // MARK: - Sections

    private var photoSection: some View {
        Section {
            VStack(spacing: 12) {
                ZStack {
                    RecipeThumbnailView(
                        imageData: imageData,
                        title: title.isEmpty ? "Hearth" : title,
                        aspectRatio: 16.0 / 9.0
                    )
                    .clipShape(RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )

                    if isProcessingPhoto {
                        RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                            .fill(Color.black.opacity(0.35))
                            .overlay {
                                ProgressView()
                                    .tint(.white)
                            }
                    }
                }

                HStack(spacing: 10) {
                    PhotosPicker(
                        selection: $selectedPhotoItem,
                        matching: .images,
                        photoLibrary: .shared()
                    ) {
                        Label(
                            imageData == nil ? "Add Dish Photo" : "Change Photo",
                            systemImage: "photo.on.rectangle"
                        )
                        .font(.system(size: 15, weight: .medium, design: .default))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(
                            Theme.sand,
                            in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                                .stroke(Theme.hairline, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    if imageData != nil {
                        Button(role: .destructive) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                imageData = nil
                                selectedPhotoItem = nil
                            }
                        } label: {
                            Label("Remove", systemImage: "trash")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.terracotta)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .background(
                                    Theme.terracotta.opacity(0.1),
                                    in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let photoErrorMessage {
                    Text(photoErrorMessage)
                        .font(Theme.editorialCaption())
                        .foregroundStyle(Theme.terracotta)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 4)
            .listRowBackground(Theme.card)
        } header: {
            sectionHeader("Dish Photo")
        }
    }

    private var basicsSection: some View {
        Section {
            TextField("Recipe Title", text: $title, axis: .vertical)
                .font(Theme.editorialHeadline(18))
                .foregroundStyle(Theme.ink)
                .lineLimit(1...3)
                .listRowBackground(Theme.card)

            TextField("Short editorial summary or headnote", text: $summary, axis: .vertical)
                .font(.body)
                .foregroundStyle(Theme.ink)
                .lineLimit(2...5)
                .listRowBackground(Theme.card)

            Toggle(isOn: $isFavorite) {
                Label("Favorite Recipe", systemImage: isFavorite ? "heart.fill" : "heart")
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.terracotta)
            .listRowBackground(Theme.card)
        } header: {
            sectionHeader("Details")
        }
    }

    private var timingAndServingsSection: some View {
        Section {
            Stepper(value: $prepMinutes, in: 0...1440, step: 5) {
                HStack {
                    Label("Prep Time", systemImage: "clock")
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(prepMinutes > 0 ? Recipe.formatDuration(minutes: prepMinutes) : "None")
                        .font(Theme.editorialSubheadline(14))
                        .foregroundStyle(Theme.mutedInk)
                }
            }
            .listRowBackground(Theme.card)

            Stepper(value: $cookMinutes, in: 0...1440, step: 5) {
                HStack {
                    Label("Cook Time", systemImage: "flame")
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(cookMinutes > 0 ? Recipe.formatDuration(minutes: cookMinutes) : "None")
                        .font(Theme.editorialSubheadline(14))
                        .foregroundStyle(Theme.mutedInk)
                }
            }
            .listRowBackground(Theme.card)

            Stepper(value: $servings, in: 1...99) {
                HStack {
                    Label("Servings", systemImage: "person.2")
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(servings) \(servings == 1 ? "serving" : "servings")")
                        .font(Theme.editorialSubheadline(14))
                        .foregroundStyle(Theme.mutedInk)
                }
            }
            .listRowBackground(Theme.card)
        } header: {
            sectionHeader("Time & Yield")
        } footer: {
            let total = prepMinutes + cookMinutes
            if total > 0 {
                Text("Total time: \(Recipe.formatDuration(minutes: total))")
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.mutedInk)
            }
        }
    }

    private var tagsSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField("Add tags (comma-separated, e.g. Dinner, Quick)", text: $tagInput)
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                    .submitLabel(.done)
                    .onSubmit {
                        addTagsFromInput()
                    }

                Button("Add") {
                    addTagsFromInput()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    tagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? Theme.mutedInk.opacity(0.45)
                        : Theme.terracotta
                )
                .disabled(tagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .listRowBackground(Theme.card)

            if !tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tags, id: \.self) { tag in
                            HStack(spacing: 5) {
                                Text(tag)
                                    .font(Theme.editorialCaption())
                                    .foregroundStyle(Theme.ink)

                                Button {
                                    removeTag(tag)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(Theme.mutedInk)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove \(tag) tag")
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Theme.sand, in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(Theme.hairline, lineWidth: 1)
                            )
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.card)
            }
        } header: {
            sectionHeader("Tags")
        }
    }

    private var ingredientsSection: some View {
        Section {
            ForEach($ingredientRows) { $row in
                let index = ingredientRows.firstIndex(where: { $0.id == row.id }) ?? 0

                HStack(alignment: .center, spacing: 10) {
                    Circle()
                        .fill(Theme.terracotta.opacity(0.75))
                        .frame(width: 6, height: 6)

                    TextField("e.g. 2 tbsp olive oil, extra-virgin", text: $row.text, axis: .vertical)
                        .font(.body)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1...3)

                    if isReorderingIngredients {
                        reorderControls(
                            index: index,
                            count: ingredientRows.count,
                            onMoveUp: { moveIngredient(from: index, offset: -1) },
                            onMoveDown: { moveIngredient(from: index, offset: 1) },
                            onDelete: { deleteIngredient(at: index) }
                        )
                    }
                }
                .listRowBackground(Theme.card)
            }
            .onDelete { offsets in
                ingredientRows.remove(atOffsets: offsets)
                if ingredientRows.isEmpty {
                    ingredientRows.append(EditableRow())
                }
            }
            .onMove { source, destination in
                ingredientRows.move(fromOffsets: source, toOffset: destination)
            }

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    ingredientRows.append(EditableRow())
                }
            } label: {
                Label("Add Ingredient", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.terracotta)
            }
            .listRowBackground(Theme.card)
        } header: {
            HStack {
                sectionHeader("Ingredients")
                Spacer()
                if ingredientRows.count > 1 {
                    Button(isReorderingIngredients ? "Done" : "Reorder") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isReorderingIngredients.toggle()
                        }
                    }
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.terracotta)
                    .textCase(nil)
                }
            }
        } footer: {
            Text("Quantities, units, and prep notes are parsed automatically when you save.")
                .font(Theme.editorialCaption())
                .foregroundStyle(Theme.mutedInk)
        }
    }

    private var stepsSection: some View {
        Section {
            ForEach($stepRows) { $row in
                let index = stepRows.firstIndex(where: { $0.id == row.id }) ?? 0

                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .foregroundStyle(Theme.terracotta)
                        .frame(width: 24, height: 24)
                        .background(Theme.sand, in: Circle())
                        .padding(.top, 2)

                    TextField("Describe this step...", text: $row.text, axis: .vertical)
                        .font(.body)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2...8)

                    if isReorderingSteps {
                        reorderControls(
                            index: index,
                            count: stepRows.count,
                            onMoveUp: { moveStep(from: index, offset: -1) },
                            onMoveDown: { moveStep(from: index, offset: 1) },
                            onDelete: { deleteStep(at: index) }
                        )
                    }
                }
                .padding(.vertical, 2)
                .listRowBackground(Theme.card)
            }
            .onDelete { offsets in
                stepRows.remove(atOffsets: offsets)
                if stepRows.isEmpty {
                    stepRows.append(EditableRow())
                }
            }
            .onMove { source, destination in
                stepRows.move(fromOffsets: source, toOffset: destination)
            }

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    stepRows.append(EditableRow())
                }
            } label: {
                Label("Add Step", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.terracotta)
            }
            .listRowBackground(Theme.card)
        } header: {
            HStack {
                sectionHeader("Instructions")
                Spacer()
                if stepRows.count > 1 {
                    Button(isReorderingSteps ? "Done" : "Reorder") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isReorderingSteps.toggle()
                        }
                    }
                    .font(Theme.editorialCaption())
                    .foregroundStyle(Theme.terracotta)
                    .textCase(nil)
                }
            }
        }
    }

    private var notesSection: some View {
        Section {
            TextField("Substitutions, make-ahead tips, wine pairings...", text: $notes, axis: .vertical)
                .font(.body)
                .foregroundStyle(Theme.ink)
                .lineLimit(3...8)
                .listRowBackground(Theme.card)
        } header: {
            sectionHeader("Cook's Notes")
        }
    }

    private var sourceSection: some View {
        Section {
            TextField("Source Name (e.g. Serious Eats, Grandma's Card)", text: $sourceName)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .listRowBackground(Theme.card)

            TextField("Source URL (https://...)", text: $sourceURL)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .listRowBackground(Theme.card)
        } header: {
            sectionHeader("Source Attribution")
        }
    }

    // MARK: - Subviews

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(Theme.editorialCaption())
            .foregroundStyle(Theme.mutedInk)
    }

    private func reorderControls(
        index: Int,
        count: Int,
        onMoveUp: @escaping () -> Void,
        onMoveDown: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 4) {
            Button(action: onMoveUp) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(index > 0 ? Theme.ink : Theme.mutedInk.opacity(0.3))
                    .frame(width: 26, height: 26)
                    .background(Theme.sand, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(index == 0)
            .accessibilityLabel("Move Up")

            Button(action: onMoveDown) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(index < count - 1 ? Theme.ink : Theme.mutedInk.opacity(0.3))
                    .frame(width: 26, height: 26)
                    .background(Theme.sand, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(index >= count - 1)
            .accessibilityLabel("Move Down")

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.terracotta)
                    .frame(width: 26, height: 26)
                    .background(Theme.terracotta.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete Row")
        }
    }

    // MARK: - Row Manipulation

    private func moveIngredient(from index: Int, offset: Int) {
        let target = index + offset
        guard ingredientRows.indices.contains(index), ingredientRows.indices.contains(target) else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            ingredientRows.swapAt(index, target)
        }
    }

    private func deleteIngredient(at index: Int) {
        guard ingredientRows.indices.contains(index) else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            ingredientRows.remove(at: index)
            if ingredientRows.isEmpty {
                ingredientRows.append(EditableRow())
            }
        }
    }

    private func moveStep(from index: Int, offset: Int) {
        let target = index + offset
        guard stepRows.indices.contains(index), stepRows.indices.contains(target) else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            stepRows.swapAt(index, target)
        }
    }

    private func deleteStep(at index: Int) {
        guard stepRows.indices.contains(index) else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            stepRows.remove(at: index)
            if stepRows.isEmpty {
                stepRows.append(EditableRow())
            }
        }
    }

    // MARK: - Tags

    private func addTagsFromInput() {
        let fragments = tagInput
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !fragments.isEmpty else { return }

        tags = Self.deduplicatedTags(tags + fragments)
        tagInput = ""
    }

    private func removeTag(_ tag: String) {
        withAnimation(.easeInOut(duration: 0.15)) {
            tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        }
    }

    // MARK: - Photo Processing

    private func loadSelectedPhoto(from item: PhotosPickerItem) {
        isProcessingPhoto = true
        photoErrorMessage = nil

        Task {
            do {
                guard let rawData = try await item.loadTransferable(type: Data.self) else {
                    await MainActor.run {
                        photoErrorMessage = "Could not load the selected photo."
                        isProcessingPhoto = false
                    }
                    return
                }

                let processed = Self.compressedJPEGData(from: rawData, maxDimension: 1400, quality: 0.78)
                await MainActor.run {
                    if let processed {
                        imageData = processed
                    } else {
                        photoErrorMessage = "Unsupported image format. Please choose another photo."
                    }
                    isProcessingPhoto = false
                }
            } catch {
                await MainActor.run {
                    photoErrorMessage = "Unable to import photo. Please try again."
                    isProcessingPhoto = false
                }
            }
        }
    }

    private static func compressedJPEGData(
        from data: Data,
        maxDimension: CGFloat = 1400,
        quality: CGFloat = 0.78
    ) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let originalSize = image.size
        guard originalSize.width > 0, originalSize.height > 0 else { return nil }

        let longestSide = max(originalSize.width, originalSize.height)
        let targetImage: UIImage

        if longestSide > maxDimension {
            let ratio = maxDimension / longestSide
            let targetSize = CGSize(
                width: max(1, (originalSize.width * ratio).rounded()),
                height: max(1, (originalSize.height * ratio).rounded())
            )
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
            targetImage = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
        } else {
            targetImage = image
        }

        return targetImage.jpegData(compressionQuality: quality)
    }

    // MARK: - Persistence

    private func saveRecipe() {
        addTagsFromInput()

        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty else { return }

        let cleanedSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedSourceName = sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedSourceURL = sourceURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedTags = Self.deduplicatedTags(tags)

        let cleanedIngredientLines = ingredientRows
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let cleanedStepLines = stepRows
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let now = Date()
        let savedRecipe: Recipe

        if let existingRecipe {
            existingRecipe.title = cleanedTitle
            existingRecipe.summary = cleanedSummary
            existingRecipe.prepMinutes = max(0, prepMinutes)
            existingRecipe.cookMinutes = max(0, cookMinutes)
            existingRecipe.servings = max(1, servings)
            existingRecipe.tags = cleanedTags
            existingRecipe.isFavorite = isFavorite
            existingRecipe.notes = cleanedNotes
            existingRecipe.sourceName = cleanedSourceName.isEmpty ? nil : cleanedSourceName
            existingRecipe.sourceURL = cleanedSourceURL.isEmpty ? nil : cleanedSourceURL
            existingRecipe.imageData = imageData
            existingRecipe.updatedAt = now

            let previousIngredients = existingRecipe.ingredients ?? []
            existingRecipe.ingredients = []
            for oldIngredient in previousIngredients {
                modelContext.delete(oldIngredient)
            }

            let previousSteps = existingRecipe.steps ?? []
            existingRecipe.steps = []
            for oldStep in previousSteps {
                modelContext.delete(oldStep)
            }

            savedRecipe = existingRecipe
        } else {
            let newRecipe = Recipe(
                title: cleanedTitle,
                summary: cleanedSummary,
                prepMinutes: max(0, prepMinutes),
                cookMinutes: max(0, cookMinutes),
                servings: max(1, servings),
                tags: cleanedTags,
                isFavorite: isFavorite,
                notes: cleanedNotes,
                sourceURL: cleanedSourceURL.isEmpty ? nil : cleanedSourceURL,
                sourceName: cleanedSourceName.isEmpty ? nil : cleanedSourceName,
                importSource: importSource,
                imageData: imageData,
                createdAt: now,
                updatedAt: now
            )
            modelContext.insert(newRecipe)
            savedRecipe = newRecipe
        }

        var updatedIngredients: [IngredientItem] = []
        for (index, line) in cleanedIngredientLines.enumerated() {
            let parsed = IngredientParser.parse(line)
            let ingredient = IngredientItem(
                rawText: parsed.rawText,
                name: parsed.name,
                quantity: parsed.quantity,
                quantityMax: parsed.quantityMax,
                unit: parsed.unit,
                notes: parsed.notes,
                sortOrder: index,
                recipe: savedRecipe
            )
            modelContext.insert(ingredient)
            updatedIngredients.append(ingredient)
        }
        savedRecipe.ingredients = updatedIngredients

        var updatedSteps: [RecipeStep] = []
        for (index, instruction) in cleanedStepLines.enumerated() {
            let step = RecipeStep(
                stepNumber: index + 1,
                instruction: instruction,
                recipe: savedRecipe
            )
            modelContext.insert(step)
            updatedSteps.append(step)
        }
        savedRecipe.steps = updatedSteps

        try? modelContext.save()
        onSave?(savedRecipe)
        dismiss()
    }

    // MARK: - Formatting Helpers

    private static func editableLine(for item: IngredientItem) -> String {
        let trimmedRaw = item.rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedRaw.isEmpty {
            return trimmedRaw
        }
        return editableLine(for: item.asParsedIngredient)
    }

    private static func editableLine(for parsed: ParsedIngredient) -> String {
        let trimmedRaw = parsed.rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedRaw.isEmpty {
            return trimmedRaw
        }
        let amount = IngredientParser.formatDisplay(
            quantity: parsed.quantity,
            quantityMax: parsed.quantityMax,
            unit: parsed.unit,
            scale: 1.0,
            preference: .original
        )
        var parts: [String] = []
        if !amount.isEmpty { parts.append(amount) }
        if !parsed.name.isEmpty { parts.append(parsed.name) }
        var base = parts.joined(separator: " ")
        if let notes = parsed.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
            base = base.isEmpty ? notes : "\(base), \(notes)"
        }
        return base
    }

    private static func deduplicatedTags(_ rawTags: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in rawTags {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if seen.insert(trimmed.lowercased()).inserted {
                result.append(trimmed)
            }
        }
        return result
    }
}
