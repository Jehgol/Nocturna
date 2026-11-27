import SwiftUI

struct FocusActiveView: View {
    let session: FocusSession
    let onDismiss: () -> Void

    @State private var timeRemaining: TimeInterval
    @State private var showingEndConfirmation = false
    @State private var pulseScale: CGFloat = 1.0

    @Environment(\.scenePhase) private var scenePhase

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(session: FocusSession, onDismiss: @escaping () -> Void) {
        self.session = session
        self.onDismiss = onDismiss
        _timeRemaining = State(initialValue: session.timeRemaining)
    }

    var body: some View {
        ZStack {
            // Beautiful purple gradient background
            LinearGradient(
                colors: [
                    AppColors.primaryPurple,
                    AppColors.deepPurple.opacity(0.9),
                    AppColors.darkBackground
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Content layer
            VStack(spacing: 0) {
                Spacer()

                // Lock icon and title
                VStack(spacing: 24) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 90))
                        .foregroundColor(.white)
                        .shadow(color: AppColors.primaryPurple.opacity(0.6), radius: 20)
                        .scaleEffect(pulseScale)
                        .animation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true), value: pulseScale)

                    Text("FOCUS MODE")
                        .font(.system(size: 36, weight: .heavy))
                        .foregroundColor(.white)
                        .tracking(5)

                    Text("Phone Locked")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white.opacity(0.9))
                }
                .padding(.top, 60)

                Spacer()

                // Timer display
                VStack(spacing: 16) {
                    ZStack {
                        // Background circle
                        Circle()
                            .stroke(Color.white.opacity(0.25), lineWidth: 14)
                            .frame(width: 260, height: 260)

                        // Progress circle
                        Circle()
                            .trim(from: 0, to: CGFloat(1 - currentProgress))
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white, Color.white.opacity(0.8)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 14, lineCap: .round)
                            )
                            .frame(width: 260, height: 260)
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 1.0), value: currentProgress)

                        // Time text
                        VStack(spacing: 8) {
                            Text(formattedTime)
                                .font(.system(size: 52, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()

                            Text("remaining")
                                .font(.callout)
                                .foregroundColor(.white.opacity(0.8))

                            Text("\(Int(currentProgress * 100))%")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.6))
                                .padding(.top, 4)
                        }
                    }

                    // Motivational message
                    Text(motivationalMessage)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                        .padding(.top, 16)
                }

                Spacer()

                // Unlock button
                Button {
                    showingEndConfirmation = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "lock.open.fill")
                            .font(.title2)

                        Text("End Focus Session")
                            .font(.title3)
                            .fontWeight(.bold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .background(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.25),
                                Color.white.opacity(0.15)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(18)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(Color.white.opacity(0.4), lineWidth: 2)
                    )
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 50)
            }
        }
        .navigationBarHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            pulseScale = 1.1
        }
        .onReceive(timer) { _ in
            handleTimerTick()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                // Sync time when app becomes active
                timeRemaining = session.timeRemaining
            }
        }
        .confirmationDialog(
            "End Focus Session?",
            isPresented: $showingEndConfirmation,
            titleVisibility: .visible
        ) {
            Button("End Now", role: .destructive) {
                endSessionEarly()
            }
            Button("Stay Focused", role: .cancel) {}
        } message: {
            Text("You still have \(formattedTime) remaining. Stay focused!")
        }
    }

    // MARK: - Computed Properties

    private var formattedTime: String {
        let hours = Int(timeRemaining) / 3600
        let minutes = (Int(timeRemaining) % 3600) / 60
        let seconds = Int(timeRemaining) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }

    private var currentProgress: Double {
        guard session.duration > 0 else { return 0 }
        let elapsed = Double(session.duration) - timeRemaining
        return elapsed / Double(session.duration)
    }

    private var motivationalMessage: String {
        let percentage = Int(currentProgress * 100)
        switch percentage {
        case 0..<25:
            return "Stay strong! You've got this 💪"
        case 25..<50:
            return "Great progress! Keep going 🌟"
        case 50..<75:
            return "Halfway there! Stay focused 🎯"
        case 75..<95:
            return "Almost done! Finish strong 🚀"
        default:
            return "Excellent work! 🎉"
        }
    }

    // MARK: - Timer Functions

    private func handleTimerTick() {
        if timeRemaining > 0 {
            timeRemaining -= 1
        } else {
            sessionCompleted()
        }
    }

    private func sessionCompleted() {
        // Haptic feedback
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        session.wasCompleted = true
        session.endTime = Date()
        try? session.managedObjectContext?.save()

        NotificationService.shared.cancelFocusNotifications(sessionId: session.id.uuidString)
        onDismiss()
    }

    private func endSessionEarly() {
        // Haptic feedback
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)

        session.wasCompleted = false
        session.endTime = Date()
        session.overrideCount += 1
        try? session.managedObjectContext?.save()

        NotificationService.shared.cancelFocusNotifications(sessionId: session.id.uuidString)
        onDismiss()
    }
}

#Preview {
    let context = PersistenceController.preview.container.viewContext
    let session = FocusSession(
        context: context,
        duration: 3600,
        blockedApps: []
    )

    return FocusActiveView(session: session, onDismiss: {})
}
