import SwiftData
import SwiftUI

struct HabitConfigView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)])
    private var allHabits: [Habit]

    @State private var showingAddHabit = false
    @State private var editingHabit: Habit?
    @State private var showingExport = false

    private var activeHabits: [Habit] {
        allHabits.filter { !$0.isArchived }
    }

    private var archivedHabits: [Habit] {
        allHabits.filter { $0.isArchived }
    }

    var body: some View {
        NavigationStack {
            List {
                if activeHabits.isEmpty && archivedHabits.isEmpty {
                    ContentUnavailableView {
                        Label("No Habits", systemImage: "checklist")
                    } description: {
                        Text("Add your first habit to start tracking.")
                    } actions: {
                        Button("Add Habit") {
                            showingAddHabit = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(activeHabits) { habit in
                            Button {
                                editingHabit = habit
                            } label: {
                                HabitConfigRow(habit: habit)
                            }
                            .tint(.primary)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    deleteHabit(habit)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }

                                Button {
                                    archiveHabit(habit)
                                } label: {
                                    Label("Archive", systemImage: "archivebox")
                                }
                                .tint(.orange)
                            }
                        }
                        .onMove(perform: moveActiveHabits)
                    } header: {
                        if !activeHabits.isEmpty {
                            Text("Habits")
                        }
                    }

                    if !archivedHabits.isEmpty {
                        Section("Archived") {
                            ForEach(archivedHabits) { habit in
                                Button {
                                    editingHabit = habit
                                } label: {
                                    HabitConfigRow(habit: habit)
                                        .foregroundStyle(.secondary)
                                }
                                .tint(.primary)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        deleteHabit(habit)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }

                                    Button {
                                        restoreHabit(habit)
                                    } label: {
                                        Label("Restore", systemImage: "arrow.uturn.backward")
                                    }
                                    .tint(.accentColor)
                                }
                            }
                        }
                    }
                }

                Section("Data") {
                    Button {
                        showingExport = true
                    } label: {
                        Label("Export Data for AI Analysis", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Configure Habits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !activeHabits.isEmpty {
                        EditButton()
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showingAddHabit = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add Habit")

                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showingAddHabit) {
                HabitEditorView(nextSortOrder: (activeHabits.map(\.sortOrder).max() ?? -1) + 1)
            }
            .sheet(item: $editingHabit) { habit in
                HabitEditorView(habit: habit)
            }
            .sheet(isPresented: $showingExport) {
                ExportDataSheet()
            }
        }
    }

    private func moveActiveHabits(from source: IndexSet, to destination: Int) {
        var reordered = activeHabits
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, habit) in reordered.enumerated() {
            habit.sortOrder = index
        }
        modelContext.saveTrackingChanges(.details)
    }

    private func archiveHabit(_ habit: Habit) {
        habit.isArchived = true
        modelContext.saveTrackingChanges(.configuration(requestPermission: false))
    }

    private func restoreHabit(_ habit: Habit) {
        habit.isArchived = false
        modelContext.saveTrackingChanges(.configuration(requestPermission: false))
    }

    private func deleteHabit(_ habit: Habit) {
        modelContext.delete(habit)
        modelContext.saveTrackingChanges(.configuration(requestPermission: false))
    }
}

private struct HabitConfigRow: View {
    let habit: Habit

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name)
                    .font(.body)

                if let time = habit.formattedReminderTime {
                    Label(time, systemImage: "bell")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}
