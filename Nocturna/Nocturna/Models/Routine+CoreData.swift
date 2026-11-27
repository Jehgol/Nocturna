import Foundation
import CoreData

@objc(Routine)
public class Routine: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Routine> {
        return NSFetchRequest<Routine>(entityName: "Routine")
    }

    @NSManaged public var id: UUID
    @NSManaged public var name: String
    @NSManaged public var iconName: String
    @NSManaged public var colorHex: String
    @NSManaged public var isActive: Bool
    @NSManaged public var triggerType: String // "time", "location", "manual"
    @NSManaged public var triggerValue: String // JSON encoded trigger data
    @NSManaged public var createdAt: Date
    @NSManaged public var lastModified: Date
    @NSManaged public var actions: NSSet?

    // Computed property for sorted actions
    public var actionsArray: [Action] {
        let set = actions as? Set<Action> ?? []
        return set.sorted { $0.order < $1.order }
    }

    // Trigger data decoded from JSON
    var triggerData: TriggerData? {
        guard let data = triggerValue.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(TriggerData.self, from: data)
    }

    // Set trigger data
    func setTriggerData(_ triggerData: TriggerData) {
        if let encoded = try? JSONEncoder().encode(triggerData),
           let jsonString = String(data: encoded, encoding: .utf8) {
            self.triggerValue = jsonString
        }
    }
}

// MARK: - Generated accessors for actions
extension Routine {
    @objc(addActionsObject:)
    @NSManaged public func addToActions(_ value: Action)

    @objc(removeActionsObject:)
    @NSManaged public func removeFromActions(_ value: Action)

    @objc(addActions:)
    @NSManaged public func addToActions(_ values: NSSet)

    @objc(removeActions:)
    @NSManaged public func removeFromActions(_ values: NSSet)
}

extension Routine : Identifiable {}

// MARK: - Trigger Data Models
struct TriggerData: Codable {
    var hour: Int?
    var minute: Int?
    var latitude: Double?
    var longitude: Double?
    var radius: Double? // in meters
    var daysOfWeek: [Int]? // 1 = Sunday, 7 = Saturday
}

// MARK: - Convenience Initializer
extension Routine {
    convenience init(context: NSManagedObjectContext, name: String, iconName: String, colorHex: String, triggerType: String) {
        self.init(context: context)
        self.id = UUID()
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.isActive = true
        self.triggerType = triggerType
        self.triggerValue = "{}"
        self.createdAt = Date()
        self.lastModified = Date()
    }
}

// MARK: - Business Logic
extension Routine {
    /// Toggle routine active status
    func toggleActive() {
        self.isActive.toggle()
        self.lastModified = Date()
    }

    /// Update routine
    func update(name: String? = nil, iconName: String? = nil, colorHex: String? = nil, triggerType: String? = nil, triggerData: TriggerData? = nil) {
        if let name = name { self.name = name }
        if let iconName = iconName { self.iconName = iconName }
        if let colorHex = colorHex { self.colorHex = colorHex }
        if let triggerType = triggerType { self.triggerType = triggerType }
        if let triggerData = triggerData { self.setTriggerData(triggerData) }
        self.lastModified = Date()
    }

    /// Get next scheduled time for this routine
    func nextScheduledTime() -> Date? {
        guard triggerType == "time", let data = triggerData,
              let hour = data.hour, let minute = data.minute else {
            return nil
        }

        return Date().nextOccurrence(hour: hour, minute: minute)
    }

    /// Check if routine should trigger now
    func shouldTrigger(at date: Date = Date()) -> Bool {
        guard isActive else { return false }

        switch triggerType {
        case "time":
            guard let data = triggerData,
                  let hour = data.hour, let minute = data.minute else {
                return false
            }

            // Check if time matches
            guard date.hour == hour && date.minute == minute else {
                return false
            }

            // Check if day of week matches (if specified)
            if let daysOfWeek = data.daysOfWeek, !daysOfWeek.isEmpty {
                let calendar = Calendar.current
                let weekday = calendar.component(.weekday, from: date)
                // weekday: 1 = Sunday, 2 = Monday, ..., 7 = Saturday
                return daysOfWeek.contains(weekday)
            }

            // No specific days, trigger every day
            return true

        case "location":
            // Location-based triggering would require location manager
            return false

        case "manual":
            return false

        default:
            return false
        }
    }
}
