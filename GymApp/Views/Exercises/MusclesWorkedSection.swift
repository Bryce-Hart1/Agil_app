import SwiftUI

// CLAUDE  Date 12/17/2026
// The "Muscles worked" section of the exercise editor (science_based_programming.md 7.1): a
// small body map colored by role, one row per muscle with a Main / Also works / Off picker, and
// Add Muscle. A seed lift's mapping shows read-only with its evidence label and Customize; once
// customized, Reset returns it to Agil's. Stateless: NewExerciseView owns the mapping and what
// Save writes (MuscleMapping.targetsToSave). Display only, it never changes how sets are logged.
struct MusclesWorkedSection: View {
    let targets: [ZoneTarget]
    /// "Measured growth", "Based on anatomy" or "Your mapping".
    let evidenceTitle: String
    /// Agil's own mapping for a seed lift: rows cannot be edited until Customize.
    let isLocked: Bool
    /// A seed lift that was customized and can go back to Agil's mapping.
    let canReset: Bool
    /// The catalog's one-line caveat for this lift, when it has one.
    let catalogNote: String?
    /// True when editing a saved lift, whose past sets are re-read through the new mapping.
    let repaintsPastWeeks: Bool
    let onSetRole: (MuscleZone, TargetRole?) -> Void
    let onCustomize: () -> Void
    let onReset: () -> Void
    let onWhy: () -> Void

    @EnvironmentObject private var theme: ThemeManager
    @State private var face: BodyFace = .front
    @State private var selected: MuscleZone?

    var body: some View {
        Section {
            BodyMapView(values: MuscleMapping.mapValues(targets), face: $face, selected: $selected,
                        showsLegend: false, maxMapHeight: 240, zoneDescription: selectedCaption)
            roleLegend
            if let zone = selected {
                Text(selectedCaption(zone))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }

            LabeledContent("Based on", value: evidenceTitle)
            Button(action: onWhy) {
                Label("Why this mapping?", systemImage: "questionmark.circle")
            }

            if targets.isEmpty && !isLocked {
                Text("No muscles yet. Pick a primary mover above, or add muscles yourself. A lift with no muscles adds nothing to your split analysis.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
            ForEach(targets, id: \.zone) { target in
                row(for: target)
            }
            if let catalogNote, isLocked {
                Text(catalogNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }

            if isLocked {
                Button(action: onCustomize) {
                    Label("Customize", systemImage: "slider.horizontal.3")
                }
            } else {
                addMuscleMenu
                if canReset {
                    Button(role: .destructive, action: onReset) {
                        Label("Reset to Agil's Mapping", systemImage: "arrow.counterclockwise")
                    }
                }
            }
        } header: {
            Text("Muscles worked")
        } footer: {
            Text(footer)
                .supportingTextFont()
        }
    }

    // MARK: Rows

    @ViewBuilder private func row(for target: ZoneTarget) -> some View {
        if isLocked {
            LabeledContent(target.zone.title, value: target.role.editorTitle)
        } else {
            Picker(target.zone.title, selection: roleBinding(target.zone)) {
                Text(TargetRole.primary.editorTitle).tag(TargetRole?.some(.primary))
                Text(TargetRole.secondary.editorTitle).tag(TargetRole?.some(.secondary))
                // Only offered on a row that already holds it (copied from the seed catalog).
                if target.role == .tertiary {
                    Text(TargetRole.tertiary.editorTitle).tag(TargetRole?.some(.tertiary))
                }
                Text("Off").tag(TargetRole?.none)
            }
            .pickerStyle(.menu)
        }
    }

    private func roleBinding(_ zone: MuscleZone) -> Binding<TargetRole?> {
        Binding(get: { MuscleMapping.role(of: zone, in: targets) },
                set: { onSetRole(zone, $0) })
    }

    /// Every zone not yet listed, by body region. A new row starts as "Also works".
    private var addMuscleMenu: some View {
        Menu {
            ForEach(MuscleMapping.addableZones(excluding: targets), id: \.region) { group in
                Section(group.region.title) {
                    ForEach(group.zones) { zone in
                        Button(zone.title) { onSetRole(zone, .secondary) }
                    }
                }
            }
        } label: {
            Label("Add Muscle", systemImage: "plus.circle")
        }
    }

    // MARK: Map caption and legend

    private var roleLegend: some View {
        HStack(spacing: 14) {
            legendChip(.primary)
            legendChip(.secondary)
            legendChip(.tertiary)
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    private func legendChip(_ role: TargetRole) -> some View {
        let value = MuscleMapping.mapValues([ZoneTarget(zone: .abs, role: role)])[.abs] ?? 0
        return HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3)
                .fill(theme.current.bodyMapFill(for: MuscleZoneScoring.band(forFrequency: value)))
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(theme.current.bodyMapOutline, lineWidth: 0.7))
                .frame(width: 12, height: 12)
            Text(role.editorTitle)
        }
    }

    private func selectedCaption(_ zone: MuscleZone) -> String {
        guard let role = MuscleMapping.role(of: zone, in: targets) else { return "\(zone.title): not worked" }
        return "\(zone.title): \(role.editorTitle)"
    }

    private var footer: String {
        var parts: [String] = []
        if isLocked {
            parts.append("This is Agil's mapping for this lift. Customize it if yours works different muscles.")
        } else {
            parts.append("Main counts as a full set for that muscle, Also works as half. It starts from the muscle group and primary mover you pick, and you can change any row.")
        }
        if repaintsPastWeeks {
            parts.append("Changing it also changes how this lift's past workouts count toward each muscle.")
        }
        return parts.joined(separator: " ")
    }
}
