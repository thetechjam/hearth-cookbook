import Foundation
import SwiftData

@Model
final class RecipeStep {
    var id: UUID = UUID()
    var stepNumber: Int = 1
    var instruction: String = ""
    var recipe: Recipe? = nil

    init(
        id: UUID = UUID(),
        stepNumber: Int = 1,
        instruction: String = "",
        recipe: Recipe? = nil
    ) {
        self.id = id
        self.stepNumber = stepNumber
        self.instruction = instruction
        self.recipe = recipe
    }
}
