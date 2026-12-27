import Foundation

/// Answers questions from the app's own element data, with no model and no network.
/// It is the whole assistant on devices without Apple Intelligence, and the source of
/// checked facts for the on-device model on devices that have it.
struct AnswerEngine {
    struct Answer: Equatable {
        var text: String
        var elements: [Element]
        /// False when the question was not understood and `text` is only guidance.
        var matched = true
        /// True for figures, lists, comparisons and safety, which are shown word for word and never rewritten by a model.
        var exact = false
    }

    private let all = ElementLibrary.all
    /// Symbols that are also everyday words. They count only when the question makes it clear.
    private static let wordSymbols: Set<String> = ["He", "I", "In", "As", "At", "Be", "No", "Am", "Os", "Es", "Pa", "Ho", "La", "Po", "Co"]

    func answer(_ question: String, about context: Element? = nil) -> Answer {
        let q = " " + question.lowercased().map { $0.isLetter || $0.isNumber || $0 == "-" ? String($0) : " " }.joined()
            .split(separator: " ").joined(separator: " ") + " "
        let named = mentioned(in: question)

        if has(q, " bomb", "explosive", "weapon", "poison some", "to kill", "make drugs", "meth ") {
            return Answer(text: "I can\u{2019}t help with making anything harmful. I can tell you what an element is, where it is used and how to stay safe around it.", elements: Array(named.prefix(1)), exact: true)
        }
        // "Why", "how" and "explain" want reasons, not a figure.
        let open = has(q, " why ", " how do", " how is", " how are", " how can", "explain", "what would", "what if", "story")
        if named.count > 1 { return exactly(compare(named), unless: open) }
        if named.isEmpty {
            if refersBack(q), let context { return describe(context, q, open: open) }
            if let answer = concept(q) { return answer }
            if let answer = superlative(q) ?? list(q) { return exactly(answer, unless: open) }
            if let answer = related(q) { return answer }
            if let answer = area(q) { return exactly(answer, unless: open) }
        }
        if let element = named.first { return describe(element, q, open: open) }
        return Answer(text: "I can answer questions about the 118 elements. Try \u{201C}What is titanium used for?\u{201D}, \u{201C}Compare gold and silver\u{201D} or \u{201C}Which elements are used in medicine?\u{201D}",
                      elements: [], matched: false)
    }

    private func exactly(_ answer: Answer, unless open: Bool) -> Answer {
        var answer = answer
        answer.exact = !open
        return answer
    }

    // MARK: Finding elements

    func mentioned(in question: String) -> [Element] {
        let words = question.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        var found: [Element] = []
        for (index, word) in words.enumerated() {
            let previous = index > 0 ? words[index - 1].lowercased() : ""
            let cued = ["element", "symbol", "number"].contains(previous) || words.count == 1
            var match = all.first { e in
                ([e.name] + e.aliases).contains { $0.lowercased() == word.lowercased() }
            }
            if match == nil, cued || !Self.wordSymbols.contains(word), word.count <= 2 {
                match = all.first { $0.symbol == word || (cued && $0.symbol.lowercased() == word.lowercased()) }
            }
            if match == nil, cued, let number = Int(word) { match = ElementLibrary.element(number) }
            if let match, !found.contains(match) { found.append(match) }
        }
        // "lead" and "tin" are also ordinary words: "which elements lead to…"
        if found.count > 1, words.contains(where: { $0 == "lead" }), words.contains("to") { found.removeAll { $0.number == 82 } }
        return found
    }

    /// "What about its density?" or just "melting point?" are about the element already being discussed.
    func refersBack(_ q: String) -> Bool {
        let q = " " + q.lowercased().filter { $0.isLetter || $0.isNumber || $0 == " " } + " "
        if has(q, " it ", " its ", " this element ", " that element ") { return true }
        return topic(q) != nil && q.split(separator: " ").count <= 4 && !has(q, "element", "metals", "gases")
    }

    // MARK: One element

    private enum Topic { case uses, melt, boil, density, mass, electrons, discovery, origin, found, safety, state, family, electronegativity, radius, ionization, oxidation, symbol, number, fact }

    private func topic(_ q: String) -> Topic? {
        let table: [(Topic, [String])] = [
            (.melt, ["melt", "freez"]), (.boil, ["boil", "evaporat"]),
            (.electronegativity, ["electronegativ"]), (.ionization, ["ionis", "ioniz"]), (.oxidation, ["oxidation", "valenc", "charge"]),
            (.electrons, ["electron", "shell", "configuration", "orbital"]), (.radius, ["radius", " size ", "how big"]),
            (.safety, ["safe", "danger", "toxic", "poison", "harm", "radioactiv", "hazard", "eat "]),
            (.origin, ["named", "name come", "name mean", "called"]),
            (.discovery, ["discover", " who ", " when ", "history", "first found", "invent"]),
            (.found, ["where", "come from", "comes from", "found in", "mined", "source"]),
            (.uses, [" use", "application", "used", "good for", "everyday", "purpose", "why is it important", "made of", "made with"]),
            (.density, ["dens"]), (.mass, ["mass", "weigh", "heavy"]), (.number, ["atomic number", "proton"]),
            (.symbol, ["symbol"]), (.state, ["state", "solid", "liquid", " gas ", "room temperature"]),
            (.family, ["family", "category", "group", "type of", "kind of", "metal"]),
            (.fact, ["fact", "interesting", "surprise", "fun", "special"]),
        ]
        return table.first { has(q, $0.1) }?.0
    }

    private func describe(_ e: Element, _ q: String, open: Bool) -> Answer {
        let topic = topic(q)
        // Uses and general questions read better in the model's own words. Everything else is a checked fact.
        let exact = !open && topic != nil && topic != .uses && topic != .fact
        func reply(_ text: String) -> Answer { Answer(text: text, elements: [e], exact: exact || (topic == .safety)) }
        func unknown(_ what: String) -> Answer { reply("The \(what) of \(e.name.lowercased()) has not been measured yet.") }
        let name = e.name
        switch topic {
        case .uses:
            let uses = e.uses.map { "• \($0.title): \($0.text)." }.joined(separator: "\n")
            return reply("Where \(name.lowercased()) is used:\n\(uses)")
        case .melt:
            if e.sublimes { return reply("\(name) does not melt at normal pressure. It turns straight into gas at about \(Element.celsius(e.boil!)).") }
            return e.meltText.map { reply("\(name) melts at \($0)\(e.number > 99 ? " (predicted)" : "").") } ?? unknown("melting point")
        case .boil:
            if e.sublimes { return reply("\(name) turns straight from solid to gas at about \(Element.celsius(e.boil!)).") }
            return e.boilText.map { reply("\(name) boils at \($0).") } ?? unknown("boiling point")
        case .density: return e.densityText.map { reply("The density of \(name.lowercased()) is \($0).") } ?? unknown("density")
        case .mass:
            return reply(e.massIsIsotope ? "\(name) has no stable form. Its longest-lived isotope has a mass number of \(Int(e.mass))."
                : "\(name) has an atomic mass of \(e.massText).")
        case .electrons:
            return reply("\(name) has \(e.number) electron\(e.number == 1 ? "" : "s"), arranged in shells of \(e.shells.map(String.init).joined(separator: ", ")). Its configuration is \(e.configText).")
        case .discovery:
            return reply(e.year == 0 ? "\(name) has been known since antiquity, so no single person is credited."
                : "\(name) was discovered in \(e.year == 1250 ? "about 1250" : String(e.year)) by \(e.by). \(e.fact)")
        case .origin: return reply("The name \(name.lowercased()) comes from: \(e.origin).")
        case .found: return reply("Where \(name.lowercased()) is found: \(e.found).")
        case .safety: return reply(e.safety.map { "Safety: \($0)" } ?? "\(name) has no special hazards in everyday use, though dusts and some of its compounds can still be harmful.")
        case .state: return reply("\(name) is a \(e.state.rawValue.lowercased()) at room temperature\(e.predicted ? " (expected, not yet confirmed)" : "").")
        case .family: return reply("\(name) is \(e.category.title.first.map { "aeiouAEIOU".contains($0) } == true ? "an" : "a") \(e.category.title.lowercased()), in \(e.groupText.lowercased()) and period \(e.period). \(e.category.about)")
        case .electronegativity: return e.electronegativity.map { reply("The electronegativity of \(name.lowercased()) is \($0.formatted()) on the Pauling scale.") } ?? unknown("electronegativity")
        case .radius: return e.radius.map { reply("\(name) atoms have a van der Waals radius of \(Int($0)) picometres.") } ?? unknown("atomic radius")
        case .ionization: return e.ionization.map { reply("It takes \($0.formatted()) eV to remove the first electron from \(name.lowercased()).") } ?? unknown("ionisation energy")
        case .oxidation: return e.oxidation.map { reply("Common oxidation states of \(name.lowercased()): \($0).") } ?? unknown("oxidation state")
        case .symbol: return reply("The symbol for \(name.lowercased()) is \(e.symbol). Name origin: \(e.origin).")
        case .number: return reply("\(name) is element number \(e.number), so each atom has \(e.number) proton\(e.number == 1 ? "" : "s").")
        case .fact: return reply(e.fact)
        case nil:
            let uses = e.uses.prefix(3).map(\.lowerTitle).joined(separator: ", ")
            return reply("\(name) (\(e.symbol)) is element \(e.number). \(e.summary)\n\nUsed for: \(uses).\n\n\(e.fact)")
        }
    }

    // MARK: Several elements

    private func compare(_ elements: [Element]) -> Answer {
        let shown = Array(elements.prefix(4))
        let lines = shown.map { e in
            var facts = ["\(e.category.title.lowercased())", "mass \(e.massText)"]
            if let density = e.densityText { facts.append("density \(density)") }
            if let melt = e.meltText, !e.sublimes { facts.append("melts at \(melt)") }
            return "• \(e.name) (\(e.symbol)): \(facts.joined(separator: ", ")). Used for \(e.uses.prefix(2).map(\.lowerTitle).joined(separator: " and "))."
        }
        var text = lines.joined(separator: "\n")
        if shown.count == 2, let a = shown[0].density, let b = shown[1].density {
            let (dense, light) = a > b ? (shown[0], shown[1]) : (shown[1], shown[0])
            let ratio = max(a, b) / min(a, b)
            if ratio >= 1.05, ratio < 100 { text += "\n\n\(dense.name) is \(ratio.formatted(.number.precision(.fractionLength(1)))) times as dense as \(light.name.lowercased())." }
        }
        return Answer(text: text, elements: shown)
    }

    private func superlative(_ q: String) -> Answer? {
        let high = has(q, "highest", "most ", "largest", "biggest", "greatest", "heaviest", "densest", "hottest")
        let low = has(q, "lowest", "least", "smallest", "lightest", "coldest")
        guard high || low else { return nil }
        func pick(_ value: (Element) -> Double?, _ label: String, _ text: (Element) -> String?) -> Answer {
            let ranked = all.filter { value($0) != nil }.sorted { high ? value($0)! > value($1)! : value($0)! < value($1)! }
            let top = Array(ranked.prefix(3))
            let runners = top.dropFirst().map { "\($0.name) (\(text($0) ?? ""))" }.joined(separator: " and ")
            return Answer(text: "\(top[0].name) has the \(high ? "highest" : "lowest") \(label): \(text(top[0]) ?? ""). Next: \(runners).", elements: top)
        }
        if has(q, "melt") { return pick({ $0.sublimes ? nil : $0.melt }, "melting point", { $0.meltText }) }
        if has(q, "boil") { return pick({ $0.sublimes ? nil : $0.boil }, "boiling point", { $0.boilText }) }
        if has(q, "electronegativ") { return pick(\.electronegativity, "electronegativity", { Trend.electronegativity.text($0) }) }
        if has(q, "ionis", "ioniz") { return pick(\.ionization, "ionisation energy", { Trend.ionization.text($0) }) }
        if has(q, "dens") { return pick(\.density, "density", { $0.densityText }) }
        if has(q, "atom", "radius", "size") && has(q, "largest", "biggest", "smallest") { return pick(\.radius, "atomic radius", { Trend.radius.text($0) }) }
        if has(q, "heaviest", "lightest", "mass") { return pick(\.mass, "atomic mass", { $0.massText }) }
        if has(q, "abundant", "common"), high {
            let picks = [1, 8, 26].compactMap(ElementLibrary.element)
            return Answer(text: "Hydrogen is the most abundant element in the universe. Oxygen is the most common in Earth's crust, and iron makes up most of its core.", elements: picks)
        }
        if has(q, "reactive"), high {
            let picks = [9, 55].compactMap(ElementLibrary.element)
            return Answer(text: "Fluorine is the most reactive nonmetal. Among metals you could collect in a jar, caesium is the most reactive and explodes on contact with water.", elements: picks)
        }
        return nil
    }

    private func list(_ q: String) -> Answer? {
        func names(_ elements: [Element], _ intro: String) -> Answer {
            let shown = elements.prefix(12).map(\.name).joined(separator: ", ")
            return Answer(text: "\(intro): \(shown)\(elements.count > 12 ? " and \(elements.count - 12) more" : "").", elements: Array(elements.prefix(12)))
        }
        if has(q, "liquid") { return names(all.filter { $0.phase(atCelsius: 25) == .liquid }, "Liquid at 25 °C. Gallium and caesium melt just above it") }
        if has(q, " gas ", " gases ") && !has(q, "noble") { return names(all.filter { $0.state == .gas }, "Gases at room temperature") }
        if has(q, "radioactive") {
            return Answer(text: "Every element from polonium (84) onwards is radioactive, and so are technetium (43) and promethium (61). Bismuth (83) is too, but only just.",
                          elements: [43, 61, 84, 92].compactMap(ElementLibrary.element))
        }
        if has(q, "ancient", "antiquity", "oldest") { return names(all.filter { $0.year == 0 }, "Known since antiquity") }
        for category in Category.allCases.sorted(by: { $0.title.count > $1.title.count }) where has(q, category.title.lowercased(), category.plural.lowercased()) {
            let members = all.filter { $0.category == category }
            var answer = names(members, category.plural)
            answer.text += " " + category.about
            return answer
        }
        if has(q, "rare earth") {
            return names(all.filter { $0.category == .lanthanide || [21, 39].contains($0.number) }, "The rare earths")
        }
        // "Which elements are used in medicine?" names an area outright.
        if has(q, "element", "metals"), let answer = area(q) { return answer }
        return nil
    }

    private func area(_ q: String) -> Answer? {
        let cues: [(UseArea, [String])] = [
            (.medicine, ["medicin", "medical", "hospital", "doctor", "cancer", "health"]), (.energy, ["battery", "batteries", "energy", "solar", "electricity"]),
            (.electronics, ["electronic", "phone", "computer", "chip", "screen"]), (.transport, [" car", "aircraft", "plane", "transport", "engine"]),
            (.space, ["space", "rocket", "satellite"]), (.home, ["home", "house", "kitchen"]), (.food, ["food", " eat", "nutrition", "drink"]),
            (.farming, ["farm", "fertili", "crop", "plants"]), (.construction, ["construct", "building"]), (.lighting, ["light", "lamp", " led"]),
            (.jewellery, ["jewel", "coin"]), (.art, [" art ", "paint", "firework", "pigment", "colour", "color"]), (.water, ["water"]),
            (.nuclear, ["nuclear", "reactor"]), (.defence, ["defence", "defense", "security"]), (.industry, ["industr", "factory"]), (.science, ["science", "laborator", "laser"]),
        ]
        if let area = cues.first(where: { has(q, $0.1) })?.0 {
            let picks = all.compactMap { e in e.uses.first { $0.area == area }.map { (e, $0) } }
            let lines = picks.prefix(8).map { "• \($0.0.name): \($0.1.lowerTitle)" }.joined(separator: "\n")
            return Answer(text: "\(area.title): \(picks.count) elements. Some examples:\n\(lines)", elements: picks.prefix(8).map(\.0))
        }
        return nil
    }

    /// Finds elements by the words in their own descriptions: "What makes fireworks green?" leads to barium.
    private func related(_ q: String) -> Answer? {
        let words = Set(q.split(separator: " ").map { Self.stem(String($0)) }).subtracting(Self.ignored).filter { $0.count > 2 }
        guard !words.isEmpty else { return nil }
        var hits: [(element: Element, score: Double, line: String)] = []
        let rarity = Dictionary(uniqueKeysWithValues: words.map { word in
            let count = Self.index.count { $0.uses.contains { $0.contains(word) } || $0.other.contains(word) }
            return (word, count == 0 ? 0 : 1 / Double(count).squareRoot())
        })
        for (element, entry) in zip(all, Self.index) {
            func score(_ text: Set<String>) -> Double { words.intersection(text).reduce(0) { $0 + rarity[$1]! } }
            // Matching "green" and "fireworks" beats matching "fireworks" twice, and under half the question is a coincidence.
            let covered = words.intersection(entry.uses.reduce(entry.other) { $0.union($1) }).count
            guard covered > 0, covered * 2 >= words.count else { continue }
            let use = entry.uses.map(score).max() ?? 0
            // Quote the sentence that matched. Uses come first, so they win a tie.
            let lines = element.uses.map { "\($0.title). \($0.text)." } + [element.fact, element.summary, "Found in: \(element.found)."]
            let line = lines.map { ($0, score(Self.words($0))) }.reduce(("", 0)) { $1.1 > $0.1 ? $1 : $0 }.0
            hits.append((element, (use * 1.5 + score(entry.other)) * Double(covered), line))
        }
        hits.sort { $0.score > $1.score }
        guard let top = hits.first, top.score >= 0.5 else { return nil }
        let picks = hits.prefix(5).filter { $0.score >= top.score * 0.6 }
        return Answer(text: picks.map { "• \($0.element.name): \($0.line)" }.joined(separator: "\n"), elements: picks.map(\.element))
    }

    private struct Entry { let uses: [Set<String>]; let other: Set<String> }
    private static let index: [Entry] = ElementLibrary.all.map { e in
        Entry(uses: e.uses.map { words($0.title + " " + $0.text) }, other: words(e.summary + " " + e.fact + " " + e.found))
    }
    private static let ignored: Set<String> = Set("the and are for what which who how why does make made used use can you tell about element with from that this have has into not inside most good give would without like when where was were its between there their part thing something work mean capital best more than need keep".split(separator: " ").map { stem(String($0)) })

    private static func words(_ text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter && !$0.isNumber }.map { stem(String($0)) })
    }
    static func stem(_ word: String) -> String {
        if word.count > 4, word.hasSuffix("ies") { return word.dropLast(3) + "y" }
        if word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss") { return String(word.dropLast()) }
        return word
    }

    private func concept(_ q: String) -> Answer? {
        if has(q, "periodic table", "mendeleev") {
            return Answer(text: "The periodic table lists the elements by atomic number, the count of protons in the nucleus. Elements in the same column have similar outer electrons, so they behave alike. Dmitri Mendeleev published his version in 1869 and left gaps for elements nobody had found yet.",
                          elements: [101, 32, 21].compactMap(ElementLibrary.element))
        }
        if has(q, "how many element") { return Answer(text: "There are 118 confirmed elements. About 94 occur in nature, some only as traces, and the rest are made in laboratories.", elements: [118].compactMap(ElementLibrary.element)) }
        if has(q, "electronegativ"), !has(q, "highest", "lowest", "most ", "least") { return Answer(text: Trend.electronegativity.about + " Fluorine is the highest at 3.98.", elements: [9].compactMap(ElementLibrary.element)) }
        if has(q, "isotope") { return Answer(text: "Isotopes are atoms of the same element with different numbers of neutrons. Carbon-12 and carbon-14 are both carbon, but carbon-14 is radioactive and is used to date old remains.", elements: [6].compactMap(ElementLibrary.element)) }
        return nil
    }

    private func has(_ q: String, _ keys: String...) -> Bool { has(q, keys) }
    private func has(_ q: String, _ keys: [String]) -> Bool { keys.contains { q.contains($0) } }
}
