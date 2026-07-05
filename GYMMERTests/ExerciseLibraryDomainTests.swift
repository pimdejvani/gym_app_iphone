import XCTest
@testable import GYMMER

final class ExerciseLibraryDomainTests: XCTestCase {
    func testCreateDuplicateReusesExistingExercise() throws {
        let fixture = makeFixture()
        let original = ExerciseEditorDraft(
            id: UUID(),
            name: "Cable Curl",
            primaryMuscleID: fixture.bicepsID,
            secondaryMuscleIDs: [fixture.forearmsID],
            equipmentID: fixture.cableID,
            icon: nil,
            media: []
        )

        _ = try fixture.domain.saveExercise(original)

        let duplicate = ExerciseEditorDraft(
            id: UUID(),
            name: " cable curl ",
            primaryMuscleID: fixture.bicepsID,
            secondaryMuscleIDs: [fixture.forearmsID],
            equipmentID: fixture.cableID,
            icon: nil,
            media: []
        )

        let result = try fixture.domain.saveExercise(duplicate)

        guard case let .reusedExisting(reused) = result else {
            return XCTFail("Expected existing exercise to be reused.")
        }

        XCTAssertEqual(reused.name, "Cable Curl")
        XCTAssertEqual(try fixture.domain.snapshot().exercises.count, 1)
    }

    func testSecondaryMuscleComparisonIgnoresOrder() throws {
        let fixture = makeFixture()
        let first = ExerciseEditorDraft(
            id: UUID(),
            name: "Row Variation",
            primaryMuscleID: fixture.latsID,
            secondaryMuscleIDs: [fixture.bicepsID, fixture.forearmsID],
            equipmentID: fixture.cableID,
            icon: nil,
            media: []
        )
        let second = ExerciseEditorDraft(
            id: UUID(),
            name: "Row Variation",
            primaryMuscleID: fixture.latsID,
            secondaryMuscleIDs: [fixture.forearmsID, fixture.bicepsID],
            equipmentID: fixture.cableID,
            icon: nil,
            media: []
        )

        _ = try fixture.domain.saveExercise(first)
        let result = try fixture.domain.saveExercise(second)

        guard case .reusedExisting = result else {
            return XCTFail("Expected reordered secondary muscles to match.")
        }
    }

    func testDuplicateNameWithDifferentClassificationIsBlocked() throws {
        let fixture = makeFixture()
        let first = ExerciseEditorDraft(
            id: UUID(),
            name: "Press",
            primaryMuscleID: fixture.chestID,
            secondaryMuscleIDs: [],
            equipmentID: fixture.dumbbellID,
            icon: nil,
            media: []
        )
        let second = ExerciseEditorDraft(
            id: UUID(),
            name: "Press",
            primaryMuscleID: fixture.frontDeltID,
            secondaryMuscleIDs: [],
            equipmentID: fixture.barbellID,
            icon: nil,
            media: []
        )

        _ = try fixture.domain.saveExercise(first)

        XCTAssertThrowsError(try fixture.domain.saveExercise(second)) { error in
            XCTAssertEqual(
                error as? ExerciseLibraryError,
                .duplicateNameWithDifferentClassification(existingExerciseName: "Press")
            )
        }
    }

    func testRenameToMatchingExerciseRequiresMergeAndKeepsExistingMedia() throws {
        let fixture = makeFixture()
        let source = ExerciseEditorDraft(
            id: UUID(),
            name: "Incline Press",
            primaryMuscleID: fixture.chestID,
            secondaryMuscleIDs: [fixture.frontDeltID],
            equipmentID: fixture.dumbbellID,
            icon: LibraryExerciseAsset(id: UUID(), fileName: "source.png", relativePath: "icons/source.png", kind: .icon),
            media: [LibraryExerciseAsset(id: UUID(), fileName: "source.mp4", relativePath: "media/source.mp4", kind: .mediaVideo)]
        )
        let target = ExerciseEditorDraft(
            id: UUID(),
            name: "Flat Press",
            primaryMuscleID: fixture.chestID,
            secondaryMuscleIDs: [fixture.frontDeltID],
            equipmentID: fixture.dumbbellID,
            icon: LibraryExerciseAsset(id: UUID(), fileName: "target.png", relativePath: "icons/target.png", kind: .icon),
            media: [LibraryExerciseAsset(id: UUID(), fileName: "target.mp4", relativePath: "media/target.mp4", kind: .mediaVideo)]
        )

        _ = try fixture.domain.saveExercise(source)
        _ = try fixture.domain.saveExercise(target)

        var renamedDraft = source
        renamedDraft.name = "Flat Press"

        let initialResult = try fixture.domain.saveExercise(renamedDraft)
        guard case let .mergeRequired(sourceExercise, targetExercise) = initialResult else {
            return XCTFail("Expected merge prompt.")
        }

        XCTAssertEqual(sourceExercise.id, source.id)
        XCTAssertEqual(targetExercise.icon?.fileName, "target.png")

        let mergedResult = try fixture.domain.saveExercise(renamedDraft, mergingInto: target.id)
        guard case let .updated(mergedExercise) = mergedResult else {
            return XCTFail("Expected merge confirmation to resolve to target exercise.")
        }

        XCTAssertEqual(mergedExercise.id, target.id)
        XCTAssertEqual(mergedExercise.icon?.fileName, "target.png")
        XCTAssertEqual(mergedExercise.media.first?.fileName, "target.mp4")
        XCTAssertEqual(try fixture.domain.snapshot().exercises.count, 1)
    }

    private func makeFixture() -> (
        domain: ExerciseLibraryDomain,
        latsID: UUID,
        chestID: UUID,
        bicepsID: UUID,
        forearmsID: UUID,
        frontDeltID: UUID,
        cableID: UUID,
        dumbbellID: UUID,
        barbellID: UUID
    ) {
        let snapshot = ExerciseLibrarySnapshot.prototypeSeed
        let store = InMemoryExerciseLibraryStore(snapshot: snapshot)
        let domain = ExerciseLibraryDomain(store: store, assetStorage: ExerciseMediaFileStorage.preview)
        return (
            domain,
            snapshot.muscles.first(where: { $0.name == "Lats" })!.id,
            snapshot.muscles.first(where: { $0.name == "Chest" })!.id,
            snapshot.muscles.first(where: { $0.name == "Biceps" })!.id,
            snapshot.muscles.first(where: { $0.name == "Forearms" })!.id,
            snapshot.muscles.first(where: { $0.name == "Front Delt" })!.id,
            snapshot.equipment.first(where: { $0.name == "Cable" })!.id,
            snapshot.equipment.first(where: { $0.name == "Dumbbell" })!.id,
            snapshot.equipment.first(where: { $0.name == "Barbell" })!.id
        )
    }
}
