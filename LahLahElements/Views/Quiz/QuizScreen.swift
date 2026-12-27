import SwiftUI

struct QuizQuestion: Equatable {
    enum Kind: CaseIterable { case symbol, name, use, atom, family }

    let kind: Kind
    let prompt: String
    let detail: String?
    let answer: Element
    let options: [Element]
    func label(_ e: Element) -> String { kind == .symbol ? e.symbol : e.name }

    /// Ten questions with no repeated answers.
    static func round() -> [QuizQuestion] {
        var kinds = (Kind.allCases + Kind.allCases).shuffled()
        return ElementLibrary.all.prefix(94).filter { $0.uses.count > 2 }.shuffled().prefix(10).map { make($0, kinds.removeFirst()) }
    }

    static func make(_ e: Element, _ kind: Kind) -> QuizQuestion {
        let use = e.uses.randomElement()!
        // A use that names its element would give the answer away.
        let spoils = (use.title + use.text).lowercased().contains(e.name.lowercased().prefix(5))
        let kind = kind == .use && spoils ? .name : kind
        let pool = ElementLibrary.all.prefix(94).filter { other in
            guard other != e else { return false }
            switch kind {
            // Halogens and noble gases are nonmetals too, so they cannot be wrong answers for that family.
            case .family: return other.category != e.category && !(e.category == .nonmetal && [.halogen, .nobleGas].contains(other.category))
            case .use: return !other.uses.contains { $0.title == use.title }
            default: return true
            }
        }
        // Neighbours make the best wrong answers.
        let near = pool.sorted { abs($0.number - e.number) < abs($1.number - e.number) }.prefix(12).shuffled().prefix(3)
        let options = ([e] + near).shuffled()
        switch kind {
        case .symbol: return .init(kind: kind, prompt: "What is the symbol for \(e.name.lowercased())?", detail: nil, answer: e, options: options)
        case .name: return .init(kind: kind, prompt: "Which element is \(e.symbol)?", detail: nil, answer: e, options: options)
        case .use: return .init(kind: kind, prompt: "Which element does this job?", detail: "\(use.title): \(use.text)", answer: e, options: options)
        case .atom: return .init(kind: kind, prompt: "Whose atom is this?", detail: "Electrons per shell: \(e.shells.map(String.init).joined(separator: ", "))", answer: e, options: options)
        case .family: return .init(kind: kind, prompt: "Which of these belongs to the \(e.category.plural.lowercased())?", detail: nil, answer: e, options: options)
        }
    }
}

struct QuizScreen: View {
    @Environment(AppRouter.self) private var router
    @AppStorage("quiz.best") private var best = 0
    @State private var questions: [QuizQuestion] = []
    @State private var index = 0
    @State private var score = 0
    @State private var streak = 0
    @State private var picked: Element?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if questions.isEmpty { start }
                    else if index < questions.count { round(questions[index]) }
                    else { finish }
                }
                .padding(16)
                .readableWidth(620)
            }
            .background(Theme.background)
            .navigationTitle("Quiz")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sensoryFeedback(trigger: picked) { _, new in
            guard let new, index < questions.count else { return nil }
            return new == questions[index].answer ? .success : .error
        }
    }

    private var start: some View {
        VStack(spacing: 18) {
            AtomView(element: ElementLibrary.all[25]).frame(height: 280)
            Text("How well do you know the elements?").font(.title.bold()).multilineTextAlignment(.center).foregroundStyle(Theme.ink)
            Text(best > 0 ? "Ten questions. Your best score is \(best)." : "Ten questions on symbols, uses, families and atoms.")
                .foregroundStyle(Theme.muted)
            Button("Start quiz", action: begin).buttonStyle(EmberButtonStyle())
        }
        .padding(.vertical, 20)
    }

    private func round(_ question: QuizQuestion) -> some View {
        VStack(spacing: 18) {
            HStack {
                Text("Question \(index + 1) of \(questions.count)")
                Spacer()
                if streak > 1 { Label("\(streak) in a row", systemImage: "flame.fill").foregroundStyle(Theme.accent).transition(.scale) }
                Text("Score \(score)").monospacedDigit()
            }
            .font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
            ProgressView(value: Double(index + (picked == nil ? 0 : 1)), total: Double(questions.count)).tint(Theme.ember)

            VStack(spacing: 14) {
                if question.kind == .atom { AtomView(element: question.answer).frame(height: 220) }
                Text(question.prompt).font(.title2.bold()).multilineTextAlignment(.center).foregroundStyle(Theme.ink)
                if let detail = question.detail { Text(detail).multilineTextAlignment(.center).foregroundStyle(Theme.muted) }
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .card()

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(question.options) { option in choice(option, question) }
            }

            if picked != nil {
                VStack(alignment: .leading, spacing: 10) {
                    Text(picked == question.answer ? "Correct!" : "It is \(question.answer.name.lowercased()).").font(.headline).foregroundStyle(Theme.ink)
                    Text(question.answer.fact).font(.subheadline).foregroundStyle(Theme.muted)
                    Button(index + 1 < questions.count ? "Next question" : "See my score", action: advance).buttonStyle(EmberButtonStyle())
                }
                .card()
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .id(index)
        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))
    }

    private func choice(_ option: Element, _ question: QuizQuestion) -> some View {
        let revealed = picked != nil, right = option == question.answer
        let fill: Color = !revealed ? Theme.card : right ? Color(hex: 0x9CCB72) : option == picked ? Color(hex: 0xF3A6AE) : Theme.card
        return Button { pick(option, question) } label: {
            HStack(spacing: 6) {
                if revealed, right { Image(systemName: "checkmark.circle.fill") }
                if revealed, !right, option == picked { Image(systemName: "xmark.circle.fill") }
                Text(question.label(option)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(revealed && (right || option == picked) ? Theme.onEmber : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(fill, in: Theme.shape)
            .overlay(Theme.shape.strokeBorder(Theme.hairline))
            .scaleEffect(revealed && right ? 1.03 : 1)
        }
        .buttonStyle(.plain)
        .disabled(revealed)
        .accessibilityIdentifier("option")
    }

    private var finish: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle().stroke(Theme.hairline, lineWidth: 18)
                Circle().trim(from: 0, to: Double(score) / Double(questions.count))
                    .stroke(Theme.ember, style: StrokeStyle(lineWidth: 18, lineCap: .round)).rotationEffect(.degrees(-90))
                VStack { Text("\(score)").font(.system(size: 72, weight: .bold)); Text("out of \(questions.count)").foregroundStyle(Theme.muted) }
            }
            .frame(width: 220, height: 220).padding(.top, 24)
            Text(score >= 8 ? "Brilliant work!" : score >= 5 ? "Nice going!" : "Every element is new once.").font(.title.bold()).foregroundStyle(Theme.ink)
            Text("Best score: \(best)").foregroundStyle(Theme.muted)
            Button("Play again", action: begin).buttonStyle(EmberButtonStyle())
            Button("Back to the table") { questions = []; router.tab = .table }.frame(minHeight: 44)
        }
        .overlay { if score >= 5 { Confetti().allowsHitTesting(false) } }
    }

    private func begin() { withAnimation(.smooth) { questions = QuizQuestion.round(); index = 0; score = 0; streak = 0; picked = nil } }

    private func pick(_ option: Element, _ question: QuizQuestion) {
        withAnimation(.spring(duration: 0.4, bounce: 0.35)) {
            picked = option
            if option == question.answer { score += 1; streak += 1 } else { streak = 0 }
        }
    }

    private func advance() {
        withAnimation(.smooth(duration: 0.4)) {
            picked = nil
            index += 1
            if index == questions.count { best = max(best, score) }
        }
    }
}

/// Element-coloured dots raining down once.
private struct Confetti: View {
    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSince(start)
                Canvas { context, size in
                    guard t < 5 else { return }
                    for index in 0..<70 {
                        let seed = Double(index), speed = 130 + (seed * 37).truncatingRemainder(dividingBy: 160)
                        let x = (seed * 0.618).truncatingRemainder(dividingBy: 1) * size.width + sin(t * 2 + seed) * 16
                        let y = -30 - (seed * 13).truncatingRemainder(dividingBy: 200) + t * speed
                        let r = 4 + seed.truncatingRemainder(dividingBy: 4)
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                                     with: .color(Category.allCases[index % 10].color.opacity(max(0, 1 - t / 5))))
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}
