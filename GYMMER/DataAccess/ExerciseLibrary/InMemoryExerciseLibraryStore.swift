import Foundation
import GRDB

final class InMemoryExerciseLibraryStore: ExerciseLibraryStore {
    private var snapshotStorage: ExerciseLibrarySnapshot

    init(snapshot: ExerciseLibrarySnapshot = .prototypeSeed) {
        snapshotStorage = snapshot
    }

    func loadSnapshot() throws -> ExerciseLibrarySnapshot {
        snapshotStorage
    }

    func saveSnapshot(_ snapshot: ExerciseLibrarySnapshot) throws {
        snapshotStorage = snapshot
    }
}

struct GRDBExerciseLibraryStore: ExerciseLibraryStore {
    let database: AppDatabase

    func loadSnapshot() throws -> ExerciseLibrarySnapshot {
        try database.read { db in
            let muscles = try MuscleRecord
                .order(Column("name"))
                .fetchAll(db)
                .map { LibraryMuscle(id: StableExerciseLibraryID.uuid(for: $0.id), name: $0.name) }
            let equipment = try EquipmentRecord
                .order(Column("name"))
                .fetchAll(db)
                .map { LibraryEquipment(id: StableExerciseLibraryID.uuid(for: $0.id), name: $0.name) }
            let exercises = try ExerciseRecord
                .order(Column("name"))
                .fetchAll(db)
                .map { exercise in
                    try makeExercise(db: db, exercise: exercise)
                }
            return ExerciseLibrarySnapshot(muscles: muscles, equipment: equipment, exercises: exercises)
        }
    }

    func saveSnapshot(_ snapshot: ExerciseLibrarySnapshot) throws {
        try database.write { db in
            for muscle in snapshot.muscles {
                if let id = StableExerciseLibraryID.databaseID(from: muscle.id),
                   var record = try MuscleRecord.fetchOne(db, key: id) {
                    record.name = muscle.name
                    try record.update(db)
                } else if try MuscleRecord.filter(Column("name") == muscle.name).fetchOne(db) == nil {
                    var record = MuscleRecord(id: nil, name: muscle.name)
                    try record.insert(db)
                }
            }

            for item in snapshot.equipment {
                if let id = StableExerciseLibraryID.databaseID(from: item.id),
                   var record = try EquipmentRecord.fetchOne(db, key: id) {
                    record.name = item.name
                    try record.update(db)
                } else if try EquipmentRecord.filter(Column("name") == item.name).fetchOne(db) == nil {
                    var record = EquipmentRecord(id: nil, name: item.name)
                    try record.insert(db)
                }
            }

            for exercise in snapshot.exercises {
                let now = Date()
                guard
                    let primaryMuscleId = StableExerciseLibraryID.databaseID(from: exercise.primaryMuscleID),
                    let equipmentId = StableExerciseLibraryID.databaseID(from: exercise.equipmentID)
                else {
                    continue
                }

                let exerciseId: Int64
                if let id = StableExerciseLibraryID.databaseID(from: exercise.id),
                   var record = try ExerciseRecord.fetchOne(db, key: id) {
                    record.name = exercise.name
                    record.primaryMuscleId = primaryMuscleId
                    record.equipmentId = equipmentId
                    record.iconFileName = exercise.icon?.relativePath
                    record.updatedAt = now
                    try record.update(db)
                    exerciseId = id
                    try ExerciseSecondaryMuscleRecord
                        .filter(Column("exerciseId") == id)
                        .deleteAll(db)
                    try ExerciseMediaRecord
                        .filter(Column("exerciseId") == id)
                        .deleteAll(db)
                } else if let existing = try ExerciseRecord
                    .filter(Column("name") == exercise.name)
                    .fetchOne(db), let id = existing.id {
                    exerciseId = id
                } else {
                    var record = ExerciseRecord(
                        id: nil,
                        name: exercise.name,
                        primaryMuscleId: primaryMuscleId,
                        equipmentId: equipmentId,
                        iconFileName: exercise.icon?.relativePath,
                        createdAt: now,
                        updatedAt: now
                    )
                    try record.insert(db)
                    exerciseId = record.id!
                }

                for (position, muscleID) in exercise.secondaryMuscleIDs.enumerated() {
                    guard let muscleId = StableExerciseLibraryID.databaseID(from: muscleID) else { continue }
                    let record = ExerciseSecondaryMuscleRecord(
                        exerciseId: exerciseId,
                        muscleId: muscleId,
                        position: position
                    )
                    let exists = try ExerciseSecondaryMuscleRecord
                        .filter(Column("exerciseId") == exerciseId && Column("muscleId") == muscleId)
                        .fetchCount(db) > 0
                    if !exists {
                        try record.insert(db)
                    }
                }

                for (position, asset) in exercise.media.enumerated() {
                    var record = ExerciseMediaRecord(
                        id: nil,
                        exerciseId: exerciseId,
                        fileName: asset.fileName,
                        relativePath: asset.relativePath,
                        kind: asset.kind,
                        position: position
                    )
                    try record.insert(db)
                }
            }
        }
    }

    private func makeExercise(db: Database, exercise: ExerciseRecord) throws -> LibraryExercise {
        let secondaryMuscles = try ExerciseSecondaryMuscleRecord
            .filter(Column("exerciseId") == exercise.id)
            .order(Column("position"))
            .fetchAll(db)
            .map { StableExerciseLibraryID.uuid(for: $0.muscleId) }
        let icon = exercise.iconFileName.map {
            LibraryExerciseAsset(
                id: UUID(),
                fileName: URL(fileURLWithPath: $0).lastPathComponent,
                relativePath: $0,
                kind: .icon
            )
        }
        let media = try ExerciseMediaRecord
            .filter(Column("exerciseId") == exercise.id)
            .order(Column("position"))
            .fetchAll(db)
            .map { media in
                LibraryExerciseAsset(
                    id: StableExerciseLibraryID.uuid(for: media.id),
                    fileName: media.fileName,
                    relativePath: media.relativePath,
                    kind: media.kind
                )
            }
        return LibraryExercise(
            id: StableExerciseLibraryID.uuid(for: exercise.id),
            name: exercise.name,
            primaryMuscleID: StableExerciseLibraryID.uuid(for: exercise.primaryMuscleId),
            secondaryMuscleIDs: secondaryMuscles,
            equipmentID: StableExerciseLibraryID.uuid(for: exercise.equipmentId),
            icon: icon,
            media: media
        )
    }
}

enum StableExerciseLibraryID {
    static func uuid(for databaseID: Int64?) -> UUID {
        guard let databaseID else { return UUID() }
        let suffix = String(format: "%012llX", databaseID)
        return UUID(uuidString: "00000000-0000-0000-0001-\(suffix)") ?? UUID()
    }

    static func databaseID(from uuid: UUID) -> Int64? {
        let value = uuid.uuidString.uppercased()
        guard value.hasPrefix("00000000-0000-0000-0001-") else {
            return nil
        }
        return Int64(value.suffix(12), radix: 16)
    }
}
