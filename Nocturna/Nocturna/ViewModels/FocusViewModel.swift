import Foundation
import CoreData
import Combine

class FocusViewModel: ObservableObject {
    private let viewContext: NSManagedObjectContext

    @Published var activeFocusSession: FocusSession?
    @Published var focusSessions: [FocusSession] = []
    @Published var timeRemaining: TimeInterval = 0
    @Published var isActive = false
    @Published var errorMessage: String?
    @Published var focusStreak = 0

    private var timer: AnyCancellable?
    private var cancellables = Set<AnyCancellable>()

    init(context: NSManagedObjectContext = PersistenceController.shared.container.viewContext) {
        self.viewContext = context
        fetchFocusSessions()
        checkForActiveSession()
        calculateFocusStreak()
    }

    // MARK: - Fetch Sessions

    func fetchFocusSessions() {
        let request: NSFetchRequest<FocusSession> = FocusSession.fetchAll()

        do {
            focusSessions = try viewContext.fetch(request)
        } catch {
            errorMessage = "Failed to fetch focus sessions: \(error.localizedDescription)"
        }
    }

    private func checkForActiveSession() {
        let request: NSFetchRequest<FocusSession> = FocusSession.fetchActive()

        do {
            if let session = try viewContext.fetch(request).first {
                if session.isActive {
                    activeFocusSession = session
                    isActive = true
                    startTimer()
                } else {
                    // Session ended
                    activeFocusSession = nil
                    isActive = false
                }
            }
        } catch {
            errorMessage = "Failed to check active session: \(error.localizedDescription)"
        }
    }

    // MARK: - Start Focus Mode

    func startFocusMode(duration: Int, blockedApps: [String]) -> FocusSession {
        // End any existing active session
        if activeFocusSession != nil {
            endFocusMode(early: true)
        }

        // Create new session
        let session = FocusSession(
            context: viewContext,
            duration: duration,
            blockedApps: blockedApps
        )

        saveContext()

        activeFocusSession = session
        isActive = true
        startTimer()

        // Schedule ending notification
        scheduleEndingNotification(session: session)

        return session
    }

    // MARK: - Stop Focus Mode

    func stopFocusMode() {
        guard let session = activeFocusSession else { return }

        session.complete()
        saveContext()

        cleanupSession()
    }

    func endFocusMode(early: Bool = false) {
        guard let session = activeFocusSession else { return }

        if early {
            session.endEarly()
            session.recordOverride()
        } else {
            session.complete()
        }

        saveContext()
        cleanupSession()
    }

    private func cleanupSession() {
        stopTimer()
        cancelNotifications()

        activeFocusSession = nil
        isActive = false
        timeRemaining = 0

        fetchFocusSessions()
        calculateFocusStreak()
    }

    // MARK: - Extend Session

    func extendFocusMode(by seconds: Int) {
        guard let session = activeFocusSession else { return }

        session.extend(by: seconds)
        saveContext()

        // Reschedule ending notification
        cancelNotifications()
        scheduleEndingNotification(session: session)
    }

    // MARK: - Timer

    private func startTimer() {
        guard activeFocusSession != nil else { return }

        timer = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateTimer()
            }

        updateTimer()
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    private func updateTimer() {
        guard let session = activeFocusSession else {
            stopTimer()
            return
        }

        timeRemaining = session.timeRemaining

        if timeRemaining <= 0 {
            // Session completed
            stopFocusMode()
        }
    }

    // MARK: - App Blocking

    func isAppBlocked(_ bundleId: String) -> Bool {
        guard let session = activeFocusSession, isActive else {
            return false
        }

        return session.isAppBlocked(bundleId)
    }

    func getBlockedApps() -> [String] {
        return activeFocusSession?.blockedAppsArray ?? []
    }

    func getBlockedAppsCount() -> Int {
        return activeFocusSession?.blockedAppsArray.count ?? 0
    }

    // MARK: - Statistics

    func getTodayFocusSessions() -> [FocusSession] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        return focusSessions.filter { session in
            calendar.isDate(session.startTime, inSameDayAs: today)
        }
    }

    func getTodayCompletedSessions() -> [FocusSession] {
        return getTodayFocusSessions().filter { $0.wasCompleted }
    }

    func getTodayFocusTime() -> TimeInterval {
        return getTodayCompletedSessions()
            .reduce(0) { $0 + $1.actualDuration }
    }

    func getCompletedSessionsCount() -> Int {
        return focusSessions.filter { $0.wasCompleted }.count
    }

    func getTotalFocusTime() -> TimeInterval {
        return focusSessions
            .filter { $0.wasCompleted }
            .reduce(0) { $0 + $1.actualDuration }
    }

    func getAverageSessionDuration() -> TimeInterval {
        let completed = focusSessions.filter { $0.wasCompleted }
        guard !completed.isEmpty else { return 0 }

        let total = completed.reduce(0) { $0 + $1.actualDuration }
        return total / Double(completed.count)
    }

    func calculateFocusStreak() {
        focusStreak = FocusSession.calculateStreak(in: viewContext)
    }

    // MARK: - Session Progress

    func getSessionProgress() -> Double {
        return activeFocusSession?.progress ?? 0
    }

    func getSessionProgressPercentage() -> Int {
        return activeFocusSession?.completionPercentage() ?? 0
    }

    func getTimeRemainingString() -> String {
        return activeFocusSession?.timeRemainingString() ?? "0:00"
    }

    // MARK: - Notifications

    private func scheduleEndingNotification(session: FocusSession) {
        Task {
            let endTime = session.startTime.addingTimeInterval(TimeInterval(session.duration))
            try? await NotificationService.shared.scheduleFocusEndingNotification(
                endTime: endTime,
                sessionId: session.id.uuidString
            )
        }
    }

    private func cancelNotifications() {
        guard let session = activeFocusSession else { return }
        NotificationService.shared.cancelFocusNotifications(sessionId: session.id.uuidString)
    }

    // MARK: - Recent Sessions

    func getRecentSessions(limit: Int = 10) -> [FocusSession] {
        let request: NSFetchRequest<FocusSession> = FocusSession.fetchAll()
        request.fetchLimit = limit

        do {
            return try viewContext.fetch(request)
        } catch {
            errorMessage = "Failed to fetch recent sessions: \(error.localizedDescription)"
            return []
        }
    }

    // MARK: - Delete Session

    func deleteSession(_ session: FocusSession) {
        if session == activeFocusSession {
            endFocusMode(early: true)
        }

        viewContext.delete(session)
        saveContext()
    }

    // MARK: - Validation

    func canStartFocusMode() -> Bool {
        return !isActive
    }

    func minimumDuration() -> Int {
        return 900 // 15 minutes in seconds
    }

    func maximumDuration() -> Int {
        return 14400 // 4 hours in seconds
    }

    // MARK: - Save Context

    private func saveContext() {
        do {
            if viewContext.hasChanges {
                try viewContext.save()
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

    // MARK: - Cleanup

    deinit {
        stopTimer()
    }
}
