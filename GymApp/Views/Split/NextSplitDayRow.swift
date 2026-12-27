import SwiftUI

// CLAUDE  Date 12/23/2026
// The "Next" row at the top of the Workouts tab: the active split's next day. A workout day has
// Start; a rest day says so and has Skip. The menu picks a different day, for someone who
// trained out of order. Side effects: Skip and the menu move the split's saved position.
struct NextSplitDayRow: View {
    let split: TrainingSplit
    let next: NextSplitDay
    let now: Date
    let onStart: (Workout) -> Void

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var theme: ThemeManager

    private var preset: WorkoutPreset? { next.day.preset(in: store.presets) }
    private var isTomorrow: Bool { next.date > Calendar.current.startOfDay(for: now) }

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 4)
            action
            dayMenu
        }
        .padding(.vertical, 4)
    }

    // MARK: Pieces

    @ViewBuilder private var icon: some View {
        if let preset {
            PresetIconView(name: preset.symbolName, size: 24)
                .foregroundStyle(theme.current.accent)
        } else {
            Image(systemName: next.day.isRest ? "moon.zzz.fill" : "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(next.day.isRest ? theme.current.accent : .orange)
        }
    }

    private var title: String {
        if next.day.isRest { return isTomorrow ? "Tomorrow is a rest day" : "Today is your rest day" }
        return name(of: next.day)
    }

    private var detail: String {
        let position = "Day \(next.number) of \(split.cycleLength)"
        if next.day.isRest {
            guard let after = split.upcomingWorkoutDay(now: now) else { return position }
            return "\(position) · Then \(name(of: after))"
        }
        guard let preset else { return "\(position) · Pick another in Build, or skip it" }
        let count = preset.items.count
        return "\(position) · \(count) lift\(count == 1 ? "" : "s")"
    }

    // Explicit button styles: a List row otherwise fires every plain button in it on one tap.
    @ViewBuilder private var action: some View {
        if preset != nil {
            Button("Start") {
                if let workout = store.workout(for: next.day) { onStart(workout) }
            }
                .fontWeight(.semibold)
                .buttonStyle(.borderedProminent)
                .accessibilityLabel("Start \(title)")
        } else {
            Button("Skip") { skip() }
                .fontWeight(.semibold)
                .buttonStyle(.bordered)
                .accessibilityLabel(next.day.isRest ? "Skip rest day" : "Skip this day")
        }
    }

    private var dayMenu: some View {
        Menu {
            Section("Change to") {
                ForEach(Array(split.days.enumerated()), id: \.element.id) { index, day in
                    Button {
                        withAnimation { store.setNextSplitDay(id: day.id, now: now) }
                    } label: {
                        let label = "Day \(index + 1) · \(name(of: day))"
                        if day.id == next.day.id {
                            Label(label, systemImage: "checkmark")
                        } else {
                            Text(label)
                        }
                    }
                }
            }
            if preset != nil {
                Button { skip() } label: { Label("Skip This Day", systemImage: "forward.end") }
            }
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Change day")
    }

    private func skip() {
        withAnimation { store.skipNextSplitDay(now: now) }
    }

    private func name(of day: SplitDay) -> String {
        if day.isRest { return "Rest day" }
        guard let preset = day.preset(in: store.presets) else { return "Missing workout" }
        return preset.name.isEmpty ? "Untitled Preset" : preset.name
    }
}
