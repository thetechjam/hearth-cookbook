import Foundation
import ImageIO
import UIKit
import Vision

enum CookbookOCRError: LocalizedError, Equatable, Sendable {
    case noImages
    case noTextRecognized
    case recognitionFailed(String)

    var errorDescription: String? {
        switch self {
        case .noImages:
            return "Please capture or select at least one cookbook page to scan."
        case .noTextRecognized:
            return "No readable recipe text was found in the scanned image. Try better lighting or a closer shot."
        case .recognitionFailed(let detail):
            return "Could not scan the recipe page: \(detail)"
        }
    }
}

enum CookbookOCRService {
    private struct PreparedPage: @unchecked Sendable {
        let cgImage: CGImage?
        let ciImage: CIImage?
        let orientation: CGImagePropertyOrientation
    }

    static func recognizeAndParse(images: [UIImage]) async throws -> DraftRecipe {
        guard !images.isEmpty else {
            throw CookbookOCRError.noImages
        }

        let pages = images.map { image in
            PreparedPage(
                cgImage: image.cgImage,
                ciImage: image.ciImage,
                orientation: cgOrientation(for: image.imageOrientation)
            )
        }

        let recognizedPages: [String] = try await Task.detached(priority: .userInitiated) {
            var outputs: [String] = []
            for page in pages {
                let pageText = try recognizeText(in: page)
                let trimmed = pageText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    outputs.append(trimmed)
                }
            }
            return outputs
        }.value

        let combinedText = recognizedPages.joined(separator: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !combinedText.isEmpty else {
            throw CookbookOCRError.noTextRecognized
        }

        return RecipeTextParser.parse(text: combinedText, source: .cookbookScan)
    }

    // MARK: - Vision Recognition

    private static func recognizeText(in page: PreparedPage) throws -> String {
        let handler: VNImageRequestHandler
        if let cgImage = page.cgImage {
            handler = VNImageRequestHandler(
                cgImage: cgImage,
                orientation: page.orientation,
                options: [:]
            )
        } else if let ciImage = page.ciImage {
            handler = VNImageRequestHandler(
                ciImage: ciImage,
                orientation: page.orientation,
                options: [:]
            )
        } else {
            return ""
        }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        do {
            try handler.perform([request])
        } catch {
            throw CookbookOCRError.recognitionFailed(error.localizedDescription)
        }

        guard let observations = request.results, !observations.isEmpty else {
            return ""
        }

        return assembleOrderedLines(from: observations)
    }

    /// Orders Vision observations top-to-bottom (higher normalized Y first) and left-to-right within each line.
    private static func assembleOrderedLines(from observations: [VNRecognizedTextObservation]) -> String {
        struct LineItem {
            let text: String
            let minX: CGFloat
            let midY: CGFloat
            let height: CGFloat
        }

        let items: [LineItem] = observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let box = observation.boundingBox
            return LineItem(
                text: trimmed,
                minX: box.minX,
                midY: box.midY,
                height: box.height
            )
        }

        guard !items.isEmpty else { return "" }

        // Strictly sort top-to-bottom (Vision origin is bottom-left, so larger midY is higher on the page)
        let sortedTopToBottom = items.sorted { lhs, rhs in
            if lhs.midY != rhs.midY {
                return lhs.midY > rhs.midY
            }
            return lhs.minX < rhs.minX
        }

        // Group items on the same horizontal visual line
        var groupedLines: [[LineItem]] = []
        for item in sortedTopToBottom {
            if var currentGroup = groupedLines.last, let anchor = currentGroup.first {
                let tolerance = max(0.012, min(anchor.height, item.height) * 0.55)
                if abs(item.midY - anchor.midY) <= tolerance {
                    currentGroup.append(item)
                    groupedLines[groupedLines.count - 1] = currentGroup
                    continue
                }
            }
            groupedLines.append([item])
        }

        let assembled = groupedLines.map { lineGroup -> String in
            lineGroup
                .sorted { $0.minX < $1.minX }
                .map(\.text)
                .joined(separator: " ")
        }

        return assembled.joined(separator: "\n")
    }

    private static func cgOrientation(for uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch uiOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
