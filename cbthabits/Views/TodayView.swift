import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)])
    private var allHabits: [Habit]

    @State private var selection = DaySelection()
    @State private var sheet: Sheet?
    @State private var statistics: Statistics?
    @State private var feedbackTrigger = 0

    private enum Statistics: Hashable {
        case habit(Habit)
        case emotions
    }

    private enum Sheet: Identifiable {
        case configuration
        case checkIn(Habit, HabitEntry, Date)
        case emotion(EmotionEntry?, Date)

        var id: String {
            switch self {
            case .configuration: "configuration"
            case .checkIn(_, let entry, _): entry.id.uuidString
            case .emotion(let entry, let date): entry?.id.uuidString ?? "new-\(DayKey.from(date))"
            }
        }
    }

    var body: some View {
        NavigationStack {
            DailyLog(
                date: selection.date,
                habits: allHabits.filter { !$0.isArchived },
                configure: { sheet = .configuration },
                checkIn: checkIn,
                logEmotion: { sheet = .emotion($0, selection.date) },
                showStats: { habit in
                    if let habit, !habit.isEmotionTracker {
                        statistics = .habit(habit)
                    } else {
                        statistics = .emotions
                    }
                }
            )
            .navigationTitle(DayKey.displayTitle(for: selection.date))
            .toolbar { toolbar }
            .sensoryFeedback(.selection, trigger: feedbackTrigger)
            .navigationDestination(item: $statistics) { destination in
                switch destination {
                case .habit(let habit): HabitStatsView(habit: habit)
                case .emotions: EmotionStatsView()
                }
            }
            .onAppear { context.ensureEmotionTracker(in: allHabits) }
        }
        .sheet(item: $sheet) { destination in
            switch destination {
            case .configuration: HabitConfigView()
            case .checkIn(let habit, let entry, let date):
                CheckInSheet(habit: habit, entry: entry, date: date)
            case .emotion(let entry, let date):
                EmotionCheckInSheet(entry: entry, date: date)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { selection.refresh() }
        }
        .onOpenURL(perform: openWidgetURL)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            HStack(spacing: 4) {
                Button("Previous Day", systemImage: "chevron.left") {
                    withAnimation(.snappy) { selection.shift(by: -1) }
                }
                .labelStyle(.iconOnly)
                Button("Next Day", systemImage: "chevron.right") {
                    withAnimation(.snappy) { selection.shift(by: 1) }
                }
                .labelStyle(.iconOnly)
                .disabled(selection.isToday)
                if !selection.isToday {
                    Button("Today") {
                        withAnimation(.snappy) { selection = DaySelection() }
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.leading, 4)
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Configure Habits", systemImage: "slider.horizontal.3") {
                sheet = .configuration
            }
            .labelStyle(.iconOnly)
        }
    }

    private func openWidgetURL(_ url: URL) {
        let habitID = AppConstants.parseCheckInHabitID(from: url)
        let isEmotion = AppConstants.isEmotionURL(url)
        guard url == AppConstants.todayURL || isEmotion || habitID != nil else { return }

        statistics = nil
        let today = DaySelection()
        selection = today
        if isEmotion {
            sheet = .emotion(nil, today.date)
        } else if let habit = allHabits.first(where: { $0.id == habitID && !$0.isArchived }) {
            checkIn(habit, toggle: false, date: today.date)
        }
    }

    private func checkIn(_ habit: Habit, toggle: Bool, date: Date) {
        if habit.isEmotionTracker {
            sheet = .emotion(nil, date)
            return
        }
        let entry = context.checkIn(habit, dayKey: DayKey.from(date), toggle: toggle)
        if context.hasChanges {
            context.saveTrackingChanges(.completion)
            feedbackTrigger += 1
        }
        if let entry, habit.requiresCheckInSheet || entry.hasRatings || entry.hasNote {
            sheet = .checkIn(habit, entry, date)
        }
    }
}
