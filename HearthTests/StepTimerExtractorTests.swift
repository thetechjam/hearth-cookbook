import XCTest
@testable import Hearth

final class StepTimerExtractorTests: XCTestCase {

    // MARK: - Compound Hours + Minutes

    func testExtractCompoundHoursAndMinutes() {
        let timers = StepTimerExtractor.extractTimers(
            from: "Braise covered in the oven for 1 hour 30 minutes until fork-tender."
        )
        XCTAssertEqual(timers.count, 1)
        XCTAssertEqual(timers[0].durationSeconds, 5400)
        XCTAssertEqual(timers[0].label, "1 hr 30 min")
        XCTAssertEqual(timers[0].id, "timer_5400")

        let withAnd = StepTimerExtractor.extractTimers(
            from: "Simmer gently for 2 hrs and 15 min, stirring occasionally."
        )
        XCTAssertEqual(withAnd.count, 1)
        XCTAssertEqual(withAnd[0].durationSeconds, 8100)
        XCTAssertEqual(withAnd[0].label, "2 hr 15 min")
    }

    // MARK: - Single Durations

    func testExtractSingleDurations() {
        let minutes = StepTimerExtractor.extractTimers(from: "Bake at 375°F for 25 minutes.")
        XCTAssertEqual(minutes.map(\.durationSeconds), [1500])
        XCTAssertEqual(minutes.map(\.label), ["25 min"])

        let seconds = StepTimerExtractor.extractTimers(from: "Whisk vigorously for 45 seconds until frothy.")
        XCTAssertEqual(seconds.map(\.durationSeconds), [45])
        XCTAssertEqual(seconds.map(\.label), ["45 sec"])

        let fractionalHours = StepTimerExtractor.extractTimers(from: "Let the dough rise for 1.5 hours in a warm spot.")
        XCTAssertEqual(fractionalHours.map(\.durationSeconds), [5400])
        XCTAssertEqual(fractionalHours.map(\.label), ["1 hr 30 min"])

        let multiple = StepTimerExtractor.extractTimers(
            from: "Sear for 3 minutes per side, then rest on a cutting board for 10 minutes."
        )
        XCTAssertEqual(multiple.map(\.durationSeconds), [180, 600])
        XCTAssertEqual(multiple.map(\.label), ["3 min", "10 min"])
    }

    func testExtractCompoundAndSeparateSingleTimerInSameStep() {
        let timers = StepTimerExtractor.extractTimers(
            from: "Roast for 1 hour 15 minutes, then let rest for 20 minutes before carving."
        )
        XCTAssertEqual(timers.map(\.durationSeconds), [4500, 1200])
        XCTAssertEqual(timers.map(\.label), ["1 hr 15 min", "20 min"])
    }

    // MARK: - Ranges (Lower Bound Selection)

    func testExtractRangesUsesLowerBound() {
        let enDash = StepTimerExtractor.extractTimers(from: "Simmer uncovered for 10–12 mins until thickened.")
        XCTAssertEqual(enDash.map(\.durationSeconds), [600])
        XCTAssertEqual(enDash.map(\.label), ["10 min"])

        let hyphen = StepTimerExtractor.extractTimers(from: "Bake for 20-25 minutes until golden brown.")
        XCTAssertEqual(hyphen.map(\.durationSeconds), [1200])
        XCTAssertEqual(hyphen.map(\.label), ["20 min"])

        let wordTo = StepTimerExtractor.extractTimers(from: "Sauté for 5 to 7 minutes until translucent.")
        XCTAssertEqual(wordTo.map(\.durationSeconds), [300])
        XCTAssertEqual(wordTo.map(\.label), ["5 min"])

        let emDashSeconds = StepTimerExtractor.extractTimers(from: "Pulse in a food processor for 30—45 seconds.")
        XCTAssertEqual(emDashSeconds.map(\.durationSeconds), [30])
        XCTAssertEqual(emDashSeconds.map(\.label), ["30 sec"])
    }

    // MARK: - Deduplication

    func testDeduplicatesIdenticalDurationsInSameStep() {
        let repeatedMinutes = StepTimerExtractor.extractTimers(
            from: "Cook for 5 minutes, stir well, and continue cooking for another 5 minutes."
        )
        XCTAssertEqual(repeatedMinutes.count, 1)
        XCTAssertEqual(repeatedMinutes[0].durationSeconds, 300)

        let equivalentUnits = StepTimerExtractor.extractTimers(
            from: "Sear for 1 minute, flip, and sear for 60 seconds."
        )
        XCTAssertEqual(equivalentUnits.count, 1)
        XCTAssertEqual(equivalentUnits[0].durationSeconds, 60)

        let equivalentCompoundAndDecimal = StepTimerExtractor.extractTimers(
            from: "Braise for 1 hour 30 minutes (about 1.5 hours total)."
        )
        XCTAssertEqual(equivalentCompoundAndDecimal.count, 1)
        XCTAssertEqual(equivalentCompoundAndDecimal[0].durationSeconds, 5400)
    }

    // MARK: - Empty & Boundary Cases

    func testReturnsEmptyWhenNoValidDurationsExist() {
        XCTAssertTrue(
            StepTimerExtractor.extractTimers(
                from: "Season generously with kosher salt and freshly ground black pepper."
            ).isEmpty
        )
        XCTAssertTrue(StepTimerExtractor.extractTimers(from: "").isEmpty)
        XCTAssertTrue(StepTimerExtractor.extractTimers(from: "Rest for 0 minutes.").isEmpty)
        XCTAssertTrue(StepTimerExtractor.extractTimers(from: "Cure in the fridge for 48 hours.").isEmpty)

        let maxAllowed = StepTimerExtractor.extractTimers(from: "Marinate for 24 hours.")
        XCTAssertEqual(maxAllowed.map(\.durationSeconds), [86400])
        XCTAssertEqual(maxAllowed.map(\.label), ["24 hr"])
    }

    // MARK: - Label Formatting

    func testDetectedTimerFormatLabel() {
        XCTAssertEqual(DetectedTimer.formatLabel(seconds: 0), "0 sec")
        XCTAssertEqual(DetectedTimer.formatLabel(seconds: 45), "45 sec")
        XCTAssertEqual(DetectedTimer.formatLabel(seconds: 60), "1 min")
        XCTAssertEqual(DetectedTimer.formatLabel(seconds: 90), "1 min 30 sec")
        XCTAssertEqual(DetectedTimer.formatLabel(seconds: 3600), "1 hr")
        XCTAssertEqual(DetectedTimer.formatLabel(seconds: 5400), "1 hr 30 min")
        XCTAssertEqual(DetectedTimer.formatLabel(seconds: 5445), "1 hr 30 min")

        let custom = DetectedTimer(durationSeconds: 300, label: "Rest Steak")
        XCTAssertEqual(custom.label, "Rest Steak")
        XCTAssertEqual(custom.id, "timer_300")
    }
}
