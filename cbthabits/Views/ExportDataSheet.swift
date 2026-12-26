import SwiftData
import SwiftUI
import UIKit

struct ExportDataSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Query(sort: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)])
    private var habits: [Habit]

    @Query(sort: [SortDescriptor(\HabitEntry.completedAt)])
    private var habitEntries: [HabitEntry]

    @Query(sort: [SortDescriptor(\EmotionEntry.recordedAt)])
    private var emotionEntries: [EmotionEntry]

    @State private var range: ExportRange = .last30Days
    @State private var format: ExportFormat = .json
    @State private var didCopy = false

    var body: some View {
        let payload = DataExporter.generate(
            habits: habits,
            habitEntries: habitEntries,
            emotionEntries: emotionEntries,
            range: range,
            format: format
        )
        NavigationStack {
            Form {
                Section("Options") {
                    Picker("Date Range", selection: $range) {
                        ForEach(ExportRange.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }

                    Picker("Format", selection: $format) {
                        ForEach(ExportFormat.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    LabeledContent("Days with Logs", value: "\(payload.dayCount)")
                    LabeledContent("Habit Check-ins", value: "\(payload.habitCheckInCount)")
                    LabeledContent("Emotion Check-ins", value: "\(payload.emotionCount)")
                } header: {
                    Text("Included Data")
                } footer: {
                    Text("Structured with scales, habit configuration, daily summaries, ratings, and notes for AI analysis.")
                }

                Section {
                    ShareLink(
                        item: ExportTransferFile(
                            text: payload.text,
                            filename: payload.filename,
                            contentType: format.contentType
                        ),
                        preview: SharePreview(payload.filename)
                    ) {
                        Label("Share or Save File", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }

                    Button {
                        UIPasteboard.general.string = payload.text
                        didCopy = true
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            didCopy = false
                        }
                    } label: {
                        Label(
                            didCopy ? "Copied to Clipboard" : "Copy to Clipboard",
                            systemImage: didCopy ? "checkmark" : "doc.on.doc"
                        )
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .navigationTitle("Export Data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
