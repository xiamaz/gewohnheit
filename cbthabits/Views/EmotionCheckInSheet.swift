import SwiftData
import SwiftUI

struct EmotionCheckInSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let entry: EmotionEntry?
    // A draft belongs to the day selected when the sheet opened.
    @State private var date: Date

    @State private var rating: Int
    @State private var note: String
    @State private var didDelete = false

    @FocusState private var isNoteFocused: Bool

    init(entry: EmotionEntry? = nil, date: Date) {
        self.entry = entry
        _date = State(initialValue: date)
        _rating = State(initialValue: entry?.rating ?? 3)
        _note = State(initialValue: entry?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Emotion")
                            .foregroundStyle(.primary)

                        Spacer()

                        HStack(spacing: 8) {
                            ForEach(1...5, id: \.self) { value in
                                let isSelected = rating == value
                                Button {
                                    rating = value
                                } label: {
                                    Text("\(value)")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(width: 34, height: 34)
                                        .background(
                                            Circle()
                                                .fill(isSelected ? EmotionStyle(value).fill : Color.secondary.opacity(0.14))
                                        )
                                        .overlay(Circle().strokeBorder(isSelected ? Color.primary.opacity(0.55) : .clear, lineWidth: 1.5))
                                        .foregroundStyle(.primary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Emotion \(value) out of 5")
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("Rate from 1 (low) to 5 (high).")
                }

                Section("Note") {
                    TextField(
                        "What are you feeling or noticing?",
                        text: $note,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .focused($isNoteFocused)
                }

                if entry != nil {
                    Section {
                        Button(role: .destructive) {
                            deleteEntry()
                        } label: {
                            Text("Delete Check-in")
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            .navigationTitle(entry == nil ? "Log Emotion" : "Edit Emotion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if entry == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            saveNewEntry()
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
            .onDisappear {
                if entry != nil && !didDelete {
                    saveExistingEntry()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func saveNewEntry() {
        // Keep the actual wall-clock timestamp so entries logged after midnight
        // for a selected day still sort chronologically after earlier entries.
        let newEntry = EmotionEntry(
            dayKey: DayKey.from(date),
            recordedAt: Date(),
            rating: rating,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        modelContext.insert(newEntry)
        modelContext.saveTrackingChanges(.completion)
    }

    private func saveExistingEntry() {
        guard let entry else { return }
        entry.rating = rating
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        modelContext.saveTrackingChanges(.details)
    }

    private func deleteEntry() {
        guard let entry else { return }
        didDelete = true
        modelContext.delete(entry)
        modelContext.saveTrackingChanges(.completion)
        dismiss()
    }
}
