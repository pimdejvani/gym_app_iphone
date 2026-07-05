# Gym App Prototype Functions

This document summarizes the agreed prototype scope for the offline single-user iPhone workout tracker.

## Product Scope

The app is for one user only. It does not need login, followers, sharing, social features, or internet sync. Data is stored locally in the app.

The prototype app name is `GYMMER`.

The prototype focuses on:

- Workout screen
- Routine groups and routines
- Routine builder
- Active workout session
- Exercise library
- Previous values
- Exercise-level best stats
- Local history storage for future statistics

The prototype does not include:

- Profile page
- History page for end users
- Calendar
- Measures
- Dashboard graphs
- Muscle map visualization
- Cloud sync
- Social features
- Bottom navigation

## Startup And Workout Screen

The app opens directly to the Workout screen.

The Workout screen contains:

- Start Empty Workout
- New Routine
- Routine groups
- Routines inside each group
- Start Routine
- Routine menu for edit, rename, delete, and ordering actions

Routine groups organize routines such as Push, Pull, Legs, or My Routines. A routine belongs to one group. Routine groups and routines use user-defined ordering. The prototype uses move up and move down controls.

## Routine Builder

A routine is a reusable workout plan. It defines:

- Routine name
- Routine group
- Exercises
- Exercise order
- Starting set count per exercise
- Optional rest timer per exercise
- Optional exercise note

A routine does not define planned weight or planned reps.

Routine builder supports:

- Add exercise
- Replace exercise
- Delete exercise
- Move exercise up/down
- Add set
- Delete set with swipe-left and Delete
- Set rest timer in 15-second increments
- Save routine

Deleting a routine removes it from the Workout screen but does not delete completed workout history.

Renaming a routine updates how its existing history is labeled.

## Active Workout Session

A workout session starts from either:

- Start Empty Workout
- Start Routine

Workout sessions can have an optional user-facing session name. The session name belongs to that workout instance and does not replace routine or exercise identity. The default session name uses the routine name, day, three-letter month, and 12-hour time with AM/PM without minutes, such as `Push1 5 Jul 2 PM`. Custom session names do not change when the routine is renamed because the routine tag is stored separately. In the prototype, the session name can be edited while the workout is active; editing completed history names is not included because there is no history UI yet.

Only one active workout session can exist at a time. If the user starts another workout while one is active, the app opens the existing active session instead.

Active sessions persist when the app closes and resume when the app opens again. Duration is elapsed time from start to finish, including time in background or while the app is closed. The workout date is the session start date.

Active workout session drafts are stored in SQLite, not in UserDefaults or a separate draft file. Active draft tables are separate from completed history tables. When the user finishes a workout, completed sets are written into immutable history tables and snapshot tables are updated in the same transaction.

Finish behavior:

- Finish does not require confirmation.
- Only completed sets are saved.
- Uncompleted sets are ignored.
- If no completed sets exist, no session is saved.

Discard behavior:

- Discard Workout always requires confirmation.
- Confirmed discard saves nothing.

## Workout Session Editing

During a workout session:

- KG and reps can be edited.
- Sets can be added.
- Sets can be deleted with swipe-left and Delete.
- Exercise menu supports delete, replace, move up, and move down.
- Future interaction may use press-and-hold drag reordering, but prototype uses move buttons.

Delete exercise behavior:

- Exercise can be deleted even if it has completed sets.
- If it has completed sets, confirmation is required.
- Deleted exercise data is not saved when the session finishes.

Replace exercise behavior:

- If the exercise has no completed sets, replace keeps the existing set count and loads data for the new exercise.
- If the exercise has completed sets, choosing another exercise from replace flow adds the new exercise instead of replacing the old one.

## Completed Sets

A set becomes completed only when the user checks it off.

To complete a set:

- KG must be filled.
- Reps must be filled.
- KG can be 0.
- KG can include decimals.
- Reps must be a positive whole number.

Only completed sets are saved into history and used for:

- Previous
- Max Volume
- Max Weight
- Future statistics

## Previous And Autofill

Previous is the most recent completed result for:

- Same exercise
- Same routine
- Same set position

Previous does not fall back to another routine.

No Routine workouts do not provide Previous values to routine-based workouts.

Set autofill uses:

1. Previous for the same set position.
2. If no Previous exists, the most recent completed set for the same exercise in the current workout session.
3. If neither exists, blank values.

Uncompleted sets are never used for autofill.

## No Routine Workouts

Start Empty Workout creates a No Routine workout.

No Routine workouts:

- Start with blank KG/Reps.
- Do not use Previous.
- Are included in Max Volume and Max Weight when viewing All Routines.
- Can be selected as a stats filter only when history exists for that exercise.

## Rest Timer

Rest timer values change in 15-second increments.

For routine-based workouts:

- The session starts with the rest timer configured in the routine.
- If the routine exercise has no rest timer, the session starts with no timer for that exercise.
- Changing a rest timer in the workout session applies to that whole exercise in that session only.
- Changing a rest timer during a session does not update the routine.

When a set is checked off:

- If the exercise has a timer, it starts automatically.
- If another set is checked while a timer is running, the old timer is replaced by the latest set's timer.
- If the latest set has no timer, the running timer stops and no new timer starts.

When the timer finishes:

- The app vibrates when iOS allows it.
- If the app is open, use in-app haptic feedback.
- If the app is in background and notifications are allowed, use a local notification.
- If notifications are disabled and the app is in background, the timer still follows real elapsed time but cannot guarantee vibration.

## Exercise Stats Display

Each exercise in a workout session shows:

- Previous per set
- Max Volume at exercise level
- Max Weight at exercise level

Max Volume:

- Calculated as KG * reps for one completed set.
- Tie-breaker 1: higher volume.
- Tie-breaker 2: higher weight.
- Tie-breaker 3: higher reps.

Max Weight:

- Highest weight for the exercise.
- If weight ties, show highest reps at that weight.
- 0kg exercises still show Max Weight as 0kg x reps.

Each stat has its own routine filter tag.

Default stat filters:

- Routine-based workout: current routine, even if no record exists yet.
- No Routine workout: All Routines.

Filter sheet:

- Opens when tapping the stat's routine tag.
- Shows only sources with history for that exercise.
- Includes All Routines when history exists.
- Includes No Routine when No Routine history exists.
- Each stat filter is independent.

## Exercise Library

The Exercise Library is opened from:

- Add Exercise
- Replace Exercise

There is no separate navigation tab for the library in the prototype.

Add Exercise:

- Multi-select.
- Adds one or more exercises.
- Each added exercise starts with one set.

Replace Exercise:

- Single-select.

Exercise fields:

- Name
- Primary muscle
- Secondary muscles
- Equipment
- Exercise icon
- Exercise media

Exercise icon:

- Thumbnail used in lists and compact workout views.
- Stored separately from exercise media.
- Prototype imports from Photos/Files into the app's own storage.

Exercise media:

- Images or videos used as reference material.
- Supports multiple media items per exercise.
- Prototype imports from Photos/Files into the app's own storage.

Imported icon and media files are app-owned copies. The app does not keep live references to the user's Photos/Gallery items. Compression is not included in the prototype and can be added later as a storage optimization.

Camera capture is not included in the prototype.

## Master Data

Muscles and equipment are master data.

Muscles:

- Initial values are provided by the app.
- User can add muscles.
- User can rename muscles.
- Muscles used by exercises are not deleted in the prototype.

Equipment:

- Initial values are provided by the app.
- User can add equipment.
- User can rename equipment.
- Equipment used by exercises is not deleted in the prototype.

Initial muscle seed data:

- Lats
- Traps
- Rhomboids
- Front Delt
- Side Delt
- Rear Delt
- Chest
- Biceps
- Forearms

Initial equipment seed data:

- Bodyweight
- Dumbbell
- Cable
- Smith Machine
- Machine
- Barbell

Initial exercise seed data is not included in the prototype.

## Exercise Identity And Merge Rules

Built-in exercises and user-created exercises are managed the same way after setup.

Exercise names are unique.

Creating an exercise:

- Same name + same primary muscle + same secondary muscles + same equipment: reuse existing exercise.
- Same name + different muscle/equipment: block creation.

Renaming an exercise:

- Unique new name: allow rename.
- Existing name + same primary muscle + same secondary muscles + same equipment: ask whether to merge.
- Existing name + different muscle/equipment: block rename.

Secondary muscles are compared without order.

Merging exercises:

- History from both exercises becomes one exercise history.
- Routines using either exercise now use the merged exercise.
- Previous uses the latest completed history by time.
- Max Volume and Max Weight use merged history.
- Exercise icon and media come from the exercise that was not being renamed.

Deleting exercises:

- Exercises used in history or routines are not deleted in the prototype.

## Local Data

The app stores data locally.

The prototype does not include backup, restore, export, import, or cloud sync.

Completed history stores foreign keys to routine and exercise records where those entities still exist. Rename behavior follows the current routine or exercise name. Deleted routines still need enough fallback display data for old statistic tags.

The data model should separate:

- Master data and statistic snapshots used for fast reads.
- Full workout history used as the source record.

The full workout history is the source of truth. Statistic snapshots are derived cache tables that can be deleted and rebuilt from history when needed. Snapshots include Previous values and exercise best stats. Best stat snapshots are stored per exercise plus routine source, including No Routine, and per exercise for All Routines. Snapshots are updated incrementally when a workout session finishes. Saving completed history and updating snapshots happen in one database transaction. The goal is to avoid recalculating all statistics from full history every time the workout screen opens, while still keeping full history authoritative.

## Technical Topics To Decide Next

Decided technical defaults:

- Native SwiftUI iOS app.
- Minimum iOS target: iOS 26.
- App name: GYMMER.
- Prototype visual mode: dark mode first.
- Prototype UI language: English.
- Local database: SQLite with GRDB.

The next technical discussion should decide:

- Exact data model tables/entities.
- How statistic snapshots are updated.
- Whether snapshots are rebuildable from history.
- Media storage strategy.
- Local notification permission flow.
- Prototype screen architecture.
