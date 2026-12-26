import Charts
import SwiftData
import SwiftUI

struct HabitStatsView: View {
    let habit: Habit

    @State private var displayedMonth: Date = HabitStatsView.startOfMonth(for: Date())
    @State private var chartMode: ChartMode = .both
    @State private var selectedDay: Int?
    @State private var editingTarget: StatsCheckInTarget?

    private let calendar = Calendar.current

    enum ChartMode: String, CaseIterable, Identifiable {
        case both = "Both"
        case pleasure = "Pleasure"
        case mastery = "Mastery"

        var id: String { rawValue }
    }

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

    private var entriesByDay: [Int: HabitEntry] {
        var map: [Int: HabitEntry] = [:]
        for entry in habit.entries ?? [] {
            guard let date = DayKey.date(from: entry.dayKey, calendar: calendar),
                  calendar.isDate(date, equalTo: displayedMonth, toGranularity: .month) else {
                continue
            }
            let day = calendar.component(.day, from: date)
            map[day] = entry
        }
        return map
    }

    private var monthEntriesSorted: [(day: Int, date: Date, entry: HabitEntry)] {
        entriesByDay
            .compactMap { day, entry in
                guard let date = dateForDay(day) else { return nil }
                return (day, date, entry)
            }
            .sorted { $0.day < $1.day }
    }

    private var pleasurePoints: [RatingPoint] {
        monthEntriesSorted.compactMap { item in
            guard let value = item.entry.pleasure else { return nil }
            return RatingPoint(day: item.day, date: item.date, value: value, series: "Pleasure")
        }
    }

    private var masteryPoints: [RatingPoint] {
        monthEntriesSorted.compactMap { item in
            guard let value = item.entry.mastery else { return nil }
            return RatingPoint(day: item.day, date: item.date, value: value, series: "Mastery")
        }
    }

    private var averagePleasure: Double? {
        guard !pleasurePoints.isEmpty else { return nil }
        let sum = pleasurePoints.reduce(0) { $0 + $1.value }
        return Double(sum) / Double(pleasurePoints.count)
    }

    private var averageMastery: Double? {
        guard !masteryPoints.isEmpty else { return nil }
        let sum = masteryPoints.reduce(0) { $0 + $1.value }
        return Double(sum) / Double(masteryPoints.count)
    }

    private var notesEntries: [(day: Int, date: Date, entry: HabitEntry)] {
        monthEntriesSorted
            .filter { $0.entry.hasNote }
            .reversed()
    }

    private var showRatingsStats: Bool {
        habit.trackPleasureMastery || !pleasurePoints.isEmpty || !masteryPoints.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                monthHeader
                summaryRow
                monthCalendarCard
                if showRatingsStats {
                    ratingsChartCard
                }

                if !notesEntries.isEmpty {
                    notesCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $editingTarget) { target in
            CheckInSheet(habit: habit, entry: target.entry, date: target.date)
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
            SummaryTile(
                title: "Checked",
                value: "\(entriesByDay.count)",
                subtitle: "of \(daysInMonth) days",
                tint: .accentColor
            )
            if showRatingsStats {
                SummaryTile(
                    title: "Pleasure",
                    value: averagePleasure.map { String(format: "%.1f", $0) } ?? "—",
                    subtitle: "avg (1–5)",
                    tint: .pleasureColor
                )
                SummaryTile(
                    title: "Mastery",
                    value: averageMastery.map { String(format: "%.1f", $0) } ?? "—",
                    subtitle: "avg (1–5)",
                    tint: .masteryColor
                )
            }
        }
    }

    // MARK: - Month Calendar Overview

    private var monthCalendarCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Month Overview")
                    .font(.headline)
                Spacer()
                HStack(spacing: 12) {
                    LegendDot(color: .accentColor, label: "Checked")
                    LegendDot(color: Color.secondary.opacity(0.22), label: "Missed")
                }
            }

            MonthGrid(month: displayedMonth, dayCell: dayCell(for:))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    @ViewBuilder
    private func dayCell(for day: Int) -> some View {
        let entry = entriesByDay[day]
        let date = dateForDay(day)
        let isToday = date.map { calendar.isDateInToday($0) } ?? false
        let isFuture = date.map { $0 > calendar.startOfDay(for: Date()) } ?? false
        let isChecked = entry != nil

        Button {
            if let entry, let date {
                editingTarget = StatsCheckInTarget(entry: entry, date: date)
            }
        } label: {
            Text("\(day)")
                .font(.subheadline.weight(isChecked || isToday ? .semibold : .regular).monospacedDigit())
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(
                    Circle()
                        .fill(dayBackground(isChecked: isChecked, isFuture: isFuture))
                )
                .overlay(
                    Circle()
                        .strokeBorder(isToday && !isChecked ? Color.accentColor : Color.clear, lineWidth: 1.5)
                )
                .foregroundStyle(dayForeground(isChecked: isChecked, isFuture: isFuture))
        }
        .buttonStyle(.plain)
        .disabled(!isChecked)
        .accessibilityLabel(dayAccessibilityLabel(day: day, isChecked: isChecked, entry: entry))
    }

    private func dayBackground(isChecked: Bool, isFuture: Bool) -> Color {
        if isChecked {
            return .accentColor
        }
        if isFuture {
            return .clear
        }
        return Color.secondary.opacity(0.12)
    }

    private func dayForeground(isChecked: Bool, isFuture: Bool) -> Color {
        if isChecked {
            return Color(.systemBackground)
        }
        if isFuture {
            return Color(.tertiaryLabel)
        }
        return .primary
    }

    private func dayAccessibilityLabel(day: Int, isChecked: Bool, entry: HabitEntry?) -> String {
        var label = "Day \(day), \(isChecked ? "checked" : "not checked")"
        if let p = entry?.pleasure { label += ", pleasure \(p)" }
        if let m = entry?.mastery { label += ", mastery \(m)" }
        return label
    }

    // MARK: - Apple Health Style Pleasure & Mastery Chart

    private var ratingsChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pleasure & Mastery")
                        .font(.headline)
                    if let selectedDay, let entry = entriesByDay[selectedDay], entry.hasRatings {
                        Text(selectedDaySummary(day: selectedDay, entry: entry))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Daily 1–5 ratings")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }

            Picker("Metric", selection: $chartMode) {
                ForEach(ChartMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            let visiblePleasure = (chartMode == .both || chartMode == .pleasure) ? pleasurePoints : []
            let visibleMastery = (chartMode == .both || chartMode == .mastery) ? masteryPoints : []

            if visiblePleasure.isEmpty && visibleMastery.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                    Text("No ratings logged this month")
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

                    if chartMode == .pleasure {
                        ForEach(visiblePleasure) { point in
                            AreaMark(
                                x: .value("Day", point.day),
                                yStart: .value("Baseline", 1),
                                yEnd: .value("Pleasure", point.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.pleasureColor.opacity(0.28), Color.pleasureColor.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }
                    }

                    if chartMode == .mastery {
                        ForEach(visibleMastery) { point in
                            AreaMark(
                                x: .value("Day", point.day),
                                yStart: .value("Baseline", 1),
                                yEnd: .value("Mastery", point.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.masteryColor.opacity(0.28), Color.masteryColor.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }
                    }

                    ForEach(visiblePleasure) { point in
                        LineMark(
                            x: .value("Day", point.day),
                            y: .value("Rating", point.value),
                            series: .value("Metric", "Pleasure")
                        )
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .foregroundStyle(Color.pleasureColor)

                        PointMark(
                            x: .value("Day", point.day),
                            y: .value("Rating", point.value)
                        )
                        .symbolSize(selectedDay == point.day ? 70 : 38)
                        .symbol(.diamond)
                        .foregroundStyle(Color.pleasureColor)
                    }

                    ForEach(visibleMastery) { point in
                        LineMark(
                            x: .value("Day", point.day),
                            y: .value("Rating", point.value),
                            series: .value("Metric", "Mastery")
                        )
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .foregroundStyle(Color.masteryColor)

                        PointMark(
                            x: .value("Day", point.day),
                            y: .value("Rating", point.value)
                        )
                        .symbolSize(selectedDay == point.day ? 70 : 38)
                        .foregroundStyle(Color.masteryColor)
                    }
                }
                .chartXScale(domain: 1...daysInMonth)
                .chartYScale(domain: 0.75...5.25)
                .chartXSelection(value: $selectedDay)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: [1, 2, 3, 4, 5]) { value in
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

                if chartMode == .both {
                    HStack(spacing: 16) {
                        LegendDot(color: .pleasureColor, label: "Pleasure", symbol: "diamond.fill")
                        LegendDot(color: .masteryColor, label: "Mastery")
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var xAxisTickDays: [Int] {
        [1, 8, 15, 22, daysInMonth].filter { $0 <= daysInMonth }
    }

    private func selectedDaySummary(day: Int, entry: HabitEntry) -> String {
        let dateLabel = dateForDay(day)?.formatted(.dateTime.month(.abbreviated).day()) ?? "Day \(day)"
        var parts: [String] = []
        if let p = entry.pleasure { parts.append("Pleasure \(p)") }
        if let m = entry.mastery { parts.append("Mastery \(m)") }
        return "\(dateLabel) · " + parts.joined(separator: " · ")
    }

    // MARK: - Month Notes

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Notes")
                .font(.headline)

            ForEach(notesEntries, id: \.entry.id) { item in
                Button {
                    editingTarget = StatsCheckInTarget(entry: item.entry, date: item.date)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(item.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            Spacer()

                            HStack(spacing: 6) {
                                if let p = item.entry.pleasure {
                                    Text("P \(p)")
                                        .foregroundStyle(Color.pleasureColor)
                                }
                                if let m = item.entry.mastery {
                                    Text("M \(m)")
                                        .foregroundStyle(Color.masteryColor)
                                }
                            }
                            .font(.caption.weight(.semibold).monospacedDigit())
                        }

                        Text(item.entry.note)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)

                if item.entry.id != notesEntries.last?.entry.id {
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

private struct RatingPoint: Identifiable {
    let day: Int
    let date: Date
    let value: Int
    let series: String

    var id: String { "\(series)-\(day)" }
}

private struct StatsCheckInTarget: Identifiable {
    let entry: HabitEntry
    let date: Date
    var id: UUID { entry.id }
}

private struct SummaryTile: View {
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

private struct LegendDot: View {
    let color: Color
    let label: String
    var symbol = "circle.fill"

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .resizable()
                .foregroundStyle(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
