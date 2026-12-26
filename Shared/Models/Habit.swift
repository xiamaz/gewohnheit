import Foundation
import SwiftData

@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    var sortOrder: Int = 0
    var isArchived: Bool = false
    var isEmotionTracker: Bool = false
    var trackPleasureMastery: Bool = true
    var trackNote: Bool = true
    var reminderEnabled: Bool = false
    var reminderHour: Int = 9
    var reminderMinute: Int = 0
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \HabitEntry.habit)
    var entries: [HabitEntry]? = []

    init(
        id: UUID = UUID(),
        name: String,
        sortOrder: Int = 0,
        isArchived: Bool = false,
        isEmotionTracker: Bool = false,
        trackPleasureMastery: Bool = true,
        trackNote: Bool = true,
        reminderEnabled: Bool = false,
        reminderHour: Int = 9,
        reminderMinute: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.isEmotionTracker = isEmotionTracker
        self.trackPleasureMastery = trackPleasureMastery
        self.trackNote = trackNote
        self.reminderEnabled = reminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.createdAt = createdAt
    }

    var requiresCheckInSheet: Bool {
        trackPleasureMastery || trackNote
    }

    func entry(for dayKey: String) -> HabitEntry? {
        (entries ?? []).first { $0.dayKey == dayKey }
    }

    var reminderDate: Date {
        Calendar.current.date(
            bySettingHour: reminderHour,
            minute: reminderMinute,
            second: 0,
            of: Date()
        ) ?? Date()
    }

    var formattedReminderTime: String? {
        guard reminderEnabled else { return nil }
        return reminderDate.formatted(date: .omitted, time: .shortened)
    }
}
