import Foundation
import SwiftData
import UserNotifications

@MainActor
final class ReminderManager {
    static let shared = ReminderManager()

    private let center = UNUserNotificationCenter.current()
    private let prefix = "habit-reminder-"
    private let maxTotalNotifications = 60
    private let maxDaysAhead = 14

    private init() {}

    private struct TimeSlot: Hashable {
        let hour: Int
        let minute: Int
    }

    private func notificationIdentifier(dayKey: String, slot: TimeSlot) -> String {
        String(format: "%@%@-%02d-%02d", prefix, dayKey, slot.hour, slot.minute)
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        let settings = await center.notificationSettings()
        return settings.authorizationStatus
    }

    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        let status = await authorizationStatus()
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    /// Rebuilds all upcoming habit reminders from the given `ModelContext`,
    /// skipping any habit already completed for a given day and batching habits
    /// that share the same reminder time into a single notification.
    func syncAllReminders(in context: ModelContext, requestPermission: Bool = false) async {
        let habitDescriptor = FetchDescriptor<Habit>(
            sortBy: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)]
        )
        let habits = (try? context.fetch(habitDescriptor)) ?? []

        let emotionDescriptor = FetchDescriptor<EmotionEntry>()
        let emotionEntries = (try? context.fetch(emotionDescriptor)) ?? []
        let emotionCompletedDays = Set(emotionEntries.map(\.dayKey))

        await syncAllReminders(
            for: habits,
            emotionCompletedDays: emotionCompletedDays,
            requestPermission: requestPermission
        )
    }

    func syncAllReminders(
        for habits: [Habit],
        emotionCompletedDays: Set<String> = [],
        requestPermission: Bool = false
    ) async {
        let activeWithReminders = habits
            .filter { !$0.isArchived && $0.reminderEnabled }
            .sorted {
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                return $0.createdAt < $1.createdAt
            }

        // Clear all previously scheduled habit reminders
        let pending = await center.pendingNotificationRequests()
        let existingIDs = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
        if !existingIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: existingIDs)
        }

        guard !activeWithReminders.isEmpty else { return }

        let granted: Bool
        if requestPermission {
            granted = await requestAuthorizationIfNeeded()
        } else {
            let status = await authorizationStatus()
            granted = (status == .authorized || status == .provisional || status == .ephemeral)
        }
        guard granted else { return }

        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)

        // Precompute completed dayKeys per habit
        let completedByHabitID: [UUID: Set<String>] = Dictionary(
            uniqueKeysWithValues: activeWithReminders.map { habit in
                if habit.isEmotionTracker {
                    return (habit.id, emotionCompletedDays)
                }
                return (habit.id, Set((habit.entries ?? []).map(\.dayKey)))
            }
        )

        var scheduledCount = 0

        for offset in 0..<maxDaysAhead {
            guard scheduledCount < maxTotalNotifications else { break }
            guard let dayDate = calendar.date(byAdding: .day, value: offset, to: startOfToday) else {
                continue
            }

            let dayKey = DayKey.from(dayDate, calendar: calendar)

            // Group uncompleted habits for this day by (hour, minute)
            var groupedBySlot: [TimeSlot: [Habit]] = [:]
            for habit in activeWithReminders {
                if completedByHabitID[habit.id]?.contains(dayKey) == true {
                    continue
                }
                let slot = TimeSlot(hour: habit.reminderHour, minute: habit.reminderMinute)
                groupedBySlot[slot, default: []].append(habit)
            }

            let sortedSlots = groupedBySlot.keys.sorted {
                if $0.hour != $1.hour { return $0.hour < $1.hour }
                return $0.minute < $1.minute
            }

            for slot in sortedSlots {
                guard scheduledCount < maxTotalNotifications else { break }
                guard let habitsInSlot = groupedBySlot[slot], !habitsInSlot.isEmpty else {
                    continue
                }

                guard let fireDate = calendar.date(
                    bySettingHour: slot.hour,
                    minute: slot.minute,
                    second: 0,
                    of: dayDate
                ), fireDate > now else {
                    continue
                }

                let content = UNMutableNotificationContent()
                if habitsInSlot.count == 1, let single = habitsInSlot.first {
                    content.title = single.name
                    content.body = "Time to check in on your habit."
                } else {
                    content.title = "\(habitsInSlot.count) Habits"
                    content.body = habitsInSlot.map(\.name).joined(separator: ", ")
                }
                content.sound = .default

                let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let identifier = notificationIdentifier(dayKey: dayKey, slot: slot)
                let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

                try? await center.add(request)
                scheduledCount += 1
            }
        }
    }
}
