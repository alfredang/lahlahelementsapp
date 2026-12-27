import SwiftUI

/// One element, decoded from `elements.json` (built by `scripts/build_elements.py`).
struct Element: Codable, Identifiable, Hashable, Sendable {
    struct Use: Codable, Hashable, Sendable {
        let area: UseArea
        let title: String
        let text: String
        /// The title inside a sentence: "steel", but still "MRI scanners" and "X-ray tubes".
        var lowerTitle: String { title.dropFirst().first?.isLowercase == true ? title.prefix(1).lowercased() + title.dropFirst() : title }
    }

    let number: Int
    let symbol: String
    let name: String
    let aliases: [String]
    let mass: Double
    /// True when no stable isotope exists, so `mass` is the mass number of the longest-lived one.
    let massIsIsotope: Bool
    let category: Category
    let group: Int?
    let period: Int
    let block: String
    let column: Int
    let row: Int
    let config: String
    let shells: [Int]
    /// True when some properties are predicted rather than measured.
    let predicted: Bool
    let electronegativity: Double?
    let radius: Double?
    let ionization: Double?
    let affinity: Double?
    let oxidation: String?
    let state: Phase
    let melt: Double?
    let boil: Double?
    let sublimes: Bool
    let density: Double?
    /// 0 when the element has been known since antiquity.
    let year: Int
    let by: String
    let origin: String
    let uses: [Use]
    let safety: String?
    let summary: String
    let found: String
    let fact: String

    var id: Int { number }

    static func == (a: Element, b: Element) -> Bool { a.number == b.number }
    func hash(into hasher: inout Hasher) { hasher.combine(number) }

    /// The state at a temperature in °C and normal pressure, or nil when it is not known.
    func phase(atCelsius celsius: Double) -> Phase? {
        let kelvin = celsius + 273.15
        if sublimes { return boil.map { kelvin < $0 ? .solid : .gas } }
        if let boil, kelvin >= boil { return .gas }
        guard let melt else { return nil }
        if kelvin < melt { return .solid }
        return boil == nil ? nil : .liquid
    }

    // MARK: Text

    var massText: String {
        massIsIsotope ? "[\(Int(mass))]" : mass.formatted(.number.precision(.fractionLength(0...4)).grouping(.never))
    }
    var yearText: String { year == 0 ? "Antiquity" : year == 1250 ? "About 1250" : String(year) }
    var meltText: String? { sublimes ? "Turns straight to gas" : melt.map(Self.celsius) }
    var boilText: String? { boil.map { Self.celsius($0) + (sublimes ? " (sublimes)" : "") } }
    var densityText: String? {
        guard let density else { return nil }
        // Gases are far below 1 g/cm³, so they read better per litre.
        return density < 0.02 ? "\((density * 1000).formatted(.number.precision(.significantDigits(1...4)))) g/L"
            : "\(density.formatted(.number.precision(.significantDigits(1...4)))) g/cm³"
    }
    var groupText: String {
        if let group { return "Group \(group)" }
        return category == .lanthanide ? "Lanthanide row" : "Actinide row"
    }
    /// The electron configuration with superscript counts, e.g. [Ne] 3s² 3p⁴.
    var configText: String {
        let digits = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        var out = "", afterLetter = false
        for ch in config {
            if "spdf".contains(ch), out.last?.isNumber == true { afterLetter = true; out.append(ch) }
            else if afterLetter, let digit = ch.wholeNumberValue { out.append(digits[digit]) }
            else { afterLetter = false; out.append(ch); if ch == "]" { out.append(" ") } }
        }
        return out
    }

    static func celsius(_ kelvin: Double) -> String {
        let value = kelvin - 273.15
        return "\(value.formatted(.number.precision(.fractionLength(abs(value) < 100 ? 0...1 : 0...0)))) °C"
    }
}

enum Phase: String, Codable, CaseIterable, Sendable {
    case solid = "Solid", liquid = "Liquid", gas = "Gas"

    var symbol: String {
        switch self {
        case .solid: "cube.fill"
        case .liquid: "drop.fill"
        case .gas: "cloud.fill"
        }
    }
    var color: Color {
        switch self {
        case .solid: Color(hex: 0xDCC79E)
        case .liquid: Color(hex: 0x5FB4D9)
        case .gas: Color(hex: 0xB3A2EA)
        }
    }
}

/// The families of the table. Every colour carries dark ink text in light and dark.
enum Category: String, Codable, CaseIterable, Identifiable, Sendable {
    case alkali, alkalineEarth, transition, postTransition, metalloid
    case nonmetal, halogen, nobleGas, lanthanide, actinide

    var id: Self { self }

    var title: String {
        switch self {
        case .alkali: "Alkali metal"
        case .alkalineEarth: "Alkaline earth metal"
        case .transition: "Transition metal"
        case .postTransition: "Post-transition metal"
        case .metalloid: "Metalloid"
        case .nonmetal: "Nonmetal"
        case .halogen: "Halogen"
        case .nobleGas: "Noble gas"
        case .lanthanide: "Lanthanide"
        case .actinide: "Actinide"
        }
    }
    var plural: String { self == .nobleGas ? "Noble gases" : title + "s" }

    var color: Color {
        switch self {
        case .alkali: Color(hex: 0xEE8350)
        case .alkalineEarth: Color(hex: 0xF4B95F)
        case .transition: Color(hex: 0xE2CBA4)
        case .postTransition: Color(hex: 0xB4C6A4)
        case .metalloid: Color(hex: 0x7CC3B0)
        case .nonmetal: Color(hex: 0x9CCB72)
        case .halogen: Color(hex: 0x74BFE0)
        case .nobleGas: Color(hex: 0xB3A2EA)
        case .lanthanide: Color(hex: 0xF3A6AE)
        case .actinide: Color(hex: 0xDE8FB8)
        }
    }

    var about: String {
        switch self {
        case .alkali: "Soft, very reactive metals that give up one electron easily."
        case .alkalineEarth: "Reactive metals that give up two electrons."
        case .transition: "Strong, dense metals, many with colourful compounds."
        case .postTransition: "Softer metals with lower melting points."
        case .metalloid: "In between metals and nonmetals. Many are semiconductors."
        case .nonmetal: "The building blocks of life and air."
        case .halogen: "Very reactive elements that form salts with metals."
        case .nobleGas: "Gases with full outer shells that rarely react."
        case .lanthanide: "Rare earth metals behind magnets, lasers and screens."
        case .actinide: "Heavy, radioactive metals, including nuclear fuels."
        }
    }
}

/// Where an element is put to work. Every application in the data belongs to one area.
enum UseArea: String, Codable, CaseIterable, Identifiable, Sendable {
    case medicine, energy, electronics, transport, space, home, food, farming, construction
    case industry, lighting, jewellery, art, water, science, nuclear, defence

    var id: Self { self }

    var title: String {
        switch self {
        case .home: "At home"
        case .art: "Art and colour"
        case .jewellery: "Jewellery and coins"
        case .defence: "Security and defence"
        case .water: "Water treatment"
        default: rawValue.capitalized
        }
    }
    var symbol: String {
        switch self {
        case .medicine: "cross.case.fill"
        case .energy: "bolt.fill"
        case .electronics: "cpu.fill"
        case .transport: "car.fill"
        case .space: "moon.stars.fill"
        case .home: "house.fill"
        case .food: "fork.knife"
        case .farming: "leaf.fill"
        case .construction: "building.2.fill"
        case .industry: "gearshape.2.fill"
        case .lighting: "lightbulb.fill"
        case .jewellery: "sparkles"
        case .art: "paintpalette.fill"
        case .water: "drop.fill"
        case .science: "flask.fill"
        case .nuclear: "atom"
        case .defence: "shield.fill"
        }
    }
}

/// Numeric properties the table can colour itself by.
enum Trend: String, CaseIterable, Identifiable, Sendable {
    case electronegativity, radius, ionization, density, melt

    var id: Self { self }

    var title: String {
        switch self {
        case .electronegativity: "Electronegativity"
        case .radius: "Atomic size"
        case .ionization: "Ionisation energy"
        case .density: "Density"
        case .melt: "Melting point"
        }
    }
    var about: String {
        switch self {
        case .electronegativity: "How strongly an atom pulls shared electrons. It grows towards the top right."
        case .radius: "Atoms shrink across a row and grow down a column."
        case .ionization: "The energy needed to remove one electron. Noble gases hold on tightest."
        case .density: "Mass packed into each cubic centimetre. The peak is around osmium."
        case .melt: "Metals in the middle of the table hold together the longest."
        }
    }

    func value(_ e: Element) -> Double? {
        switch self {
        case .electronegativity: e.electronegativity
        case .radius: e.radius
        case .ionization: e.ionization
        case .density: e.density
        case .melt: e.melt
        }
    }
    func text(_ e: Element) -> String? {
        guard let value = value(e) else { return nil }
        switch self {
        case .electronegativity: return value.formatted(.number.precision(.fractionLength(2)))
        case .radius: return "\(Int(value)) pm"
        case .ionization: return "\(value.formatted(.number.precision(.fractionLength(1)))) eV"
        case .density: return e.densityText
        case .melt: return e.meltText
        }
    }
}
