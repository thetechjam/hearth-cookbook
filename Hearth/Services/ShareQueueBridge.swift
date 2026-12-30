import Foundation

/// Lightweight App Group storage bridge shared between the Hearth main app
/// and the Hearth Share Extension. Uses only Foundation so both targets can
/// compile it without pulling in SwiftUI, UIKit, or SwiftData.
enum ShareQueueBridge {
    private static let lock = NSLock()

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: AppConfig.appGroupID) ?? .standard
    }

    /// Trims whitespace, validates non-empty input, appends deduplicating,
    /// and persists the pending shared URL list in the shared App Group defaults.
    static func enqueue(urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }

        let defaults = sharedDefaults
        var queue = defaults.stringArray(forKey: AppConfig.pendingSharedURLsKey) ?? []
        if !queue.contains(trimmed) {
            queue.append(trimmed)
            defaults.set(queue, forKey: AppConfig.pendingSharedURLsKey)
        }
    }

    /// Returns all pending shared URLs in FIFO order and clears the queue.
    static func dequeueAll() -> [String] {
        lock.lock()
        defer { lock.unlock() }

        let defaults = sharedDefaults
        let queue = defaults.stringArray(forKey: AppConfig.pendingSharedURLsKey) ?? []
        if !queue.isEmpty {
            defaults.removeObject(forKey: AppConfig.pendingSharedURLsKey)
        }
        return queue
    }

    /// Indicates whether one or more shared URLs are waiting to be imported.
    static var hasPendingURLs: Bool {
        lock.lock()
        defer { lock.unlock() }

        let queue = sharedDefaults.stringArray(forKey: AppConfig.pendingSharedURLsKey) ?? []
        return !queue.isEmpty
    }
}
