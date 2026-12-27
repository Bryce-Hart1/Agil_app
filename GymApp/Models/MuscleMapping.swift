import Foundation

// CLAUDE  Date 12/17/2026
// The editing rules behind the exercise editor's "Muscles worked" section, as pure functions so
// they can be checked without a view: changing one zone's role, what the preview map paints, which
// zones can still be added, and what a Save writes into Exercise.customTargets. Display-only data:
// nothing here touches logging or achievements, and it never edits the seed catalog.
enum MuscleMapping {

    // MARK: Editing rows

    /// `targets` with `zone` set to `role`, or removed when `role` is nil (the "Off" choice).
    /// An existing row keeps its place and a new one goes last, so a row never jumps while it is
    /// being changed. A zone listed twice collapses to one row.
    static func setting(_ role: TargetRole?, for zone: MuscleZone, in targets: [ZoneTarget]) -> [ZoneTarget] {
        var result = normalized(targets)
        if let index = result.firstIndex(where: { $0.zone == zone }) {
            if let role { result[index].role = role } else { result.remove(at: index) }
        } else if let role {
            result.append(ZoneTarget(zone: zone, role: role))
        }
        return result
    }

    /// Each zone once, at its strongest role, in first-seen order.
    static func normalized(_ targets: [ZoneTarget]) -> [ZoneTarget] {
        var result: [ZoneTarget] = []
        for target in targets {
            if let index = result.firstIndex(where: { $0.zone == target.zone }) {
                if target.role.weight > result[index].role.weight { result[index].role = target.role }
            } else {
                result.append(target)
            }
        }
        return result
    }

    static func role(of zone: MuscleZone, in targets: [ZoneTarget]) -> TargetRole? {
        targets.filter { $0.zone == zone }.map(\.role).max { $0.weight < $1.weight }
    }

    // MARK: Preview map

    /// Values for `BodyMapView` so a role paints like a frequency band: Main as on target, Also
    /// works as close, a little as low. The preview hides the frequency legend and shows its own.
    static func mapValues(_ targets: [ZoneTarget]) -> [MuscleZone: Double] {
        var values: [MuscleZone: Double] = [:]
        for target in normalized(targets) {
            switch target.role {
            case .primary:   values[target.zone] = MuscleZoneScoring.targetFrequency
            case .secondary: values[target.zone] = MuscleZoneScoring.closeFrequency
            case .tertiary:  values[target.zone] = MuscleZoneScoring.closeFrequency / 2
            }
        }
        return values
    }

    // MARK: Adding a muscle

    /// The zones not yet in `targets`, grouped by body region in region order, zones in their
    /// usual order. Regions with nothing left are dropped.
    static func addableZones(excluding targets: [ZoneTarget]) -> [(region: MuscleRegion, zones: [MuscleZone])] {
        let used = Set(targets.map(\.zone))
        return MuscleRegion.allCases.compactMap { region in
            let zones = MuscleZone.allCases.filter { $0.parent == region && !used.contains($0) }
            return zones.isEmpty ? nil : (region: region, zones: zones)
        }
    }

    // MARK: What Save writes

    /// The value for `Exercise.customTargets` when the editor saves:
    /// - nil for a cardio lift (it has no muscle mapping);
    /// - nil for a catalog lift that was not customized, so it keeps following Agil's mapping and
    ///   any later research update (`catalogTargets` is the catalog entry for the SAVED name);
    /// - the user's rows once they touched any, even if they emptied the list;
    /// - otherwise the derived defaults, written out so the lift's mapping cannot change if the
    ///   derivation table does. Defaults that are empty stay nil: nothing was decided, and the
    ///   split analysis keeps flagging the lift as "Not mapped".
    static func targetsToSave(isCardio: Bool, catalogTargets: [ZoneTarget]?, customizing: Bool,
                              touched: Bool, draft: [ZoneTarget], derived: [ZoneTarget]) -> [ZoneTarget]? {
        if isCardio { return nil }
        if catalogTargets != nil && !customizing { return nil }
        if touched { return normalized(draft) }
        let defaults = normalized(derived)
        return defaults.isEmpty ? nil : defaults
    }
}

// MARK: - The editor's state

// CLAUDE  Date 12/17/2026
// Everything the exercise editor decides about "Muscles worked", as a value type so the rules can be
// checked without a view. The rows follow the muscle group and primary mover (`Context.derived`)
// until one is changed; after that `draft` is the user's own list. A seed lift (one with a catalog
// entry for its name) shows Agil's mapping read-only until Customize, and Reset goes back. Nothing
// is stored on the lift until the editor saves `targetsToSave`.
struct MuscleMappingEditor {
    /// What the form says right now, passed in on every call so this type holds no stale copy.
    struct Context {
        var name: String
        var isCardio: Bool
        /// Derived from the muscle group and primary mover the form currently resolves to.
        var derived: [ZoneTarget]
    }

    private(set) var draft: [ZoneTarget]
    private(set) var touched: Bool
    private(set) var customizing: Bool
    private let original: Exercise?

    /// `editing` is the saved lift being edited, nil for a new one.
    init(editing: Exercise?) {
        original = editing
        draft = editing?.customTargets ?? []
        touched = editing?.customTargets != nil
        customizing = editing?.customTargets != nil
    }

    // MARK: Reading

    /// Agil's catalog entry for the name as typed (seed lifts and their brand variants).
    func catalogEntry(_ context: Context) -> TargetingEntry? {
        context.isCardio ? nil : ExerciseTargeting.entry(forName: context.name.trimmingCharacters(in: .whitespaces))
    }

    /// A seed lift renamed to something the catalog does not know. Its mapping would silently turn
    /// into the derived one, so the rows keep what it had and Save writes it out.
    func isRenamedAwayFromCatalog(_ context: Context) -> Bool {
        guard let original else { return false }
        return original.customTargets == nil && original.catalogEntry != nil && catalogEntry(context) == nil
    }

    /// Agil's own mapping is showing, read-only, until Customize.
    func isLocked(_ context: Context) -> Bool {
        catalogEntry(context) != nil && !customizing
    }

    /// A customized seed lift can go back to Agil's mapping.
    func canReset(_ context: Context) -> Bool {
        catalogEntry(context) != nil && customizing
    }

    /// The rows before any change: carried over from a renamed seed lift, else the derived ones.
    func untouchedTargets(_ context: Context) -> [ZoneTarget] {
        if isRenamedAwayFromCatalog(context), let original { return original.resolvedTargets }
        return context.isCardio ? [] : context.derived
    }

    /// The rows to show.
    func targets(_ context: Context) -> [ZoneTarget] {
        if isLocked(context), let entry = catalogEntry(context) { return entry.targets }
        return touched ? draft : untouchedTargets(context)
    }

    /// Whether the mapping on screen is the user's (as opposed to Agil's or derived from anatomy).
    func isUsersMapping(_ context: Context) -> Bool {
        !isLocked(context) && (touched || isRenamedAwayFromCatalog(context))
    }

    func evidence(_ context: Context) -> EvidenceLevel {
        if isLocked(context), let entry = catalogEntry(context) { return entry.level }
        return isUsersMapping(context) ? .userDefined : .anatomy
    }

    // MARK: Changing

    /// One row changed. The first change turns the derived rows into the user's own list.
    mutating func setRole(_ role: TargetRole?, for zone: MuscleZone, in context: Context) {
        guard !isLocked(context) else { return }
        draft = MuscleMapping.setting(role, for: zone, in: targets(context))
        touched = true
    }

    /// Copies Agil's mapping into the draft and unlocks it. Nothing is lost, tertiary rows included.
    mutating func customize(_ context: Context) {
        guard let entry = catalogEntry(context) else { return }
        draft = entry.targets
        touched = true
        customizing = true
    }

    /// Back to Agil's mapping (saved as no custom mapping at all).
    mutating func reset() {
        draft = []
        touched = false
        customizing = false
    }

    // MARK: Saving

    /// The value for `Exercise.customTargets` (see MuscleMapping.targetsToSave).
    func targetsToSave(_ context: Context) -> [ZoneTarget]? {
        MuscleMapping.targetsToSave(isCardio: context.isCardio,
                                    catalogTargets: catalogEntry(context)?.targets,
                                    customizing: customizing, touched: touched,
                                    draft: draft, derived: untouchedTargets(context))
    }
}

// MARK: - Role words

extension TargetRole {
    /// The word on a row's picker. Users choose Main or Also works; "A little" only appears on a
    /// row copied from the seed catalog, so Customize loses nothing.
    var editorTitle: String {
        switch self {
        case .primary:   return "Main"
        case .secondary: return "Also works"
        case .tertiary:  return "A little"
        }
    }
}
