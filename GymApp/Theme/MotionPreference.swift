import SwiftUI

// CLAUDE  Date 12/27/2026
// The "Reduce animations" setting (Settings > Appearance). Follows iOS's Reduce Motion until
// the user picks On or Off, which wins in either direction. A display pref, so UserDefaults.
enum MotionPreference: String, CaseIterable, Identifiable {
    case system, on, off

    static let storageKey = "reduceAnimations"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .on:     return "On"
        case .off:    return "Off"
        }
    }

    /// Whether to reduce motion, given what iOS itself is currently asking for.
    func reducesMotion(system: Bool) -> Bool {
        switch self {
        case .system: return system
        case .on:     return true
        case .off:    return false
        }
    }
}

private struct ReduceMotionKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    // CLAUDE  Date 12/27/2026
    // The app's answer to "should this move?". Views read this, never accessibilityReduceMotion
    // directly, or they would ignore the setting. Defaults to false outside the app root (previews).
    var reduceMotion: Bool {
        get { self[ReduceMotionKey.self] }
        set { self[ReduceMotionKey.self] = newValue }
    }
}

// CLAUDE  Date 12/27/2026
// Resolves the setting against iOS and hands the result to everything below. Applied once, at
// the app root. Side effect: changing either one updates every live screen immediately.
private struct ResolvedReduceMotion: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(MotionPreference.storageKey) private var preference = MotionPreference.system

    func body(content: Content) -> some View {
        content.environment(\.reduceMotion,
                            preference.reducesMotion(system: systemReduceMotion))
    }
}

extension View {
    func resolvesReduceMotion() -> some View {
        modifier(ResolvedReduceMotion())
    }
}
