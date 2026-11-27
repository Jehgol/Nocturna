import CoreData

struct PersistenceController {
    static let shared = PersistenceController()

    // Preview instance for SwiftUI previews
    static var preview: PersistenceController = {
        let result = PersistenceController(inMemory: true)
        let viewContext = result.container.viewContext

        // Create sample data for previews
        createSampleData(in: viewContext)

        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }

        return result
    }()

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "Nocturna")

        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        } else {
            // Use App Group container for sharing data with extensions
            if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.appGroupIdentifier) {
                let storeURL = containerURL.appendingPathComponent("Nocturna.sqlite")
                let description = NSPersistentStoreDescription(url: storeURL)
                container.persistentStoreDescriptions = [description]
            }
        }

        container.loadPersistentStores { (storeDescription, error) in
            if let error = error as NSError? {
                /*
                 Typical reasons for an error here include:
                 * The parent directory does not exist, cannot be created, or disallows writing.
                 * The persistent store is not accessible, due to permissions or data protection when the device is locked.
                 * The device is out of space.
                 * The store could not be migrated to the current model version.
                 */
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    // MARK: - Sample Data for Previews

    private static func createSampleData(in context: NSManagedObjectContext) {
        // Sample Routine 1: Morning Routine
        let morningRoutine = Routine(context: context)
        morningRoutine.id = UUID()
        morningRoutine.name = "Morning Routine"
        morningRoutine.iconName = "sun.max.fill"
        morningRoutine.colorHex = "#FF9800"
        morningRoutine.isActive = true
        morningRoutine.triggerType = "time"
        morningRoutine.triggerValue = "{\"hour\": 7, \"minute\": 0}"
        morningRoutine.createdAt = Date()
        morningRoutine.lastModified = Date()

        // Sample Action for Morning Routine
        let morningLightAction = Action(context: context)
        morningLightAction.id = UUID()
        morningLightAction.type = "device"
        morningLightAction.targetId = "light-bedroom"
        morningLightAction.parameters = "{\"on\": true, \"brightness\": 100, \"transitionTime\": 30}"
        morningLightAction.order = 0
        morningLightAction.routine = morningRoutine

        // Sample Routine 2: Bedtime Routine
        let bedtimeRoutine = Routine(context: context)
        bedtimeRoutine.id = UUID()
        bedtimeRoutine.name = "Bedtime Routine"
        bedtimeRoutine.iconName = "moon.stars.fill"
        bedtimeRoutine.colorHex = "#8B7FD9"
        bedtimeRoutine.isActive = true
        bedtimeRoutine.triggerType = "time"
        bedtimeRoutine.triggerValue = "{\"hour\": 22, \"minute\": 30}"
        bedtimeRoutine.createdAt = Date()
        bedtimeRoutine.lastModified = Date()

        // Sample Action for Bedtime Routine
        let bedtimeLightAction = Action(context: context)
        bedtimeLightAction.id = UUID()
        bedtimeLightAction.type = "device"
        bedtimeLightAction.targetId = "light-bedroom"
        bedtimeLightAction.parameters = "{\"on\": true, \"brightness\": 20, \"transitionTime\": 60}"
        bedtimeLightAction.order = 0
        bedtimeLightAction.routine = bedtimeRoutine

        // Sample Routine 3: Focus Time
        let focusRoutine = Routine(context: context)
        focusRoutine.id = UUID()
        focusRoutine.name = "Deep Work Focus"
        focusRoutine.iconName = "brain.head.profile"
        focusRoutine.colorHex = "#4A90E2"
        focusRoutine.isActive = false
        focusRoutine.triggerType = "manual"
        focusRoutine.triggerValue = "{}"
        focusRoutine.createdAt = Date()
        focusRoutine.lastModified = Date()

        // Sample Focus Session
        let focusSession = FocusSession(context: context)
        focusSession.id = UUID()
        focusSession.startTime = Date().addingTimeInterval(-7200) // 2 hours ago
        focusSession.endTime = Date().addingTimeInterval(-3600) // 1 hour ago
        focusSession.duration = 3600 // 1 hour
        focusSession.blockedApps = "com.facebook.Facebook,com.instagram.Instagram,com.twitter.Twitter"
        focusSession.wasCompleted = true
        focusSession.overrideCount = 0

        // Sample Smart Device
        let bedroomLight = SmartDevice(context: context)
        bedroomLight.id = UUID()
        bedroomLight.name = "Bedroom Light"
        bedroomLight.deviceType = "light"
        bedroomLight.apiEndpoint = "http://192.168.1.100/api"
        bedroomLight.authToken = "demo-token-123"
        bedroomLight.isConnected = true
        bedroomLight.lastSeen = Date()

        // Sample Sleep Log
        let sleepLog = SleepLog(context: context)
        sleepLog.id = UUID()
        sleepLog.date = Date().startOfDay
        sleepLog.bedtime = Calendar.current.date(bySettingHour: 22, minute: 30, second: 0, of: Date())
        sleepLog.wakeTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date())
        sleepLog.quality = 4
        sleepLog.notes = "Slept well, felt refreshed"
    }

    // MARK: - Save Context

    func save() {
        let context = container.viewContext

        if context.hasChanges {
            do {
                try context.save()
            } catch {
                let nsError = error as NSError
                print("Error saving context: \(nsError), \(nsError.userInfo)")
                // In production, handle this error appropriately
            }
        }
    }

    // MARK: - Background Context Operations

    /// Perform background task
    func performBackgroundTask(_ block: @escaping (NSManagedObjectContext) -> Void) {
        container.performBackgroundTask(block)
    }

    /// Create a new background context
    func newBackgroundContext() -> NSManagedObjectContext {
        return container.newBackgroundContext()
    }
}
