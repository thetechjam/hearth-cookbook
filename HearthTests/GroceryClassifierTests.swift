import XCTest
@testable import Hearth

final class GroceryClassifierTests: XCTestCase {

    // MARK: - Aisle Classification

    func testClassifyAllMainAisles() {
        XCTAssertEqual(GroceryClassifier.classify("baby spinach"), .produce)
        XCTAssertEqual(GroceryClassifier.classify("yellow onion"), .produce)
        XCTAssertEqual(GroceryClassifier.classify("garlic"), .produce)
        XCTAssertEqual(GroceryClassifier.classify("fresh basil"), .produce)

        XCTAssertEqual(GroceryClassifier.classify("chicken breast"), .meatAndSeafood)
        XCTAssertEqual(GroceryClassifier.classify("atlantic salmon"), .meatAndSeafood)
        XCTAssertEqual(GroceryClassifier.classify("ground beef"), .meatAndSeafood)

        XCTAssertEqual(GroceryClassifier.classify("butter"), .dairyAndEggs)
        XCTAssertEqual(GroceryClassifier.classify("whole milk"), .dairyAndEggs)
        XCTAssertEqual(GroceryClassifier.classify("parmesan cheese"), .dairyAndEggs)
        XCTAssertEqual(GroceryClassifier.classify("large eggs"), .dairyAndEggs)

        XCTAssertEqual(GroceryClassifier.classify("sourdough bread"), .bakery)
        XCTAssertEqual(GroceryClassifier.classify("french baguette"), .bakery)
        XCTAssertEqual(GroceryClassifier.classify("flour tortillas"), .bakery)

        XCTAssertEqual(GroceryClassifier.classify("all-purpose flour"), .pantry)
        XCTAssertEqual(GroceryClassifier.classify("spaghetti"), .pantry)
        XCTAssertEqual(GroceryClassifier.classify("arborio rice"), .pantry)
        XCTAssertEqual(GroceryClassifier.classify("walnuts"), .pantry)

        XCTAssertEqual(GroceryClassifier.classify("diced tomatoes"), .cannedAndJarred)
        XCTAssertEqual(GroceryClassifier.classify("vegetable broth"), .cannedAndJarred)
        XCTAssertEqual(GroceryClassifier.classify("black beans"), .cannedAndJarred)
        XCTAssertEqual(GroceryClassifier.classify("tahini"), .cannedAndJarred)

        XCTAssertEqual(GroceryClassifier.classify("extra-virgin olive oil"), .spicesAndOils)
        XCTAssertEqual(GroceryClassifier.classify("kosher salt"), .spicesAndOils)
        XCTAssertEqual(GroceryClassifier.classify("smoked paprika"), .spicesAndOils)
        XCTAssertEqual(GroceryClassifier.classify("balsamic vinegar"), .spicesAndOils)

        XCTAssertEqual(GroceryClassifier.classify("frozen blueberries"), .frozen)
        XCTAssertEqual(GroceryClassifier.classify("puff pastry"), .frozen)
        XCTAssertEqual(GroceryClassifier.classify("edamame"), .frozen)

        XCTAssertEqual(GroceryClassifier.classify("red wine"), .beverages)
        XCTAssertEqual(GroceryClassifier.classify("espresso"), .beverages)
        XCTAssertEqual(GroceryClassifier.classify("sparkling water"), .beverages)
        XCTAssertEqual(GroceryClassifier.classify("apple cider"), .beverages)

        XCTAssertEqual(GroceryClassifier.classify("parchment paper"), .other)
        XCTAssertEqual(GroceryClassifier.classify("aluminum foil"), .other)
    }

    // MARK: - Name Normalization

    func testNormalizeNameStripsModifiersAndSingularizes() {
        XCTAssertEqual(GroceryClassifier.normalizeName("Fresh Chopped Heirloom Tomatoes"), "tomato")
        XCTAssertEqual(GroceryClassifier.normalizeName("Organic Baby Spinach"), "spinach")
        XCTAssertEqual(GroceryClassifier.normalizeName("Extra-Virgin Olive Oil"), "olive oil")
        XCTAssertEqual(GroceryClassifier.normalizeName("Large Yellow Onions"), "yellow onion")
        XCTAssertEqual(GroceryClassifier.normalizeName("Ripe Strawberries"), "strawberry")
        XCTAssertEqual(GroceryClassifier.normalizeName("Boneless, Skinless Chicken Breasts"), "chicken breast")
        XCTAssertEqual(GroceryClassifier.normalizeName("Watercress"), "watercress")
        XCTAssertEqual(GroceryClassifier.normalizeName("Fresh"), "fresh")
    }

    // MARK: - Quantity Combining

    func testCombineQuantitiesCompatibleUSVolume() throws {
        let tspAndTbsp = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 3, unitA: "tsp", qtyB: 1, unitB: "tbsp")
        )
        XCTAssertEqual(tspAndTbsp.0, 2.0, accuracy: 0.001)
        XCTAssertEqual(tspAndTbsp.1, "tbsp")

        let tbspAndCup = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 8, unitA: "tbsp", qtyB: 0.5, unitB: "cup")
        )
        XCTAssertEqual(tbspAndCup.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(tbspAndCup.1, "cup")

        let cupAndFlOz = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 1, unitA: "cup", qtyB: 4, unitB: "fl oz")
        )
        XCTAssertEqual(cupAndFlOz.0, 1.5, accuracy: 0.001)
        XCTAssertEqual(cupAndFlOz.1, "cup")
    }

    func testCombineQuantitiesCompatibleWeightsAndMetricVolume() throws {
        let ozAndLbToLb = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 8, unitA: "oz", qtyB: 0.5, unitB: "lb")
        )
        XCTAssertEqual(ozAndLbToLb.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(ozAndLbToLb.1, "lb")

        let ozAndLbToOz = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 4, unitA: "oz", qtyB: 0.25, unitB: "lb")
        )
        XCTAssertEqual(ozAndLbToOz.0, 8.0, accuracy: 0.001)
        XCTAssertEqual(ozAndLbToOz.1, "oz")

        let gAndKgToKg = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 500, unitA: "g", qtyB: 0.5, unitB: "kg")
        )
        XCTAssertEqual(gAndKgToKg.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(gAndKgToKg.1, "kg")

        let gAndKgToG = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 250, unitA: "g", qtyB: 0.25, unitB: "kg")
        )
        XCTAssertEqual(gAndKgToG.0, 500.0, accuracy: 0.001)
        XCTAssertEqual(gAndKgToG.1, "g")

        let mlAndLToL = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 500, unitA: "ml", qtyB: 0.5, unitB: "l")
        )
        XCTAssertEqual(mlAndLToL.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(mlAndLToL.1, "l")

        let mlAndLToML = try XCTUnwrap(
            GroceryClassifier.combineQuantities(qtyA: 250, unitA: "ml", qtyB: 0.25, unitB: "l")
        )
        XCTAssertEqual(mlAndLToML.0, 500.0, accuracy: 0.001)
        XCTAssertEqual(mlAndLToML.1, "ml")
    }

    func testCombineQuantitiesRejectsIncompatibleUnits() {
        XCTAssertNil(GroceryClassifier.combineQuantities(qtyA: 1, unitA: "cup", qtyB: 200, unitB: "g"))
        XCTAssertNil(GroceryClassifier.combineQuantities(qtyA: 4, unitA: "oz", qtyB: 100, unitB: "ml"))
        XCTAssertNil(GroceryClassifier.combineQuantities(qtyA: 2, unitA: "clove", qtyB: 1, unitB: "tsp"))
        XCTAssertNil(GroceryClassifier.combineQuantities(qtyA: 1, unitA: "lb", qtyB: 1, unitB: "kg"))
        XCTAssertNil(GroceryClassifier.combineQuantities(qtyA: 2, unitA: "cup", qtyB: 1, unitB: nil))
        XCTAssertNil(GroceryClassifier.combineQuantities(qtyA: nil, unitA: "cup", qtyB: 2, unitB: "tbsp"))
    }

    // MARK: - Merging Ingredients Into Grocery List

    func testMergeUpdatesExistingUncheckedItemAndAppendsSource() {
        let existing = GroceryItem(
            name: "Yellow Onion",
            quantity: 1,
            unit: nil,
            aisle: .produce,
            isChecked: false,
            sourceRecipeTitle: "French Onion Soup"
        )
        let incoming = [
            ParsedIngredient(
                rawText: "2 large yellow onions",
                quantity: 2,
                unit: nil,
                name: "large yellow onions"
            )
        ]

        let actions = GroceryClassifier.mergeIngredients(
            incoming,
            sourceRecipeTitle: "Beef Stew",
            into: [existing]
        )

        XCTAssertEqual(actions.count, 1)
        if case let .updateExisting(item, newQuantity, newUnit, appendedSource) = actions[0] {
            XCTAssertTrue(item === existing)
            XCTAssertEqual(newQuantity, 3.0, accuracy: 0.001)
            XCTAssertNil(newUnit)
            XCTAssertEqual(appendedSource, "French Onion Soup, Beef Stew")
        } else {
            XCTFail("Expected .updateExisting action for matching unchecked item")
        }
    }

    func testMergeIgnoresCheckedItemsAndInsertsNew() {
        let checkedItem = GroceryItem(
            name: "Garlic",
            quantity: 2,
            unit: "clove",
            aisle: .produce,
            isChecked: true,
            sourceRecipeTitle: "Pasta"
        )
        let incoming = [
            ParsedIngredient(
                rawText: "3 cloves garlic",
                quantity: 3,
                unit: "clove",
                name: "garlic"
            )
        ]

        let actions = GroceryClassifier.mergeIngredients(
            incoming,
            sourceRecipeTitle: "Stir Fry",
            into: [checkedItem]
        )

        XCTAssertEqual(actions.count, 1)
        if case let .insertNew(name, quantity, unit, aisle, sourceTitle) = actions[0] {
            XCTAssertEqual(name, "garlic")
            XCTAssertEqual(quantity ?? 0, 3.0, accuracy: 0.001)
            XCTAssertEqual(unit, "clove")
            XCTAssertEqual(aisle, .produce)
            XCTAssertEqual(sourceTitle, "Stir Fry")
        } else {
            XCTFail("Expected .insertNew action when existing matching item is already checked")
        }
    }

    func testMergeCombinesDuplicatesWithinSameBatch() {
        let batch = [
            ParsedIngredient(
                rawText: "1 tbsp olive oil",
                quantity: 1,
                unit: "tbsp",
                name: "olive oil"
            ),
            ParsedIngredient(
                rawText: "3 tsp extra-virgin olive oil",
                quantity: 3,
                unit: "tsp",
                name: "extra-virgin olive oil"
            )
        ]

        let actions = GroceryClassifier.mergeIngredients(
            batch,
            sourceRecipeTitle: "Roasted Vegetables",
            into: []
        )

        XCTAssertEqual(actions.count, 1)
        if case let .insertNew(_, quantity, unit, aisle, sourceTitle) = actions[0] {
            XCTAssertEqual(quantity ?? 0, 2.0, accuracy: 0.001)
            XCTAssertEqual(unit, "tbsp")
            XCTAssertEqual(aisle, .spicesAndOils)
            XCTAssertEqual(sourceTitle, "Roasted Vegetables")
        } else {
            XCTFail("Expected single merged .insertNew action for duplicate ingredients in the same batch")
        }
    }

    func testMergeInsertsNewWhenExistingUnitsAreIncompatible() {
        let existing = GroceryItem(
            name: "All-Purpose Flour",
            quantity: 2,
            unit: "cup",
            aisle: .pantry,
            isChecked: false,
            sourceRecipeTitle: "Pancakes"
        )
        let incoming = [
            ParsedIngredient(
                rawText: "250 g all-purpose flour",
                quantity: 250,
                unit: "g",
                name: "all-purpose flour"
            )
        ]

        let actions = GroceryClassifier.mergeIngredients(
            incoming,
            sourceRecipeTitle: "Bread",
            into: [existing]
        )

        XCTAssertEqual(actions.count, 1)
        if case let .insertNew(name, quantity, unit, aisle, sourceTitle) = actions[0] {
            XCTAssertEqual(name, "all-purpose flour")
            XCTAssertEqual(quantity ?? 0, 250.0, accuracy: 0.001)
            XCTAssertEqual(unit, "g")
            XCTAssertEqual(aisle, .pantry)
            XCTAssertEqual(sourceTitle, "Bread")
        } else {
            XCTFail("Expected .insertNew action when units cannot be combined")
        }
    }
}
