import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var notificationService: NotificationService

    @State private var showingSleepSetup = false
    @State private var showingAbout = false

    @AppStorage(UserDefaultsKeys.bedtime) private var bedtimeTimestamp: Double = 0
    @AppStorage(UserDefaultsKeys.wakeTime) private var wakeTimeTimestamp: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                // Sleep Section
                Section {
                    Button {
                        showingSleepSetup = true
                    } label: {
                        HStack {
                            Image(systemName: "moon.stars.fill")
                                .foregroundColor(AppColors.primaryPurple)
                                .frame(width: 30)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Sleep Schedule")
                                    .foregroundColor(AppColors.primaryText)

                                if bedtimeTimestamp > 0 {
                                    Text(sleepScheduleText())
                                        .font(.caption)
                                        .foregroundColor(AppColors.secondaryText)
                                } else {
                                    Text("Not set")
                                        .font(.caption)
                                        .foregroundColor(AppColors.secondaryText)
                                }
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundColor(AppColors.secondaryText)
                                .font(.caption)
                        }
                    }
                } header: {
                    Text("Sleep")
                }

                // Notifications Section
                Section {
                    HStack {
                        Image(systemName: "bell.fill")
                            .foregroundColor(AppColors.accentBlue)
                            .frame(width: 30)

                        Text("Notifications")
                            .foregroundColor(AppColors.primaryText)

                        Spacer()

                        Text(notificationService.isAuthorized ? "Enabled" : "Disabled")
                            .font(.caption)
                            .foregroundColor(notificationService.isAuthorized ? AppColors.successGreen : AppColors.errorRed)
                    }

                    if !notificationService.isAuthorized {
                        Button("Enable Notifications") {
                            openAppSettings()
                        }
                        .foregroundColor(AppColors.primaryPurple)
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Notifications are used for routine reminders and focus session alerts")
                }

                // Siri & Shortcuts Section
                Section {
                    NavigationLink(destination: SiriShortcutsView()) {
                        HStack {
                            Image(systemName: "mic.circle.fill")
                                .foregroundColor(AppColors.primaryPurple)
                                .frame(width: 30)

                            Text("Siri & Shortcuts")
                                .foregroundColor(AppColors.primaryText)

                            Spacer()
                        }
                    }
                } header: {
                    Text("Voice Control")
                } footer: {
                    Text("Use Siri voice commands to control Nocturna")
                }

                // App Section
                Section {
                    Button {
                        showingAbout = true
                    } label: {
                        HStack {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(AppColors.accentBlue)
                                .frame(width: 30)

                            Text("About Nocturna")
                                .foregroundColor(AppColors.primaryText)

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundColor(AppColors.secondaryText)
                                .font(.caption)
                        }
                    }

                    Link(destination: URL(string: "https://github.com")!) {
                        HStack {
                            Image(systemName: "link.circle.fill")
                                .foregroundColor(AppColors.primaryPurple)
                                .frame(width: 30)

                            Text("GitHub")
                                .foregroundColor(AppColors.primaryText)

                            Spacer()

                            Image(systemName: "arrow.up.forward")
                                .foregroundColor(AppColors.secondaryText)
                                .font(.caption)
                        }
                    }
                } header: {
                    Text("About")
                }

                // Data Section
                Section {
                    Button(role: .destructive) {
                        // Clear all data confirmation would go here
                    } label: {
                        HStack {
                            Image(systemName: "trash.fill")
                                .frame(width: 30)

                            Text("Clear All Data")
                        }
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text("This will delete all routines, focus sessions, and sleep logs")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.darkBackground)
            .listStyle(.insetGrouped)
            .preferredColorScheme(.dark)
            .navigationTitle("Settings")
            .sheet(isPresented: $showingSleepSetup) {
                SleepSetupView()
            }
            .sheet(isPresented: $showingAbout) {
                AboutView()
            }
        }
    }

    private func sleepScheduleText() -> String {
        guard bedtimeTimestamp > 0, wakeTimeTimestamp > 0 else {
            return "Not set"
        }

        let bedtime = Date(timeIntervalSince1970: bedtimeTimestamp)
        let wakeTime = Date(timeIntervalSince1970: wakeTimeTimestamp)

        let bedtimeStr = bedtime.timeString()
        let wakeTimeStr = wakeTime.timeString()

        return "\(bedtimeStr) - \(wakeTimeStr)"
    }

    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - About View

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // App Icon
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 80))
                        .foregroundColor(AppColors.primaryPurple)
                        .padding()

                    // App Name & Version
                    VStack(spacing: 8) {
                        Text("Nocturna")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(AppColors.primaryText)

                        Text("Version 1.0.0")
                            .font(.subheadline)
                            .foregroundColor(AppColors.secondaryText)
                    }

                    // Description
                    Text("A wellness and productivity app that helps you establish healthier sleep routines and daily habits through automation, smart home integration, and behavioral design.")
                        .font(.body)
                        .foregroundColor(AppColors.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    // Features
                    VStack(alignment: .leading, spacing: 16) {
                        featureRow(icon: "list.bullet.rectangle.fill", title: "Automated Routines", description: "Create custom routines that trigger automatically")

                        featureRow(icon: "brain.head.profile", title: "Focus Mode", description: "Block distractions and stay productive")

                        featureRow(icon: "moon.stars.fill", title: "Sleep Schedule", description: "Improve sleep quality with consistent schedules")

                        featureRow(icon: "lightbulb.fill", title: "Smart Home", description: "Control devices as part of your routines")
                    }
                    .padding()
                    .cardStyle()

                    // Tech Stack
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Built With")
                            .font(.headline)
                            .foregroundColor(AppColors.primaryText)

                        VStack(spacing: 8) {
                            techRow(name: "SwiftUI", icon: "swift")
                            techRow(name: "Core Data", icon: "database.fill")
                            techRow(name: "Siri Shortcuts", icon: "mic.fill")
                            techRow(name: "Notifications", icon: "bell.fill")
                        }
                    }
                    .padding()
                    .cardStyle()

                    // Credits
                    Text("Created for iOS Application Development")
                        .font(.caption)
                        .foregroundColor(AppColors.tertiaryText)
                        .padding()

                    Spacer()
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .preferredColorScheme(.dark)
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func featureRow(icon: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(AppColors.primaryPurple)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)

                Text(description)
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
            }
        }
    }

    private func techRow(name: String, icon: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(AppColors.accentBlue)
                .frame(width: 20)

            Text(name)
                .foregroundColor(AppColors.secondaryText)

            Spacer()
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(NotificationService.shared)
}
