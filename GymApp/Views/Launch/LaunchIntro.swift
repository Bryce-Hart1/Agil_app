import SwiftUI
import UIKit

// CLAUDE  Date 12/30/2026
// The three nav bar controls the startup name turns into: left button, mode pill, right button.
enum LaunchSlot: String, CaseIterable, Identifiable {
    case leading, pill, trailing

    var id: Self { self }
}

// CLAUDE  Date 12/30/2026
// Knows where those three controls really are. They live in a UIKit nav bar, so each carries an
// invisible UIView, and its window frame is read at the moment the letters set off.
@MainActor
final class LaunchSlots {
    static let shared = LaunchSlots()

    private let probes = NSMapTable<NSString, UIView>.strongToWeakObjects()

    fileprivate func register(_ probe: UIView, for slot: LaunchSlot) {
        probes.setObject(probe, forKey: slot.rawValue as NSString)
    }

    /// Window frames of all three controls, or nil if any of them isn't on screen yet.
    func frames() -> [LaunchSlot: CGRect]? {
        var frames: [LaunchSlot: CGRect] = [:]
        for slot in LaunchSlot.allCases {
            guard let probe = probes.object(forKey: slot.rawValue as NSString),
                  probe.window != nil, !probe.bounds.isEmpty else { return nil }
            frames[slot] = probe.convert(probe.bounds, to: nil)
        }
        return frames
    }
}

private struct LaunchSlotProbe: UIViewRepresentable {
    let slot: LaunchSlot

    func makeUIView(context: Context) -> ProbeView { ProbeView(slot: slot) }
    func updateUIView(_ view: ProbeView, context: Context) {}

    // CLAUDE  Date 12/30/2026
    // Registers on entering the window, so the screen actually showing always owns the slot,
    // even if a tapped reminder swaps Workouts for Journal during launch.
    final class ProbeView: UIView {
        private let slot: LaunchSlot

        init(slot: LaunchSlot) {
            self.slot = slot
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { LaunchSlots.shared.register(self, for: slot) }
        }
    }
}

private struct LaunchIntroPlayingKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    // CLAUDE  Date 12/30/2026
    // True while the startup animation covers the app. Anything that announces itself at launch
    // (the pill's daily bonus, the motion card) waits on this so it isn't played unseen.
    var launchIntroPlaying: Bool {
        get { self[LaunchIntroPlayingKey.self] }
        set { self[LaunchIntroPlayingKey.self] = newValue }
    }
}

extension View {
    /// Marks a nav bar control as one the startup name turns into.
    func launchSlot(_ slot: LaunchSlot) -> some View {
        background(LaunchSlotProbe(slot: slot).accessibilityHidden(true))
    }
}

// CLAUDE  Date 12/30/2026
// The startup animation: AGIL lights up in neon and rises into the three nav bar controls. A and
// L fade into the side buttons, G and I bend into the pill's outline, then the page fades in.
// Reduce Motion, or a control that can't be located, gets a plain fade instead.
struct LaunchIntro: View {
    let theme: AppTheme
    let onFinish: () -> Void

    @Environment(\.reduceMotion) private var reduceMotion
    @State private var stage = Stage.blank
    /// Where the letters are headed, in window coordinates. Empty until they set off.
    @State private var targets: [LaunchSlot: CGRect] = [:]

    private enum Stage: Int {
        case blank, name, travelling, buttons, page
    }

    private struct Letter: Identifiable {
        let id: Int
        let glyph: NeonGlyph
        let slot: LaunchSlot
        /// Distance from the middle of the word.
        let offset: CGFloat
        /// Distance from the middle of the letters sharing its slot (G and I share the pill).
        let slotOffset: CGFloat
    }

    private static let letterHeight: CGFloat = 54
    private static let letterGap: CGFloat = 15
    /// How small a letter gets by the time it reaches its button: roughly icon height.
    private static let landedScale: CGFloat = 0.4
    // CLAUDE  Date 12/30/2026
    // Tube thickness and brightness, at rest and on arrival. The landed thickness is before
    // landedScale, so it finishes as a hairline of about 1pt.
    private static let restTube: CGFloat = 7
    private static let landedTube: CGFloat = 2.5
    private static let landedOpacity: Double = 0.2
    // CLAUDE  Date 12/30/2026
    // G and I end as the pill's rim, so they finish at the real rim's thickness (ModeNotch's
    // RimTrace) and stay bright enough to see the outline close.
    private static let rimTube: CGFloat = 1.5
    private static let rimOpacity: Double = 0.85

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let landing = targets.mapValues { $0.offsetBy(dx: -origin.x, dy: -origin.y) }
            let middle = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            ZStack {
                cover(landing: landing)
                ForEach(Self.letters.filter { $0.slot != .pill }) { letter in
                    sideLetter(letter, landing: landing[letter.slot], middle: middle)
                }
                middleLetters(landing: landing[.pill], middle: middle)
            }
        }
        .ignoresSafeArea()
        // The page takes touches as soon as it starts to appear.
        .allowsHitTesting(stage != .page)
        .accessibilityHidden(true)
        .task { await play() }
    }

    // CLAUDE  Date 12/30/2026
    // The theme background, with a soft hole over each control. Opening the holes is what turns
    // the letters into the REAL buttons, so there are no copies to keep in step with the nav bar.
    private func cover(landing: [LaunchSlot: CGRect]) -> some View {
        ZStack {
            theme.background
            ForEach(LaunchSlot.allCases) { slot in
                if let rect = landing[slot] {
                    // The side buttons' frames are icon-sized, so open enough for the glass
                    // circle iOS 26 draws around them. The pill only needs room for its rim.
                    let size = slot == .pill ? CGSize(width: rect.width + 12, height: rect.height + 12)
                                             : CGSize(width: 52, height: 52)
                    Capsule()
                        .fill(.white)
                        .frame(width: size.width, height: size.height)
                        .position(x: rect.midX, y: rect.midY)
                        .blur(radius: 3)
                        .opacity(stage == .buttons || stage == .page ? 1 : 0)
                        .blendMode(.destinationOut)
                }
            }
        }
        .compositingGroup()
        .opacity(stage == .page ? 0 : 1)
    }

    // CLAUDE  Date 12/30/2026
    // A or L. Thickness and opacity change in the same animation as the position, so they track
    // the climb exactly.
    private func sideLetter(_ letter: Letter, landing: CGRect?, middle: CGPoint) -> some View {
        lit(tube: landing == nil ? Self.restTube : Self.landedTube) { thickness in
            NeonTube(glyph: letter.glyph, thickness: thickness)
        }
        .frame(width: letter.glyph.aspect * Self.letterHeight, height: Self.letterHeight)
        .scaleEffect(landing == nil ? 1 : Self.landedScale)
        .opacity(letterOpacity)
        .position(x: landing?.midX ?? middle.x + letter.offset, y: landing?.midY ?? middle.y)
    }

    // CLAUDE  Date 12/30/2026
    // G and I as one drawing that bends into the pill's outline on the way up. The outline stays
    // lit while the real pill appears inside it, then fades with the cover to leave the real rim.
    private func middleLetters(landing: CGRect?, middle: CGPoint) -> some View {
        lit(tube: landing == nil ? Self.restTube : Self.rimTube,
            glow: landing == nil ? 1 : 0.4) { thickness in
            PillMorph(letters: Self.middleOutlines, pill: landing?.size ?? .zero,
                      progress: landing == nil ? 0 : 1, thickness: thickness)
        }
        .frame(width: landing?.width ?? Self.letterHeight * 2, height: Self.letterHeight)
        .opacity(middleOpacity)
        .position(x: landing?.midX ?? middle.x + Self.middleOffset, y: landing?.midY ?? middle.y)
    }

    // CLAUDE  Date 12/30/2026
    // The neon look, shared by every letter: two blurred halos, the accent tube, and a hot white
    // core. `glow` shrinks the halos for a drawing that isn't being scaled down as a whole.
    private func lit<Tube: Shape>(tube: CGFloat, glow: CGFloat = 1,
                                  _ shape: (CGFloat) -> Tube) -> some View {
        ZStack {
            shape(tube * 1.5)
                .fill(theme.accent.opacity(0.55))
                .blur(radius: 14 * glow)
            shape(tube)
                .fill(theme.accent.opacity(0.8))
                .blur(radius: 4 * glow)
            shape(tube)
                .fill(theme.accent)
            shape(tube * 0.32)
                .fill(.white.opacity(0.9))
        }
    }

    private var middleOpacity: Double {
        switch stage {
        case .name:                 return 1
        case .travelling, .buttons: return Self.rimOpacity
        case .blank, .page:         return 0
        }
    }

    private var letterOpacity: Double {
        switch stage {
        case .name:                   return 1
        case .travelling:             return Self.landedOpacity
        case .blank, .buttons, .page: return 0
        }
    }

    // CLAUDE  Date 12/30/2026
    // The timeline, about 2s end to end. The buttons start to show just before the letters land,
    // and the page waits for the pill's outline to close. Side effect: calls onFinish, which
    // removes this view.
    private func play() async {
        withAnimation(.easeOut(duration: 0.3)) { stage = .name }
        await pause(0.7)

        if !reduceMotion, let frames = LaunchSlots.shared.frames() {
            // A curve rather than a spring: a spring covers most of the distance at once, which
            // would hide the thinning and the morph.
            withAnimation(.timingCurve(0.35, 0, 0.45, 1, duration: 0.85)) {
                targets = frames
                stage = .travelling
            }
            await pause(0.62)
            withAnimation(.easeInOut(duration: 0.26)) { stage = .buttons }
            await pause(0.3)
        }

        withAnimation(.easeOut(duration: 0.4)) { stage = .page }
        await pause(0.4)
        onFinish()
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    // CLAUDE  Date 12/30/2026
    // Works out where each letter sits in the word. Letters are placed one by one because each
    // has to fly off on its own.
    private static let letters: [Letter] = {
        let parts: [(glyph: NeonGlyph, slot: LaunchSlot)] = [
            (.a, .leading), (.g, .pill), (.i, .pill), (.l, .trailing)
        ]
        let widths = parts.map { $0.glyph.aspect * letterHeight }
        let total = widths.reduce(0, +) + letterGap * CGFloat(parts.count - 1)

        var spans: [(start: CGFloat, end: CGFloat)] = []
        var x = -total / 2
        for width in widths {
            spans.append((x, x + width))
            x += width + letterGap
        }

        return parts.indices.map { index in
            let slot = parts[index].slot
            let shared = parts.indices.filter { parts[$0].slot == slot }.map { spans[$0] }
            let slotMiddle = ((shared.first?.start ?? 0) + (shared.last?.end ?? 0)) / 2
            let middle = (spans[index].start + spans[index].end) / 2
            return Letter(id: index, glyph: parts[index].glyph, slot: slot,
                          offset: middle, slotOffset: middle - slotMiddle)
        }
    }()

    /// Where the middle of the G and I pair sits, measured from the middle of the word.
    private static let middleOffset: CGFloat =
        letters.first { $0.slot == .pill }.map { $0.offset - $0.slotOffset } ?? 0

    /// G and I traced as points around the middle of the pair, in that order, for PillMorph.
    private static let middleOutlines: [[CGPoint]] = letters.filter { $0.slot == .pill }.map {
        let width = $0.glyph.aspect * letterHeight
        return $0.glyph.trace(in: CGRect(x: $0.slotOffset - width / 2, y: -letterHeight / 2,
                                         width: width, height: letterHeight))
    }
}

// CLAUDE  Date 12/30/2026
// The four letters of the name as single-line drawings, the way a neon tube is bent. Drawn by
// hand rather than set in a font because a font's strokes can't be thinned smoothly.
private enum NeonGlyph {
    case a, g, i, l

    /// Width as a fraction of the letter height.
    var aspect: CGFloat {
        switch self {
        case .a: return 0.86
        case .g: return 0.90
        case .i: return 0.14
        case .l: return 0.56
        }
    }

    func centerline(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        switch self {
        case .a:
            path.move(to: point(0, 1))
            path.addLine(to: point(0.5, 0))
            path.addLine(to: point(1, 1))
            path.move(to: point(0.17, 0.66))
            path.addLine(to: point(0.83, 0.66))
        case .g:
            // From the upper right, over the top, round to the middle right, then the bar in.
            path.addArc(center: .zero, radius: 1,
                        startAngle: .degrees(-50), endAngle: .degrees(0), clockwise: true)
            path.addLine(to: CGPoint(x: 0.15, y: 0))
            path = path.applying(CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .scaledBy(x: rect.width / 2, y: rect.height / 2))
        case .i:
            path.move(to: point(0.5, 0))
            path.addLine(to: point(0.5, 1))
        case .l:
            path.move(to: point(0, 0))
            path.addLine(to: point(0, 1))
            path.addLine(to: point(1, 1))
        }
        return path
    }

    /// The letter as evenly spaced points along its line, in drawing order.
    func trace(in rect: CGRect) -> [CGPoint] {
        let line = centerline(in: rect)
        return (0..<PillMorph.pointCount).map { index in
            let end = max(CGFloat(index) / CGFloat(PillMorph.pointCount - 1), 0.001)
            return line.trimmedPath(from: 0, to: end).currentPoint
                ?? CGPoint(x: rect.midX, y: rect.midY)
        }
    }
}

// CLAUDE  Date 12/30/2026
// A letter given a tube thickness. The thickness is the animatable part, which is what lets the
// letters slim down smoothly while they travel.
private struct NeonTube: Shape {
    let glyph: NeonGlyph
    var thickness: CGFloat

    var animatableData: CGFloat {
        get { thickness }
        set { thickness = newValue }
    }

    func path(in rect: CGRect) -> Path {
        glyph.centerline(in: rect)
            .strokedPath(StrokeStyle(lineWidth: max(thickness, 0.1),
                                     lineCap: .round, lineJoin: .round))
    }
}

// CLAUDE  Date 12/30/2026
// Bends G and I into the pill. Every point on a letter slides to its partner on the outline: G
// opens into the left half, I bows out into the right half. Both run top to bottom, so the tubes
// unbend without crossing and meet at the pill's top and bottom centre.
private struct PillMorph: Shape {
    static let pointCount = 72

    var progress: CGFloat
    var thickness: CGFloat
    private let letters: [[CGPoint]]
    private let halves: [[CGPoint]]

    init(letters: [[CGPoint]], pill: CGSize, progress: CGFloat, thickness: CGFloat) {
        self.letters = letters
        self.halves = [Self.half(of: pill, side: -1), Self.half(of: pill, side: 1)]
        self.progress = progress
        self.thickness = thickness
    }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, thickness) }
        set {
            progress = newValue.first
            thickness = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let climb = min(max(progress, 0), 1)
        // The bend lags the climb a little, so the letters stay readable as they set off.
        let bend = pow(climb, 1.4)
        let keep = (1 - 0.35 * climb) * (1 - bend)

        var path = Path()
        for (letter, half) in zip(letters, halves) {
            var points: [CGPoint] = []
            for (from, to) in zip(letter, half) {
                points.append(CGPoint(x: rect.midX + from.x * keep + to.x * bend,
                                      y: rect.midY + from.y * keep + to.y * bend))
            }
            path.addLines(points)
        }
        return path.strokedPath(StrokeStyle(lineWidth: max(thickness, 0.1),
                                            lineCap: .round, lineJoin: .round))
    }

    // CLAUDE  Date 12/30/2026
    // Half a capsule's outline as evenly spaced points around its centre: along the top from the
    // middle, round the end cap, and back along the bottom. `side` is -1 for left, 1 for right.
    private static func half(of size: CGSize, side: CGFloat) -> [CGPoint] {
        let radius = size.height / 2
        let run = max(size.width / 2 - radius, 0)
        let cap = CGFloat.pi * radius
        return (0..<pointCount).map { index in
            let distance = (2 * run + cap) * CGFloat(index) / CGFloat(pointCount - 1)
            if distance <= run {
                return CGPoint(x: side * distance, y: -radius)
            }
            if distance < run + cap {
                let angle = (distance - run) / radius
                return CGPoint(x: side * (run + radius * sin(angle)), y: -radius * cos(angle))
            }
            return CGPoint(x: side * (2 * run + cap - distance), y: radius)
        }
    }
}
