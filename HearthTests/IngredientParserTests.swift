import XCTest
@testable import Hearth

final class IngredientParserTests: XCTestCase {

    // MARK: - Empty & Basic Inputs

    func testParseEmptyAndWhitespaceOnly() {
        let empty = IngredientParser.parse("")
        XCTAssertEqual(empty.rawText, "")
        XCTAssertNil(empty.quantity)
        XCTAssertNil(empty.quantityMax)
        XCTAssertNil(empty.unit)
        XCTAssertEqual(empty.name, "")
        XCTAssertNil(empty.notes)

        let whitespace = IngredientParser.parse("   \n\t  ")
        XCTAssertEqual(whitespace.rawText, "")
        XCTAssertNil(whitespace.quantity)
        XCTAssertEqual(whitespace.name, "")
    }

    func testParseUnitlessIngredient() {
        let parsed = IngredientParser.parse("Salt and freshly ground black pepper")
        XCTAssertNil(parsed.quantity)
        XCTAssertNil(parsed.quantityMax)
        XCTAssertNil(parsed.unit)
        XCTAssertEqual(parsed.name, "Salt and freshly ground black pepper")
        XCTAssertNil(parsed.notes)
    }

    // MARK: - Quantities: Unicode Fractions, Mixed Numbers, Ranges, Fractions, Decimals

    func testParseUnicodeFractions() {
        let mixed = IngredientParser.parse("1½ cups all-purpose flour")
        XCTAssertEqual(mixed.rawText, "1½ cups all-purpose flour")
        XCTAssertEqual(mixed.quantity ?? 0, 1.5, accuracy: 0.0001)
        XCTAssertNil(mixed.quantityMax)
        XCTAssertEqual(mixed.unit, "cup")
        XCTAssertEqual(mixed.name, "all-purpose flour")
        XCTAssertNil(mixed.notes)

        let standalone = IngredientParser.parse("¾ tsp kosher salt")
        XCTAssertEqual(standalone.quantity ?? 0, 0.75, accuracy: 0.0001)
        XCTAssertNil(standalone.quantityMax)
        XCTAssertEqual(standalone.unit, "tsp")
        XCTAssertEqual(standalone.name, "kosher salt")

        let third = IngredientParser.parse("⅓ cup heavy cream")
        XCTAssertEqual(third.quantity ?? 0, 1.0 / 3.0, accuracy: 0.0001)
        XCTAssertEqual(third.unit, "cup")
        XCTAssertEqual(third.name, "heavy cream")
    }

    func testParseMixedNumbers() {
        let parsed = IngredientParser.parse("1 1/2 cups whole milk")
        XCTAssertEqual(parsed.quantity ?? 0, 1.5, accuracy: 0.0001)
        XCTAssertNil(parsed.quantityMax)
        XCTAssertEqual(parsed.unit, "cup")
        XCTAssertEqual(parsed.name, "whole milk")

        let pounds = IngredientParser.parse("2 3/4 lb chicken thighs")
        XCTAssertEqual(pounds.quantity ?? 0, 2.75, accuracy: 0.0001)
        XCTAssertEqual(pounds.unit, "lb")
        XCTAssertEqual(pounds.name, "chicken thighs")
    }

    func testParseQuantityRanges() {
        let hyphenRange = IngredientParser.parse("2-3 cloves garlic")
        XCTAssertEqual(hyphenRange.quantity ?? 0, 2.0, accuracy: 0.0001)
        XCTAssertEqual(hyphenRange.quantityMax ?? 0, 3.0, accuracy: 0.0001)
        XCTAssertEqual(hyphenRange.unit, "clove")
        XCTAssertEqual(hyphenRange.name, "garlic")

        let wordRange = IngredientParser.parse("2 to 3 tablespoons olive oil")
        XCTAssertEqual(wordRange.quantity ?? 0, 2.0, accuracy: 0.0001)
        XCTAssertEqual(wordRange.quantityMax ?? 0, 3.0, accuracy: 0.0001)
        XCTAssertEqual(wordRange.unit, "tbsp")
        XCTAssertEqual(wordRange.name, "olive oil")

        let enDashRange = IngredientParser.parse("1–2 tsp red pepper flakes")
        XCTAssertEqual(enDashRange.quantity ?? 0, 1.0, accuracy: 0.0001)
        XCTAssertEqual(enDashRange.quantityMax ?? 0, 2.0, accuracy: 0.0001)
        XCTAssertEqual(enDashRange.unit, "tsp")
        XCTAssertEqual(enDashRange.name, "red pepper flakes")
    }

    func testParseSimpleFractionsAndDecimals() {
        let fraction = IngredientParser.parse("3/4 cup brown sugar")
        XCTAssertEqual(fraction.quantity ?? 0, 0.75, accuracy: 0.0001)
        XCTAssertNil(fraction.quantityMax)
        XCTAssertEqual(fraction.unit, "cup")
        XCTAssertEqual(fraction.name, "brown sugar")

        let decimal = IngredientParser.parse("1.5 kg russet potatoes")
        XCTAssertEqual(decimal.quantity ?? 0, 1.5, accuracy: 0.0001)
        XCTAssertNil(decimal.quantityMax)
        XCTAssertEqual(decimal.unit, "kg")
        XCTAssertEqual(decimal.name, "russet potatoes")

        let smallDecimal = IngredientParser.parse("0.25 tsp cayenne pepper")
        XCTAssertEqual(smallDecimal.quantity ?? 0, 0.25, accuracy: 0.0001)
        XCTAssertEqual(smallDecimal.unit, "tsp")
        XCTAssertEqual(smallDecimal.name, "cayenne pepper")
    }

    // MARK: - Pack Sizes & "of" Stripping

    func testParsePackSizes() {
        let cans = IngredientParser.parse("2 (14 oz) cans diced tomatoes")
        XCTAssertEqual(cans.quantity ?? 0, 2.0, accuracy: 0.0001)
        XCTAssertNil(cans.quantityMax)
        XCTAssertEqual(cans.unit, "can")
        XCTAssertEqual(cans.name, "diced tomatoes")
        XCTAssertEqual(cans.notes, "(14 oz)")

        let canWithOfAndPrepNote = IngredientParser.parse("1 (14.5 oz) can of black beans, drained and rinsed")
        XCTAssertEqual(canWithOfAndPrepNote.quantity ?? 0, 1.0, accuracy: 0.0001)
        XCTAssertEqual(canWithOfAndPrepNote.unit, "can")
        XCTAssertEqual(canWithOfAndPrepNote.name, "black beans")
        XCTAssertEqual(canWithOfAndPrepNote.notes, "(14.5 oz), drained and rinsed")

        let ofConnector = IngredientParser.parse("1 cup of granulated sugar")
        XCTAssertEqual(ofConnector.quantity ?? 0, 1.0, accuracy: 0.0001)
        XCTAssertEqual(ofConnector.unit, "cup")
        XCTAssertEqual(ofConnector.name, "granulated sugar")
    }

    // MARK: - Canonical Unit Normalization

    func testCanonicalUnitNormalization() {
        let cases: [(input: String, expectedUnit: String, expectedName: String)] = [
            ("2 tablespoons olive oil", "tbsp", "olive oil"),
            ("1 tbsp. honey", "tbsp", "honey"),
            ("3 teaspoons vanilla extract", "tsp", "vanilla extract"),
            ("4 cloves garlic", "clove", "garlic"),
            ("8 fluid ounces vegetable stock", "fl oz", "vegetable stock"),
            ("6 ounces cream cheese", "oz", "cream cheese"),
            ("2 pounds ground beef", "lb", "ground beef"),
            ("500 grams cherry tomatoes", "g", "cherry tomatoes"),
            ("250 milliliters buttermilk", "ml", "buttermilk"),
            ("1 litre water", "l", "water"),
            ("2 bunches fresh cilantro", "bunch", "fresh cilantro"),
            ("3 sprigs fresh thyme", "sprig", "fresh thyme"),
            ("4 slices sourdough bread", "slice", "sourdough bread"),
            ("1 pkg. active dry yeast", "package", "active dry yeast"),
            ("2 stalks celery", "stalk", "celery")
        ]

        for testCase in cases {
            let parsed = IngredientParser.parse(testCase.input)
            XCTAssertEqual(parsed.unit, testCase.expectedUnit, "Failed unit for: \(testCase.input)")
            XCTAssertEqual(parsed.name, testCase.expectedName, "Failed name for: \(testCase.input)")
        }
    }

    // MARK: - Prep Notes & Leading Bullets

    func testTrailingCommaAndParentheticalNotes() {
        let commaNote = IngredientParser.parse("2 cloves garlic, finely chopped")
        XCTAssertEqual(commaNote.quantity ?? 0, 2.0, accuracy: 0.0001)
        XCTAssertEqual(commaNote.unit, "clove")
        XCTAssertEqual(commaNote.name, "garlic")
        XCTAssertEqual(commaNote.notes, "finely chopped")

        let parenNote = IngredientParser.parse("1 cup fresh basil leaves (packed)")
        XCTAssertEqual(parenNote.quantity ?? 0, 1.0, accuracy: 0.0001)
        XCTAssertEqual(parenNote.unit, "cup")
        XCTAssertEqual(parenNote.name, "fresh basil leaves")
        XCTAssertEqual(parenNote.notes, "packed")

        let bothNotes = IngredientParser.parse("2 stalks celery (trimmed), thinly sliced")
        XCTAssertEqual(bothNotes.name, "celery")
        XCTAssertEqual(bothNotes.notes, "thinly sliced, trimmed")
    }

    func testLeadingBulletsStripped() {
        let bullet = IngredientParser.parse("• 2 cups baby spinach")
        XCTAssertEqual(bullet.quantity ?? 0, 2.0, accuracy: 0.0001)
        XCTAssertEqual(bullet.unit, "cup")
        XCTAssertEqual(bullet.name, "baby spinach")
        XCTAssertEqual(bullet.rawText, "• 2 cups baby spinach")

        let dash = IngredientParser.parse("- 1 tbsp butter")
        XCTAssertEqual(dash.quantity ?? 0, 1.0, accuracy: 0.0001)
        XCTAssertEqual(dash.unit, "tbsp")
        XCTAssertEqual(dash.name, "butter")

        let asterisk = IngredientParser.parse("* 3/4 tsp black pepper")
        XCTAssertEqual(asterisk.quantity ?? 0, 0.75, accuracy: 0.0001)
        XCTAssertEqual(asterisk.unit, "tsp")
        XCTAssertEqual(asterisk.name, "black pepper")

        let checkbox = IngredientParser.parse("☐ 1 bunch scallions")
        XCTAssertEqual(checkbox.quantity ?? 0, 1.0, accuracy: 0.0001)
        XCTAssertEqual(checkbox.unit, "bunch")
        XCTAssertEqual(checkbox.name, "scallions")
    }

    // MARK: - Quantity Formatting

    func testFormatQuantityUnicodeAndDecimals() {
        XCTAssertEqual(IngredientParser.formatQuantity(0), "")
        XCTAssertEqual(IngredientParser.formatQuantity(-2), "")
        XCTAssertEqual(IngredientParser.formatQuantity(.nan), "")
        XCTAssertEqual(IngredientParser.formatQuantity(.infinity), "")

        XCTAssertEqual(IngredientParser.formatQuantity(0.125), "⅛")
        XCTAssertEqual(IngredientParser.formatQuantity(0.25), "¼")
        XCTAssertEqual(IngredientParser.formatQuantity(1.0 / 3.0), "⅓")
        XCTAssertEqual(IngredientParser.formatQuantity(0.5), "½")
        XCTAssertEqual(IngredientParser.formatQuantity(2.0 / 3.0), "⅔")
        XCTAssertEqual(IngredientParser.formatQuantity(0.75), "¾")
        XCTAssertEqual(IngredientParser.formatQuantity(1.5), "1½")
        XCTAssertEqual(IngredientParser.formatQuantity(2.0), "2")
        XCTAssertEqual(IngredientParser.formatQuantity(2.99), "3")
        XCTAssertEqual(IngredientParser.formatQuantity(2.19), "2.2")
        XCTAssertEqual(IngredientParser.formatQuantity(12.19), "12")
    }

    // MARK: - Unit Conversion (US <-> Metric)

    func testConvertUSToMetric() {
        let cup = IngredientParser.convert(quantity: 1, unit: "cup", to: .metric)
        XCTAssertEqual(cup.0, 240, accuracy: 0.01)
        XCTAssertEqual(cup.1, "ml")

        let tbsp = IngredientParser.convert(quantity: 2, unit: "tbsp", to: .metric)
        XCTAssertEqual(tbsp.0, 30, accuracy: 0.01)
        XCTAssertEqual(tbsp.1, "ml")

        let tsp = IngredientParser.convert(quantity: 1, unit: "tsp", to: .metric)
        XCTAssertEqual(tsp.0, 5, accuracy: 0.01)
        XCTAssertEqual(tsp.1, "ml")

        let flOz = IngredientParser.convert(quantity: 2, unit: "fl oz", to: .metric)
        XCTAssertEqual(flOz.0, 60, accuracy: 0.01)
        XCTAssertEqual(flOz.1, "ml")

        let oz = IngredientParser.convert(quantity: 4, unit: "oz", to: .metric)
        XCTAssertEqual(oz.0, 115, accuracy: 0.01)
        XCTAssertEqual(oz.1, "g")

        let onePound = IngredientParser.convert(quantity: 1, unit: "lb", to: .metric)
        XCTAssertEqual(onePound.0, 455, accuracy: 0.01)
        XCTAssertEqual(onePound.1, "g")

        let threePounds = IngredientParser.convert(quantity: 3, unit: "lb", to: .metric)
        XCTAssertEqual(threePounds.0, 1.36, accuracy: 0.01)
        XCTAssertEqual(threePounds.1, "kg")
    }

    func testConvertMetricToUS() {
        let mlToCup = IngredientParser.convert(quantity: 240, unit: "ml", to: .us)
        XCTAssertEqual(mlToCup.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(mlToCup.1, "cup")

        let mlToTbsp = IngredientParser.convert(quantity: 30, unit: "ml", to: .us)
        XCTAssertEqual(mlToTbsp.0, 2.0, accuracy: 0.001)
        XCTAssertEqual(mlToTbsp.1, "tbsp")

        let mlToTsp = IngredientParser.convert(quantity: 5, unit: "ml", to: .us)
        XCTAssertEqual(mlToTsp.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(mlToTsp.1, "tsp")

        let liters = IngredientParser.convert(quantity: 1, unit: "l", to: .us)
        XCTAssertEqual(liters.0, 4.22675, accuracy: 0.001)
        XCTAssertEqual(liters.1, "cup")

        let gramsToOz = IngredientParser.convert(quantity: 28.3495, unit: "g", to: .us)
        XCTAssertEqual(gramsToOz.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(gramsToOz.1, "oz")

        let gramsToLb = IngredientParser.convert(quantity: 453.592, unit: "g", to: .us)
        XCTAssertEqual(gramsToLb.0, 1.0, accuracy: 0.001)
        XCTAssertEqual(gramsToLb.1, "lb")

        let kgToLb = IngredientParser.convert(quantity: 1, unit: "kg", to: .us)
        XCTAssertEqual(kgToLb.0, 2.20462, accuracy: 0.001)
        XCTAssertEqual(kgToLb.1, "lb")
    }

    func testConvertPreservesCountUnitsAndOriginalPreference() {
        let clovesMetric = IngredientParser.convert(quantity: 3, unit: "clove", to: .metric)
        XCTAssertEqual(clovesMetric.0, 3)
        XCTAssertEqual(clovesMetric.1, "clove")

        let cansUS = IngredientParser.convert(quantity: 2, unit: "can", to: .us)
        XCTAssertEqual(cansUS.0, 2)
        XCTAssertEqual(cansUS.1, "can")

        let original = IngredientParser.convert(quantity: 2, unit: "cup", to: .original)
        XCTAssertEqual(original.0, 2)
        XCTAssertEqual(original.1, "cup")

        let nilUnit = IngredientParser.convert(quantity: 4, unit: nil, to: .metric)
        XCTAssertEqual(nilUnit.0, 4)
        XCTAssertNil(nilUnit.1)
    }

    // MARK: - Display Formatting, Scaling & Pluralization

    func testFormatDisplayWithScalingAndPluralization() {
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: 0.75, quantityMax: nil, unit: "cup", scale: 2.0),
            "1½ cups"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: 1.0, quantityMax: nil, unit: "cup", scale: 1.0),
            "1 cup"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: 2.0, quantityMax: 3.0, unit: "clove", scale: 1.0),
            "2–3 cloves"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: 1.0, quantityMax: 2.0, unit: "cup", scale: 0.5),
            "½–1 cup"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: 2.0, quantityMax: nil, unit: "tbsp", scale: 1.0),
            "2 tbsp"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: 1.0, quantityMax: nil, unit: "cup", scale: 1.0, preference: .metric),
            "240 ml"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: 2.0, quantityMax: nil, unit: nil, scale: 1.5),
            "3"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: nil, quantityMax: nil, unit: "pinch"),
            "pinch"
        )
        XCTAssertEqual(
            IngredientParser.formatDisplay(quantity: nil, quantityMax: nil, unit: nil),
            ""
        )
    }

    func testDisplayUnitIrregularPlurals() {
        XCTAssertEqual(IngredientParser.displayUnit("bunch", plural: true), "bunches")
        XCTAssertEqual(IngredientParser.displayUnit("bunch", plural: false), "bunch")
        XCTAssertEqual(IngredientParser.displayUnit("pinch", plural: true), "pinches")
        XCTAssertEqual(IngredientParser.displayUnit("dash", plural: true), "dashes")
        XCTAssertEqual(IngredientParser.displayUnit("clove", plural: true), "cloves")
        XCTAssertEqual(IngredientParser.displayUnit("oz", plural: true), "oz")
    }
}
