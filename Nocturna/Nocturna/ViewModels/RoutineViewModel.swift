import Foundation
import CoreData
import Combine

class RoutineViewModel: ObservableObject {
    private let viewContext: NSManagedObjectContext

    @Published var routines: [Routine] = []
    @Published var activeRoutines: [Routine] = []
    @Published var inactiveRoutines: [Routine] = []
    @Published var errorMessage: String?
    @Published var isLoading = false

    private var cancellables = Set<AnyCancellable>()

    init(context: NSManagedObjectContext = PersistenceController.shared.container.viewContext) {
        self.viewContext = context
        fetchRoutines()
    }

    // MARK: - Fetch Routines

    func fetchRoutines() {
        isLoading = true

        let request: NSFetchRequest<Routine> = Routine.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Routine.lastModified, ascending: false)]

        do {
            routines = try viewContext.fetch(request)
            updateRoutineLists()
            isLoading = false
        } catch {
            errorMessage = "Failed to fetch routines: \(error.localizedDescription)"
            isLoading = false
        }
    }

    private func updateRoutineLists() {
        activeRoutines = routines.filter { $0.isActive }
        inactiveRoutines = routines.filter { !$0.isActive }
    }

    // MARK: - Create Routine

    func createRoutine(
        name: String,
        iconName: String,
        colorHex: String,
        triggerType: String,
        triggerData: TriggerData? = nil
    ) -> Routine? {
        guard !name.isEmpty else {
            errorMessage = "Routine name cannot be empty"
            return nil
        }

        let routine = Routine(
            context: viewContext,
            name: name,
            iconName: iconName,
            colorHex: colorHex,
            triggerType: triggerType
        )

        if let triggerData = triggerData {
            routine.setTriggerData(triggerData)
        }

        saveContext()
        return routine
    }

    // MARK: - Update Routine

    func updateRoutine(
        _ routine: Routine,
        name: String? = nil,
        iconName: String? = nil,
        colorHex: String? = nil,
        triggerType: String? = nil,
        triggerData: TriggerData? = nil
    ) {
        routine.update(
            name: name,
            iconName: iconName,
            colorHex: colorHex,
            triggerType: triggerType,
            triggerData: triggerData
        )
        saveContext()
    }

    // MARK: - Delete Routine

    func deleteRoutine(_ routine: Routine) {
        // Cancel any scheduled notifications for this routine
        NotificationService.shared.cancelRoutineNotifications(routineId: routine.id)

        viewContext.delete(routine)
        saveContext()
    }

    func deleteRoutines(at offsets: IndexSet, from list: [Routine]) {
        for index in offsets {
            let routine = list[index]
            deleteRoutine(routine)
        }
    }

    // MARK: - Toggle Active Status

    func toggleRoutineActive(_ routine: Routine) {
        routine.toggleActive()

        // If activating and it's a time-based routine, schedule notification
        if routine.isActive && routine.triggerType == "time" {
            scheduleRoutineNotification(routine)
        } else if !routine.isActive {
            // If deactivating, cancel notifications
            NotificationService.shared.cancelRoutineNotifications(routineId: routine.id)
        }

        saveContext()
    }

    // MARK: - Get Next Scheduled Routine

    func getNextScheduledRoutine() -> Routine? {
        return activeRoutines
            .compactMap { routine -> (Routine, Date)? in
                guard let nextTime = routine.nextScheduledTime() else { return nil }
                return (routine, nextTime)
            }
            .sorted { $0.1 < $1.1 }
            .first?.0
    }

    // MARK: - Get Active Routine at Time

    func getActiveRoutine(at date: Date = Date()) -> Routine? {
        return activeRoutines.first { routine in
            routine.shouldTrigger(at: date)
        }
    }

    // MARK: - Filter Routines

    func filterRoutines(by searchText: String) -> [Routine] {
        guard !searchText.isEmpty else {
            return routines
        }

        return routines.filter { routine in
            routine.name.localizedCaseInsensitiveContains(searchText)
        }
    }

    func filterRoutinesByType(_ triggerType: String) -> [Routine] {
        return routines.filter { $0.triggerType == triggerType }
    }

    // MARK: - Execute Routine

    func executeRoutine(_ routine: Routine) {
        for action in routine.actionsArray {
            action.execute { result in
                switch result {
                case .success:
                    break
                case .failure:
                    break
                }
            }
        }

        routine.lastModified = Date()
        saveContext()
    }

    // MARK: - Schedule Notifications

    func scheduleRoutineNotification(_ routine: Routine) {
        Task {
            do {
                try await NotificationService.shared.scheduleRoutineTrigger(routine: routine)
            } catch {
                await MainActor.run {
                    self.errorMessage = "Failed to schedule notification: \(error.localizedDescription)"
                }
            }
        }
    }

    func scheduleAllActiveRoutineNotifications() {
        for routine in activeRoutines where routine.triggerType == "time" {
            scheduleRoutineNotification(routine)
        }
    }

    // MARK: - Statistics

    func getTotalRoutinesCount() -> Int {
        return routines.count
    }

    func getActiveRoutinesCount() -> Int {
        return activeRoutines.count
    }

    func getInactiveRoutinesCount() -> Int {
        return inactiveRoutines.count
    }

    func getRoutinesCountByType(_ type: String) -> Int {
        return routines.filter { $0.triggerType == type }.count
    }

    // MARK: - Validation

    func isRoutineNameValid(_ name: String) -> Bool {
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func isRoutineNameUnique(_ name: String, excluding routine: Routine? = nil) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return !routines.contains { existingRoutine in
            guard existingRoutine != routine else { return false }
            return existingRoutine.name.lowercased() == trimmedName
        }
    }

    // MARK: - Save Context

    private func saveContext() {
        do {
            if viewContext.hasChanges {
                try viewContext.save()
                fetchRoutines()
            }
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
            print("Error saving context: \(error.localizedDescription)")
        }
    }

    // MARK: - Error Handling

    func clearError() {
        errorMessage = nil
    }
}
