import Foundation

struct ExerciseMediaFileStorage: ExerciseAssetStorage {
    let baseURL: URL
    let fileManager: FileManager

    init(baseURL: URL, fileManager: FileManager = .default) {
        self.baseURL = baseURL
        self.fileManager = fileManager
    }

    static func makeLive(fileManager: FileManager = .default) throws -> ExerciseMediaFileStorage {
        let applicationSupportURL = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let baseURL = applicationSupportURL
            .appendingPathComponent("GYMMER", isDirectory: true)
            .appendingPathComponent("ExerciseAssets", isDirectory: true)
        try fileManager.createDirectory(at: baseURL, withIntermediateDirectories: true, attributes: nil)
        return ExerciseMediaFileStorage(baseURL: baseURL, fileManager: fileManager)
    }

    static var preview: ExerciseMediaFileStorage {
        let baseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("GYMMERPreviewAssets", isDirectory: true)
        try? FileManager.default.createDirectory(at: baseURL, withIntermediateDirectories: true, attributes: nil)
        return ExerciseMediaFileStorage(baseURL: baseURL)
    }

    func importAsset(from sourceURL: URL, exerciseID: UUID, kind: LibraryExerciseAsset.Kind) throws -> LibraryExerciseAsset {
        let folderName = kind == .icon ? "icons" : "media"
        let exerciseFolderURL = baseURL
            .appendingPathComponent(folderName, isDirectory: true)
            .appendingPathComponent(exerciseID.uuidString, isDirectory: true)

        try fileManager.createDirectory(at: exerciseFolderURL, withIntermediateDirectories: true, attributes: nil)

        let fileExtension = sourceURL.pathExtension
        let stem = sourceURL.deletingPathExtension().lastPathComponent
        let sanitizedStem = stem.isEmpty ? "asset" : stem
        let fileName = "\(UUID().uuidString)-\(sanitizedStem)\(fileExtension.isEmpty ? "" : ".\(fileExtension)")"
        let destinationURL = exerciseFolderURL.appendingPathComponent(fileName, isDirectory: false)

        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        let basePath = baseURL.standardizedFileURL.path
        let destinationPath = destinationURL.standardizedFileURL.path
        let relativePath = destinationPath
            .replacingOccurrences(of: basePath, with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "\\/"))

        return LibraryExerciseAsset(
            id: UUID(),
            fileName: fileName,
            relativePath: relativePath,
            kind: kind
        )
    }
}
