import Foundation
import CoreData

@objc(FocusSession)
public class FocusSession: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<FocusSession> {
        return NSFetchRequest<FocusSession>(entityName: "FocusSession")
    }

    @NSManaged public var id: UUID
    @NSManaged public var startTime: Date
    @NSManaged public var endTime: Date?
    @NSManaged public var duration: Int64 // in seconds
    @NSManaged public var blockedApps: String // comma-separated bundle IDs
    @NSManaged public var wasCompleted: Bool
    @NSManaged public var overrideCount: Int16

    // Computed property for blocked apps array
    var blockedAppsArray: [String] {
        blockedApps.components(separatedBy: ",").filter { !$0.isEmpty }
    }

    // Set blocked apps
    func setBlockedApps(_ apps: [String]) {
        self.blockedApps = apps.joined(separator: ",")
    }

    // Computed property for actual duration (if session ended early)
    var actualDuration: TimeInterval {
        if let endTime = endTime {
            return endTime.timeIntervalSince(startTime)
        }
        return TimeInterval(duration)
    }

    // Check if session is currently active
    var isActive: Bool {
        guard let endTime = endTime else {
            // No end time set, check if we've passed the scheduled end
            let scheduledEnd = startTime.addingTimeInterval(TimeInterval(duration))
            return Date() < scheduledEnd
        }
        return Date() < endTime
    }

    // Time remaining in session
    var timeRemaining: TimeInterval {
        let endTime = self.endTime ?? startTime.addingTimeInterval(TimeInterval(duration))
        let remaining = endTime.timeIntervalSince(Date())
        return max(0, remaining)
    }

    // Progress (0.0 to 1.0)
    var progress: Double {
        let totalDuration = TimeInterval(duration)
        let elapsed = Date().timeIntervalSince(startTime)
        return min(1.0, elapsed / totalDuration)
    }
}

extension FocusSession : Identifiable {}

// MARK: - Convenience Initializer
extension FocusSession {
    convenience init(
        context: NSManagedObjectContext,
        duration: Int,
        blockedApps: [String]
    ) {
        self.init(context: context)
        self.id = UUID()
        self.startTime = Date()
        self.duration = Int64(duration)
        self.setBlockedApps(blockedApps)
        self.wasCompleted = false
        self.overrideCount = 0
    }
}

// MARK: - Business Logic
extension FocusSession {
    /// Complete the session successfully
    func complete() {
        self.wasCompleted = true
        self.endTime = Date()
    }

    /// End the session early (override)
    func endEarly() {
        self.wasCompleted = false
        self.endTime = Date()
    }

    /// Increment override count
    func recordOverride() {
        self.overrideCount += 1
    }

    /// Extend the session duration
    func extend(by seconds: Int) {
        self.duration += Int64(seconds)
    }

    /// Check if an app is blocked in this session
    func isAppBlocked(_ bundleId: String) -> Bool {
        return blockedAppsArray.contains(bundleId)
    }

    /// Get display string for time remaining
    func timeRemainingString() -> String {
        let remaining = Int(timeRemaining)
        let hours = remaining / 3600
        let minutes = (remaining % 3600) / 60
        let seconds = remaining % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }

    /// Get completion percentage
    func completionPercentage() -> Int {
        return Int(progress * 100)
    }
}

// MARK: - Fetch Requests
extension FocusSession {
    /// Fetch all focus sessions
    static func fetchAll() -> NSFetchRequest<FocusSession> {
        let request: NSFetchRequest<FocusSession> = FocusSession.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \FocusSession.startTime, ascending: false)]
        return request
    }

    /// Fetch active focus session
    static func fetchActive() -> NSFetchRequest<FocusSession> {
        let request: NSFetchRequest<FocusSession> = FocusSession.fetchRequest()
        let now = Date()
        // Find sessions where end time is in the future or not set
        request.predicate = NSPredicate(format: "endTime == nil OR endTime > %@", now as NSDate)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \FocusSession.startTime, ascending: false)]
        request.fetchLimit = 1
        return request
    }

    /// Fetch completed sessions
    static func fetchCompleted() -> NSFetchRequest<FocusSession> {
        let request: NSFetchRequest<FocusSession> = FocusSession.fetchRequest()
        request.predicate = NSPredicate(format: "wasCompleted == YES")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \FocusSession.startTime, ascending: false)]
        return request
    }

    /// Fetch sessions for today
    static func fetchToday() -> NSFetchRequest<FocusSession> {
        let request: NSFetchRequest<FocusSession> = FocusSession.fetchRequest()
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        request.predicate = NSPredicate(format: "startTime >= %@ AND startTime < %@",
                                       startOfDay as NSDate, endOfDay as NSDate)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \FocusSession.startTime, ascending: false)]
        return request
    }

    /// Calculate focus streak (consecutive days with completed sessions)
    static func calculateStreak(in context: NSManagedObjectContext) -> Int {
        let calendar = Calendar.current
        var streak = 0
        var checkDate = Date()

        while true {
            let startOfDay = calendar.startOfDay(for: checkDate)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

            let request: NSFetchRequest<FocusSession> = FocusSession.fetchRequest()
            request.predicate = NSPredicate(
                format: "startTime >= %@ AND startTime < %@ AND wasCompleted == YES",
                startOfDay as NSDate, endOfDay as NSDate
            )

            if let count = try? context.count(for: request), count > 0 {
                streak += 1
                checkDate = calendar.date(byAdding: .day, value: -1, to: checkDate)!
            } else {
                break
            }
        }

        return streak
    }
}
