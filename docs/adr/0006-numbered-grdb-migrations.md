# Numbered GRDB Migrations

The SQLite schema will be managed with GRDB DatabaseMigrator and numbered migrations from the start. The data model is expected to change during the prototype, and migrations let the app evolve local data without repeatedly resetting the database.
