# Nocturna

Nocturna is a focus and sleep-routine app for iPhone, written in Swift and SwiftUI. It was an individual project for Advanced iOS Development at the University of Technology Sydney in 2025.

This repository holds the first build, from September 2025. The later version added Core Data storage, Siri shortcuts and a notification extension, and is not uploaded here yet.

## What this build does

- Focus sessions with a countdown, progress and a running total of focus time
- Routines with a trigger time and repeat days
- A sleep schedule
- An onboarding flow, then a home screen that shows the active session and the next routine
- Local notifications for scheduled items

## How it is built

- SwiftUI views with a view model each (MVVM)
- Protocols for routines: `RoutineProtocol`, `Schedulable`, `Notifiable` and `Trackable`
- `DataManager` saves routines, focus modes and the sleep schedule as JSON files, and saves again whenever they change, using Combine
- `NotificationManager` wraps `UNUserNotificationCenter`
- Unit tests for the models, view models and data manager, plus UI smoke tests

## Run it

Open `Nocturna/Nocturna.xcodeproj` in Xcode and run the Nocturna scheme on an iPhone simulator.
