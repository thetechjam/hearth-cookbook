import Foundation

struct ParsedIngredient: Equatable, Hashable, Codable, Sendable {
    var rawText: String
    var quantity: Double?
    var quantityMax: Double?
    var unit: String?
    var name: String
    var notes: String?

    init(
        rawText: String,
        quantity: Double? = nil,
        quantityMax: Double? = nil,
        unit: String? = nil,
        name: String,
        notes: String? = nil
    ) {
        self.rawText = rawText
        self.quantity = quantity
        self.quantityMax = quantityMax
        self.unit = unit
        self.name = name
        self.notes = notes
    }
}

enum IngredientParser {
    private static let unicodeFractions: [Character: String] = [
        "½": " 1/2",
        "⅓": " 1/3",
        "⅔": " 2/3",
        "¼": " 1/4",
        "¾": " 3/4",
        "⅛": " 1/8",
        "⅜": " 3/8",
        "⅝": " 5/8",
        "⅞": " 7/8",
        "⅕": " 1/5",
        "⅖": " 2/5",
        "⅗": " 3/5",
        "⅘": " 4/5",
        "⅙": " 1/6",
        "⅚": " 5/6"
    ]

    private static let canonicalUnits: [(canonical: String, aliases: [String])] = [
        ("fl oz", ["fl oz", "fl. oz.", "fl. oz", "fluid ounce", "fluid ounces"]),
        ("tbsp", ["tbsp", "tbsp.", "tbs", "tbs.", "tablespoon", "tablespoons"]),
        ("tsp", ["tsp", "tsp.", "teaspoon", "teaspoons"]),
        ("cup", ["cup", "cups", "c."]),
        ("oz", ["oz", "oz.", "ounce", "ounces"]),
        ("lb", ["lb", "lb.", "lbs", "lbs.", "pound", "pounds"]),
        ("kg", ["kg", "kg.", "kilogram", "kilograms"]),
        ("g", ["g", "g.", "gram", "grams"]),
        ("ml", ["ml", "ml.", "milliliter", "milliliters", "millilitre", "millilitres"]),
        ("l", ["l", "liter", "liters", "litre", "litres"]),
        ("clove", ["clove", "cloves"]),
        ("can", ["can", "cans"]),
        ("bunch", ["bunch", "bunches"]),
        ("sprig", ["sprig", "sprigs"]),
        ("slice", ["slice", "slices"]),
        ("pinch", ["pinch", "pinches"]),
        ("dash", ["dash", "dashes"]),
        ("stick", ["stick", "sticks"]),
        ("package", ["package", "packages", "pkg", "pkg.", "pkgs"]),
        ("head", ["head", "heads"]),
        ("stalk", ["stalk", "stalks"])
    ]

    private static let pluralizableUnits: Set<String> = [
        "cup", "clove", "can", "bunch", "sprig", "slice", "pinch", "dash",
        "stick", "package", "head", "stalk"
    ]

    private static let fractionDisplayTable: [(value: Double, glyph: String)] = [
        (0.0, ""),
        (1.0 / 8.0, "⅛"),
        (1.0 / 4.0, "¼"),
        (1.0 / 3.0, "⅓"),
        (3.0 / 8.0, "⅜"),
        (1.0 / 2.0, "½"),
        (5.0 / 8.0, "⅝"),
        (2.0 / 3.0, "⅔"),
        (3.0 / 4.0, "¾"),
        (7.0 / 8.0, "⅞"),
        (1.0, "")
    ]

    // MARK: - Parsing

    static func parse(_ line: String) -> ParsedIngredient {
        let original = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !original.isEmpty else {
            return ParsedIngredient(rawText: "", name: "")
        }

        var working = stripLeadingBullet(original)
        working = normalizeUnicodeFractions(working)
        working = working.replacingOccurrences(of: "–", with: "-")
        working = working.replacingOccurrences(of: "—", with: "-")
        working = collapseWhitespace(working)

        // Extract leading quantity or range (e.g. "1 1/2", "2-3", "2 to 3", "3/4", "1.5")
        let (quantity, quantityMax, afterQty) = consumeLeadingQuantity(from: working)
        var remainder = afterQty.trimmingCharacters(in: .whitespaces)

        // Handle parenthetical pack sizes like "2 (14 oz) cans diced tomatoes" or "1 (4 lb) whole chicken"
        var packPrefixNote: String? = nil
        if let packRange = matchLeadingPackSize(in: remainder) {
            packPrefixNote = String(remainder[packRange]).trimmingCharacters(in: .whitespaces)
            remainder = String(remainder[packRange.upperBound...]).trimmingCharacters(in: .whitespaces)
        }

        // Extract recognized cooking unit
        let (unit, afterUnit) = consumeLeadingUnit(from: remainder)
        remainder = afterUnit.trimmingCharacters(in: .whitespaces)

        // Strip leading "of " after a unit or pack size (e.g. "1 cup of sugar")
        if (unit != nil || packPrefixNote != nil),
           remainder.lowercased().hasPrefix("of ") {
            remainder = String(remainder.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        }

        // Split trailing comma prep note (e.g. "2 cloves garlic, finely chopped")
        var notes: String? = packPrefixNote
        var ingredientName = remainder
        if let commaIndex = remainder.firstIndex(of: ",") {
            let beforeComma = String(remainder[..<commaIndex]).trimmingCharacters(in: .whitespaces)
            let afterComma = String(remainder[remainder.index(after: commaIndex)...]).trimmingCharacters(in: .whitespaces)
            if !beforeComma.isEmpty {
                ingredientName = beforeComma
                if !afterComma.isEmpty {
                    notes = notes.map { "\($0), \(afterComma)" } ?? afterComma
                }
            }
        }

        // Also handle trailing parenthetical note if no comma note matched or append cleanly
        if let parenRange = ingredientName.range(of: #"\s*\(([^)]+)\)\s*$"#, options: .regularExpression) {
            let inside = String(ingredientName[parenRange])
                .trimmingCharacters(in: .whitespaces)
                .dropFirst()
                .dropLast()
            let trimmedInside = inside.trimmingCharacters(in: .whitespaces)
            let beforeParen = String(ingredientName[..<parenRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            if !beforeParen.isEmpty && !trimmedInside.isEmpty {
                ingredientName = beforeParen
                notes = notes.map { "\($0), \(trimmedInside)" } ?? trimmedInside
            }
        }

        if ingredientName.isEmpty {
            ingredientName = original
        }

        return ParsedIngredient(
            rawText: original,
            quantity: quantity,
            quantityMax: quantityMax,
            unit: unit,
            name: ingredientName,
            notes: notes
        )
    }

    // MARK: - Formatting & Conversion

    static func formatQuantity(_ value: Double) -> String {
        guard value.isFinite, value > 0 else { return "" }
        let whole = floor(value)
        let fractional = value - whole

        var bestMatch = fractionDisplayTable[0]
        var smallestDiff = Double.greatestFiniteMagnitude
        for entry in fractionDisplayTable {
            let diff = abs(fractional - entry.value)
            if diff < smallestDiff {
                smallestDiff = diff
                bestMatch = entry
            }
        }

        if smallestDiff <= 0.045 {
            var adjustedWhole = Int(whole)
            var glyph = bestMatch.glyph
            if bestMatch.value >= 1.0 {
                adjustedWhole += 1
                glyph = ""
            }
            if adjustedWhole == 0 && !glyph.isEmpty {
                return glyph
            } else if !glyph.isEmpty {
                return "\(adjustedWhole)\(glyph)"
            } else {
                return "\(adjustedWhole)"
            }
        }

        if value >= 10 {
            return String(format: "%.0f", value)
        } else {
            let rounded = (value * 10).rounded() / 10
            if rounded == floor(rounded) {
                return String(format: "%.0f", rounded)
            }
            return String(format: "%.1f", rounded)
        }
    }

    static func convert(quantity: Double, unit: String?, to preference: MeasurementPreference) -> (Double, String?) {
        guard let unit, !unit.isEmpty, preference != .original else {
            return (quantity, unit)
        }

        let normalized = unit.lowercased()
        switch preference {
        case .original:
            return (quantity, unit)
        case .metric:
            switch normalized {
            case "cup":
                return (roundMetric(quantity * 240), "ml")
            case "tbsp":
                return (roundMetric(quantity * 15), "ml")
            case "tsp":
                return (roundMetric(quantity * 5), "ml")
            case "fl oz":
                return (roundMetric(quantity * 30), "ml")
            case "oz":
                return (roundMetric(quantity * 28.35), "g")
            case "lb":
                let grams = quantity * 453.592
                if grams >= 1000 {
                    return (((grams / 1000) * 100).rounded() / 100, "kg")
                }
                return (roundMetric(grams), "g")
            default:
                return (quantity, unit)
            }
        case .us:
            switch normalized {
            case "ml":
                if quantity >= 60 {
                    return (quantity / 240.0, "cup")
                } else if quantity >= 15 {
                    return (quantity / 15.0, "tbsp")
                } else {
                    return (quantity / 5.0, "tsp")
                }
            case "l":
                return (quantity * 4.22675, "cup")
            case "g":
                if quantity >= 453.592 {
                    return (quantity / 453.592, "lb")
                }
                return (quantity / 28.3495, "oz")
            case "kg":
                return (quantity * 2.20462, "lb")
            default:
                return (quantity, unit)
            }
        }
    }

    static func formatDisplay(
        quantity: Double?,
        quantityMax: Double?,
        unit: String?,
        scale: Double = 1.0,
        preference: MeasurementPreference = .original
    ) -> String {
        guard let quantity else {
            return unit ?? ""
        }

        let scaledMin = quantity * scale
        let convertedMin = convert(quantity: scaledMin, unit: unit, to: preference)
        let minText = formatQuantity(convertedMin.0)

        var displayValue = minText
        var finalUnit = convertedMin.1

        if let quantityMax, quantityMax > quantity {
            let scaledMax = quantityMax * scale
            let convertedMax = convert(quantity: scaledMax, unit: unit, to: preference)
            let maxText = formatQuantity(convertedMax.0)
            if convertedMax.1 == convertedMin.1 {
                displayValue = "\(minText)–\(maxText)"
            } else {
                displayValue = "\(minText)–\(maxText)"
                finalUnit = convertedMax.1
            }
        }

        guard let finalUnit, !finalUnit.isEmpty else {
            return displayValue
        }

        let isPlural = (quantityMax ?? quantity) * scale > 1.01
        let localizedUnit = displayUnit(finalUnit, plural: isPlural)
        return "\(displayValue) \(localizedUnit)"
    }

    static func displayUnit(_ canonicalUnit: String, plural: Bool) -> String {
        if plural && pluralizableUnits.contains(canonicalUnit) {
            switch canonicalUnit {
            case "bunch": return "bunches"
            case "pinch": return "pinches"
            case "dash": return "dashes"
            default: return canonicalUnit + "s"
            }
        }
        return canonicalUnit
    }

    // MARK: - Helpers

    private static func roundMetric(_ value: Double) -> Double {
        if value >= 100 {
            return (value / 5).rounded() * 5
        } else if value >= 10 {
            return value.rounded()
        }
        return (value * 2).rounded() / 2
    }

    private static func stripLeadingBullet(_ text: String) -> String {
        var result = text
        let pattern = #"^[•\-*▪︎◦☐☑︎✓✅\u{2022}\u{25AA}]+\s*"#
        if let range = result.range(of: pattern, options: .regularExpression) {
            result.removeSubrange(range)
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    private static func normalizeUnicodeFractions(_ text: String) -> String {
        var output = ""
        for char in text {
            if let replacement = unicodeFractions[char] {
                output.append(replacement)
            } else {
                output.append(char)
            }
        }
        return output
    }

    private static func collapseWhitespace(_ text: String) -> String {
        text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static func consumeLeadingQuantity(from text: String) -> (Double?, Double?, String) {
        let numberToken = #"(?:\d+\s+\d+/\d+|\d+/\d+|\d+(?:\.\d+)?)"#
        let pattern = #"^("# + numberToken + #")(?:\s*(?:-|to)\s*("# + numberToken + #"))?(?=\s|$|\()"#

        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return (nil, nil, text)
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: nsRange),
              let firstRange = Range(match.range(at: 1), in: text),
              let fullRange = Range(match.range, in: text) else {
            return (nil, nil, text)
        }

        let firstValue = parseNumberToken(String(text[firstRange]))
        var secondValue: Double? = nil
        if match.range(at: 2).location != NSNotFound,
           let secondRange = Range(match.range(at: 2), in: text) {
            secondValue = parseNumberToken(String(text[secondRange]))
        }

        let remainder = String(text[fullRange.upperBound...])
        return (firstValue, secondValue, remainder)
    }

    private static func parseNumberToken(_ token: String) -> Double? {
        let trimmed = token.trimmingCharacters(in: .whitespaces)
        if trimmed.contains(" ") && trimmed.contains("/") {
            let parts = trimmed.split(separator: " ", maxSplits: 1)
            guard parts.count == 2,
                  let whole = Double(parts[0]),
                  let fraction = parseFraction(String(parts[1])) else {
                return nil
            }
            return whole + fraction
        } else if trimmed.contains("/") {
            return parseFraction(trimmed)
        }
        return Double(trimmed)
    }

    private static func parseFraction(_ token: String) -> Double? {
        let parts = token.split(separator: "/")
        guard parts.count == 2,
              let numerator = Double(parts[0]),
              let denominator = Double(parts[1]),
              denominator != 0 else {
            return nil
        }
        return numerator / denominator
    }

    private static func matchLeadingPackSize(in text: String) -> Range<String.Index>? {
        let pattern = #"^\(\s*\d+(?:\.\d+)?\s*(?:oz|ounce|ounces|lb|lbs|g|kg|ml|fl oz)\.?\s*\)\s*"#
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive])
    }

    private static func consumeLeadingUnit(from text: String) -> (String?, String) {
        let lower = text.lowercased()
        for entry in canonicalUnits {
            // Match longest alias first for accuracy
            let sortedAliases = entry.aliases.sorted { $0.count > $1.count }
            for alias in sortedAliases {
                if lower == alias {
                    return (entry.canonical, "")
                }
                if lower.hasPrefix(alias) {
                    let afterAliasIndex = text.index(text.startIndex, offsetBy: alias.count)
                    if afterAliasIndex < text.endIndex {
                        let nextChar = text[afterAliasIndex]
                        if nextChar.isWhitespace || nextChar == "," {
                            return (entry.canonical, String(text[afterAliasIndex...]))
                        }
                    }
                }
            }
        }
        return (nil, text)
    }
}
