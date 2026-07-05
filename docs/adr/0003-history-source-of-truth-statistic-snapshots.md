# History Source of Truth and Statistic Snapshots

Completed workout history is the source of truth. Statistic snapshot tables store derived cache data for fast reads, including Previous values by exercise, routine, and set position, plus exercise best stats per routine source and for All Routines. Saving completed history and updating snapshots happen in one database transaction; snapshots can also be deleted and rebuilt from history when schema changes or inconsistencies are detected.
