import Foundation

struct DraftRecipe: Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var title: String = ""
    var summary: String = ""
    var prepMinutes: Int = 0
    var cookMinutes: Int = 0
    var servings: Int = 4
    var ingredients: [ParsedIngredient] = []
    var steps: [String] = []
    var tags: [String] = []
    var notes: String = ""
    var sourceURL: String? = nil
    var sourceName: String? = nil
    var importSource: ImportSource = .pastedText
    var imageData: Data? = nil

    init(
        id: UUID = UUID(),
        title: String = "",
        summary: String = "",
        prepMinutes: Int = 0,
        cookMinutes: Int = 0,
        servings: Int = 4,
        ingredients: [ParsedIngredient] = [],
        steps: [String] = [],
        tags: [String] = [],
        notes: String = "",
        sourceURL: String? = nil,
        sourceName: String? = nil,
        importSource: ImportSource = .pastedText,
        imageData: Data? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.prepMinutes = prepMinutes
        self.cookMinutes = cookMinutes
        self.servings = servings
        self.ingredients = ingredients
        self.steps = steps
        self.tags = tags
        self.notes = notes
        self.sourceURL = sourceURL
        self.sourceName = sourceName
        self.importSource = importSource
        self.imageData = imageData
    }
}

enum RecipeTextParser {
    private enum Section {
        case preamble
        case ingredients
        case instructions
        case notes
        case ignored
    }

    private static let imperativeVerbs: Set<String> = [
        "add", "allow", "arrange", "bake", "baste", "beat", "blanch", "blend",
        "boil", "braise", "bring", "broil", "brown", "brush", "caramelize",
        "chill", "chop", "coat", "combine", "continue", "cook", "cool", "cover",
        "crumble", "cut", "deglaze", "dice", "discard", "divide", "drain",
        "drizzle", "dust", "enjoy", "fill", "flip", "fold", "freeze", "fry",
        "garnish", "grate", "grease", "grill", "heat", "increase", "insert",
        "knead", "layer", "let", "line", "marinate", "mash", "melt", "mince",
        "mix", "oil", "peel", "place", "poach", "pour", "preheat", "prepare",
        "press", "pulse", "puree", "reduce", "refrigerate", "remove", "repeat",
        "rest", "return", "rinse", "roast", "roll", "rub", "saute", "sauté",
        "scoop", "scrape", "sear", "season", "serve", "set", "shape", "sift",
        "simmer", "skim", "slice", "soak", "spoon", "spread", "sprinkle",
        "steam", "steep", "stir", "strain", "stuff", "taste", "thaw", "toast",
        "top", "toss", "transfer", "trim", "turn", "uncover", "warm", "wash",
        "whisk", "wipe", "wrap"
    ]

    private static let instructionLeadPhrases: [String] = [
        "in a ", "on a ", "using a ", "with a ", "meanwhile", "once ", "when ",
        "while ", "before ", "after ", "at this point", "to serve", "to make",
        "to assemble", "to prepare"
    ]

    // MARK: - Public API

    static func parse(text: String, source: ImportSource = .pastedText) -> DraftRecipe {
        let cleanedText = normalizeOCRText(text)
        let rawLines = cleanedText.components(separatedBy: "\n")

        var draft = DraftRecipe(importSource: source)
        guard rawLines.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else {
            return draft
        }

        // First pass: check whether explicit Ingredients / Instructions headers exist
        let hasExplicitSections = rawLines.contains { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { return false }
            if let detected = detectSectionHeader(trimmed, currentSection: .preamble) {
                return detected == .ingredients || detected == .instructions
            }
            return false
        }

        var totalMinutesFound: Int = 0
        var summaryLines: [String] = []
        var noteLines: [String] = []
        var ingredientLines: [String] = []
        var stepLines: [String] = []
        var previousLineWasBlank = false

        if hasExplicitSections {
            var currentSection: Section = .preamble

            for rawLine in rawLines {
                let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty {
                    previousLineWasBlank = true
                    continue
                }

                if isPageNumberNoise(trimmed) {
                    continue
                }

                // Check section header transitions
                if let newSection = detectSectionHeader(trimmed, currentSection: currentSection) {
                    currentSection = newSection
                    previousLineWasBlank = true
                    continue
                }

                // Extract metadata lines in preamble (or inline anywhere before instructions)
                if currentSection == .preamble {
                    let extractedMeta = extractMetadata(
                        from: trimmed,
                        into: &draft,
                        totalMinutes: &totalMinutesFound
                    )
                    if extractedMeta {
                        previousLineWasBlank = false
                        continue
                    }

                    if draft.title.isEmpty {
                        draft.title = cleanTitleLine(trimmed)
                    } else if summaryLines.count < 3 && !isLikelyURL(trimmed) {
                        summaryLines.append(trimmed)
                    }
                    previousLineWasBlank = false
                    continue
                }

                switch currentSection {
                case .preamble:
                    break

                case .ingredients:
                    // Ignore short sub-headers like "For the glaze:" or "Dressing:"
                    if isIngredientSubheader(trimmed) {
                        previousLineWasBlank = false
                        continue
                    }
                    ingredientLines.append(trimmed)

                case .instructions:
                    appendStepLine(
                        trimmed,
                        into: &stepLines,
                        afterBlankLine: previousLineWasBlank
                    )

                case .notes:
                    noteLines.append(stripLeadingBulletOrNumber(trimmed))

                case .ignored:
                    break
                }

                previousLineWasBlank = false
            }
        } else {
            // Headerless OCR / pasted text heuristic fallback
            var inStepsPhase = false
            var inNotesPhase = false
            var inIgnoredPhase = false

            for rawLine in rawLines {
                let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty {
                    previousLineWasBlank = true
                    continue
                }

                if isPageNumberNoise(trimmed) {
                    continue
                }

                if let newSection = detectSectionHeader(trimmed, currentSection: .preamble),
                   newSection == .notes || newSection == .ignored {
                    inNotesPhase = (newSection == .notes)
                    inIgnoredPhase = (newSection == .ignored)
                    previousLineWasBlank = true
                    continue
                }

                if inIgnoredPhase {
                    previousLineWasBlank = false
                    continue
                }

                if inNotesPhase {
                    noteLines.append(stripLeadingBulletOrNumber(trimmed))
                    previousLineWasBlank = false
                    continue
                }

                if !inStepsPhase {
                    let extractedMeta = extractMetadata(
                        from: trimmed,
                        into: &draft,
                        totalMinutes: &totalMinutesFound
                    )
                    if extractedMeta {
                        previousLineWasBlank = false
                        continue
                    }
                }

                if draft.title.isEmpty && !looksLikeIngredient(trimmed) && !looksLikeStep(trimmed) {
                    draft.title = cleanTitleLine(trimmed)
                    previousLineWasBlank = false
                    continue
                }

                if looksLikeStep(trimmed) {
                    inStepsPhase = true
                    appendStepLine(
                        trimmed,
                        into: &stepLines,
                        afterBlankLine: previousLineWasBlank
                    )
                } else if looksLikeIngredient(trimmed) && !inStepsPhase {
                    ingredientLines.append(trimmed)
                } else if inStepsPhase {
                    appendStepLine(
                        trimmed,
                        into: &stepLines,
                        afterBlankLine: previousLineWasBlank
                    )
                } else if looksLikeIngredient(trimmed) {
                    ingredientLines.append(trimmed)
                } else if draft.title.isEmpty {
                    draft.title = cleanTitleLine(trimmed)
                } else if ingredientLines.isEmpty && stepLines.isEmpty && summaryLines.count < 2 && trimmed.count <= 140 {
                    summaryLines.append(trimmed)
                } else {
                    appendStepLine(
                        trimmed,
                        into: &stepLines,
                        afterBlankLine: previousLineWasBlank
                    )
                    inStepsPhase = true
                }

                previousLineWasBlank = false
            }
        }

        // Reconcile totalTime if cookTime wasn't explicitly listed
        if draft.cookMinutes == 0 && totalMinutesFound > 0 {
            if draft.prepMinutes > 0 && totalMinutesFound > draft.prepMinutes {
                draft.cookMinutes = totalMinutesFound - draft.prepMinutes
            } else if draft.prepMinutes == 0 {
                draft.cookMinutes = totalMinutesFound
            }
        }

        draft.summary = summaryLines.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        draft.notes = noteLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        draft.ingredients = ingredientLines
            .map { IngredientParser.parse($0) }
            .filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        draft.steps = stepLines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return draft
    }

    // MARK: - OCR Text Cleanup

    private static func normalizeOCRText(_ text: String) -> String {
        var working = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{200B}", with: "")
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\t", with: " ")

        // Rejoin hyphenated line breaks produced by printed cookbook columns (e.g. "sim-\nmer" -> "simmer")
        if let hyphenRegex = try? NSRegularExpression(pattern: #"([A-Za-z])-\n([a-z])"#, options: []) {
            let fullRange = NSRange(working.startIndex..<working.endIndex, in: working)
            working = hyphenRegex.stringByReplacingMatches(
                in: working,
                options: [],
                range: fullRange,
                withTemplate: "$1$2"
            )
        }

        // Collapse repeated spaces within each line while preserving line breaks
        let lines = working.components(separatedBy: "\n").map { line -> String in
            line.replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
        }

        return lines.joined(separator: "\n")
    }

    private static func cleanTitleLine(_ line: String) -> String {
        var cleaned = line
            .replacingOccurrences(of: #"^#{1,6}\s*"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^\*\*|\*\*$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.hasSuffix(":") && cleaned.count > 1 {
            cleaned.removeLast()
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isPageNumberNoise(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.range(of: #"^(?:page\s*)?\d{1,4}$"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return true
        }
        return false
    }

    private static func isLikelyURL(_ line: String) -> Bool {
        let lower = line.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("www.")
    }

    // MARK: - Section Detection

    private static func detectSectionHeader(_ line: String, currentSection: Section) -> Section? {
        var normalized = line
            .replacingOccurrences(of: #"^#{1,6}\s*"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^\*{1,2}|\*{1,2}$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^_{1,2}|_{1,2}$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let hadTrailingColon = normalized.hasSuffix(":")
        if hadTrailingColon {
            normalized = String(normalized.dropLast()).trimmingCharacters(in: .whitespaces)
        }

        let lower = normalized.lowercased()
        guard !lower.isEmpty, lower.count <= 55 else { return nil }

        let ingredientHeaders: Set<String> = [
            "ingredients", "ingredient", "ingredient list", "what you need",
            "what you'll need", "what you’ll need", "you will need", "you'll need",
            "shopping list"
        ]
        if ingredientHeaders.contains(lower) {
            return .ingredients
        }

        // "For the ..." sub-headers (e.g., "For the Sauce:", "For the Marinade")
        if (lower.hasPrefix("for the ") || lower.hasPrefix("for ")) &&
            currentSection != .instructions &&
            currentSection != .notes &&
            !lower.contains(".") &&
            normalized.split(separator: " ").count <= 6 &&
            (hadTrailingColon || currentSection == .ingredients || !containsDigit(lower)) {
            return .ingredients
        }

        let instructionHeaders: Set<String> = [
            "instructions", "instruction", "directions", "direction",
            "method", "preparation", "steps", "step-by-step",
            "how to make", "how to make it", "procedure", "to make", "to prepare"
        ]
        if instructionHeaders.contains(lower) {
            return .instructions
        }

        let noteHeaders: Set<String> = [
            "notes", "note", "chef's notes", "chef’s notes", "cook's notes",
            "cook’s notes", "recipe notes", "tips", "tip", "variations", "storage"
        ]
        if noteHeaders.contains(lower) {
            return .notes
        }

        let ignoredHeaders: Set<String> = [
            "nutrition", "nutrition facts", "nutrition information",
            "nutritional information", "per serving"
        ]
        if ignoredHeaders.contains(lower) {
            return .ignored
        }

        return nil
    }

    private static func isIngredientSubheader(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= 48, !containsDigit(trimmed) else {
            return false
        }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("for the ") || lower.hasPrefix("for serving") || lower.hasPrefix("to serve") {
            return true
        }
        if trimmed.hasSuffix(":") && trimmed.split(separator: " ").count <= 5 {
            return true
        }
        return false
    }

    // MARK: - Metadata Extraction

    private static func extractMetadata(
        from line: String,
        into draft: inout DraftRecipe,
        totalMinutes: inout Int
    ) -> Bool {
        var matchedAny = false

        // Split multi-field metadata lines like "Prep: 15 min | Cook: 30 min | Serves: 4"
        let segments = line.components(separatedBy: CharacterSet(charactersIn: "|•·"))
        for rawSegment in segments {
            let segment = rawSegment.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !segment.isEmpty else { continue }

            if let prep = extractLabeledDuration(
                from: segment,
                explicitLabels: ["prep time", "preparation time", "active time"],
                colonRequiredLabels: ["prep"]
            ) {
                draft.prepMinutes = prep
                matchedAny = true
            }

            if let cook = extractLabeledDuration(
                from: segment,
                explicitLabels: ["cook time", "cooking time", "bake time", "baking time", "roast time"],
                colonRequiredLabels: ["cook", "bake"]
            ) {
                draft.cookMinutes = cook
                matchedAny = true
            }

            if let total = extractLabeledDuration(
                from: segment,
                explicitLabels: ["total time", "ready in"],
                colonRequiredLabels: ["total"]
            ) {
                totalMinutes = total
                matchedAny = true
            }

            if let servings = extractServings(from: segment) {
                draft.servings = servings
                matchedAny = true
            }

            if let tags = extractTags(from: segment) {
                var existing = Set(draft.tags.map { $0.lowercased() })
                for tag in tags where existing.insert(tag.lowercased()).inserted {
                    draft.tags.append(tag)
                }
                matchedAny = true
            }
        }

        // Only treat the whole line as a metadata line if it isn't a long prose sentence
        if matchedAny && line.count <= 140 {
            return true
        }
        return false
    }

    private static func extractServings(from text: String) -> Int? {
        // Prefer explicit "<N> servings/portions" (e.g. "Yield: 1 loaf (8 servings)" -> 8)
        let explicitPattern = #"(?:^|\b|\()(\d+)(?:\s*(?:-|–|—|to)\s*\d+)?\s*(?:servings?|portions?|people)\b"#
        if let value = firstIntegerMatch(pattern: explicitPattern, in: text), value > 0, value <= 200 {
            return value
        }

        // Keyword-prefixed servings (e.g. "Serves 4", "Yield: 6", "Makes about 12")
        let prefixedPattern = #"\b(?:serves?|servings?|yields?|makes?|portions?)\s*:?\s*(?:about\s+|approx\.?\s+)?(\d+)(?:\s*(?:-|–|—|to)\s*\d+)?"#
        if let value = firstIntegerMatch(pattern: prefixedPattern, in: text), value > 0, value <= 200 {
            return value
        }

        return nil
    }

    private static func extractLabeledDuration(
        from text: String,
        explicitLabels: [String],
        colonRequiredLabels: [String]
    ) -> Int? {
        let escapedExplicit = explicitLabels.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
        let escapedColon = colonRequiredLabels.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")

        let patterns: [String] = [
            #"\b(?:"# + escapedExplicit + #")\s*:?\s*([^\n|•·,;]+)"#,
            #"\b(?:"# + escapedColon + #")\s*:\s*([^\n|•·,;]+)"#
        ]

        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let match = regex.firstMatch(in: text, range: nsRange),
                  let valueRange = Range(match.range(at: 1), in: text) else {
                continue
            }
            let durationSubstring = String(text[valueRange])
            let minutes = parseDurationMinutes(from: durationSubstring)
            if minutes > 0 {
                return minutes
            }
        }
        return nil
    }

    private static func parseDurationMinutes(from text: String) -> Int {
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)

        // Compound hours + minutes: e.g. "1 hr 30 min", "2 hours and 15 minutes", "1h 20m"
        let compoundPattern = #"\b(\d+(?:\.\d+)?)\s*(?:hours?|hrs?|hr|h)\s*(?:and\s*)?(\d+)\s*(?:minutes?|mins?|min|m)\b"#
        if let regex = try? NSRegularExpression(pattern: compoundPattern, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: text, range: nsRange),
           let hRange = Range(match.range(at: 1), in: text),
           let mRange = Range(match.range(at: 2), in: text),
           let hours = Double(text[hRange]),
           let mins = Double(text[mRange]) {
            return Int((hours * 60 + mins).rounded())
        }

        // Single unit (with optional range like "25-30 minutes")
        let singlePattern = #"\b(\d+(?:\.\d+)?)\s*(?:(?:-|–|—|to)\s*\d+(?:\.\d+)?\s*)?(hours?|hrs?|hr|h|minutes?|mins?|min|m)\b"#
        if let regex = try? NSRegularExpression(pattern: singlePattern, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: text, range: nsRange),
           let vRange = Range(match.range(at: 1), in: text),
           let uRange = Range(match.range(at: 2), in: text),
           let value = Double(text[vRange]) {
            let unit = text[uRange].lowercased()
            if unit.hasPrefix("h") {
                return Int((value * 60).rounded())
            } else {
                return Int(value.rounded())
            }
        }

        return 0
    }

    private static func extractTags(from text: String) -> [String]? {
        let pattern = #"^(?:tags?|categor(?:y|ies)|cuisine|course)\s*:\s*(.+)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: nsRange),
              let valueRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        let rawList = String(text[valueRange])
        let tags = rawList
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0.count <= 32 }
        return tags.isEmpty ? nil : tags
    }

    // MARK: - Step Assembly

    private static func appendStepLine(
        _ line: String,
        into steps: inout [String],
        afterBlankLine: Bool
    ) {
        let isExplicitNewStep = startsWithStepNumber(line) || startsWithBullet(line)
        let cleaned = stripLeadingBulletOrNumber(line)
        guard !cleaned.isEmpty else { return }

        if !afterBlankLine && !isExplicitNewStep, let lastIndex = steps.indices.last {
            let previous = steps[lastIndex]
            let prevEndsSentence = previous.last.map { ".!?:".contains($0) } ?? true
            let currStartsLowercase = cleaned.first?.isLowercase ?? false
            if !prevEndsSentence || currStartsLowercase {
                steps[lastIndex] = previous + " " + cleaned
                return
            }
        }

        steps.append(cleaned)
    }

    private static func startsWithStepNumber(_ line: String) -> Bool {
        line.range(
            of: #"^(?:step\s+\d+\s*[:.\-\)]?\s+|\d+\s*[\.\)]\s+)"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil
    }

    private static func startsWithBullet(_ line: String) -> Bool {
        line.range(
            of: #"^[•\-*▪︎◦☐☑︎✓✅\u{2022}\u{25AA}]\s+"#,
            options: .regularExpression
        ) != nil
    }

    private static func stripLeadingBulletOrNumber(_ line: String) -> String {
        var working = line.trimmingCharacters(in: .whitespaces)
        let patterns = [
            #"^step\s+\d+\s*[:.\-\)]?\s+"#,
            #"^\d+\s*[\.\)]\s+"#,
            #"^[•\-*▪︎◦☐☑︎✓✅\u{2022}\u{25AA}]+\s*"#
        ]
        for pattern in patterns {
            if let range = working.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                working.removeSubrange(range)
                break
            }
        }
        return working.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Headerless Heuristics

    private static func looksLikeIngredient(_ line: String) -> Bool {
        if startsWithStepNumber(line) {
            return false
        }

        // Bulleted short lines without multi-sentence prose are usually ingredients
        if startsWithBullet(line) && line.count <= 95 && !startsWithImperativeVerb(stripLeadingBulletOrNumber(line)) {
            return true
        }

        let stripped = stripLeadingBulletOrNumber(line)
        guard !stripped.isEmpty, stripped.count <= 110 else { return false }

        // Starts with a quantity, fraction, or unicode fraction (e.g. "2 cups", "1/2 tsp", "½ lemon", "1 (14 oz)")
        let quantityPrefixPattern = #"^(?:[½⅓⅔¼¾⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚]|\d+\s+\d+/\d+|\d+/\d+|\d+(?:\.\d+)?)(?:\s*(?:-|–|—|to)\s*(?:[½⅓⅔¼¾⅛⅜⅝⅞]|\d+/\d+|\d+(?:\.\d+)?))?(?:\s|\()"#
        if stripped.range(of: quantityPrefixPattern, options: [.regularExpression, .caseInsensitive]) != nil {
            // Make sure it isn't a sentence like "2 minutes before serving, stir in herbs."
            let lower = stripped.lowercased()
            if !lower.contains(" minutes ") && !lower.contains(" hours ") && !stripped.hasSuffix(".") {
                return true
            }
            if stripped.count <= 60 {
                return true
            }
        }

        // Common unitless pantry staples (e.g. "Salt and freshly ground black pepper", "Pinch of nutmeg")
        let unitlessPattern = #"^(?:a\s+)?(?:pinch|dash|handful|sprinkle|squeeze|drizzle)\s+of\b|^(?:kosher\s+|sea\s+|flaky\s+)?salt\b|^freshly\s+ground\b|^black\s+pepper\b|^olive\s+oil\s*,|^butter\s*,|to\s+taste$"#
        if stripped.count <= 70 &&
            stripped.range(of: unitlessPattern, options: [.regularExpression, .caseInsensitive]) != nil {
            return true
        }

        return false
    }

    private static func looksLikeStep(_ line: String) -> Bool {
        if startsWithStepNumber(line) {
            return true
        }

        let stripped = stripLeadingBulletOrNumber(line)
        guard !stripped.isEmpty else { return false }

        if startsWithImperativeVerb(stripped) && stripped.split(separator: " ").count >= 4 {
            return true
        }

        let lower = stripped.lowercased()
        if instructionLeadPhrases.contains(where: { lower.hasPrefix($0) }) && stripped.count >= 25 {
            return true
        }

        // Longer prose sentences ending in punctuation
        if stripped.count >= 75 && (stripped.hasSuffix(".") || stripped.hasSuffix("!")) {
            return true
        }

        return false
    }

    private static func startsWithImperativeVerb(_ text: String) -> Bool {
        guard let firstWord = text.split(whereSeparator: { !$0.isLetter && $0 != "é" }).first else {
            return false
        }
        return imperativeVerbs.contains(firstWord.lowercased())
    }

    private static func containsDigit(_ text: String) -> Bool {
        text.contains(where: { $0.isNumber })
    }

    private static func firstIntegerMatch(pattern: String, in text: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: nsRange),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[range])
    }
}
