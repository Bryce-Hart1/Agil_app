import SwiftUI

// CLAUDE  Date 12/17/2026
// Progress's "Muscle map" card (science_based_programming.md 8.2): the body map colored by how
// often each muscle was ACTUALLY trained, a Last 7 days / 4-week average toggle, and the zones
// worst first. With an active split each row also shows the plan ("1.3x of 2.0x").
// Tapping a zone opens the shared zone detail sheet with the days and lifts behind the number and
// the strength trend. The card hides itself when the last 28 days hold no completed strength set,
// and it ignores the page's time-range chip because frequency is defined over 7 or 28 days.
// Flags only (D5): numbers and the 2x target, never a lift to add. Display only, nothing is logged.
struct MuscleMapCard: View {
    @Binding var window: FrequencyWindow
    @Binding var presentation: SplitAnalysisPresentation

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @State private var face: BodyFace = .front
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
        let ranked = SplitAnalysis.worstFirst(actual)
        let shown = showsAllZones ? ranked : Array(ranked.prefix(Self.collapsedZoneCount))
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
                BodyMapView(values: actual, face: $face, selected: selectedZone, maxMapHeight: 340)
                Text("\(window.title): \(SplitAnalysis.summary(actual))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
                if let split {
                    Text("Each muscle shows logged of planned, per week. Planned comes from \(split.displayName).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            }

            ForEach(shown, id: \.zone) { entry in
                ZoneFrequencyRow(zone: entry.zone, frequency: entry.frequency,
                                 planned: planned.map { $0[entry.zone] ?? 0 },
                                 notTrainedText: "Not trained \(window.phrase)") {
                    presentation.zone = entry.zone
                }
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16))
            }
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showsAllZones.toggle() }
            } label: {
                Text(showsAllZones ? "Show Fewer" : "Show All \(ranked.count) Muscles")
                    .font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.current.accent)

            if !unmapped.isEmpty {
                unmappedRows(unmapped)
            }
        } header: {
            Text("Muscle map")
        } footer: {
            Text("Tap a muscle for the days and lifts behind it. A muscle counts as trained on a day once it gets about 2 weighted sets. This card follows the window above, not the time range at the top of the page.")
                .supportingTextFont()
        }
    }

    private var selectedZone: Binding<MuscleZone?> {
        Binding(get: { presentation.zone }, set: { presentation.zone = $0 })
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
}

// MARK: - Sheets

// CLAUDE  Date 12/17/2026
// The sheets the card opens, applied by ProgressDashboardView on the List itself (a sheet inside a
// row that re-renders can be dropped while open; see SplitAnalysisSheets). The zone sheet is the
// planner's ZoneDetailSheet fed with LOGGED days, plus the plan for the zone when a split is
// active and its strength trend.
private struct MuscleMapSheets: ViewModifier {
    let window: FrequencyWindow
    @Binding var presentation: SplitAnalysisPresentation
    @EnvironmentObject private var store: AppStore

    func body(content: Content) -> some View {
        content
            .sheet(item: $presentation.zone) { zoneSheet(for: $0) }
            .sheet(item: $presentation.exercise) { NewExerciseView(editing: $0) }
    }

    @ViewBuilder private func zoneSheet(for zone: MuscleZone) -> some View {
        let actual = MuscleZoneScoring.actualFrequency(workouts: store.workouts,
                                                       exercises: store.exercises, window: window)
        let split = store.activeSplit
        let planned = split.map { store.plannedFrequency(of: $0)[zone] ?? 0 }
        let trends = MuscleProgress.strengthTrends(zone: zone, workouts: store.workouts,
                                                   exercises: store.exercises)
        ZoneDetailSheet(
            zone: zone,
            frequency: actual[zone] ?? 0,
            frequencyCaption: window.title,
            days: MuscleProgress.actualBreakdown(zone: zone, workouts: store.workouts,
                                                 exercises: store.exercises, window: window),
            explanation: explanation,
            emptyText: "No sets you logged work this muscle \(window.phrase).",
            notTrainedText: "Not trained \(window.phrase)") {
            if let split, let planned {
                Section {
                    LabeledContent("Planned in \(split.displayName)",
                                   value: "\(MuscleZoneScoring.frequencyText(planned)) per week")
                }
            }
            strengthTrendSection(trends)
        }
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
    @ViewBuilder private func strengthTrendSection(_ trends: [MuscleProgress.LiftTrend]) -> some View {
        Section {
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
        } header: {
            Text("Strength trend")
        } footer: {
            Text("Best estimated 1RM in the last 28 days against the 28 days before, for lifts where this is the main muscle and that you logged in both.")
                .supportingTextFont()
        }
    }
}

extension View {
    func muscleMapSheets(window: FrequencyWindow,
                         presentation: Binding<SplitAnalysisPresentation>) -> some View {
        modifier(MuscleMapSheets(window: window, presentation: presentation))
    }
}
