import Foundation
import UserNotifications
import SwiftUI

class NotificationService: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    @Published var isAuthorized = false
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private override init() {
        super.init()
        checkAuthorizationStatus()
    }

    // MARK: - Authorization

    func requestAuthorization() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .badge, .sound]
            )

            await MainActor.run {
                self.isAuthorized = granted
            }

            await checkAuthorizationStatus()

            if granted {
                await registerNotificationCategories()
            }
        } catch {
            print("Error requesting notification authorization: \(error.localizedDescription)")
        }
    }

    func checkAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()

        await MainActor.run {
            self.authorizationStatus = settings.authorizationStatus
            self.isAuthorized = settings.authorizationStatus == .authorized
        }
    }

    private func checkAuthorizationStatus() {
        Task {
            await checkAuthorizationStatus()
        }
    }

    // MARK: - Register Notification Categories

    private func registerNotificationCategories() async {
        // Pre-Bedtime Category
        let startNowAction = UNNotificationAction(
            identifier: AppConfig.startNowAction,
            title: "Start Now",
            options: [.foreground]
        )
        let snooze15Action = UNNotificationAction(
            identifier: AppConfig.snooze15Action,
            title: "Snooze 15min",
            options: []
        )
        let preBedtimeCategory = UNNotificationCategory(
            identifier: AppConfig.preBedtimeCategory,
            actions: [startNowAction, snooze15Action],
            intentIdentifiers: [],
            options: []
        )

        // Focus Ending Category
        let extend30Action = UNNotificationAction(
            identifier: AppConfig.extend30Action,
            title: "Extend 30min",
            options: []
        )
        let endNowAction = UNNotificationAction(
            identifier: AppConfig.endNowAction,
            title: "End Now",
            options: [.destructive]
        )
        let focusEndingCategory = UNNotificationCategory(
            identifier: AppConfig.focusEndingCategory,
            actions: [extend30Action, endNowAction],
            intentIdentifiers: [],
            options: []
        )

        // Morning Routine Category
        let imUpAction = UNNotificationAction(
            identifier: AppConfig.imUpAction,
            title: "I'm Up",
            options: [.foreground]
        )
        let snooze10Action = UNNotificationAction(
            identifier: AppConfig.snooze10Action,
            title: "Snooze 10min",
            options: []
        )
        let morningRoutineCategory = UNNotificationCategory(
            identifier: AppConfig.morningRoutineCategory,
            actions: [imUpAction, snooze10Action],
            intentIdentifiers: [],
            options: []
        )

        // Device Error Category
        let retryAction = UNNotificationAction(
            identifier: AppConfig.retryAction,
            title: "Retry",
            options: [.foreground]
        )
        let deviceErrorCategory = UNNotificationCategory(
            identifier: AppConfig.deviceErrorCategory,
            actions: [retryAction],
            intentIdentifiers: [],
            options: []
        )

        // Register all categories
        UNUserNotificationCenter.current().setNotificationCategories([
            preBedtimeCategory,
            focusEndingCategory,
            morningRoutineCategory,
            deviceErrorCategory
        ])
    }

    // MARK: - Schedule Notifications

    /// Schedule pre-bedtime reminder
    func schedulePreBedtimeReminder(bedtime: Date, preBedMinutes: Int = 30) async throws {
        let triggerDate = bedtime.addingTimeInterval(TimeInterval(-preBedMinutes * 60))

        let content = UNMutableNotificationContent()
        content.title = "Time to Wind Down"
        content.body = "Your bedtime routine starts in \(preBedMinutes) minutes"
        content.sound = .default
        content.categoryIdentifier = AppConfig.preBedtimeCategory
        content.userInfo = ["type": "pre_bedtime", "bedtime": bedtime.timeIntervalSince1970]

        let components = Calendar.current.dateComponents([.hour, .minute], from: triggerDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let request = UNNotificationRequest(
            identifier: "pre_bedtime_\(components.hour!)_\(components.minute!)",
            content: content,
            trigger: trigger
        )

        try await UNUserNotificationCenter.current().add(request)
    }

    /// Schedule focus mode ending notification
    func scheduleFocusEndingNotification(endTime: Date, sessionId: String) async throws {
        // Schedule 5 minutes before end
        let triggerDate = endTime.addingTimeInterval(-300)

        guard triggerDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Focus Session Ending Soon"
        content.body = "5 minutes remaining"
        content.sound = .default
        content.categoryIdentifier = AppConfig.focusEndingCategory
        content.userInfo = ["type": "focus_ending", "sessionId": sessionId]

        let timeInterval = triggerDate.timeIntervalSinceNow
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, timeInterval), repeats: false)

        let request = UNNotificationRequest(
            identifier: "focus_ending_\(sessionId)",
            content: content,
            trigger: trigger
        )

        try await UNUserNotificationCenter.current().add(request)
    }

    /// Schedule morning routine notification
    func scheduleMorningRoutine(wakeTime: Date) async throws {
        let content = UNMutableNotificationContent()
        content.title = "Good Morning!"
        content.body = "Your morning routine is starting"
        content.sound = .default
        content.categoryIdentifier = AppConfig.morningRoutineCategory
        content.userInfo = ["type": "morning_routine", "wakeTime": wakeTime.timeIntervalSince1970]

        let components = Calendar.current.dateComponents([.hour, .minute], from: wakeTime)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let request = UNNotificationRequest(
            identifier: "morning_routine_\(components.hour!)_\(components.minute!)",
            content: content,
            trigger: trigger
        )

        try await UNUserNotificationCenter.current().add(request)
    }

    /// Schedule routine trigger notification
    func scheduleRoutineTrigger(routine: Routine) async throws {
        guard let triggerData = routine.triggerData,
              let hour = triggerData.hour,
              let minute = triggerData.minute else {
            throw NotificationError.invalidTriggerData
        }

        // Cancel existing notifications for this routine first
        cancelRoutineNotifications(routineId: routine.id)

        let content = UNMutableNotificationContent()
        content.title = routine.name
        content.body = "Time to start your routine"
        content.sound = .default
        content.userInfo = ["type": "routine_trigger", "routineId": routine.id.uuidString]

        // Check if specific days are selected
        if let daysOfWeek = triggerData.daysOfWeek, !daysOfWeek.isEmpty {
            // Schedule separate notification for each selected day
            for day in daysOfWeek {
                var components = DateComponents()
                components.hour = hour
                components.minute = minute
                components.weekday = day // 1 = Sunday, 2 = Monday, ..., 7 = Saturday

                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

                let request = UNNotificationRequest(
                    identifier: "routine_\(routine.id.uuidString)_day_\(day)",
                    content: content,
                    trigger: trigger
                )

                try await UNUserNotificationCenter.current().add(request)
            }
        } else {
            // No specific days selected, trigger every day
            let components = DateComponents(hour: hour, minute: minute)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

            let request = UNNotificationRequest(
                identifier: "routine_\(routine.id.uuidString)",
                content: content,
                trigger: trigger
            )

            try await UNUserNotificationCenter.current().add(request)
        }
    }

    /// Schedule device error notification
    func notifyDeviceError(deviceName: String, error: String) async {
        let content = UNMutableNotificationContent()
        content.title = "Device Not Responding"
        content.body = "\(deviceName) couldn't be controlled: \(error)"
        content.sound = .default
        content.categoryIdentifier = AppConfig.deviceErrorCategory
        content.userInfo = ["type": "device_error", "deviceName": deviceName]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let request = UNNotificationRequest(
            identifier: "device_error_\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )

        try? await UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Generic Schedule

    func scheduleNotification(_ request: UNNotificationRequest) async throws {
        try await UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Cancel Notifications

    func cancelNotification(identifier: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    func cancelAllNotifications() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func cancelRoutineNotifications(routineId: UUID) {
        // Cancel main routine notification
        cancelNotification(identifier: "routine_\(routineId.uuidString)")

        // Cancel day-specific notifications (1-7 for Sunday-Saturday)
        for day in 1...7 {
            cancelNotification(identifier: "routine_\(routineId.uuidString)_day_\(day)")
        }
    }

    func cancelFocusNotifications(sessionId: String) {
        cancelNotification(identifier: "focus_ending_\(sessionId)")
    }

    // MARK: - Get Pending Notifications

    func getPendingNotifications() async -> [UNNotificationRequest] {
        return await UNUserNotificationCenter.current().pendingNotificationRequests()
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notification even when app is in foreground
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo

        // Handle different notification actions
        switch response.actionIdentifier {
        case AppConfig.startNowAction:
            handleStartNow(userInfo: userInfo)

        case AppConfig.snooze15Action:
            handleSnooze(minutes: 15, userInfo: userInfo)

        case AppConfig.snooze10Action:
            handleSnooze(minutes: 10, userInfo: userInfo)

        case AppConfig.extend30Action:
            handleExtendFocus(minutes: 30, userInfo: userInfo)

        case AppConfig.endNowAction:
            handleEndFocusNow(userInfo: userInfo)

        case AppConfig.imUpAction:
            handleImUp(userInfo: userInfo)

        case AppConfig.retryAction:
            handleRetryDevice(userInfo: userInfo)

        case UNNotificationDefaultActionIdentifier:
            // User tapped the notification
            handleDefaultAction(userInfo: userInfo)

        default:
            break
        }

        completionHandler()
    }

    // MARK: - Action Handlers

    private func handleStartNow(userInfo: [AnyHashable: Any]) {
        // TODO: Start bedtime routine immediately
        print("Starting bedtime routine now")
    }

    private func handleSnooze(minutes: Int, userInfo: [AnyHashable: Any]) {
        // Reschedule notification
        Task {
            if userInfo["type"] is String {
                let content = UNMutableNotificationContent()
                content.title = "Reminder"
                content.body = "Time to check your routine"
                content.sound = .default

                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: TimeInterval(minutes * 60),
                    repeats: false
                )

                let request = UNNotificationRequest(
                    identifier: "snooze_\(UUID().uuidString)",
                    content: content,
                    trigger: trigger
                )

                try? await UNUserNotificationCenter.current().add(request)
            }
        }
    }

    private func handleExtendFocus(minutes: Int, userInfo: [AnyHashable: Any]) {
        // TODO: Extend focus session
        print("Extending focus session by \(minutes) minutes")
    }

    private func handleEndFocusNow(userInfo: [AnyHashable: Any]) {
        // TODO: End focus session immediately
        print("Ending focus session now")
    }

    private func handleImUp(userInfo: [AnyHashable: Any]) {
        // TODO: Mark user as awake, start morning routine
        print("User is up, starting morning routine")
    }

    private func handleRetryDevice(userInfo: [AnyHashable: Any]) {
        // TODO: Retry device connection
        print("Retrying device connection")
    }

    private func handleDefaultAction(userInfo: [AnyHashable: Any]) {
        // Handle notification tap
        if let type = userInfo["type"] as? String {
            print("Notification tapped: \(type)")
            // Navigate to appropriate screen
        }
    }
}

// MARK: - Notification Error
enum NotificationError: Error, LocalizedError {
    case notAuthorized
    case invalidTriggerData
    case schedulingFailed

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Notification permission not granted"
        case .invalidTriggerData:
            return "Invalid trigger data for notification"
        case .schedulingFailed:
            return "Failed to schedule notification"
        }
    }
}
