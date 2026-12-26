import SwiftUI

struct MonthGrid<DayCell: View>: View {
    let month: Date
    let dayCell: (Int) -> DayCell

    var body: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        let offset = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: month)?.count ?? 0
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { index in
                    Text(symbols[(calendar.firstWeekday - 1 + index) % 7])
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: columns, spacing: 8) {
                // Nonpositive days are padding, so every grid cell has a distinct ID.
                ForEach((1 - offset)..<(count + 1), id: \.self) { day in
                    if day > 0 {
                        dayCell(day)
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
        }
    }
}
