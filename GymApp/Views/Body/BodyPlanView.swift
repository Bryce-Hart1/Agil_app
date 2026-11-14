import SwiftUI

// CLAUDE  Date 09/19/2026
// The plan hub: the trend chart, the daily targets, the check-in history, and the weigh-in
// log. Pushed from the Journal card.
//
// CLAUDE  Date 09/20/2026 — the "what the plan is using" rows moved to the check-in sheet
// (Bryce, 9/20/26). They only matter in the moment an adjustment is made, and they only
// matter when the answer is "not your food log" — so they show there, and only then.
// Read-mostly — the only writes are logging a weigh-in and the explicit plan actions at the
// bottom.
//
// CLAUDE  Date 11/14/2026
// Debloated: the check-ins and the weigh-in list left this page. Both sit one tap away as tabs
// under Weight trend (CheckInHistoryView and RecentWeighInsView).
struct BodyPlanView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var bodyStore: BodyStore
    @AppStorage(BodyUnits.storageKey) private var unitsRaw = BodyUnits.defaultValue.rawValue
    // CLAUDE  Date 09/20/2026
    // Water moved here with the rest of the daily targets when the separate Goals screen was
    // retired. Still stored canonically in ml; these only change how it's typed and shown.
    @AppStorage(WaterUnit.storageKey) private var waterUnitRaw = WaterUnit.milliliters.rawValue
    @AppStorage(WaterTracking.storageKey) private var trackWater = WaterTracking.defaultValue

    @State private var isLoggingWeight = false
    @State private var logDate = Date()
    @State private var isChangingPhase = false
    @State private var showEndPlanConfirm = false
    @State private var showStartFreshConfirm = false

    private var units: BodyUnits { BodyUnits(rawValue: unitsRaw) ?? .defaultValue }
    private var accent: Color { theme.current.accent }
    private var plan: BodyPlan? { bodyStore.plan }

    var body: some View {
        List {
            if bodyStore.state == .unreadable {
                unreadableSection
            } else {
                weightTrendSection
                dailyTargetsSection
                if let plan { planSections(plan) }
                else { noPlanSection }
                aboutSection
            }
        }
        .navigationTitle("Body & plan")
        .navigationBarTitleDisplayMode(.inline)
        .themed(theme.current)
        .sheet(isPresented: $isLoggingWeight) { LogWeightSheet(date: logDate) }
        .fullScreenCover(isPresented: $isChangingPhase) {
            PlanSetupFlow(onClose: { isChangingPhase = false }, mode: .changePhase)
        }
        .onAppear { bodyStore.retryIfUnavailable() }
    }

    // MARK: - Weight trend

    // CLAUDE  Date 11/14/2026
    // The top section: the chart, the one action that fits (check in while a plan runs, log
    // weight without one), then the Check in and Recent tabs. Those two used to be their own
    // sections further down. The old footer explaining the line and dots is gone on purpose.
    private var weightTrendSection: some View {
        Section {
            WeightTrendChart(weighIns: bodyStore.data.weighIns,
                             goalWeightLb: plan?.targetWeightLb,
                             units: units, accent: accent)
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))

            if let plan {
                checkInButton(plan)
                NavigationLink {
                    CheckInHistoryView()
                } label: {
                    Label("Check in", systemImage: "calendar")
                }
            } else {
                Button {
                    logDate = Date()
                    isLoggingWeight = true
                } label: {
                    Label("Log weight", systemImage: "scalemass")
                        .font(.subheadline.weight(.semibold))
                }
                .tint(accent)
            }

            NavigationLink {
                RecentWeighInsView()
            } label: {
                Label("Recent", systemImage: "clock")
            }
        } header: {
            HStack {
                Text("Weight trend")
                Spacer()
                if let trend = bodyStore.trendWeightLb {
                    Text("\(units.weightText(fromPounds: trend)) \(units.weightAbbreviation)")
                        .monospacedDigit()
                }
            }
        }
    }

    // CLAUDE  Date 11/14/2026
    // Stands in for Log weight while a plan is running. Before the timer runs out it says "early"
    // and counts down to the real due day (BodyCheckInEngine.daysUntilDue). It opens the normal
    // check-in sheet, and that sheet's own gate still holds the targets until the check-in is due.
    private func checkInButton(_ plan: BodyPlan) -> some View {
        let isDue = bodyStore.isCheckInDue
        let wait = isDue ? 0 : (BodyCheckInEngine.daysUntilDue(plan: plan) ?? 0)
        return Button {
            bodyStore.requestedFlow = .checkIn
        } label: {
            HStack {
                Label(isDue ? "Check in now" : "Check in early",
                      systemImage: isDue ? "checkmark.circle" : "timer")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if wait > 0 {
                    Text(wait == 1 ? "Ready tomorrow" : "Ready in \(wait) days")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            }
        }
        .tint(accent)
    }

    // MARK: - Plan

    @ViewBuilder
    private func planSections(_ plan: BodyPlan) -> some View {
        planSummarySection(plan)
        actionsSection(plan)
    }

    // CLAUDE  Date 09/20/2026
    // The daily targets, editable in place. This is what the separate Goals screen used to be:
    // one destination for the numbers rather than two that could disagree about who owns them.
    // Shown with or without a plan, so someone who never builds one can still set their goals.
    private var dailyTargetsSection: some View {
        Section {
            goalField("Calories (kcal)", value: calorieGoalBinding)
            // CLAUDE  Date 09/20/2026
            // The three macros share one row as tappable chips instead of taking a row each —
            // five stacked fields plus a paragraph was swallowing half the page (Bryce,
            // 9/20/26). Still directly editable; just folded into the width instead of down.
            HStack(spacing: 10) {
                macroField("Protein", value: $store.nutritionGoals.protein, color: MacroPalette.protein)
                macroField("Carbs", value: $store.nutritionGoals.carbs, color: MacroPalette.carbs)
                macroField("Fat", value: $store.nutritionGoals.fat, color: MacroPalette.fat)
            }
            .padding(.vertical, 2)
            if trackWater {
                goalField("Water (\(waterUnit.abbreviation))", value: waterGoalBinding)
            }
        } header: {
            Text("Daily targets")
        } footer: {
            // CLAUDE  Date 11/14/2026
            // Cut to one line while a plan runs. Without a plan nothing sets these, so that
            // line keeps its original wording instead of claiming a plan that is not there.
            Text(plan == nil ? "What the Journal fills toward." : "Set by your plan.")
        }
    }

    private func goalField(_ label: String, value: Binding<Double>) -> some View {
        LabeledContent(label) {
            TextField(label, value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }

    /// One macro as a compact tinted chip, coloured from MacroPalette like everywhere else.
    private func macroField(_ title: String, value: Binding<Double>, color: Color) -> some View {
        VStack(spacing: 3) {
            TextField(title, value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(color)
                .padding(.vertical, 7)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
            Text("\(title) (g)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    // CLAUDE  Date 09/19/2026 last changed: 09/20/2026 by: CLAUDE
    // Calories, wrapped so committing an edit also ticks the Journal's setup checklist (and,
    // through it, the First Plan badge). Marking on any write — rather than on a change of
    // value — is the forgiving choice. markNutritionSetup is guarded, so per-keystroke calls
    // are free. (09/20) Moved here from the retired NutritionGoalsView.
    private var calorieGoalBinding: Binding<Double> {
        Binding(
            get: { store.nutritionGoals.calories },
            set: {
                store.nutritionGoals.calories = $0
                store.markNutritionSetup(\.calorieGoalSet)
            })
    }

    private var waterUnit: WaterUnit { WaterUnit(rawValue: waterUnitRaw) ?? .milliliters }

    /// The water goal seen through the display unit: reads convert ml → unit (rounded to a
    /// tenth for a sane field value), writes convert back to canonical ml.
    private var waterGoalBinding: Binding<Double> {
        Binding(
            get: { (waterUnit.fromMilliliters(store.nutritionGoals.water) * 10).rounded() / 10 },
            set: {
                store.nutritionGoals.water = waterUnit.toMilliliters($0)
                store.markNutritionSetup(\.waterGoalSet)
            })
    }

    private func planSummarySection(_ plan: BodyPlan) -> some View {
        Section {
            LabeledContent("Phase", value: plan.phase.label(for: plan.track))
            LabeledContent("Pace", value: plan.pace.title(units: units))
            LabeledContent("Macros", value: plan.effectiveMacroStyle.choice.title)
            if let goal = plan.targetWeightLb {
                LabeledContent("Goal", value: "\(units.weightText(fromPounds: goal)) \(units.weightAbbreviation)")
            }
            if let fat = plan.targetBodyFatPct {
                LabeledContent("Goal body fat", value: String(format: "%g%%", fat))
            }
            // CLAUDE  Date 09/20/2026
            // Body composition stays — it's the user's own measurement. The calorie
            // derivation that used to sit below it doesn't (Bryce, 9/20/26).
            if plan.track == .bodybuilding, let lean = leanMassLb {
                LabeledContent("Lean mass",
                               value: "\(units.weightText(fromPounds: lean)) \(units.weightAbbreviation)")
            }
            if plan.track == .bodybuilding, let fat = bodyStore.latestBodyFat,
               let date = DayKey.date(from: fat.dayKey), let pct = fat.bodyFatPct {
                LabeledContent("Body fat",
                               value: String(format: "%.1f%% · %@", pct,
                                             date.formatted(.dateTime.month().day())))
            }
        } header: {
            Text("Week \(plan.weeksInPhase() + 1)")
        }
    }

    // MARK: - Actions

    private func actionsSection(_ plan: BodyPlan) -> some View {
        Section {
            Button {
                isChangingPhase = true
            } label: {
                Label("Change phase or pace", systemImage: "arrow.triangle.2.circlepath")
            }
            .tint(accent)

            Picker("Check-in day", selection: checkInWeekdayBinding) {
                ForEach(1...7, id: \.self) { weekday in
                    Text(Calendar.current.weekdaySymbols[weekday - 1]).tag(weekday)
                }
            }
            .retintOnThemeChange(theme.current, salt: "hubCheckInDay")

            Toggle("Check-in reminder", isOn: remindersBinding)
                .tint(accent)

            Button(role: .destructive) {
                showEndPlanConfirm = true
            } label: {
                Label("End plan", systemImage: "stop.circle")
            }
        } header: {
            Text("Plan")
        }
        .confirmationDialog("End this plan?", isPresented: $showEndPlanConfirm, titleVisibility: .visible) {
            Button("End plan", role: .destructive) { bodyStore.endPlan() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Your weigh-ins and goals stay. Only the plan and its check-ins stop.")
        }
    }

    private var checkInWeekdayBinding: Binding<Int> {
        Binding(
            get: { bodyStore.plan?.checkInWeekday ?? 2 },
            set: { bodyStore.updateCheckInSchedule(weekday: $0,
                                                   remindersOn: bodyStore.plan?.remindersOn ?? false) })
    }

    private var remindersBinding: Binding<Bool> {
        Binding(
            get: { bodyStore.plan?.remindersOn ?? false },
            set: { bodyStore.updateCheckInSchedule(weekday: bodyStore.plan?.checkInWeekday ?? 2,
                                                   remindersOn: $0) })
    }

    // MARK: - No plan yet

    private var noPlanSection: some View {
        Section {
            Button {
                bodyStore.requestedFlow = .setup
            } label: {
                Label("Build a calorie plan", systemImage: "target")
                    .font(.subheadline.weight(.semibold))
            }
            .tint(accent)
        } footer: {
            Text("You can log your weight without a plan. A plan adds calorie and macro targets, and a weekly check-in that adjusts them.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section {
            NavigationLink {
                HealthSafetyView()
            } label: {
                Label("Health & safety", systemImage: "heart.text.square")
            }
        } footer: {
            Text("Estimates, not medical advice. Your weight and body details stay on this iPhone, encrypted.")
        }
    }

    // MARK: - Unreadable

    // CLAUDE  Date 09/19/2026
    // The recovery path. The old file is kept, not deleted, and starting fresh is a deliberate
    // two-tap choice — this state is reached by restoring from an unencrypted backup, and a
    // user in that position should not be one tap from erasing anything.
    private var unreadableSection: some View {
        Section {
            Text("Your body data is on this iPhone, but the key that opens it isn't.")
                .font(.subheadline)
            Text("That happens when a phone is set up from a backup that wasn't encrypted — the key is deliberately left out of those. If you have an encrypted backup, restoring from it brings the key back.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .supportingTextFont()
            Button(role: .destructive) {
                showStartFreshConfirm = true
            } label: {
                Label("Start fresh", systemImage: "arrow.counterclockwise")
            }
        } header: {
            Text("Couldn't be opened")
        }
        .confirmationDialog("Start fresh?", isPresented: $showStartFreshConfirm,
                            titleVisibility: .visible) {
            Button("Start fresh", role: .destructive) { bodyStore.startFresh() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Begins a new, empty body history. The unreadable file is kept in case the key comes back.")
        }
    }

    // MARK: - Derived

    private var leanMassLb: Double? {
        guard let weight = bodyStore.trendWeightLb,
              let fat = bodyStore.latestBodyFat?.bodyFatPct else { return nil }
        return weight * (1 - fat / 100)
    }
}

#Preview {
    NavigationStack { BodyPlanView() }
        .environmentObject(AppStore())
        .environmentObject(ThemeManager())
        .environmentObject(BodyStore())
}
