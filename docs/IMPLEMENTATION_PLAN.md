# GYMMER Implementation Plan

Use this file as a copy/paste task plan. Each prompt says what to build and which docs to read first.

## Workspace Status

- Root prompt alias: `implement.md`
- Phase 1 scaffold: completed in the workspace
- Phase 2.1 database foundation: completed in the workspace
- Phase 2.2 UI foundation with mock stores: completed in the workspace
- Phase 2.3 exercise library and media foundation: completed in the workspace
- Phase 2 merge check: static workspace check completed; Mac/Xcode build and test verification pending
- Phase 3.1 active workout session logic and persistence: implemented in the workspace; Mac/Xcode test verification pending
- Phase 3.2 statistics snapshot engine: implemented in the workspace; Mac/Xcode test verification pending
- Phase 3.3 rest timer and notification service: implemented in the workspace; Mac/Xcode test verification pending
- Phase 3 merge check: static workspace check completed; Mac/Xcode build, test, and CI verification pending
- Phase 4 real UI integration: implemented in the workspace; Mac/Xcode build and simulator verification pending
- Phase 5 prototype hardening: initial hardening pass implemented in the workspace; Mac/Xcode build and simulator verification pending
- Local verification gap: `xcodebuild` and simulator tests still need to be run on a Mac with Xcode installed

Current workspace foundation includes:

- `GYMMER.xcodeproj`
- app target `GYMMER`
- unit test target `GYMMERTests`
- UI test target `GYMMERUITests`
- shared scheme `GYMMER`
- layered source folders for app, screens, screen state, data access, and domain
- GRDB wired as a Swift package dependency
- GitHub Actions CI workflow at `.github/workflows/ios.yml`
- CI uses the GitHub-hosted `macos-26` runner and an iPhone 17 simulator for the iOS 26 target
- Workout, Routine Builder, and Active Workout Session foundation screens
- exercise library management and picker foundation
- live app container wired to SQLite-backed exercise library, workout overview, routine builder, and active workout stores
- routine Save, active workout Add/Replace/Delete/Complete/Finish/Discard actions route through screen state into domain/store boundaries
- exercise media now has a SQLite table for app-owned media file metadata
- discard workout confirmation and app-level error alert are present in the active workout flow

Phase 2.1 database foundation currently includes:

- GRDB-backed SQLite database setup in `AppDatabase`
- numbered migrations for master data, routines, active draft, completed history, and statistic snapshot tables
- idempotent muscle and equipment seed data
- database record models and store interfaces for master data, routines, active workout state, history, and snapshots
- unit tests covering empty-database migration, reopen idempotency, seed idempotency, and basic store reads/writes

Phase 2.3 exercise library foundation currently includes:

- exercise library domain rules for unique-name, duplicate, and merge behavior
- in-memory exercise library store for the parallel foundation stream
- app-owned exercise icon and media file copying service
- Exercise Editor plus muscle and equipment add/rename flows
- picker adapter that feeds current Add Exercise and Replace Exercise mock flows
- unit tests covering duplicate detection, secondary-muscle order-insensitive matching, merge prompts, and app-owned file import

Phase 3.1 active workout session foundation currently includes:

- GRDB-backed active workout start/resume logic for Routine and No Routine sessions
- single-active-session enforcement
- routine workout draft creation from routine exercises and set positions
- active draft editing for completing sets, deleting sets, deleting exercises, and replacing exercises
- replacement behavior that adds a new exercise when the source exercise already has completed sets
- finish behavior that writes only completed sets to completed history and clears the active draft
- finish-with-no-completed-sets and discard behavior that clear the active draft without saving history
- unit tests covering routine start, No Routine start, one active session, resume after reopen, validation, finish, discard, delete, and replace behavior

Phase 3.3 rest timer foundation currently includes:

- 15-second rest timer value rules
- session exercise timer seconds on active workout drafts
- timer start when a completed set is checked
- timer replacement when another set is checked
- no-timer behavior that stops a running timer
- real elapsed-time remaining calculation from an end timestamp
- foreground haptic boundary through a haptic performer abstraction
- background local notification scheduling boundary through a notification scheduler abstraction
- active workout screen controls for per-exercise session timer changes
- fake-clock unit tests for timer increments, start, replacement, no-timer stop, elapsed background behavior, and foreground haptic completion

Phase 3.3 local verification gap:

- `xcodebuild` and Swift compiler verification could not be run from this Windows workspace.
- Run the unit test suite on macOS with Xcode 26 before treating the prompt as fully verified.

Phase 3.2 statistics snapshot foundation currently includes:

- completed history save API that rebuilds statistic snapshots in the same GRDB write transaction
- Previous snapshots by exercise, routine, and set position
- Set Autofill resolver that uses Previous before current-session completed-set fallback
- No Routine exclusion from Previous snapshots
- Max Volume and Max Weight snapshots per routine source, No Routine source, and All Routines source
- documented Max Volume and Max Weight tie-breakers
- snapshot rebuild from completed history
- unit tests covering Previous, No Routine behavior, Set Autofill inputs, max-stat tie-breakers, source filters, rebuild, and transaction rollback

Phase 3 merge check currently includes:

- static confirmation that Finish Workout writes completed history and rebuilds statistic snapshots inside one GRDB write transaction
- active workout resume coverage using a reopened SQLite database file
- snapshot read APIs for Previous, Set Autofill, Max Volume, Max Weight, All Routines, and No Routine sources
- active workout draft timer seconds copied from routine exercises and rest timer behavior isolated in the workout domain service
- tests confirming uncompleted sets are not saved when finishing a workout
- No Routine behavior covered for active draft creation, Previous exclusion, and best-stat No Routine source snapshots
- CI still runs the shared `GYMMER` scheme, which includes app build, unit tests, database integration tests, active session persistence tests, snapshot rebuild tests, timer fake-clock tests, and UI smoke tests
- Mac/Xcode build, simulator test execution, and remote CI pass/fail verification remain pending

## Always Read First

Every prompt must start by reading:

- `CONTEXT.md`
- `docs/FUNCTIONS.md`
- all files in `docs/adr/`

## Phase 1: Project Foundation

### Prompt 1

```text
Create the initial native SwiftUI iOS project for GYMMER in this workspace.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- all docs/adr/*.md

Requirements:
- App name: GYMMER
- Minimum iOS target: iOS 26
- SwiftUI native iOS app
- Dark mode first
- English UI
- Add GRDB dependency
- Add test target
- Add a minimal empty Workout screen as the launch screen
- Use a layered structure: screens, screen state, data access, domain rules
- Do not implement product features yet

Add CI:
- build app
- run unit tests
- run UI smoke test if possible
- run SwiftFormat/SwiftLint only if configured

Done when:
- project builds locally
- tests run locally
- CI workflow exists
- no build artifacts are committed
```

Current workspace note:

- The scaffold and CI files exist.
- The remaining Phase 1 check is local Mac/Xcode verification.

## Phase 2: Parallel Foundations

These three sections can run in parallel after Phase 1 is complete.

### Prompt 2.1: Database Foundation

```text
Implement the SQLite/GRDB database foundation for GYMMER.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- docs/adr/0002-sqlite-grdb-local-database.md
- docs/adr/0003-history-source-of-truth-statistic-snapshots.md
- docs/adr/0005-separate-active-draft-and-history-tables.md
- docs/adr/0006-numbered-grdb-migrations.md
- docs/adr/0007-layered-app-structure.md

Build:
- GRDB database setup
- numbered migrations
- master data tables
- routine/routine group tables
- active draft tables
- completed history tables
- statistic snapshot tables
- repository/store interfaces
- seed muscles:
  - Lats
  - Traps
  - Rhomboids
  - Front Delt
  - Side Delt
  - Rear Delt
  - Chest
  - Biceps
  - Forearms
- seed equipment:
  - Bodyweight
  - Dumbbell
  - Cable
  - Smith Machine
  - Machine
  - Barbell

Rules:
- history is source of truth
- snapshots are rebuildable cache
- active draft tables are separate from completed history tables
- no exercise seed data in prototype

Tests:
- migrations run on empty database
- migrations are idempotent
- seed data is idempotent
- basic repository/store tests pass
```

Current workspace note:

- This database foundation is implemented in the workspace.
- Local `xcodebuild` verification still must be run on macOS.

### Prompt 2.2: UI Foundation With Mock Stores

```text
Build the core SwiftUI screens with mock stores only.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- docs/adr/0001-native-swiftui-ios-app.md
- docs/adr/0007-layered-app-structure.md
- docs/adr/0008-ios-26-minimum-target.md

Build screens:
- Workout screen
- Routine group list
- Routine cards
- Routine Builder
- Active Workout Session shell
- Exercise Library picker shell

Use mock data and mock stores.

UI requirements:
- dark mode first
- English UI
- iPhone 12 Pro friendly layout
- no bottom navigation
- Workout screen opens first
- Start Empty Workout
- New Routine
- routine groups
- routine menu
- exercise three-dot menu
- move up/down controls
- Add Set button
- swipe-left Delete for set rows

Do not:
- write SQL in views
- implement final database integration
- add profile/history/calendar/dashboard pages

Tests:
- app launches to Workout screen
- basic UI smoke test exists
- views compile with mock stores
```

Current workspace note:

- This UI foundation is implemented in the workspace with mock stores and mock data.
- Workout screen, Routine Builder, Active Workout Session shell, and Exercise Library picker shell are present in SwiftUI.
- Local `xcodebuild` and simulator verification still must be run on macOS.

### Prompt 2.3: Exercise Library And Media Foundation

```text
Implement Exercise Library, Exercise Editor, master data editing, and media import foundation.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- docs/adr/0004-file-based-exercise-media-storage.md
- docs/adr/0007-layered-app-structure.md

Build:
- Exercise Library picker
- Add Exercise mode with multi-select
- Replace Exercise mode with single-select
- Exercise Editor
- Muscle add/rename
- Equipment add/rename
- Exercise Icon import
- Exercise Media import

Rules:
- Exercise Icon is separate from Exercise Media
- imported files are copied into app storage
- do not keep live references to Photos/Gallery
- no compression in prototype
- no camera capture in prototype
- exercise names are unique
- secondary muscles compare without order
- duplicate creation reuses existing exercise when name/muscle/equipment match
- duplicate creation is blocked when same name has different muscle/equipment
- rename to existing matching exercise asks merge
- rename to existing non-matching exercise is blocked
- merged exercise keeps icon/media from the exercise that was not renamed

Tests:
- duplicate detection
- secondary muscle order-insensitive matching
- merge behavior
- media import creates app-owned files
```

Current workspace note:

- The workspace now includes an exercise library domain, an in-memory library store, an exercise library management screen, and an app-owned media import service.
- Add Exercise and Replace Exercise picker data now come from the exercise library domain through an adapter instead of a hard-coded picker list.
- SQLite-backed exercise persistence remains deferred to later real-store integration work.
- The Phase 2 merge check confirmed the current store boundaries remain intact; SQLite-backed exercise persistence is still deferred to later real-store integration.

### Phase 2 Middle Check: Merge And CI Gate

Run this after Prompt 2.1, 2.2, and 2.3 are all complete.

```text
Merge the Phase 2 work streams and make the project stable.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- all docs/adr/*.md

Check:
- database foundation compiles with UI mocks
- store interfaces are consistent
- Exercise Library can still run with mock or real store boundaries
- no SwiftUI view directly owns SQL rules
- CI builds the app
- CI runs unit tests
- CI runs UI smoke tests

Add or fix CI if needed:
- xcodebuild build
- xcodebuild test
- UI smoke test
- optional SwiftFormat/SwiftLint

Done when:
- all tests pass
- CI passes cleanly
- no product scope drift
```

Current workspace note:

- Static Phase 2 merge checks have been completed in this Windows workspace.
- SwiftUI screens still route data access through screen state, domain, and store/adapters; no direct GRDB or SQL access was found in screen, screen state, or domain UI flow files.
- All Swift source and test files currently on disk are referenced by `GYMMER.xcodeproj`.
- CI was updated from `macos-15`/iPhone 16 to `macos-26`/iPhone 17 so the workflow matches the iOS 26 minimum target.
- Local and CI `xcodebuild` verification still needs to run on macOS with Xcode 26.

## Phase 3: Workout Domain Logic

These three sections can run in parallel after Phase 2 middle check passes, but they must share database interfaces.

### Prompt 3.1: Active Workout Session Logic

```text
Implement Active Workout Session domain logic and persistence.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md sections:
  - Active Workout Session
  - Workout Session Editing
  - Completed Sets
  - Previous And Autofill
  - No Routine Workouts
- docs/adr/0005-separate-active-draft-and-history-tables.md
- docs/adr/0007-layered-app-structure.md

Build:
- start routine workout
- start No Routine workout
- enforce only one active session
- open existing active session when user tries to start another
- persist active session in SQLite draft tables
- resume active session after app restart
- complete set validation
- delete set
- delete exercise behavior
- replace exercise behavior
- finish behavior
- discard behavior

Rules:
- finish saves only completed sets
- finish with no completed sets saves nothing
- discard always requires confirmation at UI level
- deleted exercise is not saved
- exercise with completed sets cannot be replaced; selecting replacement adds a new exercise

Tests:
- start routine workout
- start No Routine workout
- one active session only
- resume after restart
- completed set validation
- finish with no completed sets
- finish with completed sets
- discard
```

Current workspace note:

- Active workout session logic is implemented in `GRDBActiveWorkoutStore` against the SQLite draft tables.
- Starting a Routine workout copies routine exercises and routine set positions into active draft tables.
- Starting a No Routine workout creates an empty active session draft.
- Starting any workout while a draft exists returns the existing active session.
- Completing sets validates KG and reps before marking the draft set completed.
- Deleting sets and exercises removes draft data before Finish Workout.
- Replacing an exercise keeps the set count until that exercise has completed sets; after that, selecting a replacement adds a new exercise.
- Finishing writes completed history only when at least one set is completed, ignores unfinished sets, and clears the draft.
- Discard clears the draft without saving history; UI-level confirmation remains an integration responsibility.
- Unit coverage was added to `GYMMERTests/AppDatabaseTests.swift`.
- Local `xcodebuild` and simulator verification still must be run on macOS with Xcode 26.

### Prompt 3.2: Statistics Snapshot Engine

```text
Implement Previous, Max Volume, and Max Weight snapshot logic.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md sections:
  - Previous And Autofill
  - Exercise Stats Display
  - Local Data
- docs/adr/0003-history-source-of-truth-statistic-snapshots.md
- docs/adr/0005-separate-active-draft-and-history-tables.md

Build:
- Previous snapshot by exercise + routine + set position
- Max Volume snapshot per exercise + routine source
- Max Weight snapshot per exercise + routine source
- All Routines snapshot per exercise
- No Routine stat source
- snapshot rebuild from history
- transaction that saves history and updates snapshots together

Rules:
- history is source of truth
- snapshots are cache
- Previous never falls back to another routine
- No Routine does not provide Previous
- Max Volume tie-breakers:
  1. highest KG * reps
  2. heavier weight
  3. higher reps
- Max Weight tie-breakers:
  1. highest weight
  2. higher reps at that weight

Tests:
- Previous by set position
- Previous ignores other routines
- No Routine excluded from Previous
- Set Autofill
- Max Volume tie-breakers
- Max Weight tie-breakers
- All Routines
- No Routine filter
- rebuild snapshots from history
- transaction rollback
```

Current workspace note:

- The statistics snapshot engine is implemented in the database foundation.
- Completed history saves and snapshot rebuilds happen in one GRDB write transaction.
- Previous, Set Autofill, Max Volume, Max Weight, All Routines, and No Routine source behavior are covered by unit tests in `GYMMERTests/AppDatabaseTests.swift`.
- Local `xcodebuild` verification still must be run on macOS.

### Prompt 3.3: Rest Timer And Notification Service

```text
Implement Rest Timer behavior.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md section "Rest Timer"

Build:
- timer values in 15-second increments
- routine timer initializes session timer
- no routine timer means no timer
- session timer change applies to the whole exercise in that session
- checking a set starts timer if configured
- checking another set replaces running timer
- checking a set with no timer stops any running timer
- real elapsed-time timer using end timestamp
- foreground haptic
- background local notification when iOS permission allows

Rules:
- timer must continue logically while app is backgrounded or closed
- if notifications are disabled in background, vibration cannot be guaranteed
- no popup when timer ends

Tests:
- use fake clock
- 15-second increments
- timer start
- timer replacement
- no-timer stops current timer
- elapsed time after simulated background
```

Current workspace note:

- Rest timer behavior is implemented in the workout domain and active workout mock screen.
- Timer values are represented in seconds and constrained to 15-second increments.
- Routine workout mock drafts initialize exercise session timers from routine timers; No Routine starts with no timer.
- Checking a completed set starts or replaces the timer; checking a set for an exercise with no timer stops any running timer.
- Timer remaining time is calculated from an end timestamp, so it continues logically across background or closed elapsed time.
- Foreground haptics and background local notifications are isolated behind service abstractions, with local notification scheduling requesting sound permission, avoiding alert content, and doing nothing when permission is unavailable.
- Unit coverage was added with fake clock, notification scheduler, foreground state, and haptic performer.
- Local `xcodebuild` verification still must be run on macOS with Xcode 26.

### Phase 3 Middle Check: Merge And CI Gate

Run this after Prompt 3.1, 3.2, and 3.3 are all complete.

```text
Merge workout domain logic, snapshot logic, and timer service.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- all docs/adr/*.md

Check:
- Finish Workout saves history and updates snapshots in one transaction
- Active session resumes from SQLite
- Previous and stats load from snapshots
- timer state works with active session
- no uncompleted sets are saved
- No Routine behavior matches spec

CI must include:
- all unit tests
- database integration tests
- active session persistence tests
- snapshot rebuild tests
- timer fake-clock tests

Done when:
- CI passes
- finish workout flow is covered by tests
```

Current workspace note:

- Static Phase 3 merge checks have been completed in this Windows workspace.
- `GRDBActiveWorkoutStore.finishActiveWorkout` saves only completed active sets, writes completed history, rebuilds snapshots, and clears the active draft in one GRDB write transaction.
- Active session persistence is covered by a reopen test against a temporary SQLite database file.
- Previous, Set Autofill, Max Volume, Max Weight, All Routines, No Routine source filters, snapshot rebuild, and rollback behavior are covered in `GYMMERTests/AppDatabaseTests.swift`.
- Rest timer 15-second increments, start, replacement, no-timer stop, elapsed-time behavior, notification scheduling boundary, and foreground haptic boundary are covered in `GYMMERTests/WorkoutScreenStateTests.swift`.
- The shared `GYMMER` scheme and `.github/workflows/ios.yml` include app build, unit tests, and UI smoke tests.
- Local `xcodebuild`, simulator execution, and CI pass verification still must be run on macOS with Xcode 26 before treating Phase 3 as fully verified.

## Phase 4: Real UI Integration

### Prompt 4

```text
Integrate the SwiftUI screens with real stores and domain services.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- all docs/adr/*.md

Build:
- Workout screen uses real routines and routine groups
- Routine Builder saves to SQLite
- Exercise Library uses real exercise/master data stores
- media import writes app-owned files
- Active Workout Session screen uses real active draft
- Finish Workout writes history and updates snapshots
- Previous displays per set
- Max Volume and Max Weight display per exercise
- stat routine tag opens filter sheet
- rest timer works in the active session screen

Rules:
- keep domain rules out of SwiftUI views
- no profile page
- no history page
- no calendar
- no dashboard
- no backup/export/import/cloud sync

Tests:
- create routine
- add exercise
- start routine workout
- complete one set
- finish workout
- reopen session path
- Previous appears on next workout
- Max Volume/Max Weight appear from snapshot
```

Current workspace note:

- The live app container now uses GRDB-backed exercise library, workout overview, routine builder, and active workout session stores.
- Exercise Library master data and exercises persist in SQLite; imported icon and media metadata are represented in SQLite while copied files remain app-owned.
- Routine Builder saves routines, routine groups, selected exercises, set counts, notes, and rest timer seconds to SQLite.
- Start Empty Workout and Start Routine create or resume the single SQLite active workout draft.
- Active Workout Add Exercise, Replace Exercise, Add Set, Delete Set, Delete Exercise, Complete Set, Finish, and Discard route through screen state into domain/store boundaries.
- Finish Workout still uses the Phase 3 transaction path that writes completed history, rebuilds snapshots, and clears the active draft.
- Previous, Max Volume, and Max Weight summaries are loaded from snapshot reads in the active workout draft mapper.
- Integration coverage was added for SQLite-backed exercise library media metadata and saving a routine that can start an active workout.
- Local `xcodebuild`, simulator execution, and CI pass verification still must be run on macOS with Xcode 26.

### Phase 4 Middle Check: CI And Product Scope Gate

```text
Run a full integration pass.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md

Check manually and with tests:
- app opens to Workout screen
- create routine group
- create routine
- add exercise
- add set
- delete set with swipe-left
- start workout
- edit KG/Reps
- complete set
- timer starts
- finish workout
- start same routine again
- Previous is shown
- Max Volume and Max Weight are shown
- No Routine workout works
- active session resumes after app restart

CI must pass:
- build
- unit tests
- database tests
- UI smoke tests

Fix CI gaps before starting Phase 5.
```

Current workspace note:

- The UI smoke test no longer expects mock Push/Pull data from a clean live database.
- Static source checks from Windows found no stale mock prompt text in app code.
- Full build, simulator UI flow, and CI verification remain pending on macOS with Xcode 26.

## Phase 5: Prototype Hardening

### Prompt 5

```text
Harden the GYMMER prototype.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- all docs/adr/*.md

Focus:
- dark mode polish
- iPhone 12 Pro layout
- empty states
- validation messages
- confirmation dialogs
- error handling
- database migration sanity
- no accidental scope expansion

Do not add:
- profile page
- history page
- calendar
- dashboard
- muscle map
- backup/export/import
- cloud sync
- social features

Tests:
- add tests for every bug found
- ensure UI smoke test covers the main happy path
- ensure CI passes cleanly
```

Current workspace note:

- Workout error feedback is surfaced through an alert from `WorkoutScreenState.errorMessage`.
- Discard Workout now requires a confirmation dialog before clearing the active draft.
- The Workout screen empty-state copy no longer references prompt/mock-store scaffolding.
- Local Swift compiler, `xcodebuild`, simulator, and CI verification remain pending on macOS with Xcode 26.

## Final Release Candidate Check

```text
Prepare the prototype release candidate.

Read first:
- CONTEXT.md
- docs/FUNCTIONS.md
- all docs/adr/*.md

Verify:
- all agreed prototype scope works
- all out-of-scope features are absent
- CI passes
- no build artifacts committed
- no unused debug-only UI visible in release builds
- database can migrate from a clean install
- app can survive close/reopen during active workout
- timer uses elapsed time correctly
- media files are app-owned copies

Output:
- short summary of implemented scope
- known limitations
- remaining future work
```

Current workspace note:

- Prototype scope is implemented through Phase 5 in this workspace, subject to Mac/Xcode verification.
- Known limitations remain: no Mac/Xcode build result from this Windows workspace, no end-user history/calendar/dashboard/profile pages by scope, no cloud sync/export/import, no camera capture, and no media compression.
