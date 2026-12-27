import SwiftUI

// CLAUDE  Date 12/27/2026
// The areas the body map zooms into: tap an area first, then a muscle inside it. Left and right
// are the person's own, so on the front view the left arm is on the right of the screen. The
// app scores a muscle, not a side, so both arms (and both legs) always show the same numbers.
enum BodyRegion: String, CaseIterable, Identifiable {
    case torso, leftArm, rightArm, leftLeg, rightLeg

    var id: String { rawValue }

    /// "Torso (front)" and "Torso (back)" are separate areas; an arm or leg is one with two views.
    func title(on face: BodyFace) -> String {
        switch self {
        case .torso:    return "Torso (\(face.title.lowercased()))"
        case .leftArm:  return "Left arm"
        case .rightArm: return "Right arm"
        case .leftLeg:  return "Left leg"
        case .rightLeg: return "Right leg"
        }
    }

    var isLimb: Bool { self != .torso }

    private enum Part { case torso, arm, leg }

    private static func part(of zone: MuscleZone) -> Part {
        switch zone {
        case .chestUpper, .chestLower, .lats, .upperTraps, .midTraps, .spinalErectors,
             .abs, .obliques, .serratus:
            return .torso
        case .frontDelt, .sideDelt, .rearDelt, .biceps, .tricepsLong, .tricepsShort,
             .forearmFlexors, .forearmExtensors:
            return .arm
        case .quadsRectusFemoris, .quadsVasti, .hamstrings, .gluteMax, .gluteMed, .adductors,
             .gastrocnemius, .soleus:
            return .leg
        }
    }

    private static func region(_ part: Part, _ side: BodySide) -> BodyRegion {
        switch part {
        case .torso: return .torso
        case .arm:   return side == .right ? .rightArm : .leftArm
        case .leg:   return side == .right ? .rightLeg : .leftLeg
        }
    }

    static func containing(_ zone: MuscleZone, side: BodySide) -> BodyRegion {
        region(part(of: zone), side)
    }

    /// The area a non-muscle part moves with (elbow and hand with the arm, and so on), or nil for
    /// the head, neck and outline.
    static func containing(neutralSlug slug: String, side: BodySide) -> BodyRegion? {
        guard slug.hasPrefix("neutral-"), side != .center else { return nil }
        if ["hand", "elbow"].contains(where: slug.contains) { return region(.arm, side) }
        if ["hip", "knee", "shin", "foot"].contains(where: slug.contains) { return region(.leg, side) }
        return nil
    }

    // CLAUDE  Date 12/27/2026
    // The muscles listed for an area. The torso lists the side you are looking at; an arm or leg
    // lists all of its muscles, front and back, and picking one turns the figure if needed.
    func zones(on face: BodyFace) -> [MuscleZone] {
        let mine = MuscleZone.allCases.filter { contains($0) }
        return isLimb ? mine : mine.filter { BodyMapLayout.layout(for: face).draws($0) }
    }

    func contains(_ zone: MuscleZone) -> Bool {
        self == Self.containing(zone, side: self == .rightArm || self == .rightLeg ? .right : .left)
    }
}

// CLAUDE  Date 12/27/2026
// Where a body map is looking: the whole body, one area, or one muscle in it. Screens keep it in
// state and draw from it; the rules (what Back does, which side a muscle is on) live here so
// they can be checked without a view.
struct BodyMapFocus: Equatable {
    private(set) var face: BodyFace = .front
    private(set) var region: BodyRegion?
    private(set) var zone: MuscleZone?

    /// Turns the figure and stays in the same area. A picked muscle the new side doesn't show is
    /// let go, since its highlight would be gone.
    mutating func turn(to newFace: BodyFace) {
        face = newFace
        if let zone, !BodyMapLayout.layout(for: newFace).draws(zone) { self.zone = nil }
    }

    mutating func open(_ newRegion: BodyRegion) {
        region = newRegion
        zone = nil
    }

    /// Goes straight to a muscle (from a list row or a tap): keeps the area and side already on
    /// screen when they show it, otherwise moves to ones that do.
    mutating func open(_ newZone: MuscleZone) {
        if region?.contains(newZone) != true {
            region = BodyRegion.containing(newZone, side: .left)
        }
        if !BodyMapLayout.layout(for: face).draws(newZone) {
            face = face == .front ? .back : .front
        }
        zone = newZone
    }

    /// Muscle to area to whole body.
    mutating func back() {
        if zone != nil { zone = nil } else { region = nil }
    }

    /// Lets go of the muscle but stays zoomed in.
    mutating func clearZone() { zone = nil }

    var title: String? { zone?.title ?? region?.title(on: face) }
    var backTitle: String? {
        guard let region else { return nil }
        return zone == nil ? "Whole body" : region.title(on: face)
    }
}

// CLAUDE  Date 12/27/2026
// The zoom itself: where the full figure has to be drawn (in points, often larger than the
// viewport) so that `focus`, a rect in the art's unit square, fills the viewport with a margin.
// nil shows the whole body. The figure is laid out at this size, so lines stay sharp and thin.
enum BodyMapCamera {
    static func figureFrame(focus: CGRect?, in viewport: CGSize) -> CGRect {
        let aspect = CGFloat(BodyMapArt.aspectRatio)
        guard viewport.width > 0, viewport.height > 0 else { return .zero }
        let height = min(viewport.height, viewport.width / aspect)
        var size = CGSize(width: height * aspect, height: height)
        var center = CGPoint(x: 0.5, y: 0.5)
        if let focus, focus.width > 0, focus.height > 0 {
            let scale = max(1, min(viewport.width * 0.92 / (focus.width * size.width),
                                   viewport.height * 0.92 / (focus.height * size.height)))
            size = CGSize(width: size.width * scale, height: size.height * scale)
            center = CGPoint(x: focus.midX, y: focus.midY)
        }
        return CGRect(x: viewport.width / 2 - center.x * size.width,
                      y: viewport.height / 2 - center.y * size.height,
                      width: size.width, height: size.height)
    }
}

// MARK: - Hit testing

extension BodyMapLayout {
    /// The area under a tap on the whole body: the muscle touched, else the area whose frame holds
    /// the point (so gaps and hands count). nil on the head and away from the figure.
    func region(at point: CGPoint, figure: CGRect, slop: CGFloat) -> BodyRegion? {
        guard figure.width > 0, figure.height > 0 else { return nil }
        let unit = CGPoint(x: (point.x - figure.minX) / figure.width,
                           y: (point.y - figure.minY) / figure.height)
        for region in BodyRegion.allCases where zones(in: region).contains(where: { $0.path.contains(unit) }) {
            return region
        }
        // Arms first: their frames touch the wider torso and hip frames.
        let order: [BodyRegion] = [.leftArm, .rightArm, .leftLeg, .rightLeg, .torso]
        return order.first { region in
            guard let frame = frame(of: region) else { return false }
            return frame.insetBy(dx: -slop / figure.width, dy: -slop / figure.height).contains(unit)
        }
    }

    // CLAUDE  Date 12/27/2026
    // The muscle under a tap inside an area. An exact hit wins, topmost first (the rectus femoris
    // strip sits on the vasti); otherwise the closest muscle within `slop` points, tried in
    // widening steps so a near miss goes to the nearer one. Other areas are never picked.
    func zone(at point: CGPoint, in region: BodyRegion, figure: CGRect, slop: CGFloat) -> MuscleZone? {
        let toPoints = CGAffineTransform(a: figure.width, b: 0, c: 0, d: figure.height,
                                         tx: figure.minX, ty: figure.minY)
        let paths = zones(in: region).reversed().map { ($0.zone, $0.path.applying(toPoints)) }
        if let hit = paths.first(where: { $0.1.contains(point) }) { return hit.0 }
        for step in 1...4 {
            let style = StrokeStyle(lineWidth: 2 * slop * CGFloat(step) / 4, lineJoin: .round)
            if let near = paths.first(where: { $0.1.strokedPath(style).contains(point) }) { return near.0 }
        }
        return nil
    }
}
