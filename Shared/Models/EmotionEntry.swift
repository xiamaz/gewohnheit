import Foundation
import SwiftData
import SwiftUI

@Model
final class EmotionEntry {
    var id: UUID = UUID()
    var dayKey: String = ""
    var recordedAt: Date = Date()
    var rating: Int = 3
    var note: String = ""

    init(
        id: UUID = UUID(),
        dayKey: String,
        recordedAt: Date = Date(),
        rating: Int = 3,
        note: String = ""
    ) {
        self.id = id
        self.dayKey = dayKey
        self.recordedAt = recordedAt
        self.rating = min(max(rating, 1), 5)
        self.note = note
    }

    var hasNote: Bool {
        !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var formattedTime: String {
        recordedAt.formatted(date: .omitted, time: .shortened)
    }
}

enum EmotionStyle {
    static func color(for rating: Int) -> Color {
        switch rating {
        case 1: return .red
        case 2: return .orange
        case 3: return .yellow
        case 4: return .teal
        case 5: return .green
        default: return .accentColor
        }
    }

    static func color(for average: Double) -> Color {
        color(for: Int(average.rounded()))
    }
}
