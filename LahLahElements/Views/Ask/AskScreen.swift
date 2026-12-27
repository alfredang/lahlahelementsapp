import SwiftUI

struct AskScreen: View {
    @Environment(ElementAssistant.self) private var assistant
    @Environment(AppRouter.self) private var router
    @State private var draft = ""
    @FocusState private var typing: Bool

    private static let ideas = [
        "What is titanium used for?", "Compare gold and silver", "Which elements are used in medicine?",
        "Which element has the highest melting point?", "Why is helium so unreactive?", "What is in a phone battery?",
    ]

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if assistant.messages.isEmpty { welcome }
                        ForEach(assistant.messages) { message in
                            Bubble(message: message) { router.open($0) }.id(message.id)
                        }
                        if assistant.thinking, assistant.messages.last?.author == .user { ThinkingAtom() }
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding(16)
                    .readableWidth()
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: assistant.messages) { withAnimation(.smooth) { scroll.scrollTo("end", anchor: .bottom) } }
            }
            .background(Theme.background)
            .safeAreaInset(edge: .bottom) { composer }
            .navigationTitle("Ask")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !assistant.messages.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("New chat", systemImage: "square.and.pencil") { withAnimation { assistant.clear() } }
                    }
                }
            }
        }
        .task { assistant.prepare() }
        .onChange(of: router.pendingQuestion, initial: true) { _, question in
            guard let question else { return }
            router.pendingQuestion = nil
            assistant.ask(question.text, about: question.element)
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 16) {
            AtomView(element: ElementLibrary.all[5]).frame(height: 190)
            Text("Ask about any element").font(.title2.bold()).foregroundStyle(Theme.ink)
            Label(assistant.intelligence.note, systemImage: assistant.intelligence == .ready ? "apple.intelligence" : "books.vertical.fill")
                .font(.subheadline).foregroundStyle(Theme.muted)
            ForEach(Self.ideas, id: \.self) { idea in
                Button { assistant.ask(idea) } label: {
                    HStack {
                        Text(idea).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "arrow.up.circle.fill").font(.title2).foregroundStyle(Theme.ember)
                    }
                    .font(.body.weight(.medium)).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16).frame(minHeight: 52)
                    .background(Theme.card, in: Theme.shape)
                    .overlay(Theme.shape.strokeBorder(Theme.hairline))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Ask about an element", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .focused($typing)
                .submitLabel(.send)
                .onSubmit(send)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.hairline))
                .accessibilityIdentifier("question")
            Button(action: send) {
                Image(systemName: "arrow.up").font(.headline).foregroundStyle(Theme.onEmber)
                    .frame(width: 48, height: 48).background(Theme.ember, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || assistant.thinking)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .readableWidth()
        .background(Theme.background)
    }

    private func send() {
        let question = draft
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !assistant.thinking else { return }
        draft = ""
        typing = false
        assistant.ask(question)
    }
}

private struct Bubble: View {
    let message: ChatMessage
    let open: (Element) -> Void

    var body: some View {
        if message.author == .user {
            Text(message.text)
                .foregroundStyle(Theme.onEmber)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(Theme.ember, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 50)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text(rich).foregroundStyle(Theme.ink).textSelection(.enabled)
                    .accessibilityIdentifier("answer")
                if !message.streaming, !message.elements.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(message.elements) { element in
                                Button { open(element) } label: {
                                    HStack(spacing: 8) {
                                        SymbolBadge(element: element, size: 34)
                                        Text(element.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                                    }
                                    .padding(5).padding(.trailing, 9)
                                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Open \(element.name)")
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                if !message.streaming {
                    Label(message.usedAppleIntelligence ? "Apple Intelligence. Check important facts." : "From the element library",
                          systemImage: message.usedAppleIntelligence ? "apple.intelligence" : "books.vertical.fill")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
            .card(padding: 16)
            .transition(.move(edge: .leading).combined(with: .opacity))
        }
    }

    /// The model sometimes writes **bold** and *bullets*.
    private var rich: AttributedString {
        (try? AttributedString(markdown: message.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(message.text)
    }
}

/// Shown while an answer is on its way.
private struct ThinkingAtom: View {
    var body: some View {
        HStack(spacing: 10) {
            AtomView(element: ElementLibrary.all[2], interactive: false).frame(width: 52, height: 52)
            Text("Thinking").font(.subheadline).foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Thinking")
    }
}
