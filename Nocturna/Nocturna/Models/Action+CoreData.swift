import Foundation
import CoreData
import UserNotifications

@objc(Action)
public class Action: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Action> {
        return NSFetchRequest<Action>(entityName: "Action")
    }

    @NSManaged public var id: UUID
    @NSManaged public var type: String // "device", "app", "notification"
    @NSManaged public var targetId: String // device ID or app bundle ID
    @NSManaged public var parameters: String // JSON encoded parameters
    @NSManaged public var order: Int16
    @NSManaged public var routine: Routine?

    // Parameters decoded from JSON
    var parametersData: ActionParameters? {
        guard let data = parameters.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(ActionParameters.self, from: data)
    }

    // Set parameters
    func setParameters(_ params: ActionParameters) {
        if let encoded = try? JSONEncoder().encode(params),
           let jsonString = String(data: encoded, encoding: .utf8) {
            self.parameters = jsonString
        }
    }
}

extension Action : Identifiable {}

// MARK: - Action Parameters Model
struct ActionParameters: Codable {
    // Device action parameters
    var on: Bool?
    var brightness: Int? // 0-100
    var color: String? // hex color
    var hue: Int? // 0-65535
    var saturation: Int? // 0-254
    var transitionTime: Int? // in seconds
    var temperature: Double? // for thermostat
    var mode: String? // thermostat mode

    // App blocking parameters
    var blockedApps: [String]? // bundle IDs
    var duration: Int? // in seconds

    // Notification parameters
    var title: String?
    var body: String?
    var sound: String?
}

// MARK: - Convenience Initializer
extension Action {
    convenience init(context: NSManagedObjectContext, type: String, targetId: String, order: Int16 = 0) {
        self.init(context: context)
        self.id = UUID()
        self.type = type
        self.targetId = targetId
        self.parameters = "{}"
        self.order = order
    }

    /// Create device action
    static func deviceAction(
        context: NSManagedObjectContext,
        targetId: String,
        on: Bool? = nil,
        brightness: Int? = nil,
        color: String? = nil,
        transitionTime: Int? = nil,
        order: Int16 = 0
    ) -> Action {
        let action = Action(context: context, type: "device", targetId: targetId, order: order)
        let params = ActionParameters(
            on: on,
            brightness: brightness,
            color: color,
            transitionTime: transitionTime
        )
        action.setParameters(params)
        return action
    }

    /// Create app blocking action
    static func appBlockingAction(
        context: NSManagedObjectContext,
        blockedApps: [String],
        duration: Int,
        order: Int16 = 0
    ) -> Action {
        let action = Action(context: context, type: "app", targetId: "app_blocking", order: order)
        let params = ActionParameters(blockedApps: blockedApps, duration: duration)
        action.setParameters(params)
        return action
    }

    /// Create notification action
    static func notificationAction(
        context: NSManagedObjectContext,
        title: String,
        body: String,
        order: Int16 = 0
    ) -> Action {
        let action = Action(context: context, type: "notification", targetId: "notification", order: order)
        let params = ActionParameters(title: title, body: body)
        action.setParameters(params)
        return action
    }
}

// MARK: - Business Logic
extension Action {
    /// Execute this action
    func execute(completion: @escaping (Result<Bool, Error>) -> Void) {
        switch type {
        case "device":
            executeDeviceAction(completion: completion)
        case "app":
            executeAppAction(completion: completion)
        case "notification":
            executeNotificationAction(completion: completion)
        default:
            completion(.failure(ActionError.unsupportedType))
        }
    }

    private func executeDeviceAction(completion: @escaping (Result<Bool, Error>) -> Void) {
        // Device action execution will be handled by DeviceService
        // This is a placeholder
        completion(.success(true))
    }

    private func executeAppAction(completion: @escaping (Result<Bool, Error>) -> Void) {
        // App blocking will be handled by FocusViewModel
        completion(.success(true))
    }

    private func executeNotificationAction(completion: @escaping (Result<Bool, Error>) -> Void) {
        guard let params = parametersData,
              let title = params.title,
              let body = params.body else {
            completion(.failure(ActionError.invalidParameters))
            return
        }

        Task {
            do {
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                content.sound = .default

                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                let request = UNNotificationRequest(
                    identifier: UUID().uuidString,
                    content: content,
                    trigger: trigger
                )

                try await NotificationService.shared.scheduleNotification(request)
                completion(.success(true))
            } catch {
                completion(.failure(error))
            }
        }
    }
}

// MARK: - Action Error
enum ActionError: Error, LocalizedError {
    case unsupportedType
    case executionFailed
    case invalidParameters

    var errorDescription: String? {
        switch self {
        case .unsupportedType:
            return "This action type is not supported"
        case .executionFailed:
            return "Failed to execute action"
        case .invalidParameters:
            return "Invalid action parameters"
        }
    }
}
