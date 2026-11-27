import Foundation
import Intents

/// Service for managing Siri Shortcuts and donating user activities
class ShortcutsService {
    static let shared = ShortcutsService()

    private init() {}

    // MARK: - Donate Shortcuts

    /// Donate a "Start Focus Mode" shortcut
    func donateStartFocus(duration: Int) {
        let intent = StartFocusIntent()
        intent.duration = NSNumber(value: duration)
        intent.suggestedInvocationPhrase = "Start my focus mode"

        let interaction = INInteraction(intent: intent, response: nil)
        interaction.donate { error in
            if let error = error {
                print("Failed to donate Start Focus intent: \(error.localizedDescription)")
            } else {
                print("Successfully donated Start Focus intent")
            }
        }
    }

    /// Donate a "Start Routine" shortcut
    func donateStartRoutine(routineName: String) {
        let intent = StartRoutineIntent()
        intent.routineName = routineName
        intent.suggestedInvocationPhrase = "Start my \(routineName) routine"

        let interaction = INInteraction(intent: intent, response: nil)
        interaction.donate { error in
            if let error = error {
                print("Failed to donate Start Routine intent: \(error.localizedDescription)")
            } else {
                print("Successfully donated Start Routine intent")
            }
        }
    }

    /// Donate a "Query Routine" shortcut
    func donateQueryRoutine() {
        let intent = QueryRoutineIntent()
        intent.suggestedInvocationPhrase = "What's my next routine?"

        let interaction = INInteraction(intent: intent, response: nil)
        interaction.donate { error in
            if let error = error {
                print("Failed to donate Query Routine intent: \(error.localizedDescription)")
            } else {
                print("Successfully donated Query Routine intent")
            }
        }
    }

    // MARK: - Delete Shortcuts

    /// Delete all donated shortcuts
    func deleteAllDonatedShortcuts() {
        INInteraction.deleteAll { error in
            if let error = error {
                print("Failed to delete shortcuts: \(error.localizedDescription)")
            } else {
                print("Successfully deleted all shortcuts")
            }
        }
    }

    /// Delete shortcuts for a specific routine
    func deleteRoutineShortcut(routineName: String) {
        INInteraction.delete(with: ["routine_\(routineName)"]) { error in
            if let error = error {
                print("Failed to delete routine shortcut: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Suggested Shortcuts

    /// Get suggested shortcuts to display in settings
    func getSuggestedShortcuts() -> [INShortcut] {
        var shortcuts: [INShortcut] = []

        // Focus mode shortcut
        let focusIntent = StartFocusIntent()
        focusIntent.duration = 60
        focusIntent.suggestedInvocationPhrase = "Start my focus mode"
        if let focusShortcut = INShortcut(intent: focusIntent) {
            shortcuts.append(focusShortcut)
        }

        // Query routine shortcut
        let queryIntent = QueryRoutineIntent()
        queryIntent.suggestedInvocationPhrase = "What's my next routine?"
        if let queryShortcut = INShortcut(intent: queryIntent) {
            shortcuts.append(queryShortcut)
        }

        return shortcuts
    }

    // MARK: - Siri Authorization

    /// Request Siri authorization
    func requestSiriAuthorization(completion: @escaping (Bool) -> Void) {
        INPreferences.requestSiriAuthorization { status in
            DispatchQueue.main.async {
                completion(status == .authorized)
            }
        }
    }

    /// Check if Siri is authorized
    var isSiriAuthorized: Bool {
        return INPreferences.siriAuthorizationStatus() == .authorized
    }
}
