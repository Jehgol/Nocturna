import Foundation
import CoreData

/// Manager for controlling smart home devices
class SmartDeviceManager: ObservableObject {
    static let shared = SmartDeviceManager()

    @Published var devices: [SmartDevice] = []
    @Published var isConnecting = false
    @Published var lastError: Error?

    private let hueClient = PhilipsHueClient()
    private let context = PersistenceController.shared.container.viewContext

    private init() {
        loadDevices()
    }

    // MARK: - Device Management

    func loadDevices() {
        let fetchRequest: NSFetchRequest<SmartDevice> = SmartDevice.fetchRequest()
        fetchRequest.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]

        do {
            devices = try context.fetch(fetchRequest)
        } catch {
            print("Failed to fetch devices: \(error)")
            lastError = error
        }
    }

    func addDevice(name: String, type: String, apiEndpoint: String, authToken: String) throws -> SmartDevice {
        let device = SmartDevice(context: context)
        device.id = UUID()
        device.name = name
        device.deviceType = type
        device.apiEndpoint = apiEndpoint
        device.authToken = authToken
        device.isConnected = false

        try context.save()
        loadDevices()

        return device
    }

    func removeDevice(_ device: SmartDevice) throws {
        context.delete(device)
        try context.save()
        loadDevices()
    }

    func updateDevice(_ device: SmartDevice) throws {
        try context.save()
        loadDevices()
    }

    // MARK: - Connection

    func testConnection(device: SmartDevice) async throws {
        switch device.type {
        case .light:
            try await testHueConnection(device: device)
        default:
            throw DeviceError.unsupportedType
        }

        await MainActor.run {
            device.isConnected = true
            try? context.save()
            loadDevices()
        }
    }

    private func testHueConnection(device: SmartDevice) async throws {
        let components = device.apiEndpoint.components(separatedBy: "/")
        guard let bridgeIP = components.first else {
            throw DeviceError.invalidEndpoint
        }

        hueClient.configure(bridgeIP: bridgeIP, username: device.authToken)
        _ = try await hueClient.getLights()
    }

    // MARK: - Device Control

    /// Turn device on/off
    func setDeviceState(device: SmartDevice, on: Bool) async throws {
        switch device.type {
        case .light:
            try await setHueState(device: device, on: on)
        default:
            throw DeviceError.unsupportedType
        }
    }

    private func setHueState(device: SmartDevice, on: Bool) async throws {
        let components = device.apiEndpoint.components(separatedBy: "/")
        guard components.count >= 2,
              let bridgeIP = components.first,
              let lightId = components.last else {
            throw DeviceError.invalidEndpoint
        }

        hueClient.configure(bridgeIP: bridgeIP, username: device.authToken)
        try await hueClient.setLightState(id: lightId, on: on)
    }

    /// Set device brightness (0-100)
    func setDeviceBrightness(device: SmartDevice, brightness: Int) async throws {
        switch device.type {
        case .light:
            try await setHueBrightness(device: device, brightness: brightness)
        default:
            throw DeviceError.unsupportedType
        }
    }

    private func setHueBrightness(device: SmartDevice, brightness: Int) async throws {
        let components = device.apiEndpoint.components(separatedBy: "/")
        guard components.count >= 2,
              let bridgeIP = components.first,
              let lightId = components.last else {
            throw DeviceError.invalidEndpoint
        }

        // Convert 0-100 to Hue's 0-254 range
        let hueBrightness = Int((Double(brightness) / 100.0) * 254.0)

        hueClient.configure(bridgeIP: bridgeIP, username: device.authToken)
        try await hueClient.setLightBrightness(id: lightId, brightness: hueBrightness)
    }

    /// Gradually dim device over duration
    func graduallyDimDevice(device: SmartDevice, targetBrightness: Int, durationSeconds: Int) async throws {
        switch device.type {
        case .light:
            try await graduallyDimHue(device: device, targetBrightness: targetBrightness, durationSeconds: durationSeconds)
        default:
            throw DeviceError.unsupportedType
        }
    }

    private func graduallyDimHue(device: SmartDevice, targetBrightness: Int, durationSeconds: Int) async throws {
        let components = device.apiEndpoint.components(separatedBy: "/")
        guard components.count >= 2,
              let bridgeIP = components.first,
              let lightId = components.last else {
            throw DeviceError.invalidEndpoint
        }

        // Convert 0-100 to Hue's 0-254 range
        let hueBrightness = Int((Double(targetBrightness) / 100.0) * 254.0)

        hueClient.configure(bridgeIP: bridgeIP, username: device.authToken)
        try await hueClient.graduallyDimLight(id: lightId, targetBrightness: hueBrightness, durationSeconds: durationSeconds)
    }

    // MARK: - Routine Execution

    /// Execute device action from routine
    func executeAction(_ action: Action) async throws {
        guard let parameters = action.parametersData,
              let deviceId = UUID(uuidString: action.targetId) else {
            throw DeviceError.invalidParameters
        }

        // Find device
        let fetchRequest: NSFetchRequest<SmartDevice> = SmartDevice.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", deviceId as CVarArg)
        fetchRequest.fetchLimit = 1

        guard let device = try context.fetch(fetchRequest).first else {
            throw DeviceError.deviceNotFound
        }

        // Execute action based on parameters
        if let on = parameters.on {
            try await setDeviceState(device: device, on: on)
        }

        if let brightness = parameters.brightness {
            try await setDeviceBrightness(device: device, brightness: brightness)
        }

        if let duration = parameters.duration {
            let targetBrightness = parameters.brightness ?? 0
            try await graduallyDimDevice(device: device, targetBrightness: targetBrightness, durationSeconds: duration)
        }
    }

    /// Execute bedtime routine on devices
    func executeBedtimeRoutine(devices: [SmartDevice], durationMinutes: Int = 30) async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            for device in devices {
                group.addTask {
                    try await self.graduallyDimDevice(
                        device: device,
                        targetBrightness: 0,
                        durationSeconds: durationMinutes * 60
                    )

                    // Wait for dimming to complete
                    try await Task.sleep(nanoseconds: UInt64(durationMinutes * 60) * 1_000_000_000)

                    // Turn off
                    try await self.setDeviceState(device: device, on: false)
                }
            }

            try await group.waitForAll()
        }
    }

    /// Execute wake-up routine on devices
    func executeWakeUpRoutine(devices: [SmartDevice], durationMinutes: Int = 15) async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            for device in devices {
                group.addTask {
                    // Turn on at minimum brightness
                    try await self.setDeviceState(device: device, on: true)
                    try await self.setDeviceBrightness(device: device, brightness: 1)

                    // Gradually brighten
                    try await self.graduallyDimDevice(
                        device: device,
                        targetBrightness: 80,
                        durationSeconds: durationMinutes * 60
                    )
                }
            }

            try await group.waitForAll()
        }
    }

    // MARK: - Discovery

    /// Discover Philips Hue bridges on network
    func discoverHueBridges() async throws -> [HueBridge] {
        return try await PhilipsHueClient.discoverBridges()
    }

    /// Setup Philips Hue device
    func setupHueDevice(bridge: HueBridge, deviceName: String = "Nocturna") async throws -> SmartDevice {
        // Create user on bridge
        let username = try await PhilipsHueClient.createUser(
            bridgeIP: bridge.internalipaddress,
            deviceName: deviceName
        )

        // Get lights
        hueClient.configure(bridgeIP: bridge.internalipaddress, username: username)
        let lights = try await hueClient.getLights()

        // For now, add the first light (in real app, let user choose)
        guard let (lightId, light) = lights.first else {
            throw DeviceError.noDevicesFound
        }

        let endpoint = "\(bridge.internalipaddress)/\(lightId)"

        return try addDevice(
            name: light.name,
            type: "philips_hue",
            apiEndpoint: endpoint,
            authToken: username
        )
    }
}

// MARK: - Device Error

enum DeviceError: Error, LocalizedError {
    case unsupportedType
    case invalidEndpoint
    case invalidParameters
    case deviceNotFound
    case noDevicesFound
    case connectionFailed
    case controlFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedType:
            return "Unsupported device type"
        case .invalidEndpoint:
            return "Invalid device endpoint"
        case .invalidParameters:
            return "Invalid action parameters"
        case .deviceNotFound:
            return "Device not found"
        case .noDevicesFound:
            return "No devices found on network"
        case .connectionFailed:
            return "Failed to connect to device"
        case .controlFailed:
            return "Failed to control device"
        }
    }
}
