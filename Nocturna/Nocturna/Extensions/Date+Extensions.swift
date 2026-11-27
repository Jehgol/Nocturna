import Foundation

extension Date {
    /// Format date as time string (e.g., "9:30 PM")
    func timeString() -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }

    /// Format date as full date string (e.g., "January 20, 2025")
    func fullDateString() -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        return formatter.string(from: self)
    }

    /// Format date as short date string (e.g., "Jan 20")
    func shortDateString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }

    /// Format date as day of week string (e.g., "Monday")
    func dayOfWeekString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.string(from: self)
    }

    /// Check if date is today
    var isToday: Bool {
        Calendar.current.isDateInToday(self)
    }

    /// Check if date is tomorrow
    var isTomorrow: Bool {
        Calendar.current.isDateInTomorrow(self)
    }

    /// Get relative time string (e.g., "in 2 hours", "5 minutes ago")
    func relativeTimeString() -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: self, relativeTo: Date())
    }

    /// Get countdown string (e.g., "2h 30m remaining")
    func countdownString(to targetDate: Date) -> String {
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: self, to: targetDate)

        if let hours = components.hour, let minutes = components.minute {
            if hours > 0 {
                return "\(hours)h \(minutes)m remaining"
            } else if minutes > 0 {
                return "\(minutes)m remaining"
            } else if let seconds = components.second, seconds > 0 {
                return "\(seconds)s remaining"
            }
        }

        return "Completed"
    }

    /// Add minutes to date
    func addingMinutes(_ minutes: Int) -> Date {
        Calendar.current.date(byAdding: .minute, value: minutes, to: self) ?? self
    }

    /// Add hours to date
    func addingHours(_ hours: Int) -> Date {
        Calendar.current.date(byAdding: .hour, value: hours, to: self) ?? self
    }

    /// Add days to date
    func addingDays(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: self) ?? self
    }

    /// Get next occurrence of time (for scheduling)
    func nextOccurrence(hour: Int, minute: Int) -> Date? {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: self)
        components.hour = hour
        components.minute = minute
        components.second = 0

        guard let scheduledDate = calendar.date(from: components) else {
            return nil
        }

        // If scheduled time has already passed today, schedule for tomorrow
        if scheduledDate < self {
            return calendar.date(byAdding: .day, value: 1, to: scheduledDate)
        }

        return scheduledDate
    }

    /// Extract hour component
    var hour: Int {
        Calendar.current.component(.hour, from: self)
    }

    /// Extract minute component
    var minute: Int {
        Calendar.current.component(.minute, from: self)
    }

    /// Start of day
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
    }

    /// End of day
    var endOfDay: Date {
        var components = DateComponents()
        components.day = 1
        components.second = -1
        return Calendar.current.date(byAdding: components, to: startOfDay) ?? self
    }

    /// Time interval in readable format
    static func timeIntervalString(seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}
