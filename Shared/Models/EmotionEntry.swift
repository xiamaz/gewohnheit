import Foundation
import SwiftData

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
