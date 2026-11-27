import SwiftUI

struct CalendarView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Routine.createdAt, ascending: false)],
        animation: .default)
    private var routines: FetchedResults<Routine>

    @State private var selectedDate = Date()
    @State private var showingNewRoutine = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: UIMetrics.sectionPadding) {
                    // Date Selector
                    dateSelector

                    // Routines for Selected Date
                    routinesForDate

                    // Create Routine Button
                    createRoutineButton

                    Spacer()
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .preferredColorScheme(.dark)
            .navigationTitle("Calendar")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showingNewRoutine) {
                RoutineEditorView(routine: nil)
                    .environment(\.managedObjectContext, viewContext)
            }
        }
    }

    // MARK: - Date Selector

    private var dateSelector: some View {
        VStack(spacing: 16) {
            Text(selectedDate.fullDateString())
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(AppColors.primaryText)

            DatePicker(
                "Select Date",
                selection: $selectedDate,
                displayedComponents: [.date]
            )
            .datePickerStyle(.graphical)
            .accentColor(AppColors.primaryPurple)
            .colorScheme(.dark)
            .padding()
            .cardStyle()
        }
    }

    // MARK: - Routines for Date

    private var routinesForDate: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Scheduled Routines")
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)

                Spacer()

                // Day of week indicator
                Text(selectedDate.dayOfWeekString())
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(AppColors.cardBackground)
                    .cornerRadius(8)
            }

            if scheduledRoutinesForDate.isEmpty {
                emptyStateView
            } else {
                ForEach(scheduledRoutinesForDate) { routine in
                    routineCard(routine)
                }
            }
        }
    }

    private var scheduledRoutinesForDate: [Routine] {
        // Get the day of week for selected date (1 = Sunday, 7 = Saturday)
        let selectedDayOfWeek = Calendar.current.component(.weekday, from: selectedDate)

        return routines.filter { routine in
            guard routine.isActive && routine.triggerType == "time" else {
                return false
            }

            // Check if routine is scheduled for this day of week
            guard let triggerData = routine.triggerData,
                  let daysOfWeek = triggerData.daysOfWeek else {
                return false
            }

            // If no days selected, don't show it
            if daysOfWeek.isEmpty {
                return false
            }

            // Check if selected day is in the routine's days
            return daysOfWeek.contains(selectedDayOfWeek)
        }.sorted { r1, r2 in
            guard let time1 = r1.triggerData?.hour,
                  let time2 = r2.triggerData?.hour else {
                return false
            }
            if time1 == time2 {
                let min1 = r1.triggerData?.minute ?? 0
                let min2 = r2.triggerData?.minute ?? 0
                return min1 < min2
            }
            return time1 < time2
        }
    }

    private func routineCard(_ routine: Routine) -> some View {
        HStack(alignment: .top, spacing: 16) {
            // Time
            if let hour = routine.triggerData?.hour,
               let minute = routine.triggerData?.minute {
                VStack(spacing: 4) {
                    Text(String(format: "%02d:%02d", hour, minute))
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(Color(hex: routine.colorHex))

                    // AM/PM indicator
                    Text(hour >= 12 ? "PM" : "AM")
                        .font(.caption2)
                        .foregroundColor(AppColors.tertiaryText)
                }
                .frame(width: 60)
            }

            // Icon and Name
            HStack(spacing: 12) {
                Image(systemName: routine.iconName)
                    .font(.title2)
                    .foregroundColor(Color(hex: routine.colorHex))
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color(hex: routine.colorHex).opacity(0.2))
                    )

                VStack(alignment: .leading, spacing: 6) {
                    Text(routine.name)
                        .font(.headline)
                        .foregroundColor(AppColors.primaryText)

                    HStack(spacing: 4) {
                        if routine.actionsArray.count > 0 {
                            Text("\(routine.actionsArray.count) actions")
                                .font(.caption)
                                .foregroundColor(AppColors.secondaryText)
                        } else {
                            Text("No actions")
                                .font(.caption)
                                .foregroundColor(AppColors.tertiaryText)
                        }

                        Text("•")
                            .font(.caption)
                            .foregroundColor(AppColors.tertiaryText)

                        // Days of week indicator
                        if let days = routine.triggerData?.daysOfWeek {
                            Text("\(days.count) days")
                                .font(.caption)
                                .foregroundColor(AppColors.secondaryText)
                        }
                    }
                }

                Spacer()

                // Chevron
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(AppColors.tertiaryText)
            }
        }
        .padding()
        .cardStyle()
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 60))
                .foregroundColor(AppColors.secondaryText)

            Text("No routines scheduled")
                .font(.headline)
                .foregroundColor(AppColors.secondaryText)

            Text("Create time-based routines and select days of the week to see them here")
                .font(.subheadline)
                .foregroundColor(AppColors.tertiaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .cardStyle()
    }

    // MARK: - Create Routine Button

    private var createRoutineButton: some View {
        Button {
            showingNewRoutine = true
        } label: {
            HStack {
                Image(systemName: "plus.circle.fill")
                Text("Create New Routine")
                    .fontWeight(.semibold)
            }
        }
        .primaryButtonStyle()
    }
}

#Preview {
    CalendarView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
