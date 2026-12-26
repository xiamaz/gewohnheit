import Foundation
import SwiftUI
import UniformTypeIdentifiers

enum ExportRange: String, CaseIterable, Identifiable {
    case last30Days = "30 Days"
    case last90Days = "90 Days"
    case allTime = "All Time"

    var id: String { rawValue }

    var startDayKey: String? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        switch self {
        case .last30Days:
            guard let start = calendar.date(byAdding: .day, value: -29, to: today) else { return nil }
            return DayKey.from(start, calendar: calendar)
        case .last90Days:
            guard let start = calendar.date(byAdding: .day, value: -89, to: today) else { return nil }
            return DayKey.from(start, calendar: calendar)
        case .allTime:
            return nil
        }
    }
}

enum ExportFormat: String, CaseIterable, Identifiable {
    case json = "JSON"
    case markdown = "Markdown"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .json: return "json"
        case .markdown: return "md"
        }
    }

    var contentType: UTType {
        switch self {
        case .json: return .json
        case .markdown: return .plainText
        }
    }
}

struct ExportDocument: Codable, Sendable {
    struct Scales: Codable, Sendable {
        let pleasure: String
        let mastery: String
        let emotion: String
    }

    struct HabitConfig: Codable, Sendable {
        let id: String
        let name: String
        let isArchived: Bool
        let isEmotionTracker: Bool
        let trackPleasureMastery: Bool
        let trackNote: Bool
        let reminderTime: String?
        let createdAt: String
    }

    struct HabitCheckInRecord: Codable, Sendable {
        let habitId: String
        let habitName: String
        let completedAt: String
        let pleasure: Int?
        let mastery: Int?
        let note: String?
    }

    struct EmotionRecord: Codable, Sendable {
        let recordedAt: String
        let rating: Int
        let note: String?
    }

    struct DaySummary: Codable, Sendable {
        let completedHabits: Int
        let averagePleasure: Double?
        let averageMastery: Double?
        let emotionCount: Int
        let averageEmotion: Double?
    }

    struct DayLog: Codable, Sendable {
        let date: String
        let weekday: String
        let summary: DaySummary
        let habitCheckIns: [HabitCheckInRecord]
        let emotions: [EmotionRecord]
    }

    let exportedAt: String
    let range: String
    let scales: Scales
    let habits: [HabitConfig]
    let days: [DayLog]
}

struct ExportPayload: Sendable {
    let text: String
    let filename: String
    let format: ExportFormat
    let habitCheckInCount: Int
    let emotionCount: Int
    let dayCount: Int
}

struct ExportTransferFile: Transferable {
    let text: String
    let filename: String
    let contentType: UTType

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .plainText) { item in
            Data(item.text.utf8)
        }
        .suggestedFileName { $0.filename }
    }
}

enum DataExporter {
    @MainActor
    static func generate(
        habits: [Habit],
        habitEntries: [HabitEntry],
        emotionEntries: [EmotionEntry],
        range: ExportRange,
        format: ExportFormat
    ) -> ExportPayload {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        let startKey = range.startDayKey
        let filteredHabitEntries = habitEntries.filter { entry in
            guard let startKey else { return true }
            return entry.dayKey >= startKey
        }
        let filteredEmotionEntries = emotionEntries.filter { entry in
            guard let startKey else { return true }
            return entry.dayKey >= startKey
        }

        let habitConfigs: [ExportDocument.HabitConfig] = habits.map { habit in
            let reminder: String? = habit.reminderEnabled
                ? String(format: "%02d:%02d", habit.reminderHour, habit.reminderMinute)
                : nil
            return ExportDocument.HabitConfig(
                id: habit.id.uuidString,
                name: habit.name,
                isArchived: habit.isArchived,
                isEmotionTracker: habit.isEmotionTracker,
                trackPleasureMastery: habit.trackPleasureMastery,
                trackNote: habit.trackNote,
                reminderTime: reminder,
                createdAt: iso.string(from: habit.createdAt)
            )
        }

        let habitEntriesByDay = Dictionary(grouping: filteredHabitEntries, by: \.dayKey)
        let emotionEntriesByDay = Dictionary(grouping: filteredEmotionEntries, by: \.dayKey)
        let allDayKeys = Set(habitEntriesByDay.keys).union(emotionEntriesByDay.keys).sorted()

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "en_US_POSIX")
        weekdayFormatter.dateFormat = "EEEE"

        let days: [ExportDocument.DayLog] = allDayKeys.map { dayKey in
            let dayHabits = (habitEntriesByDay[dayKey] ?? [])
                .sorted { $0.completedAt < $1.completedAt }
            let dayEmotions = (emotionEntriesByDay[dayKey] ?? [])
                .sorted { $0.recordedAt < $1.recordedAt }

            let habitRecords: [ExportDocument.HabitCheckInRecord] = dayHabits.map { entry in
                let trimmedNote = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
                return ExportDocument.HabitCheckInRecord(
                    habitId: entry.habit?.id.uuidString ?? "",
                    habitName: entry.habit?.name ?? "Deleted Habit",
                    completedAt: iso.string(from: entry.completedAt),
                    pleasure: entry.pleasure,
                    mastery: entry.mastery,
                    note: trimmedNote.isEmpty ? nil : trimmedNote
                )
            }

            let emotionRecords: [ExportDocument.EmotionRecord] = dayEmotions.map { entry in
                let trimmedNote = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
                return ExportDocument.EmotionRecord(
                    recordedAt: iso.string(from: entry.recordedAt),
                    rating: entry.rating,
                    note: trimmedNote.isEmpty ? nil : trimmedNote
                )
            }

            let pleasures = dayHabits.compactMap(\.pleasure)
            let masteries = dayHabits.compactMap(\.mastery)
            let emotionRatings = dayEmotions.map(\.rating)

            let summary = ExportDocument.DaySummary(
                completedHabits: habitRecords.count,
                averagePleasure: roundedAverage(pleasures),
                averageMastery: roundedAverage(masteries),
                emotionCount: emotionRecords.count,
                averageEmotion: roundedAverage(emotionRatings)
            )

            let weekday = DayKey.date(from: dayKey).map { weekdayFormatter.string(from: $0) } ?? ""

            return ExportDocument.DayLog(
                date: dayKey,
                weekday: weekday,
                summary: summary,
                habitCheckIns: habitRecords,
                emotions: emotionRecords
            )
        }

        let document = ExportDocument(
            exportedAt: iso.string(from: Date()),
            range: range.rawValue,
            scales: ExportDocument.Scales(
                pleasure: "1-5 (1 = low, 5 = high)",
                mastery: "1-5 (1 = low, 5 = high)",
                emotion: "1-5 (1 = low, 5 = high)"
            ),
            habits: habitConfigs,
            days: days
        )

        let text: String
        switch format {
        case .json:
            text = encodeJSON(document)
        case .markdown:
            text = renderMarkdown(document)
        }

        let filename = "gewohnheit-export-\(DayKey.today).\(format.fileExtension)"
        return ExportPayload(
            text: text,
            filename: filename,
            format: format,
            habitCheckInCount: filteredHabitEntries.count,
            emotionCount: filteredEmotionEntries.count,
            dayCount: days.count
        )
    }

    private static func roundedAverage(_ values: [Int]) -> Double? {
        guard !values.isEmpty else { return nil }
        let avg = Double(values.reduce(0, +)) / Double(values.count)
        return (avg * 100).rounded() / 100
    }

    private static func encodeJSON(_ document: ExportDocument) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(document),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }

    private static func renderMarkdown(_ document: ExportDocument) -> String {
        var lines: [String] = []
        lines.append("# Gewohnheit - Mindful Habits Export")
        lines.append("- Exported: \(document.exportedAt)")
        lines.append("- Range: \(document.range)")
        lines.append("- Scales: Pleasure 1–5, Mastery 1–5, Emotion 1–5")
        lines.append("")

        if !document.habits.isEmpty {
            lines.append("## Configured Habits")
            for habit in document.habits {
                var meta: [String] = []
                if habit.isEmotionTracker { meta.append("emotion tracker") }
                if habit.isArchived { meta.append("archived") }
                if let time = habit.reminderTime { meta.append("reminder \(time)") }
                let suffix = meta.isEmpty ? "" : " (\(meta.joined(separator: ", ")))"
                lines.append("- \(habit.name)\(suffix)")
            }
            lines.append("")
        }

        lines.append("## Daily Logs")
        if document.days.isEmpty {
            lines.append("_No logged entries in this date range._")
        } else {
            for day in document.days {
                let heading = day.weekday.isEmpty ? day.date : "\(day.date) (\(day.weekday))"
                lines.append("### \(heading)")

                if !day.habitCheckIns.isEmpty {
                    lines.append("**Habits**")
                    for item in day.habitCheckIns {
                        var parts: [String] = []
                        if let p = item.pleasure { parts.append("P:\(p)/5") }
                        if let m = item.mastery { parts.append("M:\(m)/5") }
                        let metrics = parts.isEmpty ? "" : " [\(parts.joined(separator: ", "))]"
                        let note = item.note.map { " — \($0)" } ?? ""
                        lines.append("- \(item.habitName)\(metrics)\(note)")
                    }
                }

                if !day.emotions.isEmpty {
                    lines.append("**Emotions**")
                    for item in day.emotions {
                        let note = item.note.map { " — \($0)" } ?? ""
                        lines.append("- \(item.rating)/5 (\(item.recordedAt))\(note)")
                    }
                }

                lines.append("")
            }
        }

        return lines.joined(separator: "\n")
    }
}
