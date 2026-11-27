# Nocturna

Nocturna is a focus and sleep-routine app for iPhone (iOS 17), written in Swift and SwiftUI. It was an individual project for Advanced iOS Development at the University of Technology Sydney in 2025.

## What it does

- Focus sessions with a countdown, streaks and a wrap-up alert near the end
- Routines built from timed steps, with repeating reminders
- A home dashboard and a calendar of upcoming routines
- A sleep schedule with bedtime and morning reminders
- Siri shortcuts to start a focus session, start a routine or ask for the next routine
- Notifications with quick actions such as Snooze and Extend

## How it is built

- SwiftUI views with view models (MVVM)
- Core Data for focus sessions, routines, actions, sleep logs and smart devices
- A Siri intent handler and a Notification Service extension
- Services written with async/await
- XCTest unit and UI tests, 117 test functions in all

## Not finished

- App blocking through Screen Time is scaffolded but not switched on in the Focus tab
- Smart-home actions for Philips Hue are stubbed
- Location-based triggers exist in the data model but need more interface work

## History

The first build, from September 2025, stored its data as JSON files. It is in this repository's history.

## Run it

Open `Nocturna/Nocturna.xcodeproj` in Xcode and run the Nocturna scheme on an iPhone simulator.
