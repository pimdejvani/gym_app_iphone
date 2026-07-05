import Foundation

struct LibraryMuscle: Identifiable, Equatable {
    let id: UUID
    var name: String
}

struct LibraryEquipment: Identifiable, Equatable {
    let id: UUID
    var name: String
}

struct LibraryExerciseAsset: Identifiable, Equatable {
    enum Kind: String, Equatable {
        case icon
        case mediaImage
        case mediaVideo
    }

    let id: UUID
    let fileName: String
    let relativePath: String
    let kind: Kind
}

struct LibraryExercise: Identifiable, Equatable {
    let id: UUID
    var name: String
    var primaryMuscleID: UUID
    var secondaryMuscleIDs: [UUID]
    var equipmentID: UUID
    var icon: LibraryExerciseAsset?
    var media: [LibraryExerciseAsset]
}

struct ExerciseLibrarySnapshot: Equatable {
    var muscles: [LibraryMuscle]
    var equipment: [LibraryEquipment]
    var exercises: [LibraryExercise]

    static var prototypeSeed: ExerciseLibrarySnapshot {
        ExerciseLibrarySnapshot(
            muscles: [
                "Lats",
                "Traps",
                "Rhomboids",
                "Front Delt",
                "Side Delt",
                "Rear Delt",
                "Chest",
                "Biceps",
                "Forearms"
            ].map { LibraryMuscle(id: UUID(), name: $0) },
            equipment: [
                "Bodyweight",
                "Dumbbell",
                "Cable",
                "Smith Machine",
                "Machine",
                "Barbell"
            ].map { LibraryEquipment(id: UUID(), name: $0) },
            exercises: []
        )
    }

    static var preview: ExerciseLibrarySnapshot {
        var snapshot = ExerciseLibrarySnapshot.prototypeSeed
        guard
            let chest = snapshot.muscles.first(where: { $0.name == "Chest" })?.id,
            let frontDelt = snapshot.muscles.first(where: { $0.name == "Front Delt" })?.id,
            let biceps = snapshot.muscles.first(where: { $0.name == "Biceps" })?.id,
            let dumbbell = snapshot.equipment.first(where: { $0.name == "Dumbbell" })?.id,
            let cable = snapshot.equipment.first(where: { $0.name == "Cable" })?.id
        else {
            return snapshot
        }

        snapshot.exercises = [
            LibraryExercise(
                id: UUID(),
                name: "Incline Dumbbell Press",
                primaryMuscleID: chest,
                secondaryMuscleIDs: [frontDelt],
                equipmentID: dumbbell,
                icon: nil,
                media: []
            ),
            LibraryExercise(
                id: UUID(),
                name: "Cable Curl",
                primaryMuscleID: biceps,
                secondaryMuscleIDs: [],
                equipmentID: cable,
                icon: nil,
                media: []
            )
        ]

        return snapshot
    }
}

struct ExerciseEditorDraft: Identifiable, Equatable {
    var id: UUID
    var name: String
    var primaryMuscleID: UUID?
    var secondaryMuscleIDs: [UUID]
    var equipmentID: UUID?
    var icon: LibraryExerciseAsset?
    var media: [LibraryExerciseAsset]

    static func new() -> ExerciseEditorDraft {
        ExerciseEditorDraft(
            id: UUID(),
            name: "",
            primaryMuscleID: nil,
            secondaryMuscleIDs: [],
            equipmentID: nil,
            icon: nil,
            media: []
        )
    }

    static func fromExercise(_ exercise: LibraryExercise) -> ExerciseEditorDraft {
        ExerciseEditorDraft(
            id: exercise.id,
            name: exercise.name,
            primaryMuscleID: exercise.primaryMuscleID,
            secondaryMuscleIDs: exercise.secondaryMuscleIDs,
            equipmentID: exercise.equipmentID,
            icon: exercise.icon,
            media: exercise.media
        )
    }
}

enum ExercisePickerMode: String, CaseIterable, Identifiable {
    case add
    case replace

    var id: String { rawValue }

    var title: String {
        switch self {
        case .add:
            return "Add Exercise"
        case .replace:
            return "Replace Exercise"
        }
    }

    var selectionSummary: String {
        switch self {
        case .add:
            return "Multi-select"
        case .replace:
            return "Single-select"
        }
    }
}

enum ExerciseLibraryError: LocalizedError, Equatable {
    case missingName
    case missingPrimaryMuscle
    case missingEquipment
    case duplicateNameWithDifferentClassification(existingExerciseName: String)
    case duplicateMasterDataName(String)
    case missingExercise(UUID)

    var errorDescription: String? {
        switch self {
        case .missingName:
            return "Exercise name is required."
        case .missingPrimaryMuscle:
            return "Choose a primary muscle."
        case .missingEquipment:
            return "Choose equipment."
        case .duplicateNameWithDifferentClassification(let name):
            return "\(name) already exists with different muscle or equipment."
        case .duplicateMasterDataName(let name):
            return "\(name) already exists."
        case .missingExercise:
            return "The exercise could not be found."
        }
    }
}

enum ExerciseSaveResult: Equatable {
    case created(LibraryExercise)
    case updated(LibraryExercise)
    case reusedExisting(LibraryExercise)
    case mergeRequired(source: LibraryExercise, target: LibraryExercise)

    var exercise: LibraryExercise {
        switch self {
        case .created(let exercise), .updated(let exercise), .reusedExisting(let exercise):
            return exercise
        case .mergeRequired(_, let target):
            return target
        }
    }
}

protocol ExerciseLibraryStore {
    func loadSnapshot() throws -> ExerciseLibrarySnapshot
    func saveSnapshot(_ snapshot: ExerciseLibrarySnapshot) throws
}

protocol ExerciseAssetStorage {
    func importAsset(from sourceURL: URL, exerciseID: UUID, kind: LibraryExerciseAsset.Kind) throws -> LibraryExerciseAsset
}

final class ExerciseLibraryDomain {
    private let store: ExerciseLibraryStore
    private let assetStorage: ExerciseAssetStorage

    init(store: ExerciseLibraryStore, assetStorage: ExerciseAssetStorage) {
        self.store = store
        self.assetStorage = assetStorage
    }

    func snapshot() throws -> ExerciseLibrarySnapshot {
        try store.loadSnapshot()
    }

    @discardableResult
    func addMuscle(named name: String) throws -> LibraryMuscle {
        var snapshot = try store.loadSnapshot()
        let normalizedName = normalize(name)
        guard !normalizedName.isEmpty else {
            throw ExerciseLibraryError.duplicateMasterDataName("Muscle")
        }
        guard !snapshot.muscles.contains(where: { normalize($0.name) == normalizedName }) else {
            throw ExerciseLibraryError.duplicateMasterDataName(name.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        let muscle = LibraryMuscle(id: UUID(), name: trimmed(name))
        snapshot.muscles.append(muscle)
        try store.saveSnapshot(snapshot)
        return muscle
    }

    @discardableResult
    func renameMuscle(id: UUID, to name: String) throws -> LibraryMuscle {
        var snapshot = try store.loadSnapshot()
        let normalizedName = normalize(name)
        guard !snapshot.muscles.contains(where: { $0.id != id && normalize($0.name) == normalizedName }) else {
            throw ExerciseLibraryError.duplicateMasterDataName(name.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        guard let index = snapshot.muscles.firstIndex(where: { $0.id == id }) else {
            throw ExerciseLibraryError.duplicateMasterDataName("Muscle")
        }
        snapshot.muscles[index].name = trimmed(name)
        try store.saveSnapshot(snapshot)
        return snapshot.muscles[index]
    }

    @discardableResult
    func addEquipment(named name: String) throws -> LibraryEquipment {
        var snapshot = try store.loadSnapshot()
        let normalizedName = normalize(name)
        guard !normalizedName.isEmpty else {
            throw ExerciseLibraryError.duplicateMasterDataName("Equipment")
        }
        guard !snapshot.equipment.contains(where: { normalize($0.name) == normalizedName }) else {
            throw ExerciseLibraryError.duplicateMasterDataName(name.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        let equipment = LibraryEquipment(id: UUID(), name: trimmed(name))
        snapshot.equipment.append(equipment)
        try store.saveSnapshot(snapshot)
        return equipment
    }

    @discardableResult
    func renameEquipment(id: UUID, to name: String) throws -> LibraryEquipment {
        var snapshot = try store.loadSnapshot()
        let normalizedName = normalize(name)
        guard !snapshot.equipment.contains(where: { $0.id != id && normalize($0.name) == normalizedName }) else {
            throw ExerciseLibraryError.duplicateMasterDataName(name.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        guard let index = snapshot.equipment.firstIndex(where: { $0.id == id }) else {
            throw ExerciseLibraryError.duplicateMasterDataName("Equipment")
        }
        snapshot.equipment[index].name = trimmed(name)
        try store.saveSnapshot(snapshot)
        return snapshot.equipment[index]
    }

    func importIcon(from sourceURL: URL, draft: ExerciseEditorDraft) throws -> ExerciseEditorDraft {
        var nextDraft = draft
        nextDraft.icon = try assetStorage.importAsset(from: sourceURL, exerciseID: draft.id, kind: .icon)
        return nextDraft
    }

    func importMedia(from sourceURLs: [URL], draft: ExerciseEditorDraft) throws -> ExerciseEditorDraft {
        var nextDraft = draft
        let importedAssets = try sourceURLs.map { sourceURL in
            try assetStorage.importAsset(
                from: sourceURL,
                exerciseID: draft.id,
                kind: inferredKind(for: sourceURL)
            )
        }
        nextDraft.media.append(contentsOf: importedAssets)
        return nextDraft
    }

    func saveExercise(_ draft: ExerciseEditorDraft, mergingInto targetID: UUID? = nil) throws -> ExerciseSaveResult {
        let validatedDraft = try validate(draft)
        var snapshot = try store.loadSnapshot()
        let fingerprint = fingerprint(for: validatedDraft)

        if let existingIndex = snapshot.exercises.firstIndex(where: { $0.id == validatedDraft.id }) {
            let conflictingIndex = snapshot.exercises.firstIndex {
                $0.id != validatedDraft.id && normalize($0.name) == fingerprint.normalizedName
            }

            if let conflictingIndex {
                let conflictingExercise = snapshot.exercises[conflictingIndex]
                if fingerprint.matches(exercise: conflictingExercise) {
                    if targetID == conflictingExercise.id {
                        snapshot.exercises.remove(at: existingIndex)
                        try store.saveSnapshot(snapshot)
                        return .updated(conflictingExercise)
                    }

                    return .mergeRequired(
                        source: snapshot.exercises[existingIndex],
                        target: conflictingExercise
                    )
                }

                throw ExerciseLibraryError.duplicateNameWithDifferentClassification(
                    existingExerciseName: conflictingExercise.name
                )
            }

            let exercise = LibraryExercise(
                id: validatedDraft.id,
                name: trimmed(validatedDraft.name),
                primaryMuscleID: validatedDraft.primaryMuscleID!,
                secondaryMuscleIDs: validatedDraft.secondaryMuscleIDs,
                equipmentID: validatedDraft.equipmentID!,
                icon: validatedDraft.icon,
                media: validatedDraft.media
            )
            snapshot.exercises[existingIndex] = exercise
            try store.saveSnapshot(snapshot)
            return .updated(exercise)
        }

        if let duplicate = snapshot.exercises.first(where: { normalize($0.name) == fingerprint.normalizedName }) {
            if fingerprint.matches(exercise: duplicate) {
                return .reusedExisting(duplicate)
            }

            throw ExerciseLibraryError.duplicateNameWithDifferentClassification(existingExerciseName: duplicate.name)
        }

        let created = LibraryExercise(
            id: validatedDraft.id,
            name: trimmed(validatedDraft.name),
            primaryMuscleID: validatedDraft.primaryMuscleID!,
            secondaryMuscleIDs: validatedDraft.secondaryMuscleIDs,
            equipmentID: validatedDraft.equipmentID!,
            icon: validatedDraft.icon,
            media: validatedDraft.media
        )
        snapshot.exercises.append(created)
        try store.saveSnapshot(snapshot)
        return .created(created)
    }

    private func validate(_ draft: ExerciseEditorDraft) throws -> ExerciseEditorDraft {
        guard !trimmed(draft.name).isEmpty else {
            throw ExerciseLibraryError.missingName
        }
        guard draft.primaryMuscleID != nil else {
            throw ExerciseLibraryError.missingPrimaryMuscle
        }
        guard draft.equipmentID != nil else {
            throw ExerciseLibraryError.missingEquipment
        }
        return draft
    }

    private func inferredKind(for url: URL) -> LibraryExerciseAsset.Kind {
        let lowercasedExtension = url.pathExtension.lowercased()
        let videoExtensions = ["mov", "mp4", "m4v", "avi"]
        return videoExtensions.contains(lowercasedExtension) ? .mediaVideo : .mediaImage
    }

    private func fingerprint(for draft: ExerciseEditorDraft) -> ExerciseFingerprint {
        ExerciseFingerprint(
            normalizedName: normalize(draft.name),
            primaryMuscleID: draft.primaryMuscleID!,
            secondaryMuscleIDs: Set(draft.secondaryMuscleIDs),
            equipmentID: draft.equipmentID!
        )
    }

    private func normalize(_ value: String) -> String {
        trimmed(value).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    private func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct ExerciseFingerprint: Equatable {
    let normalizedName: String
    let primaryMuscleID: UUID
    let secondaryMuscleIDs: Set<UUID>
    let equipmentID: UUID

    func matches(exercise: LibraryExercise) -> Bool {
        normalizedName == exercise.name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) &&
        primaryMuscleID == exercise.primaryMuscleID &&
        secondaryMuscleIDs == Set(exercise.secondaryMuscleIDs) &&
        equipmentID == exercise.equipmentID
    }
}
