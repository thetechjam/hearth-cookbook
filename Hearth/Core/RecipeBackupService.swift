import Foundation
import SwiftData

struct RecipeBackupArchive: Codable, Equatable, Sendable {
    let formatVersion: Int
    let exportedAt: Date
    let recipes: [RecipeDTO]

    init(
        formatVersion: Int = RecipeBackupService.currentFormatVersion,
        exportedAt: Date = Date(),
        recipes: [RecipeDTO]
    ) {
        self.formatVersion = formatVersion
        self.exportedAt = exportedAt
        self.recipes = recipes
    }
}

struct RecipeDTO: Codable, Equatable, Sendable {
    let id: UUID
    let title: String
    let summary: String
    let prepMinutes: Int
    let cookMinutes: Int
    let servings: Int
    let tags: [String]
    let isFavorite: Bool
    let notes: String
    let sourceURL: String?
    let sourceName: String?
    let importSource: String
    let imageDataBase64: String?
    let createdAt: Date
    let updatedAt: Date
    let ingredients: [IngredientDTO]
    let steps: [StepDTO]
}

struct IngredientDTO: Codable, Equatable, Sendable {
    let rawText: String
    let name: String
    let quantity: Double?
    let quantityMax: Double?
    let unit: String?
    let notes: String?
    let sortOrder: Int
}

struct StepDTO: Codable, Equatable, Sendable {
    let stepNumber: Int
    let instruction: String
}

enum RecipeBackupError: LocalizedError, Equatable, Sendable {
    case unsupportedFormatVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedFormatVersion(let version):
            return "This backup file uses a newer format (v\(version)). Please update Hearth to import it."
        }
    }
}

enum RecipeBackupService {
    static let currentFormatVersion = 1

    static func exportJSON(recipes: [Recipe]) throws -> Data {
        let dtos = recipes.map { recipe -> RecipeDTO in
            let ingredientDTOs = recipe.sortedIngredients.enumerated().map { index, item in
                IngredientDTO(
                    rawText: item.rawText,
                    name: item.name,
                    quantity: item.quantity,
                    quantityMax: item.quantityMax,
                    unit: item.unit,
                    notes: item.notes,
                    sortOrder: item.sortOrder >= 0 ? item.sortOrder : index
                )
            }

            let stepDTOs = recipe.sortedSteps.enumerated().map { index, step in
                StepDTO(
                    stepNumber: step.stepNumber > 0 ? step.stepNumber : index + 1,
                    instruction: step.instruction
                )
            }

            return RecipeDTO(
                id: recipe.id,
                title: recipe.title,
                summary: recipe.summary,
                prepMinutes: recipe.prepMinutes,
                cookMinutes: recipe.cookMinutes,
                servings: recipe.servings,
                tags: recipe.tags,
                isFavorite: recipe.isFavorite,
                notes: recipe.notes,
                sourceURL: recipe.sourceURL,
                sourceName: recipe.sourceName,
                importSource: recipe.importSource.rawValue,
                imageDataBase64: recipe.imageData?.base64EncodedString(),
                createdAt: recipe.createdAt,
                updatedAt: recipe.updatedAt,
                ingredients: ingredientDTOs,
                steps: stepDTOs
            )
        }

        let archive = RecipeBackupArchive(
            formatVersion: currentFormatVersion,
            exportedAt: Date(),
            recipes: dtos
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    @MainActor
    static func importJSON(_ data: Data, into context: ModelContext) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let archive = try decoder.decode(RecipeBackupArchive.self, from: data)
        guard archive.formatVersion <= currentFormatVersion else {
            throw RecipeBackupError.unsupportedFormatVersion(archive.formatVersion)
        }

        let existingRecipes = (try? context.fetch(FetchDescriptor<Recipe>())) ?? []
        var usedIDs = Set(existingRecipes.map(\.id))

        var importedCount = 0

        for dto in archive.recipes {
            let targetID = usedIDs.contains(dto.id) ? UUID() : dto.id
            usedIDs.insert(targetID)

            let decodedImageData = dto.imageDataBase64.flatMap { Data(base64Encoded: $0) }
            let resolvedSource = ImportSource(rawValue: dto.importSource) ?? .manual

            let recipe = Recipe(
                id: targetID,
                title: dto.title,
                summary: dto.summary,
                prepMinutes: max(0, dto.prepMinutes),
                cookMinutes: max(0, dto.cookMinutes),
                servings: max(1, dto.servings),
                tags: dto.tags,
                isFavorite: dto.isFavorite,
                notes: dto.notes,
                sourceURL: dto.sourceURL,
                sourceName: dto.sourceName,
                importSource: resolvedSource,
                imageData: decodedImageData,
                createdAt: dto.createdAt,
                updatedAt: dto.updatedAt
            )
            context.insert(recipe)

            var createdIngredients: [IngredientItem] = []
            for (index, ingDTO) in dto.ingredients.enumerated() {
                let item = IngredientItem(
                    rawText: ingDTO.rawText,
                    name: ingDTO.name,
                    quantity: ingDTO.quantity,
                    quantityMax: ingDTO.quantityMax,
                    unit: ingDTO.unit,
                    notes: ingDTO.notes,
                    sortOrder: ingDTO.sortOrder >= 0 ? ingDTO.sortOrder : index,
                    recipe: recipe
                )
                context.insert(item)
                createdIngredients.append(item)
            }
            recipe.ingredients = createdIngredients

            var createdSteps: [RecipeStep] = []
            for (index, stepDTO) in dto.steps.enumerated() {
                let step = RecipeStep(
                    stepNumber: stepDTO.stepNumber > 0 ? stepDTO.stepNumber : index + 1,
                    instruction: stepDTO.instruction,
                    recipe: recipe
                )
                context.insert(step)
                createdSteps.append(step)
            }
            recipe.steps = createdSteps

            importedCount += 1
        }

        if importedCount > 0 {
            try context.save()
        }

        return importedCount
    }
}
