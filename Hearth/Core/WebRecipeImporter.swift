import Foundation
import UIKit

enum WebImportError: LocalizedError, Equatable, Sendable {
    case invalidURL
    case networkFailure(String)
    case noRecipeFound
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Please enter a valid web address starting with http:// or https://."
        case .networkFailure(let detail):
            return "Could not load the recipe page: \(detail)"
        case .noRecipeFound:
            return "No recipe data was found on that page. Try pasting the recipe text instead."
        case .decodingFailed:
            return "The webpage could not be read as text."
        }
    }
}

enum WebRecipeImporter {
    private static let safariUserAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    // MARK: - Network Import

    static func importRecipe(from urlString: String) async throws -> DraftRecipe {
        let url = try validatedURL(from: urlString)

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(safariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(
            "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            forHTTPHeaderField: "Accept"
        )
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw WebImportError.networkFailure(error.localizedDescription)
        }

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw WebImportError.networkFailure("Server returned HTTP \(httpResponse.statusCode).")
        }

        guard let html = decodeHTMLData(data) else {
            throw WebImportError.decodingFailed
        }

        let finalURL = response.url ?? url
        guard var draft = parseHTML(html, sourceURL: finalURL) else {
            throw WebImportError.noRecipeFound
        }

        // Best-effort hero image download — never fail the recipe import if the image fails
        if let imageURL = extractImageURL(from: html, sourceURL: finalURL) {
            draft.imageData = await fetchCompressedImageData(from: imageURL)
        }

        return draft
    }

    // MARK: - Pure HTML Parsing (Testable without Network)

    static func parseHTML(_ html: String, sourceURL: URL) -> DraftRecipe? {
        // 1. Primary path: Schema.org JSON-LD Recipe
        let jsonBlocks = extractJSONLDBlocks(from: html)
        var recipeCandidates: [[String: Any]] = []

        for block in jsonBlocks {
            if let parsed = parseJSONObject(from: block) {
                collectRecipeDictionaries(from: parsed, into: &recipeCandidates)
            }
        }

        if let bestRecipe = selectBestRecipeCandidate(from: recipeCandidates) {
            return buildDraftRecipe(from: bestRecipe, sourceURL: sourceURL)
        }

        // 2. Fallback path: OpenGraph / <title> metadata
        return parseOpenGraphFallback(from: html, sourceURL: sourceURL)
    }

    static func extractImageURL(from html: String, sourceURL: URL) -> URL? {
        let jsonBlocks = extractJSONLDBlocks(from: html)
        var recipeCandidates: [[String: Any]] = []

        for block in jsonBlocks {
            if let parsed = parseJSONObject(from: block) {
                collectRecipeDictionaries(from: parsed, into: &recipeCandidates)
            }
        }

        if let bestRecipe = selectBestRecipeCandidate(from: recipeCandidates),
           let rawImageURL = extractImageString(from: bestRecipe["image"]),
           let resolved = resolveHTTPURL(rawImageURL, relativeTo: sourceURL) {
            return resolved
        }

        if let ogImage = extractMetaContent(from: html, keys: ["og:image", "og:image:secure_url", "twitter:image"]),
           let resolved = resolveHTTPURL(ogImage, relativeTo: sourceURL) {
            return resolved
        }

        return nil
    }

    static func parseISO8601Duration(_ iso: String) -> Int {
        let trimmed = iso.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard trimmed.hasPrefix("P"), trimmed.count >= 2 else { return 0 }

        // Matches e.g. P0DT1H30M, PT45M, PT2H, P1DT2H15M30S, P0Y0M0DT0H45M0S, PT1.5H
        let pattern = #"^P(?:(\d+(?:\.\d+)?)Y)?(?:(\d+(?:\.\d+)?)M)?(?:(\d+(?:\.\d+)?)W)?(?:(\d+(?:\.\d+)?)D)?(?:T(?:(\d+(?:\.\d+)?)H)?(?:(\d+(?:\.\d+)?)M)?(?:(\d+(?:\.\d+)?)S)?)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return 0
        }

        let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard let match = regex.firstMatch(in: trimmed, range: nsRange) else {
            return 0
        }

        func captureDouble(_ index: Int) -> Double {
            guard index < match.numberOfRanges,
                  match.range(at: index).location != NSNotFound,
                  let range = Range(match.range(at: index), in: trimmed),
                  let value = Double(trimmed[range]) else {
                return 0
            }
            return value
        }

        let weeks = captureDouble(3)
        let days = captureDouble(4)
        let hours = captureDouble(5)
        let minutes = captureDouble(6)
        let seconds = captureDouble(7)

        let totalMinutesFloat = weeks * 7 * 1440 + days * 1440 + hours * 60 + minutes + (seconds / 60.0)
        if totalMinutesFloat > 0 && totalMinutesFloat < 1 {
            return 1
        }
        return Int(totalMinutesFloat.rounded())
    }

    static func decodeHTMLEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }

        let namedEntities: [String: String] = [
            "amp": "&",
            "lt": "<",
            "gt": ">",
            "quot": "\"",
            "apos": "'",
            "nbsp": " ",
            "frac12": "½",
            "frac14": "¼",
            "frac34": "¾",
            "frac13": "⅓",
            "frac23": "⅔",
            "frac18": "⅛",
            "frac38": "⅜",
            "frac58": "⅝",
            "frac78": "⅞",
            "deg": "°",
            "ndash": "–",
            "mdash": "—",
            "lsquo": "‘",
            "rsquo": "’",
            "ldquo": "“",
            "rdquo": "”",
            "hellip": "…",
            "times": "×",
            "middot": "·",
            "bull": "•"
        ]

        guard let regex = try? NSRegularExpression(
            pattern: #"&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z][a-zA-Z0-9]+);"#,
            options: []
        ) else {
            return text
        }

        let nsString = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsString.length))
        guard !matches.isEmpty else { return text }

        var result = ""
        var currentOffset = 0

        for match in matches {
            if match.range.location > currentOffset {
                let prefixRange = NSRange(location: currentOffset, length: match.range.location - currentOffset)
                result.append(nsString.substring(with: prefixRange))
            }

            let token = nsString.substring(with: match.range(at: 1))
            let decoded: String?

            if token.hasPrefix("#x") || token.hasPrefix("#X") {
                let hex = String(token.dropFirst(2))
                if let codePoint = UInt32(hex, radix: 16), let scalar = UnicodeScalar(codePoint) {
                    decoded = String(scalar)
                } else {
                    decoded = nil
                }
            } else if token.hasPrefix("#") {
                let dec = String(token.dropFirst())
                if let codePoint = UInt32(dec, radix: 10), let scalar = UnicodeScalar(codePoint) {
                    decoded = String(scalar)
                } else {
                    decoded = nil
                }
            } else {
                decoded = namedEntities[token] ?? namedEntities[token.lowercased()]
            }

            if let decoded {
                result.append(decoded)
            } else {
                result.append(nsString.substring(with: match.range))
            }

            currentOffset = match.range.location + match.range.length
        }

        if currentOffset < nsString.length {
            let tailRange = NSRange(location: currentOffset, length: nsString.length - currentOffset)
            result.append(nsString.substring(with: tailRange))
        }

        return result
    }

    // MARK: - URL & Network Helpers

    private static func validatedURL(from raw: String) throws -> URL {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: { $0.isWhitespace }) else {
            throw WebImportError.invalidURL
        }

        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = components.host,
              !host.isEmpty,
              host.contains("."),
              !host.hasPrefix("."),
              !host.hasSuffix("."),
              let url = components.url else {
            throw WebImportError.invalidURL
        }

        return url
    }

    private static func decodeHTMLData(_ data: Data) -> String? {
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        if let latin1 = String(data: data, encoding: .isoLatin1) {
            return latin1
        }
        if let cp1252 = String(data: data, encoding: .windowsCP1252) {
            return cp1252
        }
        return nil
    }

    private static func resolveHTTPURL(_ raw: String, relativeTo base: URL) -> URL? {
        let cleaned = decodeHTMLEntities(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        let url: URL?
        if cleaned.hasPrefix("//") {
            url = URL(string: "https:\(cleaned)")
        } else {
            url = URL(string: cleaned, relativeTo: base)?.absoluteURL
        }
        guard let resolved = url,
              let scheme = resolved.scheme?.lowercased(),
              (scheme == "http" || scheme == "https") else {
            return nil
        }
        return resolved
    }

    private static func fetchCompressedImageData(from url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue(safariUserAgent, forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let httpResponse = response as? HTTPURLResponse,
               !(200...299).contains(httpResponse.statusCode) {
                return nil
            }
            return compressHeroImageData(data)
        } catch {
            return nil
        }
    }

    private static func compressHeroImageData(_ rawData: Data, maxDimension: CGFloat = 1200) -> Data? {
        guard let image = UIImage(data: rawData) else { return nil }
        let originalSize = image.size
        guard originalSize.width > 0 && originalSize.height > 0 else { return nil }

        let largestSide = max(originalSize.width, originalSize.height)
        if largestSide <= maxDimension {
            return image.jpegData(compressionQuality: 0.78)
        }

        let scaleFactor = maxDimension / largestSide
        let targetSize = CGSize(
            width: (originalSize.width * scaleFactor).rounded(),
            height: (originalSize.height * scaleFactor).rounded()
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: 0.78)
    }

    // MARK: - JSON-LD Extraction & Traversal

    private static func extractJSONLDBlocks(from html: String) -> [String] {
        let pattern = #"<script\b[^>]*\btype\s*=\s*(?:"[^"]*application/ld\+json[^"]*"|'[^']*application/ld\+json[^']*'|application/ld\+json)[^>]*>([\s\S]*?)</script\s*>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }

        let nsRange = NSRange(html.startIndex..<html.endIndex, in: html)
        let matches = regex.matches(in: html, range: nsRange)

        return matches.compactMap { match in
            guard match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: html) else {
                return nil
            }
            let content = String(html[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            return content.isEmpty ? nil : content
        }
    }

    private static func parseJSONObject(from rawBlock: String) -> Any? {
        var cleaned = rawBlock.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip optional CDATA or HTML comment wrappers
        if cleaned.hasPrefix("<!--") {
            cleaned = cleaned.replacingOccurrences(of: #"^<!--\s*"#, with: "", options: .regularExpression)
            cleaned = cleaned.replacingOccurrences(of: #"\s*-->$"#, with: "", options: .regularExpression)
        }
        if cleaned.hasPrefix("<![CDATA[") {
            cleaned = cleaned.replacingOccurrences(of: #"^<!\[CDATA\[\s*"#, with: "", options: .regularExpression)
            cleaned = cleaned.replacingOccurrences(of: #"\s*\]\]>$"#, with: "", options: .regularExpression)
        }

        if let data = cleaned.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
            return object
        }

        // Retry after replacing unescaped raw newlines/tabs/control characters that some recipe sites emit
        let sanitized = cleaned
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\t", with: " ")

        if let data = sanitized.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
            return object
        }

        return nil
    }

    private static func collectRecipeDictionaries(from node: Any, into results: inout [[String: Any]]) {
        if let dict = node as? [String: Any] {
            if isRecipeType(dict["@type"]) {
                results.append(dict)
            }
            if let graph = dict["@graph"] {
                collectRecipeDictionaries(from: graph, into: &results)
            }
            // Traverse nested structured objects (e.g., mainEntity, hasPart) while skipping already-matched keys
            for (key, value) in dict where key != "@graph" && key != "@type" {
                if value is [String: Any] || value is [Any] {
                    collectRecipeDictionaries(from: value, into: &results)
                }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectRecipeDictionaries(from: element, into: &results)
            }
        }
    }

    private static func isRecipeType(_ value: Any?) -> Bool {
        if let str = value as? String {
            return matchesRecipeTypeString(str)
        }
        if let array = value as? [Any] {
            return array.compactMap { $0 as? String }.contains(where: matchesRecipeTypeString)
        }
        return false
    }

    private static func matchesRecipeTypeString(_ raw: String) -> Bool {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower == "recipe" || lower.hasSuffix("/recipe") || lower.hasSuffix(":recipe")
    }

    private static func selectBestRecipeCandidate(from candidates: [[String: Any]]) -> [String: Any]? {
        candidates.max { lhs, rhs in
            candidateScore(lhs) < candidateScore(rhs)
        }
    }

    private static func candidateScore(_ dict: [String: Any]) -> Int {
        var score = 0
        if extractFirstString(dict["name"]) != nil { score += 2 }
        if let ing = dict["recipeIngredient"] as? [Any] { score += min(ing.count, 10) }
        if dict["recipeInstructions"] != nil { score += 5 }
        return score
    }

    // MARK: - Schema.org Field Decoding

    private static func buildDraftRecipe(from dict: [String: Any], sourceURL: URL) -> DraftRecipe {
        let title = cleanHTMLText(extractFirstString(dict["name"]) ?? "")
        let summary = cleanHTMLText(extractFirstString(dict["description"]) ?? "")

        var prepMinutes = extractDurationMinutes(from: dict["prepTime"])
        var cookMinutes = extractDurationMinutes(from: dict["cookTime"])
        let totalMinutes = extractDurationMinutes(from: dict["totalTime"])

        if cookMinutes == 0 && totalMinutes > 0 {
            if prepMinutes > 0 && totalMinutes > prepMinutes {
                cookMinutes = totalMinutes - prepMinutes
            } else if prepMinutes == 0 {
                cookMinutes = totalMinutes
            }
        }
        if prepMinutes < 0 { prepMinutes = 0 }
        if cookMinutes < 0 { cookMinutes = 0 }

        let servings = extractServings(from: dict["recipeYield"]) ?? 4

        let rawIngredients = extractStringList(from: dict["recipeIngredient"] ?? dict["ingredients"])
        let ingredients = rawIngredients
            .map { cleanHTMLText($0) }
            .filter { !$0.isEmpty }
            .map { IngredientParser.parse($0) }
            .filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        let steps = extractInstructions(from: dict["recipeInstructions"])
        let tags = extractTags(category: dict["recipeCategory"], cuisine: dict["recipeCuisine"])
        let sourceName = extractPublisherName(from: dict["publisher"]) ?? cleanHostName(from: sourceURL)

        return DraftRecipe(
            title: title,
            summary: summary,
            prepMinutes: prepMinutes,
            cookMinutes: cookMinutes,
            servings: max(1, servings),
            ingredients: ingredients,
            steps: steps,
            tags: tags,
            notes: "",
            sourceURL: sourceURL.absoluteString,
            sourceName: sourceName,
            importSource: .webURL,
            imageData: nil
        )
    }

    private static func extractDurationMinutes(from value: Any?) -> Int {
        if let str = value as? String {
            return parseISO8601Duration(str)
        }
        if let array = value as? [Any] {
            for item in array {
                if let str = item as? String {
                    let mins = parseISO8601Duration(str)
                    if mins > 0 { return mins }
                }
            }
        }
        return 0
    }

    private static func extractServings(from value: Any?) -> Int? {
        if let intVal = value as? Int, intVal > 0 {
            return intVal
        }
        if let doubleVal = value as? Double, doubleVal >= 1 {
            return Int(doubleVal.rounded())
        }
        if let str = value as? String {
            let cleaned = cleanHTMLText(str)
            if let direct = Int(cleaned), direct > 0 {
                return direct
            }
            if let regex = try? NSRegularExpression(pattern: #"\b(\d+)\b"#, options: []),
               let match = regex.firstMatch(in: cleaned, range: NSRange(cleaned.startIndex..<cleaned.endIndex, in: cleaned)),
               let range = Range(match.range(at: 1), in: cleaned),
               let parsed = Int(cleaned[range]),
               parsed > 0 {
                return parsed
            }
        }
        if let array = value as? [Any] {
            for element in array {
                if let parsed = extractServings(from: element) {
                    return parsed
                }
            }
        }
        return nil
    }

    private static func extractInstructions(from value: Any?) -> [String] {
        var collected: [String] = []
        appendInstructions(from: value, into: &collected)
        return collected
            .map { stripLeadingStepNumber($0) }
            .filter { !$0.isEmpty }
    }

    private static func appendInstructions(from value: Any?, into steps: inout [String]) {
        guard let value else { return }

        if let str = value as? String {
            let splitLines = splitInstructionBlock(str)
            steps.append(contentsOf: splitLines)
        } else if let array = value as? [Any] {
            for item in array {
                appendInstructions(from: item, into: &steps)
            }
        } else if let dict = value as? [String: Any] {
            if let itemList = dict["itemListElement"] {
                appendInstructions(from: itemList, into: &steps)
            } else if let text = extractFirstString(dict["text"]) {
                let splitLines = splitInstructionBlock(text)
                steps.append(contentsOf: splitLines)
            } else if let name = extractFirstString(dict["name"]) {
                let cleaned = cleanHTMLText(name)
                if !cleaned.isEmpty {
                    steps.append(cleaned)
                }
            } else if let desc = extractFirstString(dict["description"]) {
                let splitLines = splitInstructionBlock(desc)
                steps.append(contentsOf: splitLines)
            }
        }
    }

    private static func splitInstructionBlock(_ raw: String) -> [String] {
        // Convert block-level HTML breaks into newlines before stripping remaining tags
        let withNewlines = raw
            .replacingOccurrences(of: #"</?(?:p|li|div|br)\b[^>]*>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        return withNewlines
            .components(separatedBy: "\n")
            .map { cleanHTMLText($0) }
            .filter { !$0.isEmpty }
    }

    private static func extractTags(category: Any?, cuisine: Any?) -> [String] {
        var rawItems: [String] = []
        rawItems.append(contentsOf: extractStringList(from: category))
        rawItems.append(contentsOf: extractStringList(from: cuisine))

        var seen = Set<String>()
        var tags: [String] = []

        for item in rawItems {
            let pieces = item.split(separator: ",").map { cleanHTMLText(String($0)) }
            for piece in pieces {
                guard !piece.isEmpty else { continue }
                let key = piece.lowercased()
                if seen.insert(key).inserted {
                    tags.append(piece)
                }
            }
        }

        return tags
    }

    private static func extractPublisherName(from value: Any?) -> String? {
        if let str = value as? String {
            let cleaned = cleanHTMLText(str)
            return cleaned.isEmpty ? nil : cleaned
        }
        if let dict = value as? [String: Any],
           let name = extractFirstString(dict["name"]) {
            let cleaned = cleanHTMLText(name)
            return cleaned.isEmpty ? nil : cleaned
        }
        if let array = value as? [Any] {
            for element in array {
                if let name = extractPublisherName(from: element) {
                    return name
                }
            }
        }
        return nil
    }

    private static func extractImageString(from value: Any?) -> String? {
        if let str = value as? String {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let dict = value as? [String: Any] {
            if let url = extractImageString(from: dict["url"]) {
                return url
            }
            if let contentURL = extractImageString(from: dict["contentUrl"]) {
                return contentURL
            }
        }
        if let array = value as? [Any] {
            for element in array {
                if let url = extractImageString(from: element) {
                    return url
                }
            }
        }
        return nil
    }

    private static func extractFirstString(_ value: Any?) -> String? {
        if let str = value as? String {
            return str
        }
        if let array = value as? [Any] {
            for item in array {
                if let str = item as? String, !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return str
                }
            }
        }
        return nil
    }

    private static func extractStringList(from value: Any?) -> [String] {
        if let str = value as? String {
            return str
                .replacingOccurrences(of: "\r\n", with: "\n")
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        if let array = value as? [Any] {
            return array.compactMap { item -> String? in
                if let s = item as? String { return s }
                if let dict = item as? [String: Any], let name = dict["name"] as? String { return name }
                return nil
            }
        }
        return []
    }

    // MARK: - OpenGraph Fallback

    private static func parseOpenGraphFallback(from html: String, sourceURL: URL) -> DraftRecipe? {
        let ogTitle = extractMetaContent(from: html, keys: ["og:title", "twitter:title"])
        let htmlTitle = extractHTMLTitle(from: html)
        let title = cleanHTMLText(ogTitle ?? htmlTitle ?? "")

        guard !title.isEmpty else { return nil }

        let ogDescription = extractMetaContent(from: html, keys: ["og:description", "twitter:description", "description"])
        let summary = cleanHTMLText(ogDescription ?? "")
        let siteName = extractMetaContent(from: html, keys: ["og:site_name"]).map { cleanHTMLText($0) }
        let sourceName = (siteName?.isEmpty == false ? siteName : nil) ?? cleanHostName(from: sourceURL)

        return DraftRecipe(
            title: title,
            summary: summary,
            prepMinutes: 0,
            cookMinutes: 0,
            servings: 4,
            ingredients: [],
            steps: [],
            tags: [],
            notes: "",
            sourceURL: sourceURL.absoluteString,
            sourceName: sourceName,
            importSource: .webURL,
            imageData: nil
        )
    }

    private static func extractMetaContent(from html: String, keys: [String]) -> String? {
        guard let tagRegex = try? NSRegularExpression(pattern: #"<meta\b[^>]*>"#, options: [.caseInsensitive]) else {
            return nil
        }

        let nsRange = NSRange(html.startIndex..<html.endIndex, in: html)
        let matches = tagRegex.matches(in: html, range: nsRange)
        let lowerKeys = Set(keys.map { $0.lowercased() })

        var foundByKey: [String: String] = [:]

        for match in matches {
            guard let tagRange = Range(match.range, in: html) else { continue }
            let tag = String(html[tagRange])

            let property = extractHTMLAttribute("property", from: tag)?.lowercased()
            let name = extractHTMLAttribute("name", from: tag)?.lowercased()
            let key = [property, name].compactMap { $0 }.first { lowerKeys.contains($0) }

            if let key,
               let content = extractHTMLAttribute("content", from: tag),
               !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                foundByKey[key] = content
            }
        }

        for preferred in keys {
            if let value = foundByKey[preferred.lowercased()] {
                return value
            }
        }
        return nil
    }

    private static func extractHTMLAttribute(_ attribute: String, from tag: String) -> String? {
        let escaped = NSRegularExpression.escapedPattern(for: attribute)
        let pattern = #"\b"# + escaped + #"\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(tag.startIndex..<tag.endIndex, in: tag)
        guard let match = regex.firstMatch(in: tag, range: nsRange) else {
            return nil
        }
        for groupIndex in 1...3 where groupIndex < match.numberOfRanges {
            if match.range(at: groupIndex).location != NSNotFound,
               let range = Range(match.range(at: groupIndex), in: tag) {
                return String(tag[range])
            }
        }
        return nil
    }

    private static func extractHTMLTitle(from html: String) -> String? {
        guard let regex = try? NSRegularExpression(
            pattern: #"<title\b[^>]*>([\s\S]*?)</title>"#,
            options: [.caseInsensitive]
        ) else {
            return nil
        }
        let nsRange = NSRange(html.startIndex..<html.endIndex, in: html)
        guard let match = regex.firstMatch(in: html, range: nsRange),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: html) else {
            return nil
        }
        let title = String(html[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }

    // MARK: - Text Cleanup Helpers

    private static func cleanHTMLText(_ text: String) -> String {
        let spacedBlocks = text.replacingOccurrences(
            of: #"</?(?:p|div|li|br|h[1-6]|tr|td|th)\b[^>]*>"#,
            with: " ",
            options: [.regularExpression, .caseInsensitive]
        )
        let strippedTags = spacedBlocks.replacingOccurrences(
            of: #"<[^>]+>"#,
            with: "",
            options: .regularExpression
        )
        let decoded = decodeHTMLEntities(strippedTags)
        return decoded
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func stripLeadingStepNumber(_ step: String) -> String {
        var result = step.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(?:step\s+\d+\s*[:.\-\)]?\s+|\d+\s*[\.\)]\s+)"#
        if let range = result.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
            result.removeSubrange(range)
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func cleanHostName(from url: URL) -> String? {
        guard var host = url.host?.lowercased(), !host.isEmpty else { return nil }
        if host.hasPrefix("www.") {
            host = String(host.dropFirst(4))
        }
        return host
    }
}
