import Foundation

enum AppConstants {
    static let appGroupID = "group.com.max.cbthabits"
    static let cloudKitContainerID = "iCloud.com.max.cbthabits"
    static let urlScheme = "cbthabits"

    static let todayURL = URL(string: "\(urlScheme)://today")!
    static let emotionURL = URL(string: "\(urlScheme)://emotion")!

    static func checkInURL(for habitID: UUID) -> URL {
        URL(string: "\(urlScheme)://checkin/\(habitID.uuidString)")!
    }

    static func parseCheckInHabitID(from url: URL) -> UUID? {
        guard url.scheme == urlScheme,
              url.host == "checkin",
              let idString = url.pathComponents.dropFirst().first else {
            return nil
        }
        return UUID(uuidString: idString)
    }

    static func isEmotionURL(_ url: URL) -> Bool {
        url.scheme == urlScheme && url.host == "emotion"
    }
}
