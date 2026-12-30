import Foundation
import SwiftData

@Model
final class MealPlanEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    var mealSlotRaw: String = MealSlot.dinner.rawValue
    var recipeID: UUID? = nil
    var recipeTitleSnapshot: String = ""
    var servings: Int = 4

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        mealSlot: MealSlot = .dinner,
        recipeID: UUID? = nil,
        recipeTitleSnapshot: String = "",
        servings: Int = 4
    ) {
        self.id = id
        self.date = Calendar.current.startOfDay(for: date)
        self.mealSlotRaw = mealSlot.rawValue
        self.recipeID = recipeID
        self.recipeTitleSnapshot = recipeTitleSnapshot
        self.servings = max(1, servings)
    }

    var mealSlot: MealSlot {
        get { MealSlot(rawValue: mealSlotRaw) ?? .dinner }
        set { mealSlotRaw = newValue.rawValue }
    }
}
