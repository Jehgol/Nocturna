import SwiftUI
import FamilyControls

@available(iOS 16.0, *)
struct AppSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var appBlockingService = AppBlockingService.shared

    @State private var selection = FamilyActivitySelection()
    @State private var showingPicker = false
    @State private var showingAuthorizationAlert = false

    let onSave: (FamilyActivitySelection) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection

                    // Authorization Status
                    authorizationSection

                    // App Selection
                    if appBlockingService.isAuthorized {
                        appSelectionSection
                    }

                    // Selected Apps Display
                    if !selection.applicationTokens.isEmpty {
                        selectedAppsSection
                    }

                    // Category Selection (Optional)
                    if appBlockingService.isAuthorized {
                        categorySelectionSection
                    }

                    Spacer()
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .navigationTitle("Select Apps to Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveSelection()
                    }
                    .disabled(selection.applicationTokens.isEmpty)
                }
            }
            .sheet(isPresented: $showingPicker) {
                FamilyActivityPicker(selection: $selection)
            }
            .alert("Authorization Required", isPresented: $showingAuthorizationAlert) {
                Button("Request Access") {
                    requestAuthorization()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Nocturna needs Screen Time permission to block apps during focus sessions. This helps you stay focused by preventing access to distracting apps.")
            }
            .onAppear {
                checkAuthorization()
            }
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "app.badge.fill")
                .font(.system(size: 60))
                .foregroundColor(AppColors.primaryPurple)

            Text("Choose Apps to Block")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)

            Text("Select apps that distract you during focus sessions. These apps will be temporarily blocked.")
                .font(.subheadline)
                .foregroundColor(AppColors.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding()
        .cardStyle()
    }

    // MARK: - Authorization Section

    private var authorizationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: appBlockingService.isAuthorized ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                    .foregroundColor(appBlockingService.isAuthorized ? AppColors.successGreen : AppColors.warningOrange)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Screen Time Access")
                        .font(.headline)
                        .foregroundColor(AppColors.primaryText)

                    Text(appBlockingService.isAuthorized ? "Authorized" : "Not Authorized")
                        .font(.caption)
                        .foregroundColor(appBlockingService.isAuthorized ? AppColors.successGreen : AppColors.warningOrange)
                }

                Spacer()

                if !appBlockingService.isAuthorized {
                    Button("Enable") {
                        requestAuthorization()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppColors.primaryPurple)
                }
            }

            if !appBlockingService.isAuthorized {
                Text("Screen Time permission is required to block apps. Tap 'Enable' to grant access.")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
            }
        }
        .padding()
        .cardStyle()
    }

    // MARK: - App Selection Section

    private var appSelectionSection: some View {
        VStack(spacing: 16) {
            Button {
                showingPicker = true
            } label: {
                HStack {
                    Image(systemName: "plus.app.fill")
                    Text("Select Apps")
                        .fontWeight(.semibold)
                }
            }
            .primaryButtonStyle()

            // Quick Suggestions
            VStack(alignment: .leading, spacing: 12) {
                Text("Common Distractions")
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    suggestionCard(icon: "camera.fill", name: "Social Media", color: .pink)
                    suggestionCard(icon: "play.rectangle.fill", name: "Entertainment", color: .red)
                    suggestionCard(icon: "gamecontroller.fill", name: "Games", color: .purple)
                    suggestionCard(icon: "message.fill", name: "Messaging", color: .green)
                }
            }
            .padding()
            .cardStyle()
        }
    }

    private func suggestionCard(icon: String, name: String, color: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)

            Text(name)
                .font(.caption)
                .foregroundColor(AppColors.primaryText)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(AppColors.cardBackground)
        .cornerRadius(12)
    }

    // MARK: - Selected Apps Section

    private var selectedAppsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Selected Apps")
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)

                Spacer()

                Text("\(selection.applicationTokens.count) apps")
                    .font(.subheadline)
                    .foregroundColor(AppColors.secondaryText)
            }

            Text("These apps will be blocked during focus sessions")
                .font(.caption)
                .foregroundColor(AppColors.secondaryText)

            // Display application tokens (names not accessible for privacy)
            VStack(spacing: 8) {
                ForEach(Array(selection.applicationTokens.prefix(5).enumerated()), id: \.offset) { index, _ in
                    HStack {
                        Image(systemName: "app.fill")
                            .foregroundColor(AppColors.primaryPurple)

                        Text("App \(index + 1)")
                            .foregroundColor(AppColors.primaryText)

                        Spacer()

                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(AppColors.successGreen)
                    }
                    .padding(.vertical, 8)
                }

                if selection.applicationTokens.count > 5 {
                    Text("+ \(selection.applicationTokens.count - 5) more apps")
                        .font(.caption)
                        .foregroundColor(AppColors.secondaryText)
                }
            }
        }
        .padding()
        .cardStyle()
    }

    // MARK: - Category Selection Section

    private var categorySelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Categories")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)

            if !selection.categoryTokens.isEmpty {
                Text("\(selection.categoryTokens.count) categories selected")
                    .font(.subheadline)
                    .foregroundColor(AppColors.successGreen)
            } else {
                Text("No categories selected")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
            }
        }
        .padding()
        .cardStyle()
    }

    // MARK: - Helper Methods

    private func checkAuthorization() {
        if !appBlockingService.isAuthorized && appBlockingService.authorizationStatus == .notDetermined {
            showingAuthorizationAlert = true
        }
    }

    private func requestAuthorization() {
        Task {
            do {
                try await appBlockingService.requestAuthorization()
            } catch {
                print("Failed to request authorization: \(error)")
            }
        }
    }

    private func saveSelection() {
        appBlockingService.setBlockedApplications(selection)
        onSave(selection)
        dismiss()
    }
}

// MARK: - Fallback View for iOS 15

struct AppSelectionViewFallback: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedApps: Set<String> = []
    @State private var searchText = ""

    let commonApps = [
        ("Instagram", "com.instagram.app", "camera.fill", Color.pink),
        ("TikTok", "com.tiktok.app", "play.rectangle.fill", Color.blue),
        ("Twitter", "com.twitter.app", "bird.fill", Color.cyan),
        ("Facebook", "com.facebook.app", "person.3.fill", Color.blue),
        ("YouTube", "com.google.youtube", "play.rectangle.fill", Color.red),
        ("Snapchat", "com.snapchat.app", "camera.fill", Color.yellow),
        ("Reddit", "com.reddit.app", "text.bubble.fill", Color.orange),
        ("Discord", "com.discord.app", "message.fill", Color.indigo)
    ]

    let onSave: ([String]) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Search
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(AppColors.secondaryText)

                        TextField("Search apps...", text: $searchText)
                            .textFieldStyle(.plain)
                            .foregroundColor(AppColors.primaryText)
                    }
                    .padding()
                    .background(AppColors.cardBackground)
                    .cornerRadius(12)
                    .padding(.horizontal)

                    // App List
                    ForEach(commonApps, id: \.1) { app in
                        appRow(name: app.0, bundleId: app.1, icon: app.2, color: app.3)
                    }

                    Text("Note: Full app blocking requires iOS 16+ and Screen Time permissions")
                        .font(.caption)
                        .foregroundColor(AppColors.secondaryText)
                        .padding()
                }
            }
            .background(AppColors.darkBackground)
            .navigationTitle("Select Apps to Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(Array(selectedApps))
                        dismiss()
                    }
                    .disabled(selectedApps.isEmpty)
                }
            }
        }
    }

    private func appRow(name: String, bundleId: String, icon: String, color: Color) -> some View {
        Button {
            if selectedApps.contains(bundleId) {
                selectedApps.remove(bundleId)
            } else {
                selectedApps.insert(bundleId)
            }
        } label: {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(color)
                    .frame(width: 40)

                Text(name)
                    .foregroundColor(AppColors.primaryText)

                Spacer()

                if selectedApps.contains(bundleId) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(AppColors.successGreen)
                } else {
                    Image(systemName: "circle")
                        .foregroundColor(AppColors.secondaryText)
                }
            }
            .padding()
            .background(AppColors.cardBackground)
            .cornerRadius(12)
        }
        .padding(.horizontal)
    }
}

// MARK: - Preview

#Preview {
    if #available(iOS 16.0, *) {
        AppSelectionView { _ in }
            .preferredColorScheme(.dark)
    } else {
        AppSelectionViewFallback { _ in }
            .preferredColorScheme(.dark)
    }
}
