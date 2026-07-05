import SwiftUI
import UniformTypeIdentifiers

struct ExerciseLibraryScreen: View {
    @ObservedObject var state: ExerciseLibraryScreenState

    @State private var isShowingEditor = false
    @State private var isShowingMasterData = false
    @State private var isImportingIcon = false
    @State private var isImportingMedia = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Mode", selection: $state.mode) {
                        ForEach(ExercisePickerMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(state.selectionTitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Exercises") {
                    if state.exercises.isEmpty {
                        ContentUnavailableView(
                            "No Exercises Yet",
                            systemImage: "dumbbell",
                            description: Text("Create exercises here, then use add or replace flows from routines and workouts.")
                        )
                    } else {
                        ForEach(state.exercises) { exercise in
                            HStack(spacing: 12) {
                                Button {
                                    state.toggleSelection(for: exercise.id)
                                } label: {
                                    HStack(spacing: 12) {
                                        selectionGlyph(for: exercise.id)

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(exercise.name)
                                                .font(.body.weight(.medium))

                                            Text(metadataLine(for: exercise))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Button("Edit") {
                                    state.beginEditing(exercise)
                                    isShowingEditor = true
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
            .navigationTitle(state.title)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Master Data") {
                        isShowingMasterData = true
                    }

                    Button("New Exercise") {
                        state.beginCreateExercise()
                        isShowingEditor = true
                    }
                }
            }
            .sheet(isPresented: $isShowingEditor, onDismiss: { state.draft = nil }) {
                if let draftBinding = bindingForDraft() {
                    ExerciseEditorSheet(
                        draft: draftBinding,
                        muscles: state.snapshot.muscles,
                        equipment: state.snapshot.equipment,
                        onSave: state.saveDraft,
                        onImportIcon: { isImportingIcon = true },
                        onImportMedia: { isImportingMedia = true }
                    )
                    .presentationDetents([.large])
                }
            }
            .onChange(of: state.draft?.id) { _, newValue in
                if newValue == nil {
                    isShowingEditor = false
                }
            }
            .sheet(isPresented: $isShowingMasterData) {
                MasterDataEditorSheet(state: state)
                    .presentationDetents([.medium, .large])
            }
            .fileImporter(
                isPresented: $isImportingIcon,
                allowedContentTypes: [.image]
            ) { result in
                if case let .success(url) = result {
                    state.importIcon(from: url)
                }
            }
            .fileImporter(
                isPresented: $isImportingMedia,
                allowedContentTypes: [.image, .movie],
                allowsMultipleSelection: true
            ) { result in
                if case let .success(urls) = result {
                    state.importMedia(from: urls)
                }
            }
            .alert(
                "Merge Exercises?",
                isPresented: Binding(
                    get: { state.mergePrompt != nil },
                    set: { if !$0 { state.mergePrompt = nil } }
                ),
                presenting: state.mergePrompt
            ) { _ in
                Button("Merge", role: .destructive) {
                    state.confirmMerge()
                    isShowingEditor = false
                }
                Button("Cancel", role: .cancel) {}
            } message: { mergePrompt in
                Text("\(mergePrompt.sourceName) matches \(mergePrompt.targetName). Merge and keep the existing exercise icon and media?")
            }
            .alert(
                "Exercise Library",
                isPresented: Binding(
                    get: { state.errorMessage != nil },
                    set: { if !$0 { state.clearError() } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(state.errorMessage ?? "")
            }
        }
    }

    private func bindingForDraft() -> Binding<ExerciseEditorDraft>? {
        guard state.draft != nil else { return nil }
        return Binding(
            get: { state.draft ?? .new() },
            set: { state.draft = $0 }
        )
    }

    @ViewBuilder
    private func selectionGlyph(for exerciseID: UUID) -> some View {
        Image(systemName: state.isSelected(exerciseID) ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(state.isSelected(exerciseID) ? Color.accentColor : Color.secondary)
            .font(.title3)
    }

    private func metadataLine(for exercise: LibraryExercise) -> String {
        let primary = state.snapshot.muscles.first(where: { $0.id == exercise.primaryMuscleID })?.name ?? "Unknown"
        let equipment = state.snapshot.equipment.first(where: { $0.id == exercise.equipmentID })?.name ?? "Unknown"
        let secondaryNames = exercise.secondaryMuscleIDs.compactMap { id in
            state.snapshot.muscles.first(where: { $0.id == id })?.name
        }
        let secondarySuffix = secondaryNames.isEmpty ? "" : " • Secondary: \(secondaryNames.joined(separator: ", "))"
        return "\(primary) • \(equipment)\(secondarySuffix)"
    }
}

private struct ExerciseEditorSheet: View {
    @Binding var draft: ExerciseEditorDraft

    let muscles: [LibraryMuscle]
    let equipment: [LibraryEquipment]
    let onSave: () -> Void
    let onImportIcon: () -> Void
    let onImportMedia: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Identity") {
                    TextField("Exercise Name", text: $draft.name)

                    Picker("Primary Muscle", selection: $draft.primaryMuscleID) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(muscles) { muscle in
                            Text(muscle.name).tag(Optional(muscle.id))
                        }
                    }

                    Picker("Equipment", selection: $draft.equipmentID) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(equipment) { item in
                            Text(item.name).tag(Optional(item.id))
                        }
                    }
                }

                Section("Secondary Muscles") {
                    ForEach(muscles) { muscle in
                        Button {
                            if draft.secondaryMuscleIDs.contains(muscle.id) {
                                draft.secondaryMuscleIDs.removeAll(where: { $0 == muscle.id })
                            } else {
                                draft.secondaryMuscleIDs.append(muscle.id)
                            }
                        } label: {
                            HStack {
                                Text(muscle.name)
                                Spacer()
                                Image(systemName: draft.secondaryMuscleIDs.contains(muscle.id) ? "checkmark" : "")
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section("Exercise Icon") {
                    Text(draft.icon?.fileName ?? "No icon imported")
                        .foregroundStyle(draft.icon == nil ? .secondary : .primary)

                    Button("Import Icon", action: onImportIcon)
                }

                Section("Exercise Media") {
                    if draft.media.isEmpty {
                        Text("No media imported")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(draft.media) { asset in
                            Text(asset.fileName)
                        }
                    }

                    Button("Import Media", action: onImportMedia)
                }
            }
            .navigationTitle("Exercise Editor")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save", action: onSave)
                }
            }
        }
    }
}

private struct MasterDataEditorSheet: View {
    @ObservedObject var state: ExerciseLibraryScreenState

    @State private var newMuscleName = ""
    @State private var newEquipmentName = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Muscles") {
                    ForEach(state.snapshot.muscles) { muscle in
                        InlineRenameRow(
                            title: muscle.name,
                            onCommit: { state.renameMuscle(id: muscle.id, to: $0) }
                        )
                    }

                    HStack {
                        TextField("Add Muscle", text: $newMuscleName)
                        Button("Add") {
                            state.addMuscle(named: newMuscleName)
                            newMuscleName = ""
                        }
                    }
                }

                Section("Equipment") {
                    ForEach(state.snapshot.equipment) { item in
                        InlineRenameRow(
                            title: item.name,
                            onCommit: { state.renameEquipment(id: item.id, to: $0) }
                        )
                    }

                    HStack {
                        TextField("Add Equipment", text: $newEquipmentName)
                        Button("Add") {
                            state.addEquipment(named: newEquipmentName)
                            newEquipmentName = ""
                        }
                    }
                }
            }
            .navigationTitle("Master Data")
        }
    }
}

private struct InlineRenameRow: View {
    @State private var text: String

    let onCommit: (String) -> Void

    init(title: String, onCommit: @escaping (String) -> Void) {
        _text = State(initialValue: title)
        self.onCommit = onCommit
    }

    var body: some View {
        HStack {
            TextField("Name", text: $text)
            Button("Rename") {
                onCommit(text)
            }
        }
    }
}

#Preview {
    let store = InMemoryExerciseLibraryStore(snapshot: .preview)
    let domain = ExerciseLibraryDomain(store: store, assetStorage: ExerciseMediaFileStorage.preview)
    ExerciseLibraryScreen(state: ExerciseLibraryScreenState(domain: domain))
        .preferredColorScheme(.dark)
}
