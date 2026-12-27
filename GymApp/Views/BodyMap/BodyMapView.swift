import SwiftUI

// CLAUDE  Date 12/17/2026
// The 2D body map (science_based_programming.md section 5): a front/back figure with each muscle
// zone filled by how often it is trained (`values` = weekly frequency per zone, bands from
// MuscleZoneScoring). Tap picks a zone, pinch/pan/double-tap zooms, swipe flips the face.
// It reads the art only through BodyMapLayout, never a pack name. Side effects: writes
// `face` and `selected` through its bindings; owns its own zoom and pan state.
struct BodyMapView: View {
    let values: [MuscleZone: Double]
    @Binding var face: BodyFace
    @Binding var selected: MuscleZone?
    var showsLegend = true
    /// The figure is tall (aspect 200:440); this keeps it from filling a whole phone screen.
    var maxMapHeight: CGFloat = 480
    // CLAUDE  Date 12/22/2026
    // What VoiceOver says for a zone, for maps whose `values` are not weekly frequencies (the
    // exercise editor colors by role). nil = the frequency wording.
    var zoneDescription: ((MuscleZone) -> String)?

    @EnvironmentObject private var themeManager: ThemeManager
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag: CGSize = .zero

    private let minZoom: CGFloat = 1
    private let maxZoom: CGFloat = 3
    private let doubleTapZoom: CGFloat = 2.5
    /// How far outside a zone a tap still counts for it (screen points). Some zones are slivers.
    private let tapSlop: CGFloat = 8

    private var theme: AppTheme { themeManager.current }
    private var layout: BodyMapLayout { BodyMapLayout.layout(for: face) }

    var body: some View {
        VStack(spacing: 10) {
            Picker("Body view", selection: $face) {
                ForEach(BodyFace.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)

            GeometryReader { proxy in
                interactiveMap(size: proxy.size)
            }
            .aspectRatio(BodyMapArt.aspectRatio, contentMode: .fit)
            .frame(maxHeight: maxMapHeight)
            .frame(maxWidth: .infinity)

            if showsLegend { legend }
        }
        .onChange(of: face) { _ in
            zoom = 1
            pan = .zero
        }
    }

    // MARK: - Map

    private func interactiveMap(size: CGSize) -> some View {
        let scale = min(max(zoom * pinch, minZoom), maxZoom)
        let offset = clamped(CGSize(width: pan.width + drag.width, height: pan.height + drag.height),
                             scale: scale, size: size)
        return ZStack {
            figure(size: size, scale: scale)
                .id(face)
                .transition(.opacity)
        }
        .frame(width: size.width, height: size.height)
        .scaleEffect(scale)
        .offset(offset)
        .frame(width: size.width, height: size.height)
        .clipped()
        .contentShape(Rectangle())
        .gesture(
            SpatialTapGesture(count: 2).onEnded { toggleZoom(at: $0.location, size: size) }
                .exclusively(before: SpatialTapGesture().onEnded { select(at: $0.location, size: size) })
        )
        .simultaneousGesture(panOrSwipe(size: size))
        .simultaneousGesture(pinchGesture(size: size))
        .animation(.easeInOut(duration: 0.2), value: face)
    }

    private func figure(size: CGSize, scale: CGFloat) -> some View {
        ZStack {
            BodyMapFigure(face: face, values: values, selected: selected, scale: scale)
            accessibilityLayer(size: size)
        }
    }

    // MARK: - Accessibility

    /// One invisible element per zone, sitting over the zone, so VoiceOver reads each as a button
    /// ("Side delts, 1.5 times per week, below target") instead of one big picture.
    private func accessibilityLayer(size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.zones) { zone in
                Color.clear
                    .frame(width: max(zone.bounds.width * size.width, 1),
                           height: max(zone.bounds.height * size.height, 1))
                    .offset(x: zone.bounds.minX * size.width, y: zone.bounds.minY * size.height)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibilityText(for: zone.zone))
                    .accessibilityAddTraits(traits(for: zone.zone))
                    .accessibilityAction { selected = zone.zone }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func traits(for zone: MuscleZone) -> AccessibilityTraits {
        var result: AccessibilityTraits = .isButton
        if zone == selected { result.insert(.isSelected) }
        return result
    }

    private func accessibilityText(for zone: MuscleZone) -> String {
        if let zoneDescription { return zoneDescription(zone) }
        let frequency = values[zone] ?? 0
        switch band(of: zone) {
        case .notTrained:
            return "\(zone.title), not trained"
        case .low, .close:
            return "\(zone.title), \(spokenFrequency(frequency)) times per week, below target"
        case .onTarget:
            return "\(zone.title), \(spokenFrequency(frequency)) times per week, on target"
        }
    }

    private func spokenFrequency(_ frequency: Double) -> String {
        String(format: "%.1f", MuscleZoneScoring.displayFrequency(frequency))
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
        .accessibilityHidden(true)   // the band is already part of each zone's spoken label
    }

    // MARK: - Gestures

    private func band(of zone: MuscleZone) -> FrequencyBand {
        MuscleZoneScoring.band(forFrequency: values[zone] ?? 0)
    }

    /// While zoomed, a drag pans the figure; at 1x a mostly-horizontal swipe flips front/back.
    private func panOrSwipe(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .updating($drag) { value, state, _ in
                if zoom > minZoom + 0.001 { state = value.translation }
            }
            .onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                if zoom > minZoom + 0.001 {
                    pan = clamped(CGSize(width: pan.width + dx, height: pan.height + dy), scale: zoom, size: size)
                } else if abs(dx) > 50, abs(dx) > abs(dy) * 1.5 {
                    withAnimation(.easeInOut(duration: 0.2)) { face = dx < 0 ? .back : .front }
                }
            }
    }

    private func pinchGesture(size: CGSize) -> some Gesture {
        MagnificationGesture()
            .updating($pinch) { value, state, _ in state = value }
            .onEnded { value in
                zoom = min(max(zoom * value, minZoom), maxZoom)
                pan = zoom <= minZoom + 0.001 ? .zero : clamped(pan, scale: zoom, size: size)
            }
    }

    private func toggleZoom(at point: CGPoint, size: CGSize) {
        withAnimation(.easeInOut(duration: 0.25)) {
            if zoom > minZoom + 0.01 {
                zoom = minZoom
                pan = .zero
            } else {
                // Move the tapped point to the middle of the frame: offset = -scale * (tap - center).
                let fromCenter = CGSize(width: point.x - size.width / 2, height: point.y - size.height / 2)
                zoom = doubleTapZoom
                pan = clamped(CGSize(width: -doubleTapZoom * fromCenter.width,
                                     height: -doubleTapZoom * fromCenter.height),
                              scale: doubleTapZoom, size: size)
            }
        }
    }

    /// Keeps the zoomed figure from being dragged out of its frame.
    private func clamped(_ offset: CGSize, scale: CGFloat, size: CGSize) -> CGSize {
        let maxX = (scale - 1) * size.width / 2
        let maxY = (scale - 1) * size.height / 2
        return CGSize(width: min(max(offset.width, -maxX), maxX), height: min(max(offset.height, -maxY), maxY))
    }

    // MARK: - Hit testing

    // CLAUDE  Date 12/17/2026
    // Taps are resolved here, not per shape, so one gesture can tell a tap from a double-tap or a
    // pan: the point is mapped back through the zoom/pan, then tested against each zone path,
    // topmost first (so the rectus femoris strip wins over the vasti). A near miss within
    // `tapSlop` of a zone still counts, because front delts and serratus are thin. Empty space clears.
    private func select(at point: CGPoint, size: CGSize) {
        selected = zone(at: point, size: size)
    }

    private func zone(at point: CGPoint, size: CGSize) -> MuscleZone? {
        let scale = zoom
        let offset = clamped(pan, scale: scale, size: size)
        let local = CGPoint(x: size.width / 2 + (point.x - size.width / 2 - offset.width) / scale,
                            y: size.height / 2 + (point.y - size.height / 2 - offset.height) / scale)
        let toPoints = CGAffineTransform(scaleX: size.width, y: size.height)
        let paths = layout.zones.reversed().map { ($0.zone, $0.path.applying(toPoints)) }
        if let hit = paths.first(where: { $0.1.contains(local) }) { return hit.0 }
        let slop = StrokeStyle(lineWidth: 2 * tapSlop / scale, lineJoin: .round)
        return paths.first(where: { $0.1.strokedPath(slop).contains(local) })?.0
    }
}

// MARK: - Preview

private struct BodyMapPreviewHost: View {
    @State private var face: BodyFace = .front
    @State private var selected: MuscleZone? = .sideDelt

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
        VStack {
            BodyMapView(values: values, face: $face, selected: $selected)
            Text(selected?.title ?? "No zone selected")
                .font(.footnote)
        }
        .padding()
    }
}

#Preview {
    BodyMapPreviewHost()
        .environmentObject(ThemeManager())
}
