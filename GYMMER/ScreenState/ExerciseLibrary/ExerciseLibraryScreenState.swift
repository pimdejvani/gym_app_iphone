import Combine
import Foundation

final class ExerciseLibraryScreenState: ObservableObject {
    @Published private(set) var snapshot: ExerciseLibrarySnapshot
    @Published var mode: ExercisePickerMode
    @Published var selectedExerciseIDs: Set<UUID>
    @Published var draft: ExerciseEditorDraft?
    @Published var errorMessage: String?
    @Published var mergePrompt: MergePrompt?

    init(domain: ExerciseLibraryDomain, mode: ExercisePickerMode = .add) {
        self.domain = domain
        self.mode = mode
        self.selectedExerciseIDs = []
        self.snapshot = (try? domain.snapshot()) ?? .prototypeSeed
    }

    struct MergePrompt: Identifiable {
        let sourceID: UUID
        let targetID: UUID
        let sourceName: String
        let targetName: String

        var id: UUID { sourceID }
    }

    let title = "Exercise Library"

    var exercises: [LibraryExercise] {
        snapshot.exercises.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var selectionTitle: String {
        switch mode {
        case .add:
            return selectedExerciseIDs.isEmpty ? "Select one or more exercises." : "\(selectedExerciseIDs.count) selected"
        case .replace:
            guard let selectedID = selectedExerciseIDs.first,
                  let exercise = snapshot.exercises.first(where: { $0.id == selectedID }) else {
                return "Choose one replacement exercise."
            }
            return "Replacing with \(exercise.name)"
        }
    }

    func reload() {
        snapshot = (try? domain.snapshot()) ?? snapshot
    }

    func toggleSelection(for exerciseID: UUID) {
        switch mode {
        case .add:
            if selectedExerciseIDs.contains(exerciseID) {
                selectedExerciseIDs.remove(exerciseID)
            } else {
                selectedExerciseIDs.insert(exerciseID)
            }
        case .replace:
            selectedExerciseIDs = selectedExerciseIDs == Set([exerciseID]) ? [] : Set([exerciseID])
        }
    }

    func isSelected(_ exerciseID: UUID) -> Bool {
        selectedExerciseIDs.contains(exerciseID)
    }

    func beginCreateExercise() {
        draft = ExerciseEditorDraft.new()
    }

    func beginEditing(_ exercise: LibraryExercise) {
        draft = ExerciseEditorDraft.fromExercise(exercise)
    }

    func saveDraft() {
        guard let draft else { return }

        do {
            let result = try domain.saveExercise(draft)
            switch result {
            case .mergeRequired(let source, let target):
                mergePrompt = MergePrompt(
                    sourceID: source.id,
                    targetID: target.id,
                    sourceName: source.name,
                    targetName: target.name
                )
            case .created, .updated, .reusedExisting:
                self.draft = nil
                reload()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func confirmMerge() {
        guard let mergePrompt, let currentDraft = draft else { return }

        do {
            _ = try domain.saveExercise(currentDraft, mergingInto: mergePrompt.targetID)
            draft = nil
            self.mergePrompt = nil
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func importIcon(from url: URL) {
        guard let draft else { return }

        do {
            self.draft = try domain.importIcon(from: url, draft: draft)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func importMedia(from urls: [URL]) {
        guard let draft else { return }

        do {
            self.draft = try domain.importMedia(from: urls, draft: draft)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addMuscle(named name: String) {
        do {
            _ = try domain.addMuscle(named: name)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func renameMuscle(id: UUID, to name: String) {
        do {
            _ = try domain.renameMuscle(id: id, to: name)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addEquipment(named name: String) {
        do {
            _ = try domain.addEquipment(named: name)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func renameEquipment(id: UUID, to name: String) {
        do {
            _ = try domain.renameEquipment(id: id, to: name)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearError() {
        errorMessage = nil
    }

    private let domain: ExerciseLibraryDomain
}
