import SwiftData
import SwiftUI

struct CheckInSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let habit: Habit
    let entry: HabitEntry
    let date: Date

    @State private var pleasure: Int?
    @State private var mastery: Int?
    @State private var note: String
    @State private var didRemove = false

    init(habit: Habit, entry: HabitEntry, date: Date) {
        self.habit = habit
        self.entry = entry
        self.date = date
        _pleasure = State(initialValue: entry.pleasure)
        _mastery = State(initialValue: entry.mastery)
        _note = State(initialValue: entry.note)
    }

    private var showRatingsSection: Bool {
        habit.trackPleasureMastery || entry.hasRatings
    }

    private var showNoteSection: Bool {
        habit.trackNote || entry.hasNote
    }

    var body: some View {
        NavigationStack {
            Form {
                if showRatingsSection {
                    Section {
                        RatingRow(title: "Pleasure", selection: $pleasure)
                        RatingRow(title: "Mastery", selection: $mastery)
                    } footer: {
                        Text("Rate from 1 (low) to 5 (high). Tap a number again to clear.")
                    }
                }

                if showNoteSection {
                    Section("Note") {
                        TextField(
                            "How did it feel? Any effects noticed?",
                            text: $note,
                            axis: .vertical
                        )
                        .lineLimit(3...6)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        uncheckHabit()
                    } label: {
                        Text("Remove Check-in")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onDisappear {
                if !didRemove {
                    saveChanges()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func saveChanges() {
        entry.pleasure = pleasure
        entry.mastery = mastery
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        modelContext.saveTrackingChanges(.details)
    }

    private func uncheckHabit() {
        didRemove = true
        modelContext.delete(entry)
        modelContext.saveTrackingChanges(.completion)
        dismiss()
    }
}

private struct RatingRow: View {
    let title: String
    @Binding var selection: Int?

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(.primary)

            Spacer()

            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { value in
                    let isSelected = selection == value
                    Button {
                        selection = isSelected ? nil : value
                    } label: {
                        Text("\(value)")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(isSelected ? Color.checkedFill : Color.secondary.opacity(0.10))
                            )
                            .overlay(Circle().strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5))
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title) \(value) out of 5")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 2)
    }
}
