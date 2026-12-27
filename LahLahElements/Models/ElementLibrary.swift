import Foundation

/// The 118 elements, loaded once from the bundle, with the look-ups the screens and Siri share.
enum ElementLibrary {
    static let all: [Element] = {
        guard let url = Bundle.main.url(forResource: "elements", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let elements = try? JSONDecoder().decode([Element].self, from: data)
        else { fatalError("elements.json is missing or damaged") }
        return elements
    }()

    static func element(_ number: Int) -> Element? {
        (1...all.count).contains(number) ? all[number - 1] : nil
    }

    static func element(named name: String) -> Element? {
        all.first { ([$0.name] + $0.aliases).contains { $0.caseInsensitiveCompare(name) == .orderedSame } }
    }

    /// Search by name, symbol, number, family or use. The closest matches come first.
    static func search(_ text: String) -> [Element] {
        let query = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return all }
        // "battery" should also find "batteries".
        let stem = query.count > 4 && query.hasSuffix("y") ? String(query.dropLast()) : query
        func rank(_ e: Element) -> Int? {
            let names = ([e.name] + e.aliases).map { $0.lowercased() }
            if e.symbol.lowercased() == query || String(e.number) == query || names.contains(query) { return 0 }
            if names.contains(where: { $0.hasPrefix(query) }) { return 1 }
            guard query.count > 2 else { return nil }
            if names.contains(where: { $0.contains(query) }) { return 2 }
            if e.category.title.lowercased().contains(query) { return 3 }
            if e.uses.contains(where: { ($0.title + " " + $0.text + " " + $0.area.title).lowercased().contains(stem) }) { return 4 }
            return nil
        }
        return all.compactMap { e in rank(e).map { ($0, e) } }
            .sorted { ($0.0, $0.1.number) < ($1.0, $1.1.number) }
            .map(\.1)
    }

    /// Lowest and highest value of a trend, for the heat map.
    static func range(_ trend: Trend) -> ClosedRange<Double> {
        let values = all.compactMap(trend.value)
        return (values.min() ?? 0)...(values.max() ?? 1)
    }

    /// The same element for everyone on a given day, stepping through the table in a mixed order.
    static func ofTheDay(_ date: Date = .now) -> Element {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return all[(day * 37) % 98]     // the first 98 have the most to show
    }
}
