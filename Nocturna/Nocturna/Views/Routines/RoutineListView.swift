import SwiftUI
import CoreData

struct RoutineListView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var viewModel = RoutineViewModel()

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Routine.lastModified, ascending: false)],
        animation: .default)
    private var allRoutines: FetchedResults<Routine>

    @State private var showingRoutineEditor = false
    @State private var selectedRoutine: Routine?

    private var activeRoutines: [Routine] {
        allRoutines.filter { $0.isActive }
    }

    private var inactiveRoutines: [Routine] {
        allRoutines.filter { !$0.isActive }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.darkBackground.ignoresSafeArea()

                if allRoutines.isEmpty {
                    emptyStateView
                } else {
                    routinesList
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Routines")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        selectedRoutine = nil
                        showingRoutineEditor = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(AppColors.primaryPurple)
                    }
                }
            }
            .sheet(isPresented: $showingRoutineEditor) {
                RoutineEditorView(routine: selectedRoutine)
            }
        }
    }

    // MARK: - Routines List

    private var routinesList: some View {
        List {
            if !activeRoutines.isEmpty {
                Section {
                    ForEach(activeRoutines) { routine in
                        RoutineRow(routine: routine)
                            .listRowBackground(AppColors.cardBackground)
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedRoutine = routine
                                showingRoutineEditor = true
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    deleteRoutine(routine)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }

                                Button {
                                    viewModel.executeRoutine(routine)
                                } label: {
                                    Label("Run Now", systemImage: "play.fill")
                                }
                                .tint(AppColors.successGreen)
                            }
                            .swipeActions(edge: .leading) {
                                Button {
                                    toggleRoutineActive(routine)
                                } label: {
                                    Label("Deactivate", systemImage: "pause.circle")
                                }
                                .tint(AppColors.warningOrange)
                            }
                    }
                } header: {
                    Text("Active Routines")
                        .foregroundColor(AppColors.secondaryText)
                }
            }

            if !inactiveRoutines.isEmpty {
                Section {
                    ForEach(inactiveRoutines) { routine in
                        RoutineRow(routine: routine)
                            .opacity(0.6)
                            .listRowBackground(AppColors.cardBackground)
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedRoutine = routine
                                showingRoutineEditor = true
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    deleteRoutine(routine)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button {
                                    toggleRoutineActive(routine)
                                } label: {
                                    Label("Activate", systemImage: "play.circle")
                                }
                                .tint(AppColors.successGreen)
                            }
                    }
                } header: {
                    Text("Inactive Routines")
                        .foregroundColor(AppColors.secondaryText)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "list.bullet.rectangle")
                .font(.system(size: 80))
                .foregroundColor(AppColors.secondaryText)

            Text("No Routines Yet")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(AppColors.primaryText)

            Text("Create your first routine to automate\nyour daily habits")
                .font(.subheadline)
                .foregroundColor(AppColors.secondaryText)
                .multilineTextAlignment(.center)

            Button {
                selectedRoutine = nil
                showingRoutineEditor = true
            } label: {
                Label("Create Routine", systemImage: "plus.circle.fill")
            }
            .primaryButtonStyle()
            .padding(.horizontal, 40)
            .padding(.top, 20)
        }
    }

    // MARK: - Actions

    private func toggleRoutineActive(_ routine: Routine) {
        withAnimation {
            routine.toggleActive()
            PersistenceController.shared.save()
        }
    }

    private func deleteRoutine(_ routine: Routine) {
        withAnimation {
            viewContext.delete(routine)
            PersistenceController.shared.save()
        }
    }
}

// MARK: - Routine Row

struct RoutineRow: View {
    @ObservedObject var routine: Routine

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: routine.iconName)
                .font(.title2)
                .foregroundColor(Color(hex: routine.colorHex))
                .frame(width: 44, height: 44)
                .background(Color(hex: routine.colorHex).opacity(0.2))
                .cornerRadius(10)

            VStack(alignment: .leading, spacing: 6) {
                Text(routine.name)
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: triggerIcon(for: routine.triggerType))
                        .font(.caption2)
                        .foregroundColor(AppColors.tertiaryText)

                    Text(routine.triggerType.capitalized)
                        .font(.caption)
                        .foregroundColor(AppColors.secondaryText)

                    if routine.triggerType == "time", let data = routine.triggerData,
                       let hour = data.hour, let minute = data.minute {
                        Text("•")
                            .font(.caption2)
                            .foregroundColor(AppColors.tertiaryText)

                        Text(String(format: "%02d:%02d", hour, minute))
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                    }

                    if routine.triggerType == "time", let data = routine.triggerData,
                       let days = data.daysOfWeek, !days.isEmpty {
                        Text("•")
                            .font(.caption2)
                            .foregroundColor(AppColors.tertiaryText)

                        Text("\(days.count)d")
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                    }

                    Text("•")
                        .font(.caption2)
                        .foregroundColor(AppColors.tertiaryText)

                    let actionCount = routine.actionsArray.count
                    Text("\(actionCount) \(actionCount == 1 ? "action" : "actions")")
                        .font(.caption)
                        .foregroundColor(actionCount > 0 ? AppColors.secondaryText : AppColors.tertiaryText)
                }
            }

            Spacer(minLength: 8)

            if routine.isActive {
                Circle()
                    .fill(AppColors.successGreen)
                    .frame(width: 10, height: 10)
            }
        }
        .padding(.vertical, 8)
    }

    private func triggerIcon(for type: String) -> String {
        switch type {
        case "time": return "clock.fill"
        case "location": return "location.fill"
        case "manual": return "hand.tap.fill"
        default: return "questionmark"
        }
    }
}

#Preview {
    RoutineListView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
