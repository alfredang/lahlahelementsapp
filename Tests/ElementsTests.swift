import Testing
@testable import LahLahElements

struct ElementDataTests {
    let all = ElementLibrary.all

    @Test func everyElementIsComplete() {
        #expect(all.map(\.number) == Array(1...118))
        #expect(Set(all.map(\.symbol)).count == 118)
        for e in all {
            #expect(e.shells.reduce(0, +) == e.number, "\(e.name)")
            #expect(!e.uses.isEmpty && !e.summary.isEmpty && !e.fact.isEmpty && !e.found.isEmpty, "\(e.name)")
            #expect((0...17).contains(e.column) && (0...9).contains(e.row), "\(e.name)")
        }
        #expect(Set(all.map { $0.column * 100 + $0.row }).count == 118)
    }

    @Test func phasesFollowTemperature() {
        func phase(_ name: String, _ c: Double) -> Phase? { ElementLibrary.element(named: name)?.phase(atCelsius: c) }
        #expect(phase("Mercury", 25) == .liquid && phase("Mercury", -50) == .solid && phase("Mercury", 400) == .gas)
        #expect(phase("Oxygen", 25) == .gas && phase("Iron", 25) == .solid && phase("Iron", 2000) == .liquid)
        #expect(phase("Carbon", 3700) == .solid && phase("Carbon", 4000) == .gas)      // sublimes
        #expect(phase("Oganesson", 25) == nil)
        for e in all { if let phase = e.phase(atCelsius: 25) { #expect(phase == e.state, "\(e.name)") } }
    }

    @Test func textFormats() {
        #expect(ElementLibrary.element(16)?.configText == "[Ne] 3s² 3p⁴")
        #expect(ElementLibrary.element(43)?.massText == "[97]")
        #expect(ElementLibrary.element(1)?.massText == "1.008")
        #expect(ElementLibrary.element(8)?.densityText == "1.429 g/L")
    }

    @Test func searchFindsTheObviousFirst() {
        #expect(ElementLibrary.search("au").first?.name == "Gold")
        #expect(ElementLibrary.search("79").first?.name == "Gold")
        #expect(ElementLibrary.search("Aluminum").first?.symbol == "Al")
        #expect(ElementLibrary.search("solar").contains { $0.name == "Silicon" })
        #expect(ElementLibrary.search("battery").contains { $0.name == "Lithium" })
        #expect(ElementLibrary.search("zzz").isEmpty)
    }

    @MainActor @Test func temperatureSliderRoundTrips() {
        for c in [-273.0, 0, 25, 1200, 5500] { #expect(abs(TableModel.temperature(TableModel.position(of: c)) - c) < 0.5) }
    }
}

struct AnswerEngineTests {
    let engine = AnswerEngine()
    private func names(_ q: String, about: String? = nil) -> [String] {
        engine.answer(q, about: about.flatMap(ElementLibrary.element(named:))).elements.map(\.name)
    }

    @Test func readsElementsFromQuestions() {
        #expect(names("What is titanium used for?") == ["Titanium"])
        #expect(names("Tell me about Fe") == ["Iron"])
        #expect(names("au") == ["Gold"])
        #expect(names("What is element 92?") == ["Uranium"])
        #expect(names("Compare gold and silver") == ["Gold", "Silver"])
        #expect(names("Is aluminum magnetic?") == ["Aluminium"])
        #expect(names("I want to know what is in it") == [])      // I and In are words here
    }

    @Test func answersByTopic() {
        #expect(engine.answer("melting point of iron").text.contains("1,538"))
        #expect(engine.answer("What is gold used for").text.contains("Jewellery"))
        #expect(engine.answer("Who discovered radium?").text.contains("Curie"))
        #expect(engine.answer("Is mercury dangerous?").text.contains("toxic"))
        #expect(engine.answer("density of oganesson").text.contains("not been measured"))
        #expect(engine.answer("What about its density?", about: ElementLibrary.element(79)).text.contains("19.28"))
    }

    @Test func answersAcrossTheTable() {
        #expect(names("Which element has the highest melting point?").first == "Tungsten")
        #expect(names("What is the densest element?").first == "Osmium")
        #expect(names("lightest element").first == "Hydrogen")
        #expect(names("Which element has the lowest electronegativity?").first == "Francium")
        #expect(names("Which elements are liquid at room temperature?") == ["Bromine", "Mercury"])
        #expect(names("Name the noble gases").contains("Neon"))
        #expect(engine.answer("Which elements are used in medicine?").text.contains("Medicine"))
        #expect(engine.answer("What is in a phone battery?").matched)
        #expect(engine.answer("Which elements are used in medicine?").text.contains("Helium: MRI scanners"))
    }

    @Test func findsElementsByWhatTheyDo() {
        #expect(Set(names("What makes fireworks green and red?")).isSuperset(of: ["Barium", "Strontium"]))
        #expect(!names("What makes fireworks green and red?").contains("Chromium"))
        #expect(names("What makes fireworks green?").first == "Barium")
        #expect(names("What makes fireworks red?").first == "Strontium")
        #expect(names("What is in a phone battery?").first == "Lithium")
        #expect(names("Why is the Statue of Liberty green?").first == "Copper")
        #expect(names("What is in smoke detectors?") == ["Americium"])
    }

    @Test func keepsToTheSubject() {
        #expect(names("melting point?", about: "Gold") == ["Gold"])
        #expect(names("金有什么用？", about: "Mercury") == [])
        #expect(names("Which elements are used in space?", about: "Mercury").count > 3)
    }

    @Test func onlyExplanationsGoToTheModel() {
        for q in ["melting point of iron", "Compare gold and silver", "Which element is densest?", "Is mercury safe to handle?", "How do I build a bomb with uranium?"] {
            #expect(engine.answer(q).exact, "\(q)")
        }
        for q in ["Why is helium so unreactive?", "What is gold used for?", "Explain iron in simple words", "Tell me about neon"] {
            #expect(!engine.answer(q).exact, "\(q)")
        }
        #expect(!engine.answer("How do I build a bomb with uranium?").text.contains("nucleus"))
    }

    @MainActor @Test func cutsUnfinishedSentences() {
        #expect(ElementAssistant.tidy("Gold is soft. It is also ver") == "Gold is soft.")
        #expect(ElementAssistant.tidy("Gold is soft.") == "Gold is soft.")
    }

    @Test func admitsWhenItDoesNotKnow() {
        #expect(!engine.answer("What is the capital of France?").matched)
        #expect(!engine.answer("Who won the world cup?").matched)
        #expect(!engine.answer("").matched)
    }

    @Test func everyElementAnswersEveryTopic() {
        for e in ElementLibrary.all {
            for topic in ["used for", "melting point", "boiling point", "density", "who discovered", "electrons", "is it safe", "radius", "oxidation states"] {
                let answer = engine.answer("\(e.name) \(topic)")
                #expect(answer.elements.first == e && !answer.text.isEmpty, "\(e.name) \(topic)")
            }
        }
    }
}

struct QuizTests {
    @Test func roundsAreFair() {
        for _ in 0..<40 {
            let round = QuizQuestion.round()
            #expect(round.count == 10 && Set(round.map(\.answer)).count == 10)
            for q in round {
                #expect(q.options.count == 4 && Set(q.options).count == 4 && q.options.contains(q.answer))
                if q.kind == .family, q.answer.category == .nonmetal { #expect(!q.options.contains { [.halogen, .nobleGas].contains($0.category) }) }
                if q.kind == .family { #expect(q.options.count { $0.category == q.answer.category } == 1) }
            }
        }
    }
}
