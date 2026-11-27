import XCTest
import CoreData
@testable import Nocturna

final class CoreDataTests: XCTestCase {

    var persistenceController: PersistenceController!
    var context: NSManagedObjectContext!

    override func setUpWithError() throws {
        // Use in-memory store for testing
        persistenceController = PersistenceController(inMemory: true)
        context = persistenceController.container.viewContext
    }

    override func tearDownWithError() throws {
        context = nil
        persistenceController = nil
    }

    // MARK: - Routine Tests

    func testCreateRoutine() throws {
        // Given
        let routineName = "Morning Routine"
        let iconName = "sun.max.fill"
        let colorHex = "#FF5733"
        let triggerType = "time"

        // When
        let routine = Routine(
            context: context,
            name: routineName,
            iconName: iconName,
            colorHex: colorHex,
            triggerType: triggerType
        )

        try context.save()

        // Then
        XCTAssertNotNil(routine.id)
        XCTAssertEqual(routine.name, routineName)
        XCTAssertEqual(routine.iconName, iconName)
        XCTAssertEqual(routine.colorHex, colorHex)
        XCTAssertEqual(routine.triggerType, triggerType)
        XCTAssertTrue(routine.isActive)
        XCTAssertNotNil(routine.createdAt)
        XCTAssertNotNil(routine.lastModified)
    }

    func testFetchRoutines() throws {
        // Given
        _ = Routine(context: context, name: "Routine 1", iconName: "moon", colorHex: "#000000", triggerType: "time")
        _ = Routine(context: context, name: "Routine 2", iconName: "sun", colorHex: "#FFFFFF", triggerType: "manual")
        try context.save()

        // When
        let fetchRequest: NSFetchRequest<Routine> = Routine.fetchRequest()
        let routines = try context.fetch(fetchRequest)

        // Then
        XCTAssertEqual(routines.count, 2)
    }

    func testUpdateRoutine() throws {
        // Given
        let routine = Routine(context: context, name: "Old Name", iconName: "moon", colorHex: "#000000", triggerType: "time")
        try context.save()

        // When
        routine.update(name: "New Name", iconName: "sun.max", colorHex: "#FFFFFF")
        try context.save()

        // Then
        XCTAssertEqual(routine.name, "New Name")
        XCTAssertEqual(routine.iconName, "sun.max")
        XCTAssertEqual(routine.colorHex, "#FFFFFF")
    }

    func testDeleteRoutine() throws {
        // Given
        let routine = Routine(context: context, name: "Test", iconName: "moon", colorHex: "#000000", triggerType: "time")
        try context.save()

        let fetchRequest: NSFetchRequest<Routine> = Routine.fetchRequest()
        XCTAssertEqual(try context.fetch(fetchRequest).count, 1)

        // When
        context.delete(routine)
        try context.save()

        // Then
        XCTAssertEqual(try context.fetch(fetchRequest).count, 0)
    }

    func testToggleRoutineActive() throws {
        // Given
        let routine = Routine(context: context, name: "Test", iconName: "moon", colorHex: "#000000", triggerType: "time")
        try context.save()

        let initialState = routine.isActive

        // When
        routine.toggleActive()
        try context.save()

        // Then
        XCTAssertNotEqual(routine.isActive, initialState)
    }

    // MARK: - Routine Trigger Data Tests

    func testSetTimeTriggerData() throws {
        // Given
        let routine = Routine(context: context, name: "Test", iconName: "moon", colorHex: "#000000", triggerType: "time")
        let triggerData = TriggerData(hour: 9, minute: 30, latitude: nil, longitude: nil, radius: nil, daysOfWeek: [2, 3, 4, 5, 6])

        // When
        routine.setTriggerData(triggerData)
        try context.save()

        // Then
        let retrievedData = routine.triggerData
        XCTAssertNotNil(retrievedData)
        XCTAssertEqual(retrievedData?.hour, 9)
        XCTAssertEqual(retrievedData?.minute, 30)
        XCTAssertEqual(retrievedData?.daysOfWeek, [2, 3, 4, 5, 6])
    }

    func testSetLocationTriggerData() throws {
        // Given
        let routine = Routine(context: context, name: "Test", iconName: "moon", colorHex: "#000000", triggerType: "location")
        let triggerData = TriggerData(hour: nil, minute: nil, latitude: 37.7749, longitude: -122.4194, radius: 500, daysOfWeek: nil)

        // When
        routine.setTriggerData(triggerData)
        try context.save()

        // Then
        let retrievedData = routine.triggerData
        XCTAssertNotNil(retrievedData)
        XCTAssertEqual(retrievedData?.latitude, 37.7749)
        XCTAssertEqual(retrievedData?.longitude, -122.4194)
        XCTAssertEqual(retrievedData?.radius, 500)
    }

    // MARK: - Routine-Action Relationship Tests

    func testRoutineActionsRelationship() throws {
        // Given
        let routine = Routine(context: context, name: "Test", iconName: "moon", colorHex: "#000000", triggerType: "time")

        let action1 = Action(context: context)
        action1.id = UUID()
        action1.type = "device"
        action1.targetId = "light-1"
        action1.parameters = "{\"state\":\"on\"}"
        action1.order = 0

        let action2 = Action(context: context)
        action2.id = UUID()
        action2.type = "device"
        action2.targetId = "light-2"
        action2.parameters = "{\"brightness\":80}"
        action2.order = 1

        // When
        routine.addToActions(action1)
        routine.addToActions(action2)
        try context.save()

        // Then
        XCTAssertEqual(routine.actionsArray.count, 2)
        XCTAssertEqual(routine.actionsArray[0].order, 0)
        XCTAssertEqual(routine.actionsArray[1].order, 1)
    }

    func testCascadeDeleteRoutineDeletesActions() throws {
        // Given
        let routine = Routine(context: context, name: "Test", iconName: "moon", colorHex: "#000000", triggerType: "time")

        let action = Action(context: context)
        action.id = UUID()
        action.type = "device"
        action.targetId = "light-1"
        action.parameters = "{}"
        action.order = 0

        routine.addToActions(action)
        try context.save()

        // When
        context.delete(routine)
        try context.save()

        // Then
        let fetchRequest: NSFetchRequest<Action> = Action.fetchRequest()
        let actions = try context.fetch(fetchRequest)
        XCTAssertEqual(actions.count, 0) // Should be cascade deleted
    }

    // MARK: - Focus Session Tests

    func testCreateFocusSession() throws {
        // Given
        let duration = 3600 // 1 hour
        let blockedApps = ["com.instagram.app", "com.twitter.app"]

        // When
        let session = FocusSession(context: context, duration: duration, blockedApps: blockedApps)
        try context.save()

        // Then
        XCTAssertNotNil(session.id)
        XCTAssertNotNil(session.startTime)
        XCTAssertEqual(session.duration, Int32(duration))
        XCTAssertEqual(session.blockedAppsArray, blockedApps)
        XCTAssertFalse(session.wasCompleted)
        XCTAssertEqual(session.overrideCount, 0)
    }

    func testFocusSessionCompletion() throws {
        // Given
        let session = FocusSession(context: context, duration: 3600, blockedApps: [])
        try context.save()

        // When
        session.complete()
        try context.save()

        // Then
        XCTAssertTrue(session.wasCompleted)
        XCTAssertNotNil(session.endTime)
    }

    func testFocusSessionEarlyEnd() throws {
        // Given
        let session = FocusSession(context: context, duration: 3600, blockedApps: [])
        try context.save()

        // When
        session.endEarly()
        try context.save()

        // Then
        XCTAssertFalse(session.wasCompleted)
        XCTAssertNotNil(session.endTime)
    }

    func testFocusSessionOverrideCount() throws {
        // Given
        let session = FocusSession(context: context, duration: 3600, blockedApps: [])
        try context.save()

        // When
        session.recordOverride()
        session.recordOverride()
        try context.save()

        // Then
        XCTAssertEqual(session.overrideCount, 2)
    }

    func testFocusSessionTimeRemaining() throws {
        // Given
        let duration = 3600
        let session = FocusSession(context: context, duration: duration, blockedApps: [])

        // Manually set start time to 30 minutes ago
        session.startTime = Date().addingTimeInterval(-1800)
        try context.save()

        // When
        let timeRemaining = session.timeRemaining

        // Then
        XCTAssertGreaterThan(timeRemaining, 1700) // Should be ~1800 seconds remaining
        XCTAssertLessThan(timeRemaining, 1900)
    }

    func testFocusSessionProgress() throws {
        // Given
        let duration = 3600
        let session = FocusSession(context: context, duration: duration, blockedApps: [])

        // Set start time to 1 hour ago (should be 100% complete)
        session.startTime = Date().addingTimeInterval(-3600)
        try context.save()

        // When
        let progress = session.progress

        // Then
        XCTAssertGreaterThanOrEqual(progress, 0.99) // Should be ~1.0
        XCTAssertLessThanOrEqual(progress, 1.0)
    }

    // MARK: - Sleep Log Tests

    func testCreateSleepLog() throws {
        // Given
        let date = Date()
        let bedtime = Calendar.current.date(bySettingHour: 22, minute: 30, second: 0, of: date)!
        let wakeTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: date.addingTimeInterval(86400))!

        // When
        let sleepLog = SleepLog(context: context)
        sleepLog.id = UUID()
        sleepLog.date = date
        sleepLog.bedtime = bedtime
        sleepLog.wakeTime = wakeTime
        sleepLog.quality = 4
        sleepLog.notes = "Slept well"

        try context.save()

        // Then
        XCTAssertNotNil(sleepLog.id)
        XCTAssertEqual(sleepLog.quality, 4)
        XCTAssertEqual(sleepLog.notes, "Slept well")
    }

    func testSleepLogDuration() throws {
        // Given
        let date = Date()
        let bedtime = Calendar.current.date(bySettingHour: 22, minute: 0, second: 0, of: date)!
        let wakeTime = Calendar.current.date(bySettingHour: 6, minute: 0, second: 0, of: date.addingTimeInterval(86400))!

        let sleepLog = SleepLog(context: context)
        sleepLog.id = UUID()
        sleepLog.date = date
        sleepLog.bedtime = bedtime
        sleepLog.wakeTime = wakeTime
        sleepLog.quality = 4

        try context.save()

        // When
        let duration = sleepLog.duration

        // Then
        XCTAssertEqual(duration, 8 * 3600) // 8 hours in seconds
    }

    // MARK: - Smart Device Tests

    func testCreateSmartDevice() throws {
        // Given
        let deviceName = "Living Room Light"
        let deviceType = "philips_hue"
        let endpoint = "192.168.1.100/1"
        let authToken = "test-api-key"

        // When
        let device = SmartDevice(context: context)
        device.id = UUID()
        device.name = deviceName
        device.type = deviceType
        device.apiEndpoint = endpoint
        device.authToken = authToken
        device.isConnected = true

        try context.save()

        // Then
        XCTAssertNotNil(device.id)
        XCTAssertEqual(device.name, deviceName)
        XCTAssertEqual(device.type, deviceType)
        XCTAssertEqual(device.apiEndpoint, endpoint)
        XCTAssertTrue(device.isConnected)
    }

    // MARK: - Performance Tests

    func testFetchPerformance() throws {
        // Given - create 100 routines
        for i in 0..<100 {
            _ = Routine(context: context, name: "Routine \(i)", iconName: "moon", colorHex: "#000000", triggerType: "time")
        }
        try context.save()

        // Measure fetch performance
        measure {
            let fetchRequest: NSFetchRequest<Routine> = Routine.fetchRequest()
            _ = try? context.fetch(fetchRequest)
        }
    }

    func testBatchInsertPerformance() throws {
        measure {
            for i in 0..<100 {
                _ = Routine(context: context, name: "Routine \(i)", iconName: "moon", colorHex: "#000000", triggerType: "time")
            }
            try? context.save()
        }
    }
}
