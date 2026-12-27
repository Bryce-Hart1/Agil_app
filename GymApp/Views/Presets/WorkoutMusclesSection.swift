import SwiftUI

// CLAUDE  Date 12/22/2026
// "Muscles worked" for one workout: the small front/back map, its legend, and the muscles named
// under it. Used by the preset editor (updates live as lifts and sets change) and the premade
// workout screen. Hides itself while no strength lift is in the workout. Display only.
struct WorkoutMusclesSection: View {
    let preset: WorkoutPreset
    let exercises: [Exercise]

    var body: some View {
        let muscles = WorkoutMuscles(preset: preset, exercises: exercises)
        if !muscles.credits.isEmpty || !muscles.unmappedLifts.isEmpty {
            Section {
                if !muscles.credits.isEmpty {
                    HStack(spacing: 16) {
                        BodyMapPair(values: muscles.mapValues, height: 170,
                                    accessibilityLabel: "Body map of the muscles this workout hits, listed below")
                        BodyMapLegendColumn(title: WorkoutMuscles.legendTitle)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 4)
                    zoneLine("Full hit", muscles.fullHits)
                    zoneLine("Partial hit", muscles.partialHits)
                }
                if !muscles.unmappedLifts.isEmpty {
                    Text("Not counted, no muscle mapping: \(muscles.unmappedLifts.joined(separator: ", "))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .supportingTextFont()
                }
            } header: {
                Text("Muscles worked")
            } footer: {
                if !muscles.credits.isEmpty {
                    Text(footer(muscles)).supportingTextFont()
                }
            }
        }
    }

    @ViewBuilder private func zoneLine(_ title: String, _ zones: [MuscleZone]) -> some View {
        if !zones.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(WorkoutMuscles.names(zones))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func footer(_ muscles: WorkoutMuscles) -> String {
        let hit = "A full hit is about 2 weighted sets, the most one day counts toward a muscle's weekly frequency."
        guard muscles.assumesSets else { return hit }
        return hit + " Lifts with no set count are counted as \(MuscleZoneScoring.defaultPlannedSets) sets."
    }
}
