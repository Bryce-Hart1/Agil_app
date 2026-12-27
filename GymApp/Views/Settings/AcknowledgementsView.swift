import SwiftUI

// CLAUDE  Date 12/17/2026
// Settings > Acknowledgements: the credits for third-party work inside Agil, shown as written by
// their authors (the Apache-2.0 notice for the body map art today). The Settings row only exists
// while `Acknowledgements.current` is not empty, so it goes away by itself if the art is replaced
// by our own. Pushed from Settings, so no navigation stack of its own.
extension Acknowledgements {
    /// The credits for what this build ships, from the generated art pack data.
    static var current: [AcknowledgementCredit] {
        [bodyMapCredit(attribution: BodyMapArt.attribution, packName: BodyMapArt.packName)].compactMap { $0 }
    }
}

struct AcknowledgementsView: View {
    @EnvironmentObject private var theme: ThemeManager
    private let credits = Acknowledgements.current

    var body: some View {
        List {
            Section {
                Text("Agil includes work by other people, shared under open licenses. Thank you to everyone who makes it.")
                    .foregroundStyle(.secondary)
                    .supportingTextFont()
            }
            ForEach(credits) { credit in
                Section {
                    Text(credit.text)
                        .font(.footnote)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(credit.links, id: \.self) { url in
                        Link(destination: url) {
                            Label(Acknowledgements.displayText(for: url), systemImage: "link")
                                .font(.subheadline)
                        }
                    }
                } header: {
                    Text(credit.title)
                } footer: {
                    if let caption = credit.caption {
                        Text(caption).supportingTextFont()
                    }
                }
            }
        }
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
        .themed(theme.current)
    }
}
