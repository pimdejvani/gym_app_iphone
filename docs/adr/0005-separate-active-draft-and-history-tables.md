# Separate Active Draft and History Tables

Active workout sessions will be stored in SQLite draft tables separate from completed history tables. Draft data changes frequently while the user works out, while completed history should be immutable source records written at Finish Workout and used to update statistic snapshots in the same transaction.
