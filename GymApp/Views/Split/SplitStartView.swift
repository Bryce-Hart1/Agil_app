import SwiftUI

// CLAUDE  Date 12/17/2026
// Step 1 of the split builder: start from a premade split or from a blank cycle. Picking one hands a DRAFT to the cycle editor;
// nothing is saved until the editor's Save. Picking a premade split installs any premade
// workout the library lacks (AppStore.draftSplit), and those stay in the library if the user
// backs out, as ordinary presets.
struct SplitStartView: View {
    let onPick: (TrainingSplit) -> Void

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        List {
            Section {
                ForEach(PremadeSplits.all) { premade in
                    Button {
                        onPick(store.draftSplit(from: premade))
                    } label: {
                        premadeRow(premade)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Premade splits")
            } footer: {
                Text("You can change any day after you pick one.")
                    .supportingTextFont()
            }

            Section {
                Button {
                    onPick(Self.blankSplit())
                } label: {
                    Label("Start Blank", systemImage: "square.and.pencil")
                }
            } footer: {
                Text("A blank cycle starts as a 7-day week of rest days. Add, remove and fill days yourself.")
                    .supportingTextFont()
            }
        }
        .navigationTitle("Start From")
        .navigationBarTitleDisplayMode(.inline)
        .themed(theme.current)
    }

    private func premadeRow(_ premade: PremadeSplit) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(premade.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(premade.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
                Text("\(premade.cycleLength)-day cycle · \(SplitAnalysis.workoutsPerWeekText(premade.workoutsPerWeek))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    /// A normal week of seven rest days, ready to fill in.
    static func blankSplit() -> TrainingSplit {
        TrainingSplit(name: TrainingSplit.defaultName, days: (0..<7).map { _ in SplitDay() })
    }
}
