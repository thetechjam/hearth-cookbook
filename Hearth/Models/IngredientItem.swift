import Foundation
import SwiftData

@Model
final class IngredientItem {
    var id: UUID = UUID()
    var rawText: String = ""
    var name: String = ""
    var quantity: Double? = nil
    var quantityMax: Double? = nil
    var unit: String? = nil
    var notes: String? = nil
    var sortOrder: Int = 0
    var recipe: Recipe? = nil

    init(
        id: UUID = UUID(),
        rawText: String = "",
        name: String = "",
        quantity: Double? = nil,
        quantityMax: Double? = nil,
        unit: String? = nil,
        notes: String? = nil,
        sortOrder: Int = 0,
        recipe: Recipe? = nil
    ) {
        self.id = id
        self.rawText = rawText
        self.name = name
        self.quantity = quantity
        self.quantityMax = quantityMax
        self.unit = unit
        self.notes = notes
        self.sortOrder = sortOrder
        self.recipe = recipe
    }

    var asParsedIngredient: ParsedIngredient {
        ParsedIngredient(
            rawText: rawText.isEmpty ? name : rawText,
            quantity: quantity,
            quantityMax: quantityMax,
            unit: unit,
            name: name,
            notes: notes
        )
    }
}
