import SwiftUI

// CLAUDE  Date 12/17/2026
// The "Set up your plan" sheet shown once, right after onboarding and before the spotlight tour
// (science_based_programming.md 8.3). Two optional rows: build a training split (the split
// builder) and set a calorie goal (PlanSetupFlow, which keeps its own consent screen). Closing it
// either way, with "Maybe later" or a swipe, changes nothing else. It marks itself seen the moment
// it appears, so it can never come back; the Build tab card and the Journal's plan card stay the
// way in later. RootTabView starts the tour when this closes.
struct PlanOfferView: View {
    /// Called when the user is done (RootTabView closes the sheet and moves on to the tour).
    let onClose: () -> Void

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var bodyStore: BodyStore
    @State private var showingSplitBuilder = false
    @State private var showingPlanSetup = false

    private var accent: Color { theme.current.accent }
    private var hasSplit: Bool { store.activeSplit != nil }
    private var hasCaloriePlan: Bool { bodyStore.plan != nil }
    /// The calorie plan reads and writes encrypted body data, which can be locked or unreadable.
    private var caloriePlanAvailable: Bool { bodyStore.state == .ready }

    var body: some View {
        ZStack {
            theme.current.background.ignoresSafeArea()
            AuraBackground(accent: accent, step: 1)

            VStack(spacing: 24) {
                Spacer(minLength: 8)

                StepHeader(
                    icon: "list.clipboard.fill",
                    title: "Set up your plan",
                    subtitle: "Two optional steps. You can do either one later from the Build or Journal tab.",
                    accent: accent
                )

                VStack(spacing: 12) {
                    PlanOfferRow(
                        icon: "calendar",
                        title: "Build my training split",
                        detail: hasSplit
                            ? "Your split is set. Change it any time from the Build tab."
                            : "Pick a weekly cycle of workouts and see how often each muscle gets trained.",
                        isDone: hasSplit,
                        isEnabled: true,
                        accent: accent,
                        surface: theme.current.surface
                    ) { showingSplitBuilder = true }

                    PlanOfferRow(
                        icon: "target",
                        title: "Set my calorie goal",
                        detail: calorieDetail,
                        isDone: hasCaloriePlan,
                        isEnabled: caloriePlanAvailable || hasCaloriePlan,
                        accent: accent,
                        surface: theme.current.surface
                    ) { showingPlanSetup = true }
                }

                Spacer(minLength: 8)

                if hasSplit || hasCaloriePlan {
                    PrimaryCTAButton(title: "Continue", systemImage: "arrow.right",
                                     accent: accent, action: onClose)
                } else {
                    SecondaryTextButton("Maybe later", action: onClose)
                }
            }
            .padding(24)
        }
        .onAppear {
            // Seen the moment it shows, so a force-quit or a swipe down never brings it back.
            store.profile.hasSeenPlanOffer = true
        }
        .sheet(isPresented: $showingSplitBuilder) {
            SplitBuilderFlow()
        }
        .fullScreenCover(isPresented: $showingPlanSetup) {
            PlanSetupFlow(onClose: { showingPlanSetup = false })
        }
    }

    private var calorieDetail: String {
        if hasCaloriePlan { return "Your calorie plan is set. Review it any time in the Journal tab." }
        if !caloriePlanAvailable { return "Not available right now. You can set it up later in the Journal tab." }
        return "Get daily calorie and macro targets from your weight and goal. Stays on this iPhone."
    }
}

// MARK: - Row

// CLAUDE  Date 12/17/2026
// One offer: an accent icon tile, the title and a line of detail, and a chevron that becomes a
// checkmark once it is done. Styled like ChoiceCard (OnboardingChrome) but it is a button, not a
// selection, so it carries no selected state or scale effect. A done row stays tappable.
private struct PlanOfferRow: View {
    let icon: String
    let title: String
    let detail: String
    let isDone: Bool
    let isEnabled: Bool
    let accent: Color
    let surface: Color
    let action: () -> Void

    var body: some View {
        Button {
            tapHaptic()
            action()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(accent.opacity(0.15))
                        .frame(width: 46, height: 46)
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(accent)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail)
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: isDone ? "checkmark.circle.fill" : "chevron.right")
                    .font(isDone ? .title3 : .subheadline.weight(.semibold))
                    .foregroundStyle(isDone ? accent : Color.secondary.opacity(0.6))
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .stroke(isDone ? accent : Color.secondary.opacity(0.15), lineWidth: isDone ? 2 : 1))
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .disabled(!isEnabled)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isDone ? .isSelected : [])
    }
}
