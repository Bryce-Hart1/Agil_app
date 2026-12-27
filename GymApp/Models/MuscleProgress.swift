import Foundation

// CLAUDE  Date 12/17/2026
// What Progress's muscle map card and the zone detail sheet show about LOGGED training, as pure
// functions over plain inputs (workouts, exercises, a clock) so they can be checked without a view.
// The frequency itself is MuscleZoneScoring.actualFrequency; this file explains it (which days and
// lifts made a zone's number), decides when the card has anything to show, and works out the
// strength trend. Display only: nothing here writes data or touches achievements.
enum MuscleProgress {

    /// Days in one trend window: the last 28 days against the 28 before.
    static let trendWindowDays = 28

    // MARK: Windows

    /// The first calendar day inside `days` days that end today (today plus the days before it).
    private static func firstDay(daysBack days: Int, now: Date, calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: now))
    }

    /// A completed loaded set: finished by the explicit tap and not a cardio bout.
    private static func isCompletedStrengthSet(_ set: ExerciseSet) -> Bool {
        set.completedAt != nil && !set.isCardioBout
    }

    private static func library(_ exercises: [Exercise]) -> [UUID: Exercise] {
        Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: Does the card have anything to show

    /// True when any workout in the last 28 days (the longest window the card can show) has a
    /// completed strength set. Cardio and lifts missing from the library do not count. The card
    /// hides itself when this is false; a quiet last 7 days with an active last 4 weeks still shows.
    static func hasStrengthSets(workouts: [Workout], exercises: [Exercise],
                                now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let first = firstDay(daysBack: FrequencyWindow.fourWeekAverage.days, now: now, calendar: calendar) else {
            return false
        }
        let today = calendar.startOfDay(for: now)
        let library = library(exercises)
        return workouts.contains { workout in
            let day = calendar.startOfDay(for: workout.date)
            guard day >= first, day <= today else { return false }
            return workout.exercises.contains { logged in
                guard let exercise = library[logged.exerciseId], !exercise.isCardio else { return false }
                return logged.sets.contains(where: isCompletedStrengthSet)
            }
        }
    }

    // MARK: Which days and lifts made a zone's number

    /// The training days in `window` that worked `zone`, newest first, each with the lifts that
    /// did. Workouts on the same calendar day merge into one day, and a lift logged twice that
    /// day is one row, exactly as MuscleZoneScoring.actualFrequency merges them, so the credits
    /// here add up to that frequency (`Σ credit / window.weeks`). A left + right pair of a
    /// unilateral lift is one set.
    static func actualBreakdown(zone: MuscleZone, workouts: [Workout], exercises: [Exercise],
                                window: FrequencyWindow, now: Date = Date(),
                                calendar: Calendar = .current) -> [ZoneDetailDay] {
        guard let first = firstDay(daysBack: window.days, now: now, calendar: calendar) else { return [] }
        let today = calendar.startOfDay(for: now)
        let library = library(exercises)

        // day -> exercise -> (sets, strongest role for this zone), keeping first-seen lift order
        struct Row { var exercise: Exercise; var sets: Int; var role: TargetRole }
        var byDay: [Date: [Row]] = [:]
        for workout in workouts {
            let day = calendar.startOfDay(for: workout.date)
            guard day >= first, day <= today else { continue }
            for logged in workout.exercises {
                guard let exercise = library[logged.exerciseId], !exercise.isCardio else { continue }
                let roles = exercise.resolvedTargets.filter { $0.zone == zone }.map(\.role)
                guard let role = roles.max(by: { $0.weight < $1.weight }) else { continue }
                let sets = logged.logicalSetCount(isUnilateral: exercise.isUnilateral, where: isCompletedStrengthSet)
                guard sets > 0 else { continue }
                var rows = byDay[day] ?? []
                if let index = rows.firstIndex(where: { $0.exercise.id == exercise.id }) {
                    rows[index].sets += sets
                } else {
                    rows.append(Row(exercise: exercise, sets: sets, role: role))
                }
                byDay[day] = rows
            }
        }

        return byDay.keys.sorted(by: >).map { day in
            let stamp = String(Int(day.timeIntervalSince1970))
            return ZoneDetailDay(
                id: "day-\(stamp)",
                title: day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()),
                rows: byDay[day]!.map {
                    ZoneDetailRow(id: "\(stamp)-\($0.exercise.id.uuidString)", exerciseID: $0.exercise.id,
                                  exerciseName: $0.exercise.name, sets: $0.sets, role: $0.role)
                })
        }
    }

    // MARK: Strength trend

    /// One lift's strength change between two 28-day windows.
    struct LiftTrend: Identifiable, Hashable {
        let exerciseID: UUID
        let name: String
        /// Best estimated 1RM score in the last 28 days and in the 28 before.
        let recentBest: Double
        let previousBest: Double

        var id: UUID { exerciseID }
        /// Change in percent, e.g. 4.0 for +4%.
        var percent: Double { (recentBest / previousBest - 1) * 100 }
    }

    /// For each lift where `zone` is the PRIMARY target and that was logged in both windows, the
    /// best estimated 1RM in the last 28 days against the 28 before (BestSetScoring, so a
    /// bodyweight lift is scored on added load against a nominal bodyweight and does not read
    /// zero). A lift missing from either window, or with no loaded set to score, is left out.
    /// Alphabetical, so the list does not reorder as the numbers change.
    static func strengthTrends(zone: MuscleZone, workouts: [Workout], exercises: [Exercise],
                               now: Date = Date(), calendar: Calendar = .current) -> [LiftTrend] {
        let window = trendWindowDays
        guard let recentStart = firstDay(daysBack: window, now: now, calendar: calendar),
              let previousStart = calendar.date(byAdding: .day, value: -window, to: recentStart) else { return [] }
        let today = calendar.startOfDay(for: now)

        let candidates = exercises.filter { exercise in
            !exercise.isCardio
                && exercise.resolvedTargets.contains { $0.zone == zone && $0.role == .primary }
        }
        var recent: [UUID: Double] = [:]
        var previous: [UUID: Double] = [:]
        let candidateIDs = Set(candidates.map(\.id))
        let byID = library(candidates)

        for workout in workouts {
            let day = calendar.startOfDay(for: workout.date)
            guard day >= previousStart, day <= today else { continue }
            let isRecent = day >= recentStart
            for logged in workout.exercises where candidateIDs.contains(logged.exerciseId) {
                guard let exercise = byID[logged.exerciseId] else { continue }
                for set in logged.sets where isCompletedStrengthSet(set) && set.reps > 0
                    && (set.weight > 0 || exercise.isBodyweight) {
                    let score = BestSetScoring.score(weight: set.weight, reps: set.reps,
                                                     isBodyweight: exercise.isBodyweight)
                    if isRecent {
                        recent[exercise.id] = max(recent[exercise.id] ?? 0, score)
                    } else {
                        previous[exercise.id] = max(previous[exercise.id] ?? 0, score)
                    }
                }
            }
        }

        return candidates.compactMap { exercise -> LiftTrend? in
            guard let latest = recent[exercise.id], let before = previous[exercise.id],
                  latest > 0, before > 0 else { return nil }
            return LiftTrend(exerciseID: exercise.id, name: exercise.displayLabel,
                             recentBest: latest, previousBest: before)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// "+4%", "-2%" or "0%": whole percent, an ASCII minus, never "+0%".
    static func trendText(_ percent: Double) -> String {
        let rounded = Int(percent.rounded())
        if rounded == 0 { return "0%" }
        return rounded > 0 ? "+\(rounded)%" : "-\(abs(rounded))%"
    }

    // MARK: Lifts the map cannot count

    /// Strength lifts with completed sets in `window` that have no muscle mapping, so they add
    /// nothing to any zone. The card lists them with a way into the exercise editor.
    static func unmappedLoggedLifts(workouts: [Workout], exercises: [Exercise],
                                    window: FrequencyWindow, now: Date = Date(),
                                    calendar: Calendar = .current) -> [Exercise] {
        guard let first = firstDay(daysBack: window.days, now: now, calendar: calendar) else { return [] }
        let today = calendar.startOfDay(for: now)
        let library = library(exercises)
        var found: [UUID: Exercise] = [:]
        for workout in workouts {
            let day = calendar.startOfDay(for: workout.date)
            guard day >= first, day <= today else { continue }
            for logged in workout.exercises {
                guard let exercise = library[logged.exerciseId], !exercise.isCardio,
                      exercise.resolvedTargets.isEmpty,
                      logged.sets.contains(where: isCompletedStrengthSet) else { continue }
                found[exercise.id] = exercise
            }
        }
        return found.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
