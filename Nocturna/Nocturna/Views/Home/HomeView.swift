import SwiftUI
import CoreData

struct HomeView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject private var notificationService: NotificationService

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Routine.lastModified, ascending: false)],
        predicate: NSPredicate(format: "isActive == YES"),
        animation: .default)
    private var activeRoutines: FetchedResults<Routine>

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \FocusSession.startTime, ascending: false)],
        animation: .default)
    private var focusSessions: FetchedResults<FocusSession>

    @State private var currentTime = Date()
    @State private var showingFocusSetup = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: UIMetrics.sectionPadding) {
                    // Time Display
                    timeDisplaySection

                    // Next Routine Card (only show if exists)
                    if let nextRoutine = nextScheduledRoutine {
                        nextRoutineCard(nextRoutine)
                    }

                    // Focus Mode Quick Action
                    focusModeQuickAction

                    // Stats Overview (simplified - one row)
                    statsOverviewSimplified

                    Spacer(minLength: 40)
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .preferredColorScheme(.dark)
            .navigationTitle("Nocturna")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingFocusSetup) {
                FocusView()
            }
            .onReceive(timer) { _ in
                currentTime = Date()
            }
        }
    }

    // MARK: - Time Display Section

    private var timeDisplaySection: some View {
        VStack(spacing: 8) {
            Text(currentTime.timeString())
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundColor(AppColors.primaryText)

            Text(currentTime.fullDateString())
                .font(.title3)
                .foregroundColor(AppColors.secondaryText)

            // Greeting
            Text(greeting)
                .font(.headline)
                .foregroundColor(AppColors.primaryPurple)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, UIMetrics.sectionPadding)
    }

    private var greeting: String {
        let hour = currentTime.hour
        switch hour {
        case 5..<12: return "Good Morning"
        case 12..<17: return "Good Afternoon"
        case 17..<22: return "Good Evening"
        default: return "Good Night"
        }
    }

    // MARK: - Active Routine Card

    private var currentActiveRoutine: Routine? {
        // Find routine that should be active now
        activeRoutines.first { routine in
            routine.shouldTrigger(at: currentTime)
        }
    }

    private func activeRoutineCard(_ routine: Routine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: routine.iconName)
                    .font(.title)
                    .foregroundColor(Color(hex: routine.colorHex))

                VStack(alignment: .leading) {
                    Text("Active Routine")
                        .font(.caption)
                        .foregroundColor(AppColors.secondaryText)

                    Text(routine.name)
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(AppColors.primaryText)
                }

                Spacer()

                // Pulsing indicator
                Circle()
                    .fill(AppColors.successGreen)
                    .frame(width: 12, height: 12)
                    .overlay(
                        Circle()
                            .stroke(AppColors.successGreen, lineWidth: 2)
                            .scaleEffect(1.5)
                            .opacity(0.3)
                            .animation(
                                .easeInOut(duration: 1.5).repeatForever(autoreverses: true),
                                value: currentTime
                            )
                    )
            }

            Text("\(routine.actionsArray.count) actions configured")
                .font(.subheadline)
                .foregroundColor(AppColors.tertiaryText)
        }
        .padding()
        .cardStyle()
        .animateOnAppear()
    }

    // MARK: - Next Routine Card

    private var nextScheduledRoutine: Routine? {
        activeRoutines
            .compactMap { routine -> (Routine, Date)? in
                guard let nextTime = routine.nextScheduledTime() else { return nil }
                return (routine, nextTime)
            }
            .sorted { $0.1 < $1.1 }
            .first?.0
    }

    private func nextRoutineCard(_ routine: Routine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: routine.iconName)
                    .font(.title2)
                    .foregroundColor(Color(hex: routine.colorHex))

                VStack(alignment: .leading) {
                    Text("Up Next")
                        .font(.caption)
                        .foregroundColor(AppColors.secondaryText)

                    Text(routine.name)
                        .font(.headline)
                        .foregroundColor(AppColors.primaryText)
                }

                Spacer()
            }

            if let nextTime = routine.nextScheduledTime() {
                HStack {
                    Image(systemName: "clock")
                        .foregroundColor(AppColors.accentBlue)
                    Text(nextTime.relativeTimeString())
                        .font(.subheadline)
                        .foregroundColor(AppColors.secondaryText)
                }
            }
        }
        .padding()
        .cardStyle()
        .animateOnAppear(delay: 0.1)
    }

    // MARK: - Focus Mode Quick Action

    private var focusModeQuickAction: some View {
        Button(action: {
            showingFocusSetup = true
        }) {
            HStack {
                Image(systemName: "brain.head.profile")
                    .font(.title2)
                    .foregroundColor(.white)

                VStack(alignment: .leading) {
                    Text("Start Focus Mode")
                        .font(.headline)
                        .foregroundColor(.white)

                    Text("Block distractions and get work done")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding()
            .background(
                LinearGradient(
                    colors: [AppColors.deepPurple, AppColors.primaryPurple],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(UIMetrics.cardCornerRadius)
        }
        .animateOnAppear(delay: 0.2)
    }

    // MARK: - Stats Overview (Simplified)

    private var statsOverviewSimplified: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)

            HStack(spacing: 12) {
                // Completed Focus Sessions
                statCard(
                    title: "Focus Sessions",
                    value: "\(todayFocusSessions)",
                    icon: "brain.head.profile",
                    color: AppColors.accentBlue
                )

                // Total Focus Time
                statCard(
                    title: "Focus Time",
                    value: todayFocusTime,
                    icon: "clock.fill",
                    color: AppColors.successGreen
                )

                // Current Streak
                statCard(
                    title: "Streak",
                    value: "\(focusStreak)d",
                    icon: "flame.fill",
                    color: AppColors.warningOrange
                )
            }
        }
        .animateOnAppear(delay: 0.3)
    }

    private func statCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)

            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)

            Text(title)
                .font(.caption)
                .foregroundColor(AppColors.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .cardStyle()
    }

    // MARK: - Computed Stats

    private var todayFocusSessions: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        return focusSessions.filter { session in
            calendar.isDate(session.startTime, inSameDayAs: today) && session.wasCompleted
        }.count
    }

    private var todayFocusTime: String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        let totalSeconds = focusSessions
            .filter { calendar.isDate($0.startTime, inSameDayAs: today) && $0.wasCompleted }
            .reduce(0) { $0 + $1.actualDuration }

        let hours = Int(totalSeconds) / 3600
        let minutes = (Int(totalSeconds) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private var focusStreak: Int {
        FocusSession.calculateStreak(in: viewContext)
    }
}

#Preview {
    HomeView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
        .environmentObject(NotificationService.shared)
}
