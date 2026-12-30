import Foundation
import SwiftData

@Model
final class Recipe {
    var id: UUID = UUID()
    var title: String = ""
    var summary: String = ""
    var prepMinutes: Int = 0
    var cookMinutes: Int = 0
    var servings: Int = 4
    var tagsRaw: String = ""
    var isFavorite: Bool = false
    var notes: String = ""
    var sourceURL: String? = nil
    var sourceName: String? = nil
    var importSourceRaw: String = ImportSource.manual.rawValue

    @Attribute(.externalStorage)
    var imageData: Data? = nil

    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \IngredientItem.recipe)
    var ingredients: [IngredientItem]? = []

    @Relationship(deleteRule: .cascade, inverse: \RecipeStep.recipe)
    var steps: [RecipeStep]? = []

    init(
        id: UUID = UUID(),
        title: String = "",
        summary: String = "",
        prepMinutes: Int = 0,
        cookMinutes: Int = 0,
        servings: Int = 4,
        tags: [String] = [],
        isFavorite: Bool = false,
        notes: String = "",
        sourceURL: String? = nil,
        sourceName: String? = nil,
        importSource: ImportSource = .manual,
        imageData: Data? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.prepMinutes = prepMinutes
        self.cookMinutes = cookMinutes
        self.servings = max(1, servings)
        self.tagsRaw = Self.encodeTags(tags)
        self.isFavorite = isFavorite
        self.notes = notes
        self.sourceURL = sourceURL
        self.sourceName = sourceName
        self.importSourceRaw = importSource.rawValue
        self.imageData = imageData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var sortedIngredients: [IngredientItem] {
        (ingredients ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    var sortedSteps: [RecipeStep] {
        (steps ?? []).sorted { $0.stepNumber < $1.stepNumber }
    }

    var totalMinutes: Int {
        max(0, prepMinutes) + max(0, cookMinutes)
    }

    var tags: [String] {
        get {
            tagsRaw
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            tagsRaw = Self.encodeTags(newValue)
        }
    }

    var importSource: ImportSource {
        get { ImportSource(rawValue: importSourceRaw) ?? .manual }
        set { importSourceRaw = newValue.rawValue }
    }

    var formattedTotalTime: String {
        Self.formatDuration(minutes: totalMinutes)
    }

    static func formatDuration(minutes: Int) -> String {
        guard minutes > 0 else { return "Flexible" }
        let hours = minutes / 60
        let mins = minutes % 60
        if hours > 0 && mins > 0 {
            return "\(hours) hr \(mins) min"
        } else if hours > 0 {
            return "\(hours) hr"
        } else {
            return "\(mins) min"
        }
    }

    private static func encodeTags(_ tags: [String]) -> String {
        var seen = Set<String>()
        var cleaned: [String] = []
        for raw in tags {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if seen.insert(key).inserted {
                cleaned.append(trimmed)
            }
        }
        return cleaned.joined(separator: ",")
    }
}
