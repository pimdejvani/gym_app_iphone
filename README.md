# GYMMER

GYMMER is a native SwiftUI iPhone workout tracker prototype. It is designed for one offline user, stores data locally on device, and focuses on the workout flow instead of social, cloud, profile, history, calendar, or dashboard features.

## Current Scope

- Workout screen opens first
- Routine groups and routines
- Routine Builder
- Exercise Library with editable exercises, muscles, equipment, icon import, and media import foundation
- Active Workout Session
- SQLite-backed active workout drafts
- Completed workout history
- Previous values
- Max Volume and Max Weight snapshots
- Rest timer with elapsed-time behavior, foreground haptic boundary, and local notification boundary

## Architecture

The app follows a layered structure:

- `GYMMER/App`: app entry point and dependency container
- `GYMMER/Screens`: SwiftUI views
- `GYMMER/ScreenState`: observable screen state and UI orchestration
- `GYMMER/Domain`: workout and exercise library rules
- `GYMMER/DataAccess`: GRDB/SQLite stores and app-owned media file storage
- `GYMMERTests`: unit and integration tests
- `GYMMERUITests`: launch and smoke UI tests

Backend architecture is documented in [docs/BACKEND_ARCHITECTURE.md](docs/BACKEND_ARCHITECTURE.md).

## Local Data

GYMMER uses SQLite through GRDB. Completed workout history is the source of truth. Statistic snapshots are rebuildable cache tables used for fast Previous, Max Volume, and Max Weight reads. Active workout drafts are stored separately from completed history.

Exercise media files are copied into app-owned storage. SQLite stores file metadata and relative paths.

## Build And Test

This project targets iOS 26 and must be built on macOS with Xcode 26.

```bash
xcodebuild build -project GYMMER.xcodeproj -scheme GYMMER -destination 'generic/platform=iOS Simulator'
xcodebuild test -project GYMMER.xcodeproj -scheme GYMMER -destination 'platform=iOS Simulator,name=iPhone 17'
```

This Windows workspace cannot run `xcodebuild`, so local compiler and simulator verification remain pending until run on macOS.

## Documentation

- [Product context](CONTEXT.md)
- [Prototype functions](docs/FUNCTIONS.md)
- [Implementation plan](docs/IMPLEMENTATION_PLAN.md)
- [Backend architecture](docs/BACKEND_ARCHITECTURE.md)
- [Architecture decisions](docs/adr/)
