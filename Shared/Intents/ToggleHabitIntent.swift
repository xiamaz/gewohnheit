import AppIntents
import Foundation
import SwiftData
import WidgetKit

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Habit"
    static let description = IntentDescription("Marks a habit as completed or incomplete for today.")

    @Parameter(title: "Habit ID")
    var habitID: String

    init() {}

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: habitID) else {
            return .result()
        }

        let container = SharedModelContainer.makeContainer(enableCloudKit: false)
        let context = container.mainContext

        let descriptor = FetchDescriptor<Habit>(
            predicate: #Predicate<Habit> { $0.id == uuid }
        )

        guard let habit = try context.fetch(descriptor).first else {
            return .result()
        }

        _ = context.checkIn(habit, dayKey: DayKey.today, toggle: true)
        guard context.hasChanges else { return .result() }
        try context.save()
        WidgetCenter.shared.reloadAllTimelines()
        await ReminderManager.shared.syncAllReminders(in: context, requestPermission: false)
        return .result()
    }
}
