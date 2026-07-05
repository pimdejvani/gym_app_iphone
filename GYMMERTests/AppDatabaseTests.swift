import Foundation
import GRDB
import XCTest
@testable import GYMMER

final class AppDatabaseTests: XCTestCase {
    func testMigrationsRunOnEmptyDatabaseAndSeedMasterData() throws {
        let database = try AppDatabase.makeInMemory()

        let muscles = try database.masterDataStore.fetchMuscles().map(\.name)
        let equipment = try database.masterDataStore.fetchEquipment().map(\.name)

        XCTAssertEqual(
            muscles,
            [
                "Biceps",
                "Chest",
                "Forearms",
                "Front Delt",
                "Lats",
                "Rear Delt",
                "Rhomboids",
                "Side Delt",
                "Traps",
            ]
        )
        XCTAssertEqual(
            equipment,
            [
                "Barbell",
                "Bodyweight",
                "Cable",
                "Dumbbell",
                "Machine",
                "Smith Machine",
            ]
        )
    }

    func testMigrationsAndSeedsAreIdempotentWhenDatabaseReopens() throws {
        let databaseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("sqlite")

        _ = try AppDatabase.makeForTesting(at: databaseURL)
        let reopenedDatabase = try AppDatabase.makeForTesting(at: databaseURL)

        XCTAssertEqual(try reopenedDatabase.masterDataStore.fetchMuscles().count, 9)
        XCTAssertEqual(try reopenedDatabase.masterDataStore.fetchEquipment().count, 6)
    }

    func testRoutineStoreCreatesAndFetchesRoutineGroupsInUserOrder() throws {
        let database = try AppDatabase.makeInMemory()

        _ = try database.routineStore.createRoutineGroup(name: "Push")
        _ = try database.routineStore.createRoutineGroup(name: "Pull")

        let groups = try database.routineStore.fetchRoutineGroups()

        XCTAssertEqual(groups.map(\.name), ["Push", "Pull"])
        XCTAssertEqual(groups.map(\.position), [0, 1])
    }

    func testEmptyStoresExposeFoundationState() throws {
        let database = try AppDatabase.makeInMemory()

        XCTAssertFalse(try database.activeWorkoutStore.hasActiveWorkoutSession())
        XCTAssertEqual(try database.workoutHistoryStore.workoutSessionCount(), 0)
        XCTAssertEqual(
            try database.statisticsSnapshotStore.snapshotCounts(),
            StatisticSnapshotCounts(previousSetCount: 0, bestSetCount: 0)
        )
    }

    func testPreviousUsesExerciseRoutineAndSetPosition() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)
        let firstDate = Date(timeIntervalSince1970: 100)
        let secondDate = Date(timeIntervalSince1970: 200)

        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pushRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: firstDate,
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 20, repetitions: 10, completedAt: firstDate),
                    CompletedWorkoutSetDraft(position: 1, weightKg: 22.5, repetitions: 8, completedAt: firstDate.addingTimeInterval(10)),
                ]
            )
        )
        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pushRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: secondDate,
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 25, repetitions: 6, completedAt: secondDate),
                ]
            )
        )

        let firstSetPrevious = try database.statisticsSnapshotStore.fetchPrevious(
            exerciseId: fixture.exerciseId,
            routineId: fixture.pushRoutineId,
            setPosition: 0
        )
        let secondSetPrevious = try database.statisticsSnapshotStore.fetchPrevious(
            exerciseId: fixture.exerciseId,
            routineId: fixture.pushRoutineId,
            setPosition: 1
        )

        XCTAssertEqual(firstSetPrevious?.weightKg, 25.0)
        XCTAssertEqual(firstSetPrevious?.repetitions, 6)
        XCTAssertEqual(secondSetPrevious?.weightKg, 22.5)
        XCTAssertEqual(secondSetPrevious?.repetitions, 8)
    }

    func testPreviousIgnoresOtherRoutinesAndNoRoutine() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)

        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pullRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 100),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 40, repetitions: 5, completedAt: Date(timeIntervalSince1970: 100)),
                ]
            )
        )
        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: nil,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 200),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 50, repetitions: 5, completedAt: Date(timeIntervalSince1970: 200)),
                ]
            )
        )

        XCTAssertNil(
            try database.statisticsSnapshotStore.fetchPrevious(
                exerciseId: fixture.exerciseId,
                routineId: fixture.pushRoutineId,
                setPosition: 0
            )
        )
        XCTAssertNil(
            try database.statisticsSnapshotStore.fetchPrevious(
                exerciseId: fixture.exerciseId,
                routineId: nil,
                setPosition: 0
            )
        )
    }

    func testSetAutofillUsesPreviousThenCurrentSessionCompletedSet() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)

        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pushRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 100),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 20, repetitions: 10, completedAt: Date(timeIntervalSince1970: 100)),
                ]
            )
        )

        let previousAutofill = try database.statisticsSnapshotStore.resolveSetAutofill(
            exerciseId: fixture.exerciseId,
            routineId: fixture.pushRoutineId,
            setPosition: 0,
            currentSessionCompletedSets: [
                CurrentSessionCompletedSetForAutofill(
                    exerciseId: fixture.exerciseId,
                    weightKg: 17.5,
                    repetitions: 12,
                    completedAt: Date(timeIntervalSince1970: 300)
                ),
            ]
        )
        let fallbackAutofill = try database.statisticsSnapshotStore.resolveSetAutofill(
            exerciseId: fixture.exerciseId,
            routineId: fixture.pushRoutineId,
            setPosition: 1,
            currentSessionCompletedSets: [
                CurrentSessionCompletedSetForAutofill(
                    exerciseId: fixture.exerciseId,
                    weightKg: 17.5,
                    repetitions: 12,
                    completedAt: Date(timeIntervalSince1970: 300)
                ),
                CurrentSessionCompletedSetForAutofill(
                    exerciseId: fixture.exerciseId,
                    weightKg: 22.5,
                    repetitions: 8,
                    completedAt: Date(timeIntervalSince1970: 400)
                ),
            ]
        )

        XCTAssertEqual(previousAutofill, SetAutofillValue(weightKg: 20.0, repetitions: 10))
        XCTAssertEqual(fallbackAutofill, SetAutofillValue(weightKg: 22.5, repetitions: 8))
    }

    func testMaxVolumeTieBreakers() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)

        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pushRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 100),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 10, repetitions: 10, completedAt: Date(timeIntervalSince1970: 100)),
                    CompletedWorkoutSetDraft(position: 1, weightKg: 20, repetitions: 5, completedAt: Date(timeIntervalSince1970: 110)),
                    CompletedWorkoutSetDraft(position: 2, weightKg: 25, repetitions: 4, completedAt: Date(timeIntervalSince1970: 120)),
                ]
            )
        )

        let maxVolume = try database.statisticsSnapshotStore.fetchBest(
            exerciseId: fixture.exerciseId,
            metric: .maxVolume,
            source: .routine(fixture.pushRoutineId)
        )

        XCTAssertEqual(maxVolume?.volumeKg, 100.0)
        XCTAssertEqual(maxVolume?.weightKg, 25.0)
        XCTAssertEqual(maxVolume?.repetitions, 4)
    }

    func testMaxWeightTieBreakers() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)

        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pushRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 100),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 30, repetitions: 5, completedAt: Date(timeIntervalSince1970: 100)),
                    CompletedWorkoutSetDraft(position: 1, weightKg: 30, repetitions: 8, completedAt: Date(timeIntervalSince1970: 110)),
                    CompletedWorkoutSetDraft(position: 2, weightKg: 25, repetitions: 12, completedAt: Date(timeIntervalSince1970: 120)),
                ]
            )
        )

        let maxWeight = try database.statisticsSnapshotStore.fetchBest(
            exerciseId: fixture.exerciseId,
            metric: .maxWeight,
            source: .routine(fixture.pushRoutineId)
        )

        XCTAssertEqual(maxWeight?.weightKg, 30.0)
        XCTAssertEqual(maxWeight?.repetitions, 8)
    }

    func testAllRoutinesAndNoRoutineFilters() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)

        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pushRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 100),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 20, repetitions: 5, completedAt: Date(timeIntervalSince1970: 100)),
                ]
            )
        )
        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: nil,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 200),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 15, repetitions: 10, completedAt: Date(timeIntervalSince1970: 200)),
                ]
            )
        )

        let allRoutines = try database.statisticsSnapshotStore.fetchBest(
            exerciseId: fixture.exerciseId,
            metric: .maxVolume,
            source: .allRoutines
        )
        let noRoutine = try database.statisticsSnapshotStore.fetchBest(
            exerciseId: fixture.exerciseId,
            metric: .maxVolume,
            source: .noRoutine
        )

        XCTAssertEqual(allRoutines?.weightKg, 15.0)
        XCTAssertEqual(allRoutines?.repetitions, 10)
        XCTAssertEqual(noRoutine?.weightKg, 15.0)
        XCTAssertEqual(noRoutine?.repetitions, 10)
    }

    func testRebuildSnapshotsFromHistory() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)

        try database.workoutHistoryStore.saveCompletedWorkout(
            makeWorkout(
                routineId: fixture.pushRoutineId,
                exerciseId: fixture.exerciseId,
                startedAt: Date(timeIntervalSince1970: 100),
                sets: [
                    CompletedWorkoutSetDraft(position: 0, weightKg: 20, repetitions: 5, completedAt: Date(timeIntervalSince1970: 100)),
                ]
            )
        )
        try database.write { db in
            try PreviousSetSnapshotRecord.deleteAll(db)
            try ExerciseBestSetSnapshotRecord.deleteAll(db)
        }

        try database.statisticsSnapshotStore.rebuildSnapshotsFromHistory()

        XCTAssertEqual(
            try database.statisticsSnapshotStore.snapshotCounts(),
            StatisticSnapshotCounts(previousSetCount: 1, bestSetCount: 4)
        )
    }

    func testSaveHistoryAndSnapshotUpdateRollBackTogether() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeWorkoutFixture(in: database)

        XCTAssertThrowsError(
            try database.workoutHistoryStore.saveCompletedWorkout(
                makeWorkout(
                    routineId: fixture.pushRoutineId,
                    exerciseId: fixture.exerciseId,
                    startedAt: Date(timeIntervalSince1970: 100),
                    sets: [
                        CompletedWorkoutSetDraft(position: 0, weightKg: 20, repetitions: 0, completedAt: Date(timeIntervalSince1970: 100)),
                    ]
                )
            )
        )

        XCTAssertEqual(try database.workoutHistoryStore.workoutSessionCount(), 0)
        XCTAssertEqual(
            try database.statisticsSnapshotStore.snapshotCounts(),
            StatisticSnapshotCounts(previousSetCount: 0, bestSetCount: 0)
        )
    }

    func testStartRoutineWorkoutCreatesActiveDraftFromRoutine() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeRoutineFixture(database: database)
        let startedAt = testStartDate()

        let session = try database.activeWorkoutStore.startRoutineWorkout(
            routineId: fixture.routineId,
            startedAt: startedAt
        )

        XCTAssertEqual(session.routineId, fixture.routineId)
        XCTAssertEqual(session.routineNameSnapshot, "Push A")
        XCTAssertEqual(session.sessionName, "Push A 5 Jul 2 PM")
        XCTAssertEqual(session.exercises.count, 1)
        XCTAssertEqual(session.exercises[0].exerciseId, fixture.exerciseId)
        XCTAssertEqual(session.exercises[0].restTimerSeconds, 90)
        XCTAssertEqual(session.exercises[0].sets.map(\.position), [0, 1])
    }

    func testStartNoRoutineWorkoutCreatesNoRoutineDraft() throws {
        let database = try AppDatabase.makeInMemory()
        let startedAt = testStartDate()

        let session = try database.activeWorkoutStore.startNoRoutineWorkout(startedAt: startedAt)

        XCTAssertNil(session.routineId)
        XCTAssertNil(session.routineNameSnapshot)
        XCTAssertEqual(session.sessionName, "No Routine 5 Jul 2 PM")
        XCTAssertTrue(session.exercises.isEmpty)
    }

    func testOnlyOneActiveWorkoutCanExist() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeRoutineFixture(database: database)
        let startedAt = testStartDate()
        let later = testFinishedDate()

        let first = try database.activeWorkoutStore.startNoRoutineWorkout(startedAt: startedAt)
        let second = try database.activeWorkoutStore.startRoutineWorkout(routineId: fixture.routineId, startedAt: later)

        XCTAssertEqual(second.id, first.id)
        XCTAssertNil(second.routineId)
        XCTAssertEqual(second.startedAt, startedAt)
    }

    func testActiveWorkoutResumesAfterDatabaseReopens() throws {
        let databaseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("sqlite")
        let startedAt = testStartDate()

        do {
            let database = try AppDatabase.makeForTesting(at: databaseURL)
            _ = try database.activeWorkoutStore.startNoRoutineWorkout(startedAt: startedAt)
        }

        let reopenedDatabase = try AppDatabase.makeForTesting(at: databaseURL)
        let resumedSession = try reopenedDatabase.activeWorkoutStore.fetchActiveWorkoutSession()

        XCTAssertEqual(resumedSession?.startedAt, startedAt)
        XCTAssertEqual(resumedSession?.sessionName, "No Routine 5 Jul 2 PM")
    }

    func testCompletedSetValidationRequiresWeightAndPositiveReps() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeRoutineFixture(database: database)
        let session = try database.activeWorkoutStore.startRoutineWorkout(
            routineId: fixture.routineId,
            startedAt: testStartDate()
        )
        let setId = try XCTUnwrap(session.exercises.first?.sets.first?.id)

        XCTAssertThrowsError(
            try database.activeWorkoutStore.completeSet(
                id: setId,
                weightKg: nil,
                repetitions: 10,
                completedAt: Date()
            )
        ) { error in
            XCTAssertEqual(error as? ActiveWorkoutValidationError, .missingWeight)
        }

        XCTAssertThrowsError(
            try database.activeWorkoutStore.completeSet(
                id: setId,
                weightKg: 0,
                repetitions: 0,
                completedAt: Date()
            )
        ) { error in
            XCTAssertEqual(error as? ActiveWorkoutValidationError, .repetitionsMustBePositive)
        }
    }

    func testFinishWithNoCompletedSetsSavesNothingAndClearsDraft() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeRoutineFixture(database: database)

        _ = try database.activeWorkoutStore.startRoutineWorkout(
            routineId: fixture.routineId,
            startedAt: testStartDate()
        )
        let completedSessionId = try database.activeWorkoutStore.finishActiveWorkout(
            finishedAt: testFinishedDate()
        )

        XCTAssertNil(completedSessionId)
        XCTAssertFalse(try database.activeWorkoutStore.hasActiveWorkoutSession())
        XCTAssertEqual(try database.workoutHistoryStore.workoutSessionCount(), 0)
    }

    func testFinishWithCompletedSetsSavesOnlyCompletedSetsAndClearsDraft() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeRoutineFixture(database: database)
        let startedAt = testStartDate()
        let completedAt = testCompletedDate()
        let finishedAt = testFinishedDate()
        let session = try database.activeWorkoutStore.startRoutineWorkout(
            routineId: fixture.routineId,
            startedAt: startedAt
        )
        let firstSetId = try XCTUnwrap(session.exercises.first?.sets.first?.id)

        try database.activeWorkoutStore.completeSet(
            id: firstSetId,
            weightKg: 22.5,
            repetitions: 10,
            completedAt: completedAt
        )
        let completedSessionId = try XCTUnwrap(
            try database.activeWorkoutStore.finishActiveWorkout(finishedAt: finishedAt)
        )

        let counts = try database.read { db in
            (
                try CompletedWorkoutSessionRecord.fetchCount(db),
                try CompletedWorkoutExerciseRecord.fetchCount(db),
                try CompletedWorkoutSetRecord.fetchCount(db)
            )
        }
        let completedSet = try database.read { db in
            try CompletedWorkoutSetRecord.fetchAll(db).first
        }

        XCTAssertGreaterThan(completedSessionId, 0)
        XCTAssertEqual(counts.0, 1)
        XCTAssertEqual(counts.1, 1)
        XCTAssertEqual(counts.2, 1)
        XCTAssertEqual(completedSet?.position, 0)
        XCTAssertEqual(completedSet?.weightKg, 22.5)
        XCTAssertEqual(completedSet?.repetitions, 10)
        XCTAssertEqual(
            try database.statisticsSnapshotStore.snapshotCounts(),
            StatisticSnapshotCounts(previousSetCount: 1, bestSetCount: 4)
        )
        XCTAssertFalse(try database.activeWorkoutStore.hasActiveWorkoutSession())
    }

    func testDiscardClearsActiveDraftWithoutSavingHistory() throws {
        let database = try AppDatabase.makeInMemory()
        _ = try database.activeWorkoutStore.startNoRoutineWorkout(
            startedAt: testStartDate()
        )

        try database.activeWorkoutStore.discardActiveWorkout()

        XCTAssertFalse(try database.activeWorkoutStore.hasActiveWorkoutSession())
        XCTAssertEqual(try database.workoutHistoryStore.workoutSessionCount(), 0)
    }

    func testDeleteSetAndExerciseRemoveDraftDataBeforeFinish() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeRoutineFixture(database: database)
        let session = try database.activeWorkoutStore.startRoutineWorkout(
            routineId: fixture.routineId,
            startedAt: testStartDate()
        )
        let exercise = try XCTUnwrap(session.exercises.first)
        let firstSetId = try XCTUnwrap(exercise.sets.first?.id)

        try database.activeWorkoutStore.deleteSet(id: firstSetId)
        let afterSetDelete = try XCTUnwrap(try database.activeWorkoutStore.fetchActiveWorkoutSession())
        XCTAssertEqual(afterSetDelete.exercises[0].sets.map(\.position), [0])

        try database.activeWorkoutStore.deleteExercise(id: exercise.id)
        _ = try database.activeWorkoutStore.finishActiveWorkout(
            finishedAt: testFinishedDate()
        )

        XCTAssertEqual(try database.workoutHistoryStore.workoutSessionCount(), 0)
    }

    func testReplaceExerciseKeepsSetCountUntilExerciseHasCompletedSets() throws {
        let database = try AppDatabase.makeInMemory()
        let fixture = try makeRoutineFixture(database: database)
        let replacementId = try createExercise(database: database, name: "Cable Fly")
        let session = try database.activeWorkoutStore.startRoutineWorkout(
            routineId: fixture.routineId,
            startedAt: testStartDate()
        )
        let exercise = try XCTUnwrap(session.exercises.first)

        let replaceResult = try database.activeWorkoutStore.replaceExercise(id: exercise.id, with: replacementId)
        guard case .replacedExistingExercise(let replacedExercise) = replaceResult else {
            return XCTFail("Expected replacement before any set was completed")
        }
        XCTAssertEqual(replacedExercise.exerciseId, replacementId)
        XCTAssertEqual(replacedExercise.sets.count, 2)

        let setId = try XCTUnwrap(replacedExercise.sets.first?.id)
        try database.activeWorkoutStore.completeSet(
            id: setId,
            weightKg: 12,
            repetitions: 15,
            completedAt: testCompletedDate()
        )

        let addedId = try createExercise(database: database, name: "Machine Press")
        let addResult = try database.activeWorkoutStore.replaceExercise(id: replacedExercise.id, with: addedId)
        guard case .addedNewExercise(let addedExercise) = addResult else {
            return XCTFail("Expected add behavior after a set was completed")
        }
        XCTAssertEqual(addedExercise.exerciseId, addedId)
        XCTAssertEqual(addedExercise.sets.count, 1)

        let active = try XCTUnwrap(try database.activeWorkoutStore.fetchActiveWorkoutSession())
        XCTAssertEqual(active.exercises.count, 2)
    }

    func testExerciseLibraryPersistsExercisesAndMediaMetadataInSQLite() throws {
        let database = try AppDatabase.makeInMemory()
        let store = GRDBExerciseLibraryStore(database: database)
        let domain = ExerciseLibraryDomain(store: store, assetStorage: ExerciseMediaFileStorage.preview)
        let snapshot = try domain.snapshot()
        let chest = try XCTUnwrap(snapshot.muscles.first(where: { $0.name == "Chest" }))
        let dumbbell = try XCTUnwrap(snapshot.equipment.first(where: { $0.name == "Dumbbell" }))
        let draft = ExerciseEditorDraft(
            id: UUID(),
            name: "SQLite Press",
            primaryMuscleID: chest.id,
            secondaryMuscleIDs: [],
            equipmentID: dumbbell.id,
            icon: nil,
            media: [
                LibraryExerciseAsset(
                    id: UUID(),
                    fileName: "press.mov",
                    relativePath: "Exercises/press.mov",
                    kind: .mediaVideo
                ),
            ]
        )

        _ = try domain.saveExercise(draft)
        let reloaded = try domain.snapshot()
        let exercise = try XCTUnwrap(reloaded.exercises.first(where: { $0.name == "SQLite Press" }))

        XCTAssertEqual(exercise.media.map(\.relativePath), ["Exercises/press.mov"])
    }

    func testRoutineBuilderStoreSavesRoutineThatCanStartActiveWorkout() throws {
        let database = try AppDatabase.makeInMemory()
        let exerciseId = try createExercise(database: database, name: "Routine Builder Press")
        let routineStore = GRDBRoutineBuilderStore(database: database)
        var draft = try routineStore.makeNewRoutineDraft()
        draft.routineName = "Push SQLite"
        draft.exercises = [
            RoutineBuilderExerciseDraft(
                id: UUID(),
                databaseID: nil,
                exerciseDatabaseID: exerciseId,
                name: "Routine Builder Press",
                detail: "Chest • Dumbbell",
                restTimerSeconds: 90,
                note: "Controlled",
                sets: [
                    RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 1"),
                    RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 2"),
                ]
            ),
        ]

        try routineStore.saveRoutine(draft)
        let overview = try GRDBWorkoutOverviewStore(database: database).fetchOverview()
        let routine = try XCTUnwrap(overview.routineGroups.flatMap(\.routines).first(where: { $0.name == "Push SQLite" }))
        let active = try GRDBActiveWorkoutSessionStore(database: database).makeWorkoutDraft(from: routine)

        XCTAssertEqual(active.sourceLabel, "Push SQLite")
        XCTAssertEqual(active.exercises.first?.sets.count, 2)
        XCTAssertEqual(active.exercises.first?.restTimerSeconds, 90)
    }

    private func makeRoutineFixture(database: AppDatabase) throws -> RoutineFixture {
        let exerciseId = try createExercise(database: database, name: "Incline Dumbbell Press")
        let now = Date(timeIntervalSince1970: 1_783_253_000)

        return try database.write { db in
            var group = RoutineGroupRecord(
                id: nil,
                name: "Push",
                position: 0,
                createdAt: now,
                updatedAt: now
            )
            try group.insert(db)

            var routine = RoutineRecord(
                id: nil,
                routineGroupId: try XCTUnwrap(group.id),
                name: "Push A",
                position: 0,
                createdAt: now,
                updatedAt: now
            )
            try routine.insert(db)

            var routineExercise = RoutineExerciseRecord(
                id: nil,
                routineId: try XCTUnwrap(routine.id),
                exerciseId: exerciseId,
                position: 0,
                restTimerSeconds: 90,
                note: "Controlled tempo"
            )
            try routineExercise.insert(db)

            for position in 0..<2 {
                var set = RoutineExerciseSetRecord(
                    id: nil,
                    routineExerciseId: try XCTUnwrap(routineExercise.id),
                    position: position
                )
                try set.insert(db)
            }

            return RoutineFixture(
                routineId: try XCTUnwrap(routine.id),
                exerciseId: exerciseId,
                routineExerciseId: try XCTUnwrap(routineExercise.id)
            )
        }
    }

    private func createExercise(database: AppDatabase, name: String) throws -> Int64 {
        try database.write { db in
            let chestId = try XCTUnwrap(Int64.fetchOne(db, sql: "SELECT id FROM muscles WHERE name = ?", arguments: ["Chest"]))
            let dumbbellId = try XCTUnwrap(Int64.fetchOne(db, sql: "SELECT id FROM equipment WHERE name = ?", arguments: ["Dumbbell"]))
            let now = Date(timeIntervalSince1970: 1_783_253_000)
            var exercise = ExerciseRecord(
                id: nil,
                name: name,
                primaryMuscleId: chestId,
                equipmentId: dumbbellId,
                iconFileName: nil,
                createdAt: now,
                updatedAt: now
            )
            try exercise.insert(db)
            return try XCTUnwrap(exercise.id)
        }
    }

    private func testStartDate() -> Date {
        DateComponents(
            calendar: Calendar(identifier: .gregorian),
            timeZone: .current,
            year: 2026,
            month: 7,
            day: 5,
            hour: 14
        ).date!
    }

    private func testCompletedDate() -> Date {
        DateComponents(
            calendar: Calendar(identifier: .gregorian),
            timeZone: .current,
            year: 2026,
            month: 7,
            day: 5,
            hour: 14,
            minute: 10
        ).date!
    }

    private func testFinishedDate() -> Date {
        DateComponents(
            calendar: Calendar(identifier: .gregorian),
            timeZone: .current,
            year: 2026,
            month: 7,
            day: 5,
            hour: 15
        ).date!
    }
}

private struct RoutineFixture {
    let routineId: Int64
    let exerciseId: Int64
    let routineExerciseId: Int64
}

private struct WorkoutDatabaseFixture {
    let exerciseId: Int64
    let pushRoutineId: Int64
    let pullRoutineId: Int64
}

private func makeWorkoutFixture(in database: AppDatabase) throws -> WorkoutDatabaseFixture {
    try database.write { db in
        let now = Date(timeIntervalSince1970: 1)
        let muscleId = try Int64.fetchOne(db, sql: "SELECT id FROM muscles WHERE name = 'Chest'")!
        let equipmentId = try Int64.fetchOne(db, sql: "SELECT id FROM equipment WHERE name = 'Dumbbell'")!

        var exercise = ExerciseRecord(
            id: nil,
            name: "Incline Dumbbell Press \(UUID().uuidString)",
            primaryMuscleId: muscleId,
            equipmentId: equipmentId,
            iconFileName: nil,
            createdAt: now,
            updatedAt: now
        )
        try exercise.insert(db)

        var group = RoutineGroupRecord(
            id: nil,
            name: "Snapshot Tests \(UUID().uuidString)",
            position: 0,
            createdAt: now,
            updatedAt: now
        )
        try group.insert(db)

        var pushRoutine = RoutineRecord(
            id: nil,
            routineGroupId: group.id!,
            name: "Push",
            position: 0,
            createdAt: now,
            updatedAt: now
        )
        try pushRoutine.insert(db)

        var pullRoutine = RoutineRecord(
            id: nil,
            routineGroupId: group.id!,
            name: "Pull",
            position: 1,
            createdAt: now,
            updatedAt: now
        )
        try pullRoutine.insert(db)

        return WorkoutDatabaseFixture(
            exerciseId: exercise.id!,
            pushRoutineId: pushRoutine.id!,
            pullRoutineId: pullRoutine.id!
        )
    }
}

private func makeWorkout(
    routineId: Int64?,
    exerciseId: Int64,
    startedAt: Date,
    sets: [CompletedWorkoutSetDraft]
) -> CompletedWorkoutHistoryDraft {
    CompletedWorkoutHistoryDraft(
        routineId: routineId,
        routineNameSnapshot: routineId == nil ? nil : "Routine",
        sessionName: nil,
        startedAt: startedAt,
        finishedAt: startedAt.addingTimeInterval(3600),
        durationSeconds: 3600,
        exercises: [
            CompletedWorkoutExerciseDraft(
                exerciseId: exerciseId,
                exerciseNameSnapshot: "Incline Dumbbell Press",
                position: 0,
                routineExerciseId: nil,
                sets: sets
            ),
        ]
    )
}
