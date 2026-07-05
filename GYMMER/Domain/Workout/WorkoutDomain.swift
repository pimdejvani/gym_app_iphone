import Foundation
import GRDB
#if canImport(UIKit)
import UIKit
#endif
#if canImport(UserNotifications)
import UserNotifications
#endif

struct WorkoutDomain {
    let database: AppDatabase
    let workoutOverviewStore: any WorkoutOverviewStore
    let routineBuilderStore: any RoutineBuilderStore
    let activeWorkoutSessionStore: any ActiveWorkoutSessionStore
    let exerciseLibraryStore: any WorkoutExerciseLibraryStore

    init(
        database: AppDatabase,
        workoutOverviewStore: any WorkoutOverviewStore = MockWorkoutOverviewStore(),
        routineBuilderStore: any RoutineBuilderStore = MockRoutineBuilderStore(),
        activeWorkoutSessionStore: any ActiveWorkoutSessionStore = MockActiveWorkoutSessionStore(),
        exerciseLibraryStore: any WorkoutExerciseLibraryStore = MockExerciseLibraryStore()
    ) {
        self.database = database
        self.workoutOverviewStore = workoutOverviewStore
        self.routineBuilderStore = routineBuilderStore
        self.activeWorkoutSessionStore = activeWorkoutSessionStore
        self.exerciseLibraryStore = exerciseLibraryStore
    }

    static var preview: WorkoutDomain {
        WorkoutDomain(database: .preview)
    }
}

protocol WorkoutOverviewStore {
    func fetchOverview() throws -> WorkoutOverview
}

protocol RoutineBuilderStore {
    func makeNewRoutineDraft() throws -> RoutineBuilderDraft
    func makeRoutineDraft(from routine: RoutineSummary) throws -> RoutineBuilderDraft
    func saveRoutine(_ draft: RoutineBuilderDraft) throws
}

protocol ActiveWorkoutSessionStore {
    func makeEmptyWorkoutDraft() throws -> ActiveWorkoutSessionDraft
    func makeWorkoutDraft(from routine: RoutineSummary) throws -> ActiveWorkoutSessionDraft
    func addExercises(_ items: [ExerciseLibraryItem], to draft: ActiveWorkoutSessionDraft) throws -> ActiveWorkoutSessionDraft
    func replaceExercise(activeExerciseDatabaseID: Int64?, with item: ExerciseLibraryItem) throws -> ActiveWorkoutSessionDraft
    func addSet(activeSetOwnerDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft
    func completeSet(activeSetDatabaseID: Int64?, weightText: String, repetitionsText: String, completedAt: Date) throws -> ActiveWorkoutSessionDraft
    func deleteSet(activeSetDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft
    func deleteExercise(activeExerciseDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft
    func finishActiveWorkout(finishedAt: Date) throws
    func discardActiveWorkout() throws
}

protocol WorkoutExerciseLibraryStore {
    func makeLibrary(mode: ExerciseLibraryMode) throws -> ExerciseLibraryContent
}

struct WorkoutOverview {
    let routineGroups: [RoutineGroupSummary]
}

struct RoutineGroupSummary: Identifiable, Equatable {
    let id: UUID
    let databaseID: Int64?
    let name: String
    let routines: [RoutineSummary]
}

struct RoutineSummary: Identifiable, Equatable {
    let id: UUID
    let databaseID: Int64?
    let name: String
    let exerciseCount: Int
    let note: String
}

struct RoutineBuilderDraft: Identifiable, Equatable {
    let id: UUID
    var databaseID: Int64?
    var groupDatabaseID: Int64?
    var title: String
    var routineName: String
    var groupName: String
    var exercises: [RoutineBuilderExerciseDraft]
}

struct RoutineBuilderExerciseDraft: Identifiable, Equatable {
    let id: UUID
    var databaseID: Int64?
    var exerciseDatabaseID: Int64?
    var name: String
    var detail: String
    var restTimerSeconds: Int?
    var note: String
    var sets: [RoutineSetDraft]

    var restTimer: String {
        RestTimerValue(restTimerSeconds)?.displayText ?? "No timer"
    }
}

struct RoutineSetDraft: Identifiable, Equatable {
    let id: UUID
    var databaseID: Int64?
    var label: String
}

struct ActiveWorkoutSessionDraft: Identifiable, Equatable {
    let id: UUID
    var databaseID: Int64?
    var routineDatabaseID: Int64?
    var title: String
    var sessionName: String
    var sourceLabel: String
    var exercises: [WorkoutSessionExerciseDraft]
}

struct WorkoutSessionExerciseDraft: Identifiable, Equatable {
    let id: UUID
    var databaseID: Int64?
    var exerciseDatabaseID: Int64?
    var name: String
    var detail: String
    var previousSummary: String
    var maxVolumeSummary: String
    var maxWeightSummary: String
    var restTimerSeconds: Int?
    var sets: [WorkoutSessionSetDraft]
}

struct WorkoutSessionSetDraft: Identifiable, Equatable {
    let id: UUID
    var databaseID: Int64?
    var label: String
    var kg: String
    var reps: String
    var isCompleted: Bool
}

struct RestTimerValue: Equatable {
    static let incrementSeconds = 15

    let seconds: Int

    init?(_ seconds: Int?) {
        guard let seconds, seconds > 0, seconds.isMultiple(of: Self.incrementSeconds) else {
            return nil
        }

        self.seconds = seconds
    }

    var displayText: String {
        if seconds < 60 {
            return "\(seconds) sec"
        }

        let minutes = seconds / 60
        let remainingSeconds = seconds % 60
        if remainingSeconds == 0 {
            return "\(minutes) min"
        }

        return "\(minutes):\(String(format: "%02d", remainingSeconds))"
    }

    func increased() -> RestTimerValue {
        RestTimerValue(seconds + Self.incrementSeconds) ?? self
    }

    func decreased() -> RestTimerValue? {
        RestTimerValue(seconds - Self.incrementSeconds)
    }
}

struct RestTimerState: Equatable {
    let exerciseID: UUID
    let setID: UUID
    let durationSeconds: Int
    let startedAt: Date
    let endsAt: Date

    func remainingSeconds(at date: Date) -> Int {
        max(0, Int(ceil(endsAt.timeIntervalSince(date))))
    }

    func isFinished(at date: Date) -> Bool {
        remainingSeconds(at: date) == 0
    }
}

protocol RestTimerClock {
    var now: Date { get }
}

struct SystemRestTimerClock: RestTimerClock {
    var now: Date {
        Date()
    }
}

protocol RestTimerNotificationScheduling {
    func scheduleRestTimerNotification(endsAt: Date, durationSeconds: Int)
    func cancelRestTimerNotification()
}

protocol RestTimerHapticPerforming {
    func performRestTimerFinishedHaptic()
}

protocol RestTimerForegroundStateProviding {
    var isForeground: Bool { get }
}

struct SystemRestTimerForegroundStateProvider: RestTimerForegroundStateProviding {
    var isForeground: Bool {
        #if canImport(UIKit)
        UIApplication.shared.applicationState == .active
        #else
        true
        #endif
    }
}

struct NoopRestTimerNotificationScheduler: RestTimerNotificationScheduling {
    func scheduleRestTimerNotification(endsAt: Date, durationSeconds: Int) {}
    func cancelRestTimerNotification() {}
}

struct NoopRestTimerHapticPerformer: RestTimerHapticPerforming {
    func performRestTimerFinishedHaptic() {}
}

#if canImport(UserNotifications)
final class LocalRestTimerNotificationScheduler: RestTimerNotificationScheduling {
    private let center: UNUserNotificationCenter
    private let notificationID = "gymmer.rest-timer"

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func scheduleRestTimerNotification(endsAt: Date, durationSeconds: Int) {
        cancelRestTimerNotification()

        center.requestAuthorization(options: [.sound]) { [center, notificationID] _, _ in
            center.getNotificationSettings { settings in
                guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                    return
                }

                let content = UNMutableNotificationContent()
                content.sound = .default

                let interval = max(1, endsAt.timeIntervalSince(Date()))
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)
                center.add(request)
            }
        }
    }

    func cancelRestTimerNotification() {
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
    }
}
#endif

#if canImport(UserNotifications)
typealias DefaultRestTimerNotificationScheduler = LocalRestTimerNotificationScheduler
#else
typealias DefaultRestTimerNotificationScheduler = NoopRestTimerNotificationScheduler
#endif

#if canImport(UIKit)
struct ForegroundRestTimerHapticPerformer: RestTimerHapticPerforming {
    func performRestTimerFinishedHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}
#endif

#if canImport(UIKit)
typealias DefaultRestTimerHapticPerformer = ForegroundRestTimerHapticPerformer
#else
typealias DefaultRestTimerHapticPerformer = NoopRestTimerHapticPerformer
#endif

final class RestTimerService {
    private let clock: any RestTimerClock
    private let notificationScheduler: any RestTimerNotificationScheduling
    private let hapticPerformer: any RestTimerHapticPerforming
    private let foregroundStateProvider: any RestTimerForegroundStateProviding

    private(set) var state: RestTimerState?

    init(
        clock: any RestTimerClock = SystemRestTimerClock(),
        notificationScheduler: any RestTimerNotificationScheduling = DefaultRestTimerNotificationScheduler(),
        hapticPerformer: any RestTimerHapticPerforming = DefaultRestTimerHapticPerformer(),
        foregroundStateProvider: any RestTimerForegroundStateProviding = SystemRestTimerForegroundStateProvider()
    ) {
        self.clock = clock
        self.notificationScheduler = notificationScheduler
        self.hapticPerformer = hapticPerformer
        self.foregroundStateProvider = foregroundStateProvider
    }

    @discardableResult
    func checkedSet(exerciseID: UUID, setID: UUID, timerSeconds: Int?) -> RestTimerState? {
        guard let timer = RestTimerValue(timerSeconds) else {
            stopTimer()
            return nil
        }

        let startedAt = clock.now
        let newState = RestTimerState(
            exerciseID: exerciseID,
            setID: setID,
            durationSeconds: timer.seconds,
            startedAt: startedAt,
            endsAt: startedAt.addingTimeInterval(TimeInterval(timer.seconds))
        )
        state = newState
        notificationScheduler.cancelRestTimerNotification()
        notificationScheduler.scheduleRestTimerNotification(
            endsAt: newState.endsAt,
            durationSeconds: newState.durationSeconds
        )
        return newState
    }

    func stopTimer() {
        state = nil
        notificationScheduler.cancelRestTimerNotification()
    }

    func remainingSeconds() -> Int? {
        state?.remainingSeconds(at: clock.now)
    }

    func refreshTimer() {
        guard let state, state.isFinished(at: clock.now) else {
            return
        }

        self.state = nil
        if foregroundStateProvider.isForeground {
            hapticPerformer.performRestTimerFinishedHaptic()
        }
    }
}

enum ExerciseLibraryMode: String, Equatable {
    case add
    case replace

    var title: String {
        switch self {
        case .add:
            return "Add Exercise"
        case .replace:
            return "Replace Exercise"
        }
    }
}

struct ExerciseLibraryContent: Identifiable, Equatable {
    let id: UUID
    let mode: ExerciseLibraryMode
    let title: String
    let items: [ExerciseLibraryItem]
}

struct ExerciseLibraryItem: Identifiable, Equatable {
    let id: UUID
    let databaseID: Int64?
    let name: String
    let muscle: String
    let equipment: String
}

struct GRDBWorkoutOverviewStore: WorkoutOverviewStore {
    let database: AppDatabase

    func fetchOverview() throws -> WorkoutOverview {
        try database.read { db in
            let groups = try RoutineGroupRecord
                .order(Column("position"), Column("name"))
                .fetchAll(db)
            let summaries = try groups.map { group in
                let groupId = group.id
                let routines = try RoutineRecord
                    .filter(Column("routineGroupId") == groupId)
                    .order(Column("position"), Column("name"))
                    .fetchAll(db)
                    .map { routine in
                        let exerciseCount = try RoutineExerciseRecord
                            .filter(Column("routineId") == routine.id)
                            .fetchCount(db)
                        return RoutineSummary(
                            id: StableDatabaseID.uuid(for: routine.id),
                            databaseID: routine.id,
                            name: routine.name,
                            exerciseCount: exerciseCount,
                            note: exerciseCount == 0 ? "No exercises yet" : "\(exerciseCount) exercises ready"
                        )
                    }
                return RoutineGroupSummary(
                    id: StableDatabaseID.uuid(for: group.id),
                    databaseID: group.id,
                    name: group.name,
                    routines: routines
                )
            }
            return WorkoutOverview(routineGroups: summaries)
        }
    }
}

struct GRDBRoutineBuilderStore: RoutineBuilderStore {
    let database: AppDatabase

    func makeNewRoutineDraft() throws -> RoutineBuilderDraft {
        let group = try defaultGroup()
        return RoutineBuilderDraft(
            id: UUID(),
            databaseID: nil,
            groupDatabaseID: group.id,
            title: "Routine Builder",
            routineName: "New Routine",
            groupName: group.name,
            exercises: []
        )
    }

    func makeRoutineDraft(from routine: RoutineSummary) throws -> RoutineBuilderDraft {
        guard let routineId = routine.databaseID else {
            return try makeNewRoutineDraft()
        }

        return try database.read { db in
            guard let record = try RoutineRecord.fetchOne(db, key: routineId) else {
                throw ActiveWorkoutStoreError.routineNotFound
            }
            let group = try RoutineGroupRecord.fetchOne(db, key: record.routineGroupId)
            let exercises = try RoutineExerciseRecord
                .filter(Column("routineId") == routineId)
                .order(Column("position"))
                .fetchAll(db)
                .map { routineExercise in
                    try makeRoutineExerciseDraft(db: db, routineExercise: routineExercise)
                }
            return RoutineBuilderDraft(
                id: StableDatabaseID.uuid(for: routineId),
                databaseID: routineId,
                groupDatabaseID: record.routineGroupId,
                title: "Routine Builder",
                routineName: record.name,
                groupName: group?.name ?? "My Routines",
                exercises: exercises
            )
        }
    }

    func saveRoutine(_ draft: RoutineBuilderDraft) throws {
        try database.write { db in
            let now = Date()
            let group = try upsertGroup(db: db, id: draft.groupDatabaseID, name: draft.groupName, now: now)
            let routineId: Int64

            if let existingId = draft.databaseID, var routine = try RoutineRecord.fetchOne(db, key: existingId) {
                routine.name = cleaned(draft.routineName, fallback: "New Routine")
                routine.routineGroupId = group.id!
                routine.updatedAt = now
                try routine.update(db)
                routineId = existingId
                try RoutineExerciseRecord
                    .filter(Column("routineId") == routineId)
                    .deleteAll(db)
            } else {
                let nextPosition = (try Int.fetchOne(
                    db,
                    sql: "SELECT COALESCE(MAX(position), -1) + 1 FROM routines WHERE routineGroupId = ?",
                    arguments: [group.id]
                )) ?? 0
                var routine = RoutineRecord(
                    id: nil,
                    routineGroupId: group.id!,
                    name: cleaned(draft.routineName, fallback: "New Routine"),
                    position: nextPosition,
                    createdAt: now,
                    updatedAt: now
                )
                try routine.insert(db)
                routineId = routine.id!
            }

            for (exercisePosition, exerciseDraft) in draft.exercises.enumerated() {
                guard let exerciseId = exerciseDraft.exerciseDatabaseID else { continue }
                var routineExercise = RoutineExerciseRecord(
                    id: nil,
                    routineId: routineId,
                    exerciseId: exerciseId,
                    position: exercisePosition,
                    restTimerSeconds: exerciseDraft.restTimerSeconds,
                    note: exerciseDraft.note.isEmpty ? nil : exerciseDraft.note
                )
                try routineExercise.insert(db)
                for setPosition in 0..<max(exerciseDraft.sets.count, 1) {
                    var set = RoutineExerciseSetRecord(
                        id: nil,
                        routineExerciseId: routineExercise.id!,
                        position: setPosition
                    )
                    try set.insert(db)
                }
            }
        }
    }

    private func defaultGroup() throws -> RoutineGroupRecord {
        try database.write { db in
            if let group = try RoutineGroupRecord.order(Column("position"), Column("name")).fetchOne(db) {
                return group
            }
            let now = Date()
            var group = RoutineGroupRecord(id: nil, name: "My Routines", position: 0, createdAt: now, updatedAt: now)
            try group.insert(db)
            return group
        }
    }

    private func upsertGroup(db: Database, id: Int64?, name: String, now: Date) throws -> RoutineGroupRecord {
        let cleanName = cleaned(name, fallback: "My Routines")
        if let existing = try RoutineGroupRecord.fetchAll(db).first(where: {
            $0.name.caseInsensitiveCompare(cleanName) == .orderedSame
        }) {
            return existing
        }
        if let id, var group = try RoutineGroupRecord.fetchOne(db, key: id) {
            group.name = cleanName
            group.updatedAt = now
            try group.update(db)
            return group
        }
        let nextPosition = (try Int.fetchOne(db, sql: "SELECT COALESCE(MAX(position), -1) + 1 FROM routine_groups")) ?? 0
        var group = RoutineGroupRecord(id: nil, name: cleanName, position: nextPosition, createdAt: now, updatedAt: now)
        try group.insert(db)
        return group
    }

    private func makeRoutineExerciseDraft(db: Database, routineExercise: RoutineExerciseRecord) throws -> RoutineBuilderExerciseDraft {
        let exercise = try ExerciseRecord.fetchOne(db, key: routineExercise.exerciseId)
        let detail = try exerciseDetail(db: db, exerciseId: routineExercise.exerciseId)
        let sets = try RoutineExerciseSetRecord
            .filter(Column("routineExerciseId") == routineExercise.id)
            .order(Column("position"))
            .fetchAll(db)
            .map { set in
                RoutineSetDraft(id: StableDatabaseID.uuid(for: set.id), databaseID: set.id, label: "Set \(set.position + 1)")
            }
        return RoutineBuilderExerciseDraft(
            id: StableDatabaseID.uuid(for: routineExercise.id),
            databaseID: routineExercise.id,
            exerciseDatabaseID: routineExercise.exerciseId,
            name: exercise?.name ?? "Unknown Exercise",
            detail: detail,
            restTimerSeconds: routineExercise.restTimerSeconds,
            note: routineExercise.note ?? "",
            sets: sets.isEmpty ? [RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 1")] : sets
        )
    }
}

struct GRDBActiveWorkoutSessionStore: ActiveWorkoutSessionStore {
    let database: AppDatabase

    func makeEmptyWorkoutDraft() throws -> ActiveWorkoutSessionDraft {
        try map(snapshot: database.activeWorkoutStore.startNoRoutineWorkout(startedAt: Date()))
    }

    func makeWorkoutDraft(from routine: RoutineSummary) throws -> ActiveWorkoutSessionDraft {
        guard let routineId = routine.databaseID else {
            return try makeEmptyWorkoutDraft()
        }
        return try map(snapshot: database.activeWorkoutStore.startRoutineWorkout(routineId: routineId, startedAt: Date()))
    }

    func addExercises(_ items: [ExerciseLibraryItem], to draft: ActiveWorkoutSessionDraft) throws -> ActiveWorkoutSessionDraft {
        _ = draft
        for item in items {
            guard let exerciseId = item.databaseID else { continue }
            let session = try database.activeWorkoutStore.fetchActiveWorkoutSession()
                ?? database.activeWorkoutStore.startNoRoutineWorkout(startedAt: Date())
            try database.write { db in
                let nextPosition = (try Int.fetchOne(
                    db,
                    sql: "SELECT COALESCE(MAX(position), -1) + 1 FROM active_workout_exercises WHERE activeWorkoutSessionId = ?",
                    arguments: [session.id]
                )) ?? 0
                var activeExercise = ActiveWorkoutExerciseRecord(
                    id: nil,
                    activeWorkoutSessionId: session.id,
                    exerciseId: exerciseId,
                    routineExerciseId: nil,
                    position: nextPosition,
                    restTimerSeconds: nil,
                    note: nil
                )
                try activeExercise.insert(db)
                var set = ActiveWorkoutSetRecord(
                    id: nil,
                    activeWorkoutExerciseId: activeExercise.id!,
                    position: 0,
                    weightKg: nil,
                    repetitions: nil,
                    isCompleted: false,
                    completedAt: nil
                )
                try set.insert(db)
            }
        }
        return try activeDraft()
    }

    func replaceExercise(activeExerciseDatabaseID: Int64?, with item: ExerciseLibraryItem) throws -> ActiveWorkoutSessionDraft {
        guard let activeExerciseDatabaseID, let exerciseId = item.databaseID else {
            return try activeDraft()
        }
        _ = try database.activeWorkoutStore.replaceExercise(id: activeExerciseDatabaseID, with: exerciseId)
        return try activeDraft()
    }

    func addSet(activeSetOwnerDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft {
        if let activeSetOwnerDatabaseID {
            _ = try database.activeWorkoutStore.addSet(to: activeSetOwnerDatabaseID)
        }
        return try activeDraft()
    }

    func completeSet(activeSetDatabaseID: Int64?, weightText: String, repetitionsText: String, completedAt: Date) throws -> ActiveWorkoutSessionDraft {
        guard let activeSetDatabaseID else { return try activeDraft() }
        try database.activeWorkoutStore.completeSet(
            id: activeSetDatabaseID,
            weightKg: Double(weightText),
            repetitions: Int(repetitionsText),
            completedAt: completedAt
        )
        return try activeDraft()
    }

    func deleteSet(activeSetDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft {
        if let activeSetDatabaseID {
            try database.activeWorkoutStore.deleteSet(id: activeSetDatabaseID)
        }
        return try activeDraft()
    }

    func deleteExercise(activeExerciseDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft {
        if let activeExerciseDatabaseID {
            try database.activeWorkoutStore.deleteExercise(id: activeExerciseDatabaseID)
        }
        return try activeDraft()
    }

    func finishActiveWorkout(finishedAt: Date) throws {
        _ = try database.activeWorkoutStore.finishActiveWorkout(finishedAt: finishedAt)
    }

    func discardActiveWorkout() throws {
        try database.activeWorkoutStore.discardActiveWorkout()
    }

    private func activeDraft() throws -> ActiveWorkoutSessionDraft {
        guard let snapshot = try database.activeWorkoutStore.fetchActiveWorkoutSession() else {
            return try makeEmptyWorkoutDraft()
        }
        return try map(snapshot: snapshot)
    }

    private func map(snapshot: ActiveWorkoutSessionSnapshot) throws -> ActiveWorkoutSessionDraft {
        try database.read { db in
            let exercises = try snapshot.exercises.map { exercise in
                try mapExercise(db: db, session: snapshot, exercise: exercise)
            }
            return ActiveWorkoutSessionDraft(
                id: StableDatabaseID.uuid(for: snapshot.id),
                databaseID: snapshot.id,
                routineDatabaseID: snapshot.routineId,
                title: "Active Workout",
                sessionName: snapshot.sessionName ?? "Active Workout",
                sourceLabel: snapshot.routineNameSnapshot ?? "No Routine",
                exercises: exercises
            )
        }
    }

    private func mapExercise(db: Database, session: ActiveWorkoutSessionSnapshot, exercise: ActiveWorkoutExerciseSnapshot) throws -> WorkoutSessionExerciseDraft {
        let exerciseRecord = try ExerciseRecord.fetchOne(db, key: exercise.exerciseId)
        let previous = try database.statisticsSnapshotStore.fetchPrevious(
            exerciseId: exercise.exerciseId,
            routineId: session.routineId,
            setPosition: 0
        )
        let source: StatisticRoutineSource = session.routineId.map(StatisticRoutineSource.routine) ?? .allRoutines
        let maxVolume = try database.statisticsSnapshotStore.fetchBest(exerciseId: exercise.exerciseId, metric: .maxVolume, source: source)
        let maxWeight = try database.statisticsSnapshotStore.fetchBest(exerciseId: exercise.exerciseId, metric: .maxWeight, source: source)
        return WorkoutSessionExerciseDraft(
            id: StableDatabaseID.uuid(for: exercise.id),
            databaseID: exercise.id,
            exerciseDatabaseID: exercise.exerciseId,
            name: exerciseRecord?.name ?? "Unknown Exercise",
            detail: try exerciseDetail(db: db, exerciseId: exercise.exerciseId),
            previousSummary: previous.map { "Previous • \($0.weightKg.cleanDisplay)kg x \($0.repetitions)" } ?? "No Previous",
            maxVolumeSummary: maxVolume.map { "Max Volume • \($0.weightKg.cleanDisplay)kg x \($0.repetitions)" } ?? "Max Volume • \(session.routineNameSnapshot ?? "All Routines")",
            maxWeightSummary: maxWeight.map { "Max Weight • \($0.weightKg.cleanDisplay)kg x \($0.repetitions)" } ?? "Max Weight • \(session.routineNameSnapshot ?? "All Routines")",
            restTimerSeconds: exercise.restTimerSeconds,
            sets: exercise.sets.map { set in
                WorkoutSessionSetDraft(
                    id: StableDatabaseID.uuid(for: set.id),
                    databaseID: set.id,
                    label: "Set \(set.position + 1)",
                    kg: set.weightKg?.cleanDisplay ?? "",
                    reps: set.repetitions.map(String.init) ?? "",
                    isCompleted: set.isCompleted
                )
            }
        )
    }
}

enum StableDatabaseID {
    static func uuid(for databaseID: Int64?) -> UUID {
        guard let databaseID else { return UUID() }
        let suffix = String(format: "%012llX", databaseID)
        return UUID(uuidString: "00000000-0000-0000-0000-\(suffix)") ?? UUID()
    }
}

private func exerciseDetail(db: Database, exerciseId: Int64) throws -> String {
    guard let exercise = try ExerciseRecord.fetchOne(db, key: exerciseId) else {
        return "Unknown"
    }
    let muscle = try MuscleRecord.fetchOne(db, key: exercise.primaryMuscleId)?.name ?? "Unknown"
    let equipment = try EquipmentRecord.fetchOne(db, key: exercise.equipmentId)?.name ?? "Unknown"
    return "\(muscle) • \(equipment)"
}

private func cleaned(_ value: String, fallback: String) -> String {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? fallback : trimmed
}

private extension Double {
    var cleanDisplay: String {
        truncatingRemainder(dividingBy: 1) == 0 ? String(Int(self)) : String(self)
    }
}

struct MockWorkoutOverviewStore: WorkoutOverviewStore {
    func fetchOverview() throws -> WorkoutOverview {
        WorkoutOverview(
            routineGroups: [
                RoutineGroupSummary(
                    id: UUID(uuidString: "00000000-0000-0000-0000-000000000101") ?? UUID(),
                    databaseID: nil,
                    name: "Push",
                    routines: [
                        RoutineSummary(
                            id: UUID(uuidString: "00000000-0000-0000-0000-000000000201") ?? UUID(),
                            databaseID: nil,
                            name: "Push A",
                            exerciseCount: 4,
                            note: "Chest and front delt focus"
                        ),
                        RoutineSummary(
                            id: UUID(uuidString: "00000000-0000-0000-0000-000000000202") ?? UUID(),
                            databaseID: nil,
                            name: "Push B",
                            exerciseCount: 5,
                            note: "Shoulders and triceps emphasis"
                        )
                    ]
                ),
                RoutineGroupSummary(
                    id: UUID(uuidString: "00000000-0000-0000-0000-000000000102") ?? UUID(),
                    databaseID: nil,
                    name: "Pull",
                    routines: [
                        RoutineSummary(
                            id: UUID(uuidString: "00000000-0000-0000-0000-000000000203") ?? UUID(),
                            databaseID: nil,
                            name: "Pull A",
                            exerciseCount: 5,
                            note: "Back thickness and biceps"
                        ),
                        RoutineSummary(
                            id: UUID(uuidString: "00000000-0000-0000-0000-000000000204") ?? UUID(),
                            databaseID: nil,
                            name: "Pull B",
                            exerciseCount: 4,
                            note: "Lats and rear delt volume"
                        )
                    ]
                )
            ]
        )
    }
}

struct MockRoutineBuilderStore: RoutineBuilderStore {
    func makeNewRoutineDraft() throws -> RoutineBuilderDraft {
        RoutineBuilderDraft(
            id: UUID(),
            databaseID: nil,
            groupDatabaseID: nil,
            title: "Routine Builder",
            routineName: "New Routine",
            groupName: "My Routines",
            exercises: [
                RoutineBuilderExerciseDraft(
                    id: UUID(),
                    databaseID: nil,
                    exerciseDatabaseID: nil,
                    name: "Incline Dumbbell Press",
                    detail: "Chest • Dumbbell",
                    restTimerSeconds: 90,
                    note: "Slight incline, controlled tempo",
                    sets: [
                        RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 1"),
                        RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 2"),
                        RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 3")
                    ]
                ),
                RoutineBuilderExerciseDraft(
                    id: UUID(),
                    databaseID: nil,
                    exerciseDatabaseID: nil,
                    name: "Cable Lateral Raise",
                    detail: "Side Delt • Cable",
                    restTimerSeconds: 60,
                    note: "Single-arm alternating",
                    sets: [
                        RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 1"),
                        RoutineSetDraft(id: UUID(), databaseID: nil, label: "Set 2")
                    ]
                )
            ]
        )
    }

    func makeRoutineDraft(from routine: RoutineSummary) throws -> RoutineBuilderDraft {
        var draft = try makeNewRoutineDraft()
        draft.routineName = routine.name
        draft.groupName = routine.name.contains("Push") ? "Push" : "Pull"
        return draft
    }

    func saveRoutine(_ draft: RoutineBuilderDraft) throws {}
}

struct MockActiveWorkoutSessionStore: ActiveWorkoutSessionStore {
    func makeEmptyWorkoutDraft() throws -> ActiveWorkoutSessionDraft {
        ActiveWorkoutSessionDraft(
            id: UUID(),
            databaseID: nil,
            routineDatabaseID: nil,
            title: "Active Workout",
            sessionName: "No Routine 5 Jul 2 PM",
            sourceLabel: "No Routine",
            exercises: [
                WorkoutSessionExerciseDraft(
                    id: UUID(),
                    databaseID: nil,
                    exerciseDatabaseID: nil,
                    name: "Lat Pulldown",
                    detail: "Lats • Cable",
                    previousSummary: "No Previous",
                    maxVolumeSummary: "Max Volume • All Routines",
                    maxWeightSummary: "Max Weight • All Routines",
                    restTimerSeconds: nil,
                    sets: [
                        WorkoutSessionSetDraft(id: UUID(), databaseID: nil, label: "Set 1", kg: "", reps: "", isCompleted: false)
                    ]
                )
            ]
        )
    }

    func makeWorkoutDraft(from routine: RoutineSummary) throws -> ActiveWorkoutSessionDraft {
        ActiveWorkoutSessionDraft(
            id: UUID(),
            databaseID: nil,
            routineDatabaseID: nil,
            title: "Active Workout",
            sessionName: "\(routine.name) 5 Jul 2 PM",
            sourceLabel: routine.name,
            exercises: [
                WorkoutSessionExerciseDraft(
                    id: UUID(),
                    databaseID: nil,
                    exerciseDatabaseID: nil,
                    name: "Incline Dumbbell Press",
                    detail: "Chest • Dumbbell",
                    previousSummary: "Previous • 22.5kg x 9",
                    maxVolumeSummary: "Max Volume • \(routine.name)",
                    maxWeightSummary: "Max Weight • \(routine.name)",
                    restTimerSeconds: 90,
                    sets: [
                        WorkoutSessionSetDraft(id: UUID(), databaseID: nil, label: "Set 1", kg: "22.5", reps: "10", isCompleted: true),
                        WorkoutSessionSetDraft(id: UUID(), databaseID: nil, label: "Set 2", kg: "22.5", reps: "9", isCompleted: false),
                        WorkoutSessionSetDraft(id: UUID(), databaseID: nil, label: "Set 3", kg: "", reps: "", isCompleted: false)
                    ]
                ),
                WorkoutSessionExerciseDraft(
                    id: UUID(),
                    databaseID: nil,
                    exerciseDatabaseID: nil,
                    name: "Cable Lateral Raise",
                    detail: "Side Delt • Cable",
                    previousSummary: "Previous • 7.5kg x 14",
                    maxVolumeSummary: "Max Volume • \(routine.name)",
                    maxWeightSummary: "Max Weight • All Routines",
                    restTimerSeconds: 60,
                    sets: [
                        WorkoutSessionSetDraft(id: UUID(), databaseID: nil, label: "Set 1", kg: "7.5", reps: "14", isCompleted: false),
                        WorkoutSessionSetDraft(id: UUID(), databaseID: nil, label: "Set 2", kg: "", reps: "", isCompleted: false)
                    ]
                )
            ]
        )
    }

    func addExercises(_ items: [ExerciseLibraryItem], to draft: ActiveWorkoutSessionDraft) throws -> ActiveWorkoutSessionDraft { draft }
    func replaceExercise(activeExerciseDatabaseID: Int64?, with item: ExerciseLibraryItem) throws -> ActiveWorkoutSessionDraft { try makeEmptyWorkoutDraft() }
    func addSet(activeSetOwnerDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft { try makeEmptyWorkoutDraft() }
    func completeSet(activeSetDatabaseID: Int64?, weightText: String, repetitionsText: String, completedAt: Date) throws -> ActiveWorkoutSessionDraft { try makeEmptyWorkoutDraft() }
    func deleteSet(activeSetDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft { try makeEmptyWorkoutDraft() }
    func deleteExercise(activeExerciseDatabaseID: Int64?) throws -> ActiveWorkoutSessionDraft { try makeEmptyWorkoutDraft() }
    func finishActiveWorkout(finishedAt: Date) throws {}
    func discardActiveWorkout() throws {}
}

struct MockExerciseLibraryStore: WorkoutExerciseLibraryStore {
    func makeLibrary(mode: ExerciseLibraryMode) throws -> ExerciseLibraryContent {
        ExerciseLibraryContent(
            id: UUID(),
            mode: mode,
            title: mode.title,
            items: [
                ExerciseLibraryItem(id: UUID(), databaseID: nil, name: "Chest Press", muscle: "Chest", equipment: "Machine"),
                ExerciseLibraryItem(id: UUID(), databaseID: nil, name: "Pull-Up", muscle: "Lats", equipment: "Bodyweight"),
                ExerciseLibraryItem(id: UUID(), databaseID: nil, name: "Barbell Row", muscle: "Rhomboids", equipment: "Barbell"),
                ExerciseLibraryItem(id: UUID(), databaseID: nil, name: "Cable Curl", muscle: "Biceps", equipment: "Cable")
            ]
        )
    }
}
