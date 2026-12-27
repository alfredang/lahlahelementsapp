import AppIntents
import CoreSpotlight

/// An element as Siri, Shortcuts, Spotlight and Apple Intelligence see it.
struct ElementEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Element"
    static let defaultQuery = ElementQuery()

    let id: Int
    @Property(title: "Name") var name: String
    @Property(title: "Symbol") var symbol: String
    @Property(title: "Summary") var summary: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(symbol), element \(id)")
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = CSSearchableItemAttributeSet(contentType: .content)
        set.displayName = name
        set.contentDescription = summary
        if let element = ElementLibrary.element(id) {
            set.keywords = [symbol, "element", element.category.title] + element.aliases + element.uses.map(\.title)
        }
        return set
    }

    init(_ element: Element) {
        id = element.number
        name = element.name
        symbol = element.symbol
        summary = element.summary
    }
}

struct ElementQuery: EntityStringQuery {
    func entities(for identifiers: [Int]) async throws -> [ElementEntity] {
        identifiers.compactMap(ElementLibrary.element).map(ElementEntity.init)
    }
    func entities(matching string: String) async throws -> [ElementEntity] {
        ElementLibrary.search(string).prefix(20).map(ElementEntity.init)
    }
    func suggestedEntities() async throws -> [ElementEntity] {
        ElementLibrary.all.map(ElementEntity.init)
    }
}

struct OpenElementIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open an Element"
    static let description = IntentDescription("Shows an element with its animated atom, uses and properties.")

    @Parameter(title: "Element") var target: ElementEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        if let element = ElementLibrary.element(target.id) { AppRouter.shared.open(element) }
        return .result()
    }
}

struct ElementUsesIntent: AppIntent {
    static let title: LocalizedStringResource = "What Is an Element Used For?"
    static let description = IntentDescription("Tells you what an element is and where it is used.")

    @Parameter(title: "Element") var element: ElementEntity

    static var parameterSummary: some ParameterSummary { Summary("What is \(\.$element) used for?") }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        guard let e = ElementLibrary.element(element.id) else { return .result(value: "", dialog: "I could not find that element.") }
        let uses = ListFormatter.localizedString(byJoining: e.uses.map { $0.title.lowercased() })
        let text = "\(e.name) is element \(e.number). \(e.summary) It is used for \(uses)."
        return .result(value: text, dialog: "\(text)")
    }
}

struct ElementShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ElementUsesIntent(), phrases: [
            "What is \(\.$element) used for in \(.applicationName)",
            "Ask \(.applicationName) about \(\.$element)",
        ], shortTitle: "Element Uses", systemImageName: "atom")
        AppShortcut(intent: OpenElementIntent(), phrases: [
            "Show \(\.$target) in \(.applicationName)",
            "Open \(\.$target) in \(.applicationName)",
        ], shortTitle: "Open Element", systemImageName: "square.grid.3x3.fill")
    }

    /// Puts every element in Spotlight, where search and Apple Intelligence can find it.
    static func index() async {
        updateAppShortcutParameters()
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        try? await CSSearchableIndex.default().indexAppEntities(ElementLibrary.all.map(ElementEntity.init))
    }
}
