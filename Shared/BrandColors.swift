import SwiftUI

extension Color {
    static var pleasureColor: Color { Color("PleasureColor") }
    static var masteryColor: Color { Color("MasteryColor") }
    static var checkedFill: Color { Color(red: 0.53, green: 0.64, blue: 0.96).opacity(0.35) }
}

/// Lavender through blue-gray to sea glass. Translucent fills let the system
/// surface set the brightness, so labels can use the native foreground color.
struct EmotionStyle {
    let fill: Color
    let ink = Color.primary

    init(_ rating: Int) {
        let tint: Color
        switch rating {
        case 1: tint = Color(red: 0.66, green: 0.53, blue: 0.91)
        case 2: tint = Color(red: 0.72, green: 0.69, blue: 0.95)
        case 3: tint = Color(red: 0.74, green: 0.79, blue: 0.89)
        case 4: tint = Color(red: 0.55, green: 0.80, blue: 0.94)
        default: tint = Color(red: 0.36, green: 0.77, blue: 0.79)
        }
        fill = tint.opacity(0.48)
    }

    init(_ average: Double) {
        self.init(Int(average.rounded()))
    }
}
