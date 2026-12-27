import SwiftUI

// CLAUDE  Date 12/17/2026 last changed: 12/27/2026 by: CLAUDE (tap an area, then a muscle)
// The interactive body map (science_based_programming.md section 5): each muscle zone is filled by
// how often it is trained (`values`, weekly). A tap on the body zooms into that area, a tap
// there picks a muscle, and a sideways swipe turns the figure. Side effects: writes only `focus`;
// the screen around it shows the list or the muscle's details for whatever that says.
struct BodyMapView: View {
    let values: [MuscleZone: Double]
    @Binding var focus: BodyMapFocus
    var showsLegend = true
    var mapHeight: CGFloat = 340
    // CLAUDE  Date 12/22/2026
    // What VoiceOver says for a zone, for maps whose `values` are not weekly frequencies (the
    // exercise editor colors by role). nil = the frequency wording.
    var zoneDescription: ((MuscleZone) -> String)?

    @EnvironmentObject private var themeManager: ThemeManager
    @Environment(\.reduceMotion) private var reduceMotion

    /// How far outside a muscle or area a tap still counts for it, in screen points.
    private let tapSlop: CGFloat = 12

    private var theme: AppTheme { themeManager.current }
    private var layout: BodyMapLayout { BodyMapLayout.layout(for: focus.face) }

    var body: some View {
        VStack(spacing: 10) {
            Picker("Body view", selection: Binding(get: { focus.face }, set: { focus.turn(to: $0) })) {
                ForEach(BodyFace.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)

            header

            GeometryReader { proxy in
                map(size: proxy.size)
            }
            .frame(height: mapHeight)

            if showsLegend { legend }
        }
    }

    // MARK: - Header

    // Where you are, and the way back out. Keeps one height so the figure never jumps.
    private var header: some View {
        HStack(spacing: 8) {
            if let title = focus.title, let backTitle = focus.backTitle {
                Button {
                    focus.back()
                } label: {
                    Label(backTitle, systemImage: "chevron.left")
                        .font(.subheadline)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .frame(minHeight: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .tint(theme.accent)
                .accessibilityLabel("Back to \(backTitle)")
                Spacer(minLength: 0)
                Text(title)
                    .font(.headline)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
            } else {
                Text("Tap an area to zoom in")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(minHeight: 34)
    }

    // MARK: - Map

    private func map(size: CGSize) -> some View {
        let figure = figureFrame(focus.face, in: size)
        return ZStack(alignment: .topLeading) {
            // Both sides stay on screen, one see-through, so a list row that turns the figure AND
            // zooms still moves as one picture (see the note in BodyMapFigure).
            ForEach(BodyFace.allCases) { face in
                let frame = figureFrame(face, in: size)
                BodyMapFigure(face: face, values: values, selected: focus.zone, region: focus.region)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                    .opacity(face == focus.face ? 1 : 0)
            }
            accessibilityLayer(figure: figure)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { tap(at: $0.location, figure: figure) })
        .simultaneousGesture(turnSwipe)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: focus.region)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: focus.face)
    }

    private func figureFrame(_ face: BodyFace, in size: CGSize) -> CGRect {
        let rect = focus.region.flatMap { BodyMapLayout.layout(for: face).focusRect(of: $0) }
        return BodyMapCamera.figureFrame(focus: rect, in: size)
    }

    // CLAUDE  Date 12/27/2026
    // Whole body: a tap opens the area under it, never a muscle, so nobody has to hit a sliver at
    // that size. Zoomed in: a tap picks a muscle of this area; empty space lets go of the
    // picked one but stays zoomed (the back button leaves).
    private func tap(at point: CGPoint, figure: CGRect) {
        if let region = focus.region {
            if let zone = layout.zone(at: point, in: region, figure: figure, slop: tapSlop) {
                focus.open(zone)
            } else {
                focus.clearZone()
            }
        } else if let region = layout.region(at: point, figure: figure, slop: tapSlop) {
            focus.open(region)
        }
    }

    /// A mostly sideways swipe turns the figure. Simultaneous, so it never blocks page scrolling.
    private var turnSwipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                guard abs(dx) > 50, abs(dx) > abs(dy) * 1.5 else { return }
                focus.turn(to: dx < 0 ? .back : .front)
            }
    }

    // MARK: - Accessibility

    /// Invisible elements over the figure so VoiceOver gets the same two steps: one button per area,
    /// then one per muscle ("Side delts, 1.5 times per week, below target").
    @ViewBuilder private func accessibilityLayer(figure: CGRect) -> some View {
        if let region = focus.region {
            ForEach(layout.zones(in: region)) { zone in
                element(over: zone.bounds, figure: figure)
                    .accessibilityLabel(accessibilityText(for: zone.zone))
                    .accessibilityAddTraits(zone.zone == focus.zone ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { focus.open(zone.zone) }
            }
        } else {
            ForEach(BodyRegion.allCases) { region in
                element(over: layout.frame(of: region) ?? .zero, figure: figure)
                    .accessibilityLabel(region.title(on: focus.face))
                    .accessibilityHint("Zooms in")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { focus.open(region) }
            }
        }
    }

    private func element(over bounds: CGRect, figure: CGRect) -> some View {
        Color.clear
            .frame(width: max(bounds.width * figure.width, 1), height: max(bounds.height * figure.height, 1))
            .offset(x: figure.minX + bounds.minX * figure.width, y: figure.minY + bounds.minY * figure.height)
            .accessibilityElement(children: .ignore)
    }

    private func accessibilityText(for zone: MuscleZone) -> String {
        if let zoneDescription { return zoneDescription(zone) }
        let frequency = values[zone] ?? 0
        let spoken = String(format: "%.1f", MuscleZoneScoring.displayFrequency(frequency))
        switch MuscleZoneScoring.band(forFrequency: frequency) {
        case .notTrained:   return "\(zone.title), not trained"
        case .low, .close:  return "\(zone.title), \(spoken) times per week, below target"
        case .onTarget:     return "\(zone.title), \(spoken) times per week, on target"
        }
    }

    // MARK: - Legend

    private var legend: some View {
        HStack(spacing: 12) {
            ForEach([FrequencyBand.notTrained, .low, .close, .onTarget], id: \.self) { band in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(theme.bodyMapFill(for: band))
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(theme.bodyMapOutline, lineWidth: 0.5))
                        .frame(width: 12, height: 12)
                    Text(band.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)   // the band is already part of each zone's spoken label
    }
}

// MARK: - Scrolling back to the map

enum BodyMapAnchor { static let id = "bodyMap" }

// CLAUDE  Date 12/27/2026
// Wraps a scrolling screen that holds a map. When a list row below the map opens a muscle, `token`
// changes and the page scrolls up to the row marked with `BodyMapAnchor.id`, where its details now are.
struct BodyMapScroller<Content: View>: View {
    let token: Int
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollViewReader { proxy in
            content()
                .onChange(of: token) { _ in
                    withAnimation { proxy.scrollTo(BodyMapAnchor.id, anchor: .top) }
                }
        }
    }
}

// MARK: - Preview

private struct BodyMapPreviewHost: View {
    @State private var focus = BodyMapFocus()

    private let values: [MuscleZone: Double] = [
        .chestUpper: 2.0, .chestLower: 2.5, .frontDelt: 1.5, .sideDelt: 1.5, .rearDelt: 0.5,
        .lats: 2.0, .upperTraps: 1.0, .midTraps: 0.5, .spinalErectors: 0,
        .biceps: 2.0, .tricepsLong: 2.0, .tricepsShort: 1.5,
        .forearmFlexors: 0.5, .forearmExtensors: 0,
        .abs: 1.0, .obliques: 0, .serratus: 0.5,
        .quadsRectusFemoris: 1.0, .quadsVasti: 2.0, .hamstrings: 1.5,
        .gluteMax: 2.0, .gluteMed: 0.5, .adductors: 1.0, .gastrocnemius: 2.0, .soleus: 0,
    ]

    var body: some View {
        BodyMapView(values: values, focus: $focus)
            .padding()
    }
}

#Preview {
    BodyMapPreviewHost()
        .environmentObject(ThemeManager())
}
