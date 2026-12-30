import Foundation
import Observation
import UserNotifications
#if canImport(UIKit)
import UIKit
#endif

/// Represents an active, paused, or completed cooking timer tied to a recipe step.
struct ActiveCookingTimer: Identifiable, Equatable {
    let id: UUID
    var label: String
    var recipeTitle: String
    let totalSeconds: Int
    var remainingSeconds: Int
    var endDate: Date?
    var isRunning: Bool
    var isFinished: Bool

    init(
        id: UUID = UUID(),
        label: String,
        recipeTitle: String,
        totalSeconds: Int,
        remainingSeconds: Int? = nil,
        endDate: Date? = nil,
        isRunning: Bool = true,
        isFinished: Bool = false
    ) {
        let clampedTotal = max(0, totalSeconds)
        self.id = id
        self.label = label
        self.recipeTitle = recipeTitle
        self.totalSeconds = clampedTotal
        self.remainingSeconds = max(0, remainingSeconds ?? clampedTotal)
        self.endDate = endDate
        self.isRunning = isRunning
        self.isFinished = isFinished
    }

    /// Formats remaining time as `MM:SS` under an hour, or `H:MM:SS` for an hour or longer.
    var formattedRemaining: String {
        let clamped = max(0, remainingSeconds)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let seconds = clamped % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    /// Completion fraction between `0.0` (just started) and `1.0` (finished).
    var progress: Double {
        guard totalSeconds > 0 else { return 1.0 }
        let elapsed = Double(totalSeconds - remainingSeconds)
        return min(max(elapsed / Double(totalSeconds), 0.0), 1.0)
    }
}

/// Manages multiple concurrent cooking timers using wall-clock `endDate` tracking
/// (so timers remain accurate after backgrounding) and local notifications.
@MainActor
@Observable
final class CookingTimerManager {
    var timers: [ActiveCookingTimer] = []

    @ObservationIgnored private var tickTimer: Timer?
    @ObservationIgnored private var hasRequestedNotifications = false
    @ObservationIgnored private var foregroundObserver: NSObjectProtocol?

    init() {
        #if canImport(UIKit)
        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncTimersWithClock()
            }
        }
        #endif
    }

    deinit {
        tickTimer?.invalidate()
        if let foregroundObserver {
            NotificationCenter.default.removeObserver(foregroundObserver)
        }
    }

    // MARK: - Public Controls

    func startTimer(seconds: Int, label: String, recipeTitle: String) {
        guard seconds > 0 else { return }

        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedLabel = trimmedLabel.isEmpty ? "Cooking Timer" : trimmedLabel
        let trimmedRecipe = recipeTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        let endDate = Date().addingTimeInterval(TimeInterval(seconds))
        let newTimer = ActiveCookingTimer(
            id: UUID(),
            label: resolvedLabel,
            recipeTitle: trimmedRecipe,
            totalSeconds: seconds,
            remainingSeconds: seconds,
            endDate: endDate,
            isRunning: true,
            isFinished: false
        )

        timers.append(newTimer)
        ensureTickTimerRunning()
        requestNotificationAuthorizationIfNeededAndSchedule(timer: newTimer, interval: TimeInterval(seconds))
    }

    func togglePause(id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        guard !timers[index].isFinished else { return }

        if timers[index].isRunning {
            if let endDate = timers[index].endDate {
                let remaining = Int(ceil(endDate.timeIntervalSinceNow))
                timers[index].remainingSeconds = max(0, remaining)
            }
            timers[index].isRunning = false
            timers[index].endDate = nil

            if timers[index].remainingSeconds == 0 {
                timers[index].isFinished = true
            }

            cancelNotification(for: id)
            stopTickTimerIfIdle()
        } else {
            let remaining = timers[index].remainingSeconds
            guard remaining > 0 else {
                timers[index].isFinished = true
                return
            }

            let newEndDate = Date().addingTimeInterval(TimeInterval(remaining))
            timers[index].endDate = newEndDate
            timers[index].isRunning = true
            timers[index].isFinished = false

            ensureTickTimerRunning()
            scheduleNotification(for: timers[index], interval: TimeInterval(remaining))
        }
    }

    func cancelTimer(id: UUID) {
        timers.removeAll { $0.id == id }
        cancelNotification(for: id)
        stopTickTimerIfIdle()
    }

    func clearFinished() {
        let finishedIDs = timers.filter(\.isFinished).map(\.id)
        for id in finishedIDs {
            cancelNotification(for: id)
        }
        timers.removeAll { $0.isFinished }
        stopTickTimerIfIdle()
    }

    // MARK: - Clock Tick

    private func ensureTickTimerRunning() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncTimersWithClock()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stopTickTimerIfIdle() {
        let hasRunning = timers.contains { $0.isRunning }
        if !hasRunning {
            tickTimer?.invalidate()
            tickTimer = nil
        }
    }

    private func syncTimersWithClock() {
        let now = Date()

        for index in timers.indices {
            guard timers[index].isRunning, let endDate = timers[index].endDate else { continue }
            let remaining = Int(ceil(endDate.timeIntervalSince(now)))

            if remaining <= 0 {
                timers[index].remainingSeconds = 0
                timers[index].isRunning = false
                timers[index].isFinished = true
                timers[index].endDate = nil
            } else if timers[index].remainingSeconds != remaining {
                timers[index].remainingSeconds = remaining
            }
        }

        stopTickTimerIfIdle()
    }

    // MARK: - Local Notifications

    private func notificationIdentifier(for id: UUID) -> String {
        "com.hearthcookbook.timer.\(id.uuidString)"
    }

    private func requestNotificationAuthorizationIfNeededAndSchedule(
        timer: ActiveCookingTimer,
        interval: TimeInterval
    ) {
        let timerID = timer.id
        let center = UNUserNotificationCenter.current()

        if hasRequestedNotifications {
            scheduleNotification(for: timer, interval: interval)
            return
        }

        hasRequestedNotifications = true
        center.getNotificationSettings { [weak self] settings in
            guard let self else { return }
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    guard granted else { return }
                    Task { @MainActor [weak self] in
                        self?.scheduleNotificationIfStillRunning(timerID: timerID)
                    }
                }
            case .authorized, .provisional, .ephemeral:
                Task { @MainActor [weak self] in
                    self?.scheduleNotificationIfStillRunning(timerID: timerID)
                }
            case .denied:
                break
            @unknown default:
                break
            }
        }
    }

    private func scheduleNotificationIfStillRunning(timerID: UUID) {
        guard let liveTimer = timers.first(where: { $0.id == timerID }),
              liveTimer.isRunning,
              let endDate = liveTimer.endDate else {
            return
        }
        let remainingInterval = endDate.timeIntervalSinceNow
        guard remainingInterval > 0 else { return }
        scheduleNotification(for: liveTimer, interval: remainingInterval)
    }

    private func scheduleNotification(for timer: ActiveCookingTimer, interval: TimeInterval) {
        guard interval > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = timer.label
        if !timer.recipeTitle.isEmpty {
            content.subtitle = timer.recipeTitle
        }
        content.body = "Your cooking timer is complete."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationIdentifier(for: timer.id),
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    private func cancelNotification(for id: UUID) {
        let identifier = notificationIdentifier(for: id)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
}
