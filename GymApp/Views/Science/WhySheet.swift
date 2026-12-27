import SwiftUI

// CLAUDE  Date 12/17/2026
// The "Why" sheet (science_based_programming.md 6.3): what a muscle mapping or the frequency
// score is based on, with each study's one-line finding and a DOI link. Everything is compiled
// in (ScienceCitations, ExerciseTargeting), so it works offline and in Ghost Mode. Opened from
// the zone detail sheet and the split analysis now, and from the exercise editor in T6.
struct WhySheet: View {
    enum Subject: Identifiable {
        case frequency
        case lift(Exercise)

        var id: String {
            switch self {
            case .frequency:    return "frequency"
            case .lift(let e):  return "lift-\(e.id.uuidString)"
            }
        }
    }

    let subject: Subject
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                switch subject {
                case .frequency:       frequencySections
                case .lift(let lift):  liftSections(lift)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .themed(theme.current)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var title: String {
        switch subject {
        case .frequency:       return "Why frequency?"
        case .lift(let lift):  return lift.name
        }
    }

    // MARK: Frequency

    @ViewBuilder private var frequencySections: some View {
        // Section 3.6: the honesty note comes first.
        Section("What the research says") {
            Text(ScienceCitations.frequencyNote)
                .supportingTextFont()
        }
        Section("How it is counted") {
            Text("A training day counts toward a muscle once it adds up to about 2 weighted sets for it. A main set counts as 1, an \"also works\" set as a half, and a helper as a quarter. More sets on the same day add nothing: this measures how often a muscle is trained, not how much.")
                .supportingTextFont()
            Text(ScienceCitations.tertiaryNote)
                .supportingTextFont()
        }
        citationSection(ids: ScienceCitations.frequencyIDs + ScienceCitations.scoringIDs)
    }

    // MARK: Lift

    @ViewBuilder private func liftSections(_ lift: Exercise) -> some View {
        let targets = lift.resolvedTargets
        Section("Muscles worked") {
            if targets.isEmpty {
                Text("Not mapped. This lift adds nothing to the muscle analysis until it is given a muscle mapping.")
                    .supportingTextFont()
            } else {
                Text(mappingInWords(targets))
                    .supportingTextFont()
            }
        }
        Section {
            Text(lift.targetingEvidence.title)
                .font(.headline)
            Text(explanation(for: lift.targetingEvidence))
                .foregroundStyle(.secondary)
                .supportingTextFont()
            if let note = lift.catalogEntry?.note, lift.customTargets == nil {
                Text(note)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
            if targets.contains(where: { $0.role == .tertiary }) {
                Text(ScienceCitations.tertiaryNote)
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
        } header: {
            Text("How sure are we")
        }
        let citations = lift.customTargets == nil ? (lift.catalogEntry?.citations ?? []) : []
        if citations.isEmpty {
            Section {
                Text("No study is cited for this lift's mapping.")
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
        } else {
            citationSection(citations: citations)
        }
    }

    /// "Mainly: Side delts. Also: Upper traps (a little)." Zones are listed in the lift's own order.
    private func mappingInWords(_ targets: [ZoneTarget]) -> String {
        func titles(_ role: TargetRole) -> [String] {
            targets.filter { $0.role == role }.map { $0.zone.title }
        }
        let mainly = titles(.primary)
        let also = titles(.secondary) + titles(.tertiary).map { "\($0) (a little)" }
        var parts: [String] = []
        if !mainly.isEmpty { parts.append("Mainly: \(mainly.joined(separator: ", ")).") }
        if !also.isEmpty { parts.append("Also: \(also.joined(separator: ", ")).") }
        return parts.joined(separator: " ")
    }

    private func explanation(for level: EvidenceLevel) -> String {
        switch level {
        case .measuredGrowth:
            return "Studies that measured muscle growth back this mapping."
        case .muscleActivity:
            return "Muscle-activity (EMG) studies back this mapping. Activity predicts growth only loosely."
        case .anatomy:
            return "Worked out from what the lift does at the joints. No study is behind it."
        case .userDefined:
            return "You set this mapping yourself in the exercise editor."
        }
    }

    // MARK: Citations

    private func citationSection(ids: [String]) -> some View {
        citationSection(citations: ids.compactMap(ScienceCitations.citation(id:)))
    }

    private func citationSection(citations: [ScienceCitation]) -> some View {
        Section("Studies") {
            ForEach(citations) { citation in
                VStack(alignment: .leading, spacing: 4) {
                    Text(citation.finding)
                        .font(.subheadline)
                        .supportingTextFont()
                    if citation.isPreprint {
                        Text("Preprint, not yet peer reviewed")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    if let url = citation.doiURL {
                        Link(citation.reference, destination: url)
                            .font(.caption)
                    } else {
                        Text(citation.reference)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}
