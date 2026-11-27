import XCTest
import CoreData
import Combine
@testable import Nocturna

final class RoutineViewModelTests: XCTestCase {

    var viewModel: RoutineViewModel!
    var context: NSManagedObjectContext!
    var cancellables: Set<AnyCancellable>!

    override func setUpWithError() throws {
        let persistenceController = PersistenceController(inMemory: true)
        context = persistenceController.container.viewContext
        viewModel = RoutineViewModel(context: context)
        cancellables = Set<AnyCancellable>()
    }

    override func tearDownWithError() throws {
        cancellables = nil
        viewModel = nil
        context = nil
    }

    // MARK: - Creation Tests

    func testCreateValidRoutine() throws {
        // Given
        let name = "Morning Workout"
        let iconName = "figure.run"
        let colorHex = "#FF5733"
        let triggerType = "time"

        // When
        let routine = viewModel.createRoutine(
            name: name,
            iconName: iconName,
            colorHex: colorHex,
            triggerType: triggerType
        )

        // Then
        XCTAssertNotNil(routine)
        XCTAssertEqual(routine?.name, name)
        XCTAssertEqual(viewModel.routines.count, 1)
        XCTAssertNil(viewModel.errorMessage)
    }

    func testCreateRoutineWithEmptyName() throws {
        // Given
        let name = ""

        // When
        let routine = viewModel.createRoutine(
            name: name,
            iconName: "moon",
            colorHex: "#000000",
            triggerType: "time"
        )

        // Then
        XCTAssertNil(routine)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.routines.count, 0)
    }

    func testCreateRoutineWithTriggerData() throws {
        // Given
        let triggerData = TriggerData(hour: 7, minute: 30, latitude: nil, longitude: nil, radius: nil, daysOfWeek: [2, 3, 4, 5, 6])

        // When
        let routine = viewModel.createRoutine(
            name: "Wake Up",
            iconName: "sun.max",
            colorHex: "#FFA500",
            triggerType: "time",
            triggerData: triggerData
        )

        // Then
        XCTAssertNotNil(routine)
        XCTAssertEqual(routine?.triggerData?.hour, 7)
        XCTAssertEqual(routine?.triggerData?.minute, 30)
    }

    // MARK: - Update Tests

    func testUpdateRoutineName() throws {
        // Given
        let routine = viewModel.createRoutine(
            name: "Old Name",
            iconName: "moon",
            colorHex: "#000000",
            triggerType: "time"
        )!

        // When
        viewModel.updateRoutine(routine, name: "New Name")

        // Then
        XCTAssertEqual(routine.name, "New Name")
    }

    func testUpdateMultipleProperties() throws {
        // Given
        let routine = viewModel.createRoutine(
            name: "Test",
            iconName: "moon",
            colorHex: "#000000",
            triggerType: "time"
        )!

        // When
        viewModel.updateRoutine(
            routine,
            name: "Updated",
            iconName: "sun.max",
            colorHex: "#FFFFFF"
        )

        // Then
        XCTAssertEqual(routine.name, "Updated")
        XCTAssertEqual(routine.iconName, "sun.max")
        XCTAssertEqual(routine.colorHex, "#FFFFFF")
    }

    // MARK: - Delete Tests

    func testDeleteRoutine() throws {
        // Given
        let routine = viewModel.createRoutine(
            name: "To Delete",
            iconName: "trash",
            colorHex: "#FF0000",
            triggerType: "manual"
        )!

        XCTAssertEqual(viewModel.routines.count, 1)

        // When
        viewModel.deleteRoutine(routine)

        // Then
        XCTAssertEqual(viewModel.routines.count, 0)
    }

    func testDeleteMultipleRoutines() throws {
        // Given
        _ = viewModel.createRoutine(name: "Routine 1", iconName: "moon", colorHex: "#000000", triggerType: "time")
        _ = viewModel.createRoutine(name: "Routine 2", iconName: "sun", colorHex: "#FFFFFF", triggerType: "time")
        _ = viewModel.createRoutine(name: "Routine 3", iconName: "star", colorHex: "#FFA500", triggerType: "manual")

        XCTAssertEqual(viewModel.routines.count, 3)

        // When
        viewModel.deleteRoutines(at: IndexSet([0, 2]), from: viewModel.routines)

        // Then
        XCTAssertEqual(viewModel.routines.count, 1)
        XCTAssertEqual(viewModel.routines[0].name, "Routine 2")
    }

    // MARK: - Toggle Active Tests

    func testToggleRoutineActive() throws {
        // Given
        let routine = viewModel.createRoutine(
            name: "Test",
            iconName: "moon",
            colorHex: "#000000",
            triggerType: "time"
        )!

        let initialState = routine.isActive

        // When
        viewModel.toggleRoutineActive(routine)

        // Then
        XCTAssertNotEqual(routine.isActive, initialState)
    }

    func testToggleUpdatesActiveAndInactiveLists() throws {
        // Given
        let routine = viewModel.createRoutine(
            name: "Test",
            iconName: "moon",
            colorHex: "#000000",
            triggerType: "time"
        )!

        XCTAssertEqual(viewModel.activeRoutines.count, 1)
        XCTAssertEqual(viewModel.inactiveRoutines.count, 0)

        // When
        viewModel.toggleRoutineActive(routine)

        // Then
        XCTAssertEqual(viewModel.activeRoutines.count, 0)
        XCTAssertEqual(viewModel.inactiveRoutines.count, 1)
    }

    // MARK: - Filter Tests

    func testFilterRoutinesBySearchText() throws {
        // Given
        _ = viewModel.createRoutine(name: "Morning Routine", iconName: "sun.max", colorHex: "#FFA500", triggerType: "time")
        _ = viewModel.createRoutine(name: "Evening Routine", iconName: "moon", colorHex: "#000080", triggerType: "time")
        _ = viewModel.createRoutine(name: "Workout", iconName: "figure.run", colorHex: "#FF0000", triggerType: "manual")

        // When
        let filtered = viewModel.filterRoutines(by: "routine")

        // Then
        XCTAssertEqual(filtered.count, 2)
        XCTAssertTrue(filtered.allSatisfy { $0.name.localizedCaseInsensitiveContains("routine") })
    }

    func testFilterRoutinesByType() throws {
        // Given
        _ = viewModel.createRoutine(name: "Time 1", iconName: "clock", colorHex: "#000000", triggerType: "time")
        _ = viewModel.createRoutine(name: "Time 2", iconName: "clock", colorHex: "#000000", triggerType: "time")
        _ = viewModel.createRoutine(name: "Manual 1", iconName: "hand.tap", colorHex: "#000000", triggerType: "manual")

        // When
        let timeRoutines = viewModel.filterRoutinesByType("time")

        // Then
        XCTAssertEqual(timeRoutines.count, 2)
        XCTAssertTrue(timeRoutines.allSatisfy { $0.triggerType == "time" })
    }

    func testFilterWithEmptySearchText() throws {
        // Given
        _ = viewModel.createRoutine(name: "Routine 1", iconName: "moon", colorHex: "#000000", triggerType: "time")
        _ = viewModel.createRoutine(name: "Routine 2", iconName: "sun", colorHex: "#FFFFFF", triggerType: "manual")

        // When
        let filtered = viewModel.filterRoutines(by: "")

        // Then
        XCTAssertEqual(filtered.count, 2)
    }

    // MARK: - Next Scheduled Routine Tests

    func testGetNextScheduledRoutine() throws {
        // Given
        let now = Date()
        let calendar = Calendar.current

        // Create routine scheduled for 1 hour from now
        let futureHour = calendar.component(.hour, from: now.addingTimeInterval(3600))
        let futureMinute = calendar.component(.minute, from: now.addingTimeInterval(3600))

        let routine1 = viewModel.createRoutine(
            name: "Future Routine",
            iconName: "clock",
            colorHex: "#000000",
            triggerType: "time",
            triggerData: TriggerData(hour: futureHour, minute: futureMinute, latitude: nil, longitude: nil, radius: nil, daysOfWeek: nil)
        )!

        // Create routine scheduled for 2 hours from now
        let laterHour = calendar.component(.hour, from: now.addingTimeInterval(7200))
        let laterMinute = calendar.component(.minute, from: now.addingTimeInterval(7200))

        _ = viewModel.createRoutine(
            name: "Later Routine",
            iconName: "clock",
            colorHex: "#000000",
            triggerType: "time",
            triggerData: TriggerData(hour: laterHour, minute: laterMinute, latitude: nil, longitude: nil, radius: nil, daysOfWeek: nil)
        )

        // When
        let nextRoutine = viewModel.getNextScheduledRoutine()

        // Then
        XCTAssertNotNil(nextRoutine)
        XCTAssertEqual(nextRoutine?.name, routine1.name)
    }

    // MARK: - Statistics Tests

    func testGetTotalRoutinesCount() throws {
        // Given
        _ = viewModel.createRoutine(name: "Routine 1", iconName: "moon", colorHex: "#000000", triggerType: "time")
        _ = viewModel.createRoutine(name: "Routine 2", iconName: "sun", colorHex: "#FFFFFF", triggerType: "manual")

        // When
        let count = viewModel.getTotalRoutinesCount()

        // Then
        XCTAssertEqual(count, 2)
    }

    func testGetActiveRoutinesCount() throws {
        // Given
        let routine1 = viewModel.createRoutine(name: "Active", iconName: "moon", colorHex: "#000000", triggerType: "time")!
        _ = viewModel.createRoutine(name: "Also Active", iconName: "sun", colorHex: "#FFFFFF", triggerType: "time")

        // Toggle one to inactive
        viewModel.toggleRoutineActive(routine1)

        // When
        let activeCount = viewModel.getActiveRoutinesCount()
        let inactiveCount = viewModel.getInactiveRoutinesCount()

        // Then
        XCTAssertEqual(activeCount, 1)
        XCTAssertEqual(inactiveCount, 1)
    }

    func testGetRoutinesCountByType() throws {
        // Given
        _ = viewModel.createRoutine(name: "Time 1", iconName: "clock", colorHex: "#000000", triggerType: "time")
        _ = viewModel.createRoutine(name: "Time 2", iconName: "clock", colorHex: "#000000", triggerType: "time")
        _ = viewModel.createRoutine(name: "Manual", iconName: "hand.tap", colorHex: "#000000", triggerType: "manual")
        _ = viewModel.createRoutine(name: "Location", iconName: "location", colorHex: "#000000", triggerType: "location")

        // When
        let timeCount = viewModel.getRoutinesCountByType("time")
        let manualCount = viewModel.getRoutinesCountByType("manual")
        let locationCount = viewModel.getRoutinesCountByType("location")

        // Then
        XCTAssertEqual(timeCount, 2)
        XCTAssertEqual(manualCount, 1)
        XCTAssertEqual(locationCount, 1)
    }

    // MARK: - Validation Tests

    func testIsRoutineNameValid() throws {
        // Given
        let validName = "Morning Routine"
        let emptyName = ""
        let whitespaceName = "   "

        // Then
        XCTAssertTrue(viewModel.isRoutineNameValid(validName))
        XCTAssertFalse(viewModel.isRoutineNameValid(emptyName))
        XCTAssertFalse(viewModel.isRoutineNameValid(whitespaceName))
    }

    func testIsRoutineNameUnique() throws {
        // Given
        let routine1 = viewModel.createRoutine(name: "Morning Routine", iconName: "sun", colorHex: "#FFA500", triggerType: "time")!

        // When & Then
        XCTAssertFalse(viewModel.isRoutineNameUnique("Morning Routine"))
        XCTAssertFalse(viewModel.isRoutineNameUnique("morning routine")) // Case insensitive
        XCTAssertTrue(viewModel.isRoutineNameUnique("Evening Routine"))

        // Excluding the routine itself should return true
        XCTAssertTrue(viewModel.isRoutineNameUnique("Morning Routine", excluding: routine1))
    }

    // MARK: - Execute Routine Tests

    func testExecuteRoutine() throws {
        // Given
        let routine = viewModel.createRoutine(name: "Test", iconName: "play", colorHex: "#00FF00", triggerType: "manual")!

        let action = Action(context: context)
        action.id = UUID()
        action.type = "notification"
        action.targetId = "test-notification"
        action.parameters = "{}"
        action.order = 0

        routine.addToActions(action)

        let lastModified = routine.lastModified

        // Wait a bit to ensure timestamp changes
        Thread.sleep(forTimeInterval: 0.1)

        // When
        viewModel.executeRoutine(routine)

        // Then
        XCTAssertGreaterThan(routine.lastModified, lastModified)
    }

    // MARK: - Error Handling Tests

    func testErrorMessageClearing() throws {
        // Given
        _ = viewModel.createRoutine(name: "", iconName: "moon", colorHex: "#000000", triggerType: "time")
        XCTAssertNotNil(viewModel.errorMessage)

        // When
        viewModel.clearError()

        // Then
        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - Published Properties Tests

    func testRoutinesPublisher() throws {
        // Given
        let expectation = XCTestExpectation(description: "Routines updated")
        var receivedCount = 0

        viewModel.$routines
            .dropFirst() // Skip initial value
            .sink { routines in
                receivedCount = routines.count
                if receivedCount == 1 {
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)

        // When
        _ = viewModel.createRoutine(name: "Test", iconName: "moon", colorHex: "#000000", triggerType: "time")

        // Then
        wait(for: [expectation], timeout: 1.0)
        XCTAssertEqual(receivedCount, 1)
    }
}
