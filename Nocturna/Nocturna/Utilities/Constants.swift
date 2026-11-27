import SwiftUI

// MARK: - App Colors
struct AppColors {
    // Primary Colors
    static let primaryPurple = Color(hex: "#8B7FD9")
    static let deepPurple = Color(hex: "#5E4C9F")
    static let darkBackground = Color(hex: "#1A1625")
    static let cardBackground = Color(hex: "#2A2438")

    // Accent Colors
    static let accentBlue = Color(hex: "#4A90E2")
    static let successGreen = Color(hex: "#4CAF50")
    static let warningOrange = Color(hex: "#FF9800")
    static let errorRed = Color(hex: "#F44336")

    // Text Colors
    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.7)
    static let tertiaryText = Color.white.opacity(0.5)
}

// MARK: - UI Metrics
struct UIMetrics {
    // Corner Radius
    static let cardCornerRadius: CGFloat = 16
    static let buttonCornerRadius: CGFloat = 12
    static let smallCornerRadius: CGFloat = 8

    // Padding
    static let standardPadding: CGFloat = 16
    static let sectionPadding: CGFloat = 24
    static let smallPadding: CGFloat = 8
    static let largePadding: CGFloat = 32

    // Animation Duration
    static let animationDuration: Double = 0.3
}

// MARK: - App Configuration
struct AppConfig {
    // App Groups for sharing data with extensions
    static let appGroupIdentifier = "group.com.soheil.Nocturna"

    // Notification Categories
    static let preBedtimeCategory = "PRE_BEDTIME"
    static let focusEndingCategory = "FOCUS_ENDING"
    static let morningRoutineCategory = "MORNING_ROUTINE"
    static let deviceErrorCategory = "DEVICE_ERROR"

    // Notification Actions
    static let startNowAction = "START_NOW"
    static let snooze15Action = "SNOOZE_15"
    static let snooze10Action = "SNOOZE_10"
    static let extend30Action = "EXTEND_30"
    static let endNowAction = "END_NOW"
    static let imUpAction = "IM_UP"
    static let retryAction = "RETRY"

    // Focus Mode Durations (in seconds)
    static let focusDuration1Hour = 3600
    static let focusDuration2Hours = 7200
    static let focusDuration4Hours = 14400

    // Sleep Configuration
    static let defaultPreBedDuration = 30 // minutes
    static let bedtimeReminderAdvance = 30 // minutes before bedtime
}

// MARK: - SF Symbols
struct SFSymbols {
    // Tab Bar Icons
    static let home = "house.fill"
    static let calendar = "calendar"
    static let focus = "brain.head.profile"
    static let routines = "list.bullet.rectangle"

    // Routine Icons (available for user selection)
    static let routineIcons = [
        "bed.double.fill",
        "sun.max.fill",
        "moon.stars.fill",
        "dumbbell.fill",
        "book.fill",
        "brain.head.profile",
        "fork.knife",
        "cup.and.saucer.fill",
        "figure.walk",
        "heart.fill",
        "music.note",
        "tv.fill",
        "gamecontroller.fill",
        "car.fill",
        "house.fill"
    ]

    // Device Icons
    static let lightbulb = "lightbulb.fill"
    static let thermostat = "thermometer"
    static let plug = "powerplug.fill"
    static let speaker = "hifispeaker.fill"

    // Action Icons
    static let play = "play.fill"
    static let pause = "pause.fill"
    static let stop = "stop.fill"
    static let checkmark = "checkmark.circle.fill"
    static let xmark = "xmark.circle.fill"
    static let plus = "plus.circle.fill"
    static let trash = "trash.fill"
    static let edit = "pencil"
}

// MARK: - User Default Keys
struct UserDefaultsKeys {
    static let hasCompletedOnboarding = "hasCompletedOnboarding"
    static let bedtime = "bedtime"
    static let wakeTime = "wakeTime"
    static let preBedDuration = "preBedDuration"
    static let notificationsEnabled = "notificationsEnabled"
    static let currentFocusSessionId = "currentFocusSessionId"
    static let focusStreak = "focusStreak"
}

// MARK: - Error Messages
struct ErrorMessages {
    static let networkError = "Connection lost. Check your internet connection."
    static let deviceNotResponding = "Device isn't responding. Make sure it's powered on."
    static let permissionDenied = "Permission denied. Please enable this in Settings."
    static let saveFailed = "Couldn't save your changes. Please try again."
    static let deviceConnectionFailed = "Couldn't connect to device. Please try again."
    static let invalidData = "Received invalid data. Please try again."
    static let rateLimitExceeded = "Too many requests. Please wait a moment."
    static let authenticationFailed = "Device needs to be reconnected."
}
