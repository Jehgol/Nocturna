import SwiftUI
import Intents
import IntentsUI

struct SiriShortcutsView: View {
    @State private var isSiriAuthorized = ShortcutsService.shared.isSiriAuthorized
    @State private var showingAuthorizationAlert = false
    @State private var suggestedShortcuts: [INShortcut] = []

    var body: some View {
        List {
            Section {
                authorizationSection
            } header: {
                Text("Siri Authorization")
            } footer: {
                Text("Enable Siri to use voice commands with Nocturna")
            }

            if isSiriAuthorized {
                Section {
                    suggestedShortcutsSection
                } header: {
                    Text("Suggested Shortcuts")
                } footer: {
                    Text("Tap a shortcut to add it to Siri and customize the voice command")
                }

                Section {
                    examplesSection
                } header: {
                    Text("Voice Command Examples")
                }
            }
        }
        .navigationTitle("Siri Shortcuts")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadSuggestedShortcuts()
        }
        .alert("Siri Not Authorized", isPresented: $showingAuthorizationAlert) {
            Button("Settings", role: .none) {
                openSettings()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Please enable Siri in Settings to use voice commands")
        }
    }

    // MARK: - Authorization Section

    private var authorizationSection: some View {
        HStack {
            Image(systemName: "mic.fill")
                .foregroundColor(isSiriAuthorized ? AppColors.successGreen : AppColors.secondaryText)

            VStack(alignment: .leading, spacing: 4) {
                Text("Siri Access")
                    .foregroundColor(AppColors.primaryText)

                Text(isSiriAuthorized ? "Authorized" : "Not Authorized")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
            }

            Spacer()

            if !isSiriAuthorized {
                Button("Enable") {
                    requestSiriAuthorization()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColors.primaryPurple)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(AppColors.successGreen)
            }
        }
        .padding(.vertical, 8)
    }

    // MARK: - Suggested Shortcuts Section

    private var suggestedShortcutsSection: some View {
        ForEach(suggestedShortcuts.indices, id: \.self) { index in
            ShortcutRowView(shortcut: suggestedShortcuts[index])
        }
    }

    // MARK: - Examples Section

    private var examplesSection: some View {
        Group {
            exampleRow(
                icon: "brain.head.profile",
                title: "Start Focus Mode",
                examples: [
                    "Hey Siri, start my focus mode",
                    "Hey Siri, focus for 2 hours",
                    "Hey Siri, start focus mode for 90 minutes"
                ]
            )

            exampleRow(
                icon: "list.bullet.circle",
                title: "Start Routine",
                examples: [
                    "Hey Siri, start my bedtime routine",
                    "Hey Siri, begin morning routine",
                    "Hey Siri, start my study routine"
                ]
            )

            exampleRow(
                icon: "calendar.circle",
                title: "Query Routine",
                examples: [
                    "Hey Siri, what's my next routine?",
                    "Hey Siri, show my next routine",
                    "Hey Siri, when is my next routine?"
                ]
            )
        }
    }

    private func exampleRow(icon: String, title: String, examples: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(AppColors.primaryPurple)
                Text(title)
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(examples, id: \.self) { example in
                    Text("• \(example)")
                        .font(.caption)
                        .foregroundColor(AppColors.secondaryText)
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Helper Functions

    private func loadSuggestedShortcuts() {
        suggestedShortcuts = ShortcutsService.shared.getSuggestedShortcuts()
    }

    private func requestSiriAuthorization() {
        ShortcutsService.shared.requestSiriAuthorization { authorized in
            isSiriAuthorized = authorized
            if authorized {
                loadSuggestedShortcuts()
            } else {
                showingAuthorizationAlert = true
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Shortcut Row View

struct ShortcutRowView: View {
    let shortcut: INShortcut
    @State private var showingAddSheet = false

    var body: some View {
        Button {
            showingAddSheet = true
        } label: {
            HStack {
                Image(systemName: shortcutIcon)
                    .foregroundColor(AppColors.primaryPurple)
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 4) {
                    Text(shortcutTitle)
                        .foregroundColor(AppColors.primaryText)

                    if let phrase = shortcutPhrase {
                        Text(phrase)
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                    }
                }

                Spacer()

                Image(systemName: "plus.circle.fill")
                    .foregroundColor(AppColors.accentBlue)
            }
            .padding(.vertical, 8)
        }
        .sheet(isPresented: $showingAddSheet) {
            AddShortcutViewController(
                viewController: INUIAddVoiceShortcutViewController(shortcut: shortcut)
            )
        }
    }

    private var shortcutIcon: String {
        if shortcut.intent is StartFocusIntent {
            return "brain.head.profile"
        } else if shortcut.intent is StartRoutineIntent {
            return "list.bullet.circle"
        } else if shortcut.intent is QueryRoutineIntent {
            return "calendar.circle"
        } else {
            return "star.circle"
        }
    }

    private var shortcutTitle: String {
        if shortcut.intent is StartFocusIntent {
            return "Start Focus Mode"
        } else if shortcut.intent is StartRoutineIntent {
            return "Start Routine"
        } else if shortcut.intent is QueryRoutineIntent {
            return "Query Next Routine"
        } else {
            return "Shortcut"
        }
    }

    private var shortcutPhrase: String? {
        return shortcut.intent?.suggestedInvocationPhrase
    }
}

// MARK: - Add Shortcut View Controller

struct AddShortcutViewController: UIViewControllerRepresentable {
    let viewController: INUIAddVoiceShortcutViewController

    func makeUIViewController(context: Context) -> INUIAddVoiceShortcutViewController {
        viewController.delegate = context.coordinator
        return viewController
    }

    func updateUIViewController(_ uiViewController: INUIAddVoiceShortcutViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator: NSObject, INUIAddVoiceShortcutViewControllerDelegate {
        func addVoiceShortcutViewController(_ controller: INUIAddVoiceShortcutViewController, didFinishWith voiceShortcut: INVoiceShortcut?, error: Error?) {
            if let error = error {
                print("Error adding voice shortcut: \(error.localizedDescription)")
            } else {
                print("Successfully added voice shortcut")
            }
            controller.dismiss(animated: true)
        }

        func addVoiceShortcutViewControllerDidCancel(_ controller: INUIAddVoiceShortcutViewController) {
            controller.dismiss(animated: true)
        }
    }
}

#Preview {
    NavigationStack {
        SiriShortcutsView()
    }
    .preferredColorScheme(.dark)
}
