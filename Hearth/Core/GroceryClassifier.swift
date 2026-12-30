import Foundation

enum GroceryMergeAction {
    case updateExisting(item: GroceryItem, newQuantity: Double, newUnit: String?, appendedSource: String?)
    case insertNew(name: String, quantity: Double?, unit: String?, aisle: GroceryAisle, sourceRecipeTitle: String?)
}

enum GroceryClassifier {
    private static let aisleKeywords: [(GroceryAisle, [String])] = [
        (.spicesAndOils, [
            "olive oil", "vegetable oil", "canola oil", "sesame oil", "avocado oil",
            "coconut oil", "balsamic", "vinegar", "soy sauce", "tamari", "fish sauce",
            "worcestershire", "hot sauce", "sriracha", "salt", "pepper", "paprika",
            "cumin", "coriander", "cardamom", "cinnamon", "nutmeg", "turmeric",
            "oregano", "chili powder", "cayenne", "red pepper flakes", "bay leaf",
            "vanilla extract", "extract", "mustard", "honey", "maple syrup"
        ]),
        (.dairyAndEggs, [
            "butter", "milk", "cream", "half-and-half", "yogurt", "sour cream",
            "cheese", "parmigiano", "parmesan", "mozzarella", "burrata", "ricotta",
            "feta", "cheddar", "gruyere", "goat cheese", "cream cheese", "mascarpone",
            "egg", "buttermilk", "ghee"
        ]),
        (.meatAndSeafood, [
            "chicken", "beef", "steak", "pork", "bacon", "sausage", "prosciutto",
            "turkey", "lamb", "salmon", "cod", "halibut", "tuna", "shrimp", "scallop",
            "crab", "lobster", "mussel", "clam", "pancetta", "anchovy"
        ]),
        (.bakery, [
            "sourdough", "bread", "baguette", "brioche", "tortilla", "pita", "naan",
            "ciabatta", "roll", "bun", "croissant", "bagel", "english muffin"
        ]),
        (.cannedAndJarred, [
            "canned", "diced tomato", "crushed tomato", "tomato paste", "tomato sauce",
            "broth", "stock", "coconut milk", "chickpea", "black bean", "cannellini",
            "kidney bean", "lentil", "capers", "olive", "artichoke", "jam", "preserve",
            "peanut butter", "tahini", "salsa", "pesto"
        ]),
        (.frozen, [
            "frozen", "ice cream", "sorbet", "puff pastry", "phyllo", "edamame", "peas"
        ]),
        (.beverages, [
            "wine", "beer", "coffee", "espresso", "tea", "sparkling water",
            "seltzer", "juice", "cider", "soda", "kombucha"
        ]),
        (.pantry, [
            "flour", "sugar", "baking powder", "baking soda", "yeast", "pasta",
            "spaghetti", "penne", "rigatoni", "gnocchi", "noodle", "rice", "quinoa",
            "farro", "oat", "couscous", "breadcrumb", "panko", "cornstarch", "cocoa",
            "chocolate", "walnut", "almond", "pecan", "pistachio", "pine nut",
            "cashew", "sesame seed", "chia", "raisin", "cranberry", "cracker"
        ]),
        (.produce, [
            "tomato", "onion", "shallot", "garlic", "lemon", "lime", "orange",
            "grapefruit", "apple", "pear", "berry", "strawberry", "blueberry",
            "raspberry", "banana", "avocado", "potato", "carrot", "celery",
            "broccoli", "cauliflower", "spinach", "kale", "arugula", "lettuce",
            "cabbage", "cucumber", "zucchini", "squash", "eggplant", "bell pepper",
            "jalapeno", "mushroom", "asparagus", "green bean", "corn", "scallion",
            "leek", "fennel", "radish", "beet", "ginger", "sage", "basil", "thyme",
            "rosemary", "parsley", "cilantro", "mint", "dill", "chive", "tarragon"
        ])
    ]

    private static let stripModifiers: Set<String> = [
        "fresh", "chopped", "diced", "minced", "sliced", "grated", "finely",
        "roughly", "large", "medium", "small", "organic", "extra-virgin",
        "unsalted", "salted", "kosher", "flaky", "sea", "whole", "ground",
        "peeled", "seeded", "torn", "cracked", "room", "temperature",
        "ripe", "raw", "boneless", "skinless", "baby", "heirloom", "dried"
    ]

    // MARK: - Classification

    static func classify(_ ingredientName: String) -> GroceryAisle {
        let lower = ingredientName.lowercased()
        for (aisle, keywords) in aisleKeywords {
            for keyword in keywords {
                if lower.contains(keyword) {
                    return aisle
                }
            }
        }
        return .other
    }

    // MARK: - Normalization

    static func normalizeName(_ name: String) -> String {
        let cleaned = name
            .lowercased()
            .replacingOccurrences(of: #"[^a-z0-9\s\-]"#, with: " ", options: .regularExpression)
            .split(separator: " ")
            .map(String.init)
            .filter { !$0.isEmpty && !stripModifiers.contains($0) }
            .map(singularize)

        return cleaned.isEmpty ? name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) : cleaned.joined(separator: " ")
    }

    private static func singularize(_ word: String) -> String {
        if word.count > 4 && word.hasSuffix("ies") {
            return String(word.dropLast(3)) + "y"
        }
        if word.count > 4 && word.hasSuffix("oes") {
            return String(word.dropLast(2))
        }
        if word.count > 3 && word.hasSuffix("s") && !word.hasSuffix("ss") {
            return String(word.dropLast())
        }
        return word
    }

    // MARK: - Merging

    static func mergeIngredients(
        _ ingredients: [ParsedIngredient],
        sourceRecipeTitle: String?,
        into existingItems: [GroceryItem]
    ) -> [GroceryMergeAction] {
        var actions: [GroceryMergeAction] = []
        var workingVirtualItems: [(key: String, existingRef: GroceryItem?, quantity: Double?, unit: String?, source: String?)] = existingItems
            .filter { !$0.isChecked }
            .map { (normalizeName($0.name), $0, $0.quantity, $0.unit, $0.sourceRecipeTitle) }

        for ingredient in ingredients {
            let trimmedName = ingredient.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else { continue }
            let key = normalizeName(trimmedName)

            if let matchIndex = workingVirtualItems.firstIndex(where: { $0.key == key }),
               let combined = combineQuantities(
                   qtyA: workingVirtualItems[matchIndex].quantity,
                   unitA: workingVirtualItems[matchIndex].unit,
                   qtyB: ingredient.quantity,
                   unitB: ingredient.unit
               ) {
                let updatedSource = mergeSourceLabel(
                    existing: workingVirtualItems[matchIndex].source,
                    incoming: sourceRecipeTitle
                )
                workingVirtualItems[matchIndex].quantity = combined.0
                workingVirtualItems[matchIndex].unit = combined.1
                workingVirtualItems[matchIndex].source = updatedSource

                if let existingRef = workingVirtualItems[matchIndex].existingRef {
                    actions.append(.updateExisting(
                        item: existingRef,
                        newQuantity: combined.0,
                        newUnit: combined.1,
                        appendedSource: updatedSource
                    ))
                } else {
                    // Merge into an earlier pending `.insertNew` action for the same batch
                    if let actionIndex = actions.lastIndex(where: {
                        if case let .insertNew(actionName, _, _, _, _) = $0 {
                            return normalizeName(actionName) == key
                        }
                        return false
                    }) {
                        let aisle = classify(trimmedName)
                        actions[actionIndex] = .insertNew(
                            name: trimmedName,
                            quantity: combined.0,
                            unit: combined.1,
                            aisle: aisle,
                            sourceRecipeTitle: updatedSource
                        )
                    }
                }
            } else {
                let aisle = classify(trimmedName)
                workingVirtualItems.append((key, nil, ingredient.quantity, ingredient.unit, sourceRecipeTitle))
                actions.append(.insertNew(
                    name: trimmedName,
                    quantity: ingredient.quantity,
                    unit: ingredient.unit,
                    aisle: aisle,
                    sourceRecipeTitle: sourceRecipeTitle
                ))
            }
        }

        return actions
    }

    /// Combines two quantities if their units are identical or cleanly convertible.
    static func combineQuantities(
        qtyA: Double?,
        unitA: String?,
        qtyB: Double?,
        unitB: String?
    ) -> (Double, String?)? {
        guard let a = qtyA, let b = qtyB else {
            // If only one has a quantity or neither does, skip unsafe merging when units conflict
            let normA = unitA?.lowercased()
            let normB = unitB?.lowercased()
            if normA == normB {
                return (qtyA ?? qtyB ?? 1, unitA ?? unitB)
            }
            return nil
        }

        let normA = unitA?.lowercased() ?? ""
        let normB = unitB?.lowercased() ?? ""

        if normA == normB {
            return (a + b, unitA)
        }

        // US volume group -> base tsp
        let usVolumeToTsp: [String: Double] = ["tsp": 1, "tbsp": 3, "cup": 48, "fl oz": 6]
        if let fA = usVolumeToTsp[normA], let fB = usVolumeToTsp[normB] {
            let totalTsp = a * fA + b * fB
            if totalTsp >= 48 { return (totalTsp / 48.0, "cup") }
            if totalTsp >= 3 { return (totalTsp / 3.0, "tbsp") }
            return (totalTsp, "tsp")
        }

        // US weight group -> base oz
        let usWeightToOz: [String: Double] = ["oz": 1, "lb": 16]
        if let fA = usWeightToOz[normA], let fB = usWeightToOz[normB] {
            let totalOz = a * fA + b * fB
            if totalOz >= 16 { return (totalOz / 16.0, "lb") }
            return (totalOz, "oz")
        }

        // Metric weight group -> base g
        let metricWeightToG: [String: Double] = ["g": 1, "kg": 1000]
        if let fA = metricWeightToG[normA], let fB = metricWeightToG[normB] {
            let totalG = a * fA + b * fB
            if totalG >= 1000 { return (totalG / 1000.0, "kg") }
            return (totalG, "g")
        }

        // Metric volume group -> base ml
        let metricVolToML: [String: Double] = ["ml": 1, "l": 1000]
        if let fA = metricVolToML[normA], let fB = metricVolToML[normB] {
            let totalML = a * fA + b * fB
            if totalML >= 1000 { return (totalML / 1000.0, "l") }
            return (totalML, "ml")
        }

        return nil
    }

    private static func mergeSourceLabel(existing: String?, incoming: String?) -> String? {
        guard let incoming, !incoming.isEmpty else { return existing }
        guard let existing, !existing.isEmpty else { return incoming }
        let parts = existing.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.contains(where: { $0.caseInsensitiveCompare(incoming) == .orderedSame }) {
            return existing
        }
        return (parts + [incoming]).joined(separator: ", ")
    }
}
