import SwiftUI

// Claude  Date 06/09/2026 last changed: 12/17/2026 by: CLAUDE
// A form sheet for creating OR editing an exercise: name, region, muscle group, primary
// mover, and the unilateral toggle. Shared by the Exercises tab (+), the workout
// exercise picker ("Create New" and the typed-name "Add" row / Return key), and the pencil
// in the workout editor's exercise header. Pass `editing:` to edit an existing exercise in
// place (its liftType/quality are preserved); otherwise it creates one. Calls `onCreate`
// with the saved exercise.
//
// The three muscle fields cascade, each sourced from Agil's own lifts so they can't
// drift: Region → Muscle group (a picker of that region's sub-groups) → Primary mover
// (auto-set + hidden when a group has a single mover, a picker when it has several).
// (10/24) Region starts unpicked and Other is no longer offered: Save stays disabled until a
// real region is chosen. (12/23) Typed-in groups and movers are gone: both list Agil's own.
// (12/17) "Muscles worked" under Primary mover edits Exercise.customTargets (MusclesWorkedSection).
struct NewExerciseView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    /// Pre-fills the name field (e.g. from the picker's search text).
    let initialName: String
    /// The existing exercise being edited, or nil to create a new one.
    let editing: Exercise?
    /// Called with the saved (created or updated) exercise after saving.
    let onCreate: (Exercise) -> Void

    @State private var name: String
    // Claude  Date 06/14/2026 last changed: 10/24/2026 by: CLAUDE
    // Body region (primary grouping). nil = not picked yet, which blocks Save: a new lift
    // starts here, and so does editing a lift still saved under Other (it's re-homed on save).
    @State private var region: MuscleRegion?
    @State private var category: String
    // Claude  Date 06/14/2026
    // The muscle this lift primarily drives — mirrors the curated library's primaryMover.
    @State private var primaryMover: String
    @State private var isUnilateral: Bool
    // Claude  Date 07/20/2026
    // Bodyweight lift flag (pull-up, dip…). When on, logged sets record ADDED weight
    // and the workout editor shows it as "+N lb" rather than a raw load.
    @State private var isBodyweight: Bool
    // Claude  Date 08/18/2026
    // How the lift is loaded — the nameplate, and the gate on whether the Brand field
    // below is offered at all (a barbell is a barbell whoever made it).
    @State private var equipmentType: EquipmentType?
    // Claude  Date 08/18/2026
    // The machine's manufacturer, e.g. "Hammer Strength". Blank = the generic lift.
    // Normalized against the library on save, so casing can't split one brand in two.
    @State private var brand: String
    // Claude  Date 09/07/2026
    // Which cardio machine this is, offered only when Region is Cardio and cleared when it
    // isn't — this sheet is the one place both fields can be set, so keeping them agreed
    // here is what stops a "cardio" lift that logs reps or a leg press that logs miles.
    @State private var cardioMachine: CardioMachine?
    // CLAUDE  Date 10/14/2026
    // Barbell vs dumbbell, plate-loaded vs pin-stack (see LoadStyle). Only offered for Free
    // Weight and Machine; decides whether the workout editor shows the Plates button.
    @State private var loadStyle: LoadStyle?

    // CLAUDE  Date 12/17/2026
    // "Muscles worked": the rows, Customize/Reset and what Save writes all live in
    // MuscleMappingEditor. Nothing is stored on the lift until Save.
    @State private var mapping: MuscleMappingEditor
    @State private var why: WhySheet.Subject?

    init(initialName: String = "", editing: Exercise? = nil,
         onCreate: @escaping (Exercise) -> Void = { _ in }) {
        self.initialName = initialName
        self.editing = editing
        self.onCreate = onCreate
        _name = State(initialValue: editing?.name ?? initialName)
        _region = State(initialValue: editing?.region == .other ? nil : editing?.region)
        _category = State(initialValue: editing?.category ?? "")
        _primaryMover = State(initialValue: editing?.primaryMover ?? "")
        _isUnilateral = State(initialValue: editing?.isUnilateral ?? false)
        _isBodyweight = State(initialValue: editing?.isBodyweight ?? false)
        _equipmentType = State(initialValue: editing?.equipmentType)
        _brand = State(initialValue: editing?.brand ?? "")
        _cardioMachine = State(initialValue: editing?.cardioMachine)
        _loadStyle = State(initialValue: editing?.loadStyle)
        _mapping = State(initialValue: MuscleMappingEditor(editing: editing))
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    // Claude  Date 08/18/2026
    // Branding is only offered for equipment where the manufacturer actually changes how
    // the lift behaves. Unknown equipment stays permissive (see Exercise.canBeBranded) —
    // every lift created before this field existed is nil.
    private var canBeBranded: Bool { equipmentType?.isBrandable ?? true }

    private var canonicalBrand: String {
        canBeBranded ? store.normalizedBrand(brand) : ""
    }

    // Claude  Date 08/18/2026
    // Whether this name + brand pair already exists on some OTHER lift. addBrandVariant
    // guards its own path, but this form can reach the same collision, and two identical
    // rows in the library would be impossible to tell apart afterwards.
    private var duplicateExists: Bool {
        guard !trimmedName.isEmpty else { return false }
        return store.exercises.contains {
            $0.id != editing?.id
                && $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame
                && $0.brand.caseInsensitiveCompare(canonicalBrand) == .orderedSame
        }
    }

    // CLAUDE  Date 10/24/2026 — `region != nil` is the "pick a real region" gate; Other
    // can't be chosen from the picker, so a non-nil region is always a real one.
    private var canSave: Bool { !trimmedName.isEmpty && !duplicateExists && region != nil }

    // CLAUDE  Date 10/24/2026
    // Every region but Other. Lifts already saved as Other still display under it elsewhere;
    // this form just won't file anything new there.
    private let selectableRegions = MuscleRegion.allCases.filter { $0 != .other }

    // MARK: - Muscles worked

    private var showsMuscles: Bool { region != nil && region != .cardio }

    // CLAUDE  Date 12/17/2026
    // What the form says right now, for MuscleMappingEditor: the name, whether it is cardio, and
    // the mapping derived from the muscle group and primary mover as they currently resolve.
    private var mappingContext: MuscleMappingEditor.Context {
        var derived: [ZoneTarget] = []
        if let region, region != .cardio {
            let fields = resolvedFields(in: region)
            derived = Exercise.derivedTargets(primaryMover: fields.mover, category: fields.category)
        }
        return MuscleMappingEditor.Context(name: trimmedName, isCardio: region == .cardio, derived: derived)
    }

    // The sheet behind "Why this mapping?". A probe lift carries what the rows show, so the
    // sheet explains this form's mapping, saved or not.
    private func showWhy() {
        let context = mappingContext
        var group = category
        var mover = primaryMover
        if let region, region != .cardio {
            let fields = resolvedFields(in: region)
            group = fields.category
            mover = fields.mover
        }
        let probe = Exercise(name: trimmedName.isEmpty ? "This lift" : trimmedName,
                             region: region ?? .other, category: group, primaryMover: mover,
                             customTargets: mapping.isUsersMapping(context) ? mapping.targets(context) : nil)
        why = .lift(probe)
    }

    // MARK: - Cascading options (from Agil's own lifts)

    // CLAUDE  Date 12/23/2026
    // Agil's muscle groups for the region. An edited lift also keeps the group it was saved with,
    // so an old typed-in one (or one from a lift filed under Other) isn't changed behind the user.
    private var categoryOptions: [String] {
        guard let region else { return [] }
        var opts = AppStore.categories(in: region)
        if let existing = editing, existing.region == region || existing.region == .other,
           !existing.category.isEmpty, existing.category != "Other", !opts.contains(existing.category) {
            opts.insert(existing.category, at: 0)
        }
        return opts
    }

    // CLAUDE  Date 12/23/2026
    // Agil's primary movers for the chosen group. An edited lift also keeps the mover it was saved
    // with, so an old typed-in one isn't changed behind the user.
    private var moverOptions: [String] {
        guard let region else { return [] }
        var opts = AppStore.movers(in: category, region: region)
        if let existing = editing, existing.category == category,
           !existing.primaryMover.isEmpty, !opts.contains(existing.primaryMover) {
            opts.insert(existing.primaryMover, at: 0)
        }
        return opts
    }

    // What the mover row shows and Save writes. A group with one mover always uses it; with
    // several, a lift saved without a mover stays blank ("None") until one is picked.
    private var resolvedMover: String {
        if moverOptions.contains(primaryMover) { return primaryMover }
        return moverOptions.count == 1 ? moverOptions[0] : ""
    }

    // MARK: - Picker bindings

    private var categorySelection: Binding<String> {
        Binding(
            get: { categoryOptions.contains(category) ? category : (categoryOptions.first ?? "") },
            set: { newValue in
                category = newValue
                autofillMover()
            })
    }

    private var moverSelection: Binding<String> {
        Binding(get: { resolvedMover }, set: { primaryMover = $0 })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    // CLAUDE  Date 10/24/2026
                    // "Choose" is only listed while nothing is picked, so the picker has a
                    // valid selection to show but you can't go back to an empty region.
                    Picker("Region", selection: $region) {
                        if region == nil {
                            Text("Choose").tag(MuscleRegion?.none)
                        }
                        ForEach(selectableRegions, id: \.self) { region in
                            Text(region.title).tag(MuscleRegion?.some(region))
                        }
                    }
                    // Claude  Date 09/07/2026
                    // Cardio replaces the muscle-group cascade with the machine picker: the
                    // machine is what decides how this lift LOGS (duration + distance rather
                    // than reps x weight), and no cardio machine drives one muscle group
                    // worth graphing. Region Cardio without a machine would be the worst of
                    // both — filed under Cardio but still logging reps — so the picker always
                    // has a value and `resolvedCardioMachine` defaults it to Treadmill.
                    if region == .cardio {
                        Picker("Machine", selection: cardioMachineSelection) {
                            ForEach(CardioMachine.allCases, id: \.self) { machine in
                                Text(machine.title).tag(machine)
                            }
                        }
                    }
                    // Any real region: a picker of that region's sub-groups
                    // (no muscle row until a region is picked; the footer says why).
                    else if region != nil {
                        Picker("Muscle group", selection: categorySelection) {
                            ForEach(categoryOptions, id: \.self) { Text($0).tag($0) }
                        }
                    }
                } header: {
                    Text("Exercise")
                } footer: {
                    if region == nil {
                        Text(regionHint)
                    }
                }

                if region != nil && region != .cardio {
                    moverSection
                }

                // CLAUDE  Date 12/17/2026
                // What the lift trains, for the split analysis. Pre-filled, so most never touch it.
                if showsMuscles {
                    let context = mappingContext
                    MusclesWorkedSection(
                        targets: mapping.targets(context),
                        evidenceTitle: mapping.evidence(context).title,
                        isLocked: mapping.isLocked(context),
                        canReset: mapping.canReset(context),
                        catalogNote: mapping.catalogEntry(context)?.note,
                        repaintsPastWeeks: editing != nil,
                        onSetRole: { zone, role in mapping.setRole(role, for: zone, in: mappingContext) },
                        onCustomize: { mapping.customize(mappingContext) },
                        onReset: { mapping.reset() },
                        onWhy: showWhy)
                }

                // Claude  Date 08/18/2026
                // Equipment drives the nameplate chip beside the lift's name and gates the
                // Brand field below it. "Unspecified" is a real option, not an oversight:
                // it's what every lift created before this field existed reads as.
                Section {
                    Picker("Equipment", selection: $equipmentType) {
                        Text("Unspecified").tag(EquipmentType?.none)
                        ForEach(EquipmentType.allCases, id: \.self) { type in
                            Text(type.title).tag(EquipmentType?.some(type))
                        }
                    }
                } header: {
                    Text("Equipment")
                } footer: {
                    Text("How the lift is loaded. Machines, cables and Smith machines can carry a brand, since the same movement can feel completely different from one manufacturer to another.")
                }

                // CLAUDE  Date 10/14/2026
                // The second level under Equipment, shown only where it has options. Barbells
                // and plate-loaded machines get the plate calculator in the workout editor.
                if !LoadStyle.options(for: equipmentType).isEmpty {
                    Section {
                        Picker("Loading", selection: $loadStyle) {
                            Text("Unspecified").tag(LoadStyle?.none)
                            ForEach(LoadStyle.options(for: equipmentType), id: \.self) { style in
                                Text(style.title).tag(LoadStyle?.some(style))
                            }
                        }
                    } footer: {
                        Text("Barbell and plate-loaded lifts get the plate calculator while you log sets.")
                    }
                }

                if canBeBranded {
                    brandSection
                }

                // Claude  Date 09/07/2026 — neither flag means anything for a bout: cardio
                // is never logged per-side, and its "weight" field doesn't exist at all.
                if region != .cardio {
                    Section {
                        Toggle("Unilateral", isOn: $isUnilateral)
                    } footer: {
                        Text("Turn on for movements done one side at a time (e.g. single-arm row, lunges) so they can be tracked separately on graphs. Leave off for two-sided lifts like bench press.")
                    }
                }

                // Claude  Date 07/20/2026
                // Bodyweight lift toggle: when on, a set's weight is treated as ADDED load
                // on top of bodyweight, shown as "+N lb" in the workout editor.
                if region != .cardio {
                    Section {
                        Toggle("Bodyweight", isOn: $isBodyweight)
                    } footer: {
                        Text("Turn on for movements loaded by your own bodyweight (e.g. pull-up, dip, chin-up). Weights you log then count as added weight — shown with a “+”, like +25 lb — with just “+” for no added weight.")
                    }
                }

                // Claude  Date 07/13/2026
                // When editing an existing lift, make the outcome of the edit explicit
                // rather than implicit: "Save" tweaks THIS lift in place (every workout and
                // preset using it updates), while "Save as New Lift" leaves the original as-is
                // and adds a separate copy carrying these changes. Creating a brand-new lift
                // has no such ambiguity, so it keeps the single toolbar "Save" above.
                if editing != nil {
                    Section {
                        Button(action: saveInPlace) {
                            Text("Save")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canSave)
                        .listRowBackground(Color.clear)

                        Button(action: saveAsNew) {
                            Text("Save as New Lift")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!canSave)
                        .listRowBackground(Color.clear)
                    } footer: {
                        Text("“Save” updates this lift everywhere it's used. “Save as New Lift” keeps the original and adds a separate copy with these changes.")
                    }
                }
            }
            .navigationTitle(editing == nil ? "New Exercise" : "Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .themed(theme.current)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                // Claude  Date 07/13/2026
                // Creating a new lift keeps the one-tap toolbar Save. When editing, the
                // save choice ("Save" vs "Save as New Lift") lives in the bottom section
                // instead, so it's a deliberate pick rather than a single ambiguous button.
                if editing == nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", action: saveAsNew).disabled(!canSave)
                    }
                }
            }
            .onChange(of: region) { newRegion in
                guard let newRegion else { return }
                // Autofill a sub-group for the new region (unless the current one already
                // fits, e.g. mid-edit), then cascade the mover.
                if !categoryOptions.contains(category) {
                    category = categoryOptions.first ?? newRegion.title
                }
                autofillMover()
            }
            .sheet(item: $why) { WhySheet(subject: $0) }
        }
    }

    // Claude  Date 08/18/2026
    // The brand field. Typing here and hitting "Save" re-labels THIS lift (its history
    // follows its id); "Save as New Lift" is the way to start a separate branded one —
    // which is what the Add Brand sheet does in one step from the library and picker.
    @ViewBuilder private var brandSection: some View {
        Section {
            TextField("Brand (optional)", text: $brand)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
            // Brands already in the library — one tap, and no second spelling of one.
            ForEach(store.brandSuggestions(matching: brand), id: \.self) { suggestion in
                Button {
                    brand = suggestion
                } label: {
                    Label(suggestion, systemImage: "arrow.up.left.circle")
                        .font(.subheadline)
                }
            }
        } header: {
            Text("Brand")
        } footer: {
            Text(brandFooter)
        }
    }

    private var brandFooter: String {
        if duplicateExists {
            return "You already have this lift. Pick a different brand, or use the one you have."
        }
        if editing != nil, canonicalBrand != (editing?.brand ?? "") {
            return "“Save” re-labels this lift, and its existing history comes with it. To keep the original and track this machine separately, use “Save as New Lift”."
        }
        return "The manufacturer of the machine — or the gym's name, if you don't know it. A branded lift tracks its own history."
    }

    // Claude  Date 07/09/2026
    // Primary mover, cascaded from the muscle group: a picker when the group works several
    // muscles, or read-only auto-assigned when there's only one.
    // (12/23, CLAUDE) Typing your own is gone. "None" is only listed while nothing is picked.
    @ViewBuilder private var moverSection: some View {
        Section {
            if moverOptions.count >= 2 {
                Picker("Primary mover", selection: moverSelection) {
                    if resolvedMover.isEmpty {
                        Text("None").tag("")
                    }
                    ForEach(moverOptions, id: \.self) { Text($0).tag($0) }
                }
            } else {
                // Exactly one known mover for this group, assigned automatically.
                LabeledContent("Primary mover", value: resolvedMover)
            }
        } header: {
            Text("Primary mover")
        } footer: {
            Text(moverFooter)
        }
    }

    // CLAUDE  Date 10/24/2026
    // Inline reason Save is disabled, shown under the Region picker until one is picked.
    // A lift still saved as Other gets told why it's being asked again.
    private var regionHint: String {
        editing?.region == .other
            ? "Other is no longer a region. Pick the one this lift trains to save your changes."
            : "Pick a region to save. It decides where this lift sits in your library and which muscle group it counts toward."
    }

    private var moverFooter: String {
        moverOptions.count >= 2
            ? "The main muscle this lift drives. Pick the one it emphasizes."
            : "Set automatically from the muscle group."
    }

    // Called when the group changes via the picker or a region switch: an edited lift back on its
    // own group gets its own mover back, anything else gets the group's first one.
    private func autofillMover() {
        if let existing = editing, existing.category == category {
            primaryMover = existing.primaryMover
        } else {
            primaryMover = moverOptions.first ?? ""
        }
    }

    // Resolve the muscle group + primary mover from the current form state. Shared by
    // every save path so in-place and new-lift saves normalize identically.
    // Claude  Date 06/09/2026 last changed: 10/24/2026 by: CLAUDE
    // A region is always a real sub-group, never "Other", and the mover is always one the row shows.
    // (07/13) Factored out of the old save() so "Save" and "Save as New Lift" share it.
    // Claude  Date 09/07/2026
    // Always offers a machine (Treadmill by default) so the picker can't sit empty, and
    // writes straight back to the state the save paths read.
    private var cardioMachineSelection: Binding<CardioMachine> {
        Binding(get: { cardioMachine ?? .treadmill },
                set: { cardioMachine = $0 })
    }

    // CLAUDE  Date 10/24/2026 — takes the (already unwrapped) region from the save paths;
    // the old Region = Other "free text or Other" branch is gone with the Other option.
    private func resolvedFields(in region: MuscleRegion) -> (category: String, mover: String) {
        // Claude  Date 09/07/2026 — cardio files under one flat "Cardio" group with no
        // primary mover, matching the seed machines, so it can never land a bar in the
        // sets-per-muscle-group chart under a stale group the user had picked before.
        if region == .cardio { return ("Cardio", "") }
        let resolvedCategory = categoryOptions.contains(category)
            ? category : (categoryOptions.first ?? region.title)
        return (resolvedCategory, resolvedMover)
    }

    // Claude  Date 07/13/2026 last changed: 08/04/2026 by: Claude
    // "Save" while editing — update THIS lift in place, preserving its id, liftType, and
    // quality (not shown in this form). Every workout/preset that references it updates.
    // Falls back to creating one if somehow called without an edit target.
    // (08/04) Re-read the lift from the store before applying the form's fields.
    // `editing` is a snapshot taken when this sheet opened, and the perma note
    // (Exercise.note) is now editable from the workout and preset editors — i.e. from
    // the screen sitting directly behind this sheet. Writing back the stale snapshot
    // would silently revert a note typed there.
    // Claude  Date 09/07/2026
    // The machine to save: only when the region is Cardio, and defaulting to Treadmill if
    // the user picked the region but never touched the machine picker. A cardio-region lift
    // with no machine would render as cardio in the library but still log reps x weight.
    private var resolvedCardioMachine: CardioMachine? {
        region == .cardio ? (cardioMachine ?? .treadmill) : nil
    }

    // CLAUDE  Date 10/14/2026
    // The load style to save: dropped when the equipment no longer offers it, so a lift
    // switched from Machine to Free Weight doesn't keep a stale "Pin-Stack".
    private var resolvedLoadStyle: LoadStyle? {
        guard let loadStyle, LoadStyle.options(for: equipmentType).contains(loadStyle) else { return nil }
        return loadStyle
    }

    private func saveInPlace() {
        guard let target = editing else { return saveAsNew() }
        guard let region else { return }
        var existing = store.exercise(for: target.id) ?? target
        let fields = resolvedFields(in: region)
        existing.name = trimmedName
        existing.region = region
        existing.category = fields.category
        existing.isUnilateral = isUnilateral
        existing.primaryMover = fields.mover
        existing.isBodyweight = isBodyweight
        existing.equipmentType = equipmentType
        // Cleared when the equipment can't be branded, so a lift switched from Machine to
        // Free Weight doesn't keep a stale manufacturer no field is showing any more.
        existing.brand = canBeBranded ? brand : ""
        // Claude  Date 09/07/2026 — resolvedCardioMachine, not the raw state: switching a
        // lift's region away from Cardio has to drop the machine, or it keeps logging bouts.
        existing.cardioMachine = resolvedCardioMachine
        existing.loadStyle = resolvedLoadStyle
        // CLAUDE  Date 12/17/2026: the muscle mapping. nil keeps a seed lift on Agil's.
        existing.customTargets = mapping.targetsToSave(mappingContext)
        store.updateExercise(existing)
        onCreate(existing)
        dismiss()
    }

    // Claude  Date 07/13/2026 last changed: 08/18/2026 by: Claude
    // "Save as New Lift" (and the create flow) — add a brand-new, separate exercise from
    // the current form, leaving any edited original untouched.
    // (08/18) When there IS an edit target, its liftType/quality now ride along. This is
    // the main way to make a branded copy of a curated lift, and stripping those tags
    // silently cost a copy of Barbell Back Squat its big-3 badge credit and its Optimal
    // tag. A lift created from scratch still passes nil for both — custom lifts aren't
    // big-3 — because `editing` is nil there.
    private func saveAsNew() {
        guard let region else { return }
        let fields = resolvedFields(in: region)
        let created = store.addExercise(
            name: trimmedName,
            region: region,
            category: fields.category,
            isUnilateral: isUnilateral,
            liftType: editing?.liftType,
            primaryMover: fields.mover,
            quality: editing?.quality,
            isBodyweight: isBodyweight,
            note: editing?.note,
            brand: canBeBranded ? brand : "",
            equipmentType: equipmentType,
            cardioMachine: resolvedCardioMachine,
            loadStyle: resolvedLoadStyle,
            customTargets: mapping.targetsToSave(mappingContext)
        )
        onCreate(created)
        dismiss()
    }
}

#Preview {
    NewExerciseView()
        .environmentObject(AppStore())
        .environmentObject(ThemeManager())
}
