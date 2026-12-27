import SwiftUI

// CLAUDE  Date 12/17/2026
// The split builder's analysis (science_based_programming.md 8.1 step 4): the body map colored
// by planned weekly frequency, every muscle zone listed worst first on a bar in its band color, and the lifts
// that have no muscle mapping. Zoomed into an area, the list narrows to its muscles, and a picked
// muscle shows its details in place of the list. It reads the split passed in, so the cycle editor (which edits a
// draft) and the saved-split screen below both stay live. Flags only (D5): numbers and the
// target, never a lift to add, and no button that edits the split.
//
// CLAUDE  Date 12/17/2026
// The content only SETS `presentation`; the host screen applies `.splitAnalysisSheets` (and wraps
// itself in BodyMapScroller) outside any List row, because a sheet attached inside a row that re-renders (this one does, live) can
// be dropped while it is open.
struct SplitAnalysisPresentation {
    var focus = BodyMapFocus()
    var exercise: Exercise?
    var why: WhySheet.Subject?
    /// Changes when a list row opens a muscle, so the host can scroll back up to the map.
    private(set) var scrollToken = 0

    mutating func openFromList(_ zone: MuscleZone) {
        focus.open(zone)
        scrollToken += 1
    }
}

struct SplitAnalysisContent: View {
    let split: TrainingSplit
    @Binding var presentation: SplitAnalysisPresentation
    var maxMapHeight: CGFloat = 340

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        let frequencies = store.plannedFrequency(of: split)
        let unmapped = SplitAnalysis.unmappedLifts(in: split, presets: store.presets, exercises: store.exercises)
        return VStack(alignment: .leading, spacing: 14) {
            Text(SplitAnalysis.subtitle(split: split, presets: store.presets))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .supportingTextFont()

            BodyMapView(values: frequencies, focus: $presentation.focus, mapHeight: maxMapHeight)

            if let zone = presentation.focus.zone {
                ZoneDetailContent(
                    zone: zone,
                    frequency: frequencies[zone] ?? 0,
                    frequencyCaption: "Planned",
                    days: SplitAnalysis.zoneBreakdown(zone: zone, split: split,
                                                      presets: store.presets, exercises: store.exercises),
                    explanation: "Each day counts up to 1 hit (about 2 weighted sets). The hits across the \(split.cycleLength)-day cycle are scaled to a 7-day week.",
                    emptyText: "No workout in this cycle works this muscle.",
                    onWhy: { presentation.why = $0 })
            } else {
                zoneList(frequencies)
                if presentation.focus.region == nil, !unmapped.isEmpty {
                    unmappedSection(unmapped)
                }
                whyButton
            }
        }
        .id(BodyMapAnchor.id)
    }

    // MARK: Muscle list

    /// Every muscle, or just the zoomed-in area's, worst first.
    @ViewBuilder private func zoneList(_ frequencies: [MuscleZone: Double]) -> some View {
        let focus = presentation.focus
        let zones = focus.region?.zones(on: focus.face) ?? MuscleZone.allCases
        VStack(alignment: .leading, spacing: 6) {
            if focus.region != nil {
                BodyRegionSummary(focus: focus, frequencies: frequencies)
            }
            ForEach(SplitAnalysis.worstFirst(frequencies, zones: zones), id: \.zone) { entry in
                ZoneFrequencyRow(zone: entry.zone, frequency: entry.frequency) {
                    presentation.openFromList(entry.zone)
                }
            }
        }
    }

    private var whyButton: some View {
        Button {
            presentation.why = .frequency
        } label: {
            Label("Why twice a week?", systemImage: "questionmark.circle")
                .font(.footnote)
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.current.accent)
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

// CLAUDE  Date 12/17/2026 last changed: 12/27/2026 by: CLAUDE (a muscle's details are inline now)
// The sheets a muscle map screen opens: the exercise editor for an unmapped lift, and the Why sheet.
// Used by the split planner and Progress. Apply once per screen, not inside a List row.
private struct SplitAnalysisSheets: ViewModifier {
    @Binding var presentation: SplitAnalysisPresentation

    func body(content: Content) -> some View {
        content
            .sheet(item: $presentation.exercise) { NewExerciseView(editing: $0) }
            .sheet(item: $presentation.why) { WhySheet(subject: $0) }
    }
}

extension View {
    func splitAnalysisSheets(_ presentation: Binding<SplitAnalysisPresentation>) -> some View {
        modifier(SplitAnalysisSheets(presentation: presentation))
    }
}

// CLAUDE  Date 12/27/2026
// The line above a zoomed-in area's muscles: "2 of 8 muscles at 2x or more", and for an arm or leg
// a note that both sides read the same, since sets are not logged per side here.
struct BodyRegionSummary: View {
    let focus: BodyMapFocus
    let frequencies: [MuscleZone: Double]

    var body: some View {
        if let region = focus.region {
            VStack(alignment: .leading, spacing: 2) {
                Text(SplitAnalysis.summary(frequencies, zones: region.zones(on: focus.face)))
                    .font(.footnote)
                if region.isLimb {
                    Text("Left and right show the same numbers.")
                        .font(.caption)
                }
            }
            .foregroundStyle(.secondary)
            .supportingTextFont()
        }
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
                BodyMapScroller(token: presentation.scrollToken) {
                    ScrollView {
                        SplitAnalysisContent(split: split, presentation: $presentation, maxMapHeight: 420)
                            .padding()
                    }
                }
                .splitAnalysisSheets($presentation)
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
