import Foundation
import XCTest
@testable import GYMMER

final class ExerciseMediaFileStorageTests: XCTestCase {
    func testImportCreatesAppOwnedCopy() throws {
        let fileManager = FileManager.default
        let tempRoot = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: tempRoot, withIntermediateDirectories: true)

        let sourceURL = tempRoot.appendingPathComponent("source.png")
        let originalData = Data("original-image".utf8)
        try originalData.write(to: sourceURL)

        let storageRoot = tempRoot.appendingPathComponent("AppOwned", isDirectory: true)
        let storage = ExerciseMediaFileStorage(baseURL: storageRoot, fileManager: fileManager)

        let asset = try storage.importAsset(from: sourceURL, exerciseID: UUID(), kind: .icon)
        try Data("mutated-source".utf8).write(to: sourceURL)

        let copiedURL = storageRoot.appendingPathComponent(asset.relativePath)
        let copiedData = try Data(contentsOf: copiedURL)

        XCTAssertNotEqual(copiedURL.path, sourceURL.path)
        XCTAssertEqual(copiedData, originalData)
    }
}
