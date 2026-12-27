import SwiftUI

// CLAUDE  Date 12/17/2026 last changed: 12/23/2026 by: CLAUDE (goals step removed)
// The new-split flow (science_based_programming.md 8.1): Start from > Cycle editor > Save. Presented as a sheet with its own navigation stack, from the Build tab's My
// Split section and (T8) the onboarding offer. The split is a DRAFT held here until the editor's
// Save, which stores it and makes it active, then closes the sheet. Closing early discards the
// draft; any premade workouts already installed for it stay in the library.
struct SplitBuilderFlow: View {
    private enum Step: Hashable { case editor }

    @Environment(\.dismiss) private var dismiss
    @State private var path: [Step] = []
    @State private var draft = TrainingSplit()

    var body: some View {
        NavigationStack(path: $path) {
            SplitStartView(onPick: { picked in
                draft = picked
                path.append(.editor)
            })
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                }
                .navigationDestination(for: Step.self) { step in
                    switch step {
                    case .editor:
                        SplitEditorView(split: $draft, mode: .new(onSave: { dismiss() }))
                    }
                }
        }
    }
}
