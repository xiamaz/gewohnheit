import Foundation
import SwiftData

@Model
final class HabitEntry {
    var id: UUID = UUID()
    var dayKey: String = ""
    var completedAt: Date = Date()
    var pleasure: Int?
    var mastery: Int?
    var note: String = ""
    var habit: Habit?

    init(
        id: UUID = UUID(),
        dayKey: String,
        completedAt: Date = Date(),
        pleasure: Int? = nil,
        mastery: Int? = nil,
        note: String = "",
        habit: Habit? = nil
    ) {
        self.id = id
        self.dayKey = dayKey
        self.completedAt = completedAt
        self.pleasure = pleasure
        self.mastery = mastery
        self.note = note
        self.habit = habit
    }

    var hasRatings: Bool {
        pleasure != nil || mastery != nil
    }

    var hasNote: Bool {
        !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
