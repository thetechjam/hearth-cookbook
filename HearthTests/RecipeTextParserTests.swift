import XCTest
@testable import Hearth

final class RecipeTextParserTests: XCTestCase {

    // MARK: - Empty Input

    func testParseEmptyInputReturnsDefaultDraft() {
        let draft = RecipeTextParser.parse(text: "   \n\n\t  ")
        XCTAssertEqual(draft.title, "")
        XCTAssertEqual(draft.summary, "")
        XCTAssertEqual(draft.prepMinutes, 0)
        XCTAssertEqual(draft.cookMinutes, 0)
        XCTAssertEqual(draft.servings, 4)
        XCTAssertTrue(draft.ingredients.isEmpty)
        XCTAssertTrue(draft.steps.isEmpty)
        XCTAssertEqual(draft.notes, "")
        XCTAssertEqual(draft.importSource, .pastedText)
    }

    // MARK: - Structured Recipe Parsing

    func testParseStructuredRecipeWithAllSections() {
        let text = """
        # Weeknight Lemon Herb Salmon
        Bright, flaky roasted salmon with garlic and fresh dill.
        Prep Time: 15 min | Cook Time: 25 min | Serves: 6
        Tags: Seafood, Weeknight, Healthy

        Ingredients:
        - 6 salmon fillets
        - 2 tbsp olive oil
        - 1 lemon, thinly sliced
        - 2 cloves garlic, minced

        Directions:
        1. Preheat the oven to 400°F and line a baking sheet with parchment.
        2. Brush the salmon with olive oil and top with garlic and lemon slices.
        3. Bake for 15 to 18 minutes until the fish flakes easily with a fork.

        Notes:
        - Serve immediately with steamed rice.
        - Leftovers keep in the refrigerator for up to 2 days.

        Nutrition Facts:
        Calories: 380 kcal
        """

        let draft = RecipeTextParser.parse(text: text)

        XCTAssertEqual(draft.title, "Weeknight Lemon Herb Salmon")
        XCTAssertEqual(draft.summary, "Bright, flaky roasted salmon with garlic and fresh dill.")
        XCTAssertEqual(draft.prepMinutes, 15)
        XCTAssertEqual(draft.cookMinutes, 25)
        XCTAssertEqual(draft.servings, 6)
        XCTAssertEqual(draft.tags, ["Seafood", "Weeknight", "Healthy"])

        XCTAssertEqual(draft.ingredients.count, 4)
        XCTAssertEqual(draft.ingredients[0].quantity ?? 0, 6.0, accuracy: 0.001)
        XCTAssertEqual(draft.ingredients[0].name, "salmon fillets")
        XCTAssertEqual(draft.ingredients[1].unit, "tbsp")
        XCTAssertEqual(draft.ingredients[1].name, "olive oil")
        XCTAssertEqual(draft.ingredients[2].notes, "thinly sliced")
        XCTAssertEqual(draft.ingredients[3].unit, "clove")
        XCTAssertEqual(draft.ingredients[3].notes, "minced")

        XCTAssertEqual(draft.steps, [
            "Preheat the oven to 400°F and line a baking sheet with parchment.",
            "Brush the salmon with olive oil and top with garlic and lemon slices.",
            "Bake for 15 to 18 minutes until the fish flakes easily with a fork."
        ])

        XCTAssertEqual(
            draft.notes,
            "Serve immediately with steamed rice.\nLeftovers keep in the refrigerator for up to 2 days."
        )
    }

    func testTotalTimeReconcilesMissingCookMinutes() {
        let text = """
        Slow-Simmered Tomato Ragù
        Prep Time: 10 minutes
        Total Time: 1 hr 10 min
        Yield: 1 pot (8 servings)

        Ingredients
        2 (14 oz) cans crushed tomatoes

        Instructions
        1. Simmer gently until rich and thick.
        """

        let draft = RecipeTextParser.parse(text: text)
        XCTAssertEqual(draft.prepMinutes, 10)
        XCTAssertEqual(draft.cookMinutes, 60)
        XCTAssertEqual(draft.servings, 8)
    }

    // MARK: - Sub-headers Inside Ingredients

    func testIngredientSubheadersAreSkipped() {
        let text = """
        Crispy Tofu Grain Bowls

        Ingredients
        For the Tofu:
        1 package extra-firm tofu
        1 tbsp cornstarch

        For the Sauce
        2 tbsp soy sauce
        1 tbsp maple syrup

        Dressing:
        2 tbsp tahini

        Method
        1. Toss tofu with cornstarch and roast until crisp.
        2. Whisk the sauce ingredients and drizzle over bowls.
        """

        let draft = RecipeTextParser.parse(text: text)
        XCTAssertEqual(draft.title, "Crispy Tofu Grain Bowls")
        XCTAssertEqual(draft.ingredients.count, 5)
        XCTAssertEqual(
            draft.ingredients.map(\.name),
            ["extra-firm tofu", "cornstarch", "soy sauce", "maple syrup", "tahini"]
        )
        XCTAssertEqual(draft.steps.count, 2)
    }

    // MARK: - OCR Hyphenation, Line Wraps & Page Noise Cleanup

    func testOCRHyphenationLineWrapAndPageNumberCleanup() {
        let text = """
        Page 42
        Caramelized Onion Soup

        Ingredients:
        4 large yellow onions, thinly sliced
        3 tbsp butter

        Instructions:
        1. Melt the butter in a heavy Dutch oven over medium heat until
        foaming and fragrant.
        2. Add the sliced onions and sim-
        mer gently for 35 minutes until deeply caramel-
        ized and sweet.
        128
        """

        let draft = RecipeTextParser.parse(text: text, source: .cookbookScan)
        XCTAssertEqual(draft.title, "Caramelized Onion Soup")
        XCTAssertEqual(draft.importSource, .cookbookScan)
        XCTAssertEqual(draft.ingredients.count, 2)
        XCTAssertEqual(draft.steps, [
            "Melt the butter in a heavy Dutch oven over medium heat until foaming and fragrant.",
            "Add the sliced onions and simmer gently for 35 minutes until deeply caramelized and sweet."
        ])
    }

    // MARK: - Headerless OCR Heuristic Fallback

    func testHeaderlessHeuristicSeparatesIngredientsAndSteps() {
        let text = """
        Grandma's Skillet Cornbread
        Serves 8

        1 1/2 cups yellow cornmeal
        1/2 cup all-purpose flour
        1 cup buttermilk
        2 large eggs
        Salt and freshly ground black pepper

        1. Preheat oven to 425°F with a cast-iron skillet inside.
        Whisk together the cornmeal, flour, buttermilk, and eggs in a large bowl.
        Pour the batter into the hot skillet and bake for 22 minutes.
        """

        let draft = RecipeTextParser.parse(text: text, source: .cookbookScan)
        XCTAssertEqual(draft.title, "Grandma's Skillet Cornbread")
        XCTAssertEqual(draft.servings, 8)
        XCTAssertEqual(draft.ingredients.count, 5)
        XCTAssertEqual(draft.ingredients[0].quantity ?? 0, 1.5, accuracy: 0.001)
        XCTAssertEqual(draft.ingredients[0].unit, "cup")
        XCTAssertEqual(draft.ingredients[0].name, "yellow cornmeal")
        XCTAssertEqual(draft.ingredients[4].name, "Salt and freshly ground black pepper")

        XCTAssertEqual(draft.steps, [
            "Preheat oven to 425°F with a cast-iron skillet inside.",
            "Whisk together the cornmeal, flour, buttermilk, and eggs in a large bowl.",
            "Pour the batter into the hot skillet and bake for 22 minutes."
        ])
    }

    // MARK: - Custom ImportSource Propagation

    func testImportSourcePropagation() {
        let sample = """
        Quick Toast
        Ingredients:
        2 slices sourdough bread
        Steps:
        1. Toast until golden.
        """

        XCTAssertEqual(RecipeTextParser.parse(text: sample).importSource, .pastedText)
        XCTAssertEqual(RecipeTextParser.parse(text: sample, source: .cookbookScan).importSource, .cookbookScan)
        XCTAssertEqual(RecipeTextParser.parse(text: sample, source: .manual).importSource, .manual)
        XCTAssertEqual(RecipeTextParser.parse(text: sample, source: .webURL).importSource, .webURL)
    }
}
