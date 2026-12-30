import SwiftUI

// CLAUDE  Date 12/27/2026
// The one-time "want smoother performance?" card for iPhone 13 and older. It floats above the
// bottom bars and only suggests: nothing changes unless the user taps Reduce animations.
private struct MotionSuggestionCard: View {
    let accent: Color
    let surface: Color
    let onReduce: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Image("battery-plus")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .foregroundStyle(accent)
                    .frame(width: 46, height: 46)
                    .background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Want smoother performance and better battery life?")
                        .font(.headline)
                    Text("Reducing animations can help on older iPhones. You can change this any time in Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("Not now")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color.secondary.opacity(0.12), in: Capsule())
                }
                Button(action: onReduce) {
                    Text("Reduce animations")
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(accent, in: Capsule())
                }
            }
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .buttonStyle(.plain)
        }
        .padding()
        .background(surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16)
            .stroke(Color.secondary.opacity(0.15), lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 4)
        .padding(12)
        .accessibilityElement(children: .contain)
    }
}

// CLAUDE  Date 12/27/2026
// Decides when the card shows: once per install, shortly after a launch, once the first-run
// screens are done. Skipped if animations are already reduced or the setting is not on System.
private struct MotionSuggestion: ViewModifier {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.reduceMotion) private var reduceMotion
    @Environment(\.launchIntroPlaying) private var launchIntroPlaying
    @AppStorage(MotionPreference.storageKey) private var preference = MotionPreference.system
    @AppStorage("motionSuggestionSeen") private var seen = false
    @State private var isOffered = false

    // Checked live, so the card steps aside for a workout or the tour, and leaves for good if
    // the setting is changed in Settings while it is up. (12/30) Also waits out the startup intro.
    private var isVisible: Bool {
        isOffered && !launchIntroPlaying && preference == .system && !reduceMotion
            && store.profile.hasOnboarded && store.profile.nextFirstRunStep == .none
            && !store.tourActive && store.activeWorkout == nil
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if isVisible {
                    MotionSuggestionCard(
                        accent: theme.current.accent,
                        surface: theme.current.surface,
                        onReduce: {
                            tapHaptic()
                            preference = .on
                            isOffered = false
                        },
                        onDismiss: { isOffered = false }
                    )
                    // Seen the moment it shows, so ignoring it never brings it back next launch.
                    .onAppear { seen = true }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: isVisible)
            .task {
                guard !seen, DeviceModel.isOlderIPhone(), store.profile.hasOnboarded,
                      store.profile.nextFirstRunStep == .none else { return }
                try? await Task.sleep(for: .seconds(1.5))
                guard !Task.isCancelled else { return }
                isOffered = true
            }
    }
}

extension View {
    func suggestsReducedMotion() -> some View {
        modifier(MotionSuggestion())
    }
}

#Preview {
    MotionSuggestionCard(accent: .blue, surface: Color(.secondarySystemBackground),
                         onReduce: {}, onDismiss: {})
}
