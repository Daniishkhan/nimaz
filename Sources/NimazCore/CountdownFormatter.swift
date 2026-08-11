import Foundation

public enum CountdownFormatter {
    /// Returns a minute-level countdown rounded up so a future prayer never displays as zero minutes away.
    public static func string(until target: Date, now: Date) -> String {
        string(for: target.timeIntervalSince(now))
    }

    public static func string(for interval: TimeInterval) -> String {
        let roundedMinutes = max(0, Int(ceil(interval / 60)))
        guard roundedMinutes > 0 else { return "Now" }

        let hours = roundedMinutes / 60
        let minutes = roundedMinutes % 60

        if hours == 0 {
            return "\(minutes)m"
        }
        if minutes == 0 {
            return "\(hours)h"
        }
        return "\(hours)h \(minutes)m"
    }
}

public enum IslamabadDateFormatter {
    public static func timeString(for date: Date) -> String {
        formatter(dateFormat: "h:mm a").string(from: date)
    }

    public static func dateString(for date: Date) -> String {
        formatter(dateFormat: "EEEE, d MMMM").string(from: date)
    }

    private static func formatter(dateFormat: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Islamabad.calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Islamabad.timeZone
        formatter.dateFormat = dateFormat
        return formatter
    }
}
