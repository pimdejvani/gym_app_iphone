import Foundation
import GRDB

struct AppDatabase {
    let writer: any DatabaseWriter

    static func makeLive(fileManager: FileManager = .default) throws -> AppDatabase {
        let applicationSupportURL = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )

        let folderURL = applicationSupportURL.appendingPathComponent("GYMMER", isDirectory: true)
        try fileManager.createDirectory(
            at: folderURL,
            withIntermediateDirectories: true,
            attributes: nil
        )

        let databaseURL = folderURL.appendingPathComponent("gymmer.sqlite")
        return try makeDatabase(atPath: databaseURL.path)
    }

    static var preview: AppDatabase {
        try! makeInMemory()
    }

    static func makeInMemory() throws -> AppDatabase {
        try makeDatabase(atPath: ":memory:")
    }

    static func makeForTesting(at databaseURL: URL) throws -> AppDatabase {
        try makeDatabase(atPath: databaseURL.path)
    }

    func read<T>(_ value: (Database) throws -> T) throws -> T {
        try writer.read(value)
    }

    func write<T>(_ updates: (Database) throws -> T) throws -> T {
        try writer.write(updates)
    }

    var masterDataStore: GRDBMasterDataStore {
        GRDBMasterDataStore(database: self)
    }

    var routineStore: GRDBRoutineStore {
        GRDBRoutineStore(database: self)
    }

    var activeWorkoutStore: GRDBActiveWorkoutStore {
        GRDBActiveWorkoutStore(database: self)
    }

    var workoutHistoryStore: GRDBWorkoutHistoryStore {
        GRDBWorkoutHistoryStore(database: self)
    }

    var statisticsSnapshotStore: GRDBStatisticsSnapshotStore {
        GRDBStatisticsSnapshotStore(database: self)
    }

    static func makeDatabase(atPath path: String) throws -> AppDatabase {
        var configuration = Configuration()
        configuration.foreignKeysEnabled = true

        let queue = try DatabaseQueue(path: path, configuration: configuration)
        try migrator.migrate(queue)

        return AppDatabase(writer: queue)
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("001_create_master_data_tables") { db in
            try db.create(table: "muscles") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("name", .text).notNull().unique(onConflict: .abort)
            }

            try db.create(table: "equipment") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("name", .text).notNull().unique(onConflict: .abort)
            }

            try db.create(table: "exercises") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("name", .text).notNull().unique(onConflict: .abort)
                table.column("primaryMuscleId", .integer).notNull()
                    .references("muscles", onDelete: .restrict)
                table.column("equipmentId", .integer).notNull()
                    .references("equipment", onDelete: .restrict)
                table.column("iconFileName", .text)
                table.column("createdAt", .datetime).notNull()
                table.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "exercise_secondary_muscles") { table in
                table.column("exerciseId", .integer).notNull()
                    .references("exercises", onDelete: .cascade)
                table.column("muscleId", .integer).notNull()
                    .references("muscles", onDelete: .restrict)
                table.column("position", .integer).notNull()
                table.primaryKey(["exerciseId", "muscleId"])
            }

            try db.create(index: "idx_exercise_secondary_muscles_exercise_position", on: "exercise_secondary_muscles", columns: ["exerciseId", "position"])
        }

        migrator.registerMigration("002_create_routine_tables") { db in
            try db.create(table: "routine_groups") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("name", .text).notNull().unique(onConflict: .abort)
                table.column("position", .integer).notNull()
                table.column("createdAt", .datetime).notNull()
                table.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "routines") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("routineGroupId", .integer).notNull()
                    .references("routine_groups", onDelete: .restrict)
                table.column("name", .text).notNull()
                table.column("position", .integer).notNull()
                table.column("createdAt", .datetime).notNull()
                table.column("updatedAt", .datetime).notNull()
            }

            try db.create(index: "idx_routines_group_position", on: "routines", columns: ["routineGroupId", "position"])

            try db.create(table: "routine_exercises") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("routineId", .integer).notNull()
                    .references("routines", onDelete: .cascade)
                table.column("exerciseId", .integer).notNull()
                    .references("exercises", onDelete: .restrict)
                table.column("position", .integer).notNull()
                table.column("restTimerSeconds", .integer)
                table.column("note", .text)
            }

            try db.create(index: "idx_routine_exercises_routine_position", on: "routine_exercises", columns: ["routineId", "position"])

            try db.create(table: "routine_exercise_sets") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("routineExerciseId", .integer).notNull()
                    .references("routine_exercises", onDelete: .cascade)
                table.column("position", .integer).notNull()
            }

            try db.create(index: "idx_routine_exercise_sets_exercise_position", on: "routine_exercise_sets", columns: ["routineExerciseId", "position"])
        }

        migrator.registerMigration("003_create_active_draft_tables") { db in
            try db.create(table: "active_workout_sessions") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("routineId", .integer)
                    .references("routines", onDelete: .setNull)
                table.column("routineNameSnapshot", .text)
                table.column("sessionName", .text)
                table.column("startedAt", .datetime).notNull()
            }

            try db.create(table: "active_workout_exercises") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("activeWorkoutSessionId", .integer).notNull()
                    .references("active_workout_sessions", onDelete: .cascade)
                table.column("exerciseId", .integer).notNull()
                    .references("exercises", onDelete: .restrict)
                table.column("routineExerciseId", .integer)
                    .references("routine_exercises", onDelete: .setNull)
                table.column("position", .integer).notNull()
                table.column("restTimerSeconds", .integer)
                table.column("note", .text)
            }

            try db.create(index: "idx_active_workout_exercises_session_position", on: "active_workout_exercises", columns: ["activeWorkoutSessionId", "position"])

            try db.create(table: "active_workout_sets") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("activeWorkoutExerciseId", .integer).notNull()
                    .references("active_workout_exercises", onDelete: .cascade)
                table.column("position", .integer).notNull()
                table.column("weightKg", .double)
                table.column("repetitions", .integer)
                table.column("isCompleted", .boolean).notNull().defaults(to: false)
                table.column("completedAt", .datetime)
            }

            try db.create(index: "idx_active_workout_sets_exercise_position", on: "active_workout_sets", columns: ["activeWorkoutExerciseId", "position"])
        }

        migrator.registerMigration("004_create_completed_history_tables") { db in
            try db.create(table: "completed_workout_sessions") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("routineId", .integer)
                    .references("routines", onDelete: .setNull)
                table.column("routineNameSnapshot", .text)
                table.column("sessionName", .text)
                table.column("startedAt", .datetime).notNull()
                table.column("finishedAt", .datetime).notNull()
                table.column("durationSeconds", .integer).notNull()
            }

            try db.create(table: "completed_workout_exercises") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("completedWorkoutSessionId", .integer).notNull()
                    .references("completed_workout_sessions", onDelete: .cascade)
                table.column("exerciseId", .integer).notNull()
                    .references("exercises", onDelete: .restrict)
                table.column("exerciseNameSnapshot", .text).notNull()
                table.column("position", .integer).notNull()
                table.column("routineExerciseId", .integer)
                    .references("routine_exercises", onDelete: .setNull)
            }

            try db.create(index: "idx_completed_workout_exercises_session_position", on: "completed_workout_exercises", columns: ["completedWorkoutSessionId", "position"])

            try db.create(table: "completed_workout_sets") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("completedWorkoutExerciseId", .integer).notNull()
                    .references("completed_workout_exercises", onDelete: .cascade)
                table.column("position", .integer).notNull()
                table.column("weightKg", .double).notNull()
                table.column("repetitions", .integer).notNull()
                table.column("completedAt", .datetime).notNull()
            }

            try db.create(index: "idx_completed_workout_sets_exercise_position", on: "completed_workout_sets", columns: ["completedWorkoutExerciseId", "position"])
        }

        migrator.registerMigration("005_create_statistic_snapshot_tables") { db in
            try db.create(table: "previous_set_snapshots") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("exerciseId", .integer).notNull()
                    .references("exercises", onDelete: .cascade)
                table.column("routineId", .integer)
                    .references("routines", onDelete: .cascade)
                table.column("setPosition", .integer).notNull()
                table.column("completedWorkoutSessionId", .integer).notNull()
                    .references("completed_workout_sessions", onDelete: .cascade)
                table.column("completedWorkoutSetId", .integer).notNull()
                    .references("completed_workout_sets", onDelete: .cascade)
                table.column("weightKg", .double).notNull()
                table.column("repetitions", .integer).notNull()
                table.column("completedAt", .datetime).notNull()
                table.uniqueKey(["exerciseId", "routineId", "setPosition"])
            }

            try db.create(index: "idx_previous_set_snapshots_lookup", on: "previous_set_snapshots", columns: ["exerciseId", "routineId", "setPosition"])

            try db.create(table: "exercise_best_set_snapshots") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("exerciseId", .integer).notNull()
                    .references("exercises", onDelete: .cascade)
                table.column("metric", .text).notNull()
                table.column("routineSourceKind", .text).notNull()
                table.column("routineSourceKey", .text).notNull()
                table.column("routineId", .integer)
                    .references("routines", onDelete: .cascade)
                table.column("completedWorkoutSessionId", .integer).notNull()
                    .references("completed_workout_sessions", onDelete: .cascade)
                table.column("completedWorkoutSetId", .integer).notNull()
                    .references("completed_workout_sets", onDelete: .cascade)
                table.column("weightKg", .double).notNull()
                table.column("repetitions", .integer).notNull()
                table.column("volumeKg", .double).notNull()
                table.column("completedAt", .datetime).notNull()
                table.uniqueKey(["exerciseId", "metric", "routineSourceKey"])
            }

            try db.create(index: "idx_exercise_best_set_snapshots_lookup", on: "exercise_best_set_snapshots", columns: ["exerciseId", "metric", "routineSourceKey"])
        }

        migrator.registerMigration("006_seed_master_data") { db in
            for muscle in SeedData.muscles {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO muscles (name) VALUES (?)",
                    arguments: [muscle]
                )
            }

            for equipment in SeedData.equipment {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO equipment (name) VALUES (?)",
                    arguments: [equipment]
                )
            }
        }

        migrator.registerMigration("007_create_exercise_media_table") { db in
            try db.create(table: "exercise_media") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("exerciseId", .integer).notNull()
                    .references("exercises", onDelete: .cascade)
                table.column("fileName", .text).notNull()
                table.column("relativePath", .text).notNull()
                table.column("kind", .text).notNull()
                table.column("position", .integer).notNull()
            }

            try db.create(index: "idx_exercise_media_exercise_position", on: "exercise_media", columns: ["exerciseId", "position"])
        }

        return migrator
    }
}

private enum SeedData {
    static let muscles = [
        "Lats",
        "Traps",
        "Rhomboids",
        "Front Delt",
        "Side Delt",
        "Rear Delt",
        "Chest",
        "Biceps",
        "Forearms",
    ]

    static let equipment = [
        "Bodyweight",
        "Dumbbell",
        "Cable",
        "Smith Machine",
        "Machine",
        "Barbell",
    ]
}
