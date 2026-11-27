import SwiftUI
import CoreData

struct ActionEditorView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let routine: Routine
    let action: Action?

    @State private var selectedActionType = "notification"
    @State private var notificationTitle = ""
    @State private var notificationBody = ""
    @State private var focusDuration = 60

    private let actionTypes = [
        ("notification", "Notification", "bell.fill"),
        ("app", "Focus Mode", "brain.head.profile")
    ]

    var body: some View {
        NavigationStack {
            Form {
                // Action Type Selection
                Section {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(actionTypes, id: \.0) { type in
                            Button {
                                selectedActionType = type.0
                            } label: {
                                VStack(spacing: 12) {
                                    Image(systemName: type.2)
                                        .font(.system(size: 32))
                                        .foregroundColor(selectedActionType == type.0 ? .white : AppColors.primaryPurple)

                                    Text(type.1)
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(selectedActionType == type.0 ? .white : AppColors.primaryText)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 100)
                                .background(selectedActionType == type.0 ? AppColors.primaryPurple : AppColors.cardBackground)
                                .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text("Action Type")
                }

                // Action-specific fields
                if selectedActionType == "notification" {
                    notificationSection
                } else if selectedActionType == "app" {
                    focusModeSection
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.darkBackground)
            .listStyle(.insetGrouped)
            .preferredColorScheme(.dark)
            .navigationTitle(action == nil ? "Add Action" : "Edit Action")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(action == nil ? "Add" : "Save") {
                        saveAction()
                    }
                    .disabled(!isValid)
                }
            }
            .onAppear {
                loadActionData()
            }
        }
    }

    // MARK: - Notification Section

    private var notificationSection: some View {
        Section {
            TextField("Title", text: $notificationTitle)
                .font(.body)

            TextField("Message", text: $notificationBody, axis: .vertical)
                .font(.body)
                .lineLimit(3...6)
        } header: {
            Text("Notification Details")
        } footer: {
            Text("Send a notification when this routine triggers")
        }
    }

    // MARK: - Focus Mode Section

    private var focusModeSection: some View {
        Section {
            VStack(spacing: 16) {
                HStack {
                    Text("Duration")
                        .foregroundColor(AppColors.primaryText)
                    Spacer()
                    Text("\(focusDuration) min")
                        .font(.headline)
                        .foregroundColor(AppColors.primaryPurple)
                }

                Slider(value: Binding(
                    get: { Double(focusDuration) },
                    set: { focusDuration = Int($0) }
                ), in: 15...240, step: 15)
                .accentColor(AppColors.primaryPurple)
            }
            .padding(.vertical, 8)
        } header: {
            Text("Focus Mode Settings")
        } footer: {
            Text("Lock your phone for this duration")
        }
    }

    // MARK: - Validation

    private var isValid: Bool {
        switch selectedActionType {
        case "notification":
            return !notificationTitle.isEmpty && !notificationBody.isEmpty
        case "app":
            return true
        default:
            return false
        }
    }

    // MARK: - Load Action Data

    private func loadActionData() {
        guard let action = action else { return }

        selectedActionType = action.type

        if let params = action.parametersData {
            switch action.type {
            case "notification":
                notificationTitle = params.title ?? ""
                notificationBody = params.body ?? ""
            case "app":
                if let duration = params.duration {
                    focusDuration = duration / 60
                }
            default:
                break
            }
        }
    }

    // MARK: - Save Action

    private func saveAction() {
        if let existingAction = action {
            switch selectedActionType {
            case "notification":
                let params = ActionParameters(
                    title: notificationTitle,
                    body: notificationBody
                )
                existingAction.setParameters(params)

            case "app":
                let params = ActionParameters(
                    blockedApps: [],
                    duration: focusDuration * 60
                )
                existingAction.setParameters(params)

            default:
                break
            }
        } else {
            let nextOrder = Int16(routine.actionsArray.count)

            switch selectedActionType {
            case "notification":
                let newAction = Action.notificationAction(
                    context: viewContext,
                    title: notificationTitle,
                    body: notificationBody,
                    order: nextOrder
                )
                routine.addToActions(newAction)

            case "app":
                let newAction = Action.appBlockingAction(
                    context: viewContext,
                    blockedApps: [],
                    duration: focusDuration * 60,
                    order: nextOrder
                )
                routine.addToActions(newAction)

            default:
                break
            }
        }

        PersistenceController.shared.save()
        dismiss()
    }
}

#Preview {
    let context = PersistenceController.preview.container.viewContext
    let routine = Routine(
        context: context,
        name: "Morning Routine",
        iconName: "sun.max.fill",
        colorHex: "#FF9800",
        triggerType: "time"
    )

    return ActionEditorView(routine: routine, action: nil)
        .environment(\.managedObjectContext, context)
}
