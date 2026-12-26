import OSLog
import SwiftData
import WidgetKit

@MainActor
extension ModelContext {
    enum TrackingChange {
        case details, completion, configuration(requestPermission: Bool)
    }

    func saveTrackingChanges(_ change: TrackingChange) {
        guard hasChanges else { return }
        do {
            try save()
        } catch {
            Logger(subsystem: "com.max.cbthabits", category: "Persistence")
                .error("Could not save tracking changes: \(error.localizedDescription, privacy: .private)")
            return
        }
        WidgetCenter.shared.reloadAllTimelines()
        let requestPermission: Bool
        switch change {
        case .details: return
        case .completion: requestPermission = false
        case .configuration(let enabled): requestPermission = enabled
        }
        Task {
            await ReminderManager.shared.syncAllReminders(in: self, requestPermission: requestPermission)
        }
    }

    func ensureEmotionTracker(in habits: [Habit]) {
        let trackers = habits.filter(\.isEmotionTracker).sorted { $0.createdAt < $1.createdAt }
        if trackers.isEmpty {
            insert(Habit(
                name: "Track Emotions",
                sortOrder: (habits.map(\.sortOrder).max() ?? -1) + 1,
                isEmotionTracker: true,
                reminderHour: 20
            ))
        } else {
            // Two devices may create a default tracker before the first sync.
            guard trackers.count > 1 else { return }
            for duplicate in trackers.dropFirst() { delete(duplicate) }
        }
        saveTrackingChanges(.configuration(requestPermission: false))
    }
}
