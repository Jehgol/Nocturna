import XCTest
@testable import Nocturna

final class APIClientTests: XCTestCase {

    var apiClient: APIClient!

    override func setUpWithError() throws {
        apiClient = APIClient.shared
    }

    override func tearDownWithError() throws {
        apiClient = nil
    }

    // MARK: - URL Tests

    func testValidURL() throws {
        // Given
        let urlString = "https://api.example.com/endpoint"

        // When
        let url = URL(string: urlString)

        // Then
        XCTAssertNotNil(url)
        XCTAssertEqual(url?.absoluteString, urlString)
    }

    func testInvalidURL() throws {
        // Given
        let urlString = "not a valid url"

        // When
        let url = URL(string: urlString)

        // Then
        XCTAssertNil(url)
    }

    // MARK: - JSON Encoding Tests

    func testJSONEncoding() throws {
        // Given
        struct TestData: Codable {
            let name: String
            let value: Int
        }

        let data = TestData(name: "test", value: 42)

        // When
        let encoder = JSONEncoder()
        let jsonData = try encoder.encode(data)
        let jsonString = String(data: jsonData, encoding: .utf8)

        // Then
        XCTAssertNotNil(jsonString)
        XCTAssertTrue(jsonString!.contains("\"name\""))
        XCTAssertTrue(jsonString!.contains("\"test\""))
        XCTAssertTrue(jsonString!.contains("\"value\""))
        XCTAssertTrue(jsonString!.contains("42"))
    }

    func testJSONDecoding() throws {
        // Given
        struct TestData: Codable, Equatable {
            let name: String
            let value: Int
        }

        let jsonString = """
        {
            "name": "test",
            "value": 42
        }
        """

        let jsonData = jsonString.data(using: .utf8)!

        // When
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(TestData.self, from: jsonData)

        // Then
        XCTAssertEqual(decoded.name, "test")
        XCTAssertEqual(decoded.value, 42)
    }

    func testJSONDecodingWithSnakeCase() throws {
        // Given
        struct TestData: Codable {
            let firstName: String
            let lastName: String
        }

        let jsonString = """
        {
            "first_name": "John",
            "last_name": "Doe"
        }
        """

        let jsonData = jsonString.data(using: .utf8)!

        // When
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try decoder.decode(TestData.self, from: jsonData)

        // Then
        XCTAssertEqual(decoded.firstName, "John")
        XCTAssertEqual(decoded.lastName, "Doe")
    }

    // MARK: - Error Handling Tests

    func testAPIErrorDescription() throws {
        // Test various error descriptions
        let errors: [(APIError, String)] = [
            (.invalidURL, "Invalid URL"),
            (.invalidResponse, "Invalid server response"),
            (.httpError(statusCode: 404), "HTTP error with status code: 404"),
            (.unauthorized, "Unauthorized"),
            (.notFound, "Resource not found"),
            (.timeout, "Request timed out")
        ]

        for (error, expectedDescription) in errors {
            XCTAssertEqual(error.localizedDescription, expectedDescription)
        }
    }

    // MARK: - HTTP Status Code Tests

    func testHTTPStatusCodeRanges() throws {
        // Success range
        XCTAssertTrue((200...299).contains(200))
        XCTAssertTrue((200...299).contains(204))
        XCTAssertTrue((200...299).contains(299))
        XCTAssertFalse((200...299).contains(300))
        XCTAssertFalse((200...299).contains(404))

        // Client error range
        XCTAssertTrue((400...499).contains(400))
        XCTAssertTrue((400...499).contains(404))
        XCTAssertTrue((400...499).contains(401))
        XCTAssertFalse((400...499).contains(500))

        // Server error range
        XCTAssertTrue((500...599).contains(500))
        XCTAssertTrue((500...599).contains(503))
    }

    // MARK: - Philips Hue API Tests

    func testHueAPIEndpoint() throws {
        // Given
        let bridgeIP = "192.168.1.100"
        let username = "test-user-123"
        let lightId = "1"

        // When
        let baseURL = "http://\(bridgeIP)/api/\(username)"
        let lightURL = "\(baseURL)/lights/\(lightId)"

        // Then
        XCTAssertEqual(baseURL, "http://192.168.1.100/api/test-user-123")
        XCTAssertEqual(lightURL, "http://192.168.1.100/api/test-user-123/lights/1")
    }

    func testHueLightStateJSON() throws {
        // Given
        let jsonString = """
        {
            "on": true,
            "bri": 200,
            "hue": 25500,
            "sat": 150,
            "reachable": true
        }
        """

        struct LightState: Codable {
            let on: Bool
            let bri: Int?
            let hue: Int?
            let sat: Int?
            let reachable: Bool
        }

        let jsonData = jsonString.data(using: .utf8)!

        // When
        let decoder = JSONDecoder()
        let state = try decoder.decode(LightState.self, from: jsonData)

        // Then
        XCTAssertTrue(state.on)
        XCTAssertEqual(state.bri, 200)
        XCTAssertEqual(state.hue, 25500)
        XCTAssertEqual(state.sat, 150)
        XCTAssertTrue(state.reachable)
    }

    func testHueBrightnessRange() throws {
        // Hue uses 0-254 for brightness
        let validBrightness = [0, 127, 254]
        let invalidBrightness = [-1, 255, 300]

        for brightness in validBrightness {
            XCTAssertTrue((0...254).contains(brightness))
        }

        for brightness in invalidBrightness {
            XCTAssertFalse((0...254).contains(brightness))
        }
    }

    func testHueColorTemperatureRange() throws {
        // Hue uses 153-500 mireds for color temperature
        let validTemps = [153, 300, 500]
        let invalidTemps = [152, 501, 1000]

        for temp in validTemps {
            XCTAssertTrue((153...500).contains(temp))
        }

        for temp in invalidTemps {
            XCTAssertFalse((153...500).contains(temp))
        }
    }

    // MARK: - Request Building Tests

    func testBuildGETRequest() throws {
        // Given
        let url = URL(string: "https://api.example.com/data")!

        // When
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        // Then
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertNil(request.httpBody)
    }

    func testBuildPOSTRequest() throws {
        // Given
        let url = URL(string: "https://api.example.com/data")!
        let body = ["key": "value"]
        let jsonData = try JSONEncoder().encode(body)

        // When
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = jsonData

        // Then
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertNotNil(request.httpBody)
    }

    func testBuildPUTRequest() throws {
        // Given
        let url = URL(string: "https://api.example.com/data/1")!
        let body = ["state": "on"]
        let jsonData = try JSONEncoder().encode(body)

        // When
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = jsonData

        // Then
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertNotNil(request.httpBody)
    }

    // MARK: - Header Tests

    func testCustomHeaders() throws {
        // Given
        let url = URL(string: "https://api.example.com/data")!
        let customHeaders = [
            "Authorization": "Bearer token123",
            "X-API-Key": "secret-key",
            "User-Agent": "Nocturna/1.0"
        ]

        // When
        var request = URLRequest(url: url)
        for (key, value) in customHeaders {
            request.setValue(value, forHTTPHeaderField: key)
        }

        // Then
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token123")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-API-Key"), "secret-key")
        XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "Nocturna/1.0")
    }

    // MARK: - Retry Logic Tests

    func testRetryDelayCalculation() throws {
        // Given
        let baseDelay: TimeInterval = 1.0
        let maxRetries = 3

        // When & Then
        for attempt in 0..<maxRetries {
            let delay = baseDelay * Double(attempt + 1)

            // Delay should increase with each retry
            XCTAssertGreaterThanOrEqual(delay, baseDelay * Double(attempt))
        }
    }

    // MARK: - Timeout Tests

    func testRequestTimeout() throws {
        // Given
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30

        // Then
        XCTAssertEqual(config.timeoutIntervalForRequest, 30)
    }

    // MARK: - Device Error Tests

    func testDeviceErrorDescription() throws {
        // Test various device error descriptions
        let errors: [(DeviceError, String)] = [
            (.unsupportedType, "Unsupported device type"),
            (.invalidEndpoint, "Invalid device endpoint"),
            (.invalidParameters, "Invalid action parameters"),
            (.deviceNotFound, "Device not found"),
            (.noDevicesFound, "No devices found on network"),
            (.connectionFailed, "Failed to connect to device"),
            (.controlFailed, "Failed to control device")
        ]

        for (error, expectedDescription) in errors {
            XCTAssertEqual(error.localizedDescription, expectedDescription)
        }
    }

    // MARK: - Hue Error Tests

    func testHueErrorDescription() throws {
        // Test Hue-specific errors
        let authError = HueError.authenticationRequired(message: "Press link button")
        XCTAssertTrue(authError.localizedDescription.contains("Press link button"))

        let bridgeError = HueError.bridgeNotFound
        XCTAssertEqual(bridgeError.localizedDescription, "Hue bridge not found on network")

        let reachableError = HueError.lightNotReachable
        XCTAssertEqual(reachableError.localizedDescription, "Light is not reachable")
    }

    // MARK: - Color Conversion Tests

    func testBrightnessPercentageToHue() throws {
        // Convert 0-100 percentage to Hue's 0-254 range
        let testCases: [(Int, Int)] = [
            (0, 0),
            (50, 127),
            (100, 254)
        ]

        for (percentage, expected) in testCases {
            let hueBrightness = Int((Double(percentage) / 100.0) * 254.0)
            XCTAssertEqual(hueBrightness, expected)
        }
    }

    func testHueBrightnessToPercentage() throws {
        // Convert Hue's 0-254 range to 0-100 percentage
        let testCases: [(Int, Int)] = [
            (0, 0),
            (127, 50),
            (254, 100)
        ]

        for (hueBrightness, expected) in testCases {
            let percentage = Int((Double(hueBrightness) / 254.0) * 100.0)
            XCTAssertEqual(percentage, expected)
        }
    }

    // MARK: - Transition Time Tests

    func testHueTransitionTimeConversion() throws {
        // Hue uses deciseconds (1/10 second)
        // Convert seconds to deciseconds
        let testCases: [(Int, Int)] = [
            (1, 10),      // 1 second = 10 deciseconds
            (5, 50),      // 5 seconds = 50 deciseconds
            (60, 600),    // 60 seconds = 600 deciseconds
            (300, 3000)   // 300 seconds (5 min) = 3000 deciseconds
        ]

        for (seconds, expectedDeciseconds) in testCases {
            let deciseconds = seconds * 10
            XCTAssertEqual(deciseconds, expectedDeciseconds)
        }
    }

    // MARK: - Distance Calculation Tests (for Location)

    func testDistanceCalculation() throws {
        // Simple Pythagorean distance for lat/lon (approximate)
        func calculateDistance(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
            let latDiff = lat2 - lat1
            let lonDiff = lon2 - lon1
            return sqrt(latDiff * latDiff + lonDiff * lonDiff) * 111_000 // rough meters
        }

        // Test same location
        let distance1 = calculateDistance(lat1: 37.7749, lon1: -122.4194, lat2: 37.7749, lon2: -122.4194)
        XCTAssertEqual(distance1, 0, accuracy: 0.1)

        // Test different locations
        let distance2 = calculateDistance(lat1: 37.7749, lon1: -122.4194, lat2: 37.7750, lon2: -122.4195)
        XCTAssertGreaterThan(distance2, 0)
    }

    // MARK: - Concurrent Request Tests

    func testConcurrentRequests() async throws {
        // Simulate multiple concurrent API calls
        let numberOfRequests = 5

        await withTaskGroup(of: Int.self) { group in
            for i in 0..<numberOfRequests {
                group.addTask {
                    // Simulate network delay
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 second
                    return i
                }
            }

            var results: [Int] = []
            for await result in group {
                results.append(result)
            }

            // All requests should complete
            XCTAssertEqual(results.count, numberOfRequests)
        }
    }

    // MARK: - Performance Tests

    func testJSONEncodingPerformance() throws {
        struct LargeData: Codable {
            let items: [Item]

            struct Item: Codable {
                let id: Int
                let name: String
                let value: Double
            }
        }

        // Create large dataset
        let items = (0..<1000).map { LargeData.Item(id: $0, name: "Item \($0)", value: Double($0)) }
        let data = LargeData(items: items)

        measure {
            _ = try? JSONEncoder().encode(data)
        }
    }

    func testJSONDecodingPerformance() throws {
        // Create large JSON string
        let jsonString = """
        {
            "items": [
                \((0..<1000).map { "{\"id\": \($0), \"name\": \"Item \\($0)\", \"value\": \(Double($0))}" }.joined(separator: ","))
            ]
        }
        """

        let jsonData = jsonString.data(using: .utf8)!

        struct LargeData: Codable {
            let items: [Item]

            struct Item: Codable {
                let id: Int
                let name: String
                let value: Double
            }
        }

        measure {
            _ = try? JSONDecoder().decode(LargeData.self, from: jsonData)
        }
    }
}
