# Gym App

This context defines the language for a single-user workout tracking app that runs offline and stores its data locally on the device.

## Language

**Routine**:
A saved workout plan that can be started repeatedly, such as Push1, Push2, or Pull1. A Routine defines which Exercises to do and how many Sets to start with, but it does not define planned weight or repetitions. Renaming a Routine updates how its history is labeled, while deleting a Routine does not delete completed Workout Session history from that Routine.
_Avoid_: Template, program, workout history

**Routine Group**:
A user-managed grouping for Routines, such as Push, Pull, Legs, or My Routines. Routine Groups organize the Workout screen but are not Workout Sessions, and each Routine belongs to one Routine Group. Routine Groups and Routines use user-defined ordering; the prototype uses move up and move down controls.
_Avoid_: Folder, category

**Workout Session**:
One actual workout performed by the user from either a Routine or an empty start. A Workout Session records what was done and contributes to future statistics without changing the source Routine; a session with no Completed Sets is not saved. Its workout date is the session start date, and its duration is elapsed time from start to finish, including time while the app is closed or in the background.
_Avoid_: Routine, plan

**Workout Session Name**:
An optional user-facing name for a specific Workout Session. It names the session itself and does not replace the Routine or Exercise identities used by history and statistics. The default name uses the Routine name, day, three-letter month, and 12-hour time with AM/PM without minutes; custom session names do not change when the Routine is renamed.
_Avoid_: Routine name, exercise name

**Active Workout Session**:
The unfinished Workout Session currently in progress. An Active Workout Session is preserved when the app closes and resumes when the app opens again, and only one Active Workout Session can exist at a time. Starting another Routine while one exists opens the existing Active Workout Session instead of creating a new one.
_Avoid_: Draft routine, unsaved history

**Discard Workout**:
The action that abandons the current Workout Session without saving any history. Discard Workout always requires confirmation.
_Avoid_: Finish, delete routine

**No Routine**:
A Workout Session started without a Routine. No Routine sessions do not provide Previous values for Routine-based sessions, but their Completed Sets are included in Max Volume and Max Weight when viewing all Routines.
_Avoid_: Custom Routine, unsaved routine

**Exercise**:
A movement that can be added to a Routine or Workout Session, with primary and secondary muscle information. Exercises may come from the app's initial local library or be created by the user, and both are managed the same way after setup; renaming an Exercise updates how its history is labeled. Exercise names are unique in the Exercise Library. Creating a duplicate Exercise with the same name, primary Muscle, secondary Muscles, and Equipment reuses the existing Exercise instead of creating a new one, while creating one with the same name but different Muscle or Equipment is blocked. Renaming an Exercise to an existing name is blocked unless the primary Muscle, secondary Muscles, and Equipment all match, with secondary Muscles compared without order, in which case the app asks whether to merge them; after merging, Previous uses the most recent completed history by time and Exercise Icon/Media come from the Exercise that was not being renamed.
_Avoid_: Move, drill

**Muscle**:
A master-data entry used to classify an Exercise as a primary or secondary muscle target. The app provides initial Muscles, and the user can add or rename more; Muscles used by Exercises are not deleted in the prototype.
_Avoid_: Body part, muscle text

**Equipment**:
A master-data entry used to classify the tool or machine used for an Exercise, such as Cable, Machine, Dumbbell, Barbell, or Bodyweight. The app provides initial Equipment entries, and the user can add or rename more; Equipment used by Exercises is not deleted in the prototype.
_Avoid_: Gear, apparatus text

**Exercise Icon**:
The thumbnail image used to represent an Exercise in lists and compact workout views. The Exercise Icon is stored separately from Exercise Media.
_Avoid_: Media, gallery image

**Exercise Media**:
An optional image or video attached to an Exercise as reference material. Exercise Media is separate from the Exercise Icon, is not part of workout history or statistics, and the model supports multiple media items per Exercise.
_Avoid_: Progress photo, workout video

**Exercise Menu**:
The three-dot menu on an Exercise in a Routine or Workout Session. It contains Exercise-level actions such as delete and replace; deleting an Exercise removes it and its Sets even if some Sets are Completed, but deleting an Exercise with Completed Sets requires confirmation. Replacing an Exercise keeps the existing Set count but loads Previous and statistics for the replacement Exercise. In a Workout Session, an Exercise with Completed Sets is not replaced; choosing another Exercise from that replace flow adds the chosen Exercise instead.
_Avoid_: Swipe delete, hidden actions

**Exercise Order**:
The sequence of Exercises in a Routine or Workout Session. The long-term interaction is press-and-hold reordering, while the prototype uses explicit move up and move down controls.
_Avoid_: Sort order

**Set**:
One planned or recorded effort for an Exercise. In a Routine, a Set only represents position and count; in a Workout Session, a Set records weight and repetitions.
_Avoid_: Round

**Add Set**:
The action that appends one Set to an Exercise in a Routine or Workout Session.
_Avoid_: Increase sets, plus set

**Rest Timer**:
The countdown used between Sets. Rest Timer values are adjusted in 15-second increments, may be configured on a Routine Exercise, and start automatically in a Workout Session when a Set is checked off. A Workout Session starts with the Routine's Rest Timer value; changing an Exercise's Rest Timer during the Workout Session overrides it for that whole Exercise in that session, and Exercises with no Routine Rest Timer start with no timer. Checking off another Set while a timer is running replaces the running timer with the latest Set's timer. When a Rest Timer finishes, the app vibrates when iOS allows it, and the timer remains based on real elapsed time even if the app is not open.
_Avoid_: Break timer, pause timer

**Completed Set**:
A Workout Session Set that the user has checked off as finished with both Weight and Repetitions filled in. Only Completed Sets are saved into workout history and used for Previous, Max Volume, and Max Weight; unfinished Sets are ignored when the Workout Session finishes.
_Avoid_: Filled set, visible set

**Weight**:
The load recorded for a Completed Set. Weight is measured in kilograms in the prototype, may include decimals, and may be zero.
_Avoid_: Pounds, load unit

**Repetitions**:
The count of completed movements in a Set. Repetitions are positive whole numbers.
_Avoid_: Rep decimals

**Previous**:
The most recent completed Workout Session result for the same Exercise, Routine, and Set position. Previous provides the starting weight and repetitions during a Workout Session.
_Avoid_: Target, plan

**Set Autofill**:
The starting Weight and Repetitions for a Workout Session Set. Set Autofill uses Previous for that Set position first, then falls back to the most recent Completed Set for the same Exercise in the current Workout Session; unfinished Sets are not used for autofill.
_Avoid_: Target weight, planned reps

**Max Volume**:
The highest recorded single-Set volume for an Exercise, calculated as weight multiplied by repetitions. If multiple Sets have the same volume, the heavier Set wins; if weight is also tied, higher repetitions win. Max Volume keeps the Routine where the record happened, and its Routine tag filters only the Max Volume view; a Routine with no matching history shows no record.
_Avoid_: Total volume, workload

**Max Weight**:
The highest recorded weight for an Exercise, shown with the highest repetitions achieved at that weight, including 0kg Exercises. Max Weight keeps the Routine where the record happened, and its Routine tag filters only the Max Weight view; a Routine with no matching history shows no record.
_Avoid_: One-rep max, personal record

**Exercise Stats Display**:
The Workout Session view of Max Volume and Max Weight for an Exercise. These stats are shown at the Exercise level, while Previous is shown per Set. In Routine-based Workout Sessions, each stat's Routine tag defaults to the current Routine even when that Routine has no record yet; in No Routine sessions, it defaults to All Routines. A stat's Routine tag opens a filter sheet containing only sources with history for that Exercise, plus All Routines and No Routine when applicable.
_Avoid_: Profile statistics, dashboard

**Exercise Library**:
The local collection of Exercises available inside the app. It includes built-in Exercises and user-created Exercises, and is opened from Add Exercise or Replace Exercise flows rather than a separate navigation tab. Add Exercise supports selecting multiple Exercises, while Replace Exercise selects one Exercise.
_Avoid_: Explore, catalog

**Add Exercise**:
The action that adds one or more Exercises from the Exercise Library into a Routine or Workout Session. Each added Exercise starts with one Set.
_Avoid_: Explore, import exercise
