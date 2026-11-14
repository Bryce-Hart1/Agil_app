import SwiftUI

// CLAUDE  Date 11/14/2026
// Where the plan hub's Check-ins section went: when the next check-in opens, a button to run it
// once it is due, and every past check-in, newest first. Opens the same check-in sheet the
// Journal card does (BodyStore.requestedFlow); nothing here writes.
struct CheckInHistoryView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var bodyStore: BodyStore

    private var accent: Color { theme.current.accent }

    var body: some View {
        List {
            if let plan = bodyStore.plan {
                statusSection(plan)
                historySection(plan)
            }
        }
        .navigationTitle("Check-ins")
        .navigationBarTitleDisplayMode(.inline)
        .themed(theme.current)
    }

    // MARK: - Status

    @ViewBuilder
    private func statusSection(_ plan: BodyPlan) -> some View {
        Section {
            if bodyStore.isCheckInDue {
                Button {
                    bodyStore.requestedFlow = .checkIn
                } label: {
                    Label("Run this week's check-in", systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                }
                .tint(accent)
            } else if let date = nextCheckInDate(plan) {
                LabeledContent("Next check-in",
                               value: date.formatted(.dateTime.weekday(.wide).month().day()))
            }
        }
    }

    /// The day the check-in really opens, which is what the countdown on the hub counts to.
    private func nextCheckInDate(_ plan: BodyPlan) -> Date? {
        guard let wait = BodyCheckInEngine.daysUntilDue(plan: plan),
              let key = DayKey.offset(DayKey.key(), byDays: wait) else { return nil }
        return DayKey.date(from: key)
    }

    // MARK: - History

    @ViewBuilder
    private func historySection(_ plan: BodyPlan) -> some View {
        Section {
            if bodyStore.data.checkIns.isEmpty {
                Text("No check-ins yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            } else {
                ForEach(bodyStore.data.checkIns.reversed(), id: \.id) { record in
                    checkInRow(record)
                }
            }
        } header: {
            Text("History")
        } footer: {
            if plan.lastCheckInDayKey == nil {
                Text("The first check-in waits two weeks. A new phase's first days are water weight, and adjusting on that would send the plan the wrong way.")
            }
        }
    }

    private func checkInRow(_ record: BodyCheckInRecord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(DayKey.date(from: record.dayKey)?.formatted(.dateTime.month().day()) ?? record.dayKey)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(record.accepted
                     ? "\(Int(record.previousCalories)) → \(Int(record.proposedCalories)) kcal"
                     : "Kept \(Int(record.previousCalories)) kcal")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(String(format: "%@%.2f%% a week", record.ratePctPerWeek > 0 ? "+" : "",
                        record.ratePctPerWeek))
                .font(.caption)
                .foregroundStyle(.secondary)
                .supportingTextFont()
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    NavigationStack { CheckInHistoryView() }
        .environmentObject(ThemeManager())
        .environmentObject(BodyStore())
}
