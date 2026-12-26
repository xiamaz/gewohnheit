import Charts
import SwiftData
import SwiftUI

struct EmotionStatsView: View {
    @Query(sort: [SortDescriptor(\EmotionEntry.recordedAt, order: .reverse)])
    private var allEntries: [EmotionEntry]

    @State private var displayedMonth: Date = EmotionStatsView.startOfMonth(for: Date())
    @State private var selectedDay: Int?
    @State private var editingTarget: EmotionEditTarget?

    private let calendar = Calendar.current

    private static func startOfMonth(for date: Date, calendar: Calendar = .current) -> Date {
        let components = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: components) ?? date
    }

    private var isCurrentMonth: Bool {
        calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month)
    }

    private var monthTitle: String {
        displayedMonth.formatted(.dateTime.month(.wide).year())
    }

    private var daysInMonth: Int {
        calendar.range(of: .day, in: .month, for: displayedMonth)?.count ?? 30
    }

    private var leadingEmptySlots: Int {
        let weekday = calendar.component(.weekday, from: displayedMonth)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...]) + Array(symbols[..<first])
    }

    private var monthEntries: [EmotionEntry] {
        allEntries
            .filter { entry in
                guard let date = DayKey.date(from: entry.dayKey, calendar: calendar) else { return false }
                return calendar.isDate(date, equalTo: displayedMonth, toGranularity: .month)
            }
            .sorted { lhs, rhs in
                if lhs.dayKey != rhs.dayKey {
                    return lhs.dayKey > rhs.dayKey
                }
                return lhs.recordedAt > rhs.recordedAt
            }
    }

    private var entriesByDay: [Int: [EmotionEntry]] {
        var map: [Int: [EmotionEntry]] = [:]
        for entry in monthEntries {
            guard let date = DayKey.date(from: entry.dayKey, calendar: calendar) else { continue }
            let day = calendar.component(.day, from: date)
            map[day, default: []].append(entry)
        }
        return map
    }

    private var dailyPoints: [EmotionDayPoint] {
        entriesByDay
            .compactMap { day, entries in
                guard !entries.isEmpty else { return nil }
                let avg = Double(entries.reduce(0) { $0 + $1.rating }) / Double(entries.count)
                return EmotionDayPoint(day: day, average: avg, count: entries.count)
            }
            .sorted { $0.day < $1.day }
    }

    private var monthlyAverage: Double? {
        guard !monthEntries.isEmpty else { return nil }
        let sum = monthEntries.reduce(0) { $0 + $1.rating }
        return Double(sum) / Double(monthEntries.count)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                monthHeader
                summaryRow
                monthCalendarCard
                emotionChartCard

                if !monthEntries.isEmpty {
                    entriesCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Emotions")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $editingTarget) { target in
            EmotionCheckInSheet(entry: target.entry, date: target.date)
        }
    }

    // MARK: - Month Header

    private var monthHeader: some View {
        HStack {
            Button {
                shiftMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
            }
            .accessibilityLabel("Previous Month")

            Spacer()

            Text(monthTitle)
                .font(.headline)

            Spacer()

            Button {
                shiftMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
            }
            .disabled(isCurrentMonth)
            .opacity(isCurrentMonth ? 0.35 : 1)
            .accessibilityLabel("Next Month")
        }
    }

    // MARK: - Summary Tiles

    private var summaryRow: some View {
        HStack(spacing: 10) {
            EmotionSummaryTile(
                title: "Check-ins",
                value: "\(monthEntries.count)",
                subtitle: "this month",
                tint: .primary
            )
            EmotionSummaryTile(
                title: "Days",
                value: "\(entriesByDay.count)",
                subtitle: "of \(daysInMonth) days",
                tint: .accentColor
            )
            EmotionSummaryTile(
                title: "Average",
                value: monthlyAverage.map { String(format: "%.1f", $0) } ?? "—",
                subtitle: "scale 1–5",
                tint: monthlyAverage.map { EmotionStyle.color(for: $0) } ?? .secondary
            )
        }
    }

    // MARK: - Month Calendar Overview

    private var monthCalendarCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Month Overview")
                    .font(.headline)
                Spacer()
                HStack(spacing: 6) {
                    Text("1")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    ForEach(1...5, id: \.self) { level in
                        Circle()
                            .fill(EmotionStyle.color(for: level))
                            .frame(width: 8, height: 8)
                    }
                    Text("5")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }

                ForEach(0..<leadingEmptySlots, id: \.self) { _ in
                    Color.clear
                        .frame(height: 36)
                }

                ForEach(1...daysInMonth, id: \.self) { day in
                    dayCell(for: day)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    @ViewBuilder
    private func dayCell(for day: Int) -> some View {
        let dayEntries = entriesByDay[day] ?? []
        let date = dateForDay(day)
        let isToday = date.map { calendar.isDateInToday($0) } ?? false
        let isFuture = date.map { $0 > calendar.startOfDay(for: Date()) } ?? false
        let average: Double? = dayEntries.isEmpty
            ? nil
            : Double(dayEntries.reduce(0) { $0 + $1.rating }) / Double(dayEntries.count)

        Text("\(day)")
            .font(.subheadline.weight(average != nil || isToday ? .semibold : .regular).monospacedDigit())
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                Circle()
                    .fill(dayBackground(average: average, isFuture: isFuture))
            )
            .overlay(
                Circle()
                    .strokeBorder(isToday && average == nil ? Color.accentColor : Color.clear, lineWidth: 1.5)
            )
            .foregroundStyle(dayForeground(average: average, isFuture: isFuture))
    }

    private func dayBackground(average: Double?, isFuture: Bool) -> Color {
        if let average {
            return EmotionStyle.color(for: average)
        }
        if isFuture {
            return .clear
        }
        return Color.secondary.opacity(0.12)
    }

    private func dayForeground(average: Double?, isFuture: Bool) -> Color {
        if average != nil {
            return .white
        }
        if isFuture {
            return Color(.tertiaryLabel)
        }
        return .primary
    }

    // MARK: - Apple Health Style Trend Chart

    private var emotionChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Emotion Trend")
                    .font(.headline)
                if let selectedDay, let point = dailyPoints.first(where: { $0.day == selectedDay }) {
                    let dateLabel = dateForDay(selectedDay)?.formatted(.dateTime.month(.abbreviated).day()) ?? "Day \(selectedDay)"
                    let countLabel = point.count == 1 ? "1 check-in" : "\(point.count) check-ins"
                    Text("\(dateLabel) · Avg \(String(format: "%.1f", point.average)) (\(countLabel))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Daily average (1–5)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if dailyPoints.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                    Text("No emotion check-ins this month")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 190)
            } else {
                Chart {
                    if let selectedDay {
                        RuleMark(x: .value("Day", selectedDay))
                            .foregroundStyle(Color.secondary.opacity(0.3))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }

                    ForEach(dailyPoints) { point in
                        AreaMark(
                            x: .value("Day", point.day),
                            yStart: .value("Baseline", 1),
                            yEnd: .value("Emotion", point.average)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.accentColor.opacity(0.26), Color.accentColor.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("Day", point.day),
                            y: .value("Emotion", point.average)
                        )
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .foregroundStyle(Color.accentColor)

                        PointMark(
                            x: .value("Day", point.day),
                            y: .value("Emotion", point.average)
                        )
                        .symbolSize(selectedDay == point.day ? 74 : 42)
                        .foregroundStyle(EmotionStyle.color(for: point.average))
                    }
                }
                .chartXScale(domain: 1...daysInMonth)
                .chartYScale(domain: 0.75...5.25)
                .chartXSelection(value: $selectedDay)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: [1, 2, 3, 4, 5]) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                            .foregroundStyle(Color.secondary.opacity(0.25))
                        AxisValueLabel()
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: xAxisTickDays) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.secondary.opacity(0.12))
                        AxisValueLabel {
                            if let day = value.as(Int.self) {
                                Text("\(day)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .frame(height: 190)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Month Entries

    private var entriesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Check-ins")
                .font(.headline)

            ForEach(monthEntries) { entry in
                let entryDate = DayKey.date(from: entry.dayKey, calendar: calendar) ?? entry.recordedAt
                Button {
                    editingTarget = EmotionEditTarget(entry: entry, date: entryDate)
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(entry.rating)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(EmotionStyle.color(for: entry.rating)))

                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(entryDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text("·")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                Text(entry.formattedTime)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }

                            if entry.hasNote {
                                Text(entry.note)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                            } else {
                                Text("No note")
                                    .font(.subheadline)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if entry.id != monthEntries.last?.id {
                    Divider()
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Helpers

    private var xAxisTickDays: [Int] {
        [1, 8, 15, 22, daysInMonth].filter { $0 <= daysInMonth }
    }

    private func dateForDay(_ day: Int) -> Date? {
        var components = calendar.dateComponents([.year, .month], from: displayedMonth)
        components.day = day
        return calendar.date(from: components)
    }

    private func shiftMonth(by months: Int) {
        guard let next = calendar.date(byAdding: .month, value: months, to: displayedMonth) else {
            return
        }
        let currentMonthStart = Self.startOfMonth(for: Date(), calendar: calendar)
        if next <= currentMonthStart {
            withAnimation(.snappy) {
                selectedDay = nil
                displayedMonth = next
            }
        }
    }
}

private struct EmotionDayPoint: Identifiable {
    let day: Int
    let average: Double
    let count: Int
    var id: Int { day }
}

private struct EmotionEditTarget: Identifiable {
    let entry: EmotionEntry
    let date: Date
    var id: UUID { entry.id }
}

private struct EmotionSummaryTile: View {
    let title: String
    let value: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}
