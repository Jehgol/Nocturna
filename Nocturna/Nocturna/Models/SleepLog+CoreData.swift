import Foundation
import CoreData

@objc(SleepLog)
public class SleepLog: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<SleepLog> {
        return NSFetchRequest<SleepLog>(entityName: "SleepLog")
    }

    @NSManaged public var id: UUID
    @NSManaged public var date: Date // Start of day for this sleep log
    @NSManaged public var bedtime: Date?
    @NSManaged public var wakeTime: Date?
    @NSManaged public var quality: Int16 // 1-5 rating
    @NSManaged public var notes: String?

    // Computed properties
    var sleepDuration: TimeInterval? {
        guard let bedtime = bedtime, let wakeTime = wakeTime else {
            return nil
        }
        return wakeTime.timeIntervalSince(bedtime)
    }

    var sleepDurationHours: Double? {
        guard let duration = sleepDuration else { return nil }
        return duration / 3600
    }

    var sleepDurationFormatted: String? {
        guard let duration = sleepDuration else { return nil }
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }

    var qualityRating: SleepQuality {
        get { SleepQuality(rawValue: Int(quality)) ?? .average }
        set { quality = Int16(newValue.rawValue) }
    }
}

extension SleepLog : Identifiable {}

// MARK: - Sleep Quality Enum
enum SleepQuality: Int, CaseIterable {
    case veryPoor = 1
    case poor = 2
    case average = 3
    case good = 4
    case excellent = 5

    var displayString: String {
        switch self {
        case .veryPoor: return "Very Poor"
        case .poor: return "Poor"
        case .average: return "Average"
        case .good: return "Good"
        case .excellent: return "Excellent"
        }
    }

    var emoji: String {
        switch self {
        case .veryPoor: return "😴"
        case .poor: return "😪"
        case .average: return "😐"
        case .good: return "😊"
        case .excellent: return "😄"
        }
    }

    var color: String {
        switch self {
        case .veryPoor: return "#F44336" // red
        case .poor: return "#FF9800" // orange
        case .average: return "#FFC107" // amber
        case .good: return "#8BC34A" // light green
        case .excellent: return "#4CAF50" // green
        }
    }
}

// MARK: - Convenience Initializer
extension SleepLog {
    convenience init(
        context: NSManagedObjectContext,
        date: Date,
        bedtime: Date? = nil,
        wakeTime: Date? = nil,
        quality: SleepQuality = .average
    ) {
        self.init(context: context)
        self.id = UUID()
        self.date = Calendar.current.startOfDay(for: date)
        self.bedtime = bedtime
        self.wakeTime = wakeTime
        self.qualityRating = quality
        self.notes = nil
    }
}

// MARK: - Business Logic
extension SleepLog {
    /// Check if sleep was good (7-9 hours)
    var wasGoodSleep: Bool {
        guard let hours = sleepDurationHours else { return false }
        return hours >= 7 && hours <= 9
    }

    /// Check if user got enough sleep (>= 7 hours)
    var gotEnoughSleep: Bool {
        guard let hours = sleepDurationHours else { return false }
        return hours >= 7
    }

    /// Update sleep log
    func update(bedtime: Date? = nil, wakeTime: Date? = nil, quality: SleepQuality? = nil, notes: String? = nil) {
        if let bedtime = bedtime { self.bedtime = bedtime }
        if let wakeTime = wakeTime { self.wakeTime = wakeTime }
        if let quality = quality { self.qualityRating = quality }
        if let notes = notes { self.notes = notes }
    }

    /// Get sleep score (0-100)
    var sleepScore: Int {
        var score = 0

        // Quality contributes 40 points
        score += Int(quality) * 8

        // Duration contributes 60 points
        if let hours = sleepDurationHours {
            if hours >= 7 && hours <= 9 {
                score += 60
            } else if hours >= 6 && hours <= 10 {
                score += 40
            } else if hours >= 5 && hours <= 11 {
                score += 20
            }
        }

        return min(100, score)
    }

    /// Get sleep score color
    var sleepScoreColor: String {
        switch sleepScore {
        case 80...100: return "#4CAF50" // green
        case 60..<80: return "#8BC34A" // light green
        case 40..<60: return "#FFC107" // amber
        case 20..<40: return "#FF9800" // orange
        default: return "#F44336" // red
        }
    }
}

// MARK: - Fetch Requests
extension SleepLog {
    /// Fetch all sleep logs
    static func fetchAll() -> NSFetchRequest<SleepLog> {
        let request: NSFetchRequest<SleepLog> = SleepLog.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \SleepLog.date, ascending: false)]
        return request
    }

    /// Fetch sleep log for specific date
    static func fetchForDate(_ date: Date) -> NSFetchRequest<SleepLog> {
        let request: NSFetchRequest<SleepLog> = SleepLog.fetchRequest()
        let startOfDay = Calendar.current.startOfDay(for: date)
        request.predicate = NSPredicate(format: "date == %@", startOfDay as NSDate)
        request.fetchLimit = 1
        return request
    }

    /// Fetch recent sleep logs
    static func fetchRecent(limit: Int = 7) -> NSFetchRequest<SleepLog> {
        let request: NSFetchRequest<SleepLog> = SleepLog.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \SleepLog.date, ascending: false)]
        request.fetchLimit = limit
        return request
    }

    /// Fetch sleep logs for date range
    static func fetchForDateRange(from startDate: Date, to endDate: Date) -> NSFetchRequest<SleepLog> {
        let request: NSFetchRequest<SleepLog> = SleepLog.fetchRequest()
        let start = Calendar.current.startOfDay(for: startDate)
        let end = Calendar.current.startOfDay(for: endDate)
        request.predicate = NSPredicate(format: "date >= %@ AND date <= %@", start as NSDate, end as NSDate)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \SleepLog.date, ascending: false)]
        return request
    }

    /// Calculate average sleep duration for last N days
    static func averageSleepDuration(days: Int, in context: NSManagedObjectContext) -> Double? {
        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: endDate)!

        let request = fetchForDateRange(from: startDate, to: endDate)

        guard let logs = try? context.fetch(request) else { return nil }

        let durations = logs.compactMap { $0.sleepDurationHours }
        guard !durations.isEmpty else { return nil }

        return durations.reduce(0, +) / Double(durations.count)
    }

    /// Calculate average sleep quality for last N days
    static func averageSleepQuality(days: Int, in context: NSManagedObjectContext) -> Double? {
        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: endDate)!

        let request = fetchForDateRange(from: startDate, to: endDate)

        guard let logs = try? context.fetch(request) else { return nil }
        guard !logs.isEmpty else { return nil }

        let totalQuality = logs.reduce(0) { $0 + Int($1.quality) }
        return Double(totalQuality) / Double(logs.count)
    }

    /// Get sleep consistency score (how consistent sleep times are)
    static func sleepConsistencyScore(days: Int = 7, in context: NSManagedObjectContext) -> Int {
        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: endDate)!

        let request = fetchForDateRange(from: startDate, to: endDate)

        guard let logs = try? context.fetch(request) else { return 0 }

        let bedtimes = logs.compactMap { $0.bedtime?.hour }
        guard bedtimes.count >= 2 else { return 0 }

        // Calculate standard deviation of bedtimes
        let mean = Double(bedtimes.reduce(0, +)) / Double(bedtimes.count)
        let variance = bedtimes.reduce(0.0) { $0 + pow(Double($1) - mean, 2) } / Double(bedtimes.count)
        let stdDev = sqrt(variance)

        // Score: 100 - (stdDev * 20), capped at 0
        let score = max(0, 100 - Int(stdDev * 20))
        return score
    }
}
