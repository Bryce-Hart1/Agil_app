import Foundation

// CLAUDE  Date 12/17/2026
// What the app knows about one seed lift's muscle mapping: the zones it works and how much,
// how strong the evidence is, which studies back it, and a plain-language note for the Why
// sheet. `level` is the strongest evidence behind ANY zone in `targets`; roles with no study
// behind them (stabilizers, grip) come from anatomy and the note says so where it matters.
struct TargetingEntry {
    let targets: [ZoneTarget]
    let level: EvidenceLevel
    let citationIDs: [String]
    let note: String?

    /// The entry's studies, resolved from the compiled-in library (unknown ids are skipped).
    var citations: [ScienceCitation] { citationIDs.compactMap(ScienceCitations.citation(id:)) }
}

// CLAUDE  Date 12/17/2026
// Compiled-in muscle mapping for the 55 seed strength lifts, keyed by lowercased name. Lives
// in code instead of on each Exercise row so a science update ships with the app and reaches
// every install with no migration or seedLibraryVersion bump; brand variants share the base
// lift's name, so they inherit it. Cardio machines have no entry (they are skipped in scoring).
// Mappings were checked on 12/17/2026 against the studies in ScienceCitations; the changes from
// the first draft are in the "Sources log" of science_based_programming.md.
enum ExerciseTargeting {

    /// The entry for a lift name (any case), or nil for a custom lift or a cardio machine.
    static func entry(forName name: String) -> TargetingEntry? { catalog[name.lowercased()] }

    // Rules this file keeps (checked by `problems(forSeeds:)`):
    //   - a lift backed by growth or EMG studies cites at least one; an anatomy lift cites none
    //   - every citation id exists, every entry has a target, no zone appears twice in an entry
    static let catalog: [String: TargetingEntry] = {
        var rows: [String: TargetingEntry] = [:]
        func add(_ name: String, _ level: EvidenceLevel, _ targets: [ZoneTarget],
                 cites: [String] = [], note: String? = nil) {
            rows[name.lowercased()] = TargetingEntry(targets: targets, level: level,
                                                     citationIDs: cites, note: note)
        }
        let mapped = "Mapped from joint actions. No growth study of this lift was found."

        // MARK: Legs, quads
        add("Hack Squat", .anatomy,
            [.primary(.quadsVasti), .secondary(.gluteMax), .secondary(.adductors)],
            note: "Mapped like the squat and leg press, which have studies. No growth study of the hack squat itself was found.")
        add("Barbell Back Squat", .measuredGrowth,
            [.primary(.quadsVasti), .secondary(.gluteMax), .secondary(.adductors), .tertiary(.spinalErectors)],
            cites: ["kubo-2019-squat-depth"],
            note: "A 10-week MRI study found squats grew the quads, glute max and adductors but not the rectus femoris or hamstrings. The lower back role is from anatomy.")
        add("Leg Press", .measuredGrowth,
            [.primary(.quadsVasti), .secondary(.gluteMax), .secondary(.adductors)],
            cites: ["kinoshita-2026-ke-vs-lp"],
            note: "A 12-week MRI study found leg presses grew the vasti, glute max (+15.4%) and adductor magnus (+6.2%), but barely the rectus femoris (+1.1%, not significant).")
        add("Leg Extension", .measuredGrowth,
            [.primary(.quadsRectusFemoris), .primary(.quadsVasti)],
            cites: ["kinoshita-2026-ke-vs-lp"],
            note: "A 12-week MRI study found leg extensions grew the rectus femoris +13.2% and the vasti +5.0% to +7.2%.")
        add("Bulgarian Split Squat", .anatomy,
            [.primary(.quadsVasti), .primary(.gluteMax), .secondary(.adductors), .secondary(.gluteMed)],
            note: "Mapped from joint actions. The rectus femoris is not counted, because squat and leg press studies found it barely grows from those patterns.")

        // MARK: Legs, hamstrings
        add("Seated Leg Curl", .measuredGrowth,
            [.primary(.hamstrings), .tertiary(.gastrocnemius)],
            cites: ["maeo-2021-hamstrings"],
            note: "A 12-week MRI study found seated leg curls grew the hamstrings +14%, more than prone curls (+9%). The calf role is from anatomy.")
        add("Romanian Deadlift", .anatomy,
            [.primary(.hamstrings), .primary(.gluteMax), .secondary(.adductors),
             .secondary(.spinalErectors), .tertiary(.forearmFlexors)],
            note: mapped)
        add("Lying Leg Curl", .measuredGrowth,
            [.primary(.hamstrings), .tertiary(.gastrocnemius)],
            cites: ["maeo-2021-hamstrings"],
            note: "The same 12-week MRI study found prone leg curls grew the hamstrings +9%, less than seated curls (+14%). The calf role is from anatomy.")
        add("Stiff-Leg Deadlift", .anatomy,
            [.primary(.hamstrings), .primary(.gluteMax), .secondary(.adductors),
             .secondary(.spinalErectors), .tertiary(.forearmFlexors)],
            note: mapped)

        // MARK: Legs, glutes
        add("Hip Thrust", .muscleActivity,
            [.primary(.gluteMax), .tertiary(.hamstrings), .tertiary(.quadsVasti), .tertiary(.gluteMed)],
            cites: ["contreras-2015-hip-thrust"],
            note: "In trained women the hip thrust gave higher glute max and biceps femoris EMG than the back squat. EMG predicts growth only loosely, and the quad and glute med roles are from anatomy.")
        add("Walking Lunge", .anatomy,
            [.primary(.quadsVasti), .primary(.gluteMax), .secondary(.adductors), .secondary(.gluteMed)],
            note: mapped)
        add("Cable Kickback", .anatomy,
            [.primary(.gluteMax), .secondary(.gluteMed), .tertiary(.hamstrings)],
            note: mapped)

        // MARK: Legs, adductors, abductors
        add("Hip Adductor", .anatomy, [.primary(.adductors)],
            note: "Pressing the knees together works the adductor group. No growth study of the machine was found.")
        add("Hip Abductor", .anatomy, [.primary(.gluteMed), .secondary(.gluteMax)],
            note: "Pressing the knees apart mainly works the glute medius. No growth study of the machine was found.")

        // MARK: Legs, calves
        add("Standing Calf Raise", .measuredGrowth,
            [.primary(.gastrocnemius), .secondary(.soleus)],
            cites: ["kinoshita-2023-calves"],
            note: "A 12-week MRI study found standing raises grew the gastrocnemius (+9.2% to +12.4%) and the soleus (+2.1%).")
        add("Seated Calf Raise", .measuredGrowth,
            [.primary(.soleus)],
            cites: ["kinoshita-2023-calves"],
            note: "A 12-week MRI study found seated raises grew the soleus (+2.9%) but barely the gastrocnemius (+0.6% to +1.7%, not significant), so only the soleus is counted.")

        // MARK: Chest
        add("Incline Barbell Press", .measuredGrowth,
            [.primary(.chestUpper), .secondary(.chestLower), .secondary(.frontDelt),
             .secondary(.tricepsShort), .tertiary(.tricepsLong)],
            cites: ["chaves-2020-incline", "cabral-2022-pec-emg"],
            note: "One 8-week study in untrained men found incline pressing grew the upper chest site most, with only one of three sites differing. EMG also shifts toward the clavicular head on an incline. Delt and triceps roles are from anatomy.")
        add("Barbell Bench Press", .muscleActivity,
            [.primary(.chestLower), .secondary(.chestUpper), .secondary(.frontDelt),
             .secondary(.tricepsShort), .tertiary(.tricepsLong)],
            cites: ["cabral-2022-pec-emg"],
            note: "On a flat bench, EMG is highest over the sternocostal head (mid and lower chest). Upper chest, delt and triceps roles are from anatomy.")
        add("Cable Fly", .anatomy,
            [.primary(.chestLower), .secondary(.chestUpper), .secondary(.frontDelt)],
            note: mapped)
        add("Weighted Dip", .anatomy,
            [.primary(.chestLower), .secondary(.tricepsShort), .secondary(.frontDelt), .tertiary(.tricepsLong)],
            note: mapped)

        // MARK: Back, lats
        add("Pull-Up", .anatomy,
            [.primary(.lats), .secondary(.biceps), .secondary(.midTraps), .secondary(.rearDelt),
             .tertiary(.forearmFlexors)],
            note: mapped)
        add("Wide-Grip Lat Pulldown", .muscleActivity,
            [.primary(.lats), .secondary(.rearDelt), .secondary(.midTraps), .secondary(.biceps)],
            cites: ["andersen-2014-pulldown-grip", "buonsenso-2025-pulldown"],
            note: "EMG studies found similar lat activation across grip widths. Rear delt EMG was higher with a wide grip plus a 30 degree lean. Other roles are from anatomy.")
        add("Lat Pulldown", .muscleActivity,
            [.primary(.lats), .secondary(.biceps), .secondary(.midTraps), .secondary(.rearDelt)],
            cites: ["andersen-2014-pulldown-grip", "buonsenso-2025-pulldown"],
            note: "EMG studies found similar lat activation across grip widths, with a tendency toward more biceps work at a medium grip. Other roles are from anatomy.")
        add("Close-Grip Lat Pulldown", .muscleActivity,
            [.primary(.lats), .secondary(.biceps), .secondary(.midTraps), .tertiary(.forearmFlexors)],
            cites: ["andersen-2014-pulldown-grip", "buonsenso-2025-pulldown"],
            note: "EMG studies found similar lat activation across grip widths. Other roles are from anatomy.")
        add("Single-Arm Cable Pullover", .anatomy,
            [.primary(.lats), .tertiary(.tricepsLong)],
            note: mapped)

        // MARK: Back, mid-back and traps
        add("Chest-Supported Row", .anatomy,
            [.primary(.midTraps), .secondary(.lats), .secondary(.rearDelt), .secondary(.biceps)],
            note: mapped)
        add("Kelso Shrug", .anatomy,
            [.primary(.midTraps), .tertiary(.rearDelt)],
            note: "Mapped from the movement: it pulls the shoulder blades back and down, which works the mid traps and rhomboids rather than the upper traps. No growth study was found.")
        add("T-Bar Row", .anatomy,
            [.primary(.midTraps), .primary(.lats), .secondary(.rearDelt), .secondary(.biceps),
             .secondary(.spinalErectors), .tertiary(.forearmFlexors)],
            note: mapped)
        add("Seated Cable Row", .anatomy,
            [.primary(.midTraps), .primary(.lats), .secondary(.rearDelt), .secondary(.biceps)],
            note: mapped)
        add("Barbell Shrug", .anatomy,
            [.primary(.upperTraps), .secondary(.forearmFlexors)],
            note: mapped)

        // MARK: Back, lower back
        add("Conventional Deadlift", .anatomy,
            [.primary(.gluteMax), .primary(.hamstrings), .primary(.spinalErectors),
             .secondary(.quadsVasti), .secondary(.adductors), .secondary(.upperTraps),
             .secondary(.forearmFlexors), .tertiary(.lats)],
            note: mapped)
        add("Back Extension", .anatomy,
            [.primary(.spinalErectors), .primary(.gluteMax), .secondary(.hamstrings)],
            note: mapped)

        // MARK: Shoulders
        add("Cable Lateral Raise", .measuredGrowth,
            [.primary(.sideDelt), .tertiary(.upperTraps)],
            cites: ["larsen-2025-lateral-raise"],
            note: "An 8-week ultrasound study found dumbbell and cable lateral raises grew the lateral deltoid by similar amounts. The upper trap role is from anatomy.")
        add("Dumbbell Lateral Raise", .measuredGrowth,
            [.primary(.sideDelt), .tertiary(.upperTraps)],
            cites: ["larsen-2025-lateral-raise"],
            note: "An 8-week ultrasound study found dumbbell and cable lateral raises grew the lateral deltoid by similar amounts. The upper trap role is from anatomy.")
        add("Overhead Press", .anatomy,
            [.primary(.frontDelt), .secondary(.sideDelt), .secondary(.tricepsShort), .secondary(.chestUpper),
             .tertiary(.upperTraps), .tertiary(.tricepsLong), .tertiary(.serratus)],
            note: "Mapped from joint actions. No study was found comparing how much a press works the side delt against a lateral raise.")
        add("Reverse Pec Deck", .anatomy,
            [.primary(.rearDelt), .secondary(.midTraps)],
            note: mapped)
        add("Face Pull", .anatomy,
            [.primary(.rearDelt), .secondary(.midTraps), .tertiary(.sideDelt)],
            note: mapped)

        // MARK: Arms, biceps
        add("Barbell Curl", .anatomy,
            [.primary(.biceps), .tertiary(.forearmFlexors)],
            note: mapped)
        add("Incline Dumbbell Curl", .anatomy,
            [.primary(.biceps), .tertiary(.forearmFlexors)],
            note: mapped)
        add("Cable Curl", .anatomy,
            [.primary(.biceps), .tertiary(.forearmFlexors)],
            note: mapped)
        add("EZ-Bar Curl", .anatomy,
            [.primary(.biceps), .tertiary(.forearmExtensors), .tertiary(.forearmFlexors)],
            note: mapped)
        add("Hammer Curl", .anatomy,
            [.primary(.biceps), .secondary(.forearmExtensors)],
            note: "The brachioradialis, a forearm muscle, works hard in hammer curls and is counted under forearm extensors. No growth study was found.")

        // MARK: Arms, triceps
        add("Overhead Cable Extension", .measuredGrowth,
            [.primary(.tricepsLong), .primary(.tricepsShort)],
            cites: ["maeo-2023-triceps"],
            note: "A 12-week MRI study found overhead extensions grew the long head +28.5% (vs +19.6% with the arm at the side) and the lateral and medial heads +14.6%.")
        add("Close-Grip Bench Press", .anatomy,
            [.primary(.tricepsShort), .secondary(.chestLower), .secondary(.frontDelt),
             .tertiary(.tricepsLong), .tertiary(.chestUpper)],
            note: mapped)
        add("Triceps Pushdown", .measuredGrowth,
            [.primary(.tricepsShort), .primary(.tricepsLong)],
            cites: ["maeo-2023-triceps"],
            note: "The study's arm-at-the-side cable extension, close to a pushdown, grew the long head +19.6% and the lateral and medial heads +10.5% over 12 weeks.")
        add("Single-Arm Triceps Pushdown", .measuredGrowth,
            [.primary(.tricepsShort), .primary(.tricepsLong)],
            cites: ["maeo-2023-triceps"],
            note: "The study's arm-at-the-side cable extension, close to a pushdown, grew the long head +19.6% and the lateral and medial heads +10.5% over 12 weeks.")
        add("Skull Crusher", .anatomy,
            [.primary(.tricepsLong), .primary(.tricepsShort)],
            note: "Mapped from joint actions. It was not one of the lifts in the overhead versus arm-at-the-side study.")

        // MARK: Arms, forearms
        add("Wrist Curl", .anatomy, [.primary(.forearmFlexors)], note: mapped)
        add("Reverse Wrist Curl", .anatomy, [.primary(.forearmExtensors)], note: mapped)
        add("Farmer's Carry", .anatomy,
            [.primary(.forearmFlexors), .secondary(.upperTraps), .tertiary(.obliques), .tertiary(.abs)],
            note: mapped)

        // MARK: Core
        add("Cable Crunch", .anatomy, [.primary(.abs), .tertiary(.obliques)], note: mapped)
        add("Hanging Leg Raise", .anatomy,
            [.primary(.abs), .secondary(.obliques), .tertiary(.forearmFlexors)],
            note: mapped)
        add("Pallof Press", .anatomy, [.primary(.obliques), .secondary(.abs)], note: mapped)
        add("Plank", .anatomy, [.primary(.abs), .secondary(.obliques)], note: mapped)

        // MARK: Other
        add("Scapular Push-Up", .anatomy, [.primary(.serratus)],
            note: "Pushing the shoulder blades forward around the ribs is the serratus job. No growth study was found.")

        return rows
    }()

    // CLAUDE  Date 12/17/2026
    // Self-check for the catalog, run by AppStore at startup in debug builds only. Returns a
    // human-readable list of problems, empty when all is well: a non-cardio seed with no entry
    // (a seed rename the catalog missed), an unknown citation id, a study-backed lift with no
    // citation, an anatomy lift that cites one, an empty entry, or a zone listed twice.
    static func problems(forSeeds seeds: [Exercise]) -> [String] {
        var problems: [String] = []
        for seed in seeds where !seed.isCardio && catalog[seed.name.lowercased()] == nil {
            problems.append("No targeting entry for seed lift \"\(seed.name)\"")
        }
        for (name, entry) in catalog {
            if entry.targets.isEmpty { problems.append("\(name): no targets") }
            if Set(entry.targets.map(\.zone)).count != entry.targets.count {
                problems.append("\(name): a zone is listed twice")
            }
            for id in entry.citationIDs where ScienceCitations.citation(id: id) == nil {
                problems.append("\(name): unknown citation id \(id)")
            }
            switch entry.level {
            case .measuredGrowth, .muscleActivity:
                if entry.citationIDs.isEmpty { problems.append("\(name): \(entry.level.title) but no citation") }
            case .anatomy:
                if !entry.citationIDs.isEmpty { problems.append("\(name): anatomy lift should not cite a study") }
            case .userDefined:
                problems.append("\(name): the catalog never holds a user mapping")
            }
        }
        return problems.sorted()
    }
}

// CLAUDE  Date 12/17/2026
// How much evidence stands behind this lift's muscle mapping, for the Why sheet: the user's own
// mapping wins, then the seed catalog's level, and a custom lift mapped only from its muscle
// group is "Based on anatomy" (no study is cited for it).
extension Exercise {
    var targetingEvidence: EvidenceLevel {
        if customTargets != nil { return .userDefined }
        return catalogEntry?.level ?? .anatomy
    }
}
