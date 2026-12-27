# Science-Based Programming (plan)

*Status: spec ready for agents. T1 (zones and scoring), T2 (science catalog), T3 (body map art and view), T4 (split data model), T5 (split builder UI), T6 (exercise editor muscles), T7 (Progress muscle map), T8 (onboarding offer), T9 (acknowledgements and help) and T10 (Agil's own body art) are built. Last edited 2026-12-17 by CLAUDE with Bryce.*

---

## 0. Original vision (Bryce)

Each workout made by the Agil app itself has a much more detailed view of what it targets
(which regions of each muscle).

This pays off in a new feature where users plan out their split more thoroughly. When first
opening the app (or changing splits) the user is prompted to pick the split they want. Then they pick the actual exercises they want to do, and the app analyzes
the split to make sure they get at least 2x frequency per muscle (backed by modern science)
and shows what frequencies they would get if they followed this split.

- Check how often the user trains each region every week, and whether their strength is
  going up or down.
- **We only tell the user how they are doing.** We do not build a split for them or tell
  them to do more or less. Some premade splits are provided as starting points.
- Users build their own split and see, on a 2D body model, the frequency every muscle region
  gets. The same model shows the user's actual progress.
- Users can set both a calorie goal and a workout goal when they first open the app.

---

## 1. Decisions made (Q&A, 2026-12-16)

| # | Question | Decision |
|---|---|---|
| D1 | What does the analysis measure? | **Frequency only** (times per week per region). No weekly-volume grade. |
| D2 | When does a session "hit" a region? | **Weighted scoring.** Every completed set counts. Primary muscles carry the most weight, other muscles involved count for less. See section 3. |
| D3 | Split shape | **Rotating cycle** of any length (workout or rest days), normalized to per-7-days. A 7-day cycle is a normal weekly calendar. |
| D4 | Onboarding | **Offered, skippable.** After the existing 4 steps, offer "Set up your training" and "Set up your nutrition" (reuses `PlanSetupFlow`). Both can be done later. |
| D5 | Suggestions | **Flag only.** "Side delts: 1.2x per week (target 2x)". No lift suggestions, no auto-fix, never edits a split. |
| D6 | Region granularity | **25 regions** ("muscle zones"), split where research shows exercises hit a muscle differently. See section 2. |
| D7 | Body model in Progress | **Actual logged frequency** (same map as the planner, built from completed sets). Strength trend lives in each region's detail sheet. |
| D8 | Citations | **In-app "Why" sheet.** One-line finding plus study (authors, year, journal, DOI link), compiled into the app so it works offline and in Ghost Mode. |

Defaults CLAUDE picked that Bryce can overturn (none of these block starting):

- **"Every day" means "every cycle".** Planned frequency = what you get repeating the cycle
  forever, per 7 days.
- **Preset items with planned set count**
users must state how many sets will be done

- **Users may override the targeting of seed lifts** (with a "Reset to Agil's mapping"
  button). Custom lifts always use the user's mapping.
- **One body figure** for everyone (the art source has a single figure; see 5.1).
- **Splits stay on the device.** Not synced, not on the friend card.

---

## 2. Muscle zones

New enum `MuscleZone` (name chosen so it doesn't collide with the existing coarse
`MuscleRegion`, which stays the library browse section). Every zone has a `parent:
MuscleRegion`, a `title`, and the body-map slugs it paints (section 5).

| Zone (case) | Title | Parent | Body-map slugs (both sides) | Why it's its own zone |
|---|---|---|---|---|
| `chestUpper` | Upper chest | chest | `chest-upper` | Incline work biases the clavicular head (Chaves 2020, Cabral 2022) |
| `chestLower` | Mid/lower chest | chest | `chest-lower` | Sternal head, flat/decline/fly |
| `frontDelt` | Front delts | shoulders | `shoulder-front` | Pressing works it hard (anatomy, no study) |
| `sideDelt` | Side delts | shoulders | `shoulder-side` | Lateral raises grow it (Larsen 2025); how much pressing does is untested (anatomy) |
| `rearDelt` | Rear delts | shoulders | `deltoid-rear` | Pulls and reverse flys |
| `lats` | Lats | back | `lats-upper`, `lats-mid`, `lats-lower` | |
| `upperTraps` | Upper traps | back | `traps-upper` | Shrugs vs rows |
| `midTraps` | Mid traps / rhomboids | back | `traps-mid`, `traps-lower` | Rows, Kelso shrug |
| `spinalErectors` | Lower back | back | `lower-back-erectors`, `lower-back-ql` | |
| `biceps` | Biceps / brachialis | arms | `biceps`, `brachialis` | Separate paths share one training zone |
| `tricepsLong` | Triceps long head | arms | `triceps-long` | Overhead work grows it ~1.5x more (Maeo 2023) |
| `tricepsShort` | Triceps lateral/medial | arms | `triceps-lateral` | Pushdowns and presses |
| `forearmFlexors` | Forearm flexors / grip | arms | `forearm` (front), `forearm-flexors` (back) | |
| `forearmExtensors` | Forearm extensors | arms | `forearm-extensors` | Includes brachioradialis (hammer curls) |
| `abs` | Abs | core | `abs-upper`, `abs-lower` | |
| `obliques` | Obliques | core | `obliques` | |
| `serratus` | Serratus | other | `serratus-anterior` | |
| `quadsRectusFemoris` | Rectus femoris | legs | `quads-rf` (**new path, see 5.2**) | Squats and leg presses barely grow it, leg extensions do (Kubo 2019, Kinoshita 2026) |
| `quadsVasti` | Quads (vasti) | legs | `quads` | |
| `hamstrings` | Hamstrings | legs | `hamstrings-medial`, `hamstrings-lateral` | Seated > lying curls (Maeo 2021) |
| `gluteMax` | Glute max | legs | `gluteus-maximus` | |
| `gluteMed` | Glute med | legs | `gluteus-medius` | Abductor machine, unilateral work |
| `adductors` | Adductors | legs | `adductors` | |
| `gastrocnemius` | Calves (gastrocnemius) | legs | `calves-gastroc-medial`, `calves-gastroc-lateral` | Standing raises; seated barely grows it (Kinoshita 2023) |
| `soleus` | Calves (soleus) | legs | `calves-soleus` | Seated raises |

Body-map paths with no zone (head, face, neck, hands, feet, knees, elbows, tibialis, hip
flexor, spine) are drawn in a neutral fill and are not tappable.

---

## 3. Scoring model (frequency)

All constants live in one file (`MuscleZoneScoring.swift`) so they can be tuned.

### 3.1 How much one set counts toward a zone

Each lift lists its zones with a **role**:

| Role | Weight per set | Meaning | Backing |
|---|---|---|---|
| `primary` | **1.0** | The muscle the lift is for | Direct set (Pelland et al., fractional counting) |
| `secondary` | **0.5** | Clearly works, not the target (triceps on bench) | Indirect set = 0.5 (Pelland et al.) |
| `tertiary` | **0.25** | Stabilizer or minor contributor (forearms on rows) | **Agil heuristic, not from a study.** The Why sheet says so. |

### 3.2 From sets to a "hit"

For one **training day** (all workouts on the same calendar day merged):

```
stimulus(zone, day) = Σ over completed sets of  weight(role of zone in that lift)
dayCredit(zone, day) = min(stimulus / 2.0, 1.0)
```

- 2.0 weighted sets = a full hit (1.0). Doing 20 sets in one day still only counts as one
  day: this is frequency, not volume.
- One set of lateral raises = 0.5 credit for side delts. It counts, just not much (D2).
- 4 sets of bench = 2.0 weighted triceps sets = a full triceps hit.

### 3.3 Weekly frequency

- **Planned** (split builder): `Σ dayCredit over the cycle × 7 / cycleLength`. Set counts
  come from each day's preset (`PresetItem.targetSets`, or 3 if nil).
- **Actual** (Progress): `Σ dayCredit` over the last 7 days, with a toggle for "average of
  the last 4 weeks" (`Σ over 28 days / 4`).

### 3.4 Bands (colors and flags)

| Weekly frequency | Band | Flag text |
|---|---|---|
| 0 | Not trained (neutral gray) | "Not trained in this split" |
| > 0 and < 1.0 | Low | "Side delts: 0.5x per week. Research supports at least 2x." |
| 1.0 to < 2.0 | Close | "Side delts: 1.5x per week. Research supports at least 2x." |
| ≥ 2.0 | On target | none |

The flag copy only states the number and the target (D5). It never says "add X".

### 3.5 What counts as a set

- Only sets with `completedAt != nil` count for **actual**. Planned counts preset targets.
- Cardio exercises and cardio bouts are skipped (`Exercise.isCardio`, `isCardioBout`).
- Unilateral lifts: a left + right pair counts as **one** set (the map is symmetric). Reuse
  the pairing rule in `AppStore.logicalSetCount(of:)` (currently `private` and returns
  `Int?`; T1 moves it to a shared helper on `LoggedExercise`).
- No warm-up flag exists, so every completed set counts. Out of scope to add one.

### 3.6 The science honesty note

Shown at the top of the Why sheet for frequency: training each muscle at least twice a week
beat once a week in Schoenfeld 2016. A later analysis (Schoenfeld 2019) found that when
weekly sets are equal, how you split them across the week matters less. Agil shows
frequency because it's simple to act on; it is not the whole picture. Keep this in one or
two plain sentences.

---

## 4. Exercise targeting data

### 4.1 Types

```swift
enum TargetRole: String, Codable { case primary, secondary, tertiary }   // weight: 1.0 / 0.5 / 0.25
struct ZoneTarget: Codable, Hashable { var zone: MuscleZone; var role: TargetRole }

enum EvidenceLevel { case measuredGrowth, muscleActivity, anatomy, userDefined }
//  measuredGrowth = longitudinal MRI/ultrasound study    -> "Measured growth"
//  muscleActivity = EMG / acute study                    -> "Muscle activity (EMG)"
//  anatomy        = from joint actions, no study         -> "Based on anatomy"
//  userDefined    = the user's own mapping               -> "Your mapping"

struct ScienceCitation: Identifiable {
    let id: String            // stable slug, e.g. "maeo-2023-triceps"
    let authors: String       // "Maeo et al."
    let year: Int
    let title: String
    let journal: String
    let doi: String?          // opens https://doi.org/<doi>
    let finding: String       // one plain sentence, no hype
    let level: EvidenceLevel
    let isPreprint: Bool
}

struct TargetingEntry {
    let targets: [ZoneTarget]
    let level: EvidenceLevel          // strongest evidence behind this lift's mapping
    let citationIDs: [String]
    let note: String?                 // e.g. "Rectus femoris grows little from squats"
}
```

### 4.2 Where targeting comes from (resolution order)

`Exercise.resolvedTargets` returns the first of:

1. `exercise.customTargets` (new optional field, the user's mapping).
2. `ExerciseTargeting.catalog[name.lowercased()]` (compiled-in, seed lifts).
3. Derived from `primaryMover` via a fixed table (`"Triceps (Long Head)"` → `tricepsLong`
   primary, `"Pectorals (Upper)"` → `chestUpper` primary, etc., one row per
   `Exercise.commonPrimaryMovers` entry).
4. Derived from `category` (`"Quads"` → `quadsVasti` primary).
5. Empty: the planner shows the lift as "Not mapped. Tap to set muscles."

Why a name-keyed catalog instead of storing targets on every seed row: science updates ship
with the app and reach every install with no migration or `seedLibraryVersion` bump. Brand
variants share the base lift's `name`, so they inherit automatically. Seed renames already
run before anything reads the catalog.

**Codable trap:** `customTargets` must be added to BOTH `Exercise.CodingKeys` and
`init(from:)` (see the note in `Exercise.swift`), or it is silently dropped on save.

### 4.3 Draft mapping for the 55 seed lifts

CLAUDE's draft from anatomy and the studies in section 6. **The T2 agent must verify every
row, assign an evidence level, and attach citations.** P = primary, S = secondary, T = tertiary.

**T2 verified this table on 2026-12-17. `ExerciseTargeting.swift` is now the source of truth;
8 rows changed (listed in the Sources log) and the rows below are the original draft.**

| Lift | P | S | T |
|---|---|---|---|
| Hack Squat | quadsVasti | gluteMax, adductors | quadsRectusFemoris |
| Barbell Back Squat | quadsVasti | gluteMax, adductors | spinalErectors, quadsRectusFemoris |
| Leg Press | quadsVasti | gluteMax, adductors | quadsRectusFemoris |
| Leg Extension | quadsRectusFemoris, quadsVasti | | |
| Bulgarian Split Squat | quadsVasti, gluteMax | adductors, gluteMed | quadsRectusFemoris |
| Seated Leg Curl | hamstrings | | gastrocnemius |
| Romanian Deadlift | hamstrings, gluteMax | adductors, spinalErectors | forearmFlexors |
| Lying Leg Curl | hamstrings | | gastrocnemius |
| Stiff-Leg Deadlift | hamstrings, gluteMax | adductors, spinalErectors | forearmFlexors |
| Hip Thrust | gluteMax | | hamstrings, quadsVasti, gluteMed |
| Walking Lunge | quadsVasti, gluteMax | adductors, gluteMed | |
| Cable Kickback | gluteMax | gluteMed | hamstrings |
| Hip Adductor | adductors | | |
| Hip Abductor | gluteMed | gluteMax | |
| Standing Calf Raise | gastrocnemius | soleus | |
| Seated Calf Raise | soleus | | gastrocnemius |
| Incline Barbell Press | chestUpper | chestLower, frontDelt, tricepsShort | tricepsLong |
| Barbell Bench Press | chestLower | chestUpper, frontDelt, tricepsShort | tricepsLong |
| Cable Fly | chestLower | chestUpper, frontDelt | |
| Weighted Dip | chestLower | tricepsShort, frontDelt | tricepsLong |
| Pull-Up | lats | biceps, midTraps, rearDelt | forearmFlexors |
| Wide-Grip Lat Pulldown | lats | rearDelt, midTraps, biceps | |
| Lat Pulldown | lats | biceps, midTraps, rearDelt | |
| Close-Grip Lat Pulldown | lats | biceps, midTraps | forearmFlexors |
| Single-Arm Cable Pullover | lats | | tricepsLong |
| Chest-Supported Row | midTraps | lats, rearDelt, biceps | |
| Kelso Shrug | midTraps | | rearDelt |
| T-Bar Row | midTraps, lats | rearDelt, biceps, spinalErectors | forearmFlexors |
| Seated Cable Row | midTraps, lats | rearDelt, biceps | |
| Barbell Shrug | upperTraps | forearmFlexors | |
| Conventional Deadlift | gluteMax, hamstrings, spinalErectors | quadsVasti, adductors, upperTraps, forearmFlexors | lats |
| Back Extension | spinalErectors, gluteMax | hamstrings | |
| Cable Lateral Raise | sideDelt | | upperTraps |
| Dumbbell Lateral Raise | sideDelt | | upperTraps |
| Overhead Press | frontDelt | sideDelt, tricepsShort, chestUpper | upperTraps, tricepsLong, serratus |
| Reverse Pec Deck | rearDelt | midTraps | |
| Face Pull | rearDelt | midTraps | sideDelt |
| Barbell Curl | biceps | | forearmFlexors |
| Incline Dumbbell Curl | biceps | | forearmFlexors |
| Cable Curl | biceps | | forearmFlexors |
| EZ-Bar Curl | biceps | | forearmExtensors, forearmFlexors |
| Hammer Curl | biceps | forearmExtensors | |
| Overhead Cable Extension | tricepsLong | tricepsShort | |
| Close-Grip Bench Press | tricepsShort | chestLower, frontDelt | tricepsLong, chestUpper |
| Triceps Pushdown | tricepsShort | tricepsLong | |
| Single-Arm Triceps Pushdown | tricepsShort | tricepsLong | |
| Skull Crusher | tricepsLong, tricepsShort | | |
| Wrist Curl | forearmFlexors | | |
| Reverse Wrist Curl | forearmExtensors | | |
| Farmer's Carry | forearmFlexors | upperTraps | obliques, abs |
| Cable Crunch | abs | | obliques |
| Hanging Leg Raise | abs | obliques | forearmFlexors |
| Pallof Press | obliques | abs | |
| Plank | abs | obliques | |
| Scapular Push-Up | serratus | | |

The 5 cardio machines get no entry (they are skipped in scoring).

---

## 5. The 2D body model

### 5.1 Answer: art source and format

**Use the vector path data from [vulovix/body-muscles](https://github.com/vulovix/body-muscles)
(Apache-2.0), converted to native SwiftUI `Path`s. Not SVG image assets, not a web view.**

- That repo ships front and back views as raw SVG `d` strings
  (`src/data/muscles.front.ts`, `src/data/muscles.back.ts`) with ~90 per-side regions,
  already split into upper/lower chest, front/side/rear delts, triceps long/lateral, glute
  med/max, gastrocnemius/soleus, and upper/mid/lower traps. That is almost exactly our zone
  list. It has one quads path and one biceps path, and one figure (no female variant).
- The other well-known option, react-native-body-highlighter (MIT), is too coarse (one
  chest, one deltoid, one triceps, one calf path).
- **Why not SVG assets in the asset catalog:** an imageset renders as one flat picture. You
  can't color 25 zones independently or tell which one was tapped without ~50 stacked
  images.
- **Why not a WKWebView:** heavy, non-native gestures, and it doesn't follow `ThemeManager`.
- **License duties (Apache-2.0):** keep the upstream `LICENSE` and `NOTICE` text, say in the
  vendored folder that we modified the paths, and show an attribution row in Settings
  (new "Acknowledgements" screen; none exists today). The T3 agent must read the actual
  LICENSE and NOTICE files before vendoring, and stop and tell Bryce if they are not
  Apache-2.0.

### 5.2 Pipeline

The art is a **swappable input** (see 5.6). The script only knows the "art pack" format;
body-muscles is just the first pack, converted into that format once.

1. Vendor the two upstream data files untouched into
   `assets/body_map/upstream/body-muscles/` with `LICENSE` and `NOTICE`. (Outside
   `GymApp/`, so it is not compiled.)
2. Convert them once into an art pack at `assets/body_map/packs/body-muscles/`
   (`front.svg`, `back.svg`, `pack.json`), following the contract in 5.6. The conversion
   splits the shared coordinate space (front x < 35, back x > 35) into two files and renames
   upstream ids to our slugs where they differ. Commit the small adapter that does this as
   `scripts/import_body_muscles.swift` so it can be re-run if upstream changes.
3. In that pack, add one new hand-drawn path, `quads-rf-left/right`: a strip over the
   center of each `quads` path. `quads` itself becomes the vasti. Mark it in `pack.json`
   as our modification.
4. Write `scripts/make_body_map.swift` (same style as `scripts/make_theme_icons.swift`),
   run as `swift scripts/make_body_map.swift <pack-name>`. It validates the pack (5.6.3),
   parses each `d` string (M, L, H, V, C, S, Q, T, A, Z, absolute and relative), converts
   arcs and shorthand curves to cubics, normalizes each view to 0...1 using the pack's
   shared `viewBox`, and writes `GymApp/Views/BodyMap/BodyMapPaths.generated.swift`.
4. Generated file format: plain data, not giant expressions, so it doesn't slow the Swift
   type checker. Example:
   `static let front: [BodyPart] = [BodyPart(slug: "chest-upper", side: .left, ops: [.m(0.41, 0.22), .c(...), ...])]`
   with an explicit `[BodyPart]` type annotation. A header comment says "Generated by
   scripts/make_body_map.swift, do not edit".
   The generated file also carries `BodyMapArt.packName` and
   `BodyMapArt.attribution: String?` (from `pack.json`), which the Acknowledgements screen
   reads, so swapping packs updates the credits with no other edit.
5. No runtime SVG parsing.

### 5.3 Rendering (`BodyMapView`)

```swift
struct BodyMapView: View {
    let values: [MuscleZone: Double]     // weekly frequency per zone
    @Binding var face: BodyFace          // .front / .back
    @Binding var selected: MuscleZone?
}
```

- `ZStack` of one `Shape` per body part, aspect-fit with `GeometryReader`. Draw order:
  neutral parts, then zones, then `quads-rf` last so it sits on top of the vasti.
- Fill = band color from section 3.4, from a 4-step ramp in the theme (add it to the theme
  palettes so it works in light and dark mode and in every shop theme). Thin outline stroke
  on every part. The selected zone gets a heavier stroke in the accent color.
- Front/back: a segmented control above the map, and a horizontal swipe on the map flips it.
- **Tap:** each zone shape gets `.contentShape(shape)` and `.onTapGesture`, which sets
  `selected` and opens the zone detail sheet. Both sides of a pair select the same zone.

### 5.4 Answer: zoom

**Yes, zoomable, with SwiftUI gestures.** It's needed: serratus, forearms and the
rectus femoris strip are too small to tap reliably at phone size.

- Pinch with `MagnificationGesture` (iOS 16.1 target, so not iOS 17's `MagnifyGesture`),
  clamped to 1x...3x. Drag to pan only while zoomed, clamped so the figure can't leave the
  frame. Double-tap toggles 1x / 2.5x centered on the tap point. Flipping front/back resets.
- Paths stay vector, so the map is sharp at any zoom.
- The zone list under the map (section 7.3) is the non-zoom way in, and the VoiceOver path.

### 5.5 Accessibility

- Each zone is one accessibility element: "Side delts, 1.5 times per week, below target".
- Never rely on color alone: the list under the map always shows the number and band name.

### 5.6 Swappable art, and building our own

The feature ships with the body-muscles art, but Agil may replace it with its own figure
later. Everything downstream of the art pack (generated file, `BodyMapView`, zones,
scoring) is art-agnostic, so **replacing the art = drop in a new pack, run the script,
commit the regenerated file.** No Swift edits.

#### 5.6.1 Art pack layout

```
assets/body_map/packs/<pack-name>/
  front.svg      the front view
  back.svg       the back view
  pack.json      { "name", "author", "license", "attribution" (string or null),
                   "modifications" (string or null) }
  preview.svg    written by the script for review, not hand-edited
```

The generator picks the pack by name; `pack.json` with `"attribution": null` (our own art)
means the Acknowledgements row is omitted.

#### 5.6.2 The art contract (what any pack must satisfy)

This is also the brief to hand an illustrator.

- **Two files, one canvas.** `front.svg` and `back.svg` use the same `viewBox`
  (recommended `0 0 200 440`). The figure stands upright, faces the viewer in `front.svg`,
  and has the head top and feet bottom at the same y in both files, so flipping front/back
  doesn't make the figure jump.
- **One `<path>` per region per side**, with `id` = the slug plus `-left` or `-right`
  (the figure's own left and right). Left and right should mirror each other.
- **Required ids.** Each slug below, in both `-left` and `-right`:
  - Front: `chest-upper`, `chest-lower`, `shoulder-front`, `shoulder-side`, `biceps`, `brachialis`,
    `forearm`, `abs-upper`, `abs-lower`, `obliques`, `serratus-anterior`, `quads`,
    `quads-rf`, `adductors`.
  - Back: `traps-upper`, `traps-mid`, `traps-lower`, `lats-upper`, `lats-mid`, `lats-lower`,
    `deltoid-rear`, `triceps-long`, `triceps-lateral`, `forearm-flexors`,
    `forearm-extensors`, `lower-back-erectors`, `lower-back-ql`, `gluteus-medius`,
    `gluteus-maximus`, `hamstrings-medial`, `hamstrings-lateral`,
    `calves-gastroc-medial`, `calves-gastroc-lateral`, `calves-soleus`.
  - This list must always match the slug column in section 2. Adding a zone means adding
    its slug here and to every pack.
- **Neutral parts** (head, neck, hands, knees, feet, anything not trained): ids starting
  `neutral-`, e.g. `neutral-head`. Not tappable, drawn first. An optional `outline` path
  (the whole silhouette) is drawn behind everything.
- **Draw order** is file order; `quads-rf` must come after `quads` (it sits on top).
- **Shapes only.** Closed paths, fills only (no strokes; outline strokes before export), no
  `transform` attributes, no groups with transforms, no masks, clip paths, gradients,
  images or text. In Figma: flatten each region and name the layer with its id. In
  Illustrator: "Outline Stroke", then export with "Layer Names" as ids. Colors in the file
  are ignored; the app colors everything.
- **Region spacing.** The Agil pack uses narrow gutters over a neutral silhouette.
  Regions do not overlap; `quads-rf` occupies a lane between the two vasti. Rounded
  junctions may leave wider gaps than the adjoining parallel spans.
- **Faint neutral detail.** A `neutral-...-detail` slug holds thin closed filled paths
  for the approved finger outlines. The renderer gives these a faint theme-aware
  fill and omits the ordinary outline stroke. They remain non-selectable.
- **Size budget.** Aim for under 60 nodes per path and under ~6,000 nodes total, so the
  generated Swift file stays small.

#### 5.6.3 Validation (`make_body_map.swift` refuses a bad pack)

- Every required id exists, on the right face, in both sides. Missing ids are listed by
  name and the script exits non-zero.
- Unknown ids (not required, not `neutral-`, not `outline`) are a warning, so a pack can
  carry future regions early.
- Every path is closed, uses only supported commands, has no transforms, and stays inside
  the `viewBox`.
- Both files share the same `viewBox`.
- Writes `preview.svg`: both faces side by side, each zone a different flat color with its
  slug as a label, so a human can check alignment and gaps by opening it in a browser or
  Quick Look. (Agents can render it to PNG with `qlmanage -t` to look at it; still no
  simulator.)

#### 5.6.4 Building our own pack

How hard it is, and what it buys us:

| Route | Rough effort | Notes |
|---|---|---|
| Stylized figure (rounded panels, fitness-icon look) | 1 to 3 days for someone comfortable in Figma, Illustrator or Inkscape | Easiest, and can match Agil's themes. Agents could draft this one in code and iterate on PNG renders. |
| Realistic anatomy (like body-muscles) | Several days for an illustrator, much longer for a non-artist | Needs real illustration skill; agent-drawn anatomy would look off. |
| Commission an illustrator | Their time plus 5.6.2 as the brief | We own the result outright. |
| Trace from a 3D anatomy model | Moderate | The free models mostly use share-alike licenses (CC BY-SA), which bring attribution and share-alike duties back. Avoid. |

What owning the art gets us: regions the borrowed art lacks (a properly drawn rectus
femoris, a separate brachialis, later a second figure), a look that matches Agil, and no
attribution or upstream dependency.

Swapping in our own pack, step by step:

1. Create `assets/body_map/packs/agil/` with the two SVGs and `pack.json`
   (`"attribution": null`).
2. `swift scripts/make_body_map.swift agil` until it validates clean.
3. Review `preview.svg`.
4. Compile-check and commit the pack plus the regenerated Swift file.
5. If no other pack is in use, the body-muscles pack, its upstream folder and the
   Acknowledgements row can be removed (the row disappears on its own once
   `BodyMapArt.attribution` is nil).

Not blocking: the feature ships on body-muscles, and our own pack can land any time after.

---

## 6. Answer: can region stimulus be backed by studies, and how is it cited?

**Partly.** Some exercise-to-region claims have real growth studies behind them; many only
have EMG (muscle activity during the lift, which predicts growth loosely); the rest are
anatomy. So every lift's mapping carries an evidence level (4.1), and the Why sheet shows
it as a label. Agil never presents an anatomy-based mapping as if a study proved it.

### 6.1 Sources found so far (verified to exist, 2026-12-16)

| ID | Citation | DOI | Supports | Level |
|---|---|---|---|---|
| `schoenfeld-2016-frequency` | Schoenfeld, Ogborn & Krieger, *Sports Med* 2016;46(11):1689-1697 | 10.1007/s40279-016-0543-8 | Higher frequency gave a larger hypertrophy effect than lower (0.49 vs 0.30, 10 studies); authors conclude at least 2x/week | measuredGrowth (meta-analysis) |
| `schoenfeld-2019-frequency` | Schoenfeld, Grgic & Krieger, *J Sports Sci* 2019;37(11):1286-1295 | 10.1080/02640414.2018.1555906 | With volume equated, no significant frequency difference (25 studies). The honesty note | measuredGrowth (meta-analysis) |
| `pelland-2026-fractional-sets` | Pelland, Remmert, Robinson, Hinson & Zourdos, *Sports Med* 2026;56(2):481-505. Was a SportRxiv preprint, now published | 10.1007/s40279-025-02344-w | Counting indirect sets as 0.5 ("fractional") fit best of three methods (67 studies) | measuredGrowth (meta-regression) |
| `maeo-2023-triceps` | Maeo et al., *Eur J Sport Sci* 2023;23(7):1240-1250 | 10.1080/17461391.2022.2100279 | Overhead extensions grew the long head 1.5x as much as arm-at-the-side (+28.5% vs +19.6%); lateral and medial heads +14.6% vs +10.5% | measuredGrowth |
| `maeo-2021-hamstrings` | Maeo et al., *Med Sci Sports Exerc* 2021;53(4):825-837 | 10.1249/MSS.0000000000002523 | Seated leg curls grew the hamstrings more than prone curls (+14% vs +9%) | measuredGrowth |
| `kinoshita-2023-calves` | Kinoshita et al., *Front Physiol* 2023;14:1272106 | 10.3389/fphys.2023.1272106 | Standing raises grew the gastrocnemius (+9.2% to +12.4%); seated barely did (+0.6% to +1.7%). Soleus similar (+2.1% vs +2.9%) | measuredGrowth |
| `kubo-2019-squat-depth` | Kubo, Ikebukuro & Yata, *Eur J Appl Physiol* 2019;119(9):1933-1942 | 10.1007/s00421-019-04181-y | Full and half squats grew the knee extensors about 5%; rectus femoris and hamstrings did not grow; adductors and glute max did | measuredGrowth |
| `kinoshita-2026-ke-vs-lp` | Kinoshita et al., *Med Sci Sports Exerc* 2026;58(7):1566-1580 | 10.1249/MSS.0000000000003957 | Rectus femoris grew far more from leg extensions than leg presses (+13.2% vs +1.1%); leg press also grew glute max (+15.4%) and adductor magnus (+6.2%) | measuredGrowth |
| `chaves-2020-incline` | Chaves et al., *Int J Exerc Sci* 2020;13(6):859-872 | 10.70252/FDNB1158 | Incline group grew most at the second intercostal space (the upper chest site); the other two sites did not differ. Untrained men, once a week, 8 weeks | measuredGrowth |
| `cabral-2022-pec-emg` | Cabral, de Souza, de Oliveira & Vieira, *Scand J Med Sci Sports* 2022;32(2):381-390 | 10.1111/sms.14082 | Flat bench: EMG highest over the sternocostal head. 45 degree incline: shifts to the clavicular head (8 volunteers) | muscleActivity |
| `larsen-2025-lateral-raise` | Larsen et al., *Front Physiol* 2025;16:1611468 | 10.3389/fphys.2025.1611468 | Dumbbell and cable lateral raises grew the lateral deltoid by similar amounts (3.3% to 4.6%). Compares the two raises only; it does not test other lifts | measuredGrowth |
| `andersen-2014-pulldown-grip` | Andersen, Fimland, Wiik, Skoglund & Saeterbakken, *J Strength Cond Res* 2014;28(4):1135-1142 | 10.1097/JSC.0000000000000232 | Grip width barely changes lat, trapezius or infraspinatus EMG | muscleActivity |
| `buonsenso-2025-pulldown` | Buonsenso et al., *J Funct Morphol Kinesiol* 2025;10(3):345 | 10.3390/jfmk10030345 | Seven pulldown variations: no back-muscle EMG difference, except more posterior deltoid with wide grip plus 30 degree lean | muscleActivity |
| `contreras-2015-hip-thrust` | Contreras et al., *J Appl Biomech* 2015;31(6):452-458 | 10.1123/jab.2014-0301 | Hip thrust gave higher glute max and biceps femoris EMG than the back squat (13 trained women) | muscleActivity |

`docs/agil_exercises_new.md` already has researched notes on pulldown grips and the
adductor/abductor machines; reuse them.

### 6.2 Rules for any agent adding a citation

1. **Never cite from memory.** Every DOI must resolve on doi.org (or the paper must be found
   on PubMed) and the `finding` sentence must match the abstract or results.
2. If a claim can't be backed, set the lift's level to `anatomy` with no citation. That is a
   fine outcome; a fake citation is not.
3. Findings are one plain sentence with the real numbers where they matter. No "50% more
   gains" hype (media overstated Maeo 2021 exactly that way).
4. Mark preprints `isPreprint: true`; the sheet shows "Preprint, not yet peer reviewed".
5. Record what was checked and when in a "Sources log" section at the bottom of this file.

### 6.3 How it appears in the app

The **Why sheet** opens from a zone's detail sheet, a lift's row in the split analysis, and
the exercise editor's "Muscles worked" section:

- Title: the lift or zone.
- The mapping in words: "Mainly: side delts. Also: upper traps (a little)."
- Evidence label: Measured growth / Muscle activity (EMG) / Based on anatomy / Your mapping.
- Each citation: finding sentence, then "Maeo et al. 2023 · Eur J Sport Sci", tappable to
  open `https://doi.org/<doi>` in Safari (`Link`). No network needed to show the sheet.
- For frequency: the honesty note from 3.6.

---

## 7. Answer: how new user workouts are saved and logged

### 7.1 Custom exercises

- `NewExerciseView` gets a **"Muscles worked"** section under Primary mover:
  - Pre-filled from the resolution order (4.2 steps 3-4) as soon as region, group and mover
    are picked, so most users never touch it.
  - Each zone row has a role picker: Main / Also works / Off. (Users get primary and
    secondary only; tertiary is a curation tool for the seed catalog.)
  - A small front/back `BodyMapView` preview above the rows, colored by role.
  - Saving writes `Exercise.customTargets`. Leaving the derived defaults untouched still
    writes them, so the lift's mapping won't change if the derivation table changes later.
- Seed lifts: the section shows the catalog mapping read-only with its evidence label and a
  "Why?" link, plus **Customize** (copies the catalog targets into `customTargets` and
  unlocks editing) and **Reset to Agil's mapping** (sets `customTargets = nil`).
- Brand variants made through `AddBrandVariantView` copy the parent's `customTargets`.

### 7.2 Logging

- **Logging itself does not change.** Sets are logged and completed exactly as today.
- Zone credit is computed **at read time** from the current mapping, not frozen at log time.
  This is display only, not achievement credit, so `ActivityEvent` is untouched. Side
  effect: editing a lift's muscles repaints its past weeks too. The editor says so in one
  line under the section.
- Workouts started blank (no preset) count toward actual frequency like any other workout.

### 7.3 Splits

```swift
struct TrainingSplit: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var days: [SplitDay]              // 1...14 days; the cycle
    var createdAt: Date
    var premadeID: String?            // provenance, like WorkoutPreset.premadeID
}
struct SplitDay: Identifiable, Codable, Hashable {
    let id: UUID
    var presetId: UUID?               // nil = rest day
}
```

- `AppStore` gets `splits: [TrainingSplit]` and `activeSplitID: UUID?`, saved through `PersistenceService` to
  `splits.json` like every other store file. New `UserProfile` field needs the
  decodeIfPresent treatment.
- "Changing splits" = making another split active. Old splits are kept (and listed) so they
  can be switched back to.
- A split day points to a preset. Deleting a preset that a split uses: the day shows
  "Missing workout", counts as rest in the analysis, and the split list shows a warning dot.
- The builder does not ask for goals, experience or days per week. That was built in T4 and T5
  and removed 2026-12-23 (Bryce); mentions in the as-built notes below are history.

### 7.4 Premade splits

`PremadeSplit { id (slug), name, subtitle, days: [String?] }` where each day is a
`PremadeWorkout.id` slug or nil for rest. Installing a split installs any premade workout
it needs that isn't in the library yet (reuse `AppStore.installPremade`), then creates the
`TrainingSplit`.

**Content is blocked on Bryce.** `PremadeWorkouts.all` is still two placeholders and
`new_workouts/presets.md` is Bryce's authoring file. Agents build the type and the install
path with one placeholder split (Push Day / Full Body A / Rest) and do not author workout
content.

---

## 8. Screens

### 8.1 Split builder (new, `Views/Split/`)

Entry points: the onboarding offer (8.3), a **"My Split"** card at the top of the Build tab,
and "Change split" inside it.

1. **Start from:** premade splits or "Start blank".
2. **Cycle editor:** a list of days ("Day 1 · Push Day", "Day 4 · Rest"). Add day, delete,
   drag to reorder, tap a day to pick a preset, mark rest, or create a new preset (opens
   `PresetEditorView`, then returns). Cycle length shown as "4-day cycle".
3. **Analysis** (live, also visible as a collapsible panel on the cycle editor):
   - `BodyMapView` with planned frequencies.
   - Zone list sorted worst first: "Side delts · 0.5x / week" with band color. Tap a zone:
     detail sheet with which days and lifts hit it and how much (for example
     "Push Day: Overhead Press, 3 sets × 0.5"), plus the Why link.
   - Lifts that aren't mapped show "Not mapped" with a link to the exercise editor.
   - Flags only (D5). No suggestions, no fix buttons.
4. **Save**: names the split and makes it active.

### 8.2 Progress (existing dashboard)

- New card case **`.muscleMap`** in the customizable Progress cards
  (`ProgressCustomizationView` / `ProgressDashboardView`), on by default.
- Shows `BodyMapView` with **actual** frequency. Toggle: "Last 7 days" / "4-week average".
- If a split is active, the zone list shows both: "Side delts · planned 2.0x · actual 1.3x".
- **Zone detail sheet** (shared with the planner): actual frequency, which days hit it, and
  **strength trend**: for each lift where this zone is primary and that was logged in both
  windows, best e1RM in the last 28 days vs the 28 before (`BestSetScoring.e1RM`), shown as
  "+4%" / "-2%" per lift. No trend line if there's not enough data; say "Not enough sessions
  yet".

### 8.3 Onboarding

- `OnboardingView` keeps its 4 steps. When it finishes, before the spotlight tour starts,
  present a **"Set up your plan"** sheet with two rows: "Build my training split" (opens the
  split builder) and "Set my calorie goal" (opens `PlanSetupFlow`, which keeps its own
  consent screen). Plus "Maybe later".
- The tour starts after the sheet closes (`RootTabView` currently starts the tour on
  `hasOnboarded`; gate it behind the sheet).
- Store `profile.hasSeenPlanOffer` so it only shows once. Existing users see it never; the
  Build tab card is their entry point.

---

## 9. Agent tasks

Rules for every task:

- Follow `CLAUDE.md`: compile-check only (`xcodegen generate` then the `xcodebuild` command
  with `-derivedDataPath ~/Library/Caches/agil-build CODE_SIGNING_ALLOWED=NO`). **Never run
  the simulator.**
- Comments: 4 lines or less, signed `CLAUDE` with the date, saying what the code does,
  why, and any side effects.
- No em dashes anywhere (code comments, app copy, commits).
- New Codable fields go in both `CodingKeys` and `init(from:)` with `decodeIfPresent`.
- Done = builds clean, plus the task's acceptance list.

### Dependency order

```
T1 Zones + scoring engine ──┬─> T4 Split model ──> T5 Split builder ──> T8 Onboarding offer
                            ├─> T6 Exercise editor + Why sheet
T2 Science catalog ─────────┤
T3 Body map art + view ─────┴─> T7 Progress card + zone sheet
T9 Acknowledgements + Help (any time after T3)
T10 Our own body art (any time after T3, optional)
```

T1, T2 and T3 can run in parallel (T2 and T3 code against the types in sections 2 and 4.1).

### T1. Muscle zones and scoring engine

- **Files:** `Models/MuscleZone.swift` (enum, titles, parent, `TargetRole`, `ZoneTarget`),
  `Models/MuscleZoneScoring.swift` (constants, `dayCredit`, planned and actual weekly
  frequency, bands), `Exercise.swift` (`customTargets`, `resolvedTargets`, the
  primaryMover and category derivation tables).
- Pure functions taking plain inputs (exercises, workouts, presets, dates), no `AppStore`
  dependency, so they're easy to reason about and reuse.
- **Accept:** every case in section 3 behaves as written (2.0 cap, 0.5 for one lateral
  raise set, same-day merge, unilateral pair = 1, cardio skipped, uncompleted sets skipped,
  `targetSets == nil` = 3). Every `commonPrimaryMovers` entry maps to a zone.

### T2. Science catalog (research-heavy)

- **Files:** `Models/ExerciseTargeting.swift` (the catalog, keyed by lowercased seed
  name), `Models/ScienceCitations.swift`.
- Verify and finish every row in 4.3 and every citation in 6.1 under the rules in 6.2.
  Fill the **find / confirm** cells. Add a "Sources log" section to this file.
- **Accept:** all 55 seed strength lifts have an entry; every citation's DOI was checked;
  every lift has an evidence level; a startup `assert` (debug only) that every seed name
  has a catalog entry so a future seed rename is caught.

### T3. Body map art pipeline and `BodyMapView`

- **Files:** `assets/body_map/upstream/body-muscles/` (untouched source, LICENSE, NOTICE),
  `assets/body_map/packs/body-muscles/` (the converted pack), `scripts/import_body_muscles.swift`,
  `scripts/make_body_map.swift`, `Views/BodyMap/BodyMapPaths.generated.swift`,
  `Views/BodyMap/BodyMapView.swift`, zone-to-slug table, theme band ramp.
- Section 5 in full: license check first, the art-pack format and validation (5.6), the
  rectus femoris path, generated data file, tap, front/back, pinch/pan/double-tap zoom,
  accessibility.
- **Accept:** builds clean; the generated file doesn't noticeably slow the build; every
  `MuscleZone` has at least one path on at least one face; the body-muscles pack passes
  validation and its `preview.svg` was rendered and looked at; a pack with a required id
  deleted makes the script fail with that id named; nothing outside the generated file
  names a specific pack; a `#Preview` with sample values (previews are fine, the
  simulator is not).

**As built (T3, 2026-12-17):**
- The pack is `body-muscles` at upstream commit `15c8085`. The importer rewrites every path with
  absolute commands, so nothing in the pack uses a relative command or a `transform`. Canvas is
  the recommended `0 0 200 440`.
- **Relabeled art.** Upstream's front torso names contradict its shapes (checked on the preview):
  the top central block under each pec was tagged `serratus-anterior`, the next two central blocks
  `obliques`, and the lateral lower flank `abs-upper`. The importer moves those subpaths to what
  they are (`frontSubpathRelabels` in `import_body_muscles.swift`): the four central blocks are
  `abs-upper` (three) and `abs-lower` (one); the flank joins `obliques`; only the slanted side
  pieces stay `serratus-anterior`. Without this the abs zone would light up the wrong muscles.
- **Art limits to know about.** In this art the front delt (`shoulder-front`) and rear delt
  (`deltoid-rear`) are thin slivers, and the erectors are two small lumbar blocks beside a neutral
  spine strip. They are hard to hit at 1x, so taps within 8 pt of a zone still count for it, and
  the zone list in T7 must be a full alternative to tapping. T10 (own art) is the real fix.
- **Taps are resolved in one place.** `BodyMapView` maps a tap back through the zoom and pan and
  tests the combined path of each zone, topmost first, instead of one `onTapGesture` per shape.
  One gesture can then tell tap from double-tap (a single tap waits about 0.3 s for a possible
  second tap) and from a pan, and the rectus femoris strip reliably wins over the vasti. A tap on
  empty space or a neutral part clears `selected`.
- One path per zone per face (both sides and all slugs combined) is what gets drawn, not one per
  part, so the front is 12 zone shapes and the back 14, plus the neutral parts. Zone fills are opaque blends of
  the active theme's accent over its surface (`AppTheme.bodyMapFill(for:)`), so the strip does
  not show the vasti through it. The selected zone gets a surface-colored halo under its accent
  outline so it still reads on an on-target (accent) fill.
- **Not in git today.** `.gitignore` lists `assets`, `scripts` and `project.yml` as not public, so the
  pack, the vendored upstream files (LICENSE, NOTICE) and both scripts stay on this machine
  unless Bryce un-ignores them. The generated file in `GymApp/` is tracked and already carries
  the attribution text for the Acknowledgements screen.
- Not run: gestures and the `#Preview` were compile-checked only (no simulator, per CLAUDE.md).
  Pinch zooms about the middle of the frame (`MagnificationGesture` gives no focal point);
  double-tap zooms about the tapped point.

### T4. Split data model and persistence

- **Files:** `Models/TrainingSplit.swift` (split, day, goals, premade split type and the
  one placeholder), `AppStore` (state, `splits.json`, active split, install premade split,
  missing-preset handling), `UserProfile` (`trainingGoals`, `hasSeenPlanOffer`).
- **Accept:** old installs decode with no splits and nil goals; deleting a preset doesn't
  crash anything that reads a split.

**As built (T4, 2026-12-17):**
- `Models/TrainingSplit.swift` holds `TrainingGoal`, `TrainingExperience`, `TrainingGoals`,
  `SplitDay`, `TrainingSplit`, `StoredSplits` (the file shape), `PremadeSplit` and the
  `PremadeSplits` catalog. Day count is 1...14 (`TrainingSplit.dayRange`); a longer saved cycle
  is cut on decode and on `addSplit` / `updateSplit` (via `normalized`, which also replaces a
  blank name with "My Split"). `TrainingGoals.daysPerWeek` clamps to 1...7 on every path in.
- **One file.** `splits.json` stores the list and the active pointer together (`StoredSplits`),
  so they can't be saved out of step. A pointer to a split that isn't in the list is dropped at
  load, and `activeSplit` is nil-safe if it ever goes stale.
- **Missing presets.** Deleting a preset does not edit any split. The day keeps its dead id and
  `SplitDay.isMissingWorkout(in:)` is true: `resolvedCycle` returns nil for it (rest in the
  analysis), `missingDayCount` / `hasMissingWorkout` drive the warning dot, and
  `AppStore.splits(using:)` lists the splits a delete will affect, for a confirmation line.
- **AppStore API for T5 and T7:** `splits`, `activeSplit`, `addSplit(_:activate:)`,
  `updateSplit(_:)`, `deleteSplit(id:)`, `setActiveSplit(id:)`, `splitBinding(for:)`,
  `plannedFrequency(of:)`, `draftSplit(from:)` (installs the needed premade workouts, saves no
  split, so the cycle editor can open it and Save calls `addSplit`) and `installPremadeSplit`
  (draft plus save). Installing reuses a preset already installed from the same slug, or an
  identical hand-built one, instead of duplicating it. `eraseAllData` clears splits and goals.
- **Profile.** `trainingGoals` (nil until set; a malformed record decodes as nil without
  losing the profile) and `hasSeenPlanOffer` (profiles saved before it existed decode as `true`,
  so existing users never see the onboarding sheet, matching 8.3).
- **Placeholder content** (blocked on Bryce): one premade split, "Sample 3-Day Cycle"
  (Push Day, Full Body A, rest). `PremadeSplits.ordered(for:)` lists the closest
  workouts-per-week to the user's days per week first; goal and experience don't affect the
  order yet because there is no real content to tell apart. `PremadeSplits.problems()` is
  asserted in debug at launch, like the targeting catalog.
- Checked with a throwaway macOS harness (77 checks, not in the repo): old-profile and
  malformed-goals decoding, clamping, relaunch round trip, stale pointer, delete-a-preset
  (one day, then all), reuse on reinstall, activation, normalization, binding edits, erase.
  No UI exists for any of this yet (T5).

### T5. Split builder UI

- **Files:** `Views/Split/` (goals, start-from, cycle editor, analysis, zone detail sheet
  shared with T7), Build tab "My Split" card.
- **Accept:** the screens in 8.1; the analysis updates live as days change; flag copy
  matches 3.4 word for word; no suggestion UI anywhere.

**As built (T5, 2026-12-17):**
- **Entry points.** A "My Split" section at the top of the Build tab (`MySplitSection`, above a
  new "Presets" section in `PresetsListView`). No splits: a pitch and "Set Up My Split". An
  active split: its summary row (opens the cycle editor), "Muscle Map" (the analysis on its own
  screen) and "Change Split" (`SplitListView`). Splits saved but none active: "Choose a Split".
  The onboarding entry point is T8; `SplitBuilderFlow` is ready for it.
- **Flow.** `SplitBuilderFlow` (own navigation stack in a sheet): Goals (skippable, only shown
  while `profile.trainingGoals` is nil) > Start From (`SplitStartView`: premade splits ordered by
  `PremadeSplits.ordered(for:)`, or "Start Blank" = a 7-day week of rest days; the goals row
  edits them in place) > cycle editor in `.new` mode, where the split is a draft and "Save and
  Use This Split" calls `addSplit(_:activate: true)` (disabled until a day has a workout).
  Closing early discards the draft. Premade workouts installed for it stay in the library.
- **Cycle editor** (`SplitEditorView`): name, days ("Day 1 · Push Day", "Rest day", "Missing
  workout" in orange), "4-day cycle" in the section header, Add Day (off at 14), swipe or edit-mode
  delete (the last day is kept), drag to reorder (Edit button). Tapping a day opens
  `SplitDayPickerSheet`: Rest, any preset (check mark on the current one), or "Create a New
  Workout", which opens `PresetEditorView` in a sheet and puts the preset on the day when it
  closes (a preset left blank is deleted, like in the Build tab). `.existing` mode edits a saved
  split live through `splitBinding`, with a "Make This My Active Split" row instead of Save.
- **`splitBinding` fix (T4 follow-up).** Its setter used to trim the name on every keystroke,
  which made a space after a word impossible to type. It now only clamps the cycle to 14 days;
  the name is stored as typed and `displayName` covers a blank one. `addSplit` and `updateSplit`
  still normalize.
- **Analysis** (`SplitAnalysisContent`): the subtitle (goals line, then workouts per week),
  `BodyMapView` on `plannedFrequency(of:)`, every zone worst first ("Side delts · 0.5x / week"
  with its band swatch and the 3.4 flag from `MuscleZoneScoring.flagText`, so the copy cannot
  drift), "Not mapped" lifts with a pencil that opens `NewExerciseView(editing:)`, and a "Why
  twice a week?" link. It is a collapsible "Muscle frequency" row in the cycle editor (open by
  default, summary "N of 25 muscles at 2x or more") and a full screen from the Build tab. It
  reads the split passed in, so editing days updates it immediately. The sheets it opens are
  applied by the host screen with `.splitAnalysisSheets`, not inside the List row.
- **Zone detail** (`ZoneDetailSheet`, shared with T7): frequency and band, the flag, one section
  per day ("Day 1 · Push Day, 1 of 1 hit") listing each lift ("Overhead Press · 3 sets × 0.5"),
  a footer on how days add up, a Why link per lift and one for frequency. It takes plain
  `ZoneDetailDay` rows plus an `extra` view builder, so T7 feeds it logged days and adds the
  strength trend. `SplitAnalysis.zoneBreakdown` builds the planned rows and its credits scale to
  exactly the engine's frequency (checked for all 25 zones).
- **Why sheet built early.** `Views/Science/WhySheet.swift` is T6's file, but the zone sheet
  needs a Why link, so the sheet exists now: `.frequency` (the 3.6 honesty note first, then how
  sets are counted, then the studies) and `.lift(Exercise)` (muscles in words, evidence level,
  catalog note, studies, each with a DOI link and a preprint label). T6 still owes the exercise
  editor wiring (7.1) and Customize/Reset. `Exercise.targetingEvidence` is the one place that
  picks a lift's evidence level.
- **Build tab.** Deleting a preset that a split uses now says which splits and that those days
  will show "Missing workout".
- **No suggestions.** Nothing in the split UI names a lift to add or edits a split from the
  analysis (D5). The only prompts are the goals picker and the save requirement.
- Not run on a device (no simulator, per CLAUDE.md). Checked with a macOS harness (43 checks, not
  in the repo; breakdown vs engine for all zones, zero-set, cardio, unmapped and deleted-preset
  cases, ordering and ties, text helpers, evidence level, the name-typing fix and persistence) and
  a clean `xcodebuild`. Worth looking at by eye: the body map inside the editor's collapsible row
  (pan gesture while zoomed vs list scroll), the day picker detents, and the preset editor sheet
  opened from a day.

### T6. Exercise editor "Muscles worked" and the Why sheet

- **Files:** `Views/Exercises/NewExerciseView.swift`, `AddBrandVariantView.swift`,
  `Views/Science/WhySheet.swift`.
- **Accept:** section 7.1 and 6.3; Customize and Reset work on seed lifts; brand
  variants copy the parent's mapping.

**As built (T6, 2026-12-17):**
- **WhySheet** was built in T5 (the zone sheet needed it). T6 only wires it: "Why this mapping?"
  in the editor opens it for a probe lift that carries what the rows currently show, so it
  explains the unsaved form, not the stored lift.
- **`MusclesWorkedSection`** (`Views/Exercises/`) sits under Primary mover and is hidden until a
  region is picked and for Cardio. It shows a front/back `BodyMapView` painted by role (Main as
  on target, Also works as close, A little as low, with its own three-chip legend because the
  frequency legend would be wrong here), tap a zone for a one-line caption, a "Based on" row (the
  evidence label), "Why this mapping?", one row per muscle (menu picker: Main / Also works / Off),
  and an "Add Muscle" menu of the unused zones grouped by body region (a new row starts as
  Also works). Users cannot pick tertiary; "A little" only appears on a row that already has it.
  The footer says past workouts are re-read through the new mapping (7.2), when editing a saved lift.
- **Rules live in `Models/MuscleMapping.swift`** so they are testable: `MuscleMapping` (change a
  row, normalize, map values, addable zones, `targetsToSave`) and `MuscleMappingEditor`, the
  editor's state as a value type (draft, touched, customizing, and the catalog/derived/renamed
  logic). `NewExerciseView` only holds one `@State` of it plus the Why sheet.
- **What shows and what Save writes.**
  - *New or custom lift:* rows are derived from the resolved muscle group and primary mover and
    follow them until the first change. Save writes them out as `customTargets` (7.1, so a later
    change to the derivation table cannot move the lift). If nothing could be derived and nothing
    was touched it writes nil, so the analysis still flags the lift as "Not mapped". Emptying the
    list on purpose writes `[]`.
  - *Seed lift* (a catalog entry for its name, so brand variants too): Agil's rows read-only with
    the catalog's evidence label and note. Customize copies them into the draft (tertiary rows
    included, nothing is lost) and unlocks them; Reset to Agil's Mapping drops the draft. Both
    only take effect on Save, which writes the draft or nil. Typing a catalog name in the New
    Exercise form locks to that mapping the same way.
  - *Renaming a seed lift* to a name the catalog does not know would have silently swapped its
    mapping for a derived one, so the rows keep the catalog mapping and Save writes it out.
  - *Cardio:* no section, `customTargets` is nil.
- **Brand variants.** `AppStore.addBrandVariant` copies `customTargets` (a nil stays nil, so a
  variant of a seed lift still follows the catalog by name). The Add Brand sheet lists
  "Muscles worked: Same as the original". `addExercise` takes a `customTargets` argument.
- **Side effect to know.** Because Save writes the derived rows (7.1), opening and saving an old
  custom lift for any reason freezes its current mapping and its evidence label becomes "Your
  mapping" rather than "Based on anatomy".
- Checked with a macOS harness (73 checks, not in the repo): the row, normalize, map-value and
  addable-zone helpers, the save table, every editor flow (new lift following the mover, typed
  catalog name, Customize and Reset, rename away and back, customized seed lift, cardio, legacy
  lift), variant copying, and relaunch round trips; plus a clean `xcodebuild`. Not run on a device.
  Worth looking at by eye: the body map inside a Form row, the menu pickers, and the Add Muscle menu.

### T7. Progress card and zone detail

- **Files:** `ProgressDashboardView.swift`, `ProgressCustomizationView.swift` (new card
  case), the shared zone detail sheet (strength trend part).
- **Accept:** section 8.2; the card hides when there are no completed strength sets in the
  range; planned vs actual shows only with an active split.

**As built (T7, 2026-12-17):**
- **Card** (`Views/Progress/MuscleMapCard.swift`): a "Muscle map" section with a Last 7 days /
  4-week average toggle (stored in `@AppStorage("progressMuscleMapWindow")`), `BodyMapView` on
  `MuscleZoneScoring.actualFrequency`, a one-line summary ("N of 25 muscles at 2x or more"), and
  the zones worst first. The list shows the 6 lowest with "Show All 25 Muscles" to expand, so the
  dashboard card stays short. Row text: "Side delts · 1.3x / week", and with an active split
  "Side delts · planned 2.0x · actual 1.3x" (planned from `plannedFrequency(of: activeSplit)`),
  then the same 3.4 flag line as the planner. Planned shows only with an active split.
- **Which range.** The card has its own 7 and 28 day windows and ignores the page's time-range
  chip (the smallest chip is 30 days, so it always covers 28). It hides itself when
  `MuscleProgress.hasStrengthSets` is false: no completed non-cardio set in the last 28 days. A
  quiet last 7 days with an active last 4 weeks still shows (all gray) so the toggle stays reachable.
  A footer on the card says this.
- **Zero copy.** A zone at 0 reads "Not trained in the last 7 days" / "in the last 4 weeks"
  rather than the planner's "Not trained in this split". `MuscleZoneScoring.flagText` got a
  `notTrainedText` parameter (default unchanged), and `ZoneDetailSheet` passes it through.
  `FrequencyWindow` is now String-backed (`title`, `phrase`) so the toggle can persist.
- **Zone detail from Progress** is the planner's `ZoneDetailSheet` fed with logged days
  (`MuscleProgress.actualBreakdown`, newest first, same-day workouts merged, a left + right pair
  as one set; its credits add up to the engine's frequency for all 25 zones in both windows), a
  "Planned in <split>" line when a split is active, and a **Strength trend** section
  (`MuscleProgress.strengthTrends`): each lift where the zone is PRIMARY and that was logged in
  both windows, best estimated 1RM in the last 28 days against the 28 before, as "+4%" / "-2%" /
  "0%". It uses `BestSetScoring.score`, which is `e1RM` except that a bodyweight lift is scored on
  added load against a nominal bodyweight (plain e1RM would read 0 for a pull-up with no added
  weight). A lift needs a loaded, completed set in both windows (recent = today back to 27 days
  ago, previous = 28 to 55 days ago). With none, the section says "Not enough sessions yet".
- **Lifts that cannot count.** Strength lifts logged in the window that have no muscle mapping are
  listed under "Not counted" with a pencil into the exercise editor, like the planner's "Not mapped".
- **Registration.** New `ProgressWidgetKind.muscleMap` ("Muscle map"), placed after Muscle groups in
  `ProgressCustomizationMode.lifting.availableWidgets`, so it is in the default layout, with a
  gallery miniature. The sheets hang off the dashboard's List via `.muscleMapSheets`, not off the
  card (same reason as T5). `NutritionProgressDashboardView`'s exhaustive switch lists the new case.
- **Existing layouts.** The layout is a stored id list, so a device that already customized
  Progress will not see the card until it is added in Edit Progress. Only an untouched default
  gets it automatically. No migration (alpha).
- Not run on a device. Checked with a macOS harness (58 checks, not in the repo: visibility at the
  window edges, uncompleted sets, cardio and unmapped lifts, breakdown vs `actualFrequency` for
  every zone and both windows on a messy week, trend windows at days 27/28/55/56, bodyweight,
  secondary and tertiary zones, text rounding, flag copy) and a clean `xcodebuild`. T5 and T6 harnesses
  were rerun and still pass. Worth looking at by eye: the card's body map in the dashboard list,
  the zone sheet's trend section, and the 6-row collapse.

### T8. Onboarding offer

- **Files:** `Views/Onboarding/` (the sheet), `RootTabView.swift` (sheet before tour).
- **Accept:** section 8.3; shows once; tour still runs after; skipping everything leaves the
  app exactly as it behaves today.

**As built (T8, 2026-12-17):**
- **Sheet** (`Views/Onboarding/PlanOfferView.swift`): "Set up your plan", in the onboarding look
  (aura background, `StepHeader`, `PrimaryCTAButton` / `SecondaryTextButton`). Two rows:
  "Build my training split" opens `SplitBuilderFlow` as a sheet (goals first when none are saved),
  and "Set my calorie goal" opens `PlanSetupFlow` as a full-screen cover (its consent screen is
  untouched). Both are presented from inside the offer, not from the root, because the root cannot
  present while the offer is up. A row turns into a checkmark once it is done (`activeSplit` or
  `bodyStore.plan` exists) and the bottom button changes from "Maybe later" to "Continue". Either
  one, or a swipe down, just closes it. The calorie row is greyed out with an explanation when the
  encrypted body store is not `.ready` (locked or unreadable), since `PlanSetupFlow` could not save.
- **Once.** The sheet sets `profile.hasSeenPlanOffer` the moment it appears, so a force-quit or a
  swipe can never bring it back. If the app is killed before it ever appeared, it is still due on
  the next launch. A profile saved before this existed decodes with the flag already true (T4), so
  an existing user never sees it. Erasing all data resets the profile, and the next fresh start
  gets it again.
- **Order** is one pure rule, `UserProfile.nextFirstRunStep` (`Models/FirstRun.swift`): nothing while
  onboarding is up, then the offer, then the tour, then nothing. `RootTabView.runFirstRunStep(after:)`
  asks it after onboarding finishes (0.8 s), at launch (1.0 s) and after the offer closes (0.5 s),
  and either shows the sheet or calls `startTour()`. This replaces the two old tour-start sites; for a
  user who has seen the offer it does exactly what they did (start the tour once, if unseen).
- **Skipping everything** changes nothing but the stored flag: no split, no goals, no plan, and the
  tour starts as before. `OnboardingView` is not modified.
- Not run on a device. Checked with a macOS harness (24 checks, not in the repo: the full truth table,
  profiles saved before the offer with and without the tour seen and without a hasOnboarded key,
  explicit false, encode round trip, and the real store across relaunches: killed before the offer,
  seen then killed, tour done, erase then fresh start; skipping creates no split or goals) and a clean
  `xcodebuild`. Worth looking at by eye: the offer's timing after the onboarding cover closes, the
  two nested presentations (builder sheet, plan cover) returning to the offer, and the tour starting
  cleanly after the offer closes.

### T9. Acknowledgements and Help

- Settings > Acknowledgements screen showing `BodyMapArt.attribution` (the body-muscles
  Apache-2.0 attribution and NOTICE text today). The row is hidden when the active pack
  has no attribution, so it goes away on its own if we switch to our own art.
- A Help guide article "How Agil scores your split" (plain-language version of section 3)
  in `HelpGuides.swift`.

**As built (T9, 2026-12-17):**
- **Acknowledgements** (`Views/Settings/AcknowledgementsView.swift`): a row in Settings > Help & About
  (after Health & safety) that pushes a screen with one section per credit: the notice text exactly as
  the pack gives it (`BodyMapArt.attribution`: copyright, the NOTICE line, the license name, and our
  "Modified by Agil" statement for Apache-2.0 4(b)), selectable, then a tappable link per URL found in
  it (the project page and the license) and a caption naming the art pack. The row is shown only
  while `Acknowledgements.current` is non-empty, so a pack with `"attribution": null` (our own art)
  removes it with no other edit.
- **Credits are data** (`Models/Acknowledgements.swift`): `AcknowledgementCredit` plus
  `Acknowledgements.bodyMapCredit(attribution:packName:)` (nil or blank attribution gives no credit)
  and link extraction (`NSDataDetector`, http and https only, no repeats, in order). Another credit
  later is one more entry in `Acknowledgements.current`.
- **Help guide** "How Agil scores your split" in the Lifting section: weights (full, half, quarter),
  the 2-weighted-set day hit, why 20 sets is still one hit, weekly = hits over the cycle scaled to 7
  days, planned (3 sets when a lift has none) vs actual (completed sets, 7 days or 4-week average,
  no cardio), the colors and the 1x and 2x edges, "never tells you what to add", and the 3.6 honesty
  note. It names the real screens (Build > My Split, Progress > Muscle map, the Why labels). Its
  numbers come from `MuscleZoneScoring`, so change both together (noted in the source).
- **License note for Bryce.** Apache-2.0 4(a) asks that recipients get a copy of the license. The
  screen links to it, which works online only. If you want it readable offline, the full LICENSE
  text (10 KB, in `assets/body_map/upstream/body-muscles/LICENSE`) would have to ship inside the
  app. That changes the pack pipeline (the generated file would carry it), so it is left for your
  call. The vendored LICENSE and NOTICE stay untouched on this machine.
- Checked with a macOS harness (28 checks, not in the repo: the real shipped attribution produces
  the credit with both links in order, verbatim text, the modification line present, nil and blank
  attribution produce nothing, link edge cases, the guide is listed once with unique ids, no em dash
  in the new copy, and the constants the copy quotes) and a clean `xcodebuild`. Not run on a device.

### T10. Our own body art (optional, not blocking)

- Only after Bryce picks a route in 5.6.4. Produce `assets/body_map/packs/agil/` to the
  contract in 5.6.2 and swap it in with the steps in 5.6.4.
- Agents may draft a **stylized** pack (shapes written as SVG, checked through
  `preview.svg` renders). A realistic anatomical figure comes from a human illustrator.
- **Accept:** validates clean; Bryce has approved the full-model preview; the regenerated
  file builds. Swift changes include the `brachialis` slug mapping and the small neutral
  detail rendering path needed for Bryce's approved faint finger outlines.
- **Decisions (Bryce, 2026-12-17):** a soft, rounded style unlike the borrowed art (regions
  separated by a small uniform gutter instead of sharing edges); every body part defined; the
  head is a plain oval; hands and feet are blank with very subtle fingers and toes; and the
  regions the borrowed art lacks are added: a new front slug `brachialis` and a properly drawn
  `quads-rf` lying between the two vasti instead of on top. The full spec, with every part
  defined, is `docs/body_art_brief.md` (local only: `docs/` is gitignored).
- **Contract change that comes with it:** `brachialis` joins the front list in 5.6.2 and the
  `biceps` row in section 2 (it paints the existing "Biceps / brachialis" zone, so no scoring
  change). That is two edits that must land together with the new pack: `MuscleZone.bodyMapSlugs`
  and `frontRequired` in `scripts/make_body_map.swift`. Done early, the script would reject the
  current body-muscles pack. These edits have now landed together with the Agil draft.
- **Draft (2026-12-17):** Bryce approved arm study 03 and requested the remaining pieces.
  The original Agil pack now has 28 front and 40 back muscle paths, plus the neutral anatomy
  and faint hand detail (45 front / 53 back paths total). Both views have exact mirrored
  sides and matching y=12...428 landmarks. The pack generator validates with zero warnings.
  Review boards are in `assets/body_map/packs/agil/review/`: `full-model`, `front-pieces`,
  `back-pieces`, and `neutral-pieces` (SVG and PNG). Full-model visual approval is pending;
  the earlier studies and borrowed source pack are retained. `xcodegen generate` and
  the prescribed `xcodebuild` command passed with `CODE_SIGNING_ALLOWED=NO`; no Simulator
  was booted and no app was launched.
- **Proportion revision:** following Bryce's full-figure feedback, arms are 22% narrower
  and the upper chest/back 6% wider, tapering to the original waist. Front/back remain
  aligned; head, height, legs and all 68 regions are retained. The before/after board is
  `assets/body_map/packs/agil/review/proportions-comparison.png`.
- **Swapped in (2026-12-17):** Bryce accepted the full model and asked for it to be patched in.
  The app now draws the `agil` pack: the generator reproduces the committed generated file byte
  for byte with zero warnings, all 25 zones have art and are tappable, `brachialis` paints the
  Biceps / brachialis zone, each face has two faint hand-detail paths, and `BodyMapArt.attribution`
  is nil, so the Settings > Acknowledgements row is gone. Checked with a macOS harness (31 checks)
  plus the T5 to T8 harnesses and a clean `xcodebuild`. Not run on a device. Known deviation from
  the brief, accepted with the approved contours: a few small muscles taper below the 9.4 unit
  minimum at their rounded ends, so tap them zoomed in to judge. The body-muscles pack and its
  upstream folder are still on disk; deleting them is Bryce's call.

### T11. The map on presets and the recap card (Bryce, 2026-12-22)

**As built (2026-12-22):**
- **Shared drawing** (`Views/BodyMap/BodyMapFigure.swift`): `BodyMapFigure` is the figure with no
  gestures. `BodyMapView` draws through it, and `BodyMapPair` (front and back side by side, fixed
  height, display only) is the small version to reuse for any further placement.
- **Presets** (`WorkoutMusclesSection`, math in `Models/WorkoutMuscles.swift`): in the preset editor
  above the lifts, updating live, and on the premade workout screen above its lift list. It shows one
  day's credit: full hit, half or more, under half. A full hit is worth exactly 1 in the planner.
  Lifts with no set count are counted as 3 sets and the footer says so; unmapped lifts are named.
- **Recap card**: "Muscles trained" shows the average week over the page's time range
  (`MuscleZoneScoring.averageWeek`). It uses whole weeks, starts no earlier than the first logged
  training, and never averages over fewer than 4 weeks. At 30 days it equals the Muscle map card's
  4-week average. It reads workouts, not the ledger, so the two cards agree.
- Checked with a macOS harness (31 checks, plus the T5 to T8 and T10 suites) and a clean
  `xcodebuild`. Not run on a device.

**Changes after Bryce's first run (2026-12-23):**
- **Wider torso.** The back was too narrow to read, so in `build_art.py` the chest and back are about
  25% wider and the waist about 30%, fading out at the hips, with the arms moved out to match. Front
  and back use the same mapping. No overlaps, nothing outside the silhouette, generator clean.
- **One-line muscle rows** (`Views/BodyMap/ZoneFrequencyRow.swift`), on the Progress card and in the
  split planner: name and "0.0x per week" on a bar filled with the band color. With a split active
  Progress shows "1.3x of 2.0x" (logged of planned). The flag sentence moved to the detail sheet.
- **Goals removed from split setup.** `SplitGoalsView`, `TrainingGoals`, `profile.trainingGoals` and
  the days-per-week ordering are gone. The builder opens on Start From.
- **Next split day on the Workouts tab** (`Views/Split/NextSplitDayRow.swift`), above History, while a
  split is active and no workout is running. A workout day has Start. A rest day says "Today is your
  rest day" (or "Tomorrow is a rest day") and has Skip. The "..." menu jumps to any day.
  - The position is saved on the split (`nextDayID`, `nextDayDate`; `TrainingSplit.nextDay(now:)`).
    A workout day waits until it is done or skipped. A rest day lasts one calendar day.
  - `Workout.splitDayID` links a workout to its day. `finishWorkout` moves the split on, only when
    sets were credited. The same preset started from the preset menu counts too, if it is the
    workout the split was waiting for. Deleting the next day in the editor moves to the one after.
- **No typed-in muscle groups or primary movers.** The exercise editor lists Agil's own only
  (`AppStore.categories(in:)` and `movers(in:region:)`, from the seed library). A lift that already
  has a typed one keeps it.
- **Exercise note row** wraps its placeholder and grows with the note, with no line limit.
- Checked with the macOS harness (41 new checks on the split position, 298 in all) and `xcodebuild`.

### T12. Zoom into an area, then a muscle

**As built (T12, 2026-12-27)**, replacing the tap-a-muscle pop-up, pinch and double-tap in 5, 8.1 and 8.2:
- **Two steps.** The whole body only opens areas: torso (front), torso (back), left and right arm, left
  and right leg. Inside one, the rest of the body fades and a tap picks a muscle. Arms include the
  delts and legs include the glutes. Front/Back turns the figure without leaving the area.
- **`Views/BodyMap/BodyRegion.swift`** holds the rules: `BodyRegion`, `BodyMapFocus` (face, area, muscle,
  what Back does), `BodyMapCamera` (the zoom) and hit testing. `BodyMapView` draws from a
  `BodyMapFocus` binding. The figure is laid out at the zoomed size, so lines stay sharp.
- **An area lists its muscles** worst first with their frequencies. The torso lists the side on screen; an
  arm or leg lists front and back together. Left and right match, because scoring is per muscle.
- **Details are inline** (`ZoneDetailContent`, was `ZoneDetailSheet`), in place of the list. Only the Why
  sheet and the exercise editor still open as sheets, from `.splitAnalysisSheets`.
- **List rows** open the muscle in its area, and `BodyMapScroller` scrolls the page back up to the map.
- **Nothing is added or removed during the zoom.** The first version drew the opened area as a second
  copy, which appeared at full size before the body had zoomed in (Bryce's recording, 2026-12-27).
  Now every part is drawn once and only opacity and position change (`BodyMapFigure`).
- **Always first on Progress** when it is turned on, whatever order the layout was saved in
  (`ProgressWidgetLayout.widgets(from:mode:)`).
- Used by the Progress card, the split planner and the exercise editor. The small maps are unchanged.
- Checked with the macOS harness (184 new checks: every muscle tapped in every area on the real art,
  framing, sides, Back) and `xcodebuild`. Not run on a device.

---

## 10. Still open for Bryce

1. **Premade split content.** Which splits ship (PPL, Upper/Lower, Full Body 3x?) and their
   workouts, authored in `new_workouts/presets.md`. Blocks T4's real content only.
2. **Any of the "defaults CLAUDE picked"** in section 1 you want changed.
3. ~~Our own body art~~ Done (T10): the app ships the `agil` pack. Left: whether to delete the
   body-muscles pack and its upstream folder.

---

## Sources log

*T2, 2026-12-17.* Method: each paper was looked up by DOI on Crossref (title, authors, journal,
issue) and on PubMed (abstract, through the NCBI E-utilities), and each `finding` sentence in
`ScienceCitations.swift` was written from that abstract and re-read against it. All 14 DOIs in
that file were then requested from doi.org and each returned a 302 redirect to the publisher.
`year` is the year of the journal issue, which can be one year after the online date (Maeo 2021
and Schoenfeld 2019 were online the year before).

| Citation ID | What was checked | Date |
|---|---|---|
| `schoenfeld-2016-frequency` | DOI, authors, issue; abstract: 10 studies, 0.49 vs 0.30, "at least twice a week" conclusion | 2026-12-17 |
| `schoenfeld-2019-frequency` | DOI, authors, issue; abstract: 25 studies, no difference when volume equated | 2026-12-17 |
| `pelland-2026-fractional-sets` | Found the published version (PMID 41343037); abstract: 67 studies, indirect sets quantified as total, fractional (0.5) or direct-only, "fractional" had the strongest evidence | 2026-12-17 |
| `maeo-2023-triceps` | DOI, authors, issue; abstract: 21 adults, 12 weeks, MRI, +28.5% vs +19.6% long head, +14.6% vs +10.5% lateral and medial | 2026-12-17 |
| `maeo-2021-hamstrings` | DOI, authors, issue; abstract: 20 adults, 12 weeks, MRI, +14% vs +9% whole hamstrings | 2026-12-17 |
| `kinoshita-2023-calves` | DOI, authors, issue; abstract: 14 adults, 12 weeks, MRI, all four gastrocnemius and soleus figures | 2026-12-17 |
| `kubo-2019-squat-depth` | Authors confirmed (Kubo, Ikebukuro, Yata); abstract: 17 men, 10 weeks, MRI, rectus femoris and hamstrings unchanged | 2026-12-17 |
| `kinoshita-2026-ke-vs-lp` | Found by PubMed search (PMID 41630124); abstract: 17 adults, 12 weeks, MRI, +13.2% vs +1.1% rectus femoris, glute max +15.4%, adductor magnus +6.2% | 2026-12-17 |
| `chaves-2020-incline` | Authors from PubMed; full text (PMC7449336): the three sites are the 2nd, 3rd and 5th intercostal spaces, and the clavicular electrode sits at the 2nd, so the 2nd is the upper chest site | 2026-12-17 |
| `cabral-2022-pec-emg` | DOI found (PMID 34644424); abstract: 8 volunteers, high-density EMG, flat vs 45 degree incline | 2026-12-17 |
| `larsen-2025-lateral-raise` | DOI, authors, issue; abstract: 24 lifters, 8 weeks, ultrasound, 3.3% to 4.6%, Bayes factors favor no difference | 2026-12-17 |
| `andersen-2014-pulldown-grip` | PubMed (PMID 24662157); abstract: 15 men, 6RM and EMG at three grip widths | 2026-12-17 |
| `buonsenso-2025-pulldown` | PubMed (PMID 40981044); abstract: 40 trained men, seven variants, only posterior deltoid differed | 2026-12-17 |
| `contreras-2015-hip-thrust` | PubMed (PMID 26214739); abstract: 13 trained women, hip thrust vs back squat EMG | 2026-12-17 |

### Corrections to the draft in 6.1

- **Pelland** is no longer a preprint. The 0.5 rule is confirmed by the abstract.
- **"Squat depth 2019"**: authors are Kubo, Ikebukuro and Yata.
- **"Knee extension vs leg press 2019"**: the paper behind the +13.2% vs +1.1% figures is
  Kinoshita et al., *MSSE* 2026, not a 2019 study.
- **"Saeterbakken 2011" (pulldown grips)** was a wrong attribution. The study is Andersen et al.,
  *J Strength Cond Res* 2014 (Saeterbakken is the last author). `docs/agil_exercises_new.md`
  had the same error and was corrected.
- **Larsen 2025** only compares dumbbell and cable lateral raises. It does not show that other
  lifts fail to train the side delt, so section 2 no longer says so.
- **Added** Buonsenso 2025 (rear delt on wide-grip pulldowns) and Contreras 2015 (hip thrust).

### Changes from the draft mapping in 4.3

Eight lifts changed. The other 47 rows match the draft exactly (checked by diffing the 4.3 table against the catalog).

| Lift | Change | Why |
|---|---|---|
| Hack Squat, Barbell Back Squat, Leg Press, Bulgarian Split Squat | Removed rectus femoris (was tertiary) | Kubo 2019 and Kinoshita 2026 found the rectus femoris does not grow from squats or leg presses |
| Seated Calf Raise | Removed gastrocnemius (was tertiary) | Kinoshita 2023: seated raises grew it +0.6% to +1.7%, not significant |
| Overhead Cable Extension | Triceps lateral/medial raised from secondary to primary | Maeo 2023: those heads grew +14.6% |
| Triceps Pushdown, Single-Arm Triceps Pushdown | Triceps long head raised from secondary to primary | Maeo 2023: the arm-at-the-side exercise grew the long head +19.6%, more than the lateral and medial heads (+10.5%) |

Bryce can overturn any of these. The roles only have three weights (1.0, 0.5, 0.25), so they
can't express "more", only "how much it works".

### Evidence levels of the 55 seed lifts

13 measured growth, 5 muscle activity (EMG), 37 anatomy. The anatomy lifts were not searched
exhaustively: a growth or EMG study found later can upgrade a lift by adding the citation and
changing its level in `ExerciseTargeting.swift`.

### Looked for and not used

- `docs/agil_exercises_new.md` says a systematic review found the seated abduction machine drives
  the glute medius to about 65% of maximum. No source was named and none was found. The nearest
  review (Macadam, Cronin & Contreras 2015, PMID 26491608) does not mention the machine in its
  abstract. Hip Abductor and Hip Adductor stay at anatomy with no citation.
- No growth or EMG study was verified for the Kelso shrug, the Romanian or stiff-leg deadlift,
  the hack squat, rows, curls or core lifts.

Research pages used while writing this plan:
- [Schoenfeld 2016 (Springer)](https://link.springer.com/10.1007/s40279-016-0543-8)
- [Schoenfeld 2019 (VU repository)](https://vuir.vu.edu.au/38370/)
- [Pelland et al. preprint (SportRxiv)](https://sportrxiv.org/index.php/server/preprint/view/460)
- [Maeo 2023 triceps (PubMed)](https://pubmed.ncbi.nlm.nih.gov/35819335/)
- [Maeo 2021 hamstrings (PubMed)](https://pubmed.ncbi.nlm.nih.gov/33009197/)
- [Kinoshita 2023 calves (Frontiers)](https://www.frontiersin.org/articles/10.3389/fphys.2023.1272106/full)
- [Squat depth 2019 (Springer PDF)](https://link.springer.com/content/pdf/10.1007/s00421-019-04181-y.pdf)
- [Chaves 2020 incline (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC7449336)
- [Pec high-density EMG 2022 (PubMed)](https://pubmed.ncbi.nlm.nih.gov/34644424/)
- [Larsen 2025 lateral raises (PMC)](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12277279/)
- [vulovix/body-muscles](https://github.com/vulovix/body-muscles)
- [react-native-body-highlighter](https://github.com/HichamELBSI/react-native-body-highlighter)
