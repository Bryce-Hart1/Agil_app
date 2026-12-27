import SwiftUI

// CLAUDE  Date 12/17/2026
// The "My Split" section at the top of the Build tab (science_based_programming.md 8.1 entry
// points). No splits yet: a short pitch and a button that opens the builder. An active split: its
// summary row (tap to edit), its muscle map, and "Change Split". Splits saved but none active:
// a nudge to pick one. The builder sheet itself is presented by PresetsListView (onSetUp), because
// a sheet attached inside a List section is unreliable.
struct MySplitSection: View {
    let onSetUp: () -> Void

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        Section {
            if let split = store.activeSplit {
                NavigationLink {
                    ExistingSplitEditor(splitID: split.id)
                } label: {
                    SplitListRow(split: split, isActive: false)
                }
                NavigationLink {
                    SplitAnalysisView(splitID: split.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Muscle Map", systemImage: "figure.arms.open")
                        Text(SplitAnalysis.summary(store.plannedFrequency(of: split)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .supportingTextFont()
                    }
                }
                NavigationLink {
                    SplitListView()
                } label: {
                    Label("Change Split", systemImage: "arrow.triangle.2.circlepath")
                }
            } else if store.splits.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Plan your week. Pick a cycle of workouts and see how often each muscle gets trained.")
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                    Button {
                        onSetUp()
                    } label: {
                        Label("Set Up My Split", systemImage: "calendar.badge.plus")
                            .fontWeight(.semibold)
                    }
                }
                .padding(.vertical, 4)
            } else {
                Text("No split is active.")
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
                NavigationLink {
                    SplitListView()
                } label: {
                    Label("Choose a Split", systemImage: "arrow.triangle.2.circlepath")
                }
            }
        } header: {
            Text("My Split")
        }
    }
}
