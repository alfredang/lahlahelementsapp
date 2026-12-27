import SwiftUI

struct MoreScreen: View {
    @AppStorage(Appearance.key) private var appearance = Appearance.light
    @Environment(ElementAssistant.self) private var assistant

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Image("Logo").resizable().frame(width: 64, height: 64).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("LahLah Elements").font(.title3.bold())
                            Text("The periodic table, alive").font(.subheadline).foregroundStyle(Theme.muted)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section("Appearance") {
                    Picker("Theme", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Label(assistant.intelligence.note, systemImage: assistant.intelligence == .ready ? "apple.intelligence" : "books.vertical.fill")
                } header: { Text("Ask") } footer: {
                    Text("Questions are answered on your device and never sent anywhere. You can also say \u{201C}Hey Siri, ask LahLah Elements about gold.\u{201D}")
                }
                Section("Help") {
                    NavigationLink { FeedbackScreen() } label: { Label("Send feedback", systemImage: "paperplane") }
                    Link(destination: URL(string: "https://www.tertiaryinfotech.com/privacy")!) { Label("Privacy Policy", systemImage: "hand.raised") }
                    Link(destination: URL(string: "https://www.tertiaryinfotech.com/terms")!) { Label("Terms of Use", systemImage: "doc.text") }
                }
                Section {
                    Link(destination: URL(string: "https://pubchem.ncbi.nlm.nih.gov/periodic-table/")!) { Label("PubChem periodic table", systemImage: "books.vertical") }
                } header: { Text("Data") } footer: {
                    Text("Measured properties come from PubChem, U.S. National Library of Medicine. Atomic masses follow IUPAC. This app is not affiliated with either.")
                }
                Section {
                    Link(destination: URL(string: "https://www.tertiaryinfotech.com")!) { Label("Tertiary Infotech Academy Pte Ltd", systemImage: "building.2") }
                    LabeledContent("Version", value: version)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// A short note that opens in WhatsApp, as in our other apps.
struct FeedbackScreen: View {
    @Environment(\.openURL) private var openURL
    @State private var message = ""

    var body: some View {
        Form {
            Section {
                TextField("What do you like? What is missing?", text: $message, axis: .vertical).lineLimit(5...12)
            } footer: { Text("Opens WhatsApp to send your note to our team.") }
            Button("Send with WhatsApp") {
                var link = URLComponents(string: "https://wa.me/6588666375")!
                link.queryItems = [URLQueryItem(name: "text", value: "LahLah Elements: \(message)")]
                if let url = link.url { openURL(url) }
            }
            .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Feedback")
    }
}
