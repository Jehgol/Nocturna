import Foundation
import FamilyControls

// MARK: - App Blocking Integration (iOS 16+)

@available(iOS 16.0, *)
extension FocusViewModel {

    /// Start focus mode with Family Controls app blocking
    func startFocusModeWithBlocking(
        duration: Int,
        blockedApps: FamilyActivitySelection
    ) -> FocusSession {
        // Convert FamilyActivitySelection to blocked app tokens
        let appTokens = blockedApps.applicationTokens

        // Create focus session with blocked apps
        // Note: Store tokens as Data in Core Data if needed
        let session = startFocusMode(duration: duration, blockedApps: [])

        // Start Family Controls blocking
        Task {
            do {
                try await AppBlockingService.shared.ensureAuthorized()
                try AppBlockingService.shared.startBlocking(
                    apps: appTokens,
                    duration: TimeInterval(duration)
                )
                print("Started Family Controls app blocking")
            } catch {
                print("Failed to start app blocking: \(error)")
                await MainActor.run {
                    self.errorMessage = "Failed to block apps: \(error.localizedDescription)"
                }
            }
        }

        return session
    }

    /// Stop focus mode and remove app blocking
    func stopFocusModeWithBlocking() {
        // Stop Family Controls blocking
        AppBlockingService.shared.stopBlocking()

        // Stop focus session
        stopFocusMode()
    }

    /// Extend focus session and app blocking duration
    func extendFocusWithBlocking(by seconds: Int) {
        // Extend app blocking
        do {
            try AppBlockingService.shared.extendBlocking(by: seconds)
        } catch {
            print("Failed to extend app blocking: \(error)")
        }

        // Extend session
        extendFocusMode(by: seconds)
    }
}

// MARK: - App Blocking Status

extension FocusViewModel {

    /// Check if app blocking is available on this device
    var isAppBlockingAvailable: Bool {
        if #available(iOS 16.0, *) {
            return AppBlockingService.shared.isSupported
        }
        return false
    }

    /// Check if app blocking is authorized
    var isAppBlockingAuthorized: Bool {
        if #available(iOS 16.0, *) {
            return AppBlockingService.shared.isAuthorized
        }
        return false
    }

    /// Request app blocking authorization
    func requestAppBlockingAuthorization() async throws {
        if #available(iOS 16.0, *) {
            try await AppBlockingService.shared.requestAuthorization()
        } else {
            throw AppBlockingError.notAuthorized
        }
    }

    /// Get count of currently blocked apps from Family Controls
    var familyControlsBlockedCount: Int {
        if #available(iOS 16.0, *) {
            return AppBlockingService.shared.blockedAppsCount()
        }
        return 0
    }
}

// MARK: - Fallback for Older iOS Versions

extension FocusViewModel {

    /// Start focus mode with bundle ID based blocking (fallback for iOS 15)
    func startFocusModeWithBundleIds(duration: Int, blockedAppIds: [String]) -> FocusSession {
        // Use existing implementation with bundle IDs
        return startFocusMode(duration: duration, blockedApps: blockedAppIds)
    }

    /// Check if Family Controls is available
    var hasFamilyControls: Bool {
        if #available(iOS 16.0, *) {
            return true
        }
        return false
    }

    /// Get appropriate app selection interface
    func shouldUseFamilyActivityPicker() -> Bool {
        if #available(iOS 16.0, *) {
            return AppBlockingService.shared.isAuthorized
        }
        return false
    }
}
