import SwiftUI

/// What the table is showing: the colouring mode and its controls.
@MainActor @Observable
final class TableModel {
    enum Mode: String, CaseIterable, Identifiable {
        case families, uses, states, trends, timeline
        var id: Self { self }
        var title: String {
            switch self {
            case .families: "Families"
            case .uses: "Uses"
            case .states: "Heat it up"
            case .trends: "Trends"
            case .timeline: "Discovery"
            }
        }
        var symbol: String {
            switch self {
            case .families: "square.grid.3x3.fill"
            case .uses: "hammer.fill"
            case .states: "thermometer.sun.fill"
            case .trends: "chart.bar.fill"
            case .timeline: "clock.fill"
            }
        }
    }

    struct Look: Equatable {
        var fill: Color
        var ink = Theme.onEmber
        var caption: String?
        var symbol: String?
        var dimmed = false
        var hidden = false
    }

    var mode = Mode.families
    var family: Category?
    var area = UseArea.medicine
    var trend = Trend.electronegativity
    /// 0...1 along `temperature`'s curve, which gives everyday temperatures more room.
    var heat = 0.28
    var year = 2010.0
    private(set) var playing = false
    private var player: Task<Void, Never>?

    static let years = 1650.0...2010.0

    /// °C, from absolute zero to 6,000 °C.
    var temperature: Double { Self.temperature(heat) }
    static func temperature(_ t: Double) -> Double { -273 + 6273 * pow(t, 2.4) }
    static func position(of celsius: Double) -> Double { pow((celsius + 273) / 6273, 1 / 2.4) }

    func look(_ e: Element) -> Look {
        switch mode {
        case .families:
            return Look(fill: e.category.color, dimmed: family != nil && family != e.category)
        case .uses:
            let use = e.uses.first { $0.area == area }
            return Look(fill: use == nil ? e.category.color : Theme.ember, caption: use?.title, dimmed: use == nil)
        case .states:
            guard let phase = e.phase(atCelsius: temperature) else { return Look(fill: Theme.hairline, ink: Theme.ink, caption: "Unknown") }
            return Look(fill: phase.color, caption: phase.rawValue, symbol: phase.symbol)
        case .trends:
            guard let value = trend.value(e) else { return Look(fill: Theme.hairline, ink: Theme.ink, caption: "No data") }
            let range = ElementLibrary.range(trend)
            var t = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            if trend == .density { t = sqrt(t) }    // gases would otherwise flatten the rest
            return Look(fill: Theme.heat(t), ink: t > 0.7 ? .white : Theme.onEmber, caption: trend.text(e))
        case .timeline:
            let known = e.year == 0 || Double(e.year) <= year
            return Look(fill: e.category.color, caption: e.year == 0 ? "Ancient" : String(e.year), hidden: !known)
        }
    }

    func count(_ phase: Phase) -> Int { ElementLibrary.all.count { $0.phase(atCelsius: temperature) == phase } }
    var knownCount: Int { ElementLibrary.all.count { $0.year == 0 || Double($0.year) <= year } }

    /// Plays history from 1650 to today, or heats the table from absolute zero.
    func togglePlay() {
        if playing { return stop() }
        playing = true
        if mode == .timeline, year >= Self.years.upperBound { year = Self.years.lowerBound }
        if mode == .states, heat >= 1 { heat = 0 }
        player = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                guard !Task.isCancelled else { return }
                if mode == .timeline {
                    year = min(year + 0.9, Self.years.upperBound)
                    if year >= Self.years.upperBound { break }
                } else {
                    heat = min(heat + 0.0022, 1)
                    if heat >= 1 { break }
                }
            }
            playing = false
        }
    }

    func stop() {
        player?.cancel()
        playing = false
    }
}
