import SwiftUI

// CLAUDE  Date 12/17/2026
// The split builder's analysis (science_based_programming.md 8.1 step 4): the body map colored
// by planned weekly frequency, every muscle zone listed worst first on a bar in its band color, and the lifts
// that have no muscle mapping. It reads the split passed in, so the cycle editor (which edits a
// draft) and the saved-split screen below both stay live. Flags only (D5): numbers and the
// target, never a lift to add, and no button that edits the split.
//
// CLAUDE  Date 12/17/2026
// The content only SETS `presentation`; the host screen applies `.splitAnalysisSheets` outside
// any List row, because a sheet attached inside a row that re-renders (this one does, live) can
// be dropped while it is open.
struct SplitAnalysisPresentation {
    var zone: MuscleZone?
    var exercise: Exercise?
    var showingWhy = false
}

struct SplitAnalysisContent: View {
    let split: TrainingSplit
    @Binding var presentation: SplitAnalysisPresentation
    var maxMapHeight: CGFloat = 340

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @State private var face: BodyFace = .front

    private var selected: Binding<MuscleZone?> {
        Binding(get: { presentation.zone }, set: { presentation.zone = $0 })
    }

    var body: some View {
        let frequencies = store.plannedFrequency(of: split)
        let unmapped = SplitAnalysis.unmappedLifts(in: split, presets: store.presets, exercises: store.exercises)
        return VStack(alignment: .leading, spacing: 14) {
            Text(SplitAnalysis.subtitle(split: split, presets: store.presets))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .supportingTextFont()

            BodyMapView(values: frequencies, face: $face, selected: selected, maxMapHeight: maxMapHeight)

            VStack(spacing: 6) {
                ForEach(SplitAnalysis.worstFirst(frequencies), id: \.zone) { entry in
                    ZoneFrequencyRow(zone: entry.zone, frequency: entry.frequency) {
                        presentation.zone = entry.zone
                    }
                }
            }

            if !unmapped.isEmpty {
                unmappedSection(unmapped)
            }

            Button {
                presentation.showingWhy = true
            } label: {
                Label("Why twice a week?", systemImage: "questionmark.circle")
                    .font(.footnote)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.current.accent)
        }
    }

    // MARK: Unmapped lifts

    private func unmappedSection(_ lifts: [UnmappedLift]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Not mapped")
                .font(.headline)
            Text("These lifts have no muscle mapping, so they add nothing to the numbers above.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .supportingTextFont()
            ForEach(lifts) { lift in
                Button {
                    presentation.exercise = lift.exercise
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lift.exercise.name)
                                .foregroundStyle(.primary)
                            Text("Not mapped · \(lift.workoutNames.joined(separator: ", "))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .supportingTextFont()
                        }
                        Spacer()
                        Image(systemName: "pencil")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the exercise editor")
            }
        }
    }
}

// MARK: - Sheets

// CLAUDE  Date 12/17/2026
// The sheets the analysis opens: a zone's detail, the exercise editor for an unmapped lift,
// and the frequency Why sheet. Apply once per screen, on a view that is not inside a List row.
private struct SplitAnalysisSheets: ViewModifier {
    let split: TrainingSplit
    @Binding var presentation: SplitAnalysisPresentation
    @EnvironmentObject private var store: AppStore

    func body(content: Content) -> some View {
        let frequencies = store.plannedFrequency(of: split)
        return content
            .sheet(item: $presentation.zone) { zone in
                ZoneDetailSheet(
                    zone: zone,
                    frequency: frequencies[zone] ?? 0,
                    frequencyCaption: "Planned",
                    days: SplitAnalysis.zoneBreakdown(zone: zone, split: split,
                                                      presets: store.presets, exercises: store.exercises),
                    explanation: "Each day counts up to 1 hit (about 2 weighted sets). The hits across the \(split.cycleLength)-day cycle are scaled to a 7-day week.",
                    emptyText: "No workout in this cycle works this muscle.")
            }
            .sheet(item: $presentation.exercise) { NewExerciseView(editing: $0) }
            .sheet(isPresented: $presentation.showingWhy) { WhySheet(subject: .frequency) }
    }
}

extension View {
    func splitAnalysisSheets(split: TrainingSplit, presentation: Binding<SplitAnalysisPresentation>) -> some View {
        modifier(SplitAnalysisSheets(split: split, presentation: presentation))
    }
}

// MARK: - Saved split screen

// CLAUDE  Date 12/17/2026
// The analysis of a saved split on its own screen, reached from the Build tab's My Split section.
// Resolves the split by id so a delete from elsewhere shows a message instead of stale data.
struct SplitAnalysisView: View {
    let splitID: UUID
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @State private var presentation = SplitAnalysisPresentation()

    var body: some View {
        Group {
            if let split = store.splits.first(where: { $0.id == splitID }) {
                ScrollView {
                    SplitAnalysisContent(split: split, presentation: $presentation, maxMapHeight: 420)
                        .padding()
                }
                .splitAnalysisSheets(split: split, presentation: $presentation)
            } else {
                Text("This split no longer exists.")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.current.background.ignoresSafeArea())
        .navigationTitle("Muscle Map")
        .navigationBarTitleDisplayMode(.inline)
    }
}
