import Combine
import SwiftUI

struct WorkoutScreen: View {
    @ObservedObject var state: WorkoutScreenState
    @State private var routineBuilderDraft: RoutineBuilderDraft?
    @State private var activeWorkoutDraft: ActiveWorkoutSessionDraft?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    introSection
                    actionSection
                    routineGroupsSection
                }
                .padding(20)
            }
            .background(Color(.systemBackground))
            .navigationTitle(state.navigationTitle)
            .accessibilityIdentifier("workout.screen")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(state.manageLibraryTitle) {
                        state.presentExerciseLibraryManager()
                    }
                    .accessibilityIdentifier("workout.manage-exercise-library")
                }
            }
            .sheet(item: $routineBuilderDraft) { draft in
                RoutineBuilderScreen(
                    draft: draft,
                    state: state,
                    makeExerciseLibrary: { mode in
                        state.makeExerciseLibrary(mode: mode)
                    }
                )
                .preferredColorScheme(.dark)
            }
            .sheet(item: $activeWorkoutDraft) { draft in
                ActiveWorkoutSessionScreen(
                    draft: draft,
                    state: state,
                    makeExerciseLibrary: { mode in
                        state.makeExerciseLibrary(mode: mode)
                    }
                )
                .preferredColorScheme(.dark)
            }
            .sheet(isPresented: $state.isExerciseLibraryPresented) {
                ExerciseLibraryScreen(state: state.exerciseLibraryScreenState)
                    .preferredColorScheme(.dark)
            }
            .alert(
                "Workout Error",
                isPresented: Binding(
                    get: { state.errorMessage != nil },
                    set: { isPresented in
                        if !isPresented {
                            state.errorMessage = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {
                    state.errorMessage = nil
                }
            } message: {
                Text(state.errorMessage ?? "")
            }
        }
    }

    private var introSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(state.emptyStateTitle)
                .font(.title2.weight(.semibold))

            Text(state.emptyStateMessage)
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var actionSection: some View {
        VStack(spacing: 12) {
            Button(state.primaryActionTitle) {
                activeWorkoutDraft = state.makeEmptyWorkoutDraft()
            }
            .buttonStyle(.borderedProminent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("workout.start-empty")

            Button(state.secondaryActionTitle) {
                routineBuilderDraft = state.makeNewRoutineDraft()
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("workout.new-routine")
        }
    }

    private var routineGroupsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(state.overview.routineGroups) { group in
                VStack(alignment: .leading, spacing: 12) {
                    Text(group.name)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("routine-group-\(group.name)")

                    ForEach(group.routines) { routine in
                        RoutineCardView(
                            routine: routine,
                            onStart: {
                                activeWorkoutDraft = state.makeWorkoutDraft(for: routine)
                            },
                            onEdit: {
                                routineBuilderDraft = state.makeRoutineDraft(for: routine)
                            }
                        )
                    }
                }
            }
        }
    }
}

private struct RoutineCardView: View {
    let routine: RoutineSummary
    let onStart: () -> Void
    let onEdit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(routine.name)
                        .font(.headline)
                    Text(routine.note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                Menu {
                    Button("Edit Routine", action: onEdit)
                    Button("Rename") {}
                    Button("Move Up") {}
                    Button("Move Down") {}
                    Button("Delete", role: .destructive) {}
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
                .accessibilityIdentifier("routine-menu-\(routine.name)")
            }

            HStack {
                Label("\(routine.exerciseCount) exercises", systemImage: "dumbbell")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)

                Button("Start Routine", action: onStart)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .accessibilityIdentifier("routine-card-\(routine.name)")
    }
}

private struct RoutineBuilderScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: RoutineBuilderDraft
    @State private var exerciseLibrary: ExerciseLibraryContent?
    @State private var replaceExerciseIndex: Int?
    @ObservedObject var state: WorkoutScreenState
    let makeExerciseLibrary: (ExerciseLibraryMode) -> ExerciseLibraryContent

    init(
        draft: RoutineBuilderDraft,
        state: WorkoutScreenState,
        makeExerciseLibrary: @escaping (ExerciseLibraryMode) -> ExerciseLibraryContent
    ) {
        _draft = State(initialValue: draft)
        self.state = state
        self.makeExerciseLibrary = makeExerciseLibrary
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Details") {
                    TextField("Routine Name", text: $draft.routineName)
                    TextField("Routine Group", text: $draft.groupName)
                }

                ForEach(Array(draft.exercises.indices), id: \.self) { exerciseIndex in
                    Section {
                        Text(draft.exercises[exerciseIndex].detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text(draft.exercises[exerciseIndex].note)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        LabeledContent("Rest Timer", value: draft.exercises[exerciseIndex].restTimer)

                        ForEach(Array(draft.exercises[exerciseIndex].sets.indices), id: \.self) { setIndex in
                            Text(draft.exercises[exerciseIndex].sets[setIndex].label)
                                .swipeActions {
                                    Button("Delete", role: .destructive) {
                                        draft.exercises[exerciseIndex].sets.remove(at: setIndex)
                                    }
                                }
                        }

                        Button("Add Set") {
                            let nextSet = draft.exercises[exerciseIndex].sets.count + 1
                            draft.exercises[exerciseIndex].sets.append(
                                RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set \(nextSet)")
                            )
                        }
                    } header: {
                        exerciseHeader(
                            title: draft.exercises[exerciseIndex].name,
                            exerciseIndex: exerciseIndex
                        )
                    }
                }

                Section {
                    Button("Add Exercise") {
                        replaceExerciseIndex = nil
                        exerciseLibrary = makeExerciseLibrary(.add)
                    }
                } header: {
                    Text("Exercises")
                }
            }
            .navigationTitle(draft.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        state.saveRoutine(draft)
                        dismiss()
                    }
                }
            }
            .sheet(item: $exerciseLibrary) { library in
                ExerciseLibraryPickerScreen(
                    content: library,
                    onConfirm: { selection in
                        handleLibrarySelection(selection)
                    }
                )
                .preferredColorScheme(.dark)
            }
            .accessibilityIdentifier("routine-builder.screen")
        }
    }

    @ViewBuilder
    private func exerciseHeader(title: String, exerciseIndex: Int) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 0)
            Menu {
                Button("Replace Exercise") {
                    replaceExerciseIndex = exerciseIndex
                    exerciseLibrary = makeExerciseLibrary(.replace)
                }
                Button("Move Up") {
                    guard exerciseIndex > 0 else { return }
                    draft.exercises.swapAt(exerciseIndex, exerciseIndex - 1)
                }
                Button("Move Down") {
                    guard exerciseIndex < draft.exercises.count - 1 else { return }
                    draft.exercises.swapAt(exerciseIndex, exerciseIndex + 1)
                }
                Button("Delete Exercise", role: .destructive) {
                    draft.exercises.remove(at: exerciseIndex)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func handleLibrarySelection(_ selection: [ExerciseLibraryItem]) {
        guard !selection.isEmpty else { return }

        if let replaceExerciseIndex {
            let selected = selection[0]
            let setCount = max(draft.exercises[replaceExerciseIndex].sets.count, 1)
            draft.exercises[replaceExerciseIndex].name = selected.name
            draft.exercises[replaceExerciseIndex].exerciseDatabaseID = selected.databaseID
            draft.exercises[replaceExerciseIndex].detail = "\(selected.muscle) • \(selected.equipment)"
            draft.exercises[replaceExerciseIndex].sets = (0..<setCount).map { index in
                RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set \(index + 1)")
            }
            self.replaceExerciseIndex = nil
            return
        }

        for item in selection {
            draft.exercises.append(
                RoutineBuilderExerciseDraft(
                    id: UUID(),
                    databaseID: nil,
                    exerciseDatabaseID: item.databaseID,
                    name: item.name,
                    detail: "\(item.muscle) • \(item.equipment)",
                    restTimerSeconds: 60,
                    note: "",
                    sets: [RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 1")]
                )
            )
        }
    }
}

private struct ActiveWorkoutSessionScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ActiveWorkoutSessionDraft
    @State private var exerciseLibrary: ExerciseLibraryContent?
    @State private var replaceExerciseIndex: Int?
    @State private var restTimerService = RestTimerService()
    @State private var timerRemainingSeconds: Int?
    @State private var isDiscardConfirmationPresented = false
    @ObservedObject var state: WorkoutScreenState
    let makeExerciseLibrary: (ExerciseLibraryMode) -> ExerciseLibraryContent

    init(
        draft: ActiveWorkoutSessionDraft,
        state: WorkoutScreenState,
        makeExerciseLibrary: @escaping (ExerciseLibraryMode) -> ExerciseLibraryContent
    ) {
        _draft = State(initialValue: draft)
        self.state = state
        self.makeExerciseLibrary = makeExerciseLibrary
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Session") {
                    TextField("Workout Session Name", text: $draft.sessionName)
                    LabeledContent("Source", value: draft.sourceLabel)
                    if let timerRemainingSeconds {
                        LabeledContent("Rest Timer", value: restTimerDisplay(seconds: timerRemainingSeconds))
                    }
                }

                ForEach(Array(draft.exercises.indices), id: \.self) { exerciseIndex in
                    Section {
                        Text(draft.exercises[exerciseIndex].detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(draft.exercises[exerciseIndex].previousSummary)
                            Text(draft.exercises[exerciseIndex].maxVolumeSummary)
                            Text(draft.exercises[exerciseIndex].maxWeightSummary)
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                        HStack {
                            LabeledContent(
                                "Rest Timer",
                                value: restTimerDisplay(seconds: draft.exercises[exerciseIndex].restTimerSeconds)
                            )

                            Spacer(minLength: 0)

                            Button {
                                decrementRestTimer(forExerciseAt: exerciseIndex)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Decrease Rest Timer")

                            Button {
                                incrementRestTimer(forExerciseAt: exerciseIndex)
                            } label: {
                                Image(systemName: "plus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Increase Rest Timer")
                        }

                        ForEach(Array(draft.exercises[exerciseIndex].sets.indices), id: \.self) { setIndex in
                            WorkoutSetRowView(
                                set: $draft.exercises[exerciseIndex].sets[setIndex],
                                onCompletionChanged: { isCompleted in
                                    handleSetCompletionChanged(
                                        isCompleted: isCompleted,
                                        exerciseIndex: exerciseIndex,
                                        setIndex: setIndex
                                    )
                                }
                            )
                                .swipeActions {
                                    Button("Delete", role: .destructive) {
                                        draft = state.deleteActiveSet(
                                            activeSetDatabaseID: draft.exercises[exerciseIndex].sets[setIndex].databaseID,
                                            currentDraft: draft
                                        )
                                    }
                                }
                        }

                        Button("Add Set") {
                            draft = state.addActiveSet(
                                activeExerciseDatabaseID: draft.exercises[exerciseIndex].databaseID,
                                currentDraft: draft
                            )
                        }
                    } header: {
                        activeExerciseHeader(
                            title: draft.exercises[exerciseIndex].name,
                            exerciseIndex: exerciseIndex
                        )
                    }
                }

                Section {
                    Button("Add Exercise") {
                        replaceExerciseIndex = nil
                        exerciseLibrary = makeExerciseLibrary(.add)
                    }
                } header: {
                    Text("Exercises")
                }
            }
            .navigationTitle(draft.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard") {
                        isDiscardConfirmationPresented = true
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Finish") {
                        state.finishActiveWorkout()
                        dismiss()
                    }
                }
            }
            .sheet(item: $exerciseLibrary) { library in
                ExerciseLibraryPickerScreen(
                    content: library,
                    onConfirm: { selection in
                        handleLibrarySelection(selection)
                    }
                )
                .preferredColorScheme(.dark)
            }
            .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
                restTimerService.refreshTimer()
                timerRemainingSeconds = restTimerService.remainingSeconds()
            }
            .confirmationDialog(
                "Discard Workout?",
                isPresented: $isDiscardConfirmationPresented,
                titleVisibility: .visible
            ) {
                Button("Discard Workout", role: .destructive) {
                    state.discardActiveWorkout()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .accessibilityIdentifier("active-workout.screen")
        }
    }

    @ViewBuilder
    private func activeExerciseHeader(title: String, exerciseIndex: Int) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 0)
            Menu {
                Button("Replace Exercise") {
                    replaceExerciseIndex = exerciseIndex
                    exerciseLibrary = makeExerciseLibrary(.replace)
                }
                Button("Move Up") {
                    guard exerciseIndex > 0 else { return }
                    draft.exercises.swapAt(exerciseIndex, exerciseIndex - 1)
                }
                Button("Move Down") {
                    guard exerciseIndex < draft.exercises.count - 1 else { return }
                    draft.exercises.swapAt(exerciseIndex, exerciseIndex + 1)
                }
                Button("Delete Exercise", role: .destructive) {
                    draft = state.deleteActiveExercise(
                        activeExerciseDatabaseID: draft.exercises[exerciseIndex].databaseID,
                        currentDraft: draft
                    )
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func handleLibrarySelection(_ selection: [ExerciseLibraryItem]) {
        guard !selection.isEmpty else { return }

        if let replaceExerciseIndex {
            let selected = selection[0]
            draft = state.replaceActiveExercise(
                activeExerciseDatabaseID: draft.exercises[replaceExerciseIndex].databaseID,
                with: selected,
                currentDraft: draft
            )
            self.replaceExerciseIndex = nil
            return
        }

        draft = state.addExercises(selection, to: draft)
    }

    private func handleSetCompletionChanged(isCompleted: Bool, exerciseIndex: Int, setIndex: Int) {
        guard isCompleted else { return }

        let exercise = draft.exercises[exerciseIndex]
        let set = exercise.sets[setIndex]
        draft = state.completeActiveSet(
            activeSetDatabaseID: set.databaseID,
            kg: set.kg,
            reps: set.reps,
            currentDraft: draft
        )
        restTimerService.checkedSet(
            exerciseID: exercise.id,
            setID: set.id,
            timerSeconds: exercise.restTimerSeconds
        )
        timerRemainingSeconds = restTimerService.remainingSeconds()
    }

    private func incrementRestTimer(forExerciseAt exerciseIndex: Int) {
        let currentSeconds = draft.exercises[exerciseIndex].restTimerSeconds ?? 0
        draft.exercises[exerciseIndex].restTimerSeconds = currentSeconds + RestTimerValue.incrementSeconds
    }

    private func decrementRestTimer(forExerciseAt exerciseIndex: Int) {
        guard let currentSeconds = draft.exercises[exerciseIndex].restTimerSeconds else {
            return
        }

        draft.exercises[exerciseIndex].restTimerSeconds = RestTimerValue(currentSeconds)?.decreased()?.seconds
    }

    private func restTimerDisplay(seconds: Int?) -> String {
        guard let timer = RestTimerValue(seconds) else {
            return "No timer"
        }

        return timer.displayText
    }
}

private struct WorkoutSetRowView: View {
    @Binding var set: WorkoutSessionSetDraft
    let onCompletionChanged: (Bool) -> Void

    init(
        set: Binding<WorkoutSessionSetDraft>,
        onCompletionChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        _set = set
        self.onCompletionChanged = onCompletionChanged
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(set.label)
                .frame(width: 52, alignment: .leading)

            TextField("KG", text: $set.kg)
                .textFieldStyle(.roundedBorder)
                .keyboardType(.decimalPad)

            TextField("Reps", text: $set.reps)
                .textFieldStyle(.roundedBorder)
                .keyboardType(.numberPad)

            Toggle(
                "Done",
                isOn: Binding(
                    get: { set.isCompleted },
                    set: { newValue in
                        guard set.isCompleted != newValue else { return }
                        set.isCompleted = newValue
                        onCompletionChanged(newValue)
                    }
                )
            )
                .labelsHidden()
        }
        .font(.subheadline)
    }
}

private struct ExerciseLibraryPickerScreen: View {
    @Environment(\.dismiss) private var dismiss
    let content: ExerciseLibraryContent
    let onConfirm: ([ExerciseLibraryItem]) -> Void
    @State private var selectedIDs: Set<UUID> = []

    var body: some View {
        NavigationStack {
            List(content.items) { item in
                Button {
                    toggleSelection(for: item)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name)
                                .foregroundStyle(.primary)
                            Text("\(item.muscle) • \(item.equipment)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 0)

                        if selectedIDs.contains(item.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.tint)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle(content.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmButtonTitle) {
                        let selection = content.items.filter { selectedIDs.contains($0.id) }
                        onConfirm(selection)
                        dismiss()
                    }
                    .disabled(selectedIDs.isEmpty)
                }
            }
            .accessibilityIdentifier("exercise-library.screen")
        }
    }

    private var confirmButtonTitle: String {
        switch content.mode {
        case .add:
            return selectedIDs.count > 1 ? "Add \(selectedIDs.count)" : "Add"
        case .replace:
            return "Replace"
        }
    }

    private func toggleSelection(for item: ExerciseLibraryItem) {
        if content.mode == .replace {
            selectedIDs = [item.id]
            return
        }

        if selectedIDs.contains(item.id) {
            selectedIDs.remove(item.id)
        } else {
            selectedIDs.insert(item.id)
        }
    }
}

#Preview {
    let store = InMemoryExerciseLibraryStore(snapshot: .preview)
    let exerciseLibraryDomain = ExerciseLibraryDomain(store: store, assetStorage: ExerciseMediaFileStorage.preview)
    let workoutDomain = WorkoutDomain(
        database: .preview,
        exerciseLibraryStore: WorkoutExerciseLibraryAdapter(domain: exerciseLibraryDomain)
    )
    let exerciseLibraryState = ExerciseLibraryScreenState(domain: exerciseLibraryDomain)
    WorkoutScreen(state: WorkoutScreenState(domain: workoutDomain, exerciseLibraryScreenState: exerciseLibraryState))
        .preferredColorScheme(.dark)
}
