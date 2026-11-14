import Foundation

// CLAUDE  Date 11/05/2026
// The weight a lift last finished with, kept on the LoggedExercise so a new set starts there
// instead of at 0. It is copied as-is: no rep-based estimate, no rounding, no re-estimate when
// reps change. Pure: AppStore.savedWeight(for:) finds it. Kept as a struct (not a bare Double)
// so workouts saved under the old shape (which had extra keys) still decode.
struct SavedWeight: Codable, Hashable {
    var weight: Double

    init(weight: Double) {
        self.weight = weight
    }
}

extension LoggedExercise {
    // CLAUDE  Date 11/05/2026
    // Adaptive presets own their weight (double progression), so the saved weight only seeds
    // a lift that has no adaptive suggestion.
    /// Where a new set starts when the lift has no earlier set in this workout.
    var seedWeight: Double {
        adaptive?.weight ?? savedWeight?.weight ?? 0
    }
}
