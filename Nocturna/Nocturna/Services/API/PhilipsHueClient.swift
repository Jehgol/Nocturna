import Foundation

/// Client for interacting with Philips Hue smart lights
class PhilipsHueClient {
    private let apiClient = APIClient.shared
    private var bridgeIP: String?
    private var username: String?

    // MARK: - Configuration

    func configure(bridgeIP: String, username: String) {
        self.bridgeIP = bridgeIP
        self.username = username
    }

    private func baseURL() throws -> URL {
        guard let bridgeIP = bridgeIP, let username = username else {
            throw APIError.unauthorized
        }
        guard let url = URL(string: "http://\(bridgeIP)/api/\(username)") else {
            throw APIError.invalidURL
        }
        return url
    }

    // MARK: - Lights

    /// Get all lights
    func getLights() async throws -> [String: HueLight] {
        let url = try baseURL().appendingPathComponent("lights")
        return try await apiClient.get(url: url)
    }

    /// Get specific light
    func getLight(id: String) async throws -> HueLight {
        let url = try baseURL().appendingPathComponent("lights/\(id)")
        return try await apiClient.get(url: url)
    }

    /// Turn light on/off
    func setLightState(id: String, on: Bool) async throws {
        let url = try baseURL().appendingPathComponent("lights/\(id)/state")
        let body = ["on": on]
        let data = try JSONEncoder().encode(body)

        try await apiClient.request(
            url: url,
            method: "PUT",
            body: data
        )
    }

    /// Set light brightness (0-254)
    func setLightBrightness(id: String, brightness: Int) async throws {
        let url = try baseURL().appendingPathComponent("lights/\(id)/state")
        let clampedBrightness = max(0, min(254, brightness))
        let body = ["bri": clampedBrightness]
        let data = try JSONEncoder().encode(body)

        try await apiClient.request(
            url: url,
            method: "PUT",
            body: data
        )
    }

    /// Set light color temperature (153-500 mireds)
    func setLightColorTemperature(id: String, temperature: Int) async throws {
        let url = try baseURL().appendingPathComponent("lights/\(id)/state")
        let clampedTemp = max(153, min(500, temperature))
        let body = ["ct": clampedTemp]
        let data = try JSONEncoder().encode(body)

        try await apiClient.request(
            url: url,
            method: "PUT",
            body: data
        )
    }

    /// Set light RGB color
    func setLightColor(id: String, hue: Int, saturation: Int) async throws {
        let url = try baseURL().appendingPathComponent("lights/\(id)/state")
        let clampedHue = max(0, min(65535, hue))
        let clampedSat = max(0, min(254, saturation))
        let body = ["hue": clampedHue, "sat": clampedSat]
        let data = try JSONEncoder().encode(body)

        try await apiClient.request(
            url: url,
            method: "PUT",
            body: data
        )
    }

    /// Gradually dim light over duration
    func graduallyDimLight(id: String, targetBrightness: Int, durationSeconds: Int) async throws {
        let url = try baseURL().appendingPathComponent("lights/\(id)/state")
        let clampedBrightness = max(0, min(254, targetBrightness))
        let body = [
            "bri": clampedBrightness,
            "transitiontime": durationSeconds * 10 // Hue uses deciseconds
        ]
        let data = try JSONEncoder().encode(body)

        try await apiClient.request(
            url: url,
            method: "PUT",
            body: data
        )
    }

    /// Turn off light gradually (for bedtime routines)
    func graduallyTurnOff(id: String, durationSeconds: Int) async throws {
        // First dim to very low
        try await graduallyDimLight(id: id, targetBrightness: 1, durationSeconds: durationSeconds)

        // Wait for dimming to complete
        try await Task.sleep(nanoseconds: UInt64(durationSeconds) * 1_000_000_000)

        // Then turn off
        try await setLightState(id: id, on: false)
    }

    /// Turn on light gradually (for wake-up routines)
    func graduallyTurnOn(id: String, targetBrightness: Int = 200, durationSeconds: Int) async throws {
        // Turn on at minimum brightness first
        let url = try baseURL().appendingPathComponent("lights/\(id)/state")
        let initialBody: [String: Any] = ["on": true, "bri": 1]
        let initialData = try JSONSerialization.data(withJSONObject: initialBody)
        try await apiClient.request(url: url, method: "PUT", body: initialData)

        // Then gradually brighten
        try await graduallyDimLight(id: id, targetBrightness: targetBrightness, durationSeconds: durationSeconds)
    }

    // MARK: - Groups

    /// Get all groups
    func getGroups() async throws -> [String: HueGroup] {
        let url = try baseURL().appendingPathComponent("groups")
        return try await apiClient.get(url: url)
    }

    /// Set group state (control multiple lights)
    func setGroupState(id: String, on: Bool) async throws {
        let url = try baseURL().appendingPathComponent("groups/\(id)/action")
        let body = ["on": on]
        let data = try JSONEncoder().encode(body)

        try await apiClient.request(
            url: url,
            method: "PUT",
            body: data
        )
    }

    /// Set all lights in a room
    func setRoomState(roomId: String, on: Bool, brightness: Int? = nil) async throws {
        let url = try baseURL().appendingPathComponent("groups/\(roomId)/action")

        var body: [String: Any] = ["on": on]
        if let brightness = brightness {
            body["bri"] = max(0, min(254, brightness))
        }

        let data = try JSONSerialization.data(withJSONObject: body)

        try await apiClient.request(
            url: url,
            method: "PUT",
            body: data
        )
    }

    // MARK: - Bridge Discovery

    /// Discover Hue bridges on local network
    static func discoverBridges() async throws -> [HueBridge] {
        let url = URL(string: "https://discovery.meethue.com/")!
        return try await APIClient.shared.get(url: url)
    }

    /// Create a new user on the bridge (requires button press)
    static func createUser(bridgeIP: String, deviceName: String = "Nocturna") async throws -> String {
        guard let url = URL(string: "http://\(bridgeIP)/api") else {
            throw APIError.invalidURL
        }

        let body = ["devicetype": "nocturna#\(deviceName)"]

        // This will fail if link button not pressed
        let response: [HueRegistrationResponse] = try await APIClient.shared.post(
            url: url,
            body: body,
            headers: nil
        )

        if let success = response.first?.success {
            return success.username
        } else if let error = response.first?.error {
            throw HueError.authenticationRequired(message: error.description)
        } else {
            throw APIError.unknown
        }
    }
}

// MARK: - Hue Models

struct HueLight: Codable {
    let name: String
    let state: HueLightState
    let type: String
    let modelid: String
    let uniqueid: String
    let swversion: String
}

struct HueLightState: Codable {
    let on: Bool
    let bri: Int?          // Brightness (0-254)
    let hue: Int?          // Hue (0-65535)
    let sat: Int?          // Saturation (0-254)
    let ct: Int?           // Color temperature (153-500)
    let reachable: Bool
}

struct HueGroup: Codable {
    let name: String
    let lights: [String]
    let type: String
    let action: HueLightState
}

struct HueBridge: Codable {
    let id: String
    let internalipaddress: String
}

struct HueRegistrationResponse: Codable {
    let success: HueSuccess?
    let error: HueErrorResponse?
}

struct HueSuccess: Codable {
    let username: String
}

struct HueErrorResponse: Codable {
    let type: Int
    let address: String
    let description: String
}

enum HueError: Error, LocalizedError {
    case authenticationRequired(message: String)
    case bridgeNotFound
    case lightNotReachable

    var errorDescription: String? {
        switch self {
        case .authenticationRequired(let message):
            return "Authentication required: \(message)"
        case .bridgeNotFound:
            return "Hue bridge not found on network"
        case .lightNotReachable:
            return "Light is not reachable"
        }
    }
}

// MARK: - Convenience Extensions

extension PhilipsHueClient {
    /// Execute a bedtime routine (gradually dim and turn off lights)
    func executeBedtimeRoutine(lightIds: [String], durationMinutes: Int = 30) async throws {
        let durationSeconds = durationMinutes * 60

        // Gradually dim all lights
        try await withThrowingTaskGroup(of: Void.self) { group in
            for lightId in lightIds {
                group.addTask {
                    try await self.graduallyTurnOff(id: lightId, durationSeconds: durationSeconds)
                }
            }

            try await group.waitForAll()
        }
    }

    /// Execute a wake-up routine (gradually brighten lights)
    func executeWakeUpRoutine(lightIds: [String], durationMinutes: Int = 15) async throws {
        let durationSeconds = durationMinutes * 60

        // Gradually brighten all lights
        try await withThrowingTaskGroup(of: Void.self) { group in
            for lightId in lightIds {
                group.addTask {
                    try await self.graduallyTurnOn(id: lightId, targetBrightness: 200, durationSeconds: durationSeconds)
                }
            }

            try await group.waitForAll()
        }
    }

    /// Set a relaxing evening scene
    func setEveningScene(lightIds: [String]) async throws {
        // Warm, dim lighting
        try await withThrowingTaskGroup(of: Void.self) { group in
            for lightId in lightIds {
                group.addTask {
                    try await self.setLightState(id: lightId, on: true)
                    try await self.setLightBrightness(id: lightId, brightness: 100)
                    try await self.setLightColorTemperature(id: lightId, temperature: 450) // Warm
                }
            }

            try await group.waitForAll()
        }
    }

    /// Set an energizing morning scene
    func setMorningScene(lightIds: [String]) async throws {
        // Cool, bright lighting
        try await withThrowingTaskGroup(of: Void.self) { group in
            for lightId in lightIds {
                group.addTask {
                    try await self.setLightState(id: lightId, on: true)
                    try await self.setLightBrightness(id: lightId, brightness: 220)
                    try await self.setLightColorTemperature(id: lightId, temperature: 250) // Cool
                }
            }

            try await group.waitForAll()
        }
    }
}
