import SwiftUI

struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(UserDefaultsKeys.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @AppStorage(UserDefaultsKeys.bedtime) private var bedtimeTimestamp: Double = 0
    @AppStorage(UserDefaultsKeys.wakeTime) private var wakeTimeTimestamp: Double = 0

    @State private var currentPage = 0
    @State private var bedtime = Date()
    @State private var wakeTime = Date()

    var body: some View {
        ZStack {
            AppColors.darkBackground.ignoresSafeArea()

            TabView(selection: $currentPage) {
                // Page 1: Welcome
                welcomePage.tag(0)

                // Page 2: Sleep Schedule
                sleepSchedulePage.tag(1)

                // Page 3: Notifications
                notificationsPage.tag(2)

                // Page 4: Ready
                readyPage.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
        }
        .preferredColorScheme(.dark)
        .onAppear {
            setupDefaultTimes()
        }
    }

    // MARK: - Welcome Page

    private var welcomePage: some View {
        VStack(spacing: 30) {
            Spacer()

            Image(systemName: "moon.stars.fill")
                .font(.system(size: 100))
                .foregroundColor(AppColors.primaryPurple)

            VStack(spacing: 12) {
                Text("Welcome to Nocturna")
                    .font(.system(size: 34, weight: .bold))
                    .multilineTextAlignment(.center)

                Text("Your wellness and productivity companion")
                    .font(.title3)
                    .foregroundColor(AppColors.secondaryText)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            Button {
                withAnimation {
                    currentPage = 1
                }
            } label: {
                Text("Get Started")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(AppColors.primaryPurple)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 40)
        }
        .padding()
    }

    // MARK: - Sleep Schedule Page

    private var sleepSchedulePage: some View {
        VStack(spacing: 30) {
            Image(systemName: "bed.double.fill")
                .font(.system(size: 80))
                .foregroundColor(AppColors.primaryPurple)

            VStack(spacing: 12) {
                Text("Set Your Sleep Schedule")
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)

                Text("Consistent sleep improves your health and productivity")
                    .font(.body)
                    .foregroundColor(AppColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            VStack(spacing: 20) {
                // Bedtime
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bedtime")
                        .font(.headline)
                        .foregroundColor(AppColors.secondaryText)

                    DatePicker("", selection: $bedtime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(height: 120)
                        .colorScheme(.dark)
                }

                // Wake Time
                VStack(alignment: .leading, spacing: 8) {
                    Text("Wake Time")
                        .font(.headline)
                        .foregroundColor(AppColors.secondaryText)

                    DatePicker("", selection: $wakeTime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(height: 120)
                        .colorScheme(.dark)
                }
            }
            .padding(.horizontal)

            Spacer()

            HStack(spacing: 12) {
                Button {
                    withAnimation {
                        currentPage = 0
                    }
                } label: {
                    Text("Back")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(AppColors.cardBackground)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }

                Button {
                    saveSleepSchedule()
                    withAnimation {
                        currentPage = 2
                    }
                } label: {
                    Text("Next")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(AppColors.primaryPurple)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
            }
            .padding(.horizontal, 40)
        }
        .padding()
    }

    // MARK: - Notifications Page

    private var notificationsPage: some View {
        VStack(spacing: 30) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 80))
                .foregroundColor(AppColors.primaryPurple)

            VStack(spacing: 12) {
                Text("Stay on Track")
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)

                Text("Get reminders for your routines and sleep schedule")
                    .font(.body)
                    .foregroundColor(AppColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            VStack(alignment: .leading, spacing: 20) {
                featureRow(
                    icon: "moon.fill",
                    title: "Bedtime Reminders",
                    description: "Gentle nudges to start winding down"
                )

                featureRow(
                    icon: "sun.max.fill",
                    title: "Morning Routines",
                    description: "Start your day with intention"
                )

                featureRow(
                    icon: "brain.head.profile",
                    title: "Focus Alerts",
                    description: "Stay focused and productive"
                )
            }
            .padding(.horizontal, 40)

            Spacer()

            Button {
                requestNotifications()
                withAnimation {
                    currentPage = 3
                }
            } label: {
                Text("Enable Notifications")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(AppColors.primaryPurple)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 40)

            Button {
                withAnimation {
                    currentPage = 3
                }
            } label: {
                Text("Skip for Now")
                    .foregroundColor(AppColors.secondaryText)
            }
        }
        .padding()
    }

    // MARK: - Ready Page

    private var readyPage: some View {
        VStack(spacing: 30) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 100))
                .foregroundColor(AppColors.successGreen)

            VStack(spacing: 12) {
                Text("You're All Set!")
                    .font(.system(size: 34, weight: .bold))
                    .multilineTextAlignment(.center)

                Text("Start building better habits today")
                    .font(.title3)
                    .foregroundColor(AppColors.secondaryText)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            Button {
                completeOnboarding()
            } label: {
                Text("Start Using Nocturna")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(AppColors.primaryPurple)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 40)
        }
        .padding()
    }

    // MARK: - Helper Views

    private func featureRow(icon: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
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

    // MARK: - Actions

    private func setupDefaultTimes() {
        // Default to 10:30 PM bedtime
        var bedComponents = DateComponents()
        bedComponents.hour = 22
        bedComponents.minute = 30
        bedtime = Calendar.current.date(from: bedComponents) ?? Date()

        // Default to 7:00 AM wake time
        var wakeComponents = DateComponents()
        wakeComponents.hour = 7
        wakeComponents.minute = 0
        wakeTime = Calendar.current.date(from: wakeComponents) ?? Date()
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
        UserDefaults.standard.synchronize()

        bedtimeTimestamp = bedTimestamp
        wakeTimeTimestamp = wakeTimestamp
    }

    private func requestNotifications() {
        Task {
            await NotificationService.shared.requestAuthorization()
        }
    }

    private func completeOnboarding() {
        hasCompletedOnboarding = true
        dismiss()
    }
}

#Preview {
    OnboardingView()
}
