import SwiftUI

@main
struct NocturnaApp: App {
    // Persistence controller for Core Data
    let persistenceController = PersistenceController.shared

    // Notification delegate
    @StateObject private var notificationService = NotificationService.shared

    // Onboarding state
    @AppStorage(UserDefaultsKeys.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @State private var showingOnboarding = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .environmentObject(notificationService)
                .fullScreenCover(isPresented: $showingOnboarding) {
                    OnboardingView()
                }
                .onAppear {
                    // Setup notification delegate
                    UNUserNotificationCenter.current().delegate = notificationService

                    // Show onboarding if first launch
                    if !hasCompletedOnboarding {
                        showingOnboarding = true
                    }

                    // Request notification permissions (if onboarding was skipped)
                    if hasCompletedOnboarding {
                        Task {
                            await notificationService.requestAuthorization()
                        }
                    }
                }
        }
    }
}
