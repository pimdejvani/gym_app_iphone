import Foundation
import GRDB

protocol MasterDataStore {
    func fetchMuscles() throws -> [MuscleRecord]
    func fetchEquipment() throws -> [EquipmentRecord]
}

protocol RoutineStore {
    func createRoutineGroup(name: String) throws -> RoutineGroupRecord
    func fetchRoutineGroups() throws -> [RoutineGroupRecord]
}

protocol ActiveWorkoutStore {
    func hasActiveWorkoutSession() throws -> Bool
    func fetchActiveWorkoutSession() throws -> ActiveWorkoutSessionSnapshot?
    func startNoRoutineWorkout(startedAt: Date) throws -> ActiveWorkoutSessionSnapshot
    func startRoutineWorkout(routineId: Int64, startedAt: Date) throws -> ActiveWorkoutSessionSnapshot
    func addSet(to activeWorkoutExerciseId: Int64) throws -> ActiveWorkoutSetSnapshot
    func completeSet(id: Int64, weightKg: Double?, repetitions: Int?, completedAt: Date) throws
    func deleteSet(id: Int64) throws
    func deleteExercise(id: Int64) throws
    func replaceExercise(id: Int64, with exerciseId: Int64) throws -> ActiveWorkoutReplaceResult
    func finishActiveWorkout(finishedAt: Date) throws -> Int64?
    func discardActiveWorkout() throws
}

protocol WorkoutHistoryStore {
    func workoutSessionCount() throws -> Int
    @discardableResult
    func saveCompletedWorkout(_ workout: CompletedWorkoutHistoryDraft) throws -> Int64?
}

protocol StatisticsSnapshotStore {
    func snapshotCounts() throws -> StatisticSnapshotCounts
    func fetchPrevious(exerciseId: Int64, routineId: Int64?, setPosition: Int) throws -> PreviousSetSnapshotRecord?
    func fetchBest(exerciseId: Int64, metric: ExerciseBestMetric, source: StatisticRoutineSource) throws -> ExerciseBestSetSnapshotRecord?
    func resolveSetAutofill(
        exerciseId: Int64,
        routineId: Int64?,
        setPosition: Int,
        currentSessionCompletedSets: [CurrentSessionCompletedSetForAutofill]
    ) throws -> SetAutofillValue?
    func rebuildSnapshotsFromHistory() throws
}

struct StatisticSnapshotCounts: Equatable {
    let previousSetCount: Int
    let bestSetCount: Int
}

enum ActiveWorkoutValidationError: Error, Equatable {
    case missingWeight
    case missingRepetitions
    case negativeWeight
    case repetitionsMustBePositive
}

enum ActiveWorkoutStoreError: Error, Equatable {
    case routineNotFound
    case activeWorkoutNotFound
    case activeWorkoutExerciseNotFound
    case activeWorkoutSetNotFound
    case exerciseNotFound
}

enum ActiveWorkoutReplaceResult: Equatable {
    case replacedExistingExercise(ActiveWorkoutExerciseSnapshot)
    case addedNewExercise(ActiveWorkoutExerciseSnapshot)
}

struct ActiveWorkoutSessionSnapshot: Equatable {
    let id: Int64
    let routineId: Int64?
    let routineNameSnapshot: String?
    let sessionName: String?
    let startedAt: Date
    let exercises: [ActiveWorkoutExerciseSnapshot]
}

struct ActiveWorkoutExerciseSnapshot: Equatable {
    let id: Int64
    let exerciseId: Int64
    let routineExerciseId: Int64?
    let position: Int
    let restTimerSeconds: Int?
    let note: String?
    let sets: [ActiveWorkoutSetSnapshot]
}

struct ActiveWorkoutSetSnapshot: Equatable {
    let id: Int64
    let position: Int
    let weightKg: Double?
    let repetitions: Int?
    let isCompleted: Bool
    let completedAt: Date?
}

struct CompletedWorkoutHistoryDraft {
    let routineId: Int64?
    let routineNameSnapshot: String?
    let sessionName: String?
    let startedAt: Date
    let finishedAt: Date
    let durationSeconds: Int
    let exercises: [CompletedWorkoutExerciseDraft]
}

struct CompletedWorkoutExerciseDraft {
    let exerciseId: Int64
    let exerciseNameSnapshot: String
    let position: Int
    let routineExerciseId: Int64?
    let sets: [CompletedWorkoutSetDraft]
}

struct CompletedWorkoutSetDraft {
    let position: Int
    let weightKg: Double
    let repetitions: Int
    let completedAt: Date
}

struct StatisticRoutineSource: Equatable, Hashable {
    let kind: RoutineSourceKind
    let routineId: Int64?

    static func routine(_ routineId: Int64) -> StatisticRoutineSource {
        StatisticRoutineSource(kind: .routine, routineId: routineId)
    }

    static let noRoutine = StatisticRoutineSource(kind: .noRoutine, routineId: nil)
    static let allRoutines = StatisticRoutineSource(kind: .allRoutines, routineId: nil)

    var key: String {
        switch kind {
        case .routine:
            return "routine:\(routineId ?? 0)"
        case .noRoutine:
            return "noRoutine"
        case .allRoutines:
            return "allRoutines"
        }
    }
}

struct CurrentSessionCompletedSetForAutofill: Equatable {
    let exerciseId: Int64
    let weightKg: Double
    let repetitions: Int
    let completedAt: Date
}

struct SetAutofillValue: Equatable {
    let weightKg: Double
    let repetitions: Int
}

struct GRDBMasterDataStore: MasterDataStore {
    let database: AppDatabase

    func fetchMuscles() throws -> [MuscleRecord] {
        try database.read { db in
            try MuscleRecord
                .order(Column("name"))
                .fetchAll(db)
        }
    }

    func fetchEquipment() throws -> [EquipmentRecord] {
        try database.read { db in
            try EquipmentRecord
                .order(Column("name"))
                .fetchAll(db)
        }
    }
}

struct GRDBRoutineStore: RoutineStore {
    let database: AppDatabase

    func createRoutineGroup(name: String) throws -> RoutineGroupRecord {
        try database.write { db in
            let nextPosition = (try Int.fetchOne(db, sql: "SELECT COALESCE(MAX(position), -1) + 1 FROM routine_groups")) ?? 0
            let now = Date()
            var record = RoutineGroupRecord(
                id: nil,
                name: name,
                position: nextPosition,
                createdAt: now,
                updatedAt: now
            )
            try record.insert(db)
            return record
        }
    }

    func fetchRoutineGroups() throws -> [RoutineGroupRecord] {
        try database.read { db in
            try RoutineGroupRecord
                .order(Column("position"), Column("name"))
                .fetchAll(db)
        }
    }
}

struct GRDBActiveWorkoutStore: ActiveWorkoutStore {
    let database: AppDatabase

    func hasActiveWorkoutSession() throws -> Bool {
        try database.read { db in
            try ActiveWorkoutSessionRecord.fetchCount(db) > 0
        }
    }

    func fetchActiveWorkoutSession() throws -> ActiveWorkoutSessionSnapshot? {
        try database.read { db in
            try fetchActiveWorkoutSession(db)
        }
    }

    func startNoRoutineWorkout(startedAt: Date) throws -> ActiveWorkoutSessionSnapshot {
        try database.write { db in
            if let existing = try fetchActiveWorkoutSession(db) {
                return existing
            }

            var session = ActiveWorkoutSessionRecord(
                id: nil,
                routineId: nil,
                routineNameSnapshot: nil,
                sessionName: defaultSessionName(sourceName: "No Routine", startedAt: startedAt),
                startedAt: startedAt
            )
            try session.insert(db)
            guard let sessionId = session.id else {
                throw ActiveWorkoutStoreError.activeWorkoutNotFound
            }
            return ActiveWorkoutSessionSnapshot(
                id: sessionId,
                routineId: nil,
                routineNameSnapshot: nil,
                sessionName: session.sessionName,
                startedAt: startedAt,
                exercises: []
            )
        }
    }

    func startRoutineWorkout(routineId: Int64, startedAt: Date) throws -> ActiveWorkoutSessionSnapshot {
        try database.write { db in
            if let existing = try fetchActiveWorkoutSession(db) {
                return existing
            }

            guard let routine = try RoutineRecord.fetchOne(db, key: routineId) else {
                throw ActiveWorkoutStoreError.routineNotFound
            }

            var session = ActiveWorkoutSessionRecord(
                id: nil,
                routineId: routineId,
                routineNameSnapshot: routine.name,
                sessionName: defaultSessionName(sourceName: routine.name, startedAt: startedAt),
                startedAt: startedAt
            )
            try session.insert(db)
            guard let sessionId = session.id else {
                throw ActiveWorkoutStoreError.activeWorkoutNotFound
            }

            let routineExercises = try RoutineExerciseRecord
                .filter(Column("routineId") == routineId)
                .order(Column("position"))
                .fetchAll(db)

            for routineExercise in routineExercises {
                guard let routineExerciseId = routineExercise.id else { continue }
                var activeExercise = ActiveWorkoutExerciseRecord(
                    id: nil,
                    activeWorkoutSessionId: sessionId,
                    exerciseId: routineExercise.exerciseId,
                    routineExerciseId: routineExerciseId,
                    position: routineExercise.position,
                    restTimerSeconds: routineExercise.restTimerSeconds,
                    note: routineExercise.note
                )
                try activeExercise.insert(db)
                guard let activeExerciseId = activeExercise.id else { continue }

                let routineSets = try RoutineExerciseSetRecord
                    .filter(Column("routineExerciseId") == routineExerciseId)
                    .order(Column("position"))
                    .fetchAll(db)
                let sourceSetPositions = routineSets.isEmpty ? [0] : routineSets.map(\.position)

                for position in sourceSetPositions {
                    var activeSet = ActiveWorkoutSetRecord(
                        id: nil,
                        activeWorkoutExerciseId: activeExerciseId,
                        position: position,
                        weightKg: nil,
                        repetitions: nil,
                        isCompleted: false,
                        completedAt: nil
                    )
                    try activeSet.insert(db)
                }
            }

            guard let snapshot = try fetchActiveWorkoutSession(db) else {
                throw ActiveWorkoutStoreError.activeWorkoutNotFound
            }
            return snapshot
        }
    }

    func addSet(to activeWorkoutExerciseId: Int64) throws -> ActiveWorkoutSetSnapshot {
        try database.write { db in
            guard try ActiveWorkoutExerciseRecord.fetchOne(db, key: activeWorkoutExerciseId) != nil else {
                throw ActiveWorkoutStoreError.activeWorkoutExerciseNotFound
            }
            let nextPosition = (try Int.fetchOne(
                db,
                sql: "SELECT COALESCE(MAX(position), -1) + 1 FROM active_workout_sets WHERE activeWorkoutExerciseId = ?",
                arguments: [activeWorkoutExerciseId]
            )) ?? 0

            var set = ActiveWorkoutSetRecord(
                id: nil,
                activeWorkoutExerciseId: activeWorkoutExerciseId,
                position: nextPosition,
                weightKg: nil,
                repetitions: nil,
                isCompleted: false,
                completedAt: nil
            )
            try set.insert(db)
            guard let setId = set.id else {
                throw ActiveWorkoutStoreError.activeWorkoutSetNotFound
            }
            return ActiveWorkoutSetSnapshot(
                id: setId,
                position: nextPosition,
                weightKg: nil,
                repetitions: nil,
                isCompleted: false,
                completedAt: nil
            )
        }
    }

    func completeSet(id: Int64, weightKg: Double?, repetitions: Int?, completedAt: Date) throws {
        guard let weightKg else {
            throw ActiveWorkoutValidationError.missingWeight
        }
        guard let repetitions else {
            throw ActiveWorkoutValidationError.missingRepetitions
        }
        guard weightKg >= 0 else {
            throw ActiveWorkoutValidationError.negativeWeight
        }
        guard repetitions > 0 else {
            throw ActiveWorkoutValidationError.repetitionsMustBePositive
        }

        try database.write { db in
            guard var set = try ActiveWorkoutSetRecord.fetchOne(db, key: id) else {
                throw ActiveWorkoutStoreError.activeWorkoutSetNotFound
            }
            set.weightKg = weightKg
            set.repetitions = repetitions
            set.isCompleted = true
            set.completedAt = completedAt
            try set.update(db)
        }
    }

    func deleteSet(id: Int64) throws {
        try database.write { db in
            guard let set = try ActiveWorkoutSetRecord.fetchOne(db, key: id) else {
                throw ActiveWorkoutStoreError.activeWorkoutSetNotFound
            }
            try set.delete(db)
            try db.execute(
                sql: """
                    UPDATE active_workout_sets
                    SET position = position - 1
                    WHERE activeWorkoutExerciseId = ? AND position > ?
                    """,
                arguments: [set.activeWorkoutExerciseId, set.position]
            )
        }
    }

    func deleteExercise(id: Int64) throws {
        try database.write { db in
            guard let exercise = try ActiveWorkoutExerciseRecord.fetchOne(db, key: id) else {
                throw ActiveWorkoutStoreError.activeWorkoutExerciseNotFound
            }
            try exercise.delete(db)
            try db.execute(
                sql: """
                    UPDATE active_workout_exercises
                    SET position = position - 1
                    WHERE activeWorkoutSessionId = ? AND position > ?
                    """,
                arguments: [exercise.activeWorkoutSessionId, exercise.position]
            )
        }
    }

    func replaceExercise(id: Int64, with exerciseId: Int64) throws -> ActiveWorkoutReplaceResult {
        try database.write { db in
            guard try ExerciseRecord.fetchOne(db, key: exerciseId) != nil else {
                throw ActiveWorkoutStoreError.exerciseNotFound
            }
            guard var activeExercise = try ActiveWorkoutExerciseRecord.fetchOne(db, key: id) else {
                throw ActiveWorkoutStoreError.activeWorkoutExerciseNotFound
            }

            let completedSetCount = try ActiveWorkoutSetRecord
                .filter(Column("activeWorkoutExerciseId") == id && Column("isCompleted") == true)
                .fetchCount(db)

            if completedSetCount > 0 {
                let nextPosition = (try Int.fetchOne(
                    db,
                    sql: "SELECT COALESCE(MAX(position), -1) + 1 FROM active_workout_exercises WHERE activeWorkoutSessionId = ?",
                    arguments: [activeExercise.activeWorkoutSessionId]
                )) ?? 0
                var addedExercise = ActiveWorkoutExerciseRecord(
                    id: nil,
                    activeWorkoutSessionId: activeExercise.activeWorkoutSessionId,
                    exerciseId: exerciseId,
                    routineExerciseId: nil,
                    position: nextPosition,
                    restTimerSeconds: nil,
                    note: nil
                )
                try addedExercise.insert(db)
                guard let addedExerciseId = addedExercise.id else {
                    throw ActiveWorkoutStoreError.activeWorkoutExerciseNotFound
                }
                var addedSet = ActiveWorkoutSetRecord(
                    id: nil,
                    activeWorkoutExerciseId: addedExerciseId,
                    position: 0,
                    weightKg: nil,
                    repetitions: nil,
                    isCompleted: false,
                    completedAt: nil
                )
                try addedSet.insert(db)
                return .addedNewExercise(try fetchActiveWorkoutExercise(db, id: addedExerciseId))
            }

            activeExercise.exerciseId = exerciseId
            activeExercise.routineExerciseId = nil
            try activeExercise.update(db)
            return .replacedExistingExercise(try fetchActiveWorkoutExercise(db, id: id))
        }
    }

    func finishActiveWorkout(finishedAt: Date) throws -> Int64? {
        try database.write { db in
            guard let session = try ActiveWorkoutSessionRecord
                .order(Column("startedAt"))
                .fetchOne(db) else {
                throw ActiveWorkoutStoreError.activeWorkoutNotFound
            }
            guard let sessionId = session.id else {
                throw ActiveWorkoutStoreError.activeWorkoutNotFound
            }

            let completedSetCount = try Int.fetchOne(
                db,
                sql: """
                    SELECT COUNT(*)
                    FROM active_workout_sets
                    JOIN active_workout_exercises
                    ON active_workout_sets.activeWorkoutExerciseId = active_workout_exercises.id
                    WHERE active_workout_exercises.activeWorkoutSessionId = ?
                    AND active_workout_sets.isCompleted = 1
                    """,
                arguments: [sessionId]
            ) ?? 0

            guard completedSetCount > 0 else {
                try session.delete(db)
                return nil
            }

            var completedSession = CompletedWorkoutSessionRecord(
                id: nil,
                routineId: session.routineId,
                routineNameSnapshot: session.routineNameSnapshot,
                sessionName: session.sessionName,
                startedAt: session.startedAt,
                finishedAt: finishedAt,
                durationSeconds: max(0, Int(finishedAt.timeIntervalSince(session.startedAt)))
            )
            try completedSession.insert(db)
            guard let completedSessionId = completedSession.id else {
                throw ActiveWorkoutStoreError.activeWorkoutNotFound
            }

            let activeExercises = try ActiveWorkoutExerciseRecord
                .filter(Column("activeWorkoutSessionId") == sessionId)
                .order(Column("position"))
                .fetchAll(db)

            for activeExercise in activeExercises {
                guard let activeExerciseId = activeExercise.id else { continue }
                let completedSets = try ActiveWorkoutSetRecord
                    .filter(Column("activeWorkoutExerciseId") == activeExerciseId && Column("isCompleted") == true)
                    .order(Column("position"))
                    .fetchAll(db)
                guard !completedSets.isEmpty else { continue }

                guard let exercise = try ExerciseRecord.fetchOne(db, key: activeExercise.exerciseId) else {
                    throw ActiveWorkoutStoreError.exerciseNotFound
                }
                var completedExercise = CompletedWorkoutExerciseRecord(
                    id: nil,
                    completedWorkoutSessionId: completedSessionId,
                    exerciseId: activeExercise.exerciseId,
                    exerciseNameSnapshot: exercise.name,
                    position: activeExercise.position,
                    routineExerciseId: activeExercise.routineExerciseId
                )
                try completedExercise.insert(db)
                guard let completedExerciseId = completedExercise.id else { continue }

                for set in completedSets {
                    guard let weightKg = set.weightKg, let repetitions = set.repetitions, let completedAt = set.completedAt else {
                        continue
                    }
                    var completedSet = CompletedWorkoutSetRecord(
                        id: nil,
                        completedWorkoutExerciseId: completedExerciseId,
                        position: set.position,
                        weightKg: weightKg,
                        repetitions: repetitions,
                        completedAt: completedAt
                    )
                    try completedSet.insert(db)
                }
            }

            try StatisticsSnapshotEngine.rebuildSnapshots(in: db)
            try session.delete(db)
            return completedSessionId
        }
    }

    func discardActiveWorkout() throws {
        try database.write { db in
            try ActiveWorkoutSessionRecord.deleteAll(db)
        }
    }

    private func fetchActiveWorkoutSession(_ db: Database) throws -> ActiveWorkoutSessionSnapshot? {
        guard let session = try ActiveWorkoutSessionRecord
            .order(Column("startedAt"))
            .fetchOne(db),
            let sessionId = session.id else {
            return nil
        }

        let exercises = try ActiveWorkoutExerciseRecord
            .filter(Column("activeWorkoutSessionId") == sessionId)
            .order(Column("position"))
            .fetchAll(db)
            .map { exercise in
                try activeWorkoutExerciseSnapshot(db, record: exercise)
            }

        return ActiveWorkoutSessionSnapshot(
            id: sessionId,
            routineId: session.routineId,
            routineNameSnapshot: session.routineNameSnapshot,
            sessionName: session.sessionName,
            startedAt: session.startedAt,
            exercises: exercises
        )
    }

    private func fetchActiveWorkoutExercise(_ db: Database, id: Int64) throws -> ActiveWorkoutExerciseSnapshot {
        guard let exercise = try ActiveWorkoutExerciseRecord.fetchOne(db, key: id) else {
            throw ActiveWorkoutStoreError.activeWorkoutExerciseNotFound
        }
        return try activeWorkoutExerciseSnapshot(db, record: exercise)
    }

    private func activeWorkoutExerciseSnapshot(_ db: Database, record: ActiveWorkoutExerciseRecord) throws -> ActiveWorkoutExerciseSnapshot {
        guard let exerciseId = record.id else {
            throw ActiveWorkoutStoreError.activeWorkoutExerciseNotFound
        }

        let sets = try ActiveWorkoutSetRecord
            .filter(Column("activeWorkoutExerciseId") == exerciseId)
            .order(Column("position"))
            .fetchAll(db)
            .map { set in
                ActiveWorkoutSetSnapshot(
                    id: set.id ?? 0,
                    position: set.position,
                    weightKg: set.weightKg,
                    repetitions: set.repetitions,
                    isCompleted: set.isCompleted,
                    completedAt: set.completedAt
                )
            }

        return ActiveWorkoutExerciseSnapshot(
            id: exerciseId,
            exerciseId: record.exerciseId,
            routineExerciseId: record.routineExerciseId,
            position: record.position,
            restTimerSeconds: record.restTimerSeconds,
            note: record.note,
            sets: sets
        )
    }

    private func defaultSessionName(sourceName: String, startedAt: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "d MMM h a"
        return "\(sourceName) \(formatter.string(from: startedAt))"
    }
}

struct GRDBWorkoutHistoryStore: WorkoutHistoryStore {
    let database: AppDatabase

    func workoutSessionCount() throws -> Int {
        try database.read { db in
            try CompletedWorkoutSessionRecord.fetchCount(db)
        }
    }

    @discardableResult
    func saveCompletedWorkout(_ workout: CompletedWorkoutHistoryDraft) throws -> Int64? {
        try database.write { db in
            let exercisesWithCompletedSets = workout.exercises.filter { !$0.sets.isEmpty }
            guard !exercisesWithCompletedSets.isEmpty else {
                return nil
            }

            var session = CompletedWorkoutSessionRecord(
                id: nil,
                routineId: workout.routineId,
                routineNameSnapshot: workout.routineNameSnapshot,
                sessionName: workout.sessionName,
                startedAt: workout.startedAt,
                finishedAt: workout.finishedAt,
                durationSeconds: workout.durationSeconds
            )
            try session.insert(db)
            guard let sessionId = session.id else {
                return nil
            }

            for exerciseDraft in exercisesWithCompletedSets {
                var exercise = CompletedWorkoutExerciseRecord(
                    id: nil,
                    completedWorkoutSessionId: sessionId,
                    exerciseId: exerciseDraft.exerciseId,
                    exerciseNameSnapshot: exerciseDraft.exerciseNameSnapshot,
                    position: exerciseDraft.position,
                    routineExerciseId: exerciseDraft.routineExerciseId
                )
                try exercise.insert(db)
                guard let completedWorkoutExerciseId = exercise.id else {
                    continue
                }

                for setDraft in exerciseDraft.sets {
                    var set = CompletedWorkoutSetRecord(
                        id: nil,
                        completedWorkoutExerciseId: completedWorkoutExerciseId,
                        position: setDraft.position,
                        weightKg: setDraft.weightKg,
                        repetitions: setDraft.repetitions,
                        completedAt: setDraft.completedAt
                    )
                    try set.insert(db)
                }
            }

            try StatisticsSnapshotEngine.rebuildSnapshots(in: db)
            return sessionId
        }
    }
}

struct GRDBStatisticsSnapshotStore: StatisticsSnapshotStore {
    let database: AppDatabase

    func snapshotCounts() throws -> StatisticSnapshotCounts {
        try database.read { db in
            StatisticSnapshotCounts(
                previousSetCount: try PreviousSetSnapshotRecord.fetchCount(db),
                bestSetCount: try ExerciseBestSetSnapshotRecord.fetchCount(db)
            )
        }
    }

    func fetchPrevious(exerciseId: Int64, routineId: Int64?, setPosition: Int) throws -> PreviousSetSnapshotRecord? {
        guard let routineId else {
            return nil
        }

        return try database.read { db in
            try PreviousSetSnapshotRecord
                .filter(Column("exerciseId") == exerciseId)
                .filter(Column("routineId") == routineId)
                .filter(Column("setPosition") == setPosition)
                .fetchOne(db)
        }
    }

    func fetchBest(exerciseId: Int64, metric: ExerciseBestMetric, source: StatisticRoutineSource) throws -> ExerciseBestSetSnapshotRecord? {
        try database.read { db in
            try ExerciseBestSetSnapshotRecord
                .filter(Column("exerciseId") == exerciseId)
                .filter(Column("metric") == metric.rawValue)
                .filter(Column("routineSourceKey") == source.key)
                .fetchOne(db)
        }
    }

    func resolveSetAutofill(
        exerciseId: Int64,
        routineId: Int64?,
        setPosition: Int,
        currentSessionCompletedSets: [CurrentSessionCompletedSetForAutofill]
    ) throws -> SetAutofillValue? {
        if let previous = try fetchPrevious(exerciseId: exerciseId, routineId: routineId, setPosition: setPosition) {
            return SetAutofillValue(weightKg: previous.weightKg, repetitions: previous.repetitions)
        }

        return currentSessionCompletedSets
            .filter { $0.exerciseId == exerciseId }
            .max { $0.completedAt < $1.completedAt }
            .map { SetAutofillValue(weightKg: $0.weightKg, repetitions: $0.repetitions) }
    }

    func rebuildSnapshotsFromHistory() throws {
        try database.write { db in
            try StatisticsSnapshotEngine.rebuildSnapshots(in: db)
        }
    }
}

enum ExerciseBestMetric: String, Codable, Hashable {
    case maxVolume
    case maxWeight
}

enum RoutineSourceKind: String, Codable, Hashable {
    case routine
    case noRoutine
    case allRoutines
}

enum StatisticsSnapshotError: Error, Equatable {
    case invalidCompletedSet(completedWorkoutSetId: Int64)
}

struct MuscleRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "muscles"

    var id: Int64?
    var name: String

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct EquipmentRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "equipment"

    var id: Int64?
    var name: String

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ExerciseRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "exercises"

    var id: Int64?
    var name: String
    var primaryMuscleId: Int64
    var equipmentId: Int64
    var iconFileName: String?
    var createdAt: Date
    var updatedAt: Date

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ExerciseSecondaryMuscleRecord: Codable, FetchableRecord, PersistableRecord, TableRecord {
    static let databaseTableName = "exercise_secondary_muscles"

    let exerciseId: Int64
    let muscleId: Int64
    let position: Int
}

struct ExerciseMediaRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "exercise_media"

    var id: Int64?
    var exerciseId: Int64
    var fileName: String
    var relativePath: String
    var kind: LibraryExerciseAsset.Kind
    var position: Int

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct RoutineGroupRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "routine_groups"

    var id: Int64?
    var name: String
    var position: Int
    var createdAt: Date
    var updatedAt: Date

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct RoutineRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "routines"

    var id: Int64?
    var routineGroupId: Int64
    var name: String
    var position: Int
    var createdAt: Date
    var updatedAt: Date

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct RoutineExerciseRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "routine_exercises"

    var id: Int64?
    var routineId: Int64
    var exerciseId: Int64
    var position: Int
    var restTimerSeconds: Int?
    var note: String?

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct RoutineExerciseSetRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "routine_exercise_sets"

    var id: Int64?
    var routineExerciseId: Int64
    var position: Int

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ActiveWorkoutSessionRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "active_workout_sessions"

    var id: Int64?
    var routineId: Int64?
    var routineNameSnapshot: String?
    var sessionName: String?
    var startedAt: Date

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ActiveWorkoutExerciseRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "active_workout_exercises"

    var id: Int64?
    var activeWorkoutSessionId: Int64
    var exerciseId: Int64
    var routineExerciseId: Int64?
    var position: Int
    var restTimerSeconds: Int?
    var note: String?

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ActiveWorkoutSetRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "active_workout_sets"

    var id: Int64?
    var activeWorkoutExerciseId: Int64
    var position: Int
    var weightKg: Double?
    var repetitions: Int?
    var isCompleted: Bool
    var completedAt: Date?

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct CompletedWorkoutSessionRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "completed_workout_sessions"

    var id: Int64?
    var routineId: Int64?
    var routineNameSnapshot: String?
    var sessionName: String?
    var startedAt: Date
    var finishedAt: Date
    var durationSeconds: Int

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct CompletedWorkoutExerciseRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "completed_workout_exercises"

    var id: Int64?
    var completedWorkoutSessionId: Int64
    var exerciseId: Int64
    var exerciseNameSnapshot: String
    var position: Int
    var routineExerciseId: Int64?

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct CompletedWorkoutSetRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "completed_workout_sets"

    var id: Int64?
    var completedWorkoutExerciseId: Int64
    var position: Int
    var weightKg: Double
    var repetitions: Int
    var completedAt: Date

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct PreviousSetSnapshotRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "previous_set_snapshots"

    var id: Int64?
    var exerciseId: Int64
    var routineId: Int64?
    var setPosition: Int
    var completedWorkoutSessionId: Int64
    var completedWorkoutSetId: Int64
    var weightKg: Double
    var repetitions: Int
    var completedAt: Date

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ExerciseBestSetSnapshotRecord: Codable, FetchableRecord, MutablePersistableRecord, TableRecord {
    static let databaseTableName = "exercise_best_set_snapshots"

    var id: Int64?
    var exerciseId: Int64
    var metric: ExerciseBestMetric
    var routineSourceKind: RoutineSourceKind
    var routineSourceKey: String
    var routineId: Int64?
    var completedWorkoutSessionId: Int64
    var completedWorkoutSetId: Int64
    var weightKg: Double
    var repetitions: Int
    var volumeKg: Double
    var completedAt: Date

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

private enum StatisticsSnapshotEngine {
    static func rebuildSnapshots(in db: Database) throws {
        try PreviousSetSnapshotRecord.deleteAll(db)
        try ExerciseBestSetSnapshotRecord.deleteAll(db)

        let completedSets = try completedSetFacts(in: db)
        var previousSnapshots: [PreviousKey: CompletedSetFact] = [:]
        var bestSnapshots: [BestKey: CompletedSetFact] = [:]

        for completedSet in completedSets {
            guard completedSet.repetitions > 0 else {
                throw StatisticsSnapshotError.invalidCompletedSet(completedWorkoutSetId: completedSet.completedWorkoutSetId)
            }

            if let routineId = completedSet.routineId {
                let key = PreviousKey(
                    exerciseId: completedSet.exerciseId,
                    routineId: routineId,
                    setPosition: completedSet.setPosition
                )
                if shouldReplacePrevious(current: previousSnapshots[key], candidate: completedSet) {
                    previousSnapshots[key] = completedSet
                }
            }

            for source in sources(for: completedSet) {
                let maxVolumeKey = BestKey(
                    exerciseId: completedSet.exerciseId,
                    metric: .maxVolume,
                    source: source
                )
                if shouldReplaceMaxVolume(current: bestSnapshots[maxVolumeKey], candidate: completedSet) {
                    bestSnapshots[maxVolumeKey] = completedSet
                }

                let maxWeightKey = BestKey(
                    exerciseId: completedSet.exerciseId,
                    metric: .maxWeight,
                    source: source
                )
                if shouldReplaceMaxWeight(current: bestSnapshots[maxWeightKey], candidate: completedSet) {
                    bestSnapshots[maxWeightKey] = completedSet
                }
            }
        }

        for (key, completedSet) in previousSnapshots {
            var snapshot = PreviousSetSnapshotRecord(
                id: nil,
                exerciseId: key.exerciseId,
                routineId: key.routineId,
                setPosition: key.setPosition,
                completedWorkoutSessionId: completedSet.completedWorkoutSessionId,
                completedWorkoutSetId: completedSet.completedWorkoutSetId,
                weightKg: completedSet.weightKg,
                repetitions: completedSet.repetitions,
                completedAt: completedSet.completedAt
            )
            try snapshot.insert(db)
        }

        for (key, completedSet) in bestSnapshots {
            var snapshot = ExerciseBestSetSnapshotRecord(
                id: nil,
                exerciseId: key.exerciseId,
                metric: key.metric,
                routineSourceKind: key.source.kind,
                routineSourceKey: key.source.key,
                routineId: key.source.routineId,
                completedWorkoutSessionId: completedSet.completedWorkoutSessionId,
                completedWorkoutSetId: completedSet.completedWorkoutSetId,
                weightKg: completedSet.weightKg,
                repetitions: completedSet.repetitions,
                volumeKg: completedSet.volumeKg,
                completedAt: completedSet.completedAt
            )
            try snapshot.insert(db)
        }
    }

    private static func completedSetFacts(in db: Database) throws -> [CompletedSetFact] {
        let rows = try Row.fetchAll(
            db,
            sql: """
            SELECT
                completed_workout_sessions.id AS completedWorkoutSessionId,
                completed_workout_sessions.routineId AS routineId,
                completed_workout_exercises.exerciseId AS exerciseId,
                completed_workout_sets.id AS completedWorkoutSetId,
                completed_workout_sets.position AS setPosition,
                completed_workout_sets.weightKg AS weightKg,
                completed_workout_sets.repetitions AS repetitions,
                completed_workout_sets.completedAt AS completedAt
            FROM completed_workout_sets
            JOIN completed_workout_exercises
                ON completed_workout_exercises.id = completed_workout_sets.completedWorkoutExerciseId
            JOIN completed_workout_sessions
                ON completed_workout_sessions.id = completed_workout_exercises.completedWorkoutSessionId
            ORDER BY completed_workout_sets.completedAt, completed_workout_sets.id
            """
        )

        return rows.map { row in
            let weightKg: Double = row["weightKg"]
            let repetitions: Int = row["repetitions"]
            return CompletedSetFact(
                completedWorkoutSessionId: row["completedWorkoutSessionId"],
                routineId: row["routineId"],
                exerciseId: row["exerciseId"],
                completedWorkoutSetId: row["completedWorkoutSetId"],
                setPosition: row["setPosition"],
                weightKg: weightKg,
                repetitions: repetitions,
                volumeKg: weightKg * Double(repetitions),
                completedAt: row["completedAt"]
            )
        }
    }

    private static func sources(for completedSet: CompletedSetFact) -> [StatisticRoutineSource] {
        if let routineId = completedSet.routineId {
            return [.routine(routineId), .allRoutines]
        } else {
            return [.noRoutine, .allRoutines]
        }
    }

    private static func shouldReplacePrevious(current: CompletedSetFact?, candidate: CompletedSetFact) -> Bool {
        guard let current else {
            return true
        }

        if candidate.completedAt != current.completedAt {
            return candidate.completedAt > current.completedAt
        }
        return candidate.completedWorkoutSetId > current.completedWorkoutSetId
    }

    private static func shouldReplaceMaxVolume(current: CompletedSetFact?, candidate: CompletedSetFact) -> Bool {
        guard let current else {
            return true
        }

        if candidate.volumeKg != current.volumeKg {
            return candidate.volumeKg > current.volumeKg
        }
        if candidate.weightKg != current.weightKg {
            return candidate.weightKg > current.weightKg
        }
        return candidate.repetitions > current.repetitions
    }

    private static func shouldReplaceMaxWeight(current: CompletedSetFact?, candidate: CompletedSetFact) -> Bool {
        guard let current else {
            return true
        }

        if candidate.weightKg != current.weightKg {
            return candidate.weightKg > current.weightKg
        }
        return candidate.repetitions > current.repetitions
    }
}

private struct CompletedSetFact {
    let completedWorkoutSessionId: Int64
    let routineId: Int64?
    let exerciseId: Int64
    let completedWorkoutSetId: Int64
    let setPosition: Int
    let weightKg: Double
    let repetitions: Int
    let volumeKg: Double
    let completedAt: Date
}

private struct PreviousKey: Hashable {
    let exerciseId: Int64
    let routineId: Int64
    let setPosition: Int
}

private struct BestKey: Hashable {
    let exerciseId: Int64
    let metric: ExerciseBestMetric
    let source: StatisticRoutineSource
}
