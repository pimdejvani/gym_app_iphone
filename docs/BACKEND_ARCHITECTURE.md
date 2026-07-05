# GYMMER Backend Architecture

GYMMER does not use a remote backend in the prototype. The backend is an on-device local data layer built with SQLite through GRDB, plus app-owned file storage for exercise icons and media.

## Backend Boundary

The local backend boundary is inside the app process:

- SwiftUI screens call `WorkoutScreenState` or `ExerciseLibraryScreenState`.
- Screen state calls domain services and store protocols.
- Domain services enforce workout, exercise library, rest timer, and statistics rules.
- GRDB-backed stores read and write SQLite.
- Media storage copies imported files into app-owned storage and returns relative file metadata.

SwiftUI views do not own SQL rules.

## Storage Components

### SQLite

SQLite stores structured app data:

- muscles
- equipment
- exercises
- exercise secondary muscles
- exercise media metadata
- routine groups
- routines
- routine exercises
- routine set positions
- active workout sessions
- active workout exercises
- active workout sets
- completed workout sessions
- completed workout exercises
- completed workout sets
- previous set snapshots
- exercise best set snapshots

Migrations are numbered in `AppDatabase` and run through GRDB `DatabaseMigrator`.

### App-Owned Files

Exercise icons and media are copied into app storage. The app does not keep live references to Photos or external file picker locations. SQLite stores relative paths and metadata. Compression and camera capture are out of prototype scope.

## Source Of Truth

Completed workout history is authoritative. Snapshot tables are caches.

When a workout finishes:

1. Read the active workout draft.
2. Save only completed sets into completed history tables.
3. Rebuild statistic snapshots in the same SQLite write transaction.
4. Clear the active draft.

If a workout has no completed sets, no completed session is saved and the active draft is cleared.

## Active Draft Model

Only one active workout session can exist at a time. Starting a new workout while one exists returns the existing active draft.

Active draft tables are separate from completed history tables because draft data changes frequently and completed history should be immutable source data.

## Statistics Snapshots

Snapshot tables support fast reads during an active workout:

- Previous by exercise, routine, and set position
- Max Volume by exercise and routine source
- Max Weight by exercise and routine source
- All Routines source
- No Routine source

Previous never falls back to another routine. No Routine workouts do not provide Previous values, but they are included in Max Volume and Max Weight through No Routine and All Routines sources.

## Domain Services

### Workout Domain

The workout domain owns:

- routine overview mapping
- routine builder persistence
- active workout start/resume behavior
- set completion validation
- add/delete/replace workout editing behavior
- finish/discard behavior
- rest timer behavior
- snapshot-backed stat summaries

### Exercise Library Domain

The exercise library domain owns:

- exercise creation and editing
- unique exercise names
- duplicate detection
- merge prompts
- secondary muscle order-insensitive comparison
- muscle and equipment add/rename behavior
- icon and media import coordination

## Error Handling

Store/domain errors are surfaced through screen state. The Workout screen displays errors through an alert. Destructive discard requires confirmation at the UI level.

## CI

GitHub Actions builds and tests the shared `GYMMER` scheme on macOS:

- app build
- unit tests
- database integration tests
- active session persistence tests
- snapshot rebuild tests
- timer fake-clock tests
- UI smoke tests

Mac/Xcode verification is required before treating a release candidate as verified.
