import UserNotifications

class NocturnaNotificationServiceExtension: UNNotificationServiceExtension {

    var contentHandler: ((UNNotificationContent) -> Void)?
    var bestAttemptContent: UNMutableNotificationContent?

    override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        self.contentHandler = contentHandler
        bestAttemptContent = (request.content.mutableCopy() as? UNMutableNotificationContent)

        if let bestAttemptContent = bestAttemptContent {
            // Modify the notification content here

            // Get notification type from userInfo
            if let type = bestAttemptContent.userInfo["type"] as? String {
                switch type {
                case "pre_bedtime":
                    enhancePreBedtimeNotification(bestAttemptContent)

                case "focus_ending":
                    enhanceFocusEndingNotification(bestAttemptContent)

                case "morning_routine":
                    enhanceMorningRoutineNotification(bestAttemptContent)

                case "device_error":
                    enhanceDeviceErrorNotification(bestAttemptContent)

                case "routine_trigger":
                    enhanceRoutineTriggerNotification(bestAttemptContent)

                default:
                    break
                }
            }

            // Add app badge
            bestAttemptContent.badge = NSNumber(value: 1)

            // Deliver the modified content
            contentHandler(bestAttemptContent)
        }
    }

    override func serviceExtensionTimeWillExpire() {
        // Called just before the extension will be terminated by the system.
        // Use this as an opportunity to deliver your "best attempt" at modified content,
        // otherwise the original push payload will be used.
        if let contentHandler = contentHandler, let bestAttemptContent = bestAttemptContent {
            contentHandler(bestAttemptContent)
        }
    }

    // MARK: - Notification Enhancement Functions

    private func enhancePreBedtimeNotification(_ content: UNMutableNotificationContent) {
        // Enhance pre-bedtime notification with rich content
        content.title = "🌙 Time to Wind Down"

        if let bedtimeTimestamp = content.userInfo["bedtime"] as? TimeInterval {
            let bedtime = Date(timeIntervalSince1970: bedtimeTimestamp)
            let timeString = formatTime(bedtime)
            content.body = "Your bedtime is at \(timeString). Start preparing for a restful sleep."
        }

        // Add subtitle
        content.subtitle = "Begin your bedtime routine"

        // Add sound
        content.sound = .default

        // Add thread identifier for grouping
        content.threadIdentifier = "bedtime-routine"
    }

    private func enhanceFocusEndingNotification(_ content: UNMutableNotificationContent) {
        // Enhance focus ending notification
        content.title = "⏰ Focus Session Ending Soon"
        content.subtitle = "5 minutes remaining"
        content.body = "Get ready to wrap up your focus session"

        // Add sound
        content.sound = .default

        // Add thread identifier
        content.threadIdentifier = "focus-session"
    }

    private func enhanceMorningRoutineNotification(_ content: UNMutableNotificationContent) {
        // Enhance morning routine notification
        content.title = "☀️ Good Morning!"
        content.subtitle = "Time to start your day"

        if let wakeTimeTimestamp = content.userInfo["wakeTime"] as? TimeInterval {
            let wakeTime = Date(timeIntervalSince1970: wakeTimeTimestamp)
            let timeString = formatTime(wakeTime)
            content.body = "Your wake time is \(timeString). Let's begin your morning routine!"
        }

        // Add sound
        content.sound = UNNotificationSound(named: UNNotificationSoundName("morning-alarm.wav"))

        // Add thread identifier
        content.threadIdentifier = "morning-routine"
    }

    private func enhanceDeviceErrorNotification(_ content: UNMutableNotificationContent) {
        // Enhance device error notification
        content.title = "⚠️ Device Error"

        if let deviceName = content.userInfo["deviceName"] as? String {
            content.subtitle = deviceName
            content.body = "Unable to connect to \(deviceName). Check your device connection."
        }

        // Add critical alert sound (if authorized)
        content.sound = .defaultCritical

        // Add thread identifier
        content.threadIdentifier = "device-errors"
    }

    private func enhanceRoutineTriggerNotification(_ content: UNMutableNotificationContent) {
        // Enhance routine trigger notification
        if let routineId = content.userInfo["routineId"] as? String {
            content.subtitle = "Routine Ready"
            content.threadIdentifier = "routine-\(routineId)"
        }

        // Add sound
        content.sound = .default
    }

    // MARK: - Helper Functions

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
