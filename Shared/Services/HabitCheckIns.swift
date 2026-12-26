import SwiftData

extension ModelContext {
    /// Both widget and app use the same toggle. Opening a widget link must never undo a check-in.
    @MainActor
    func checkIn(_ habit: Habit, dayKey: String, toggle: Bool) -> HabitEntry? {
        guard !habit.isEmotionTracker, !habit.isArchived else { return nil }
        if let existing = habit.entry(for: dayKey) {
            guard toggle else { return existing }
            delete(existing)
            return nil
        }
        let entry = HabitEntry(dayKey: dayKey, habit: habit)
        insert(entry)
        return entry
    }
}
