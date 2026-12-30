import Foundation
import SwiftData

@Model
final class GroceryItem {
    var id: UUID = UUID()
    var name: String = ""
    var quantity: Double? = nil
    var unit: String? = nil
    var aisleRaw: String = GroceryAisle.other.rawValue
    var isChecked: Bool = false
    var sourceRecipeTitle: String? = nil
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String = "",
        quantity: Double? = nil,
        unit: String? = nil,
        aisle: GroceryAisle = .other,
        isChecked: Bool = false,
        sourceRecipeTitle: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.aisleRaw = aisle.rawValue
        self.isChecked = isChecked
        self.sourceRecipeTitle = sourceRecipeTitle
        self.createdAt = createdAt
    }

    var aisle: GroceryAisle {
        get { GroceryAisle(rawValue: aisleRaw) ?? .other }
        set { aisleRaw = newValue.rawValue }
    }

    var formattedQuantityLine: String {
        IngredientParser.formatDisplay(
            quantity: quantity,
            quantityMax: nil,
            unit: unit,
            scale: 1.0,
            preference: .original
        )
    }
}
