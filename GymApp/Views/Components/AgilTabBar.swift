import SwiftUI

// Claude  Date 07/21/2026
// The app's own bottom tab bar: a SOLID, full-width rectangle flush with the
// bottom edge (Spotify / Instagram / adidas Running style), replacing the iOS 26
// floating "liquid glass" pill the system TabView draws. The system bar can't be
// made opaque/edge-to-edge under iOS 26's design (UITabBarAppearance background
// customisation is ignored there), so RootTabView hides it with
// .toolbar(.hidden, for: .tabBar) on every tab and mounts this as a bottom
// safe-area inset instead. Both worlds (lifting + nutrition) use it — the item
// list is the only thing that differs.

// Claude  Date 07/21/2026
// One bar item. Declared once and used for BOTH the (hidden) native .tabItem and
// this bar, so the icon/title for a tab lives in exactly one place. `tour` is the
// spotlight target the tour points at, if any — the buttons report real frames
// now, where the native tab items could only be approximated (see TourTarget).
struct AgilTabItem: Identifiable, Hashable {
    /// Identifies the SCREEN, globally unique across both worlds (see activeTabTag). The
    /// TabView child is tagged by `position` instead.
    let tag: Int
    // CLAUDE  Date 09/20/2026
    // The bar SLOT (1...4) this item occupies. Position is what RootTabView holds and what
    // a world flip preserves, so Journal (position 1) lands on Workouts (position 1).
    let position: Int
    let title: String
    let icon: Icon
    let tour: TourTarget?

    // Icons are a mix of SF Symbols and Bryce's custom template assets.
    enum Icon: Hashable {
        case system(String)
        case asset(String)
    }

    var id: Int { tag }

    // Claude  Date 07/21/2026
    // The icon at bar size. Custom assets are vector SVGs with a template
    // rendering intent, so they resize cleanly and pick up the tint; SF Symbols
    // are left as text-sized glyphs (resizing those throws off their optical
    // weight). Both land in the same 26pt box so the row stays on one baseline.
    @ViewBuilder var image: some View {
        switch icon {
        case .system(let name):
            Image(systemName: name)
                .font(.system(size: 21, weight: .regular))
                .frame(width: 26, height: 26)
        case .asset(let name):
            Image(name)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .frame(width: 26, height: 26)
        }
    }

    /// The label handed to the native `.tabItem` (kept as a safety net in case a
    /// future OS ignores the hide-the-tab-bar request).
    var label: some View {
        Label { Text(title) } icon: { icon.plainImage }
    }
}

extension AgilTabItem.Icon {
    // Unstyled image, for the native tab item (UIKit does its own sizing there).
    @ViewBuilder var plainImage: some View {
        switch self {
        case .system(let name): Image(systemName: name)
        case .asset(let name):  Image(name)
        }
    }
}

// Claude  Date 07/21/2026 last changed: 09/22/2026 by: CLAUDE
// The two worlds' tab sets. `tag` identifies a screen (unique across worlds); `position`
// is its bar slot, which is also the TabView tag and what a world flip preserves
// (Journal 1 ↔ Workouts 1).
extension AgilTabItem {
    static let workouts = AgilTabItem(tag: 1, position: 1, title: "Workouts",
                                      icon: .system("dumbbell"), tour: .tabWorkouts)
    static let build = AgilTabItem(tag: 2, position: 2, title: "Build",
                                   icon: .asset("hammer"), tour: .tabBuild)
    static let progress = AgilTabItem(tag: 3, position: 3, title: "Progress",
                                      icon: .asset("chart-scatter"), tour: .tabProgress)
    // CLAUDE  Date 09/05/2026
    // ONE Profile item, not one per world. The two were already identical in every
    // field, and RootTabView now mounts a single shared ProfileView outside the
    // world conditional so it is never torn down on a mode switch.
    static let profile = AgilTabItem(tag: 4, position: 4, title: "Profile",
                                     icon: .asset("user-circle-dashed"), tour: .tabProfile)

    // CLAUDE  Date 09/20/2026 last changed: 09/22/2026 by: CLAUDE
    // Nutrition's tags are 1x so every screen's tag is unique — it's how each ModeNotch
    // tells it's the visible one (activeTabTag). The TabView itself is tagged by
    // `position`; see agilTab below.
    static let journal = AgilTabItem(tag: 11, position: 1, title: "Journal",
                                     icon: .asset("book-open-text"), tour: .tabJournal)
    static let foods = AgilTabItem(tag: 12, position: 2, title: "Foods",
                                   icon: .asset("orange"), tour: nil)
    static let log = AgilTabItem(tag: 13, position: 3, title: "Log",
                                 icon: .asset("scroll"), tour: .tabLog)

    static func items(for mode: AppMode) -> [AgilTabItem] {
        switch mode {
        case .lifting:   return [.workouts, .build, .progress, .profile]
        case .nutrition: return [.journal, .foods, .log, .profile]
        }
    }

    // CLAUDE  Date 09/20/2026 last changed: 09/22/2026 by: CLAUDE
    // Both worlds' items, so any tag the bar hands back resolves to its position.
    static let allItems: [AgilTabItem] = [.workouts, .build, .progress, .profile,
                                          .journal, .foods, .log]

    // CLAUDE  Date 09/20/2026
    // The two halves of the position ↔ mounted-tag mapping. Falling back to the
    // world's first tab (rather than trapping) keeps an unknown position harmless.
    static func tag(position: Int, mode: AppMode) -> Int {
        let world = items(for: mode)
        return (world.first { $0.position == position } ?? world[0]).tag
    }

    static func position(tag: Int) -> Int {
        allItems.first { $0.tag == tag }?.position ?? 1
    }

    // Claude  Date 07/24/2026
    // Which tag the Profile tab has in a given world. Profile stays in slot 4,
    // so switching modes preserves its position.
    // Exists so the unopened-achievements count can be addressed to "the Profile
    // tab" without RootTabView hardcoding a number that moves whenever a tab is
    // added to either set.
    static func profileTag(for mode: AppMode) -> Int { profile.tag }
}

struct AgilTabBar: View {
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.reduceMotion) private var reduceMotion

    let items: [AgilTabItem]
    @Binding var selection: Int
    // Claude  Date 07/24/2026
    // Unread counts to draw over tab icons, keyed by AgilTabItem.tag. Kept as a
    // plain map (rather than baked into AgilTabItem) so the bar stays a dumb
    // renderer with no opinion about achievements — RootTabView owns the meaning.
    // Defaulted so existing call sites and the preview compile unchanged.
    var badgeCounts: [Int: Int] = [:]

    // Claude  Date 07/21/2026 last changed: 09/17/2026 by: CLAUDE
    // Height of the item row — everything ABOVE the home-indicator inset, which
    // the bar's background fills separately. TourTarget.fallbackFrame reads this
    // so a synthesized tab spotlight lands on the real bar.
    // (09/17) 54 → 58, the 4pt going to `lineClearance` below, so the icons sit clear of
    // the accent line instead of tucking up under it. The cells keep their own 54pt.
    static let contentHeight: CGFloat = 58

    // CLAUDE  Date 09/17/2026
    // Room between the accent line on the top edge and the icons (Bryce, 9/17/26). Padding
    // rather than a smaller row, so nothing about a cell is compressed to make space.
    private static let lineClearance: CGFloat = 4

    // CLAUDE  Date 12/30/2026
    // The side-switch signal, all in one place to tweak: how far a tab rolls, the wait before the
    // first one goes, and the gap between neighbours. The light's own numbers are in SideSwitchLight.
    private static let rollDistance: CGFloat = 16
    private static let rollStart: Double = 0.08
    private static let rollStagger: Double = 0.22

    private var isFoodSide: Bool { items.contains(.journal) }

    // CLAUDE  Date 12/30/2026
    // Food's tabs live below the bar and Workouts' above it, so switching to Food rolls the row up
    // and switching back rolls it down. Reduce Motion gets a plain crossfade.
    private var roll: AnyTransition {
        reduceMotion ? .opacity
                     : .offset(y: isFoodSide ? Self.rollDistance : -Self.rollDistance)
                         .combined(with: .opacity)
    }

    // Tabs turn over in the direction the light travels: from the left going to Food, from the
    // right going to Workouts.
    private func rollAnimation(for item: AgilTabItem) -> Animation {
        guard !reduceMotion else { return .easeInOut(duration: 0.25) }
        let order = isFoodSide ? item.position - 1 : items.count - item.position
        return .spring(response: 0.36, dampingFraction: 0.78)
            .delay(Self.rollStart + Self.rollStagger * Double(order))
    }

    var body: some View {
        HStack(spacing: 0) {
            // CLAUDE  Date 12/30/2026
            // Keyed by slot, not screen, so the button stays put on a side switch and only what's
            // inside it rolls. Profile is the same screen on both sides, so it never moves.
            ForEach(items, id: \.position) { item in
                Button {
                    guard selection != item.tag else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    selection = item.tag
                } label: {
                    ZStack {
                        cell(for: item)
                            .id(item.tag)
                            .transition(roll)
                    }
                    .animation(rollAnimation(for: item), value: item.tag)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selection == item.tag ? [.isButton, .isSelected] : .isButton)
                // Claude  Date 07/21/2026
                // Real spotlight frames for the tour (the native tab items are
                // UIKit-hosted and couldn't carry a SwiftUI preference).
                // (12/30) On a clear background, because Foods has no target: wrapping the button
                // itself would rebuild it on a side switch and lose the roll.
                .background { Color.clear.modifier(TourTargetIfPresent(target: item.tour)) }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Self.lineClearance)
        .frame(height: Self.contentHeight)
        // Claude  Date 07/21/2026
        // The solid slab. `.ignoresSafeArea(edges: .bottom)` on the fill (not on
        // the bar itself) is what makes it read as flush with the bottom of the
        // screen: the colour runs under the home indicator while the icons stay
        // above it. The hairline is the only edge — no rounding, no shadow.
        .background(alignment: .top) {
            theme.current.surface
                .ignoresSafeArea(edges: .bottom)
        }
        // CLAUDE  Date 09/17/2026 last changed: 12/30/2026 by: CLAUDE
        // The top edge is the app's accent outline (Bryce, 9/17/26), the same line the pill and the
        // mini bar are ringed with. The line itself is static; (12/30) a light crosses it when the
        // app switches sides. See AccentRimLine and SideSwitchLight.
        .overlay(alignment: .top) {
            AccentRimLine(accent: theme.current.accent)
        }
        .overlay {
            if !reduceMotion {
                SideSwitchLight(accent: theme.current.accent, isFoodSide: isFoodSide)
            }
        }
    }

    // Claude  Date 07/21/2026
    // One tab cell. Cells split the width evenly (maxWidth: .infinity), which is
    // what gives the bar its even, edge-to-edge rhythm. Selected = accent tint +
    // a heavier label; unselected = secondary. contentShape makes the whole cell
    // tappable, not just the icon and text.
    private func cell(for item: AgilTabItem) -> some View {
        let isSelected = selection == item.tag
        return VStack(spacing: 3) {
            // Claude  Date 07/24/2026
            // The count rides on the ICON's 26pt box, not the whole cell, so it sits
            // tight to the glyph the way iOS draws tab badges. It's an overlay, so a
            // zero count (hidden) costs no layout and the row stays on one baseline.
            item.image
                // CLAUDE  Date 09/17/2026
                // Selected icons get the neon halo (Bryce, 9/17/26) — the same blurred-copy
                // glow as the outlines, before the badge overlay so the count stays sharp.
                .accentGlyphGlow(active: isSelected)
                .overlay(alignment: .topTrailing) {
                    TabBadge(count: badgeCounts[item.tag] ?? 0)
                        .offset(x: 9, y: -5)
                }
            Text(item.title)
                // Claude  Date 07/21/2026 — 11pt (was 10): the native bar's 10pt
                // felt undersized once the labels were ours to set. The scale
                // factor is the guard for the longest label ("Workouts") in the
                // 4-tab lifting bar, which is the tightest cell in the app.
                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(isSelected ? AnyShapeStyle(theme.current.accent)
                                    : AnyShapeStyle(Color.secondary))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }
}

// CLAUDE  Date 12/30/2026
// The light that crosses the bar's top line on a side switch. It rests just past one end (left for
// Workouts, right for Food) and slides to the other when the side changes, so it has no timers or
// state, and a quick double switch simply turns it around.
private struct SideSwitchLight: View {
    let accent: Color
    let isFoodSide: Bool

    private static let duration: Double = 0.72
    /// How much of the bar's width the light covers.
    private static let reach: CGFloat = 0.35
    private static let glowOpacity: Double = 0.55
    private static let glowHeight: CGFloat = 22

    var body: some View {
        GeometryReader { geo in
            let length = geo.size.width * Self.reach
            let past = length * 0.7
            ZStack {
                Ellipse()
                    .fill(accent.opacity(Self.glowOpacity))
                    .frame(width: length, height: Self.glowHeight)
                    .blur(radius: 9)
                Capsule()
                    .fill(LinearGradient(colors: [.white.opacity(0), .white, .white.opacity(0)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: length, height: 2)
            }
            .position(x: isFoodSide ? geo.size.width + past : -past,
                      y: AccentRimStyle.lineWidth / 2)
            .animation(.easeInOut(duration: Self.duration), value: isFoodSide)
        }
        // Cut off at the bar's ends so it can't show while resting, but free to glow above it.
        .mask { Rectangle().padding(.vertical, -40) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// Claude  Date 07/24/2026
// The red count over a tab icon — today only the Profile tab, carrying the number
// of achievements earned but not yet opened in the Achievement Book. Renders
// nothing at zero (so it never pushes the icon around), caps at "9+" to keep the
// pill circular, and rings itself in the bar's own surface colour so it stays
// legible where it overlaps the glyph. The explicit .foregroundStyle is required:
// the enclosing cell tints its whole subtree accent/secondary, which would
// otherwise recolour the count.
private struct TabBadge: View {
    @EnvironmentObject private var theme: ThemeManager

    let count: Int

    var body: some View {
        if count > 0 {
            Text(count > 9 ? "9+" : "\(count)")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .monospacedDigit()
                .padding(.horizontal, 4)
                .frame(minWidth: 16, minHeight: 16)
                .background(Color.red, in: Capsule())
                .overlay(Capsule().stroke(theme.current.surface, lineWidth: 1.5))
                .accessibilityLabel("\(count) new")
        }
    }
}

// Claude  Date 07/21/2026 last changed: 09/22/2026 by: CLAUDE
// What a RootTabView tab needs: the native tab item + tag (kept as a fallback but
// normally invisible) and the hide-the-native-tab-bar request that lets our bar
// stand in for the iOS 26 floating glass pill. (09/22) Tagged by POSITION: the
// TabView has one child per bar slot, shared by both worlds.
//
// Neither bar is mounted here. Both were, as safe-area insets, through two attempts
// that drew correctly but left pages scrolling under them — insets applied outside a
// NavigationStack don't reach what it pushes. RootTabView now stacks the bars under
// a shortened TabView instead, which is geometry rather than plumbing; see the note
// on its `body`.
extension View {
    func agilTab(_ item: AgilTabItem) -> some View {
        self
            .toolbar(.hidden, for: .tabBar)
            .tabItem { item.label }
            .tag(item.position)
    }
}

// Claude  Date 07/21/2026
// Applies .tourTarget only when the item actually has a spotlight target — a
// modifier because you can't conditionally apply one inline without changing the
// view's type identity (which would remount the button).
private struct TourTargetIfPresent: ViewModifier {
    let target: TourTarget?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let target {
            content.tourTarget(target)
        } else {
            content
        }
    }
}

#Preview {
    VStack {
        Spacer()
        AgilTabBar(items: AgilTabItem.items(for: .lifting), selection: .constant(1))
    }
    .background(AppTheme.classic.background)
    .environmentObject(ThemeManager())
}
