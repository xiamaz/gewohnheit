import SwiftData
import SwiftUI
import UIKit

struct HabitEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let habit: Habit?
    let nextSortOrder: Int

    @State private var name: String
    @State private var trackPleasureMastery: Bool
    @State private var trackNote: Bool
    @State private var reminderEnabled: Bool
    @State private var reminderTime: Date
    @State private var notificationsDenied = false

    @FocusState private var isNameFocused: Bool

    init(habit: Habit? = nil, nextSortOrder: Int = 0) {
        self.habit = habit
        self.nextSortOrder = nextSortOrder
        _name = State(initialValue: habit?.name ?? "")
        _trackPleasureMastery = State(initialValue: habit?.trackPleasureMastery ?? true)
        _trackNote = State(initialValue: habit?.trackNote ?? true)
        _reminderEnabled = State(initialValue: habit?.reminderEnabled ?? false)
        _reminderTime = State(
            initialValue: habit?.reminderDate ?? Calendar.current.date(
                bySettingHour: 9,
                minute: 0,
                second: 0,
                of: Date()
            ) ?? Date()
        )
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Habit name", text: $name)
                        .focused($isNameFocused)
                        .submitLabel(.done)
                }

                if !(habit?.isEmotionTracker ?? false) {
                    Section {
                        Toggle("Pleasure & Mastery", isOn: $trackPleasureMastery)
                        Toggle("Notes", isOn: $trackNote)
                    } header: {
                        Text("Check-in")
                    } footer: {
                        Text("When both are off, checking off this habit skips the popup.")
                    }
                }

                Section {
                    Toggle("Daily Reminder", isOn: $reminderEnabled)
                        .onChange(of: reminderEnabled) { _, enabled in
                            guard enabled else {
                                notificationsDenied = false
                                return
                            }
                            Task {
                                let granted = await ReminderManager.shared.requestAuthorizationIfNeeded()
                                notificationsDenied = !granted
                            }
                        }

                    if reminderEnabled {
                        DatePicker(
                            "Time",
                            selection: $reminderTime,
                            displayedComponents: .hourAndMinute
                        )
                    }
                } footer: {
                    if notificationsDenied {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Notifications are disabled in Settings.")
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.footnote)
                        }
                    }
                }

                if let habit {
                    Section {
                        Button(habit.isArchived ? "Restore Habit" : "Archive Habit") {
                            toggleArchive(habit)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    } footer: {
                        Text(habit.isArchived
                             ? "Restoring brings this habit back to Today."
                             : "Archiving hides this habit from Today while preserving past check-ins.")
                    }
                }
            }
            .tint(.accentColor)
            .navigationTitle(habit == nil ? "New Habit" : "Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .fontWeight(.semibold)
                    .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear {
                if habit == nil {
                    isNameFocused = true
                }
            }
        }
    }

    private func save() {
        let components = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let hour = components.hour ?? 9
        let minute = components.minute ?? 0

        if let habit {
            habit.name = trimmedName
            habit.trackPleasureMastery = trackPleasureMastery
            habit.trackNote = trackNote
            habit.reminderEnabled = reminderEnabled
            habit.reminderHour = hour
            habit.reminderMinute = minute
        } else {
            let newHabit = Habit(
                name: trimmedName,
                sortOrder: nextSortOrder,
                trackPleasureMastery: trackPleasureMastery,
                trackNote: trackNote,
                reminderEnabled: reminderEnabled,
                reminderHour: hour,
                reminderMinute: minute
            )
            modelContext.insert(newHabit)
        }

        modelContext.saveTrackingChanges(.configuration(requestPermission: reminderEnabled))
        dismiss()
    }

    private func toggleArchive(_ habit: Habit) {
        habit.isArchived.toggle()
        modelContext.saveTrackingChanges(.configuration(requestPermission: false))
        dismiss()
    }
}
