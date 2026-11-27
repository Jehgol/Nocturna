import Foundation
import CoreData
import Combine
import SwiftUI

class SleepViewModel: ObservableObject {
    private let viewContext: NSManagedObjectContext

    @Published var bedtime: Date?
    @Published var wakeTime: Date?
    @Published var preBedDuration: Int = 30 // minutes
    @Published var sleepLogs: [SleepLog] = []
    @Published var errorMessage: String?
    @Published var isLoading = false

    // UserDefaults for storing schedule
    @AppStorage(UserDefaultsKeys.bedtime) private var bedtimeTimestamp: Double = 0
    @AppStorage(UserDefaultsKeys.wakeTime) private var wakeTimeTimestamp: Double = 0
    @AppStorage(UserDefaultsKeys.preBedDuration) private var storedPreBedDuration: Int = 30

    private var cancellables = Set<AnyCancellable>()

    init(context: NSManagedObjectContext = PersistenceController.shared.container.viewContext) {
        self.viewContext = context
        loadSleepSchedule()
        fetchSleepLogs()
    }

    // MARK: - Load Sleep Schedule

    func loadSleepSchedule() {
        if bedtimeTimestamp > 0 {
            bedtime = Date(timeIntervalSince1970: bedtimeTimestamp)
        }

        if wakeTimeTimestamp > 0 {
            wakeTime = Date(timeIntervalSince1970: wakeTimeTimestamp)
        }

        preBedDuration = storedPreBedDuration
    }

    // MARK: - Save Sleep Schedule

    func saveSleepSchedule(bedtime: Date, wakeTime: Date, preBedDuration: Int = 30) async throws {
        self.bedtime = bedtime
        self.wakeTime = wakeTime
        self.preBedDuration = preBedDuration

        // Save to UserDefaults
        bedtimeTimestamp = bedtime.timeIntervalSince1970
        wakeTimeTimestamp = wakeTime.timeIntervalSince1970
        storedPreBedDuration = preBedDuration

        // Schedule notifications
        try await scheduleNotifications()
    }

    // MARK: - Schedule Notifications

    private func scheduleNotifications() async throws {
        guard let bedtime = bedtime, let wakeTime = wakeTime else {
            throw SleepError.scheduleNotSet
        }

        // Schedule pre-bedtime reminder
        try await NotificationService.shared.schedulePreBedtimeReminder(
            bedtime: bedtime,
            preBedMinutes: preBedDuration
        )

        // Schedule morning routine
        try await NotificationService.shared.scheduleMorningRoutine(
            wakeTime: wakeTime
        )
    }

    // MARK: - Sleep Logs

    func fetchSleepLogs(limit: Int = 30) {
        isLoading = true

        let request: NSFetchRequest<SleepLog> = SleepLog.fetchRecent(limit: limit)

        do {
            sleepLogs = try viewContext.fetch(request)
            isLoading = false
        } catch {
            errorMessage = "Failed to fetch sleep logs: \(error.localizedDescription)"
            isLoading = false
        }
    }

    func createSleepLog(
        date: Date,
        bedtime: Date?,
        wakeTime: Date?,
        quality: SleepQuality,
        notes: String? = nil
    ) -> SleepLog {
        let log = SleepLog(
            context: viewContext,
            date: date,
            bedtime: bedtime,
            wakeTime: wakeTime,
            quality: quality
        )

        if let notes = notes {
            log.notes = notes
        }

        saveContext()
        return log
    }

    func updateSleepLog(
        _ log: SleepLog,
        bedtime: Date? = nil,
        wakeTime: Date? = nil,
        quality: SleepQuality? = nil,
        notes: String? = nil
    ) {
        log.update(bedtime: bedtime, wakeTime: wakeTime, quality: quality, notes: notes)
        saveContext()
    }

    func deleteSleepLog(_ log: SleepLog) {
        viewContext.delete(log)
        saveContext()
    }

    // MARK: - Sleep Log for Today

    func getTodaySleepLog() -> SleepLog? {
        let request: NSFetchRequest<SleepLog> = SleepLog.fetchForDate(Date())

        do {
            return try viewContext.fetch(request).first
        } catch {
            errorMessage = "Failed to fetch today's sleep log: \(error.localizedDescription)"
            return nil
        }
    }

    func createOrUpdateTodayLog(
        bedtime: Date?,
        wakeTime: Date?,
        quality: SleepQuality,
        notes: String? = nil
    ) {
        if let existingLog = getTodaySleepLog() {
            updateSleepLog(existingLog, bedtime: bedtime, wakeTime: wakeTime, quality: quality, notes: notes)
        } else {
            _ = createSleepLog(date: Date(), bedtime: bedtime, wakeTime: wakeTime, quality: quality, notes: notes)
        }
    }

    // MARK: - Sleep Statistics

    func getAverageSleepDuration(days: Int = 7) -> Double? {
        return SleepLog.averageSleepDuration(days: days, in: viewContext)
    }

    func getAverageSleepQuality(days: Int = 7) -> Double? {
        return SleepLog.averageSleepQuality(days: days, in: viewContext)
    }

    func getSleepConsistencyScore(days: Int = 7) -> Int {
        return SleepLog.sleepConsistencyScore(days: days, in: viewContext)
    }

    func getRecentSleepLogs(days: Int = 7) -> [SleepLog] {
        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: endDate)!

        let request = SleepLog.fetchForDateRange(from: startDate, to: endDate)

        do {
            return try viewContext.fetch(request)
        } catch {
            errorMessage = "Failed to fetch recent sleep logs: \(error.localizedDescription)"
            return []
        }
    }

    // MARK: - Sleep Duration Calculations

    func calculateSleepDuration() -> TimeInterval? {
        guard let bedtime = bedtime, let wakeTime = wakeTime else {
            return nil
        }

        let bedtimeMinutes = Calendar.current.component(.hour, from: bedtime) * 60 +
                            Calendar.current.component(.minute, from: bedtime)
        let wakeMinutes = Calendar.current.component(.hour, from: wakeTime) * 60 +
                         Calendar.current.component(.minute, from: wakeTime)

        var durationMinutes = wakeMinutes - bedtimeMinutes
        if durationMinutes < 0 {
            durationMinutes += 24 * 60 // Next day
        }

        return TimeInterval(durationMinutes * 60)
    }

    func calculateSleepDurationInHours() -> Double? {
        guard let duration = calculateSleepDuration() else {
            return nil
        }

        return duration / 3600
    }

    func formatSleepDuration() -> String {
        guard let duration = calculateSleepDuration() else {
            return "--:--"
        }

        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60

        if minutes > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(hours) hours"
        }
    }

    // MARK: - Sleep Quality Assessment

    func isSleepDurationHealthy() -> Bool {
        guard let hours = calculateSleepDurationInHours() else {
            return false
        }

        return hours >= 7 && hours <= 9
    }

    func getSleepDurationStatus() -> SleepDurationStatus {
        guard let hours = calculateSleepDurationInHours() else {
            return .unknown
        }

        if hours < 6 {
            return .tooShort
        } else if hours >= 6 && hours < 7 {
            return .slightlyShort
        } else if hours >= 7 && hours <= 9 {
            return .optimal
        } else if hours > 9 && hours <= 10 {
            return .slightlyLong
        } else {
            return .tooLong
        }
    }

    func getSleepRecommendation() -> String {
        guard calculateSleepDurationInHours() != nil else {
            return "Set your sleep schedule to get personalized recommendations"
        }

        switch getSleepDurationStatus() {
        case .tooShort:
            return "Try to get at least 7 hours of sleep for optimal health"
        case .slightlyShort:
            return "You're close! Aim for 7-9 hours for best results"
        case .optimal:
            return "Perfect! You're getting the recommended amount of sleep"
        case .slightlyLong:
            return "You're getting a bit more sleep than recommended, but that's okay"
        case .tooLong:
            return "Consider adjusting your schedule for 7-9 hours of sleep"
        case .unknown:
            return "Set your sleep schedule to get recommendations"
        }
    }

    // MARK: - Sleep Score

    func calculateSleepScore() -> Int? {
        guard let hours = calculateSleepDurationInHours() else {
            return nil
        }

        // Score based on duration (0-100)
        var score = 0

        if hours >= 7 && hours <= 9 {
            score = 100
        } else if hours >= 6 && hours < 7 {
            score = 80
        } else if hours > 9 && hours <= 10 {
            score = 80
        } else if hours >= 5 && hours < 6 {
            score = 60
        } else if hours > 10 && hours <= 11 {
            score = 60
        } else {
            score = 40
        }

        return score
    }

    // MARK: - Next Sleep Events

    func getNextBedtime() -> Date? {
        guard let bedtime = bedtime else { return nil }

        let hour = Calendar.current.component(.hour, from: bedtime)
        let minute = Calendar.current.component(.minute, from: bedtime)

        return Date().nextOccurrence(hour: hour, minute: minute)
    }

    func getNextWakeTime() -> Date? {
        guard let wakeTime = wakeTime else { return nil }

        let hour = Calendar.current.component(.hour, from: wakeTime)
        let minute = Calendar.current.component(.minute, from: wakeTime)

        return Date().nextOccurrence(hour: hour, minute: minute)
    }

    func getTimeUntilBedtime() -> TimeInterval? {
        guard let nextBedtime = getNextBedtime() else { return nil }
        return nextBedtime.timeIntervalSince(Date())
    }

    func getTimeUntilWakeup() -> TimeInterval? {
        guard let nextWakeTime = getNextWakeTime() else { return nil }
        return nextWakeTime.timeIntervalSince(Date())
    }

    // MARK: - Validation

    func isScheduleSet() -> Bool {
        return bedtime != nil && wakeTime != nil
    }

    // MARK: - Save Context

    private func saveContext() {
        do {
            if viewContext.hasChanges {
                try viewContext.save()
                fetchSleepLogs()
            }
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
            print("Error saving context: \(error.localizedDescription)")
        }
    }

    // MARK: - Error Handling

    func clearError() {
        errorMessage = nil
    }
}

// MARK: - Sleep Duration Status

enum SleepDurationStatus {
    case tooShort
    case slightlyShort
    case optimal
    case slightlyLong
    case tooLong
    case unknown

    var color: Color {
        switch self {
        case .tooShort, .tooLong:
            return AppColors.errorRed
        case .slightlyShort, .slightlyLong:
            return AppColors.warningOrange
        case .optimal:
            return AppColors.successGreen
        case .unknown:
            return AppColors.secondaryText
        }
    }

    var icon: String {
        switch self {
        case .tooShort, .tooLong:
            return "exclamationmark.triangle.fill"
        case .slightlyShort, .slightlyLong:
            return "exclamationmark.circle.fill"
        case .optimal:
            return "checkmark.circle.fill"
        case .unknown:
            return "questionmark.circle.fill"
        }
    }
}

// MARK: - Sleep Error

enum SleepError: Error, LocalizedError {
    case scheduleNotSet
    case invalidDuration

    var errorDescription: String? {
        switch self {
        case .scheduleNotSet:
            return "Sleep schedule not set"
        case .invalidDuration:
            return "Invalid sleep duration"
        }
    }
}
