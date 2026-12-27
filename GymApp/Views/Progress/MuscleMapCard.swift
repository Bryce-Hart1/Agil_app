import SwiftUI

// CLAUDE  Date 12/17/2026
// Progress's "Muscle map" card (science_based_programming.md 8.2): the body map colored by how
// often each muscle was ACTUALLY trained, a Last 7 days / 4-week average toggle, and the zones
// worst first. With an active split each row also shows the plan ("1.3x of 2.0x").
// Tap an area to zoom in and list its muscles, then a muscle for the days and lifts behind the
// number and the strength trend, all inside the card. The card hides itself when the last 28 days hold no completed strength set,
// and it ignores the page's time-range chip because frequency is defined over 7 or 28 days.
// Flags only (D5): numbers and the 2x target, never a lift to add. Display only, nothing is logged.
struct MuscleMapCard: View {
    @Binding var window: FrequencyWindow
    @Binding var presentation: SplitAnalysisPresentation

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @State private var showsAllZones = false

    /// Rows shown before "Show all muscles", the lowest frequencies first.
    private static let collapsedZoneCount = 6

    var body: some View {
        if MuscleProgress.hasStrengthSets(workouts: store.workouts, exercises: store.exercises) {
            card
        }
    }

    // MARK: Card

    @ViewBuilder private var card: some View {
        let actual = MuscleZoneScoring.actualFrequency(workouts: store.workouts,
                                                       exercises: store.exercises, window: window)
        let split = store.activeSplit
        let planned = split.map { store.plannedFrequency(of: $0) }
        let focus = presentation.focus
        let ranked = SplitAnalysis.worstFirst(actual, zones: focus.region?.zones(on: focus.face) ?? MuscleZone.allCases)
        let showsAll = showsAllZones || focus.region != nil
        let shown = showsAll ? ranked : Array(ranked.prefix(Self.collapsedZoneCount))
        let unmapped = MuscleProgress.unmappedLoggedLifts(workouts: store.workouts,
                                                          exercises: store.exercises, window: window)
        Section {
            Picker("Window", selection: $window) {
                ForEach(FrequencyWindow.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            VStack(alignment: .leading, spacing: 10) {
                BodyMapView(values: actual, focus: $presentation.focus)
                if focus.region == nil {
                    Text("\(window.title): \(SplitAnalysis.summary(actual))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                } else if focus.zone == nil {
                    BodyRegionSummary(focus: focus, frequencies: actual)
                }
                if let split, focus.zone == nil {
                    Text("Each muscle shows logged of planned, per week. Planned comes from \(split.displayName).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            }
            .id(BodyMapAnchor.id)

            if let zone = focus.zone {
                zoneDetail(for: zone, actual: actual[zone] ?? 0, planned: planned.map { $0[zone] ?? 0 },
                           splitName: split?.displayName)
            } else {
                ForEach(shown, id: \.zone) { entry in
                    ZoneFrequencyRow(zone: entry.zone, frequency: entry.frequency,
                                     planned: planned.map { $0[entry.zone] ?? 0 },
                                     notTrainedText: "Not trained \(window.phrase)") {
                        presentation.openFromList(entry.zone)
                    }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16))
                }
            }
            if focus.region == nil {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showsAllZones.toggle() }
                } label: {
                    Text(showsAllZones ? "Show Fewer" : "Show All \(ranked.count) Muscles")
                        .font(.subheadline)
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.current.accent)
            }

            if focus.region == nil, !unmapped.isEmpty {
                unmappedRows(unmapped)
            }
        } header: {
            Text("Muscle map")
        } footer: {
            Text("Tap an area, then a muscle, for the days and lifts behind it. A muscle counts as trained on a day once it gets about 2 weighted sets. This card follows the window above, not the time range at the top of the page.")
                .supportingTextFont()
        }
    }

    // MARK: Unmapped lifts

    /// Lifts logged in the window that have no muscle mapping, so the numbers above leave them out.
    @ViewBuilder private func unmappedRows(_ lifts: [Exercise]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Not counted")
                .font(.subheadline.weight(.semibold))
            Text("You logged these \(window.phrase), but they have no muscle mapping.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .supportingTextFont()
        }
        ForEach(lifts) { lift in
            Button {
                presentation.exercise = lift
            } label: {
                HStack {
                    Text(lift.displayLabel)
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "pencil")
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the exercise editor")
        }
    }

    // MARK: Muscle details

    // CLAUDE  Date 12/17/2026 last changed: 12/27/2026 by: CLAUDE (inline, was a sheet)
    // The planner's ZoneDetailContent fed with LOGGED days, plus the plan for the muscle when a
    // split is active and its strength trend.
    private func zoneDetail(for zone: MuscleZone, actual: Double, planned: Double?,
                            splitName: String?) -> some View {
        ZoneDetailContent(
            zone: zone,
            frequency: actual,
            frequencyCaption: window.title,
            days: MuscleProgress.actualBreakdown(zone: zone, workouts: store.workouts,
                                                 exercises: store.exercises, window: window),
            explanation: explanation,
            emptyText: "No sets you logged work this muscle \(window.phrase).",
            notTrainedText: "Not trained \(window.phrase)",
            onWhy: { presentation.why = $0 }) {
            if let splitName, let planned {
                LabeledContent("Planned in \(splitName)",
                               value: "\(MuscleZoneScoring.frequencyText(planned)) per week")
            }
            strengthTrend(MuscleProgress.strengthTrends(zone: zone, workouts: store.workouts,
                                                        exercises: store.exercises))
        }
        .padding(.vertical, 4)
    }

    private var explanation: String {
        switch window {
        case .lastWeek:
            return "Each day counts up to 1 hit (about 2 weighted sets), and workouts on the same day are merged. The hits from the last 7 days add up to the number above."
        case .fourWeekAverage:
            return "Each day counts up to 1 hit (about 2 weighted sets), and workouts on the same day are merged. The hits from the last 28 days are divided by 4."
        }
    }

    /// Per lift where this muscle is the main one and that was logged in both windows.
    private func strengthTrend(_ trends: [MuscleProgress.LiftTrend]) -> some View {
        ZoneDetailBlock(title: "Strength trend") {
            if trends.isEmpty {
                Text("Not enough sessions yet")
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            } else {
                ForEach(trends) { trend in
                    HStack {
                        Text(trend.name)
                        Spacer()
                        Text(MuscleProgress.trendText(trend.percent))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Text("Best estimated 1RM in the last 28 days against the 28 days before, for lifts where this is the main muscle and that you logged in both.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .supportingTextFont()
        }
    }
}
