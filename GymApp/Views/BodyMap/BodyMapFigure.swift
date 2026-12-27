import SwiftUI

// CLAUDE  Date 12/22/2026
// The drawing of one face of the body map, with no gestures. BodyMapView (interactive) and
// BodyMapPair (small, display only) both draw through it, so the two can't look different.
// `values` are weekly frequencies, colored by MuscleZoneScoring's bands.
struct BodyMapFigure: View {
    let face: BodyFace
    let values: [MuscleZone: Double]
    var selected: MuscleZone?
    /// Zoom applied by the parent; lines are drawn thinner by it so they stay hairlines.
    var scale: CGFloat = 1

    @EnvironmentObject private var themeManager: ThemeManager

    private var theme: AppTheme { themeManager.current }
    private var layout: BodyMapLayout { BodyMapLayout.layout(for: face) }

    var body: some View {
        let line = 0.7 / scale
        ZStack {
            ForEach(layout.neutral.indices, id: \.self) { index in
                let shape = BodyPartShape(unitPath: layout.neutral[index])
                shape.fill(theme.bodyMapNeutralFill)
                    .overlay(shape.stroke(theme.bodyMapOutline.opacity(0.6), lineWidth: line))
            }
            ForEach(layout.details.indices, id: \.self) { index in
                BodyPartShape(unitPath: layout.details[index])
                    .fill(theme.bodyMapOutline.opacity(0.5))
            }
            ForEach(layout.zones) { zone in
                let shape = BodyPartShape(unitPath: zone.path)
                shape.fill(theme.bodyMapFill(for: MuscleZoneScoring.band(forFrequency: values[zone.zone] ?? 0)))
                    .overlay(shape.stroke(theme.bodyMapOutline, lineWidth: line))
            }
            // The selected zone goes on top so no neighbour covers its heavier outline: a surface
            // colored halo keeps the accent line visible even on an on-target (accent) fill.
            if let zone = layout.zones.first(where: { $0.zone == selected }) {
                let shape = BodyPartShape(unitPath: zone.path)
                shape.stroke(theme.surface, lineWidth: 5 / scale)
                shape.stroke(theme.accent, lineWidth: 2.4 / scale)
            }
        }
    }
}

// CLAUDE  Date 12/22/2026
// Front and back side by side at a fixed height, for cards and forms: no taps, zoom or flip, so
// it never fights a scroll. Read by VoiceOver as one picture with the label the caller gives.
struct BodyMapPair: View {
    let values: [MuscleZone: Double]
    var height: CGFloat = 150
    let accessibilityLabel: String

    var body: some View {
        HStack(spacing: height * 0.04) {
            ForEach(BodyFace.allCases) { face in
                BodyMapFigure(face: face, values: values)
                    .frame(width: height * BodyMapArt.aspectRatio, height: height)
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }
}

// CLAUDE  Date 12/22/2026
// The four map colors stacked in a column beside a BodyMapPair. `title` words each color for
// what the map is showing (a week, or one workout). Hidden from VoiceOver: the text says it.
struct BodyMapLegendColumn: View {
    let title: (FrequencyBand) -> String

    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach([FrequencyBand.onTarget, .close, .low, .notTrained], id: \.self) { band in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(theme.current.bodyMapFill(for: band))
                        .overlay(RoundedRectangle(cornerRadius: 3)
                            .stroke(theme.current.bodyMapOutline, lineWidth: 0.5))
                        .frame(width: 11, height: 11)
                    Text(title(band))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
