import XCTest
import CoreData
import Combine
@testable import Nocturna

final class FocusViewModelTests: XCTestCase {

    var viewModel: FocusViewModel!
    var context: NSManagedObjectContext!
    var cancellables: Set<AnyCancellable>!

    override func setUpWithError() throws {
        let persistenceController = PersistenceController(inMemory: true)
        context = persistenceController.container.viewContext
        viewModel = FocusViewModel(context: context)
        cancellables = Set<AnyCancellable>()
    }

    override func tearDownWithError() throws {
        cancellables = nil
        viewModel = nil
        context = nil
    }

    // MARK: - Start Focus Mode Tests

    func testStartFocusMode() throws {
        // Given
        let duration = 3600 // 1 hour
        let blockedApps = ["com.instagram.app", "com.twitter.app"]

        // When
        let session = viewModel.startFocusMode(duration: duration, blockedApps: blockedApps)

        // Then
        XCTAssertNotNil(session)
        XCTAssertEqual(session.duration, Int32(duration))
        XCTAssertEqual(session.blockedAppsArray, blockedApps)
        XCTAssertTrue(viewModel.isActive)
        XCTAssertNotNil(viewModel.activeFocusSession)
    }

    func testStartFocusModeEndsExistingSession() throws {
        // Given
        let session1 = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        XCTAssertNotNil(viewModel.activeFocusSession)

        // When
        let session2 = viewModel.startFocusMode(duration: 1800, blockedApps: [])

        // Then
        XCTAssertNotEqual(session1.id, session2.id)
        XCTAssertFalse(session1.wasCompleted) // First session ended early
        XCTAssertTrue(viewModel.isActive)
    }

    // MARK: - Stop Focus Mode Tests

    func testStopFocusMode() throws {
        // Given
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        XCTAssertTrue(viewModel.isActive)

        // When
        viewModel.stopFocusMode()

        // Then
        XCTAssertFalse(viewModel.isActive)
        XCTAssertNil(viewModel.activeFocusSession)
    }

    func testStopFocusModeMarksCompleted() throws {
        // Given
        let session = viewModel.startFocusMode(duration: 3600, blockedApps: [])

        // When
        viewModel.stopFocusMode()

        // Then
        XCTAssertTrue(session.wasCompleted)
        XCTAssertNotNil(session.endTime)
    }

    // MARK: - End Early Tests

    func testEndFocusModeEarly() throws {
        // Given
        let session = viewModel.startFocusMode(duration: 3600, blockedApps: [])

        // When
        viewModel.endFocusMode(early: true)

        // Then
        XCTAssertFalse(session.wasCompleted)
        XCTAssertNotNil(session.endTime)
        XCTAssertGreaterThan(session.overrideCount, 0)
    }

    // MARK: - Extend Session Tests

    func testExtendFocusMode() throws {
        // Given
        let session = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        let originalDuration = session.duration

        // When
        viewModel.extendFocusMode(by: 1800) // Add 30 minutes

        // Then
        XCTAssertEqual(session.duration, originalDuration + 1800)
    }

    // MARK: - App Blocking Tests

    func testIsAppBlocked() throws {
        // Given
        let blockedApp = "com.instagram.app"
        let allowedApp = "com.apple.safari"
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: [blockedApp])

        // When & Then
        XCTAssertTrue(viewModel.isAppBlocked(blockedApp))
        XCTAssertFalse(viewModel.isAppBlocked(allowedApp))
    }

    func testIsAppBlockedWhenInactive() throws {
        // Given
        let blockedApp = "com.instagram.app"

        // When & Then
        XCTAssertFalse(viewModel.isAppBlocked(blockedApp))
    }

    func testGetBlockedApps() throws {
        // Given
        let blockedApps = ["com.instagram.app", "com.twitter.app", "com.tiktok.app"]
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: blockedApps)

        // When
        let retrievedApps = viewModel.getBlockedApps()

        // Then
        XCTAssertEqual(retrievedApps.count, 3)
        XCTAssertEqual(Set(retrievedApps), Set(blockedApps))
    }

    func testGetBlockedAppsCount() throws {
        // Given
        let blockedApps = ["com.instagram.app", "com.twitter.app"]
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: blockedApps)

        // When
        let count = viewModel.getBlockedAppsCount()

        // Then
        XCTAssertEqual(count, 2)
    }

    // MARK: - Statistics Tests

    func testGetTodayFocusSessions() throws {
        // Given
        let session1 = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        viewModel.stopFocusMode()

        let session2 = viewModel.startFocusMode(duration: 1800, blockedApps: [])
        viewModel.stopFocusMode()

        // Create an old session (yesterday)
        let oldSession = FocusSession(context: context, duration: 3600, blockedApps: [])
        oldSession.startTime = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        oldSession.complete()
        try context.save()

        // When
        let todaySessions = viewModel.getTodayFocusSessions()

        // Then
        XCTAssertEqual(todaySessions.count, 2)
        XCTAssertTrue(todaySessions.contains(where: { $0.id == session1.id }))
        XCTAssertTrue(todaySessions.contains(where: { $0.id == session2.id }))
    }

    func testGetTodayCompletedSessions() throws {
        // Given
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        viewModel.stopFocusMode() // Completed

        _ = viewModel.startFocusMode(duration: 1800, blockedApps: [])
        viewModel.endFocusMode(early: true) // Not completed

        // When
        let completed = viewModel.getTodayCompletedSessions()

        // Then
        XCTAssertEqual(completed.count, 1)
        XCTAssertTrue(completed[0].wasCompleted)
    }

    func testGetTodayFocusTime() throws {
        // Given
        let duration1 = 3600
        let duration2 = 1800

        let session1 = viewModel.startFocusMode(duration: duration1, blockedApps: [])
        viewModel.stopFocusMode()

        let session2 = viewModel.startFocusMode(duration: duration2, blockedApps: [])
        viewModel.stopFocusMode()

        // When
        let totalTime = viewModel.getTodayFocusTime()

        // Then
        // Allow some tolerance for test execution time
        XCTAssertGreaterThan(totalTime, TimeInterval(duration1 + duration2) * 0.9)
        XCTAssertLessThan(totalTime, TimeInterval(duration1 + duration2) * 1.1)
    }

    func testGetCompletedSessionsCount() throws {
        // Given
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        viewModel.stopFocusMode() // Completed

        _ = viewModel.startFocusMode(duration: 1800, blockedApps: [])
        viewModel.stopFocusMode() // Completed

        _ = viewModel.startFocusMode(duration: 900, blockedApps: [])
        viewModel.endFocusMode(early: true) // Not completed

        // When
        let count = viewModel.getCompletedSessionsCount()

        // Then
        XCTAssertEqual(count, 2)
    }

    func testGetAverageSessionDuration() throws {
        // Given
        let session1 = FocusSession(context: context, duration: 3600, blockedApps: [])
        session1.startTime = Date().addingTimeInterval(-7200)
        session1.endTime = Date().addingTimeInterval(-3600)
        session1.wasCompleted = true

        let session2 = FocusSession(context: context, duration: 1800, blockedApps: [])
        session2.startTime = Date().addingTimeInterval(-3600)
        session2.endTime = Date().addingTimeInterval(-1800)
        session2.wasCompleted = true

        try context.save()
        viewModel.fetchFocusSessions()

        // When
        let average = viewModel.getAverageSessionDuration()

        // Then
        let expectedAverage = (3600.0 + 1800.0) / 2.0
        XCTAssertEqual(average, expectedAverage, accuracy: 10.0)
    }

    // MARK: - Session Progress Tests

    func testGetSessionProgress() throws {
        // Given
        let duration = 3600
        let session = viewModel.startFocusMode(duration: duration, blockedApps: [])

        // Set start time to 30 minutes ago
        session.startTime = Date().addingTimeInterval(-1800)
        try context.save()

        // When
        let progress = viewModel.getSessionProgress()

        // Then
        XCTAssertGreaterThan(progress, 0.4) // Should be around 0.5
        XCTAssertLessThan(progress, 0.6)
    }

    func testGetSessionProgressPercentage() throws {
        // Given
        let duration = 3600
        let session = viewModel.startFocusMode(duration: duration, blockedApps: [])

        // Set start time to 30 minutes ago
        session.startTime = Date().addingTimeInterval(-1800)
        try context.save()

        // When
        let percentage = viewModel.getSessionProgressPercentage()

        // Then
        XCTAssertGreaterThan(percentage, 40)
        XCTAssertLessThan(percentage, 60)
    }

    // MARK: - Delete Session Tests

    func testDeleteSession() throws {
        // Given
        let session = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        viewModel.stopFocusMode()

        XCTAssertEqual(viewModel.focusSessions.count, 1)

        // When
        viewModel.deleteSession(session)

        // Then
        XCTAssertEqual(viewModel.focusSessions.count, 0)
    }

    func testDeleteActiveSession() throws {
        // Given
        let session = viewModel.startFocusMode(duration: 3600, blockedApps: [])
        XCTAssertTrue(viewModel.isActive)

        // When
        viewModel.deleteSession(session)

        // Then
        XCTAssertFalse(viewModel.isActive)
        XCTAssertNil(viewModel.activeFocusSession)
    }

    // MARK: - Validation Tests

    func testCanStartFocusMode() throws {
        // Given - no active session
        XCTAssertTrue(viewModel.canStartFocusMode())

        // When - start session
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: [])

        // Then
        XCTAssertFalse(viewModel.canStartFocusMode())

        // When - stop session
        viewModel.stopFocusMode()

        // Then
        XCTAssertTrue(viewModel.canStartFocusMode())
    }

    func testMinimumDuration() throws {
        XCTAssertEqual(viewModel.minimumDuration(), 900) // 15 minutes
    }

    func testMaximumDuration() throws {
        XCTAssertEqual(viewModel.maximumDuration(), 14400) // 4 hours
    }

    // MARK: - Recent Sessions Tests

    func testGetRecentSessions() throws {
        // Given - create 15 sessions
        for _ in 0..<15 {
            _ = viewModel.startFocusMode(duration: 3600, blockedApps: [])
            viewModel.stopFocusMode()
            Thread.sleep(forTimeInterval: 0.01) // Small delay to ensure different timestamps
        }

        // When
        let recentSessions = viewModel.getRecentSessions(limit: 10)

        // Then
        XCTAssertEqual(recentSessions.count, 10)
    }

    // MARK: - Error Handling Tests

    func testErrorMessageClearing() throws {
        // Given - manually set error
        viewModel.errorMessage = "Test error"
        XCTAssertNotNil(viewModel.errorMessage)

        // When
        viewModel.clearError()

        // Then
        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - Published Properties Tests

    func testIsActivePublisher() throws {
        // Given
        let expectation = XCTestExpectation(description: "Is active updated")
        var isActive = false

        viewModel.$isActive
            .dropFirst() // Skip initial value
            .sink { active in
                isActive = active
                expectation.fulfill()
            }
            .store(in: &cancellables)

        // When
        _ = viewModel.startFocusMode(duration: 3600, blockedApps: [])

        // Then
        wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(isActive)
    }

    // MARK: - Focus Streak Tests

    func testCalculateFocusStreak() throws {
        // Given - create sessions for consecutive days
        let calendar = Calendar.current

        for dayOffset in 0..<3 {
            let session = FocusSession(context: context, duration: 3600, blockedApps: [])
            let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date())!
            session.startTime = date
            session.endTime = date.addingTimeInterval(3600)
            session.wasCompleted = true
        }

        try context.save()

        // When
        viewModel.calculateFocusStreak()

        // Then
        XCTAssertGreaterThanOrEqual(viewModel.focusStreak, 3)
    }
}
