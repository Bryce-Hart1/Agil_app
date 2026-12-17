# Science-Based Programming (plan)

*Status: spec ready for agents. Last edited 2026-12-17 by CLAUDE with Bryce.*

---

## 0. Original vision (Bryce)

Each workout made by the Agil app itself has a much more detailed view of what it targets
(which regions of each muscle).

This pays off in a new feature where users plan out their split more thoroughly. When first
opening the app (or changing splits) the user is prompted to list their goals, what split
they want, etc. Then they pick the actual exercises they want to do, and the app analyzes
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
| `chestUpper` | Upper chest | chest | `chest-upper` | Incline work biases the clavicular head (Chaves 2020, EMG 2022) |
| `chestLower` | Mid/lower chest | chest | `chest-lower` | Sternal head, flat/decline/fly |
| `frontDelt` | Front delts | shoulders | `shoulder-front` | Pressing hits it, raises barely do |
| `sideDelt` | Side delts | shoulders | `shoulder-side` | Only lateral raises really train it (Larsen 2025) |
| `rearDelt` | Rear delts | shoulders | `deltoid-rear` | Pulls and reverse flys |
| `lats` | Lats | back | `lats-upper`, `lats-mid`, `lats-lower` | |
| `upperTraps` | Upper traps | back | `traps-upper` | Shrugs vs rows |
| `midTraps` | Mid traps / rhomboids | back | `traps-mid`, `traps-lower` | Rows, Kelso shrug |
| `spinalErectors` | Lower back | back | `lower-back-erectors`, `lower-back-ql` | |
| `biceps` | Biceps / brachialis | arms | `biceps` | Art has one biceps path |
| `tricepsLong` | Triceps long head | arms | `triceps-long` | Overhead work grows it ~1.5x more (Maeo 2023) |
| `tricepsShort` | Triceps lateral/medial | arms | `triceps-lateral` | Pushdowns and presses |
| `forearmFlexors` | Forearm flexors / grip | arms | `forearm` (front), `forearm-flexors` (back) | |
| `forearmExtensors` | Forearm extensors | arms | `forearm-extensors` | Includes brachioradialis (hammer curls) |
| `abs` | Abs | core | `abs-upper`, `abs-lower` | |
| `obliques` | Obliques | core | `obliques` | |
| `serratus` | Serratus | other | `serratus-anterior` | |
| `quadsRectusFemoris` | Rectus femoris | legs | `quads-rf` (**new path, see 5.2**) | Squats/leg press barely grow it, leg extensions do (2019 MRI studies) |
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
  - Front: `chest-upper`, `chest-lower`, `shoulder-front`, `shoulder-side`, `biceps`,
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
- **Shared edges.** Neighbouring regions meet with no gaps and no overlaps (except
  `quads-rf` over `quads`). Easiest way: draw the whole silhouette, then cut it into
  regions with boolean subtract/divide so the edges come from the same curve.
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
| `schoenfeld-2016-frequency` | Schoenfeld, Ogborn & Krieger, *Sports Med* 2016;46:1689-1697 | 10.1007/s40279-016-0543-8 | 2x/week beats 1x/week for growth | meta-analysis |
| `schoenfeld-2019-frequency` | Schoenfeld, Grgic & Krieger, *J Sports Sci* 2019;37(11):1286-1295 | 10.1080/02640414.2018.1555906 | With equal weekly sets, frequency matters less (the honesty note) | meta-analysis |
| `pelland-fractional-sets` | Pelland et al., "The Resistance Training Dose-Response: Meta-Regressions Exploring the Effects of Weekly Volume and Frequency...", SportRxiv | preprint | Counting indirect sets as 0.5 fits the data best | **preprint**, check for the published version and the exact 0.5 rule before citing |
| `maeo-2023-triceps` | Maeo et al., *Eur J Sport Sci* 2023;23(7):1240-1250 | 10.1080/17461391.2022.2100279 | Overhead extensions grew the long head ~1.5x more than neutral-arm | measuredGrowth |
| `maeo-2021-hamstrings` | Maeo et al., *Med Sci Sports Exerc* 2021;53(4):825-837 | 10.1249/MSS.0000000000002523 | Seated leg curls grew hamstrings more than lying curls (+14% vs +9%) | measuredGrowth |
| `kinoshita-2023-calves` | Kinoshita et al., *Front Physiol* 2023 | 10.3389/fphys.2023.1272106 | Standing raises grew the gastrocnemius; seated barely did. Soleus similar either way | measuredGrowth |
| `squat-depth-2019` | Squat depth MRI study, *Eur J Appl Physiol* 2019 (authors to confirm, likely Kubo et al.) | 10.1007/s00421-019-04181-y | Squats grew the vasti but not the rectus femoris or hamstrings | measuredGrowth, **confirm authors** |
| `ke-vs-legpress-2019` | Knee extension vs leg press MRI study, 2019 | **find** | Rectus femoris grew far more from leg extensions (+13.2% vs +1.1%) | measuredGrowth, **identify paper** |
| `chaves-2020-incline` | Chaves et al., *Int J Exerc Sci* 2020;13(6):859-872 | 10.70252/FDNB1158 | Incline group showed the largest change at the upper pec site (untrained men, 8 weeks) | measuredGrowth, **confirm which site from the full text** |
| `pec-hdemg-2022` | High-density EMG of flat vs incline bench, 2022 (PubMed 34644424) | **find** | Clavicular head most active at 45° incline, sternal head on flat | muscleActivity |
| `larsen-2025-lateral-raise` | Larsen et al., *Front Physiol* 2025 | 10.3389/fphys.2025.1611468 | Cable and dumbbell lateral raises grew the side delt about equally | measuredGrowth |
| `saeterbakken-2011-pulldown` | Saeterbakken et al., *J Strength Cond Res* 2011 (already in `docs/agil_exercises_new.md`) | **find** | Grip width barely changes lat activation | muscleActivity |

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
struct TrainingGoals: Codable, Hashable {
    var goal: TrainingGoal            // .buildMuscle / .getStronger / .generalFitness
    var experience: TrainingExperience // .new (<1 yr) / .intermediate / .advanced
    var daysPerWeek: Int              // 1...7
}
```

- `AppStore` gets `splits: [TrainingSplit]`, `activeSplitID: UUID?`, and
  `profile.trainingGoals: TrainingGoals?`, saved through `PersistenceService` to
  `splits.json` like every other store file. New `UserProfile` field needs the
  decodeIfPresent treatment.
- "Changing splits" = making another split active. Old splits are kept (and listed) so they
  can be switched back to.
- A split day points to a preset. Deleting a preset that a split uses: the day shows
  "Missing workout", counts as rest in the analysis, and the split list shows a warning dot.
- Goals are used for: which premade split is listed first, and the planner's subtitle copy.
  They do not change thresholds (D5). When the user later sets up a calorie plan,
  `daysPerWeek` pre-fills `PlanSetupFlow`'s training days step.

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

1. **Goals** (skippable): goal, experience, days per week. Three pickers on one screen.
2. **Start from:** premade splits (filtered by days per week first) or "Start blank".
3. **Cycle editor:** a list of days ("Day 1 · Push Day", "Day 4 · Rest"). Add day, delete,
   drag to reorder, tap a day to pick a preset, mark rest, or create a new preset (opens
   `PresetEditorView`, then returns). Cycle length shown as "4-day cycle".
4. **Analysis** (live, also visible as a collapsible panel on the cycle editor):
   - `BodyMapView` with planned frequencies.
   - Zone list sorted worst first: "Side delts · 0.5x / week" with band color. Tap a zone:
     detail sheet with which days and lifts hit it and how much (for example
     "Push Day: Overhead Press, 3 sets × 0.5"), plus the Why link.
   - Lifts that aren't mapped show "Not mapped" with a link to the exercise editor.
   - Flags only (D5). No suggestions, no fix buttons.
5. **Save**: names the split and makes it active.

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

### T4. Split data model and persistence

- **Files:** `Models/TrainingSplit.swift` (split, day, goals, premade split type and the
  one placeholder), `AppStore` (state, `splits.json`, active split, install premade split,
  missing-preset handling), `UserProfile` (`trainingGoals`, `hasSeenPlanOffer`).
- **Accept:** old installs decode with no splits and nil goals; deleting a preset doesn't
  crash anything that reads a split.

### T5. Split builder UI

- **Files:** `Views/Split/` (goals, start-from, cycle editor, analysis, zone detail sheet
  shared with T7), Build tab "My Split" card.
- **Accept:** the screens in 8.1; the analysis updates live as days change; flag copy
  matches 3.4 word for word; no suggestion UI anywhere.

### T6. Exercise editor "Muscles worked" and the Why sheet

- **Files:** `Views/Exercises/NewExerciseView.swift`, `AddBrandVariantView.swift`,
  `Views/Science/WhySheet.swift`.
- **Accept:** section 7.1 and 6.3; Customize and Reset work on seed lifts; brand
  variants copy the parent's mapping.

### T7. Progress card and zone detail

- **Files:** `ProgressDashboardView.swift`, `ProgressCustomizationView.swift` (new card
  case), the shared zone detail sheet (strength trend part).
- **Accept:** section 8.2; the card hides when there are no completed strength sets in the
  range; planned vs actual shows only with an active split.

### T8. Onboarding offer

- **Files:** `Views/Onboarding/` (the sheet), `RootTabView.swift` (sheet before tour).
- **Accept:** section 8.3; shows once; tour still runs after; skipping everything leaves the
  app exactly as it behaves today.

### T9. Acknowledgements and Help

- Settings > Acknowledgements screen showing `BodyMapArt.attribution` (the body-muscles
  Apache-2.0 attribution and NOTICE text today). The row is hidden when the active pack
  has no attribution, so it goes away on its own if we switch to our own art.
- A Help guide article "How Agil scores your split" (plain-language version of section 3)
  in `HelpGuides.swift`.

### T10. Our own body art (optional, not blocking)

- Only after Bryce picks a route in 5.6.4. Produce `assets/body_map/packs/agil/` to the
  contract in 5.6.2 and swap it in with the steps in 5.6.4.
- Agents may draft a **stylized** pack (shapes written as SVG, checked through
  `preview.svg` renders). A realistic anatomical figure comes from a human illustrator.
- **Accept:** validates clean; Bryce has approved `preview.svg`; the regenerated file
  builds; no Swift edits outside the generated file.

---

## 10. Still open for Bryce

1. **Premade split content.** Which splits ship (PPL, Upper/Lower, Full Body 3x?) and their
   workouts, authored in `new_workouts/presets.md`. Blocks T4's real content only.
2. **Any of the "defaults CLAUDE picked"** in section 1 you want changed.
3. **Our own body art, and which route** (stylized, realistic, commissioned; see 5.6.4).
   Not blocking: the feature ships on the body-muscles art either way.

---

## Sources log

*(T2 fills this in: citation ID, what was checked, date.)*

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
