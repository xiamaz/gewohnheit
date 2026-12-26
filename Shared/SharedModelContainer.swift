import Foundation
import SwiftData

enum SharedModelContainer {
    static let schema = Schema([
        Habit.self,
        HabitEntry.self,
        EmotionEntry.self
    ])

    static func makeContainer(enableCloudKit: Bool) -> ModelContainer {
        let hasAppGroup = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppConstants.appGroupID
        ) != nil

        let groupContainer: ModelConfiguration.GroupContainer = hasAppGroup
            ? .identifier(AppConstants.appGroupID)
            : .automatic

        if enableCloudKit {
            let cloudConfig = ModelConfiguration(
                "cbthabits",
                schema: schema,
                groupContainer: groupContainer,
                cloudKitDatabase: .private(AppConstants.cloudKitContainerID)
            )
            if let container = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
                return container
            }
        }

        let localConfig = ModelConfiguration(
            "cbthabits",
            schema: schema,
            groupContainer: groupContainer,
            cloudKitDatabase: .none
        )
        if let container = try? ModelContainer(for: schema, configurations: [localConfig]) {
            return container
        }

        do {
            return try ModelContainer(for: schema)
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }
    }
}
