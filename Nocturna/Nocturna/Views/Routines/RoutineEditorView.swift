import SwiftUI
import CoreData

struct RoutineEditorView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let routine: Routine? // nil for new routine

    @State private var name = ""
    @State private var selectedIcon = "star.fill"
    @State private var selectedColor = "#8B7FD9"
    @State private var triggerType = "time"
    @State private var selectedHour = 9
    @State private var selectedMinute = 0
    @State private var selectedDays: Set<Int> = []
    @State private var isActive = true

    @State private var showingIconPicker = false
    @State private var showingColorPicker = false
    @State private var errorMessage: String?
    @State private var showingError = false
    @State private var showingAddAction = false
    @State private var editingAction: Action?

    // Available colors
    private let availableColors = [
        "#8B7FD9", "#5E4C9F", "#4A90E2", "#4CAF50",
        "#FF9800", "#F44336", "#E91E63", "#9C27B0",
        "#673AB7", "#3F51B5", "#2196F3", "#00BCD4",
        "#009688", "#8BC34A", "#CDDC39", "#FFC107"
    ]

    // Days of week
    private let daysOfWeek = [
        (1, "Sun"), (2, "Mon"), (3, "Tue"), (4, "Wed"),
        (5, "Thu"), (6, "Fri"), (7, "Sat")
    ]

    var body: some View {
        NavigationStack {
            Form {
                // Basic Info Section
                Section("Routine Information") {
                    TextField("Routine Name", text: $name)
                        .font(.body)

                    // Icon Picker Button
                    Button {
                        showingIconPicker = true
                    } label: {
                        HStack {
                            Text("Icon")
                                .foregroundColor(AppColors.primaryText)

                            Spacer()

                            Image(systemName: selectedIcon)
                                .font(.title2)
                                .foregroundColor(Color(hex: selectedColor))
                                .frame(width: 32, height: 32)
                                .background(Color(hex: selectedColor).opacity(0.2))
                                .cornerRadius(8)
                        }
                    }

                    // Color Picker Button
                    Button {
                        showingColorPicker = true
                    } label: {
                        HStack {
                            Text("Color")
                                .foregroundColor(AppColors.primaryText)

                            Spacer()

                            Circle()
                                .fill(Color(hex: selectedColor))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.3), lineWidth: 2)
                                )
                        }
                    }
                }

                // Trigger Section
                Section {
                    Picker("Trigger Type", selection: $triggerType) {
                        Text("Time").tag("time")
                        Text("Location").tag("location")
                        Text("Manual").tag("manual")
                    }
                    .pickerStyle(.segmented)

                    if triggerType == "time" {
                        DatePicker("Time", selection: bindingForTime(), displayedComponents: .hourAndMinute)

                        // Days of week selector
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Repeat on")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(AppColors.primaryText)

                                Spacer()

                                if selectedDays.isEmpty {
                                    Text("Select days")
                                        .font(.caption)
                                        .foregroundColor(AppColors.errorRed)
                                } else {
                                    Text("\(selectedDays.count) days")
                                        .font(.caption)
                                        .foregroundColor(AppColors.successGreen)
                                }
                            }

                            HStack(spacing: 6) {
                                ForEach(daysOfWeek, id: \.0) { day in
                                    dayButton(day: day.0, label: day.1)
                                }
                            }

                            if selectedDays.isEmpty {
                                Text("Tap days to select when this routine runs")
                                    .font(.caption2)
                                    .foregroundColor(AppColors.secondaryText)
                            }
                        }
                        .padding(.vertical, 8)
                    } else if triggerType == "location" {
                        Text("Location-based triggers coming soon")
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                    } else if triggerType == "manual" {
                        Text("This routine will only run when manually triggered")
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                    }
                } header: {
                    Text("Trigger")
                } footer: {
                    if triggerType == "time" {
                        Text("Select when this routine should automatically run")
                    }
                }

                // Status Section
                Section {
                    Toggle("Active", isOn: $isActive)
                } footer: {
                    Text("Inactive routines won't trigger automatically")
                }

                // Actions Section
                Section {
                    if let routine = routine {
                        if routine.actionsArray.isEmpty {
                            Button {
                                editingAction = nil
                                showingAddAction = true
                            } label: {
                                HStack {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundColor(AppColors.primaryPurple)
                                    Text("Add First Action")
                                        .foregroundColor(AppColors.primaryText)
                                }
                            }
                        } else {
                            ForEach(routine.actionsArray) { action in
                                actionRow(action)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        editingAction = action
                                        showingAddAction = true
                                    }
                            }
                            .onDelete { indexSet in
                                deleteActions(at: indexSet, from: routine)
                            }

                            Button {
                                editingAction = nil
                                showingAddAction = true
                            } label: {
                                HStack {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundColor(AppColors.primaryPurple)
                                    Text("Add Action")
                                        .foregroundColor(AppColors.primaryText)
                                }
                            }
                        }
                    } else {
                        Text("Save the routine first to add actions")
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                    }
                } header: {
                    Text("Actions")
                } footer: {
                    Text("Actions are performed when the routine is triggered")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.darkBackground)
            .listStyle(.insetGrouped)
            .preferredColorScheme(.dark)
            .navigationTitle(routine == nil ? "New Routine" : "Edit Routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveRoutine()
                    }
                    .disabled(name.isEmpty)
                }
            }
            .onAppear {
                loadRoutineData()
            }
            .sheet(isPresented: $showingIconPicker) {
                IconPickerView(selectedIcon: $selectedIcon, selectedColor: selectedColor)
            }
            .sheet(isPresented: $showingColorPicker) {
                ColorPickerView(selectedColor: $selectedColor)
            }
            .sheet(isPresented: $showingAddAction, onDismiss: {
                editingAction = nil
            }) {
                if let routine = routine {
                    ActionEditorView(routine: routine, action: editingAction)
                        .environment(\.managedObjectContext, viewContext)
                }
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK", role: .cancel) {}
            } message: {
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                }
            }
        }
    }

    // MARK: - Day Button

    private func dayButton(day: Int, label: String) -> some View {
        let isSelected = selectedDays.contains(day)

        return Button {
            if selectedDays.contains(day) {
                selectedDays.remove(day)
            } else {
                selectedDays.insert(day)
            }
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(isSelected ? .white : AppColors.secondaryText)
                .frame(width: 38, height: 38)
                .background(
                    Circle()
                        .fill(isSelected ? AppColors.primaryPurple : AppColors.cardBackground)
                )
                .overlay(
                    Circle()
                        .stroke(isSelected ? AppColors.primaryPurple.opacity(0.5) : Color.clear, lineWidth: 2)
                        .frame(width: 44, height: 44)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Time Binding

    private func bindingForTime() -> Binding<Date> {
        Binding(
            get: {
                var components = DateComponents()
                components.hour = selectedHour
                components.minute = selectedMinute
                return Calendar.current.date(from: components) ?? Date()
            },
            set: { newDate in
                selectedHour = Calendar.current.component(.hour, from: newDate)
                selectedMinute = Calendar.current.component(.minute, from: newDate)
            }
        )
    }

    // MARK: - Action Row

    private func actionRow(_ action: Action) -> some View {
        HStack {
            // Icon based on action type
            Image(systemName: actionIcon(for: action.type))
                .foregroundColor(AppColors.primaryPurple)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 4) {
                Text(actionTitle(for: action))
                    .font(.body)
                    .foregroundColor(AppColors.primaryText)

                Text(actionDescription(for: action))
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
            }

            Spacer()
        }
    }

    private func actionIcon(for type: String) -> String {
        switch type {
        case "notification":
            return "bell.fill"
        case "device":
            return "lightbulb.fill"
        case "app":
            return "app.badge"
        default:
            return "star.fill"
        }
    }

    private func actionTitle(for action: Action) -> String {
        switch action.type {
        case "notification":
            return action.parametersData?.title ?? "Send Notification"
        case "device":
            return "Control Device"
        case "app":
            return "Focus Mode"
        default:
            return "Unknown Action"
        }
    }

    private func actionDescription(for action: Action) -> String {
        switch action.type {
        case "notification":
            return action.parametersData?.body ?? "No message"
        case "device":
            if let on = action.parametersData?.on {
                return on ? "Turn on" : "Turn off"
            }
            return "Toggle device"
        case "app":
            if let duration = action.parametersData?.duration {
                return "Lock for \(duration / 60) minutes"
            }
            return "Start focus mode"
        default:
            return ""
        }
    }

    private func deleteActions(at offsets: IndexSet, from routine: Routine) {
        let actionsToDelete = offsets.map { routine.actionsArray[$0] }

        for action in actionsToDelete {
            routine.removeFromActions(action)
            viewContext.delete(action)
        }

        do {
            try viewContext.save()
        } catch {
            print("Error deleting action: \(error)")
        }
    }

    // MARK: - Load Data

    private func loadRoutineData() {
        guard let routine = routine else {
            // New routine - NO days selected by default (user must choose)
            selectedDays = []
            return
        }

        // Editing existing routine
        name = routine.name
        selectedIcon = routine.iconName
        selectedColor = routine.colorHex
        triggerType = routine.triggerType
        isActive = routine.isActive

        if let triggerData = routine.triggerData {
            selectedHour = triggerData.hour ?? 9
            selectedMinute = triggerData.minute ?? 0
            if let days = triggerData.daysOfWeek, !days.isEmpty {
                selectedDays = Set(days)
            } else {
                // Default to empty - user must select days
                selectedDays = []
            }
        }
    }

    // MARK: - Save

    private func saveRoutine() {
        guard !name.isEmpty else {
            errorMessage = "Please enter a routine name"
            showingError = true
            return
        }

        if let routine = routine {
            // Update existing routine
            let triggerData = TriggerData(
                hour: triggerType == "time" ? selectedHour : nil,
                minute: triggerType == "time" ? selectedMinute : nil,
                daysOfWeek: triggerType == "time" ? Array(selectedDays).sorted() : nil
            )

            routine.update(
                name: name,
                iconName: selectedIcon,
                colorHex: selectedColor,
                triggerType: triggerType,
                triggerData: triggerData
            )
            routine.isActive = isActive
        } else {
            // Create new routine
            let newRoutine = Routine(
                context: viewContext,
                name: name,
                iconName: selectedIcon,
                colorHex: selectedColor,
                triggerType: triggerType
            )

            let triggerData = TriggerData(
                hour: triggerType == "time" ? selectedHour : nil,
                minute: triggerType == "time" ? selectedMinute : nil,
                daysOfWeek: triggerType == "time" ? Array(selectedDays).sorted() : nil
            )

            newRoutine.setTriggerData(triggerData)
            newRoutine.isActive = isActive
        }

        PersistenceController.shared.save()
        dismiss()
    }
}

// MARK: - Icon Picker View

struct IconPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedIcon: String
    let selectedColor: String

    private let columns = [
        GridItem(.adaptive(minimum: 60))
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(SFSymbols.routineIcons, id: \.self) { icon in
                        Button {
                            selectedIcon = icon
                            dismiss()
                        } label: {
                            VStack {
                                Image(systemName: icon)
                                    .font(.title)
                                    .foregroundColor(selectedIcon == icon ? Color(hex: selectedColor) : AppColors.secondaryText)
                                    .frame(width: 50, height: 50)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(selectedIcon == icon ? Color(hex: selectedColor).opacity(0.2) : AppColors.cardBackground)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(selectedIcon == icon ? Color(hex: selectedColor) : Color.clear, lineWidth: 2)
                                    )
                            }
                        }
                    }
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .preferredColorScheme(.dark)
            .navigationTitle("Choose Icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Color Picker View

struct ColorPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedColor: String

    private let columns = [
        GridItem(.adaptive(minimum: 60))
    ]

    private let availableColors = [
        "#8B7FD9", "#5E4C9F", "#4A90E2", "#4CAF50",
        "#FF9800", "#F44336", "#E91E63", "#9C27B0",
        "#673AB7", "#3F51B5", "#2196F3", "#00BCD4",
        "#009688", "#8BC34A", "#CDDC39", "#FFC107",
        "#FF5722", "#795548", "#607D8B", "#000000"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(availableColors, id: \.self) { color in
                        Button {
                            selectedColor = color
                            dismiss()
                        } label: {
                            Circle()
                                .fill(Color(hex: color))
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Circle()
                                        .stroke(selectedColor == color ? Color.white : Color.clear, lineWidth: 3)
                                )
                                .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
                        }
                    }
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .preferredColorScheme(.dark)
            .navigationTitle("Choose Color")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    RoutineEditorView(routine: nil)
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
