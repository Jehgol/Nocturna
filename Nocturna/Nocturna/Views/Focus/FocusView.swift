import SwiftUI
import CoreData

struct FocusView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State private var selectedDuration = 60 // minutes
    @State private var isFocusActive = false
    @State private var createdSession: FocusSession?

    var body: some View {
        NavigationStack {
            Group {
                if isFocusActive, let session = createdSession {
                    // Show focus mode view
                    FocusActiveView(session: session, onDismiss: {
                        isFocusActive = false
                        createdSession = nil
                    })
                    .environment(\.managedObjectContext, viewContext)
                    .transition(.opacity)
                } else {
                    // Show setup view
                    setupView
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: isFocusActive)
        }
    }

    // MARK: - Setup View

    private var setupView: some View {
        ZStack {
            AppColors.darkBackground.ignoresSafeArea()

            VStack(spacing: 40) {
                Spacer()

                // Header
                VStack(spacing: 16) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 80))
                        .foregroundColor(AppColors.primaryPurple)
                        .shadow(color: AppColors.primaryPurple.opacity(0.5), radius: 20)

                    Text("Lock Your Phone")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(AppColors.primaryText)
                        .multilineTextAlignment(.center)

                    Text("Enter deep focus mode and block all distractions")
                        .font(.subheadline)
                        .foregroundColor(AppColors.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }

                // Duration Selector
                VStack(spacing: 24) {
                    // Large duration display
                    VStack(spacing: 8) {
                        Text("\(selectedDuration)")
                            .font(.system(size: 72, weight: .bold, design: .rounded))
                            .foregroundColor(AppColors.primaryPurple)
                            .monospacedDigit()

                        Text("minutes")
                            .font(.title3)
                            .foregroundColor(AppColors.secondaryText)
                    }

                    // Slider
                    VStack(spacing: 16) {
                        Slider(value: Binding(
                            get: { Double(selectedDuration) },
                            set: { selectedDuration = Int($0) }
                        ), in: 15...240, step: 15)
                        .accentColor(AppColors.primaryPurple)

                        // Duration markers
                        HStack {
                            Text("15 min")
                                .font(.caption)
                                .foregroundColor(AppColors.tertiaryText)

                            Spacer()

                            Text("4 hours")
                                .font(.caption)
                                .foregroundColor(AppColors.tertiaryText)
                        }
                    }
                    .padding()
                    .background(AppColors.cardBackground)
                    .cornerRadius(UIMetrics.cardCornerRadius)
                }

                Spacer()

                // Start Button
                Button {
                    startFocusMode()
                } label: {
                    VStack(spacing: 12) {
                        HStack(spacing: 16) {
                            Image(systemName: "lock.fill")
                                .font(.title2)

                            Text("Start Focus Mode")
                                .font(.title3)
                                .fontWeight(.bold)
                        }

                        Text("Your phone will be locked for \(selectedDuration) minutes")
                            .font(.caption)
                            .opacity(0.8)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(
                        LinearGradient(
                            colors: [AppColors.primaryPurple, AppColors.deepPurple],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(20)
                    .shadow(color: AppColors.primaryPurple.opacity(0.4), radius: 15, y: 8)
                }
            }
            .padding(40)
        }
        .preferredColorScheme(.dark)
        .navigationTitle("Focus Mode")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Start Focus Mode

    private func startFocusMode() {
        let duration = selectedDuration * 60

        let session = FocusSession(
            context: viewContext,
            duration: duration,
            blockedApps: []
        )

        PersistenceController.shared.save()

        createdSession = session

        // Trigger view change with animation
        withAnimation {
            isFocusActive = true
        }

        // Schedule notification for when session is ending
        Task {
            let endTime = session.startTime.addingTimeInterval(TimeInterval(duration))
            try? await NotificationService.shared.scheduleFocusEndingNotification(
                endTime: endTime,
                sessionId: session.id.uuidString
            )
        }
    }
}

#Preview {
    FocusView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
