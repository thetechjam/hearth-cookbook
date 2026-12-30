import Foundation

struct DetectedTimer: Identifiable, Hashable, Sendable {
    let id: String
    let durationSeconds: Int
    let label: String

    init(durationSeconds: Int, label: String? = nil) {
        self.durationSeconds = durationSeconds
        self.label = label ?? Self.formatLabel(seconds: durationSeconds)
        self.id = "timer_\(durationSeconds)"
    }

    static func formatLabel(seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60

        var parts: [String] = []
        if hours > 0 { parts.append("\(hours) hr") }
        if minutes > 0 { parts.append("\(minutes) min") }
        if secs > 0 && hours == 0 { parts.append("\(secs) sec") }
        return parts.isEmpty ? "0 sec" : parts.joined(separator: " ")
    }
}

enum StepTimerExtractor {
    /// Extracts actionable cooking timers from a recipe step instruction.
    /// For ranges (e.g., "10–12 minutes"), selects the lower bound so food does not overcook.
    static func extractTimers(from instruction: String) -> [DetectedTimer] {
        var found: [DetectedTimer] = []
        var consumedRanges: [NSRange] = []
        let nsRange = NSRange(instruction.startIndex..<instruction.endIndex, in: instruction)

        // 1. Compound hours + minutes: e.g. "1 hour 30 minutes", "2 hrs and 15 min"
        let compoundPattern = #"\b(\d+(?:\.\d+)?)\s*(?:hours?|hrs?|hr)\s*(?:and\s*)?(\d+)\s*(?:minutes?|mins?|min)\b"#
        if let compoundRegex = try? NSRegularExpression(pattern: compoundPattern, options: [.caseInsensitive]) {
            for match in compoundRegex.matches(in: instruction, range: nsRange) {
                guard let hRange = Range(match.range(at: 1), in: instruction),
                      let mRange = Range(match.range(at: 2), in: instruction),
                      let hours = Double(instruction[hRange]),
                      let mins = Double(instruction[mRange]) else { continue }
                let totalSeconds = Int((hours * 3600 + mins * 60).rounded())
                if totalSeconds > 0 {
                    found.append(DetectedTimer(durationSeconds: totalSeconds))
                    consumedRanges.append(match.range)
                }
            }
        }

        // 2. Single unit durations and ranges: e.g. "25 minutes", "10–12 mins", "1.5 hours", "45 seconds"
        let singlePattern = #"\b(\d+(?:\.\d+)?)\s*(?:(?:-|–|—|to)\s*\d+(?:\.\d+)?\s*)?(hours?|hrs?|hr|minutes?|mins?|min|seconds?|secs?|sec)\b"#
        if let singleRegex = try? NSRegularExpression(pattern: singlePattern, options: [.caseInsensitive]) {
            for match in singleRegex.matches(in: instruction, range: nsRange) {
                if consumedRanges.contains(where: { NSIntersectionRange($0, match.range).length > 0 }) {
                    continue
                }
                guard let valueRange = Range(match.range(at: 1), in: instruction),
                      let unitRange = Range(match.range(at: 2), in: instruction),
                      let value = Double(instruction[valueRange]) else { continue }

                let unit = instruction[unitRange].lowercased()
                let multiplier: Double
                if unit.hasPrefix("h") {
                    multiplier = 3600
                } else if unit.hasPrefix("m") {
                    multiplier = 60
                } else {
                    multiplier = 1
                }

                let totalSeconds = Int((value * multiplier).rounded())
                if totalSeconds > 0 && totalSeconds <= 86400 {
                    found.append(DetectedTimer(durationSeconds: totalSeconds))
                }
            }
        }

        // Deduplicate while preserving discovery order
        var seen = Set<Int>()
        return found.filter { seen.insert($0.durationSeconds).inserted }
    }
}
