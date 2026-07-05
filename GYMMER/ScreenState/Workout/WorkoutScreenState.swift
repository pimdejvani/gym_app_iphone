import Combine
import Foundation

final class WorkoutScreenState: ObservableObject {
    let navigationTitle = "Workout"
    let primaryActionTitle = "Start Empty Workout"
    let secondaryActionTitle = "New Routine"
    let manageLibraryTitle = "Exercise Library"
    let emptyStateTitle = "Build your next session"
    let emptyStateMessage = "Start empty or jump into a saved routine group."

    @Published private(set) var overview: WorkoutOverview
    @Published var isExerciseLibraryPresented = false
    @Published var errorMessage: String?

    private let domain: WorkoutDomain
    let exerciseLibraryScreenState: ExerciseLibraryScreenState

    init(domain: WorkoutDomain, exerciseLibraryScreenState: ExerciseLibraryScreenState) {
        self.domain = domain
        self.exerciseLibraryScreenState = exerciseLibraryScreenState
        self.overview = (try? domain.workoutOverviewStore.fetchOverview()) ?? WorkoutOverview(routineGroups: [])
    }

    func reloadOverview() {
        do {
            overview = try domain.workoutOverviewStore.fetchOverview()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func makeNewRoutineDraft() -> RoutineBuilderDraft {
        do {
            return try domain.routineBuilderStore.makeNewRoutineDraft()
        } catch {
            errorMessage = error.localizedDescription
            return (try? MockRoutineBuilderStore().makeNewRoutineDraft())!
        }
    }

    func makeRoutineDraft(for routine: RoutineSummary) -> RoutineBuilderDraft {
        do {
            return try domain.routineBuilderStore.makeRoutineDraft(from: routine)
        } catch {
            errorMessage = error.localizedDescription
            return makeNewRoutineDraft()
        }
    }

    func saveRoutine(_ draft: RoutineBuilderDraft) {
        do {
            try domain.routineBuilderStore.saveRoutine(draft)
            reloadOverview()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func makeEmptyWorkoutDraft() -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.makeEmptyWorkoutDraft()
        } catch {
            errorMessage = error.localizedDescription
            return (try? MockActiveWorkoutSessionStore().makeEmptyWorkoutDraft())!
        }
    }

    func makeWorkoutDraft(for routine: RoutineSummary) -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.makeWorkoutDraft(from: routine)
        } catch {
            errorMessage = error.localizedDescription
            return makeEmptyWorkoutDraft()
        }
    }

    func addExercises(_ items: [ExerciseLibraryItem], to draft: ActiveWorkoutSessionDraft) -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.addExercises(items, to: draft)
        } catch {
            errorMessage = error.localizedDescription
            return draft
        }
    }

    func replaceActiveExercise(activeExerciseDatabaseID: Int64?, with item: ExerciseLibraryItem, currentDraft: ActiveWorkoutSessionDraft) -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.replaceExercise(activeExerciseDatabaseID: activeExerciseDatabaseID, with: item)
        } catch {
            errorMessage = error.localizedDescription
            return currentDraft
        }
    }

    func addActiveSet(activeExerciseDatabaseID: Int64?, currentDraft: ActiveWorkoutSessionDraft) -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.addSet(activeSetOwnerDatabaseID: activeExerciseDatabaseID)
        } catch {
            errorMessage = error.localizedDescription
            return currentDraft
        }
    }

    func completeActiveSet(activeSetDatabaseID: Int64?, kg: String, reps: String, currentDraft: ActiveWorkoutSessionDraft) -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.completeSet(
                activeSetDatabaseID: activeSetDatabaseID,
                weightText: kg,
                repetitionsText: reps,
                completedAt: Date()
            )
        } catch {
            errorMessage = error.localizedDescription
            return currentDraft
        }
    }

    func deleteActiveSet(activeSetDatabaseID: Int64?, currentDraft: ActiveWorkoutSessionDraft) -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.deleteSet(activeSetDatabaseID: activeSetDatabaseID)
        } catch {
            errorMessage = error.localizedDescription
            return currentDraft
        }
    }

    func deleteActiveExercise(activeExerciseDatabaseID: Int64?, currentDraft: ActiveWorkoutSessionDraft) -> ActiveWorkoutSessionDraft {
        do {
            return try domain.activeWorkoutSessionStore.deleteExercise(activeExerciseDatabaseID: activeExerciseDatabaseID)
        } catch {
            errorMessage = error.localizedDescription
            return currentDraft
        }
    }

    func finishActiveWorkout() {
        do {
            try domain.activeWorkoutSessionStore.finishActiveWorkout(finishedAt: Date())
            reloadOverview()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func discardActiveWorkout() {
        do {
            try domain.activeWorkoutSessionStore.discardActiveWorkout()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func makeExerciseLibrary(mode: ExerciseLibraryMode) -> ExerciseLibraryContent {
        do {
            return try domain.exerciseLibraryStore.makeLibrary(mode: mode)
        } catch {
            errorMessage = error.localizedDescription
            return ExerciseLibraryContent(id: UUID(), mode: mode, title: mode.title, items: [])
        }
    }

    func presentExerciseLibraryManager() {
        exerciseLibraryScreenState.reload()
        isExerciseLibraryPresented = true
    }
}
