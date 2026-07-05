import XCTest
@testable import GYMMER

final class WorkoutScreenStateTests: XCTestCase {
    func testDefaultContentMatchesWorkoutOverviewShell() {
        let state = makeState()

        XCTAssertEqual(state.navigationTitle, "Workout")
        XCTAssertEqual(state.primaryActionTitle, "Start Empty Workout")
        XCTAssertEqual(state.secondaryActionTitle, "New Routine")
        XCTAssertEqual(state.manageLibraryTitle, "Exercise Library")
        XCTAssertEqual(state.overview.routineGroups.map(\.name), ["Push", "Pull"])
    }

    func testMockStoresProvideCorePromptTwoFlows() {
        let state = makeState()

        let newRoutine = state.makeNewRoutineDraft()
        let emptyWorkout = state.makeEmptyWorkoutDraft()
        let library = state.makeExerciseLibrary(mode: .add)

        XCTAssertEqual(newRoutine.title, "Routine Builder")
        XCTAssertEqual(emptyWorkout.title, "Active Workout")
        XCTAssertEqual(library.mode, .add)
        XCTAssertFalse(library.items.isEmpty)
    }

    func testRestTimerValuesUseFifteenSecondIncrements() {
        XCTAssertNil(RestTimerValue(nil))
        XCTAssertNil(RestTimerValue(0))
        XCTAssertNil(RestTimerValue(20))
        XCTAssertEqual(RestTimerValue(15)?.seconds, 15)
        XCTAssertEqual(RestTimerValue(60)?.displayText, "1 min")
        XCTAssertEqual(RestTimerValue(75)?.displayText, "1:15")
        XCTAssertEqual(RestTimerValue(45)?.increased().seconds, 60)
        XCTAssertNil(RestTimerValue(15)?.decreased())
    }

    func testCheckingSetStartsConfiguredTimer() {
        let clock = FakeRestTimerClock(now: Date(timeIntervalSince1970: 100))
        let scheduler = RecordingRestTimerNotificationScheduler()
        let service = RestTimerService(
            clock: clock,
            notificationScheduler: scheduler,
            hapticPerformer: RecordingRestTimerHapticPerformer(),
            foregroundStateProvider: FakeRestTimerForegroundStateProvider(isForeground: true)
        )
        let exerciseID = UUID()
        let setID = UUID()

        let state = service.checkedSet(exerciseID: exerciseID, setID: setID, timerSeconds: 90)

        XCTAssertEqual(state?.exerciseID, exerciseID)
        XCTAssertEqual(state?.setID, setID)
        XCTAssertEqual(service.remainingSeconds(), 90)
        XCTAssertEqual(scheduler.cancelCount, 1)
        XCTAssertEqual(scheduler.scheduledDurations, [90])
        XCTAssertEqual(scheduler.scheduledEndDates, [clock.now.addingTimeInterval(90)])
    }

    func testCheckingAnotherSetReplacesRunningTimer() {
        let clock = FakeRestTimerClock(now: Date(timeIntervalSince1970: 200))
        let scheduler = RecordingRestTimerNotificationScheduler()
        let service = RestTimerService(
            clock: clock,
            notificationScheduler: scheduler,
            hapticPerformer: RecordingRestTimerHapticPerformer(),
            foregroundStateProvider: FakeRestTimerForegroundStateProvider(isForeground: true)
        )
        let firstSetID = UUID()
        let secondSetID = UUID()

        service.checkedSet(exerciseID: UUID(), setID: firstSetID, timerSeconds: 60)
        clock.now = clock.now.addingTimeInterval(10)
        service.checkedSet(exerciseID: UUID(), setID: secondSetID, timerSeconds: 120)

        XCTAssertEqual(service.state?.setID, secondSetID)
        XCTAssertEqual(service.remainingSeconds(), 120)
        XCTAssertEqual(scheduler.cancelCount, 2)
        XCTAssertEqual(scheduler.scheduledDurations, [60, 120])
    }

    func testCheckingSetWithNoTimerStopsCurrentTimer() {
        let clock = FakeRestTimerClock(now: Date(timeIntervalSince1970: 300))
        let scheduler = RecordingRestTimerNotificationScheduler()
        let service = RestTimerService(
            clock: clock,
            notificationScheduler: scheduler,
            hapticPerformer: RecordingRestTimerHapticPerformer(),
            foregroundStateProvider: FakeRestTimerForegroundStateProvider(isForeground: true)
        )

        service.checkedSet(exerciseID: UUID(), setID: UUID(), timerSeconds: 60)
        service.checkedSet(exerciseID: UUID(), setID: UUID(), timerSeconds: nil)

        XCTAssertNil(service.state)
        XCTAssertNil(service.remainingSeconds())
        XCTAssertEqual(scheduler.cancelCount, 2)
        XCTAssertEqual(scheduler.scheduledDurations, [60])
    }

    func testTimerUsesElapsedTimeAfterSimulatedBackground() {
        let clock = FakeRestTimerClock(now: Date(timeIntervalSince1970: 400))
        let haptic = RecordingRestTimerHapticPerformer()
        let service = RestTimerService(
            clock: clock,
            notificationScheduler: RecordingRestTimerNotificationScheduler(),
            hapticPerformer: haptic,
            foregroundStateProvider: FakeRestTimerForegroundStateProvider(isForeground: false)
        )

        service.checkedSet(exerciseID: UUID(), setID: UUID(), timerSeconds: 90)
        clock.now = clock.now.addingTimeInterval(45)

        XCTAssertEqual(service.remainingSeconds(), 45)

        clock.now = clock.now.addingTimeInterval(60)
        service.refreshTimer()

        XCTAssertNil(service.state)
        XCTAssertEqual(haptic.performCount, 0)
    }

    func testForegroundRefreshPerformsHapticWhenTimerFinishes() {
        let clock = FakeRestTimerClock(now: Date(timeIntervalSince1970: 500))
        let haptic = RecordingRestTimerHapticPerformer()
        let service = RestTimerService(
            clock: clock,
            notificationScheduler: RecordingRestTimerNotificationScheduler(),
            hapticPerformer: haptic,
            foregroundStateProvider: FakeRestTimerForegroundStateProvider(isForeground: true)
        )

        service.checkedSet(exerciseID: UUID(), setID: UUID(), timerSeconds: 15)
        clock.now = clock.now.addingTimeInterval(15)
        service.refreshTimer()

        XCTAssertNil(service.state)
        XCTAssertEqual(haptic.performCount, 1)
    }

    private func makeState() -> WorkoutScreenState {
        let store = InMemoryExerciseLibraryStore(snapshot: .preview)
        let exerciseLibraryDomain = ExerciseLibraryDomain(store: store, assetStorage: ExerciseMediaFileStorage.preview)
        let workoutDomain = WorkoutDomain(
            database: .preview,
            exerciseLibraryStore: WorkoutExerciseLibraryAdapter(domain: exerciseLibraryDomain)
        )
        let exerciseLibraryState = ExerciseLibraryScreenState(domain: exerciseLibraryDomain)
        return WorkoutScreenState(domain: workoutDomain, exerciseLibraryScreenState: exerciseLibraryState)
    }
}

private final class FakeRestTimerClock: RestTimerClock {
    var now: Date

    init(now: Date) {
        self.now = now
    }
}

private final class RecordingRestTimerNotificationScheduler: RestTimerNotificationScheduling {
    private(set) var scheduledEndDates: [Date] = []
    private(set) var scheduledDurations: [Int] = []
    private(set) var cancelCount = 0

    func scheduleRestTimerNotification(endsAt: Date, durationSeconds: Int) {
        scheduledEndDates.append(endsAt)
        scheduledDurations.append(durationSeconds)
    }

    func cancelRestTimerNotification() {
        cancelCount += 1
    }
}

private final class RecordingRestTimerHapticPerformer: RestTimerHapticPerforming {
    private(set) var performCount = 0

    func performRestTimerFinishedHaptic() {
        performCount += 1
    }
}

private struct FakeRestTimerForegroundStateProvider: RestTimerForegroundStateProviding {
    let isForeground: Bool
}
