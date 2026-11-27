import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import Combine
import UIKit

/// Service for blocking apps during focus sessions using Family Controls framework
@available(iOS 16.0, *)
class AppBlockingService: ObservableObject {
    static let shared = AppBlockingService()

    // MARK: - Published Properties

    @Published var authorizationStatus: AuthorizationStatus = .notDetermined
    @Published var isAuthorized: Bool = false
    @Published var blockedApps: Set<ApplicationToken> = []
    @Published var lastError: Error?

    // MARK: - Private Properties

    private let authorizationCenter = AuthorizationCenter.shared
    private let store = ManagedSettingsStore()
    private let deviceActivityCenter = DeviceActivityCenter()

    // MARK: - Initialization

    private init() {
        checkAuthorizationStatus()
    }

    // MARK: - Authorization

    func requestAuthorization() async throws {
        do {
            try await authorizationCenter.requestAuthorization(for: .individual)

            await MainActor.run {
                checkAuthorizationStatus()
            }
        } catch {
            await MainActor.run {
                lastError = AppBlockingError.authorizationFailed
            }
            throw AppBlockingError.authorizationFailed
        }
    }

    func checkAuthorizationStatus() {
        let status = authorizationCenter.authorizationStatus
        authorizationStatus = status
        isAuthorized = status == .approved
    }

    // MARK: - App Selection

    /// Present Family Activity Picker to select apps to block
    /// Note: This needs to be called from a View using FamilyActivityPicker
    func setBlockedApplications(_ selection: FamilyActivitySelection) {
        blockedApps = selection.applicationTokens

        // Update managed settings store
        updateBlockedApps()
    }

    private func updateBlockedApps() {
        // Shield selected applications
        store.shield.applications = blockedApps.isEmpty ? nil : blockedApps

        // Shield app categories if needed
        // store.shield.applicationCategories = ...
    }

    // MARK: - Focus Mode Integration

    /// Start blocking apps for a focus session
    func startBlocking(apps: Set<ApplicationToken>, duration: TimeInterval) throws {
        guard isAuthorized else {
            throw AppBlockingError.notAuthorized
        }

        // Store apps to block
        blockedApps = apps

        // Configure shield
        configureShield(enabled: true)

        // Create device activity schedule
        let schedule = createDeviceActivitySchedule(duration: duration)

        // Start monitoring
        do {
            try deviceActivityCenter.startMonitoring(
                .focusMode,
                during: schedule
            )

            print("Started app blocking for \(apps.count) apps")
        } catch {
            print("Failed to start monitoring: \(error)")
            throw AppBlockingError.monitoringFailed
        }
    }

    /// Stop blocking apps (end focus session)
    func stopBlocking() {
        // Remove shield
        configureShield(enabled: false)

        // Stop monitoring
        deviceActivityCenter.stopMonitoring([.focusMode])

        // Clear blocked apps
        blockedApps.removeAll()

        print("Stopped app blocking")
    }

    // MARK: - Shield Configuration

    private func configureShield(enabled: Bool) {
        if enabled {
            // Enable shield for selected apps
            store.shield.applications = blockedApps.isEmpty ? nil : blockedApps

            // Configure shield appearance
            store.shield.applicationCategories = .none as ShieldSettings.ActivityCategoryPolicy<Application>?

            // Additional shield settings
            store.application.denyAppInstallation = false
            store.application.denyAppRemoval = false

        } else {
            // Disable all shields
            store.shield.applications = nil
            store.shield.applicationCategories = .none as ShieldSettings.ActivityCategoryPolicy<Application>?
            store.shield.webDomains = nil
        }
    }

    // MARK: - Device Activity Schedule

    private func createDeviceActivitySchedule(duration: TimeInterval) -> DeviceActivitySchedule {
        let startTime = Date()
        let endTime = startTime.addingTimeInterval(duration)

        let startComponents = Calendar.current.dateComponents(
            [.hour, .minute, .second],
            from: startTime
        )

        let endComponents = Calendar.current.dateComponents(
            [.hour, .minute, .second],
            from: endTime
        )

        return DeviceActivitySchedule(
            intervalStart: DateComponents(
                hour: startComponents.hour,
                minute: startComponents.minute,
                second: startComponents.second
            ),
            intervalEnd: DateComponents(
                hour: endComponents.hour,
                minute: endComponents.minute,
                second: endComponents.second
            ),
            repeats: false
        )
    }

    // MARK: - App Information

    /// Get display name for an application token (if available)
    func getAppName(for token: ApplicationToken) -> String? {
        // Note: App names are not directly accessible for privacy reasons
        // This would need to be implemented via FamilyActivityPicker label
        return nil
    }

    /// Check if a specific app is currently blocked
    func isAppBlocked(_ token: ApplicationToken) -> Bool {
        return blockedApps.contains(token)
    }

    /// Get count of currently blocked apps
    func blockedAppsCount() -> Int {
        return blockedApps.count
    }

    // MARK: - Shield Customization

    func configureShieldAppearance(
        backgroundColor: UIColor = .systemPurple,
        title: String = "Focus Mode Active",
        message: String = "This app is blocked during your focus session"
    ) {
        // Configure custom shield appearance
        // Note: Full customization requires implementing ShieldConfigurationProvider
    }

    // MARK: - Statistics

    /// Get total time apps have been blocked today
    func getBlockedTimeToday() -> TimeInterval {
        // This would integrate with DeviceActivityMonitor to track time
        // For now, return 0
        return 0
    }

    /// Get number of times user attempted to open blocked app
    func getBlockedAppAttempts() -> Int {
        // This would integrate with DeviceActivityMonitor to track attempts
        return 0
    }

    // MARK: - Error Handling

    func clearError() {
        lastError = nil
    }
}

// MARK: - Device Activity Name Extension

@available(iOS 16.0, *)
extension DeviceActivityName {
    static let focusMode = Self("focusMode")
}

// MARK: - App Blocking Error

enum AppBlockingError: Error, LocalizedError {
    case notAuthorized
    case authorizationFailed
    case monitoringFailed
    case invalidDuration
    case noAppsSelected

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Screen Time authorization required. Please grant permission in Settings."
        case .authorizationFailed:
            return "Failed to obtain Screen Time authorization"
        case .monitoringFailed:
            return "Failed to start app blocking"
        case .invalidDuration:
            return "Invalid focus session duration"
        case .noAppsSelected:
            return "No apps selected to block"
        }
    }
}

// MARK: - Helper Extensions (iOS 16+ only)

@available(iOS 16.0, *)
extension AppBlockingService {

    /// Request authorization if needed
    func ensureAuthorized() async throws {
        if !isAuthorized {
            try await requestAuthorization()
        }
    }

    /// Quick check if blocking is supported on this device
    var isSupported: Bool {
        return true // Family Controls is available on iOS 16+
    }

    /// Get authorization status string for UI
    var authorizationStatusString: String {
        switch authorizationStatus {
        case .notDetermined:
            return "Not Determined"
        case .denied:
            return "Denied"
        case .approved:
            return "Approved"
        @unknown default:
            return "Unknown"
        }
    }
}

// MARK: - Integration with Focus Session

@available(iOS 16.0, *)
extension AppBlockingService {

    /// Start blocking for a focus session
    func startFocusBlocking(session: FocusSession) throws {
        // Get blocked apps from session
        // Note: This assumes session stores ApplicationTokens
        // You may need to convert bundle IDs to tokens

        guard !blockedApps.isEmpty else {
            throw AppBlockingError.noAppsSelected
        }

        let duration = TimeInterval(session.duration)

        guard duration > 0 else {
            throw AppBlockingError.invalidDuration
        }

        try startBlocking(apps: blockedApps, duration: duration)
    }

    /// Extend blocking duration
    func extendBlocking(by seconds: Int) throws {
        // Stop current monitoring
        deviceActivityCenter.stopMonitoring([.focusMode])

        // Create new schedule with extended time
        let newDuration = TimeInterval(seconds)
        let schedule = createDeviceActivitySchedule(duration: newDuration)

        // Restart monitoring with new schedule
        try deviceActivityCenter.startMonitoring(.focusMode, during: schedule)

        print("Extended app blocking by \(seconds) seconds")
    }
}

// MARK: - Fallback for iOS 15 and earlier

/// Fallback implementation for devices that don't support Family Controls
class AppBlockingServiceFallback: ObservableObject {
    static let shared = AppBlockingServiceFallback()

    @Published var isAuthorized: Bool = false
    @Published var blockedApps: [String] = []

    func requestAuthorization() async throws {
        throw AppBlockingError.notAuthorized
    }

    func startBlocking(apps: [String], duration: TimeInterval) throws {
        // Log that app blocking is not available
        print("App blocking not available on iOS 15 and earlier")
        throw AppBlockingError.notAuthorized
    }

    func stopBlocking() {
        // No-op
    }

    func isAppBlocked(_ bundleId: String) -> Bool {
        return blockedApps.contains(bundleId)
    }
}
