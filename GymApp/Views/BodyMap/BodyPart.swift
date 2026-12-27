import SwiftUI

// CLAUDE  Date 12/17/2026
// The plain types the generated art file is written in, plus the layout BodyMapView draws
// from. Hand-written on purpose: only BodyMapPaths.generated.swift is rebuilt when the art
// pack changes, so nothing here ever names a specific pack. Coordinates are 0...1 per face.

enum BodyFace: String, CaseIterable, Identifiable {
    case front, back

    var id: String { rawValue }
    var title: String { self == .front ? "Front" : "Back" }
}

enum BodySide { case left, right, center }

enum PathOp {
    case m(Double, Double)
    case l(Double, Double)
    case c(Double, Double, Double, Double, Double, Double)
    case z
}

/// One region of the figure as the art script wrote it (slug like "quads", plus a side).
struct BodyPart {
    let slug: String
    let side: BodySide
    let ops: [PathOp]

    /// The outline in the face's unit square (0...1 on both axes).
    var unitPath: Path {
        var path = Path()
        for op in ops {
            switch op {
            case .m(let x, let y): path.move(to: CGPoint(x: x, y: y))
            case .l(let x, let y): path.addLine(to: CGPoint(x: x, y: y))
            case .c(let x1, let y1, let x2, let y2, let x3, let y3):
                path.addCurve(to: CGPoint(x: x3, y: y3),
                              control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
            case .z: path.closeSubpath()
            }
        }
        return path
    }
}

/// A unit-square path drawn into whatever rect the shape is given.
struct BodyPartShape: Shape {
    let unitPath: Path

    func path(in rect: CGRect) -> Path {
        unitPath.applying(CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY))
    }
}

// CLAUDE  Date 12/17/2026
// One face of the figure grouped for drawing: every non-zone part, then one combined path per
// muscle zone (both sides, every slug), in the art's draw order so the rectus femoris strip lands
// on top of the vasti. Built once per face and cached. A slug no zone claims is drawn as neutral.
struct BodyMapLayout {
    struct Zone: Identifiable {
        let zone: MuscleZone
        let path: Path          // unit square
        let bounds: CGRect      // unit square
        var id: MuscleZone { zone }
    }

    let neutral: [Path]
    /// Thin filled finger/toe contours, drawn faintly without an additional outline.
    let details: [Path]
    let zones: [Zone]
    // CLAUDE  Date 12/27/2026
    // The same parts split by area (one arm, one leg, the torso) for the zoomed-in map: its
    // muscles, one side only, and the plain parts that belong with them (elbow, hand, knee...).
    private let regionZones: [BodyRegion: [Zone]]
    private let regionNeutral: [BodyRegion: [Path]]
    private let regionDetails: [BodyRegion: [Path]]
    /// The plain parts no area owns: the outline, head and neck.
    let sharedNeutral: [Path]

    private static let zoneForSlug: [String: MuscleZone] = {
        var table: [String: MuscleZone] = [:]
        for zone in MuscleZone.allCases {
            for slug in zone.bodyMapSlugs { table[slug] = zone }
        }
        return table
    }()

    init(parts: [BodyPart]) {
        var neutral: [Path] = []
        var details: [Path] = []
        var order: [MuscleZone] = []
        var combined: [MuscleZone: Path] = [:]
        var sided: [BodyRegion: [(zone: MuscleZone, path: Path)]] = [:]
        var sidedNeutral: [BodyRegion: [Path]] = [:]
        var sidedDetails: [BodyRegion: [Path]] = [:]
        var shared: [Path] = []
        for part in parts {
            if let zone = Self.zoneForSlug[part.slug] {
                if combined[zone] == nil { order.append(zone); combined[zone] = Path() }
                combined[zone]!.addPath(part.unitPath)
                let region = BodyRegion.containing(zone, side: part.side)
                if let index = sided[region]?.firstIndex(where: { $0.zone == zone }) {
                    sided[region]![index].path.addPath(part.unitPath)
                } else {
                    sided[region, default: []].append((zone, part.unitPath))
                }
            } else if part.slug.hasPrefix("neutral-") && part.slug.hasSuffix("-detail") {
                details.append(part.unitPath)
                if let region = BodyRegion.containing(neutralSlug: part.slug, side: part.side) {
                    sidedDetails[region, default: []].append(part.unitPath)
                }
            } else {
                neutral.append(part.unitPath)
                if let region = BodyRegion.containing(neutralSlug: part.slug, side: part.side) {
                    sidedNeutral[region, default: []].append(part.unitPath)
                } else {
                    shared.append(part.unitPath)
                }
            }
        }
        self.neutral = neutral
        self.details = details
        self.zones = order.map { Zone(zone: $0, path: combined[$0]!, bounds: combined[$0]!.boundingRect) }
        self.regionZones = sided.mapValues { list in
            list.map { Zone(zone: $0.zone, path: $0.path, bounds: $0.path.boundingRect) }
        }
        self.regionNeutral = sidedNeutral
        self.regionDetails = sidedDetails
        self.sharedNeutral = shared
    }

    func zones(in region: BodyRegion) -> [Zone] { regionZones[region] ?? [] }
    func neutral(in region: BodyRegion) -> [Path] { regionNeutral[region] ?? [] }
    func details(in region: BodyRegion) -> [Path] { regionDetails[region] ?? [] }
    func draws(_ zone: MuscleZone) -> Bool { zones.contains { $0.zone == zone } }

    /// What the map zooms to: the area's muscles, without the hand or foot, so they come out larger.
    func focusRect(of region: BodyRegion) -> CGRect? {
        Self.union(zones(in: region).map(\.bounds))
    }

    /// Everything that counts as the area for a tap on the whole body, hand and foot included.
    func frame(of region: BodyRegion) -> CGRect? {
        Self.union(zones(in: region).map(\.bounds) + neutral(in: region).map(\.boundingRect))
    }

    private static func union(_ rects: [CGRect]) -> CGRect? {
        rects.isEmpty ? nil : rects.dropFirst().reduce(rects[0]) { $0.union($1) }
    }

    static let front = BodyMapLayout(parts: BodyMapArt.front)
    static let back = BodyMapLayout(parts: BodyMapArt.back)

    static func layout(for face: BodyFace) -> BodyMapLayout {
        face == .front ? front : back
    }
}
