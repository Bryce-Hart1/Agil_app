import SwiftUI

// CLAUDE  Date 11/14/2026
// Every weigh-in, newest first, each marked higher or lower than the goal weight. With no goal
// weight (no plan, or a body-fat goal) it compares with the weigh-in before it instead. Also
// where weigh-ins are added and deleted, now that the plan hub only links here.
struct RecentWeighInsView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var bodyStore: BodyStore
    @AppStorage(BodyUnits.storageKey) private var unitsRaw = BodyUnits.defaultValue.rawValue

    @State private var isLoggingWeight = false

    private var units: BodyUnits { BodyUnits(rawValue: unitsRaw) ?? .defaultValue }
    private var goalLb: Double? { bodyStore.plan?.targetWeightLb }

    /// One weigh-in and the weight it is measured against, in pounds. Nil for the very first
    /// weigh-in when there is no goal, since nothing came before it.
    private struct Entry: Identifiable {
        let weighIn: WeighIn
        let referenceLb: Double?
        var id: UUID { weighIn.id }
    }

    private var entries: [Entry] {
        let newestFirst = bodyStore.data.weighIns.sorted { $0.dayKey > $1.dayKey }
        return newestFirst.enumerated().map { index, weighIn in
            let previous = index + 1 < newestFirst.count ? newestFirst[index + 1].weightLb : nil
            return Entry(weighIn: weighIn, referenceLb: goalLb ?? previous)
        }
    }

    var body: some View {
        let rows = entries
        List {
            if rows.isEmpty {
                Section {
                    Text("No weigh-ins yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            } else {
                Section {
                    ForEach(rows) { entry in
                        row(entry)
                    }
                    .onDelete { offsets in
                        for index in offsets { bodyStore.deleteWeighIn(rows[index].weighIn.id) }
                    }
                } footer: {
                    Text(footerText)
                }
            }
        }
        .navigationTitle("Recent weigh-ins")
        .navigationBarTitleDisplayMode(.inline)
        .themed(theme.current)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    isLoggingWeight = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add a weigh-in")
            }
        }
        .sheet(isPresented: $isLoggingWeight) { LogWeightSheet() }
    }

    private var footerText: String {
        if let goal = goalLb {
            return "Arrows show whether each weigh-in is higher or lower than your goal of \(units.weightText(fromPounds: goal)) \(units.weightAbbreviation)."
        }
        return "Arrows show whether each weigh-in is higher or lower than the one before it."
    }

    private func row(_ entry: Entry) -> some View {
        HStack(spacing: 10) {
            Text(DayKey.date(from: entry.weighIn.dayKey)?
                .formatted(.dateTime.weekday(.abbreviated).month().day()) ?? entry.weighIn.dayKey)
                .font(.subheadline)
            Spacer()
            if let fat = entry.weighIn.bodyFatPct {
                Text(String(format: "%.1f%%", fat))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if let reference = entry.referenceLb {
                comparison(entry.weighIn.weightLb, against: reference)
            }
            Text("\(units.weightText(fromPounds: entry.weighIn.weightLb)) \(units.weightAbbreviation)")
                .font(.subheadline.monospacedDigit())
        }
    }

    // CLAUDE  Date 11/14/2026
    // Arrow up is higher, arrow down is lower, judged at the one decimal the screen shows so a
    // difference you cannot see never draws an arrow. Neutral colour on purpose: lower is good on
    // a cut and not on a bulk, and this view does not know which one the user is after.
    @ViewBuilder
    private func comparison(_ weightLb: Double, against referenceLb: Double) -> some View {
        let difference = units.fromPounds(weightLb) - units.fromPounds(referenceLb)
        let rounded = (difference * 10).rounded() / 10
        let target = goalLb == nil ? "the previous weigh-in" : "your goal"
        if rounded == 0 {
            Text(goalLb == nil ? "Same" : "At goal")
                .font(.caption)
                .foregroundStyle(.secondary)
                .supportingTextFont()
                .frame(minWidth: 52, alignment: .trailing)
        } else {
            let amount = String(format: "%.1f", abs(rounded))
            let unitWord = units == .imperial ? "pounds" : "kilograms"
            HStack(spacing: 2) {
                Image(systemName: rounded > 0 ? "arrow.up" : "arrow.down")
                    .font(.caption2.weight(.bold))
                Text(amount)
                    .font(.caption.monospacedDigit())
            }
            .foregroundStyle(.secondary)
            .frame(minWidth: 52, alignment: .trailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(amount) \(unitWord) \(rounded > 0 ? "above" : "below") \(target)")
        }
    }
}

#Preview {
    NavigationStack { RecentWeighInsView() }
        .environmentObject(ThemeManager())
        .environmentObject(BodyStore())
}
