import Foundation

// CLAUDE  Date 12/17/2026
// What the app does right after onboarding, in order (science_based_programming.md 8.3): first the
// "Set up your plan" offer, once, then the spotlight tour. Pure, so the order and the "shows once"
// rule can be checked without a view. Profiles saved before the offer existed decode with
// `hasSeenPlanOffer == hasOnboarded` (UserProfile), so an existing user is never offered it and
// goes straight to the tour exactly as before.
enum FirstRunStep: Equatable {
    /// The plan offer sheet.
    case planOffer
    /// The spotlight tour.
    case tour
    /// Nothing: onboarding is still on screen, or both have been seen.
    case none
}

extension UserProfile {
    /// The next first-run screen to show. Re-ask after each one closes: the offer marks itself
    /// seen when it appears, so closing it moves on to the tour.
    var nextFirstRunStep: FirstRunStep {
        guard hasOnboarded else { return .none }
        if !hasSeenPlanOffer { return .planOffer }
        if !hasSeenTour { return .tour }
        return .none
    }
}
