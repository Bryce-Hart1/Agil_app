import SwiftUI

// CLAUDE  Date 12/17/2026
// "Change split": every saved split, so an old one can be switched back to. Tap a row to edit it,
// swipe right to make it active, swipe left to delete (asks first). A warning dot marks a split
// with a day whose workout was deleted. Old splits are never removed unless the user deletes them.
struct SplitListView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @State private var showingBuilder = false
    @State private var pendingDelete: TrainingSplit?

    var body: some View {
        List {
            if store.splits.isEmpty {
                Section {
                    Text("No splits yet. Build one to plan your week and see how often each muscle is trained.")
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            } else {
                Section {
                    ForEach(store.splits) { split in
                        NavigationLink {
                            ExistingSplitEditor(splitID: split.id)
                        } label: {
                            SplitListRow(split: split, isActive: store.activeSplitID == split.id)
                        }
                        .swipeActions(edge: .leading) {
                            if store.activeSplitID != split.id {
                                Button {
                                    store.setActiveSplit(id: split.id)
                                } label: {
                                    Label("Use", systemImage: "checkmark.circle")
                                }
                                .tint(theme.current.accent)
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                pendingDelete = split
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                } footer: {
                    Text("Swipe right on a split to make it active. Splits you are not using are kept.")
                        .supportingTextFont()
                }
            }
            Section {
                Button {
                    showingBuilder = true
                } label: {
                    Label("New Split", systemImage: "plus.circle.fill")
                }
            }
        }
        .navigationTitle("My Splits")
        .navigationBarTitleDisplayMode(.inline)
        .themed(theme.current)
        .sheet(isPresented: $showingBuilder) {
            SplitBuilderFlow()
        }
        .alert("Delete Split?", isPresented: deleteBinding, presenting: pendingDelete) { split in
            Button("Delete", role: .destructive) { store.deleteSplit(id: split.id) }
            Button("Cancel", role: .cancel) {}
        } message: { split in
            Text("“\(split.displayName)” will be removed. Your workouts are kept." + (store.activeSplitID == split.id ? " No split will be active afterwards." : "") + " This can't be undone.")
        }
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })
    }
}

struct SplitListRow: View {
    let split: TrainingSplit
    let isActive: Bool

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(split.displayName)
                        .font(.headline)
                    if split.hasMissingWorkout(in: store.presets) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityLabel("A day is missing its workout")
                    }
                }
                Text(split.cycleText + dayNames)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .supportingTextFont()
            }
            Spacer()
            if isActive {
                Text("Active")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.current.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(theme.current.accent.opacity(0.15), in: Capsule())
            }
        }
    }

    /// " · Push Day, Full Body A", the distinct workouts in cycle order.
    private var dayNames: String {
        var names: [String] = []
        for day in split.days {
            guard let preset = day.preset(in: store.presets) else { continue }
            let name = preset.name.isEmpty ? "Untitled Preset" : preset.name
            if !names.contains(name) { names.append(name) }
        }
        return names.isEmpty ? "" : " · " + names.joined(separator: ", ")
    }
}

// MARK: - Editing a saved split

/// Resolves a saved split by id into the live binding the cycle editor edits, like
/// PresetEditorView does for presets.
struct ExistingSplitEditor: View {
    let splitID: UUID
    @EnvironmentObject private var store: AppStore

    var body: some View {
        if let binding = store.splitBinding(for: splitID) {
            SplitEditorView(split: binding, mode: .existing)
        } else {
            Text("This split no longer exists.")
                .foregroundStyle(.secondary)
        }
    }
}
