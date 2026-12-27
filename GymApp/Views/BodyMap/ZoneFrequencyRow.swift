import SwiftUI

// CLAUDE  Date 12/23/2026
// One muscle on one line: "Upper chest    0.0x per week" on a bar filled with the same color the
// map uses for it, so the list doubles as a legend. Shared by the Progress card and the split
// planner. The flag sentence is spoken by VoiceOver and shown in the details a tap opens.
struct ZoneFrequencyRow: View {
    let zone: MuscleZone
    let frequency: Double
    /// Set when a split is active: the bar then reads "1.3x of 2.0x" (logged of planned).
    var planned: Double?
    var notTrainedText = "Not trained in this split"
    let action: () -> Void

    @EnvironmentObject private var theme: ThemeManager

    private var band: FrequencyBand { MuscleZoneScoring.band(forFrequency: frequency) }

    private var valueText: String {
        let actual = MuscleZoneScoring.frequencyText(frequency)
        guard let planned else { return "\(actual) per week" }
        return "\(actual) of \(MuscleZoneScoring.frequencyText(planned))"
    }

    private var spokenText: String {
        var parts = [zone.title, "\(MuscleZoneScoring.frequencyText(frequency)) per week"]
        if let planned { parts.append("planned \(MuscleZoneScoring.frequencyText(planned))") }
        parts.append(band == .notTrained ? notTrainedText : band.title)
        return parts.joined(separator: ", ")
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(zone.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Text(valueText)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .layoutPriority(1)
            }
            .foregroundStyle(theme.current.bodyMapText(on: band))
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(theme.current.bodyMapFill(for: band), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenText)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Shows which days and lifts count")
    }
}
