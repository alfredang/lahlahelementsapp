import Foundation
import Observation
import OSLog
#if canImport(FoundationModels)
import FoundationModels
#endif

struct ChatMessage: Identifiable, Equatable {
    enum Author { case user, assistant }
    let id = UUID()
    let author: Author
    var text: String
    var elements: [Element] = []
    var usedAppleIntelligence = false
    var streaming = false
}

/// The Ask screen's conversation. On devices with Apple Intelligence the on-device model writes the
/// answer from facts looked up in the element library. Everywhere else, and whenever the model
/// cannot answer, the library answers by itself. Nothing leaves the device.
@MainActor @Observable
final class ElementAssistant {
    enum Intelligence: Equatable {
        case ready, off, preparing, unsupported

        var note: String {
            switch self {
            case .ready: "Apple Intelligence, on this device"
            case .off: "Turn on Apple Intelligence in Settings for fuller answers"
            case .preparing: "Apple Intelligence is still downloading"
            case .unsupported: "Answers from the built-in element library"
            }
        }
    }

    private(set) var messages: [ChatMessage] = []
    private(set) var thinking = false
    /// The element the conversation is about, so "What about its density?" works.
    private(set) var subject: Element?

    private static let log = Logger(subsystem: "LahLahElements", category: "assistant")
    private let engine = AnswerEngine()
    private var task: Task<Void, Never>?
    private var turn = 0

    var intelligence: Intelligence {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return .ready
            case .unavailable(.appleIntelligenceNotEnabled): return .off
            case .unavailable(.modelNotReady): return .preparing
            case .unavailable: return .unsupported
            }
        }
        #endif
        return .unsupported
    }

    func ask(_ question: String, about element: Element? = nil) {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !thinking else { return }
        if let element { subject = element }
        messages.append(ChatMessage(author: .user, text: question))
        thinking = true
        turn += 1
        let current = turn

        let facts = engine.answer(question, about: subject)
        if facts.matched { subject = facts.elements.count == 1 ? facts.elements.first : nil }
        // Earlier turns help only when the question leans on them. Otherwise they leak into the answer.
        let earlier = engine.refersBack(question) ? lastExchange : nil

        task = Task {
            let useModel = intelligence == .ready && !facts.exact
            var written = false
            if useModel { written = await generate(question, facts: facts, earlier: earlier) }
            // The model can miss its first call while it loads, so try once more before falling back.
            if useModel, !written, !Task.isCancelled { written = await generate(question, facts: facts, earlier: nil) }
            if !written {
                if !useModel { try? await Task.sleep(for: .milliseconds(350)) }
                guard !Task.isCancelled else { return }
                messages.append(ChatMessage(author: .assistant, text: facts.text, elements: facts.elements))
            }
            if current == turn { thinking = false }
        }
    }

    /// Drops a sentence cut off by the length limit.
    static func tidy(_ text: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = text.last, !".!?)\"\u{201D}*。！？".contains(last), let end = text.lastIndex(where: { ".!?。！？".contains($0) }) else { return text }
        return String(text[...end])
    }

    /// Loads the model before the first question, so the first answer starts sooner.
    func prepare() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), intelligence == .ready { LanguageModelSession().prewarm() }
        #endif
    }

    func clear() {
        task?.cancel()
        turn += 1
        messages = []
        subject = nil
        thinking = false
    }

    private var lastExchange: String? {
        guard let answer = messages.last(where: { $0.author == .assistant }),
              let asked = messages.dropLast().last(where: { $0.author == .user }) else { return nil }
        return "User: \(asked.text)\nGuide: \(answer.text.prefix(300))"
    }

    /// Streams the model's answer into a new message. False means nothing usable was produced.
    private func generate(_ question: String, facts: AnswerEngine.Answer, earlier: String?) async -> Bool {
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *) else { return false }
        let session = LanguageModelSession(tools: [ElementLookup()], instructions: """
            You are the friendly chemistry guide inside LahLah Elements, a periodic table app for curious people of all ages.
            Answer the question directly in 2 to 4 short sentences of plain English. No headings and no long lists.
            Build the answer on the FACTS, which come from the app's checked data. Take every number from them and never contradict them.
            If you need facts about another element, call lookUpElement. If you are not sure, say so instead of guessing.
            You only talk about chemical elements, materials and how they are used. If the question is about anything else, reply only: "I can only help with the elements. Try asking what one is used for."
            """)
        var prompt = earlier.map { "EARLIER:\n\($0)\n\n" } ?? ""
        if facts.matched {
            prompt += "FACTS:\n" + (facts.elements.count == 1 ? ElementLookup.sheet(facts.elements[0]) : facts.text) + "\n\n"
        }
        prompt += "QUESTION: \(question)"

        var message = ChatMessage(author: .assistant, text: "", elements: facts.elements, usedAppleIntelligence: true, streaming: true)
        do {
            for try await partial in session.streamResponse(to: prompt, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 260)) {
                guard !Task.isCancelled else { return true }
                message.text = partial.content
                if let index = messages.firstIndex(where: { $0.id == message.id }) { messages[index] = message }
                else if !message.text.isEmpty { messages.append(message) }
            }
            guard let index = messages.firstIndex(where: { $0.id == message.id }) else { return false }
            messages[index].streaming = false
            messages[index].text = Self.tidy(message.text)
            if messages[index].elements.isEmpty { messages[index].elements = Array(engine.mentioned(in: message.text).prefix(4)) }
            return true
        } catch {
            // Busy, guarded or unsupported language: drop the half answer and let the library reply.
            Self.log.error("On-device model failed: \(String(describing: error), privacy: .public)")
            messages.removeAll { $0.id == message.id }
            return false
        }
        #else
        return false
        #endif
    }
}

#if canImport(FoundationModels)
/// Lets the on-device model read the app's data sheet for any element it wants to talk about.
@available(iOS 26.0, *)
struct ElementLookup: Tool {
    let name = "lookUpElement"
    let description = "Returns checked facts about one chemical element: properties, uses, history and safety."

    @Generable
    struct Arguments {
        @Guide(description: "The element's English name, for example Titanium")
        var name: String
    }

    func call(arguments: Arguments) async throws -> String {
        guard let element = ElementLibrary.element(named: arguments.name) ?? ElementLibrary.search(arguments.name).first
        else { return "No element matches \(arguments.name)." }
        return Self.sheet(element)
    }

    static func sheet(_ e: Element) -> String {
        var lines = ["\(e.name) (\(e.symbol)) is element \(e.number), one of the \(e.category.plural.lowercased()): \(e.category.about)", e.summary,
                     "\(e.state.rawValue) at room temperature. Electrons per shell: \(e.shells.map(String.init).joined(separator: ", "))."]
        if let melt = e.meltText { lines.append("Melting point: \(melt).") }
        if let boil = e.boilText { lines.append("Boiling point: \(boil).") }
        if let density = e.densityText { lines.append("Density: \(density).") }
        lines.append("Uses: " + e.uses.map { "\($0.title): \($0.text)" }.joined(separator: "; ") + ".")
        lines.append("Found in: \(e.found). \(e.fact)")
        if let safety = e.safety { lines.append("Safety: \(safety)") }
        return lines.joined(separator: "\n")
    }
}
#endif
