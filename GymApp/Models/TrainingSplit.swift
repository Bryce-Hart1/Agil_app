import Foundation

// CLAUDE  Date 12/17/2026
// The split planner's data (science_based_programming.md 7.3 and 7.4). A split is a rotating
// cycle of days, each pointing at a WorkoutPreset or marked rest; MuscleZoneScoring turns a
// resolved cycle into planned weekly frequency. Everything here is plain data and pure
// helpers: AppStore owns the list, the active split and the file (`splits.json`).

// MARK: - Split

/// One day of the cycle. `presetId == nil` is a rest day. The id is the day's own identity, so
/// the same preset can appear on several days and a list can reorder them without confusion.
struct SplitDay: Identifiable, Codable, Hashable {
    let id: UUID
    var presetId: UUID?

    init(id: UUID = UUID(), presetId: UUID? = nil) {
        self.id = id
        self.presetId = presetId
    }

    enum CodingKeys: String, CodingKey { case id, presetId }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        presetId = try c.decodeIfPresent(UUID.self, forKey: .presetId)
    }

    var isRest: Bool { presetId == nil }

    /// The preset this day runs, or nil for a rest day or a preset that no longer exists.
    func preset(in presets: [WorkoutPreset]) -> WorkoutPreset? {
        guard let presetId else { return nil }
        return presets.first { $0.id == presetId }
    }

    /// A day that names a preset the library no longer has (the user deleted it). It stays in
    /// the cycle, shows "Missing workout", and counts as rest in the analysis.
    func isMissingWorkout(in presets: [WorkoutPreset]) -> Bool {
        presetId != nil && preset(in: presets) == nil
    }
}

// CLAUDE  Date 12/17/2026
// A rotating cycle of 1...14 days, normalized to per-7-days by the scoring engine (a 7-day
// cycle is a plain week). Deleting a preset a split uses does NOT edit the split: the day keeps
// its dead id and reads as "Missing workout" (counts as rest, warning dot in the list), so a
// split can never crash a reader and the user decides what to put there.
struct TrainingSplit: Identifiable, Codable, Hashable {
    static let dayRange = 1...14
    static let defaultName = "My Split"

    let id: UUID
    var name: String
    var days: [SplitDay]              // the cycle, in order
    var createdAt: Date
    var premadeID: String?            // provenance, like WorkoutPreset.premadeID
    // CLAUDE  Date 12/23/2026
    // Where the user is in the cycle: the day that comes next and the calendar day its slot starts.
    // nil = never moved, which reads as Day 1 from the day the split was made. Read through
    // `nextDay(now:)`, which also lets rest days pass with the calendar.
    var nextDayID: UUID?
    var nextDayDate: Date?

    init(id: UUID = UUID(), name: String = TrainingSplit.defaultName, days: [SplitDay] = [],
         createdAt: Date = Date(), premadeID: String? = nil) {
        self.id = id
        self.name = name
        self.days = Array(days.prefix(Self.dayRange.upperBound))
        self.createdAt = createdAt
        self.premadeID = premadeID
    }

    enum CodingKeys: String, CodingKey { case id, name, days, createdAt, premadeID, nextDayID, nextDayDate }

    // Tolerant like every other stored type here: only the id is required (it is the identity
    // the active-split pointer uses). A cycle longer than the limit is cut, not rejected.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? Self.defaultName
        let decodedDays = try c.decodeIfPresent([SplitDay].self, forKey: .days) ?? []
        days = Array(decodedDays.prefix(Self.dayRange.upperBound))
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date(timeIntervalSince1970: 0)
        premadeID = try c.decodeIfPresent(String.self, forKey: .premadeID)
        nextDayID = try c.decodeIfPresent(UUID.self, forKey: .nextDayID)
        nextDayDate = try c.decodeIfPresent(Date.self, forKey: .nextDayDate)
    }

    // MARK: Reading

    var cycleLength: Int { days.count }
    var canAddDay: Bool { days.count < Self.dayRange.upperBound }

    /// "4-day cycle", as shown on the cycle editor.
    var cycleText: String { "\(cycleLength)-day cycle" }

    /// The name as shown: trimmed, with a fallback so a blank name never renders as nothing.
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultName : trimmed
    }

    func uses(presetID: UUID) -> Bool {
        days.contains { $0.presetId == presetID }
    }

    /// The cycle as MuscleZoneScoring wants it: the preset for each day, nil for a rest day AND
    /// for a day whose preset is gone, so a missing workout counts as rest.
    func resolvedCycle(presets: [WorkoutPreset]) -> [WorkoutPreset?] {
        days.map { $0.preset(in: presets) }
    }

    /// Days that name a deleted preset. Drives the split list's warning dot.
    func missingDayCount(presets: [WorkoutPreset]) -> Int {
        days.filter { $0.isMissingWorkout(in: presets) }.count
    }

    func hasMissingWorkout(in presets: [WorkoutPreset]) -> Bool {
        missingDayCount(presets: presets) > 0
    }

    /// Days that actually run a preset (rest and missing days excluded).
    func workoutDayCount(presets: [WorkoutPreset]) -> Int {
        days.filter { $0.preset(in: presets) != nil }.count
    }

    /// A copy that is safe to store: cycle cut to the limit, name trimmed with a fallback.
    var normalized: TrainingSplit {
        var copy = self
        copy.days = Array(days.prefix(Self.dayRange.upperBound))
        copy.name = displayName
        return copy
    }
}

// MARK: - What's next

/// The day of the cycle that comes next, for the Workouts tab.
struct NextSplitDay: Hashable {
    let index: Int
    let day: SplitDay
    /// The calendar day it belongs to: today, or tomorrow right after a workout is finished.
    let date: Date

    var number: Int { index + 1 }
}

// CLAUDE  Date 12/23/2026
// Moving through the cycle. A workout day waits until it is done or skipped, however late it is.
// A rest day lasts one calendar day and then passes by itself. Pure over a clock and calendar, so
// it can be checked without the app; AppStore decides when to call the mutating ones.
extension TrainingSplit {
    /// nil when the cycle has no workout day at all (nothing to be next).
    func nextDay(now: Date = Date(), calendar: Calendar = .current) -> NextSplitDay? {
        guard days.contains(where: { !$0.isRest }) else { return nil }
        let today = calendar.startOfDay(for: now)
        var index = days.firstIndex { $0.id == nextDayID } ?? 0
        var date = calendar.startOfDay(for: nextDayDate ?? createdAt)
        while days[index].isRest, date < today {
            index = (index + 1) % days.count
            date = calendar.date(byAdding: .day, value: 1, to: date) ?? today
        }
        return NextSplitDay(index: index, day: days[index], date: days[index].isRest ? date : max(date, today))
    }

    /// Makes one day next, starting on `date`. Used by the day menu to correct the position.
    mutating func setNextDay(id: UUID, on date: Date = Date()) {
        guard days.contains(where: { $0.id == id }) else { return }
        nextDayID = id
        nextDayDate = date
    }

    /// Skips whatever is next; the day after it takes the same calendar day.
    mutating func skipNextDay(now: Date = Date(), calendar: Calendar = .current) {
        guard let next = nextDay(now: now, calendar: calendar) else { return }
        setNextDay(id: days[(next.index + 1) % days.count].id, on: next.date)
    }

    /// The day `id` was trained on `date`, so the one after it comes next, starting the day after.
    mutating func completeDay(id: UUID, on date: Date, calendar: Calendar = .current) {
        guard let index = days.firstIndex(where: { $0.id == id }) else { return }
        let start = calendar.startOfDay(for: date)
        setNextDay(id: days[(index + 1) % days.count].id,
                   on: calendar.date(byAdding: .day, value: 1, to: start) ?? date)
    }

    /// The first workout day at or after what is next, looking past rest days.
    func upcomingWorkoutDay(now: Date = Date(), calendar: Calendar = .current) -> SplitDay? {
        guard let next = nextDay(now: now, calendar: calendar) else { return nil }
        return (0..<days.count).lazy.map { self.days[(next.index + $0) % self.days.count] }.first { !$0.isRest }
    }

    /// Editing the cycle can delete the day that was next. The first day after it that is still
    /// there takes over, instead of the split silently going back to Day 1.
    mutating func keepPosition(from old: TrainingSplit) {
        guard let id = nextDayID, !days.isEmpty, !days.contains(where: { $0.id == id }),
              let index = old.days.firstIndex(where: { $0.id == id }) else { return }
        let kept = Set(days.map(\.id))
        nextDayID = (1..<max(old.days.count, 2)).lazy
            .map { old.days[(index + $0) % old.days.count].id }
            .first { kept.contains($0) }
    }
}

/// The on-disk shape of `splits.json`: the list and which one is active, written together so
/// the pointer and the list can never be saved out of step.
struct StoredSplits: Codable {
    var splits: [TrainingSplit] = []
    var activeSplitID: UUID?

    init(splits: [TrainingSplit] = [], activeSplitID: UUID? = nil) {
        self.splits = splits
        self.activeSplitID = activeSplitID
    }

    enum CodingKeys: String, CodingKey { case splits, activeSplitID }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        splits = try c.decodeIfPresent([TrainingSplit].self, forKey: .splits) ?? []
        activeSplitID = try c.decodeIfPresent(UUID.self, forKey: .activeSplitID)
    }
}

// MARK: - Premade splits

// CLAUDE  Date 12/17/2026
// A shipped split: a cycle of premade workout slugs (nil = rest). Like PremadeWorkout it is
// compiled in and never persisted; installing one (AppStore.installPremadeSplit) installs any
// premade workout the library lacks, then creates an ordinary TrainingSplit.
struct PremadeSplit: Identifiable {
    /// Stable slug, stored on the installed split as `premadeID`. Never change one once shipped.
    let id: String
    let name: String
    let subtitle: String
    /// One entry per day of the cycle: a `PremadeWorkout.id`, or nil for a rest day.
    let days: [String?]

    var cycleLength: Int { days.count }
    var workoutDayCount: Int { days.compactMap { $0 }.count }

    /// Workouts per 7 days if the cycle repeats forever.
    var workoutsPerWeek: Double {
        cycleLength == 0 ? 0 : Double(workoutDayCount) * 7 / Double(cycleLength)
    }
}

// CLAUDE  Date 12/17/2026
// The shipped list. PLACEHOLDER CONTENT, blocked on Bryce (new_workouts/presets.md): one
// cycle built from the two placeholder premade workouts so the install path is testable end
// to end. Replace `all` when the real splits are authored; nothing else needs to change.
enum PremadeSplits {
    static let all: [PremadeSplit] = [
        PremadeSplit(id: "sample-3-day",
                     name: "Sample 3-Day Cycle",
                     subtitle: "Push Day, Full Body A, rest",
                     days: ["push-day", "full-body-a", nil]),
    ]

    static func split(id: String) -> PremadeSplit? {
        all.first { $0.id == id }
    }

    /// Catalog mistakes: a day naming a workout that isn't shipped, a cycle outside 1...14 days,
    /// or a repeated slug. Empty when the catalog is sound. AppStore asserts on it in debug.
    static func problems() -> [String] {
        var found: [String] = []
        let workoutSlugs = Set(PremadeWorkouts.all.map(\.id))
        var seen = Set<String>()
        for split in all {
            if !seen.insert(split.id).inserted { found.append("duplicate premade split id \(split.id)") }
            if !TrainingSplit.dayRange.contains(split.cycleLength) {
                found.append("\(split.id): cycle of \(split.cycleLength) days is outside \(TrainingSplit.dayRange)")
            }
            for slug in split.days.compactMap({ $0 }) where !workoutSlugs.contains(slug) {
                found.append("\(split.id): unknown premade workout \"\(slug)\"")
            }
        }
        return found
    }
}
