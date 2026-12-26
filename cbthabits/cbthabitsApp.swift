import SwiftData
import SwiftUI
import WidgetKit

@main
struct cbthabitsApp: App {
    @Environment(\.scenePhase) private var scenePhase

    private let modelContainer: ModelContainer

    init() {
        self.modelContainer = SharedModelContainer.makeContainer(enableCloudKit: true)
    }

    var body: some Scene {
        WindowGroup {
            TodayView()
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        syncOnActive()
                    }
                }
        }
        .modelContainer(modelContainer)
    }

    @MainActor
    private func syncOnActive() {
        WidgetCenter.shared.reloadAllTimelines()
        let context = modelContainer.mainContext
        Task {
            await ReminderManager.shared.syncAllReminders(in: context)
        }
    }
}
