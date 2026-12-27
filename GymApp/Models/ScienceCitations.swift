import Foundation

// CLAUDE  Date 12/17/2026
// How strong the evidence behind a lift's muscle mapping is. Shown as a label in the Why
// sheet so Agil never presents an anatomy-based mapping as if a study proved it.
//   measuredGrowth: longitudinal MRI or ultrasound study (or a meta-analysis of them)
//   muscleActivity: EMG or another acute study, which predicts growth only loosely
//   anatomy:        worked out from joint actions, no study behind it
//   userDefined:    the user's own mapping (Exercise.customTargets)
enum EvidenceLevel: Hashable {
    case measuredGrowth, muscleActivity, anatomy, userDefined

    var title: String {
        switch self {
        case .measuredGrowth: return "Measured growth"
        case .muscleActivity: return "Muscle activity (EMG)"
        case .anatomy:        return "Based on anatomy"
        case .userDefined:    return "Your mapping"
        }
    }
}

// CLAUDE  Date 12/17/2026
// One published study. Every entry in ScienceCitations.all was checked against its PubMed
// abstract and its DOI on 12/17/2026 (see "Sources log" in science_based_programming.md), and
// `finding` restates only what that abstract reports. `year` is the year of the journal issue.
struct ScienceCitation: Identifiable, Hashable {
    let id: String            // stable slug, e.g. "maeo-2023-triceps"
    let authors: String       // "Maeo et al."
    let year: Int
    let title: String
    let journal: String       // abbreviated, e.g. "Eur J Sport Sci"
    let doi: String?          // opens https://doi.org/<doi>
    let finding: String       // one plain sentence, no hype
    let level: EvidenceLevel
    let isPreprint: Bool

    /// "Maeo et al. 2023 · Eur J Sport Sci", the line under the finding in the Why sheet.
    var reference: String { "\(authors) \(year) · \(journal)" }

    /// The link the Why sheet opens in Safari. nil when the paper has no DOI.
    var doiURL: URL? { doi.flatMap { URL(string: "https://doi.org/\($0)") } }
}

// CLAUDE  Date 12/17/2026
// The compiled-in citation library, so the Why sheet works offline and in Ghost Mode. Never
// add an entry from memory: the DOI must resolve and `finding` must match the abstract or the
// results (rules in science_based_programming.md section 6.2). Lifts point at entries by `id`
// through TargetingEntry.citationIDs.
enum ScienceCitations {

    // MARK: Frequency and scoring (shown on frequency screens, not tied to one lift)

    static let schoenfeld2016 = ScienceCitation(
        id: "schoenfeld-2016-frequency",
        authors: "Schoenfeld et al.", year: 2016,
        title: "Effects of Resistance Training Frequency on Measures of Muscle Hypertrophy: A Systematic Review and Meta-Analysis",
        journal: "Sports Med", doi: "10.1007/s40279-016-0543-8",
        finding: "Across ten studies, higher training frequency gave a larger hypertrophy effect than lower (0.49 vs 0.30), and the authors concluded a muscle should be trained at least twice a week.",
        level: .measuredGrowth, isPreprint: false)

    static let schoenfeld2019 = ScienceCitation(
        id: "schoenfeld-2019-frequency",
        authors: "Schoenfeld et al.", year: 2019,
        title: "How many times per week should a muscle be trained to maximize muscle hypertrophy? A systematic review and meta-analysis of studies examining the effects of resistance training frequency",
        journal: "J Sports Sci", doi: "10.1080/02640414.2018.1555906",
        finding: "Across 25 studies there was no significant difference in muscle growth between higher and lower training frequency when weekly volume was equated.",
        level: .measuredGrowth, isPreprint: false)

    static let pelland2026 = ScienceCitation(
        id: "pelland-2026-fractional-sets",
        authors: "Pelland et al.", year: 2026,
        title: "The Resistance Training Dose Response: Meta-Regressions Exploring the Effects of Weekly Volume and Frequency on Muscle Hypertrophy and Strength Gains",
        journal: "Sports Med", doi: "10.1007/s40279-025-02344-w",
        finding: "In a meta-regression of 67 studies, counting sets that only indirectly train a muscle as half a set fit the data better than counting them as full sets or not at all.",
        level: .measuredGrowth, isPreprint: false)

    // MARK: Lift-specific growth studies

    static let maeo2023 = ScienceCitation(
        id: "maeo-2023-triceps",
        authors: "Maeo et al.", year: 2023,
        title: "Triceps brachii hypertrophy is substantially greater after elbow extension training performed in the overhead versus neutral arm position",
        journal: "Eur J Sport Sci", doi: "10.1080/17461391.2022.2100279",
        finding: "After 12 weeks in 21 adults, overhead cable elbow extensions grew the triceps long head 1.5 times as much as the same exercise with the arm at the side (+28.5% vs +19.6%, by MRI).",
        level: .measuredGrowth, isPreprint: false)

    static let maeo2021 = ScienceCitation(
        id: "maeo-2021-hamstrings",
        authors: "Maeo et al.", year: 2021,
        title: "Greater Hamstrings Muscle Hypertrophy but Similar Damage Protection after Training at Long versus Short Muscle Lengths",
        journal: "Med Sci Sports Exerc", doi: "10.1249/MSS.0000000000002523",
        finding: "After 12 weeks in 20 adults, seated leg curls grew the whole hamstrings more than prone leg curls (+14% vs +9%, by MRI).",
        level: .measuredGrowth, isPreprint: false)

    static let kinoshita2023 = ScienceCitation(
        id: "kinoshita-2023-calves",
        authors: "Kinoshita et al.", year: 2023,
        title: "Triceps surae muscle hypertrophy is greater after standing versus seated calf-raise training",
        journal: "Front Physiol", doi: "10.3389/fphys.2023.1272106",
        finding: "After 12 weeks in 14 adults, standing calf raises grew the lateral and medial gastrocnemius far more than seated raises (+12.4% vs +1.7% and +9.2% vs +0.6%), while soleus growth was similar (+2.1% vs +2.9%).",
        level: .measuredGrowth, isPreprint: false)

    static let kubo2019 = ScienceCitation(
        id: "kubo-2019-squat-depth",
        authors: "Kubo et al.", year: 2019,
        title: "Effects of squat training with different depths on lower limb muscle volumes",
        journal: "Eur J Appl Physiol", doi: "10.1007/s00421-019-04181-y",
        finding: "After 10 weeks in 17 men, full and half squats raised knee extensor volume by about 5%, but the rectus femoris and hamstrings did not grow, while the adductors and glute max did, more so with full squats.",
        level: .measuredGrowth, isPreprint: false)

    static let kinoshita2026 = ScienceCitation(
        id: "kinoshita-2026-ke-vs-lp",
        authors: "Kinoshita et al.", year: 2026,
        title: "Hypertrophic Effects of Single- versus Multi-Joint Exercise: A Direct Comparison between Knee Extension and Leg Press",
        journal: "Med Sci Sports Exerc", doi: "10.1249/MSS.0000000000003957",
        finding: "After 12 weeks in 17 adults, leg extensions grew the rectus femoris far more than leg presses (+13.2% vs +1.1%) with similar vasti growth, and only leg presses grew the glute max (+15.4%) and adductor magnus (+6.2%).",
        level: .measuredGrowth, isPreprint: false)

    static let chaves2020 = ScienceCitation(
        id: "chaves-2020-incline",
        authors: "Chaves et al.", year: 2020,
        title: "Effects of Horizontal and Incline Bench Press on Neuromuscular Adaptations in Untrained Young Men",
        journal: "Int J Exerc Sci", doi: "10.70252/FDNB1158",
        finding: "In 47 untrained men training once a week for 8 weeks, the incline group grew most at the upper chest site (second intercostal space), and the other two measured sites did not differ between groups.",
        level: .measuredGrowth, isPreprint: false)

    static let larsen2025 = ScienceCitation(
        id: "larsen-2025-lateral-raise",
        authors: "Larsen et al.", year: 2025,
        title: "Dumbbell versus cable lateral raises for lateral deltoid hypertrophy: an experimental study",
        journal: "Front Physiol", doi: "10.3389/fphys.2025.1611468",
        finding: "Over 8 weeks in 24 trained lifters, dumbbell and cable lateral raises increased lateral deltoid thickness by similar amounts (3.3% to 4.6%, by ultrasound).",
        level: .measuredGrowth, isPreprint: false)

    // MARK: Lift-specific muscle activity studies

    static let cabral2022 = ScienceCitation(
        id: "cabral-2022-pec-emg",
        authors: "Cabral et al.", year: 2022,
        title: "Non-uniform excitation of the pectoralis major muscle during flat and inclined bench press exercises",
        journal: "Scand J Med Sci Sports", doi: "10.1111/sms.14082",
        finding: "In 8 volunteers, EMG activity was highest over the sternocostal head on a flat bench and shifted toward the clavicular head on a 45 degree incline.",
        level: .muscleActivity, isPreprint: false)

    static let andersen2014 = ScienceCitation(
        id: "andersen-2014-pulldown-grip",
        authors: "Andersen et al.", year: 2014,
        title: "Effects of grip width on muscle strength and activation in the lat pull-down",
        journal: "J Strength Cond Res", doi: "10.1097/JSC.0000000000000232",
        finding: "In 15 men, narrow, medium and wide pronated grips gave similar lat, trapezius and infraspinatus EMG, though 6-rep-max loads were higher with narrow and medium grips than wide.",
        level: .muscleActivity, isPreprint: false)

    static let buonsenso2025 = ScienceCitation(
        id: "buonsenso-2025-pulldown",
        authors: "Buonsenso et al.", year: 2025,
        title: "Electromyographic Analysis of Back Muscle Activation During Lat Pulldown Exercise: Effects of Grip Variations and Forearm Orientation",
        journal: "J Funct Morphol Kinesiol", doi: "10.3390/jfmk10030345",
        finding: "In 40 trained men across seven pulldown variations, back-muscle EMG did not differ, except that the posterior deltoid was more active with a wide pronated grip and a 30 degree trunk lean.",
        level: .muscleActivity, isPreprint: false)

    static let contreras2015 = ScienceCitation(
        id: "contreras-2015-hip-thrust",
        authors: "Contreras et al.", year: 2015,
        title: "A Comparison of Gluteus Maximus, Biceps Femoris, and Vastus Lateralis Electromyographic Activity in the Back Squat and Barbell Hip Thrust Exercises",
        journal: "J Appl Biomech", doi: "10.1123/jab.2014-0301",
        finding: "In 13 trained women, the barbell hip thrust gave higher glute max and biceps femoris EMG than the back squat (upper glute max mean 69.5% vs 29.4%).",
        level: .muscleActivity, isPreprint: false)

    // MARK: Lookup

    static let all: [ScienceCitation] = [
        schoenfeld2016, schoenfeld2019, pelland2026,
        maeo2023, maeo2021, kinoshita2023, kubo2019, kinoshita2026, chaves2020, larsen2025,
        cabral2022, andersen2014, buonsenso2025, contreras2015,
    ]

    private static let byID: [String: ScienceCitation] =
        Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// The citation with this id, or nil if there is none.
    static func citation(id: String) -> ScienceCitation? { byID[id] }

    /// The citations for the frequency screens: why twice a week, and why the honesty note.
    static let frequencyIDs = [schoenfeld2016.id, schoenfeld2019.id]

    /// The citation behind counting indirect work as half a set (the 0.5 secondary weight).
    static let scoringIDs = [pelland2026.id]

    // MARK: Plain-language notes the Why sheet shows

    /// Section 3.6: what frequency can and can't tell you. Two sentences, no hype.
    static let frequencyNote = "Training each muscle at least twice a week beat once a week in Schoenfeld 2016. A later analysis (Schoenfeld 2019) found that when weekly sets are equal, how you split them across the week matters less, so frequency is simple to act on but not the whole picture."

    /// Section 3.1: the tertiary weight has no study behind it.
    static let tertiaryNote = "Muscles that only help (stabilizers and minor contributors) count as a quarter of a set. That weight is an Agil estimate, not from a study."
}
