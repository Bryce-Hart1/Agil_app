import Foundation

// CLAUDE  Date 12/17/2026
// The 25 "muscle zones" the science-based split analysis scores. Finer than MuscleRegion,
// which stays the library browse section. Pure data: nothing here reads the store, and
// the scoring lives in MuscleZoneScoring. Adding a zone means adding its body-map slugs
// below and to every art pack (see science_based_programming.md section 5.6.2).
enum MuscleZone: String, Codable, CaseIterable, Hashable {
    case chestUpper, chestLower
    case frontDelt, sideDelt, rearDelt
    case lats, upperTraps, midTraps, spinalErectors
    case biceps, tricepsLong, tricepsShort, forearmFlexors, forearmExtensors
    case abs, obliques, serratus
    case quadsRectusFemoris, quadsVasti, hamstrings, gluteMax, gluteMed, adductors
    case gastrocnemius, soleus

    var title: String {
        switch self {
        case .chestUpper:         return "Upper chest"
        case .chestLower:         return "Mid/lower chest"
        case .frontDelt:          return "Front delts"
        case .sideDelt:           return "Side delts"
        case .rearDelt:           return "Rear delts"
        case .lats:               return "Lats"
        case .upperTraps:         return "Upper traps"
        case .midTraps:           return "Mid traps / rhomboids"
        case .spinalErectors:     return "Lower back"
        case .biceps:             return "Biceps / brachialis"
        case .tricepsLong:        return "Triceps long head"
        case .tricepsShort:       return "Triceps lateral/medial"
        case .forearmFlexors:     return "Forearm flexors / grip"
        case .forearmExtensors:   return "Forearm extensors"
        case .abs:                return "Abs"
        case .obliques:           return "Obliques"
        case .serratus:           return "Serratus"
        case .quadsRectusFemoris: return "Rectus femoris"
        case .quadsVasti:         return "Quads (vasti)"
        case .hamstrings:         return "Hamstrings"
        case .gluteMax:           return "Glute max"
        case .gluteMed:           return "Glute med"
        case .adductors:          return "Adductors"
        case .gastrocnemius:      return "Calves (gastrocnemius)"
        case .soleus:             return "Calves (soleus)"
        }
    }

    /// The coarse library region this zone belongs to (serratus lives in `.other`).
    var parent: MuscleRegion {
        switch self {
        case .chestUpper, .chestLower:
            return .chest
        case .frontDelt, .sideDelt, .rearDelt:
            return .shoulders
        case .lats, .upperTraps, .midTraps, .spinalErectors:
            return .back
        case .biceps, .tricepsLong, .tricepsShort, .forearmFlexors, .forearmExtensors:
            return .arms
        case .abs, .obliques:
            return .core
        case .serratus:
            return .other
        case .quadsRectusFemoris, .quadsVasti, .hamstrings, .gluteMax, .gluteMed,
             .adductors, .gastrocnemius, .soleus:
            return .legs
        }
    }

    // CLAUDE  Date 12/17/2026
    // The body-map path slugs this zone paints, both sides of the figure. Mirrors the slug
    // column of section 2, which is also the required-id list in the art-pack contract.
    // The `forearm` slug is the front view; the other forearm slugs are the back view.
    var bodyMapSlugs: [String] {
        switch self {
        case .chestUpper:         return ["chest-upper"]
        case .chestLower:         return ["chest-lower"]
        case .frontDelt:          return ["shoulder-front"]
        case .sideDelt:           return ["shoulder-side"]
        case .rearDelt:           return ["deltoid-rear"]
        case .lats:               return ["lats-upper", "lats-mid", "lats-lower"]
        case .upperTraps:         return ["traps-upper"]
        case .midTraps:           return ["traps-mid", "traps-lower"]
        case .spinalErectors:     return ["lower-back-erectors", "lower-back-ql"]
        case .biceps:             return ["biceps", "brachialis"]
        case .tricepsLong:        return ["triceps-long"]
        case .tricepsShort:       return ["triceps-lateral"]
        case .forearmFlexors:     return ["forearm", "forearm-flexors"]
        case .forearmExtensors:   return ["forearm-extensors"]
        case .abs:                return ["abs-upper", "abs-lower"]
        case .obliques:           return ["obliques"]
        case .serratus:           return ["serratus-anterior"]
        case .quadsRectusFemoris: return ["quads-rf"]
        case .quadsVasti:         return ["quads"]
        case .hamstrings:         return ["hamstrings-medial", "hamstrings-lateral"]
        case .gluteMax:           return ["gluteus-maximus"]
        case .gluteMed:           return ["gluteus-medius"]
        case .adductors:          return ["adductors"]
        case .gastrocnemius:      return ["calves-gastroc-medial", "calves-gastroc-lateral"]
        case .soleus:             return ["calves-soleus"]
        }
    }
}

// CLAUDE  Date 12/17/2026
// How much one lift works a zone. The weight is what one completed set adds to that zone's
// stimulus; the numbers live in MuscleZoneScoring so every tunable constant is in one file.
// Primary and secondary follow Pelland et al. fractional set counting; tertiary (stabilizer,
// minor contributor) is an Agil heuristic, not a study.
enum TargetRole: String, Codable, Hashable {
    case primary, secondary, tertiary

    var weight: Double {
        switch self {
        case .primary:   return MuscleZoneScoring.primaryWeight
        case .secondary: return MuscleZoneScoring.secondaryWeight
        case .tertiary:  return MuscleZoneScoring.tertiaryWeight
        }
    }
}

/// One zone a lift works, and how much.
struct ZoneTarget: Codable, Hashable {
    var zone: MuscleZone
    var role: TargetRole

    // Short constructors so the mapping tables read as data and stay cheap to type-check.
    static func primary(_ zone: MuscleZone) -> ZoneTarget { ZoneTarget(zone: zone, role: .primary) }
    static func secondary(_ zone: MuscleZone) -> ZoneTarget { ZoneTarget(zone: zone, role: .secondary) }
    static func tertiary(_ zone: MuscleZone) -> ZoneTarget { ZoneTarget(zone: zone, role: .tertiary) }
}
