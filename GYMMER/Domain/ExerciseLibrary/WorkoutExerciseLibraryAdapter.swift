import Foundation

struct WorkoutExerciseLibraryAdapter: WorkoutExerciseLibraryStore {
    let domain: ExerciseLibraryDomain

    func makeLibrary(mode: ExerciseLibraryMode) throws -> ExerciseLibraryContent {
        let snapshot = (try? domain.snapshot()) ?? .prototypeSeed
        let musclesByID = Dictionary(uniqueKeysWithValues: snapshot.muscles.map { ($0.id, $0.name) })
        let equipmentByID = Dictionary(uniqueKeysWithValues: snapshot.equipment.map { ($0.id, $0.name) })

        return ExerciseLibraryContent(
            id: UUID(),
            mode: mode,
            title: mode.title,
            items: snapshot.exercises
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map { exercise in
                    ExerciseLibraryItem(
                        id: exercise.id,
                        databaseID: StableExerciseLibraryID.databaseID(from: exercise.id),
                        name: exercise.name,
                        muscle: musclesByID[exercise.primaryMuscleID] ?? "Unknown",
                        equipment: equipmentByID[exercise.equipmentID] ?? "Unknown"
                    )
                }
        )
    }
}
