import Intents
import CoreData

class IntentHandler: INExtension {

    override func handler(for intent: INIntent) -> Any {
        switch intent {
        case is StartFocusIntent:
            return StartFocusIntentHandler()
        case is StartRoutineIntent:
            return StartRoutineIntentHandler()
        case is QueryRoutineIntent:
            return QueryRoutineIntentHandler()
        default:
            fatalError("Unhandled intent type: \(intent)")
        }
    }
}

// MARK: - Start Focus Intent Handler

class StartFocusIntentHandler: NSObject, StartFocusIntentHandling {

    func handle(intent: StartFocusIntent, completion: @escaping (StartFocusIntentResponse) -> Void) {
        // Get duration (default to 60 minutes if not specified)
        let duration = intent.duration?.intValue ?? 60

        // Validate duration
        guard duration >= 1 && duration <= 480 else {
            completion(StartFocusIntentResponse(code: .failure, userActivity: nil))
            return
        }

        // Create focus session
        let context = PersistenceController.shared.container.viewContext
        let session = FocusSession(context: context, duration: duration * 60, blockedApps: [])

        do {
            try context.save()

            // Schedule notification
            Task {
                let endTime = Date().addingTimeInterval(TimeInterval(duration * 60))
                try? await NotificationService.shared.scheduleFocusEndingNotification(
                    endTime: endTime,
                    sessionId: session.id.uuidString
                )
            }

            let response = StartFocusIntentResponse(code: .success, userActivity: nil)
            completion(response)

        } catch {
            print("Failed to create focus session: \(error)")
            completion(StartFocusIntentResponse(code: .failure, userActivity: nil))
        }
    }

    func resolveDuration(for intent: StartFocusIntent, with completion: @escaping (StartFocusDurationResolutionResult) -> Void) {
        if let duration = intent.duration?.intValue {
            if duration >= 1 && duration <= 480 {
                completion(StartFocusDurationResolutionResult.success(with: duration))
            } else {
                completion(StartFocusDurationResolutionResult.unsupported(forReason: .durationOutOfRange))
            }
        } else {
            // Prompt user for duration if not provided
            completion(StartFocusDurationResolutionResult.needsValue())
        }
    }
}

// MARK: - Start Routine Intent Handler

class StartRoutineIntentHandler: NSObject, StartRoutineIntentHandling {

    func handle(intent: StartRoutineIntent, completion: @escaping (StartRoutineIntentResponse) -> Void) {
        guard let routineName = intent.routineName, !routineName.isEmpty else {
            completion(StartRoutineIntentResponse(code: .failure, userActivity: nil))
            return
        }

        // Find routine by name
        let context = PersistenceController.shared.container.viewContext
        let fetchRequest: NSFetchRequest<Routine> = Routine.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "name CONTAINS[cd] %@", routineName)
        fetchRequest.fetchLimit = 1

        do {
            let routines = try context.fetch(fetchRequest)

            guard let routine = routines.first else {
                completion(StartRoutineIntentResponse(code: .failure, userActivity: nil))
                return
            }

            // Execute routine actions
            Task {
                await executeRoutine(routine)
            }

            let response = StartRoutineIntentResponse(code: .success, userActivity: nil)
            completion(response)

        } catch {
            print("Failed to fetch routine: \(error)")
            completion(StartRoutineIntentResponse(code: .failure, userActivity: nil))
        }
    }

    func resolveRoutineName(for intent: StartRoutineIntent, with completion: @escaping (INStringResolutionResult) -> Void) {
        if let routineName = intent.routineName, !routineName.isEmpty {
            completion(INStringResolutionResult.success(with: routineName))
        } else {
            completion(INStringResolutionResult.needsValue())
        }
    }

    func provideRoutineNameOptions(for intent: StartRoutineIntent, with completion: @escaping ([String]?, Error?) -> Void) {
        // Provide list of available routines for user to choose from
        let context = PersistenceController.shared.container.viewContext
        let fetchRequest: NSFetchRequest<Routine> = Routine.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "isActive == YES")
        fetchRequest.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]

        do {
            let routines = try context.fetch(fetchRequest)
            let routineNames = routines.map { $0.name }
            completion(routineNames, nil)
        } catch {
            completion(nil, error)
        }
    }

    private func executeRoutine(_ routine: Routine) async {
        // Execute routine actions
        let actions = routine.actionsArray.sorted { $0.order < $1.order }

        for action in actions {
            switch action.type {
            case "notification":
                // Send notification
                await sendNotification(for: action)

            case "device":
                // Control smart device
                await controlDevice(for: action)

            case "app":
                // App restriction (handled by focus mode)
                break

            default:
                break
            }
        }
    }

    private func sendNotification(for action: Action) async {
        // Implementation for sending notifications
        print("Sending notification for action: \(action.id)")
    }

    private func controlDevice(for action: Action) async {
        // Implementation for controlling smart devices
        print("Controlling device for action: \(action.id)")
    }
}

// MARK: - Query Routine Intent Handler

class QueryRoutineIntentHandler: NSObject, QueryRoutineIntentHandling {

    func handle(intent: QueryRoutineIntent, completion: @escaping (QueryRoutineIntentResponse) -> Void) {
        let context = PersistenceController.shared.container.viewContext

        // Fetch next scheduled routine
        let fetchRequest: NSFetchRequest<Routine> = Routine.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "isActive == YES AND triggerType == %@", "time")
        fetchRequest.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]

        do {
            let routines = try context.fetch(fetchRequest)

            if routines.isEmpty {
                completion(QueryRoutineIntentResponse(code: .failure, userActivity: nil))
                return
            }

            // Find next routine based on current time
            let now = Date()
            let calendar = Calendar.current
            let currentHour = calendar.component(.hour, from: now)
            let currentMinute = calendar.component(.minute, from: now)

            var nextRoutine: Routine?
            var minTimeDiff = Int.max

            for routine in routines {
                guard let triggerData = routine.triggerData,
                      let hour = triggerData.hour,
                      let minute = triggerData.minute else {
                    continue
                }

                let routineMinutes = hour * 60 + minute
                let currentMinutes = currentHour * 60 + currentMinute
                var diff = routineMinutes - currentMinutes

                if diff < 0 {
                    diff += 24 * 60 // Next day
                }

                if diff < minTimeDiff {
                    minTimeDiff = diff
                    nextRoutine = routine
                }
            }

            if let routine = nextRoutine {
                let hours = minTimeDiff / 60
                let minutes = minTimeDiff % 60

                var timeString = ""
                if hours > 0 {
                    timeString = "\(hours) hour\(hours > 1 ? "s" : "")"
                    if minutes > 0 {
                        timeString += " and \(minutes) minute\(minutes > 1 ? "s" : "")"
                    }
                } else {
                    timeString = "\(minutes) minute\(minutes > 1 ? "s" : "")"
                }

                let info = "Your next routine is \"\(routine.name)\" in \(timeString)"

                let response = QueryRoutineIntentResponse(code: .success, userActivity: nil)
                response.routineInfo = info
                completion(response)
            } else {
                completion(QueryRoutineIntentResponse(code: .failure, userActivity: nil))
            }

        } catch {
            print("Failed to query routines: \(error)")
            completion(QueryRoutineIntentResponse(code: .failure, userActivity: nil))
        }
    }
}

// MARK: - Duration Resolution Result Extension

extension StartFocusDurationResolutionResult {
    enum UnsupportedReason: Int {
        case durationOutOfRange = 1
    }

    static func unsupported(forReason reason: UnsupportedReason) -> StartFocusDurationResolutionResult {
        return .unsupported()
    }
}
