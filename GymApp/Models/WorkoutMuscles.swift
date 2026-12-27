import Foundation

// CLAUDE  Date 12/22/2026
// What ONE planned workout trains, for the map in the preset editor and on a premade workout.
// Same math as a day in the split planner (MuscleZoneScoring), so a "full hit" here is worth
// exactly 1 there. Pure and display only: it states what is hit and never suggests a lift (D5).
struct WorkoutMuscles {
    /// Day credit per zone, 0...1. Zones the workout does not touch are absent.
    let credits: [MuscleZone: Double]
    /// Zones with a full day's credit, then the rest, each most-worked first.
    let fullHits: [MuscleZone]
    let partialHits: [MuscleZone]
    /// Strength lifts with no muscle mapping, which add nothing above. No repeats.
    let unmappedLifts: [String]
    /// True when a counted lift has no set count, so the default was assumed.
    let assumesSets: Bool

    init(preset: WorkoutPreset, exercises: [Exercise]) {
        let stimulus = MuscleZoneScoring.plannedStimulus(of: preset, exercises: exercises)
            .filter { $0.value > 0 }
        credits = MuscleZoneScoring.dayCredits(from: stimulus)

        let order = Dictionary(uniqueKeysWithValues: MuscleZone.allCases.enumerated().map { ($1, $0) })
        let ranked = stimulus.sorted {
            $0.value == $1.value ? order[$0.key]! < order[$1.key]! : $0.value > $1.value
        }.map(\.key)
        let credits = self.credits
        fullHits = ranked.filter { (credits[$0] ?? 0) >= 1 }
        partialHits = ranked.filter { (credits[$0] ?? 0) < 1 }

        let library = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var unmapped: [String] = []
        var assumes = false
        for item in preset.items {
            guard let exercise = library[item.exerciseId], !exercise.isCardio else { continue }
            if exercise.resolvedTargets.isEmpty {
                if !unmapped.contains(exercise.displayLabel) { unmapped.append(exercise.displayLabel) }
            } else if item.targetSets == nil {
                assumes = true
            }
        }
        unmappedLifts = unmapped
        assumesSets = assumes
    }

    /// Values for the body map, which colors by weekly-frequency band: a full hit paints as on
    /// target, half or more as close, anything less as low. The section shows its own legend.
    var mapValues: [MuscleZone: Double] {
        credits.mapValues { $0 * MuscleZoneScoring.targetFrequency }
    }

    /// The legend wording for each map color when the map shows one workout.
    static func legendTitle(for band: FrequencyBand) -> String {
        switch band {
        case .notTrained: return "Not hit"
        case .low:        return "Under half"
        case .close:      return "Half or more"
        case .onTarget:   return "Full hit"
        }
    }

    static func names(_ zones: [MuscleZone]) -> String {
        zones.map(\.title).joined(separator: ", ")
    }
}
