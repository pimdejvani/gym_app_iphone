# GYMMER Implementation Entry Point

Use [docs/IMPLEMENTATION_PLAN.md](C:/Users/pimde/Desktop/pimdej/gym_app_iphone/docs/IMPLEMENTATION_PLAN.md) as the main implementation plan.

## Read First

Before starting any phase, read:

- `CONTEXT.md`
- `docs/FUNCTIONS.md`
- all `docs/adr/*.md`

## Current Status

The prototype has been implemented through Phase 5 in this workspace, with local Mac/Xcode verification still pending because this machine cannot run `xcodebuild`.

Phase 1 scaffold:

- `GYMMER.xcodeproj`
- app target `GYMMER`
- test targets `GYMMERTests` and `GYMMERUITests`
- shared scheme `GYMMER`
- layered folders for app, screens, screen state, data access, and domain
- GRDB package dependency
- GitHub Actions workflow at `.github/workflows/ios.yml`
- Workout, Routine Builder, Active Workout Session, and Exercise Library foundation screens

Phase 2.1 database foundation:

- GRDB-backed SQLite database setup
- numbered migrations
- master data, routine, active draft, completed history, and statistic snapshot tables
- idempotent muscle and equipment seed data
- database store interfaces and basic GRDB-backed store implementations
- database foundation unit tests

Remaining local verification:

- build with `xcodebuild` on macOS
- run unit tests locally on macOS
- run UI smoke test locally on macOS

Phase 2 UI, exercise library, and merge check:

- Prompt 2.2 UI foundation is implemented with mock stores
- Workout screen opens to routine groups and routine cards
- Routine Builder and Active Workout Session shells are wired with mock data
- Prompt 2.3 exercise library foundation is now implemented with:
  - an exercise library domain and adapter-backed picker data
  - Exercise Editor
  - muscle and equipment add/rename flows
  - app-owned icon/media import foundation
  - duplicate, merge, and media-import unit tests
- Phase 2 merge check has been performed in this workspace:
  - database foundation and UI mock foundations remain separated by store/domain boundaries
  - Exercise Library picker data flows through the exercise library adapter instead of hard-coded picker data
  - SwiftUI screens do not directly own GRDB or SQL access
  - all Swift files currently on disk are referenced by the Xcode project
  - CI now uses the GitHub-hosted `macos-26` runner and an iPhone 17 simulator for the iOS 26 target
- iOS verification is still pending on macOS with Xcode installed

Phase 3.1 active workout session logic:

- Routine and No Routine workout starts persist active drafts in SQLite
- starting another workout while a draft exists returns the existing active session
- routine starts copy routine exercises and set positions into active draft tables
- active draft editing supports completed-set validation, set deletion, exercise deletion, and replacement behavior
- replacing an exercise with completed sets adds the selected exercise instead of overwriting completed work
- Finish Workout saves only completed sets to completed history and clears the active draft
- finish with no completed sets and Discard Workout clear the draft without saving history
- unit tests cover routine start, No Routine start, one active session, resume after reopen, validation, finish, discard, delete, and replace behavior
- Mac/Xcode verification is still pending because this Windows workspace has no `xcodebuild` or Swift compiler

Phase 3.2 statistics snapshot engine:

- completed history saves rebuild statistic snapshots in the same GRDB transaction
- Previous snapshots are keyed by exercise, routine, and set position
- Set Autofill resolves Previous before current-session completed-set fallback
- No Routine workouts are excluded from Previous
- Max Volume and Max Weight snapshots support routine, No Routine, and All Routines sources
- snapshot rebuild from completed history is available
- unit tests cover Previous behavior, Set Autofill inputs, max-stat tie-breakers, source filters, rebuild, and rollback

Phase 3.3 rest timer and notification service:

- rest timer values are constrained to 15-second increments
- active session exercise drafts carry timer seconds
- routine workout mock drafts initialize session exercise timers from routine timers
- No Routine workout drafts start with no timer
- checking a completed set starts or replaces the running timer
- checking a set for an exercise with no timer stops any running timer
- remaining time is calculated from an end timestamp so elapsed time works across background or closed time
- foreground haptic and background local notification behavior is isolated behind service abstractions
- the active workout mock screen has per-exercise session timer controls
- fake-clock unit tests cover increments, start, replacement, no-timer stop, elapsed background behavior, and foreground haptic completion
- Mac/Xcode verification is still pending because this Windows workspace has no `xcodebuild` or Swift compiler

Phase 3 merge check has been statically performed in this workspace:

- Finish Workout saves completed history and rebuilds statistic snapshots inside one GRDB write transaction
- active workout resume is covered with a reopened SQLite database file
- Previous, Set Autofill, Max Volume, Max Weight, All Routines, and No Routine sources load through snapshot store APIs
- active session draft timer seconds are present, and rest timer behavior is isolated in the workout domain service
- uncompleted sets are not saved when finishing a workout
- No Routine behavior is covered for active draft creation, Previous exclusion, and best-stat source snapshots
- CI is configured to build the app and run the shared `GYMMER` scheme tests, including unit, database integration, active session persistence, snapshot rebuild, timer fake-clock, and UI smoke tests
- Mac/Xcode build, simulator test execution, and CI pass verification remain pending because this Windows workspace cannot run `xcodebuild`

Phase 4 real UI integration:

- live app container uses SQLite-backed exercise library, workout overview, routine builder, and active workout stores
- Routine Builder saves routine groups, routines, exercises, set counts, notes, and rest timer seconds to SQLite
- Exercise Library persists master data and exercises to SQLite
- imported icon/media metadata is represented in SQLite while files remain app-owned
- active workout Add Exercise, Replace Exercise, Add Set, Delete Set, Delete Exercise, Complete Set, Finish, and Discard route through screen state into domain/store boundaries
- Previous, Max Volume, and Max Weight summaries load from snapshot reads
- integration tests cover SQLite exercise media metadata and saving a routine that can start an active workout

Phase 5 hardening:

- Workout screen empty-state copy no longer references prompt/mock scaffolding
- store/domain errors surface through a Workout error alert
- Discard Workout requires confirmation
- UI smoke tests were adjusted for the real clean-database app shell

## Next Prompt Source

Use `docs/IMPLEMENTATION_PLAN.md` for the full implementation plan. The next logical step is Mac/Xcode verification of the implemented prototype, including CI pass verification.
