import Foundation

// CLAUDE  Date 12/17/2026
// What the split builder's analysis screens show, as pure functions over plain inputs (split,
// presets, exercises) so they can be checked without a view. The numbers come from
// MuscleZoneScoring; nothing here re-derives a score, it only explains one: which days and lifts
// made a zone's frequency, which lifts have no muscle mapping, and the worst-first ordering.
// Flags only (science_based_programming.md D5): nothing here suggests a lift or edits a split.

extension MuscleZone: Identifiable {
    var id: String { rawValue }
}

// MARK: - Zone breakdown

/// One lift's part in a zone for one day: "Overhead Press, 3 sets x 0.5".
struct ZoneDetailRow: Identifiable, Hashable {
    let id: String
    let exerciseID: UUID?
    let exerciseName: String
    let sets: Int
    let role: TargetRole

    /// What each set adds to the zone (1, 0.5 or 0.25).
    var weight: Double { role.weight }
    var weightedSets: Double { Double(sets) * weight }
}

/// One day's contribution to a zone. `credit` is the day's hit: weighted sets over 2, capped at 1.
/// The planner builds these from a cycle's days and Progress (T7) from logged days, so one sheet
/// can show either.
struct ZoneDetailDay: Identifiable, Hashable {
    let id: String
    let title: String
    let rows: [ZoneDetailRow]

    var weightedSets: Double { rows.reduce(0) { $0 + $1.weightedSets } }
    var credit: Double { MuscleZoneScoring.dayCredit(stimulus: weightedSets) }
}

/// A strength lift in a split that has no muscle mapping, so it adds nothing to the analysis.
struct UnmappedLift: Identifiable, Hashable {
    let exercise: Exercise
    /// The workouts (preset names) in the cycle that use it, in cycle order, without repeats.
    let workoutNames: [String]

    var id: UUID { exercise.id }
}

enum SplitAnalysis {

    // MARK: Ordering and summary

    /// Every zone (or just `zones`, for one body area) with its frequency, lowest first. Ties keep the order of `MuscleZone.allCases`
    /// so the list does not shuffle as numbers change.
    static func worstFirst(_ frequencies: [MuscleZone: Double],
                           zones: [MuscleZone] = MuscleZone.allCases) -> [(zone: MuscleZone, frequency: Double)] {
        let order = Dictionary(uniqueKeysWithValues: MuscleZone.allCases.enumerated().map { ($1, $0) })
        return zones
            .map { (zone: $0, frequency: frequencies[$0] ?? 0) }
            .sorted { lhs, rhs in
                lhs.frequency == rhs.frequency ? order[lhs.zone]! < order[rhs.zone]! : lhs.frequency < rhs.frequency
            }
    }

    static func onTargetCount(_ frequencies: [MuscleZone: Double],
                              zones: [MuscleZone] = MuscleZone.allCases) -> Int {
        zones.filter {
            MuscleZoneScoring.band(forFrequency: frequencies[$0] ?? 0) == .onTarget
        }.count
    }

    /// "14 of 25 muscles at 2x or more", the one-line summary shown on a collapsed analysis.
    static func summary(_ frequencies: [MuscleZone: Double],
                        zones: [MuscleZone] = MuscleZone.allCases) -> String {
        let target = Int(MuscleZoneScoring.targetFrequency)
        return "\(onTargetCount(frequencies, zones: zones)) of \(zones.count) muscles at \(target)x or more"
    }

    // MARK: Cycle facts

    /// Workouts per 7 days if the cycle repeats forever.
    static func workoutsPerWeek(of split: TrainingSplit, presets: [WorkoutPreset]) -> Double {
        guard split.cycleLength > 0 else { return 0 }
        return Double(split.workoutDayCount(presets: presets)) * Double(MuscleZoneScoring.daysPerWeek)
            / Double(split.cycleLength)
    }

    /// "4.7 workouts a week", rounded to one decimal and shown without a trailing ".0".
    static func workoutsPerWeekText(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        let text = rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%.1f", rounded)
        return "\(text) workout\(rounded == 1 ? "" : "s") a week"
    }

    /// The line under the analysis title: what this cycle works out to per week. Facts only; it
    /// never says what to change (D5).
    static func subtitle(split: TrainingSplit, presets: [WorkoutPreset]) -> String {
        "This cycle runs \(workoutsPerWeekText(workoutsPerWeek(of: split, presets: presets)))."
    }

    // MARK: Which days and lifts hit a zone

    /// The days of the cycle that work `zone`, each with the lifts that do. A day whose preset is
    /// gone, a rest day, a cardio lift, a lift missing from the library and a lift with 0 planned
    /// sets add nothing, exactly as in MuscleZoneScoring. Row credit follows that engine: sets are
    /// `targetSets` (3 when nil) and a zone listed twice in one lift counts once, at its strongest role.
    static func zoneBreakdown(zone: MuscleZone, split: TrainingSplit,
                              presets: [WorkoutPreset], exercises: [Exercise]) -> [ZoneDetailDay] {
        let library = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var result: [ZoneDetailDay] = []
        for (index, day) in split.days.enumerated() {
            guard let preset = day.preset(in: presets) else { continue }
            var rows: [ZoneDetailRow] = []
            for item in preset.items {
                guard let exercise = library[item.exerciseId], !exercise.isCardio else { continue }
                let sets = max(0, item.targetSets ?? MuscleZoneScoring.defaultPlannedSets)
                let roles = exercise.resolvedTargets.filter { $0.zone == zone }.map(\.role)
                guard sets > 0, let role = roles.max(by: { $0.weight < $1.weight }) else { continue }
                rows.append(ZoneDetailRow(id: "\(day.id.uuidString)-\(item.id.uuidString)",
                                          exerciseID: exercise.id, exerciseName: exercise.name,
                                          sets: sets, role: role))
            }
            if !rows.isEmpty {
                result.append(ZoneDetailDay(id: day.id.uuidString,
                                            title: dayTitle(number: index + 1, preset: preset),
                                            rows: rows))
            }
        }
        return result
    }

    /// 1, 0.5, 0.25, 1.5: two decimals at most and no trailing zeros, for set weights and credits.
    static func number(_ value: Double) -> String {
        String(format: "%g", (value * 100).rounded() / 100)
    }

    /// "Day 2 · Push Day", the label used for a workout day in lists.
    static func dayTitle(number: Int, preset: WorkoutPreset) -> String {
        let name = preset.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return "Day \(number) · \(name.isEmpty ? "Untitled Preset" : name)"
    }

    // MARK: Lifts the analysis cannot score

    /// Strength lifts in the cycle with no muscle mapping (a custom lift whose muscle group is not
    /// recognized, and that the user has not mapped). They add nothing to any zone, so the
    /// analysis lists them as "Not mapped" with a way into the exercise editor.
    static func unmappedLifts(in split: TrainingSplit, presets: [WorkoutPreset],
                              exercises: [Exercise]) -> [UnmappedLift] {
        let library = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var order: [UUID] = []
        var names: [UUID: [String]] = [:]
        for day in split.days {
            guard let preset = day.preset(in: presets) else { continue }
            let name = preset.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = name.isEmpty ? "Untitled Preset" : name
            for item in preset.items {
                guard let exercise = library[item.exerciseId], !exercise.isCardio,
                      exercise.resolvedTargets.isEmpty else { continue }
                if names[exercise.id] == nil { order.append(exercise.id); names[exercise.id] = [] }
                if !names[exercise.id]!.contains(label) { names[exercise.id]!.append(label) }
            }
        }
        return order.compactMap { id in
            library[id].map { UnmappedLift(exercise: $0, workoutNames: names[id] ?? []) }
        }
    }
}
