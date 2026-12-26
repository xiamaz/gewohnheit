import AppIntents
import SwiftData
import SwiftUI
import WidgetKit

struct WidgetHabitItem: Identifiable, Sendable {
    let id: UUID
    let name: String
    let isCompleted: Bool
    let isEmotionTracker: Bool
    let pleasure: Int?
    let mastery: Int?
}

struct HabitsWidgetEntry: TimelineEntry {
    let date: Date
    let items: [WidgetHabitItem]

    var completedCount: Int {
        items.filter(\.isCompleted).count
    }
}

struct HabitsWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitsWidgetEntry {
        HabitsWidgetEntry(
            date: Date(),
            items: [
                WidgetHabitItem(id: UUID(), name: "Morning Walk", isCompleted: true, isEmotionTracker: false, pleasure: 4, mastery: 4),
                WidgetHabitItem(id: UUID(), name: "Read 15 min", isCompleted: false, isEmotionTracker: false, pleasure: nil, mastery: nil),
                WidgetHabitItem(id: UUID(), name: "Track Emotions", isCompleted: false, isEmotionTracker: true, pleasure: nil, mastery: nil)
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitsWidgetEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        completion(loadCurrentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitsWidgetEntry>) -> Void) {
        let entry = loadCurrentEntry()
        let nextUpdate = DayKey.nextMidnight()
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    private func loadCurrentEntry() -> HabitsWidgetEntry {
        let container = SharedModelContainer.makeContainer(enableCloudKit: false)
        let context = ModelContext(container)

        let descriptor = FetchDescriptor<Habit>(
            predicate: #Predicate<Habit> { !$0.isArchived },
            sortBy: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)]
        )

        let todayKey = DayKey.today
        let habits = (try? context.fetch(descriptor)) ?? []

        let emotionDescriptor = FetchDescriptor<EmotionEntry>(
            predicate: #Predicate<EmotionEntry> { $0.dayKey == todayKey }
        )
        let hasEmotionToday = !((try? context.fetch(emotionDescriptor)) ?? []).isEmpty

        let items = habits.map { habit in
            if habit.isEmotionTracker {
                return WidgetHabitItem(
                    id: habit.id,
                    name: habit.name,
                    isCompleted: hasEmotionToday,
                    isEmotionTracker: true,
                    pleasure: nil,
                    mastery: nil
                )
            }
            let entry = habit.entry(for: todayKey)
            return WidgetHabitItem(
                id: habit.id,
                name: habit.name,
                isCompleted: entry != nil,
                isEmotionTracker: false,
                pleasure: entry?.pleasure,
                mastery: entry?.mastery
            )
        }

        return HabitsWidgetEntry(date: Date(), items: items)
    }
}

struct HabitsWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitsWidgetEntry

    private var maxVisibleCount: Int {
        switch family {
        case .systemSmall:
            return 3
        case .systemMedium:
            return 4
        case .systemLarge:
            return 9
        default:
            return 4
        }
    }

    private var visibleItems: [WidgetHabitItem] {
        Array(entry.items.prefix(maxVisibleCount))
    }

    private var remainingCount: Int {
        max(0, entry.items.count - visibleItems.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today")
                    .font(.headline)
                Spacer()
                if !entry.items.isEmpty {
                    Text("\(entry.completedCount)/\(entry.items.count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if entry.items.isEmpty {
                Spacer()
                Text("No habits yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else {
                VStack(alignment: .leading, spacing: family == .systemSmall ? 7 : 8) {
                    ForEach(visibleItems) { item in
                        WidgetHabitRow(
                            item: item,
                            showRatings: family == .systemLarge
                        )
                    }
                }

                Spacer(minLength: 0)

                if remainingCount > 0 {
                    Text("+\(remainingCount) more")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .widgetURL(AppConstants.todayURL)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

private struct WidgetHabitRow: View {
    let item: WidgetHabitItem
    let showRatings: Bool

    var body: some View {
        HStack(spacing: 8) {
            if item.isEmotionTracker {
                Link(destination: AppConstants.emotionURL) {
                    HStack(spacing: 8) {
                        Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.body)
                            .foregroundStyle(item.isCompleted ? Color.accentColor : Color.secondary)
                            .widgetAccentable(item.isCompleted)

                        Text(item.name)
                            .font(.subheadline)
                            .lineLimit(1)
                            .foregroundStyle(item.isCompleted ? .secondary : .primary)
                            .strikethrough(item.isCompleted, color: .secondary.opacity(0.6))

                        Spacer(minLength: 4)
                    }
                }
            } else {
                Button(intent: ToggleHabitIntent(habitID: item.id)) {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.body)
                        .foregroundStyle(item.isCompleted ? Color.accentColor : Color.secondary)
                        .widgetAccentable(item.isCompleted)
                }
                .buttonStyle(.plain)

                Link(destination: AppConstants.checkInURL(for: item.id)) {
                    HStack(spacing: 6) {
                        Text(item.name)
                            .font(.subheadline)
                            .lineLimit(1)
                            .foregroundStyle(item.isCompleted ? .secondary : .primary)
                            .strikethrough(item.isCompleted, color: .secondary.opacity(0.6))

                        Spacer(minLength: 4)

                        if showRatings, item.isCompleted, (item.pleasure != nil || item.mastery != nil) {
                            HStack(spacing: 4) {
                                if let p = item.pleasure {
                                    Text("P\(p)").foregroundStyle(Color.pleasureColor)
                                }
                                if let m = item.mastery {
                                    Text("M\(m)").foregroundStyle(Color.masteryColor)
                                }
                            }
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .widgetAccentable()
                        }
                    }
                }
            }
        }
    }
}

struct HabitsWidget: Widget {
    let kind: String = "HabitsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitsWidgetProvider()) { entry in
            HabitsWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Gewohnheit - Daily Habits")
        .description("Quickly check off today's habits from your Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
