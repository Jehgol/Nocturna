import XCTest
@testable import Nocturna

final class DateExtensionTests: XCTestCase {

    // MARK: - Time String Tests

    func testTimeString() throws {
        // Given
        let calendar = Calendar.current
        let date = calendar.date(bySettingHour: 9, minute: 30, second: 0, of: Date())!

        // When
        let timeString = date.timeString()

        // Then
        XCTAssertTrue(timeString.contains("9") || timeString.contains("09"))
        XCTAssertTrue(timeString.contains("30"))
    }

    func testTimeStringAMPM() throws {
        // Given - 2:45 PM
        let calendar = Calendar.current
        let date = calendar.date(bySettingHour: 14, minute: 45, second: 0, of: Date())!

        // When
        let timeString = date.timeString()

        // Then
        // Depending on locale, should show 2:45 PM or 14:45
        XCTAssertTrue(timeString.contains("2") || timeString.contains("14"))
        XCTAssertTrue(timeString.contains("45"))
    }

    // MARK: - Hour and Minute Tests

    func testHourComponent() throws {
        // Given
        let calendar = Calendar.current
        let date = calendar.date(bySettingHour: 15, minute: 30, second: 0, of: Date())!

        // When
        let hour = date.hour

        // Then
        XCTAssertEqual(hour, 15)
    }

    func testMinuteComponent() throws {
        // Given
        let calendar = Calendar.current
        let date = calendar.date(bySettingHour: 10, minute: 45, second: 0, of: Date())!

        // When
        let minute = date.minute

        // Then
        XCTAssertEqual(minute, 45)
    }

    // MARK: - Next Occurrence Tests

    func testNextOccurrenceFutureToday() throws {
        // Given
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)

        // Schedule for 1 hour from now
        let futureHour = (currentHour + 1) % 24
        let futureMinute = currentMinute

        // When
        let nextOccurrence = now.nextOccurrence(hour: futureHour, minute: futureMinute)

        // Then
        XCTAssertNotNil(nextOccurrence)

        if let next = nextOccurrence {
            let nextHour = calendar.component(.hour, from: next)
            let nextMinute = calendar.component(.minute, from: next)

            XCTAssertEqual(nextHour, futureHour)
            XCTAssertEqual(nextMinute, futureMinute)

            // Should be in the future
            XCTAssertGreaterThan(next, now)
        }
    }

    func testNextOccurrenceTomorrow() throws {
        // Given
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)

        // Schedule for 1 hour ago (should be tomorrow)
        let pastHour = (currentHour - 1 + 24) % 24
        let pastMinute = currentMinute

        // When
        let nextOccurrence = now.nextOccurrence(hour: pastHour, minute: pastMinute)

        // Then
        XCTAssertNotNil(nextOccurrence)

        if let next = nextOccurrence {
            let nextHour = calendar.component(.hour, from: next)
            let nextMinute = calendar.component(.minute, from: next)

            XCTAssertEqual(nextHour, pastHour)
            XCTAssertEqual(nextMinute, pastMinute)

            // Should be in the future (tomorrow)
            XCTAssertGreaterThan(next, now)

            // Should be roughly 23 hours from now
            let interval = next.timeIntervalSince(now)
            XCTAssertGreaterThan(interval, 22 * 3600) // At least 22 hours
            XCTAssertLessThan(interval, 24 * 3600)    // Less than 24 hours
        }
    }

    func testNextOccurrenceMidnight() throws {
        // Given
        let now = Date()

        // When
        let nextMidnight = now.nextOccurrence(hour: 0, minute: 0)

        // Then
        XCTAssertNotNil(nextMidnight)

        if let next = nextMidnight {
            let calendar = Calendar.current
            let hour = calendar.component(.hour, from: next)
            let minute = calendar.component(.minute, from: next)

            XCTAssertEqual(hour, 0)
            XCTAssertEqual(minute, 0)
            XCTAssertGreaterThan(next, now)
        }
    }

    // MARK: - Date Comparison Tests

    func testStartOfDay() throws {
        // Given
        let calendar = Calendar.current
        let date = calendar.date(bySettingHour: 15, minute: 30, second: 45, of: Date())!

        // When
        let startOfDay = calendar.startOfDay(for: date)

        // Then
        let hour = calendar.component(.hour, from: startOfDay)
        let minute = calendar.component(.minute, from: startOfDay)
        let second = calendar.component(.second, from: startOfDay)

        XCTAssertEqual(hour, 0)
        XCTAssertEqual(minute, 0)
        XCTAssertEqual(second, 0)
    }

    func testIsDateInSameDay() throws {
        // Given
        let calendar = Calendar.current
        let date1 = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: Date())!
        let date2 = calendar.date(bySettingHour: 17, minute: 30, second: 0, of: Date())!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: Date())!

        // Then
        XCTAssertTrue(calendar.isDate(date1, inSameDayAs: date2))
        XCTAssertFalse(calendar.isDate(date1, inSameDayAs: yesterday))
    }

    // MARK: - Time Interval Tests

    func testTimeIntervalFormatting() throws {
        // Given
        let oneHour: TimeInterval = 3600
        let oneAndHalfHours: TimeInterval = 5400
        let twoMinutes: TimeInterval = 120

        // When
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated

        let oneHourString = formatter.string(from: oneHour)
        let oneAndHalfString = formatter.string(from: oneAndHalfHours)
        let twoMinutesString = formatter.string(from: twoMinutes)

        // Then
        XCTAssertNotNil(oneHourString)
        XCTAssertNotNil(oneAndHalfString)
        XCTAssertNotNil(twoMinutesString)
    }

    // MARK: - Date Arithmetic Tests

    func testAddingTimeInterval() throws {
        // Given
        let date = Date()

        // When
        let oneHourLater = date.addingTimeInterval(3600)
        let oneDayLater = date.addingTimeInterval(86400)

        // Then
        XCTAssertGreaterThan(oneHourLater, date)
        XCTAssertGreaterThan(oneDayLater, oneHourLater)

        let interval = oneDayLater.timeIntervalSince(date)
        XCTAssertEqual(interval, 86400, accuracy: 0.1)
    }

    func testDateByAddingDays() throws {
        // Given
        let calendar = Calendar.current
        let today = Date()

        // When
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)

        // Then
        XCTAssertNotNil(tomorrow)
        XCTAssertNotNil(yesterday)

        if let tomorrow = tomorrow, let yesterday = yesterday {
            XCTAssertGreaterThan(tomorrow, today)
            XCTAssertLessThan(yesterday, today)
        }
    }

    // MARK: - Week Day Tests

    func testWeekdayComponent() throws {
        // Given
        let calendar = Calendar.current

        // Create a known date: Monday, Jan 1, 2024
        var components = DateComponents()
        components.year = 2024
        components.month = 1
        components.day = 1 // This was a Monday

        let date = calendar.date(from: components)!

        // When
        let weekday = calendar.component(.weekday, from: date)

        // Then
        XCTAssertEqual(weekday, 2) // Monday = 2 (Sunday = 1)
    }

    func testIsWeekend() throws {
        // Given
        let calendar = Calendar.current

        // Create Saturday
        var saturdayComponents = DateComponents()
        saturdayComponents.year = 2024
        saturdayComponents.month = 1
        saturdayComponents.day = 6 // Saturday

        let saturday = calendar.date(from: saturdayComponents)!

        // Create Monday
        var mondayComponents = DateComponents()
        mondayComponents.year = 2024
        mondayComponents.month = 1
        mondayComponents.day = 1

        let monday = calendar.date(from: mondayComponents)!

        // Then
        XCTAssertTrue(calendar.isDateInWeekend(saturday))
        XCTAssertFalse(calendar.isDateInWeekend(monday))
    }

    // MARK: - Relative Date Tests

    func testIsToday() throws {
        // Given
        let now = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!

        // Then
        XCTAssertTrue(Calendar.current.isDateInToday(now))
        XCTAssertFalse(Calendar.current.isDateInToday(tomorrow))
    }

    func testIsYesterday() throws {
        // Given
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let now = Date()

        // Then
        XCTAssertTrue(Calendar.current.isDateInYesterday(yesterday))
        XCTAssertFalse(Calendar.current.isDateInYesterday(now))
    }

    func testIsTomorrow() throws {
        // Given
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let now = Date()

        // Then
        XCTAssertTrue(Calendar.current.isDateInTomorrow(tomorrow))
        XCTAssertFalse(Calendar.current.isDateInTomorrow(now))
    }

    // MARK: - Days Between Tests

    func testDaysBetweenDates() throws {
        // Given
        let calendar = Calendar.current
        let date1 = Date()
        let date2 = calendar.date(byAdding: .day, value: 5, to: date1)!

        // When
        let components = calendar.dateComponents([.day], from: date1, to: date2)
        let days = components.day

        // Then
        XCTAssertEqual(days, 5)
    }

    func testNegativeDaysBetween() throws {
        // Given
        let calendar = Calendar.current
        let date1 = Date()
        let date2 = calendar.date(byAdding: .day, value: -3, to: date1)!

        // When
        let components = calendar.dateComponents([.day], from: date1, to: date2)
        let days = components.day

        // Then
        XCTAssertEqual(days, -3)
    }

    // MARK: - Custom Date String Tests

    func testCustomDateFormatting() throws {
        // Given
        let calendar = Calendar.current
        let date = calendar.date(from: DateComponents(year: 2024, month: 1, day: 15, hour: 14, minute: 30))!

        // When
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let dateString = formatter.string(from: date)

        // Then
        XCTAssertEqual(dateString, "2024-01-15 14:30")
    }

    func testRelativeDateFormatting() throws {
        // Given
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!

        // When
        let formatter = DateFormatter()
        formatter.doesRelativeDateFormatting = true
        formatter.dateStyle = .short
        formatter.timeStyle = .none

        let dateString = formatter.string(from: yesterday)

        // Then
        // This will vary by locale, but should contain "yesterday" or equivalent
        XCTAssertFalse(dateString.isEmpty)
    }
}
