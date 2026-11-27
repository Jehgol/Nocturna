import SwiftUI

struct SleepSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var notificationService: NotificationService

    @AppStorage(UserDefaultsKeys.bedtime) private var bedtimeTimestamp: Double = 0
    @AppStorage(UserDefaultsKeys.wakeTime) private var wakeTimeTimestamp: Double = 0
    @AppStorage(UserDefaultsKeys.preBedDuration) private var preBedDuration: Int = 30

    @State private var bedtime = Date()
    @State private var wakeTime = Date()
    @State private var showingSuccessAlert = false
    @State private var errorMessage: String?
    @State private var showingError = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: UIMetrics.sectionPadding) {
                    // Header
                    headerSection

                    // Sleep Schedule
                    sleepScheduleSection

                    // Pre-bed Routine
                    preBedRoutineSection

                    // Sleep Stats (if available)
                    if bedtimeTimestamp > 0 {
                        sleepStatsSection
                    }

                    // Save Button
                    saveButton

                    Spacer(minLength: 40)
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .preferredColorScheme(.dark)
            .navigationTitle("Sleep Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                loadSavedSchedule()
            }
            .alert("Schedule Saved", isPresented: $showingSuccessAlert) {
                Button("OK", role: .cancel) {
                    dismiss()
                }
            } message: {
                Text("Your sleep schedule has been saved. You'll receive reminders before bedtime.")
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK", role: .cancel) {}
            } message: {
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                }
            }
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 60))
                .foregroundColor(AppColors.primaryPurple)

            Text("Better Sleep Starts Here")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)

            Text("Set a consistent sleep schedule to improve your sleep quality")
                .font(.subheadline)
                .foregroundColor(AppColors.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    // MARK: - Sleep Schedule Section

    private var sleepScheduleSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Sleep Schedule")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)

            VStack(spacing: 16) {
                // Bedtime
                VStack(alignment: .leading, spacing: 8) {
                    Label("Bedtime", systemImage: "moon.fill")
                        .font(.subheadline)
                        .foregroundColor(AppColors.secondaryText)

                    DatePicker(
                        "",
                        selection: $bedtime,
                        displayedComponents: .hourAndMinute
                    )
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(height: 120)
                }
                .padding()
                .cardStyle()

                // Wake Time
                VStack(alignment: .leading, spacing: 8) {
                    Label("Wake Time", systemImage: "sun.max.fill")
                        .font(.subheadline)
                        .foregroundColor(AppColors.secondaryText)

                    DatePicker(
                        "",
                        selection: $wakeTime,
                        displayedComponents: .hourAndMinute
                    )
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(height: 120)
                }
                .padding()
                .cardStyle()

                // Sleep Duration Display
                sleepDurationCard
            }
        }
    }

    private var sleepDurationCard: some View {
        HStack {
            Image(systemName: "clock.fill")
                .foregroundColor(AppColors.accentBlue)

            VStack(alignment: .leading, spacing: 4) {
                Text("Sleep Duration")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)

                Text(calculateSleepDuration())
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(sleepDurationColor())
            }

            Spacer()

            if isSleepDurationHealthy() {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(AppColors.successGreen)
            } else {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(AppColors.warningOrange)
            }
        }
        .padding()
        .cardStyle()
    }

    // MARK: - Pre-bed Routine Section

    private var preBedRoutineSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Pre-Bedtime Routine")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)

            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "bell.fill")
                        .foregroundColor(AppColors.primaryPurple)

                    Text("Reminder before bedtime")
                        .foregroundColor(AppColors.primaryText)

                    Spacer()

                    Text("\(preBedDuration) min")
                        .font(.headline)
                        .foregroundColor(AppColors.primaryPurple)
                }

                Slider(
                    value: Binding(
                        get: { Double(preBedDuration) },
                        set: { preBedDuration = Int($0) }
                    ),
                    in: 15...60,
                    step: 15
                )
                .accentColor(AppColors.primaryPurple)

                Text("You'll receive a reminder \(preBedDuration) minutes before bedtime")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
            }
            .padding()
            .cardStyle()
        }
    }

    // MARK: - Sleep Stats Section

    private var sleepStatsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Current Schedule")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)

            HStack(spacing: 12) {
                statCard(
                    icon: "moon.fill",
                    value: savedBedtime(),
                    label: "Bedtime",
                    color: AppColors.primaryPurple
                )

                statCard(
                    icon: "sun.max.fill",
                    value: savedWakeTime(),
                    label: "Wake Time",
                    color: AppColors.warningOrange
                )
            }
        }
    }

    private func statCard(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)

            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)

            Text(label)
                .font(.caption)
                .foregroundColor(AppColors.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .cardStyle()
    }

    // MARK: - Save Button

    private var saveButton: some View {
        Button {
            saveSleepSchedule()
        } label: {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                Text("Save Schedule")
                    .fontWeight(.semibold)
            }
        }
        .primaryButtonStyle()
    }

    // MARK: - Helper Functions

    private func loadSavedSchedule() {
        if bedtimeTimestamp > 0 {
            bedtime = Date(timeIntervalSince1970: bedtimeTimestamp)
        } else {
            // Default to 10:30 PM
            var components = DateComponents()
            components.hour = 22
            components.minute = 30
            bedtime = Calendar.current.date(from: components) ?? Date()
        }

        if wakeTimeTimestamp > 0 {
            wakeTime = Date(timeIntervalSince1970: wakeTimeTimestamp)
        } else {
            // Default to 7:00 AM
            var components = DateComponents()
            components.hour = 7
            components.minute = 0
            wakeTime = Calendar.current.date(from: components) ?? Date()
        }
    }

    private func saveSleepSchedule() {
        let bedtimeHour = Calendar.current.component(.hour, from: bedtime)
        let bedtimeMinute = Calendar.current.component(.minute, from: bedtime)
        let wakeHour = Calendar.current.component(.hour, from: wakeTime)
        let wakeMinute = Calendar.current.component(.minute, from: wakeTime)

        let calendar = Calendar.current
        let now = Date()

        guard let bedDate = calendar.date(bySettingHour: bedtimeHour, minute: bedtimeMinute, second: 0, of: now),
              let wakeDate = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: now) else {
            return
        }

        let bedTimestamp = bedDate.timeIntervalSince1970
        let wakeTimestamp = wakeDate.timeIntervalSince1970

        UserDefaults.standard.set(bedTimestamp, forKey: UserDefaultsKeys.bedtime)
        UserDefaults.standard.set(wakeTimestamp, forKey: UserDefaultsKeys.wakeTime)
        UserDefaults.standard.set(preBedDuration, forKey: UserDefaultsKeys.preBedDuration)
        UserDefaults.standard.synchronize()

        bedtimeTimestamp = bedTimestamp
        wakeTimeTimestamp = wakeTimestamp
        Task {
            do {
                try await notificationService.schedulePreBedtimeReminder(
                    bedtime: bedtime,
                    preBedMinutes: preBedDuration
                )

                try await notificationService.scheduleMorningRoutine(
                    wakeTime: wakeTime
                )

                await MainActor.run {
                    showingSuccessAlert = true
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Failed to schedule notifications: \(error.localizedDescription)"
                    showingError = true
                }
            }
        }
    }

    private func calculateSleepDuration() -> String {
        let bedtimeMinutes = Calendar.current.component(.hour, from: bedtime) * 60 +
                            Calendar.current.component(.minute, from: bedtime)
        let wakeMinutes = Calendar.current.component(.hour, from: wakeTime) * 60 +
                         Calendar.current.component(.minute, from: wakeTime)

        var durationMinutes = wakeMinutes - bedtimeMinutes
        if durationMinutes < 0 {
            durationMinutes += 24 * 60 // Next day
        }

        let hours = durationMinutes / 60
        let minutes = durationMinutes % 60

        if minutes > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(hours) hours"
        }
    }

    private func sleepDurationInHours() -> Double {
        let bedtimeMinutes = Calendar.current.component(.hour, from: bedtime) * 60 +
                            Calendar.current.component(.minute, from: bedtime)
        let wakeMinutes = Calendar.current.component(.hour, from: wakeTime) * 60 +
                         Calendar.current.component(.minute, from: wakeTime)

        var durationMinutes = wakeMinutes - bedtimeMinutes
        if durationMinutes < 0 {
            durationMinutes += 24 * 60
        }

        return Double(durationMinutes) / 60.0
    }

    private func isSleepDurationHealthy() -> Bool {
        let duration = sleepDurationInHours()
        return duration >= 7 && duration <= 9
    }

    private func sleepDurationColor() -> Color {
        let duration = sleepDurationInHours()
        if duration >= 7 && duration <= 9 {
            return AppColors.successGreen
        } else if duration >= 6 && duration <= 10 {
            return AppColors.warningOrange
        } else {
            return AppColors.errorRed
        }
    }

    private func savedBedtime() -> String {
        if bedtimeTimestamp > 0 {
            return Date(timeIntervalSince1970: bedtimeTimestamp).timeString()
        }
        return "--:--"
    }

    private func savedWakeTime() -> String {
        if wakeTimeTimestamp > 0 {
            return Date(timeIntervalSince1970: wakeTimeTimestamp).timeString()
        }
        return "--:--"
    }
}

#Preview {
    SleepSetupView()
        .environmentObject(NotificationService.shared)
}
