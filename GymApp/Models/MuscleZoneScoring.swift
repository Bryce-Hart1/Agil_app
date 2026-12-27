import Foundation

// CLAUDE  Date 12/17/2026
// Which weekly-frequency band a zone falls in. The map colors and the flag copy both key off
// this, so the two can't disagree. Colors live in the theme (T3), not here.
enum FrequencyBand: Hashable {
    case notTrained, low, close, onTarget

    var title: String {
        switch self {
        case .notTrained: return "Not trained"
        case .low:        return "Low"
        case .close:      return "Close"
        case .onTarget:   return "On target"
        }
    }
}

// CLAUDE  Date 12/17/2026
// The two windows Progress can show actual frequency over: the last 7 days, or the average
// week across the last 28 days (sum over 28 days, divided by 4).
// (Last changed 12/17/2026: String-backed so the Progress card's choice can live in @AppStorage.)
enum FrequencyWindow: String, Hashable, CaseIterable {
    case lastWeek, fourWeekAverage

    var days: Int { self == .lastWeek ? 7 : 28 }
    var weeks: Double { self == .lastWeek ? 1 : 4 }

    /// The toggle label and the caption under a frequency.
    var title: String { self == .lastWeek ? "Last 7 days" : "4-week average" }

    /// "in the last 7 days" / "in the last 4 weeks", for sentences.
    var phrase: String { self == .lastWeek ? "in the last 7 days" : "in the last 4 weeks" }
}

// CLAUDE  Date 12/17/2026
// Frequency scoring for the science-based split analysis (science_based_programming.md
// section 3). Pure functions over plain inputs, no AppStore, so planned and actual share one
// definition of a "hit". Every tunable constant is in this file. Credit is computed at read
// time from the lift's current mapping, so editing a mapping repaints past weeks too.
enum MuscleZoneScoring {

    // MARK: Constants

    /// Weighted set value per role (see TargetRole). Tertiary is an Agil heuristic.
    static let primaryWeight = 1.0
    static let secondaryWeight = 0.5
    static let tertiaryWeight = 0.25

    /// Weighted sets in one training day that count as a full hit (1.0). More sets on the same
    /// day add nothing: this measures frequency, not volume.
    static let weightedSetsForFullHit = 2.0

    /// Sets assumed for a preset item that doesn't state a count (`targetSets == nil`).
    static let defaultPlannedSets = 3

    /// Weekly frequency research supports, and where the "close" band starts.
    static let targetFrequency = 2.0
    static let closeFrequency = 1.0

    /// Cycle totals are normalized to this many days.
    static let daysPerWeek = 7

    // MARK: Per-day credit

    /// What `sets` completed sets of a lift with `targets` add to each zone. A zone listed
    /// twice counts once, at its strongest role.
    static func stimulus(of targets: [ZoneTarget], sets: Int) -> [MuscleZone: Double] {
        guard sets > 0 else { return [:] }
        var strongest: [MuscleZone: Double] = [:]
        for target in targets {
            strongest[target.zone] = max(strongest[target.zone] ?? 0, target.role.weight)
        }
        return strongest.mapValues { $0 * Double(sets) }
    }

    /// One zone's credit for one training day: `stimulus / 2.0`, capped at 1.0.
    static func dayCredit(stimulus: Double) -> Double {
        min(max(stimulus, 0) / weightedSetsForFullHit, 1)
    }

    /// Per-zone credit for one training day, given that day's summed stimulus.
    static func dayCredits(from stimulus: [MuscleZone: Double]) -> [MuscleZone: Double] {
        stimulus.mapValues { dayCredit(stimulus: $0) }
    }

    // MARK: Planned (split builder)

    /// The weighted sets one planned workout gives each zone. Each item counts
    /// `targetSets` (3 when nil) logical sets, which is already one per left/right pair.
    /// Cardio lifts, lifts missing from the library and unmapped lifts add nothing.
    static func plannedStimulus(of preset: WorkoutPreset, exercises: [Exercise]) -> [MuscleZone: Double] {
        plannedStimulus(of: preset, library: libraryByID(from: exercises))
    }

    /// Weekly frequency of every zone for a rotating cycle: `Σ dayCredit × 7 / cycleLength`.
    /// A nil entry is a rest day. Every zone is present in the result, 0 when never hit.
    static func plannedFrequency(cycle: [WorkoutPreset?], exercises: [Exercise]) -> [MuscleZone: Double] {
        var totals = zeroFrequencies()
        guard !cycle.isEmpty else { return totals }
        let library = libraryByID(from: exercises)
        for day in cycle {
            guard let preset = day else { continue }
            for (zone, credit) in dayCredits(from: plannedStimulus(of: preset, library: library)) {
                totals[zone, default: 0] += credit
            }
        }
        // Multiply before dividing so an exact answer (2 hits in 7 days = 2.0) stays exact.
        let length = Double(cycle.count)
        return totals.mapValues { $0 * Double(daysPerWeek) / length }
    }

    // MARK: Actual (Progress)

    /// The weighted sets one workout gives each zone: completed sets only, cardio skipped,
    /// a left + right pair of a unilateral lift as one set.
    static func actualStimulus(of workout: Workout, exercises: [Exercise]) -> [MuscleZone: Double] {
        actualStimulus(of: workout, library: libraryByID(from: exercises))
    }

    /// Weekly frequency of every zone from logged workouts. Workouts on the same calendar day
    /// merge into one training day before the cap applies. The window is today plus the six
    /// (or twenty-seven) days before it; a workout is placed by its `date`, the user-facing
    /// workout date. Unfinished workouts count for whatever sets are already completed.
    static func actualFrequency(workouts: [Workout], exercises: [Exercise],
                                window: FrequencyWindow = .lastWeek,
                                now: Date = Date(),
                                calendar: Calendar = .current) -> [MuscleZone: Double] {
        var totals = zeroFrequencies()
        let today = calendar.startOfDay(for: now)
        guard let first = calendar.date(byAdding: .day, value: -(window.days - 1), to: today) else {
            return totals
        }
        let byDay = stimulusByDay(workouts: workouts, exercises: exercises, through: today, calendar: calendar)
        for (day, stimulus) in byDay where day >= first {
            for (zone, credit) in dayCredits(from: stimulus) {
                totals[zone, default: 0] += credit
            }
        }
        return totals.mapValues { $0 / window.weeks }
    }

    // CLAUDE  Date 12/22/2026
    // The average training week over a longer range (`days`, nil = all time), for the recap card.
    // Uses whole weeks ending today, so a steady twice-a-week habit reads exactly 2.0, and starts
    // no earlier than the first logged training so months before it don't dilute the average. Never
    // under 4 weeks unless `days` is: at 30 days this equals the Muscle map's 4-week average.
    static func averageWeek(workouts: [Workout], exercises: [Exercise], days: Int?,
                            now: Date = Date(),
                            calendar: Calendar = .current) -> (frequencies: [MuscleZone: Double], weeks: Int) {
        var totals = zeroFrequencies()
        let today = calendar.startOfDay(for: now)
        let byDay = stimulusByDay(workouts: workouts, exercises: exercises, through: today, calendar: calendar)
        let history = byDay.keys.min()
            .flatMap { calendar.dateComponents([.day], from: $0, to: today).day }
            .map { $0 + 1 } ?? 0
        var weeks = max(FrequencyWindow.fourWeekAverage.days / daysPerWeek, history / daysPerWeek)
        if let days { weeks = max(1, min(weeks, days / daysPerWeek)) }
        guard let first = calendar.date(byAdding: .day, value: -(weeks * daysPerWeek - 1), to: today) else {
            return (totals, weeks)
        }
        for (day, stimulus) in byDay where day >= first {
            for (zone, credit) in dayCredits(from: stimulus) {
                totals[zone, default: 0] += credit
            }
        }
        return (totals.mapValues { $0 / Double(weeks) }, weeks)
    }

    /// Weighted sets per zone for each calendar day with counted sets, up to `today`. Workouts on
    /// the same day are merged here, before any day's credit is capped.
    private static func stimulusByDay(workouts: [Workout], exercises: [Exercise], through today: Date,
                                      calendar: Calendar) -> [Date: [MuscleZone: Double]] {
        let library = libraryByID(from: exercises)
        var result: [Date: [MuscleZone: Double]] = [:]
        for workout in workouts {
            let day = calendar.startOfDay(for: workout.date)
            guard day <= today else { continue }
            for (zone, value) in actualStimulus(of: workout, library: library) {
                result[day, default: [:]][zone, default: 0] += value
            }
        }
        return result
    }

    // MARK: Bands and flags

    /// The frequency as shown to the user: floored to one decimal (so a screen never claims a
    /// threshold the band says it hasn't reached), and never 0.0 for a zone that was trained.
    static func displayFrequency(_ frequency: Double) -> Double {
        guard frequency > 0 else { return 0 }
        return max(0.1, (frequency * 10 + 1e-9).rounded(.down) / 10)
    }

    /// "1.5x", the number as it appears in the zone list and the flag copy.
    static func frequencyText(_ frequency: Double) -> String {
        String(format: "%.1fx", displayFrequency(frequency))
    }

    /// 0 = not trained; under 1.0 = low; 1.0 up to 2.0 = close; 2.0 and over = on target.
    static func band(forFrequency frequency: Double) -> FrequencyBand {
        if frequency <= 0 { return .notTrained }
        if frequency < closeFrequency { return .low }
        if frequency < targetFrequency { return .close }
        return .onTarget
    }

    /// The flag line for a zone, or nil when it is on target. States the number and the
    /// target only, never what to add (D5).
    // CLAUDE  Date 12/17/2026
    // `notTrainedText` defaults to the split planner's copy (section 3.4). Progress passes its own
    // ("Not trained in the last 7 days") since a logged zero is not about a split.
    static func flagText(zone: MuscleZone, frequency: Double,
                         notTrainedText: String = "Not trained in this split") -> String? {
        switch band(forFrequency: frequency) {
        case .onTarget:
            return nil
        case .notTrained:
            return notTrainedText
        case .low, .close:
            return "\(zone.title): \(frequencyText(frequency)) per week. Research supports at least 2x."
        }
    }

    // MARK: Helpers

    private static func zeroFrequencies() -> [MuscleZone: Double] {
        Dictionary(uniqueKeysWithValues: MuscleZone.allCases.map { ($0, 0.0) })
    }

    private static func libraryByID(from exercises: [Exercise]) -> [UUID: Exercise] {
        Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private static func plannedStimulus(of preset: WorkoutPreset,
                                        library: [UUID: Exercise]) -> [MuscleZone: Double] {
        var total: [MuscleZone: Double] = [:]
        for item in preset.items {
            guard let exercise = library[item.exerciseId], !exercise.isCardio else { continue }
            let sets = max(0, item.targetSets ?? defaultPlannedSets)
            for (zone, value) in stimulus(of: exercise.resolvedTargets, sets: sets) {
                total[zone, default: 0] += value
            }
        }
        return total
    }

    private static func actualStimulus(of workout: Workout,
                                       library: [UUID: Exercise]) -> [MuscleZone: Double] {
        var total: [MuscleZone: Double] = [:]
        for logged in workout.exercises {
            guard let exercise = library[logged.exerciseId], !exercise.isCardio else { continue }
            let sets = logged.logicalSetCount(isUnilateral: exercise.isUnilateral) {
                $0.completedAt != nil && !$0.isCardioBout
            }
            for (zone, value) in stimulus(of: exercise.resolvedTargets, sets: sets) {
                total[zone, default: 0] += value
            }
        }
        return total
    }
}
