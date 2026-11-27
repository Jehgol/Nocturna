import Foundation
import CoreLocation
import Combine
import UserNotifications
import UIKit

/// Service for managing location-based triggers and geofencing
class LocationService: NSObject, ObservableObject {
    static let shared = LocationService()

    // MARK: - Published Properties

    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var isAuthorized: Bool = false
    @Published var currentLocation: CLLocation?
    @Published var monitoredRegions: Set<CLRegion> = []
    @Published var lastError: Error?

    // MARK: - Private Properties

    private let locationManager = CLLocationManager()
    private var routineRegions: [UUID: CLCircularRegion] = [:]

    // MARK: - Initialization

    private override init() {
        super.init()
        setupLocationManager()
        checkAuthorizationStatus()
    }

    private func setupLocationManager() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        locationManager.distanceFilter = 50 // meters
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false
    }

    // MARK: - Authorization

    func requestAuthorization() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            locationManager.requestAlwaysAuthorization()
        case .authorizedAlways:
            // Already have full access
            break
        default:
            // Restricted or denied
            lastError = LocationError.authorizationDenied
        }
    }

    func checkAuthorizationStatus() {
        let status = locationManager.authorizationStatus
        authorizationStatus = status
        isAuthorized = status == .authorizedAlways || status == .authorizedWhenInUse
    }

    // MARK: - Location Tracking

    func startUpdatingLocation() {
        guard isAuthorized else {
            lastError = LocationError.notAuthorized
            return
        }

        locationManager.startUpdatingLocation()
    }

    func stopUpdatingLocation() {
        locationManager.stopUpdatingLocation()
    }

    // MARK: - Geofencing

    /// Add geofence for a routine
    func addGeofence(for routine: Routine) throws {
        guard isAuthorized else {
            throw LocationError.notAuthorized
        }

        guard let triggerData = routine.triggerData,
              let latitude = triggerData.latitude,
              let longitude = triggerData.longitude,
              let radius = triggerData.radius else {
            throw LocationError.invalidTriggerData
        }

        // Validate radius (iOS allows 1m - 400m for accuracy)
        guard radius >= 1 && radius <= 400 else {
            throw LocationError.invalidRadius
        }

        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)

        // Check if coordinate is valid
        guard CLLocationCoordinate2DIsValid(coordinate) else {
            throw LocationError.invalidCoordinates
        }

        // Create region
        let region = CLCircularRegion(
            center: coordinate,
            radius: radius,
            identifier: routine.id.uuidString
        )

        region.notifyOnEntry = true
        region.notifyOnExit = false // Only trigger on entry

        // Start monitoring
        locationManager.startMonitoring(for: region)

        // Store region
        routineRegions[routine.id] = region
        updateMonitoredRegions()

        print("Started monitoring geofence for routine: \(routine.name)")
    }

    /// Remove geofence for a routine
    func removeGeofence(for routine: Routine) {
        guard let region = routineRegions[routine.id] else { return }

        locationManager.stopMonitoring(for: region)
        routineRegions.removeValue(forKey: routine.id)
        updateMonitoredRegions()

        print("Stopped monitoring geofence for routine: \(routine.name)")
    }

    /// Remove all geofences
    func removeAllGeofences() {
        for region in locationManager.monitoredRegions {
            locationManager.stopMonitoring(for: region)
        }

        routineRegions.removeAll()
        updateMonitoredRegions()
    }

    private func updateMonitoredRegions() {
        monitoredRegions = Set(locationManager.monitoredRegions)
    }

    // MARK: - Geofence Status

    func isMonitoring(routine: Routine) -> Bool {
        return routineRegions[routine.id] != nil
    }

    func getMonitoredRoutineIds() -> [UUID] {
        return Array(routineRegions.keys)
    }

    // MARK: - Distance Calculation

    func distanceToRoutine(_ routine: Routine) -> CLLocationDistance? {
        guard let currentLocation = currentLocation,
              let triggerData = routine.triggerData,
              let latitude = triggerData.latitude,
              let longitude = triggerData.longitude else {
            return nil
        }

        let routineLocation = CLLocation(latitude: latitude, longitude: longitude)
        return currentLocation.distance(from: routineLocation)
    }

    func isWithinRadius(of routine: Routine) -> Bool {
        guard let distance = distanceToRoutine(routine),
              let radius = routine.triggerData?.radius else {
            return false
        }

        return distance <= radius
    }

    // MARK: - Search Location

    /// Geocode an address to get coordinates
    func geocodeAddress(_ address: String) async throws -> CLLocationCoordinate2D {
        let geocoder = CLGeocoder()

        do {
            let placemarks = try await geocoder.geocodeAddressString(address)

            guard let location = placemarks.first?.location else {
                throw LocationError.geocodingFailed
            }

            return location.coordinate
        } catch {
            throw LocationError.geocodingFailed
        }
    }

    /// Reverse geocode coordinates to get address
    func reverseGeocodeLocation(_ coordinate: CLLocationCoordinate2D) async throws -> String {
        let geocoder = CLGeocoder()
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)

            guard let placemark = placemarks.first else {
                throw LocationError.geocodingFailed
            }

            // Format address
            var addressComponents: [String] = []

            if let name = placemark.name { addressComponents.append(name) }
            if let locality = placemark.locality { addressComponents.append(locality) }
            if let administrativeArea = placemark.administrativeArea { addressComponents.append(administrativeArea) }

            return addressComponents.joined(separator: ", ")
        } catch {
            throw LocationError.geocodingFailed
        }
    }

    // MARK: - Helper Methods

    func formatDistance(_ distance: CLLocationDistance) -> String {
        if distance < 1000 {
            return String(format: "%.0f m", distance)
        } else {
            return String(format: "%.1f km", distance / 1000.0)
        }
    }

    // MARK: - Error Handling

    func clearError() {
        lastError = nil
    }
}

// MARK: - CLLocationManagerDelegate

extension LocationService: CLLocationManagerDelegate {

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        checkAuthorizationStatus()

        // If authorized, start updating location
        if isAuthorized {
            startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }

        currentLocation = location

        // Check if we're within any monitored regions
        checkProximityToRoutines()
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        print("Entered region: \(region.identifier)")

        // Find routine with this region ID
        guard let routineId = UUID(uuidString: region.identifier) else { return }

        // Notify that routine should be triggered
        NotificationCenter.default.post(
            name: .routineShouldTrigger,
            object: nil,
            userInfo: ["routineId": routineId, "triggerType": "location"]
        )

        // Send local notification
        sendLocationTriggerNotification(routineId: routineId)
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        print("Exited region: \(region.identifier)")
    }

    func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error) {
        print("Monitoring failed for region: \(region?.identifier ?? "unknown") - \(error.localizedDescription)")
        lastError = error
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location manager failed: \(error.localizedDescription)")
        lastError = error
    }

    // MARK: - Private Helper Methods

    private func checkProximityToRoutines() {
        // Check if we're within radius of any routine
        for (routineId, region) in routineRegions {
            guard let currentLocation = currentLocation else { continue }

            let routineLocation = CLLocation(
                latitude: region.center.latitude,
                longitude: region.center.longitude
            )

            let distance = currentLocation.distance(from: routineLocation)

            if distance <= region.radius {
                print("Within radius of routine: \(routineId)")
            }
        }
    }

    private func sendLocationTriggerNotification(routineId: UUID) {
        // Send notification that routine was triggered by location
        let content = UNMutableNotificationContent()
        content.title = "Routine Triggered"
        content.body = "You've arrived at your trigger location"
        content.sound = .default
        content.userInfo = ["routineId": routineId.uuidString, "triggerType": "location"]

        let request = UNNotificationRequest(
            identifier: "location_trigger_\(routineId.uuidString)",
            content: content,
            trigger: nil // Immediate
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to send location trigger notification: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Location Error

enum LocationError: Error, LocalizedError {
    case notAuthorized
    case authorizationDenied
    case invalidTriggerData
    case invalidCoordinates
    case invalidRadius
    case geocodingFailed
    case monitoringFailed

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Location services not authorized"
        case .authorizationDenied:
            return "Location permission denied. Please enable in Settings."
        case .invalidTriggerData:
            return "Invalid location trigger data"
        case .invalidCoordinates:
            return "Invalid coordinates"
        case .invalidRadius:
            return "Radius must be between 1 and 400 meters"
        case .geocodingFailed:
            return "Failed to geocode location"
        case .monitoringFailed:
            return "Failed to monitor region"
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let routineShouldTrigger = Notification.Name("routineShouldTrigger")
    static let locationAuthorizationChanged = Notification.Name("locationAuthorizationChanged")
}

// MARK: - Location Permissions Helper

extension LocationService {
    var hasWhenInUseAuthorization: Bool {
        return authorizationStatus == .authorizedWhenInUse
    }

    var hasAlwaysAuthorization: Bool {
        return authorizationStatus == .authorizedAlways
    }

    var needsAuthorization: Bool {
        return authorizationStatus == .notDetermined
    }

    var isDenied: Bool {
        return authorizationStatus == .denied || authorizationStatus == .restricted
    }

    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
