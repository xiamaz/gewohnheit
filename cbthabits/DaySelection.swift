import Foundation

/// A nil override follows today. A manually selected past date survives foregrounding.
struct DaySelection {
    private var today: Date
    private var overrideDate: Date?

    var date: Date { overrideDate ?? today }
    var isToday: Bool { overrideDate == nil }

    init(now: Date = .now) {
        today = Calendar.current.startOfDay(for: now)
    }

    mutating func refresh(now: Date = .now) {
        today = Calendar.current.startOfDay(for: now)
        if let overrideDate, overrideDate >= today {
            self.overrideDate = nil
        }
    }

    mutating func shift(by days: Int, now: Date = .now) {
        refresh(now: now)
        guard let next = Calendar.current.date(byAdding: .day, value: days, to: date) else { return }
        overrideDate = next < today ? next : nil
    }
}
