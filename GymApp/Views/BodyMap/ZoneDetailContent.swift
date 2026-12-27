import SwiftUI

// CLAUDE  Date 12/17/2026 last changed: 12/27/2026 by: CLAUDE (inline, was a pop-up sheet)
// One muscle's details, shown under the zoomed-in map: its frequency, then the days and lifts that
// made it ("Push Day: Overhead Press, 3 sets x 0.5"). Shared by the split planner (planned) and
// Progress (logged), which adds the strength trend through `extra`. Flags only (D5): it states
// numbers and never says what to add. Side effect: `onWhy` asks the host to open a Why sheet.
struct ZoneDetailContent<Extra: View>: View {
    let zone: MuscleZone
    let frequency: Double
    /// What the number means here, e.g. "Planned" or "Last 7 days".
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
    let onWhy: (WhySheet.Subject) -> Void
    @ViewBuilder let extra: () -> Extra

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            summary
            if days.isEmpty {
                Text(emptyText)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            } else {
                ForEach(days) { day in
                    ZoneDetailBlock(title: day.title, trailing: "\(SplitAnalysis.number(day.credit)) of 1 hit") {
                        ForEach(day.rows) { liftRow($0) }
                    }
                }
                Text(explanation)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
            extra()
            Button {
                onWhy(.frequency)
            } label: {
                Label("Why twice a week?", systemImage: "questionmark.circle")
                    .font(.footnote)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.current.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Pieces

    // The muscle's name is already the map's header, so this starts with the number.
    private var summary: some View {
        let band = MuscleZoneScoring.band(forFrequency: frequency)
        return VStack(alignment: .leading, spacing: 6) {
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
            if let lift { onWhy(.lift(lift)) }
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
            .frame(minHeight: 40)
            .contentShape(Rectangle())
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

extension ZoneDetailContent where Extra == EmptyView {
    init(zone: MuscleZone, frequency: Double, frequencyCaption: String, days: [ZoneDetailDay],
         explanation: String, emptyText: String,
         notTrainedText: String = "Not trained in this split",
         onWhy: @escaping (WhySheet.Subject) -> Void) {
        self.init(zone: zone, frequency: frequency, frequencyCaption: frequencyCaption, days: days,
                  explanation: explanation, emptyText: emptyText, notTrainedText: notTrainedText,
                  onWhy: onWhy, extra: { EmptyView() })
    }
}

/// A titled group of rows inside the details: a day, or the strength trend.
struct ZoneDetailBlock<Content: View>: View {
    let title: String
    var trailing: String?
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if let trailing {
                    Text(trailing)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Divider()
            content()
        }
    }
}
