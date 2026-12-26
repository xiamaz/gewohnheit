import SwiftUI

extension Color {
    static var pleasureColor: Color { Color("PleasureColor") }
    static var masteryColor: Color { Color("MasteryColor") }
    static var checkedFill: Color { EmotionStyle(5).fill }
}

/// Blush, dusty rose, oat, mint and sage. Translucent fills let the system
/// surface set the brightness, so labels can use the native foreground color.
struct EmotionStyle {
    let fill: Color
    let ink = Color.primary

    init(_ rating: Int) {
        let tint: Color
        switch rating {
        case 1: tint = Color(red: 0.85, green: 0.55, blue: 0.62)
        case 2: tint = Color(red: 0.91, green: 0.69, blue: 0.67)
        case 3: tint = Color(red: 0.86, green: 0.79, blue: 0.67)
        case 4: tint = Color(red: 0.69, green: 0.82, blue: 0.75)
        default: tint = Color(red: 0.45, green: 0.69, blue: 0.61)
        }
        fill = tint.opacity(0.48)
    }

    init(_ average: Double) {
        self.init(Int(average.rounded()))
    }
}
