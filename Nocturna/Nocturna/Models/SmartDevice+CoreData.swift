import Foundation
import CoreData

@objc(SmartDevice)
public class SmartDevice: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<SmartDevice> {
        return NSFetchRequest<SmartDevice>(entityName: "SmartDevice")
    }

    @NSManaged public var id: UUID
    @NSManaged public var name: String
    @NSManaged public var deviceType: String // "light", "thermostat", "plug", "speaker"
    @NSManaged public var apiEndpoint: String
    @NSManaged public var authToken: String // ⚠️ In production, store in Keychain
    @NSManaged public var isConnected: Bool
    @NSManaged public var lastSeen: Date?

    // Device type enum
    var type: DeviceType {
        get { DeviceType(rawValue: deviceType) ?? .light }
        set { deviceType = newValue.rawValue }
    }

    // Connection status
    var connectionStatus: ConnectionStatus {
        guard isConnected else { return .disconnected }
        guard let lastSeen = lastSeen else { return .unknown }

        // Consider device offline if not seen in last 5 minutes
        let fiveMinutesAgo = Date().addingTimeInterval(-300)
        return lastSeen > fiveMinutesAgo ? .connected : .offline
    }
}

extension SmartDevice : Identifiable {}

// MARK: - Device Type Enum
enum DeviceType: String, CaseIterable {
    case light = "light"
    case thermostat = "thermostat"
    case plug = "plug"
    case speaker = "speaker"

    var iconName: String {
        switch self {
        case .light: return "lightbulb.fill"
        case .thermostat: return "thermometer"
        case .plug: return "powerplug.fill"
        case .speaker: return "hifispeaker.fill"
        }
    }

    var displayName: String {
        switch self {
        case .light: return "Light"
        case .thermostat: return "Thermostat"
        case .plug: return "Smart Plug"
        case .speaker: return "Speaker"
        }
    }
}

// MARK: - Connection Status
enum ConnectionStatus {
    case connected
    case disconnected
    case offline
    case unknown

    var displayString: String {
        switch self {
        case .connected: return "Connected"
        case .disconnected: return "Disconnected"
        case .offline: return "Offline"
        case .unknown: return "Unknown"
        }
    }

    var color: String {
        switch self {
        case .connected: return "#4CAF50" // green
        case .disconnected: return "#F44336" // red
        case .offline: return "#FF9800" // orange
        case .unknown: return "#9E9E9E" // gray
        }
    }
}

// MARK: - Convenience Initializer
extension SmartDevice {
    convenience init(
        context: NSManagedObjectContext,
        name: String,
        type: DeviceType,
        apiEndpoint: String,
        authToken: String
    ) {
        self.init(context: context)
        self.id = UUID()
        self.name = name
        self.type = type
        self.apiEndpoint = apiEndpoint
        self.authToken = authToken
        self.isConnected = false
        self.lastSeen = nil
    }
}

// MARK: - Business Logic
extension SmartDevice {
    /// Update last seen timestamp
    func updateLastSeen() {
        self.lastSeen = Date()
    }

    /// Mark device as connected
    func markConnected() {
        self.isConnected = true
        self.updateLastSeen()
    }

    /// Mark device as disconnected
    func markDisconnected() {
        self.isConnected = false
    }

    /// Test connection to device
    func testConnection() async -> Bool {
        // This will be implemented in DeviceService
        // Placeholder for now
        return isConnected
    }

    /// Update device name
    func updateName(_ newName: String) {
        self.name = newName
    }

    /// Check if device needs reconnection
    var needsReconnection: Bool {
        return !isConnected || connectionStatus == .offline
    }
}

// MARK: - Device Action Protocol
protocol SmartDeviceProtocol {
    var id: UUID { get }
    var name: String { get }
    var type: DeviceType { get }
    var isConnected: Bool { get }

    func connect() async throws
    func disconnect()
    func executeAction(_ action: DeviceAction) async throws -> Bool
    func getStatus() async throws -> DeviceStatus
}

// MARK: - Device Action
struct DeviceAction {
    let type: DeviceActionType
    let parameters: [String: Any]
}

enum DeviceActionType: String {
    case turnOn = "turn_on"
    case turnOff = "turn_off"
    case setBrightness = "set_brightness"
    case setColor = "set_color"
    case setTemperature = "set_temperature"
    case setMode = "set_mode"
}

// MARK: - Device Status
struct DeviceStatus: Codable {
    var isOn: Bool?
    var brightness: Int? // 0-100
    var color: String?
    var temperature: Double?
    var mode: String?
    var lastUpdated: Date

    init(isOn: Bool? = nil, brightness: Int? = nil, color: String? = nil, temperature: Double? = nil, mode: String? = nil) {
        self.isOn = isOn
        self.brightness = brightness
        self.color = color
        self.temperature = temperature
        self.mode = mode
        self.lastUpdated = Date()
    }
}

// MARK: - Fetch Requests
extension SmartDevice {
    /// Fetch all devices
    static func fetchAll() -> NSFetchRequest<SmartDevice> {
        let request: NSFetchRequest<SmartDevice> = SmartDevice.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \SmartDevice.name, ascending: true)]
        return request
    }

    /// Fetch connected devices
    static func fetchConnected() -> NSFetchRequest<SmartDevice> {
        let request: NSFetchRequest<SmartDevice> = SmartDevice.fetchRequest()
        request.predicate = NSPredicate(format: "isConnected == YES")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \SmartDevice.name, ascending: true)]
        return request
    }

    /// Fetch devices by type
    static func fetchByType(_ type: DeviceType) -> NSFetchRequest<SmartDevice> {
        let request: NSFetchRequest<SmartDevice> = SmartDevice.fetchRequest()
        request.predicate = NSPredicate(format: "deviceType == %@", type.rawValue)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \SmartDevice.name, ascending: true)]
        return request
    }
}
