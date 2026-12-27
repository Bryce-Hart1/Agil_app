import SwiftUI

// CLAUDE  Date 12/17/2026
// The cycle editor (science_based_programming.md 8.1 step 3): a split's name, its days in order
// ("Day 1 · Push Day", "Day 4 · Rest"), and the live analysis underneath. Add, delete (never the
// last day) and drag days; tap one to pick a workout, mark rest, or build a new workout (the
// preset editor opens in a sheet, and the new preset is put on the day when it closes).
// `.new` edits a draft that only Save stores (and makes active); `.existing` edits a saved split
// live through AppStore.splitBinding, so there is nothing to save.
struct SplitEditorView: View {
    enum Mode {
        case new(onSave: () -> Void)
        case existing
    }

    @Binding var split: TrainingSplit
    let mode: Mode

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @State private var pickingDayID: UUID?
    // Set when the picker closes by choosing "Create a New Workout"; acted on in onDismiss so
    // the preset editor never tries to present while the picker is still on screen.
    @State private var createForDayID: UUID?
    @State private var creating: CreatedPreset?
    // What the preset editor sheet was opened for, kept after the sheet closes so onDismiss can
    // finish the job (sheet(item:) has already cleared `creating` by then).
    @State private var finishing: CreatedPreset?
    @State private var showingAnalysis = true
    @State private var analysisPresentation = SplitAnalysisPresentation()

    struct CreatedPreset: Identifiable {
        let dayID: UUID
        let presetID: UUID
        var id: UUID { presetID }
    }

    var body: some View {
        BodyMapScroller(token: analysisPresentation.scrollToken) {
            List {
                Section("Name") {
                    TextField("Split name", text: $split.name)
                }

                Section {
                    ForEach(Array(split.days.enumerated()), id: \.element.id) { pair in
                        Button {
                            pickingDayID = pair.element.id
                        } label: {
                            SplitDayRow(number: pair.offset + 1, day: pair.element)
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete(perform: deleteDays)
                    .onMove { split.days.move(fromOffsets: $0, toOffset: $1) }

                    Button {
                        addDay()
                    } label: {
                        Label("Add Day", systemImage: "plus.circle.fill")
                    }
                    .disabled(!split.canAddDay)
                } header: {
                    HStack {
                        Text("Cycle")
                        Spacer()
                        Text(split.cycleText)
                    }
                } footer: {
                    Text(split.canAddDay
                         ? "The cycle repeats forever. A 7-day cycle is a normal week."
                         : "A cycle can have up to \(TrainingSplit.dayRange.upperBound) days.")
                        .supportingTextFont()
                }

                Section {
                    DisclosureGroup(isExpanded: $showingAnalysis) {
                        SplitAnalysisContent(split: split, presentation: $analysisPresentation)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Muscle frequency")
                                .font(.headline)
                            Text(SplitAnalysis.summary(store.plannedFrequency(of: split)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .supportingTextFont()
                        }
                    }
                }

                footerSection
            }
        }
        .navigationTitle(split.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .themed(theme.current)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { EditButton() }
        }
        .sheet(item: $pickingDayID.asItem, onDismiss: pickerDismissed) { day in
            SplitDayPickerSheet(dayNumber: number(of: day.id),
                                currentPresetID: split.days.first { $0.id == day.id }?.presetId) { choice in
                choose(choice, for: day.id)
            }
        }
        .sheet(item: $creating, onDismiss: createdSheetDismissed) { created in
            NewPresetSheet(presetID: created.presetID)
        }
        .splitAnalysisSheets($analysisPresentation)
    }

    // MARK: Mode-specific actions

    @ViewBuilder private var footerSection: some View {
        switch mode {
        case .new(let onSave):
            Section {
                Button {
                    store.addSplit(split, activate: true)
                    onSave()
                } label: {
                    Text("Save and Use This Split")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSave)
                .listRowBackground(Color.clear)
            } footer: {
                if !canSave {
                    Text("Give at least one day a workout to save.")
                        .supportingTextFont()
                }
            }
        case .existing:
            Section {
                if store.activeSplitID == split.id {
                    Label("This is your active split", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(theme.current.accent)
                } else {
                    Button {
                        store.setActiveSplit(id: split.id)
                    } label: {
                        Label("Make This My Active Split", systemImage: "checkmark.circle")
                    }
                }
            }
        }
    }

    private var canSave: Bool {
        split.workoutDayCount(presets: store.presets) > 0
    }

    // MARK: Editing days

    private func addDay() {
        guard split.canAddDay else { return }
        let day = SplitDay()
        split.days.append(day)
        pickingDayID = day.id
    }

    /// Swipe or edit-mode delete. A cycle always keeps at least one day.
    private func deleteDays(at offsets: IndexSet) {
        guard split.days.count > offsets.count else { return }
        split.days.remove(atOffsets: offsets)
    }

    private func number(of dayID: UUID) -> Int {
        (split.days.firstIndex { $0.id == dayID } ?? 0) + 1
    }

    private func choose(_ choice: SplitDayPickerSheet.Choice, for dayID: UUID) {
        guard let index = split.days.firstIndex(where: { $0.id == dayID }) else { return }
        switch choice {
        case .rest:
            split.days[index].presetId = nil
        case .preset(let id):
            split.days[index].presetId = id
        case .createNew:
            createForDayID = dayID
        }
    }

    // MARK: New workout from a day

    private func pickerDismissed() {
        guard let dayID = createForDayID else { return }
        createForDayID = nil
        let preset = WorkoutPreset(name: "New Preset")
        store.addPreset(preset)
        let created = CreatedPreset(dayID: dayID, presetID: preset.id)
        finishing = created
        creating = created
    }

    // The editor may still be finishing its own "delete this copy" a turn after it closes
    // (see PresetsListView.recheckAfterEditing), so look once that has landed. A preset left
    // blank is never kept (WorkoutPreset.isBlank); otherwise it goes on the day it was made for.
    private func createdSheetDismissed() {
        guard let created = finishing else { return }
        finishing = nil
        DispatchQueue.main.async {
            guard let preset = store.preset(for: created.presetID) else { return }
            if preset.isBlank {
                store.deletePreset(id: preset.id)
                return
            }
            if let index = split.days.firstIndex(where: { $0.id == created.dayID }) {
                split.days[index].presetId = preset.id
            }
        }
    }
}

// MARK: - A day in the list

private struct SplitDayRow: View {
    let number: Int
    let day: SplitDay

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        let preset = day.preset(in: store.presets)
        HStack(spacing: 12) {
            Text("Day \(number)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 44, alignment: .leading)
            if let preset {
                PresetIconView(name: preset.symbolName, size: 22)
                    .foregroundStyle(theme.current.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name.isEmpty ? "Untitled Preset" : preset.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(liftCount(preset))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            } else if day.isMissingWorkout(in: store.presets) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Missing workout")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Deleted from your presets. Counts as rest until you pick another.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            } else {
                Image(systemName: "moon.zzz.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 28)
                Text("Rest day")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Choose a workout or rest for this day")
    }

    private func liftCount(_ preset: WorkoutPreset) -> String {
        let count = preset.items.count
        return count == 0 ? "No exercises yet" : "\(count) lift\(count == 1 ? "" : "s")"
    }
}

// MARK: - Picking what a day does

struct SplitDayPickerSheet: View {
    enum Choice {
        case rest
        case preset(UUID)
        case createNew
    }

    let dayNumber: Int
    let currentPresetID: UUID?
    let onChoose: (Choice) -> Void

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row(selected: currentPresetID == nil) {
                        Label("Rest day", systemImage: "moon.zzz.fill")
                    } action: {
                        pick(.rest)
                    }
                }
                Section {
                    if store.presets.isEmpty {
                        Text("You have no workouts yet. Create one below.")
                            .foregroundStyle(.secondary)
                            .supportingTextFont()
                    }
                    ForEach(store.presets) { preset in
                        row(selected: currentPresetID == preset.id) {
                            HStack(spacing: 12) {
                                PresetIconView(name: preset.symbolName, size: 22)
                                    .foregroundStyle(theme.current.accent)
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name.isEmpty ? "Untitled Preset" : preset.name)
                                        .foregroundStyle(.primary)
                                    Text(summary(preset))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .supportingTextFont()
                                }
                            }
                        } action: {
                            pick(.preset(preset.id))
                        }
                    }
                } header: {
                    Text("My workouts")
                }
                Section {
                    Button {
                        pick(.createNew)
                    } label: {
                        Label("Create a New Workout", systemImage: "plus.circle")
                    }
                }
            }
            .navigationTitle("Day \(dayNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .themed(theme.current)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func pick(_ choice: Choice) {
        onChoose(choice)
        dismiss()
    }

    private func row<Content: View>(selected: Bool, @ViewBuilder label: () -> Content,
                                    action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                label()
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(theme.current.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func summary(_ preset: WorkoutPreset) -> String {
        let count = preset.items.count
        if count == 0 { return "No exercises yet" }
        let names = preset.items.prefix(3).compactMap { store.exercise(for: $0.exerciseId)?.name }
        return names.joined(separator: ", ") + (count > 3 ? " +\(count - 3) more" : "")
    }
}

// MARK: - New workout sheet

/// The preset editor in its own sheet, with a Close button (a pushed editor has a back chevron).
/// The editor's "Finish Preset" dismisses it too; both routes end in the same onDismiss.
private struct NewPresetSheet: View {
    let presetID: UUID
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PresetEditorView(presetID: presetID)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                }
        }
    }
}

// MARK: - Optional UUID as a sheet item

private struct IDItem: Identifiable {
    let id: UUID
}

private extension Binding where Value == UUID? {
    /// Lets `.sheet(item:)` be driven by an optional id.
    var asItem: Binding<IDItem?> {
        Binding<IDItem?>(
            get: { wrappedValue.map(IDItem.init(id:)) },
            set: { wrappedValue = $0?.id }
        )
    }
}
