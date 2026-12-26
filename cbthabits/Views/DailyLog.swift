import SwiftData
import SwiftUI

struct DailyLog: View {
    @Environment(\.modelContext) private var context
    @Query private var emotions: [EmotionEntry]

    let date: Date
    let habits: [Habit]
    let configure: () -> Void
    let checkIn: (Habit, Bool, Date) -> Void
    let logEmotion: (EmotionEntry?) -> Void
    let showStats: (Habit?) -> Void

    init(date: Date, habits: [Habit], configure: @escaping () -> Void,
         checkIn: @escaping (Habit, Bool, Date) -> Void,
         logEmotion: @escaping (EmotionEntry?) -> Void,
         showStats: @escaping (Habit?) -> Void) {
        self.date = date
        self.habits = habits
        self.configure = configure
        self.checkIn = checkIn
        self.logEmotion = logEmotion
        self.showStats = showStats
        let key = DayKey.from(date)
        _emotions = Query(filter: #Predicate<EmotionEntry> { $0.dayKey == key },
                          sort: \EmotionEntry.recordedAt, order: .reverse)
    }

    var body: some View {
        let key = DayKey.from(date)
        let completed = habits.filter {
            $0.isEmotionTracker ? !emotions.isEmpty : $0.entry(for: key) != nil
        }.count
        List {
            Section {
                if habits.isEmpty {
                    ContentUnavailableView {
                        Label("No Habits Yet", systemImage: "checkmark.circle")
                    } description: {
                        Text("Add habits in the config panel to start tracking daily check-ins.")
                    } actions: {
                        Button("Configure Habits", action: configure).buttonStyle(.borderedProminent)
                    }
                    .listRowBackground(Color.clear)
                }
                ForEach(habits) { habit in
                    HabitRow(
                        habit: habit,
                        entry: habit.isEmotionTracker ? nil : habit.entry(for: key),
                        emotions: emotions,
                        onToggle: { checkIn(habit, true, date) },
                        onTapRow: { checkIn(habit, !habit.requiresCheckInSheet, date) },
                        onOpenStats: { showStats(habit) }
                    )
                    .contextMenu {
                        Button("View Statistics", systemImage: "chart.xyaxis.line") { showStats(habit) }
                    }
                }
            } header: {
                HStack {
                    Text(DayKey.displaySubtitle(for: date))
                    Spacer()
                    if !habits.isEmpty {
                        Text("\(completed) of \(habits.count)").monospacedDigit()
                    }
                }
                .font(.subheadline)
            }
            emotionSection
        }
        .textCase(nil)
        .listStyle(.insetGrouped)
    }

    private var emotionSection: some View {
        Section {
            ForEach(emotions) { entry in
                Button { logEmotion(entry) } label: {
                    HStack(spacing: 12) {
                        Text("\(entry.rating)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(EmotionStyle(entry.rating).ink)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(EmotionStyle(entry.rating).fill))
                        Text(entry.hasNote ? entry.note : "No note")
                            .foregroundStyle(entry.hasNote ? .primary : .secondary)
                            .lineLimit(2)
                        Spacer(minLength: 8)
                        Text(entry.formattedTime)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        context.delete(entry)
                        context.saveTrackingChanges(.completion)
                    }
                }
            }
            Button { logEmotion(nil) } label: {
                Label(emotions.isEmpty ? "Log Emotion" : "Log Another",
                      systemImage: emotions.isEmpty ? "plus.circle" : "plus")
                    .font(emotions.isEmpty ? .body : .subheadline)
            }
        } header: {
            HStack {
                Text("Emotions")
                Spacer()
                Button("Emotion Statistics", systemImage: "chart.xyaxis.line") { showStats(nil) }
                    .labelStyle(.iconOnly)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }
}

private struct HabitRow: View {
    let habit: Habit
    let entry: HabitEntry?
    let emotions: [EmotionEntry]
    let onToggle: () -> Void
    let onTapRow: () -> Void
    let onOpenStats: () -> Void

    private var completed: Bool { habit.isEmotionTracker ? !emotions.isEmpty : entry != nil }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(completed ? Color.accentColor : Color.secondary.opacity(0.6), Color.checkedFill)
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityLabel(habit.isEmotionTracker ? "Log emotion" : "\(completed ? "Uncheck" : "Check") \(habit.name)")

            Button(action: onTapRow) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(habit.name)
                            .foregroundStyle(completed ? .secondary : .primary)
                            .strikethrough(completed, color: .secondary.opacity(0.6))
                        HStack(spacing: 8) {
                            if let time = habit.formattedReminderTime { Label(time, systemImage: "bell") }
                            if let entry, entry.hasNote { Label(entry.note, systemImage: "note.text").lineLimit(1) }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    badges
                }
                .contentShape(Rectangle())
            }
            Button(action: onOpenStats) {
                Image(systemName: "chart.xyaxis.line")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Statistics for \(habit.name)")
        }
        .buttonStyle(.plain)
        .padding(.vertical, 4)
    }

    @ViewBuilder private var badges: some View {
        if habit.isEmotionTracker, let first = emotions.first {
            let average = Double(emotions.reduce(0) { $0 + $1.rating }) / Double(emotions.count)
            let label = emotions.count == 1 ? "\(first.rating)/5" : String(format: "%.1f · %d×", average, emotions.count)
            badge(label, color: .accentColor)
        } else if let entry {
            if entry.hasRatings {
                HStack(spacing: 6) {
                    if let p = entry.pleasure { badge("P \(p)", color: .pleasureColor) }
                    if let m = entry.mastery { badge("M \(m)", color: .masteryColor) }
                }
            } else if habit.trackPleasureMastery {
                badge("Add P/M", color: .secondary)
            }
        }
    }

    private func badge(_ label: String, color: Color) -> some View {
        Text(label)
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.12)))
    }
}
