import Combine
import Foundation

final class AppContainer: ObservableObject {
    let database: AppDatabase
    let exerciseLibraryStore: any ExerciseLibraryStore
    let exerciseLibraryDomain: ExerciseLibraryDomain
    let exerciseLibraryScreenState: ExerciseLibraryScreenState
    let workoutDomain: WorkoutDomain
    let workoutScreenState: WorkoutScreenState

    init(
        database: AppDatabase,
        exerciseLibraryStore: any ExerciseLibraryStore,
        exerciseLibraryDomain: ExerciseLibraryDomain,
        exerciseLibraryScreenState: ExerciseLibraryScreenState,
        workoutDomain: WorkoutDomain,
        workoutScreenState: WorkoutScreenState
    ) {
        self.database = database
        self.exerciseLibraryStore = exerciseLibraryStore
        self.exerciseLibraryDomain = exerciseLibraryDomain
        self.exerciseLibraryScreenState = exerciseLibraryScreenState
        self.workoutDomain = workoutDomain
        self.workoutScreenState = workoutScreenState
    }

    static func makeLive() -> AppContainer {
        let database = (try? AppDatabase.makeLive()) ?? .preview
        let exerciseLibraryStore = GRDBExerciseLibraryStore(database: database)
        let assetStorage = (try? ExerciseMediaFileStorage.makeLive()) ?? .preview
        let exerciseLibraryDomain = ExerciseLibraryDomain(
            store: exerciseLibraryStore,
            assetStorage: assetStorage
        )
        let exerciseLibraryScreenState = ExerciseLibraryScreenState(domain: exerciseLibraryDomain)
        let workoutDomain = WorkoutDomain(
            database: database,
            workoutOverviewStore: GRDBWorkoutOverviewStore(database: database),
            routineBuilderStore: GRDBRoutineBuilderStore(database: database),
            activeWorkoutSessionStore: GRDBActiveWorkoutSessionStore(database: database),
            exerciseLibraryStore: WorkoutExerciseLibraryAdapter(domain: exerciseLibraryDomain)
        )
        let workoutScreenState = WorkoutScreenState(
            domain: workoutDomain,
            exerciseLibraryScreenState: exerciseLibraryScreenState
        )

        return AppContainer(
            database: database,
            exerciseLibraryStore: exerciseLibraryStore,
            exerciseLibraryDomain: exerciseLibraryDomain,
            exerciseLibraryScreenState: exerciseLibraryScreenState,
            workoutDomain: workoutDomain,
            workoutScreenState: workoutScreenState
        )
    }
}
