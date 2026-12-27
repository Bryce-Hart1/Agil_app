import SwiftUI

// CLAUDE  Date 12/17/2026
// The zone detail sheet, shared by the split builder (planned) and Progress (actual, T7): one
// zone's frequency, then the days and lifts that made it ("Push Day: Overhead Press, 3 sets x
// 0.5"), and a Why link. It takes plain rows (ZoneDetailDay), so either side feeds it. T7 adds
// the strength trend through `extra`. Flags only (D5): it states numbers and never says what to add.
struct ZoneDetailSheet<Extra: View>: View {
    let zone: MuscleZone
    let frequency: Double
    /// What the number means here, e.g. "Planned per week" or "Last 7 days".
    let frequencyCaption: String
    let days: [ZoneDetailDay]
    /// One line under the day list saying how the days add up to the frequency.
    let explanation: String
    /// Shown instead of the day list when nothing in the source works this zone.
    let emptyText: String
    // CLAUDE  Date 12/17/2026
    // The line for a zone at 0. The planner's 3.4 copy by default; Progress says "Not trained in
    // the last 7 days" since a logged zero is not about a split.
    var notTrainedText: String = "Not trained in this split"
    @ViewBuilder let extra: () -> Extra

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    @State private var why: WhySheet.Subject?

    var body: some View {
        NavigationStack {
            List {
                headerSection
                if days.isEmpty {
                    Section {
                        Text(emptyText)
                            .foregroundStyle(.secondary)
                            .supportingTextFont()
                    }
                } else {
                    ForEach(days) { day in
                        Section {
                            ForEach(day.rows) { row in
                                liftRow(row)
                            }
                        } header: {
                            HStack {
                                Text(day.title)
                                Spacer()
                                Text("\(SplitAnalysis.number(day.credit)) of 1 hit")
                            }
                        }
                    }
                    Section {
                        Text(explanation)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .supportingTextFont()
                    }
                }
                extra()
                Section {
                    Button {
                        why = .frequency
                    } label: {
                        Label("Why twice a week?", systemImage: "questionmark.circle")
                    }
                }
            }
            .navigationTitle(zone.title)
            .navigationBarTitleDisplayMode(.inline)
            .themed(theme.current)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $why) { WhySheet(subject: $0) }
        }
    }

    // MARK: Pieces

    private var headerSection: some View {
        let band = MuscleZoneScoring.band(forFrequency: frequency)
        return Section {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(theme.current.bodyMapFill(for: band))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(theme.current.bodyMapOutline, lineWidth: 0.7))
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(MuscleZoneScoring.frequencyText(frequency)) per week")
                        .font(.title3.weight(.semibold))
                    Text("\(frequencyCaption) · \(band.title)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            }
            .accessibilityElement(children: .combine)
            if let flag = MuscleZoneScoring.flagText(zone: zone, frequency: frequency, notTrainedText: notTrainedText) {
                Text(flag)
                    .font(.subheadline)
                    .supportingTextFont()
            }
        }
    }

    /// One lift in one day. Tapping it opens that lift's Why sheet.
    @ViewBuilder private func liftRow(_ row: ZoneDetailRow) -> some View {
        let lift = row.exerciseID.flatMap { store.exercise(for: $0) }
        Button {
            if let lift { why = .lift(lift) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.exerciseName)
                        .foregroundStyle(.primary)
                    Text("\(row.sets) set\(row.sets == 1 ? "" : "s") × \(SplitAnalysis.number(row.weight)) · \(Self.roleText(row.role))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
                Spacer()
                Text(SplitAnalysis.number(row.weightedSets))
                    .foregroundStyle(.secondary)
                if lift != nil {
                    Image(systemName: "questionmark.circle")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Why this mapping")
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(lift == nil)
    }

    private static func roleText(_ role: TargetRole) -> String {
        switch role {
        case .primary:   return "main"
        case .secondary: return "also works"
        case .tertiary:  return "helps a little"
        }
    }
}

extension ZoneDetailSheet where Extra == EmptyView {
    init(zone: MuscleZone, frequency: Double, frequencyCaption: String, days: [ZoneDetailDay],
         explanation: String, emptyText: String,
         notTrainedText: String = "Not trained in this split") {
        self.init(zone: zone, frequency: frequency, frequencyCaption: frequencyCaption, days: days,
                  explanation: explanation, emptyText: emptyText, notTrainedText: notTrainedText,
                  extra: { EmptyView() })
    }
}
