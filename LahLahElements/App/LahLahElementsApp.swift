import SwiftUI

@main
struct LahLahElementsApp: App {
    @AppStorage(Appearance.key) private var appearance = Appearance.light

    var body: some Scene {
        WindowGroup {
            RootView()
                .background(WindowAppearance(appearance: appearance))
                .task(priority: .background) { await ElementShortcuts.index() }
        }
    }
}

/// Where the app is. Shared so Siri and Shortcuts can open an element.
@MainActor @Observable
final class AppRouter {
    enum Tab: String, Hashable { case table, ask, quiz, more }
    struct Question: Equatable { let text: String; let element: Element? }

    static let shared = AppRouter()

    var tab = Tab.table
    var path: [Element] = []
    /// A question handed to the Ask tab from another screen.
    var pendingQuestion: Question?

    func open(_ element: Element) {
        tab = .table
        path = [element]
    }
    func ask(_ text: String, about element: Element?) {
        pendingQuestion = Question(text: text, element: element)
        tab = .ask
    }
}

struct RootView: View {
    @State private var router = AppRouter.shared
    @State private var assistant = ElementAssistant()

    var body: some View {
        TabView(selection: $router.tab) {
            Tab("Table", systemImage: "square.grid.3x3.fill", value: AppRouter.Tab.table) { TableScreen() }
            Tab("Ask", systemImage: "bubble.left.and.text.bubble.right.fill", value: AppRouter.Tab.ask) { AskScreen() }
            Tab("Quiz", systemImage: "gamecontroller.fill", value: AppRouter.Tab.quiz) { QuizScreen() }
            Tab("More", systemImage: "ellipsis.circle.fill", value: AppRouter.Tab.more) { MoreScreen() }
        }
        .tint(Theme.accent)
        .environment(router)
        .environment(assistant)
        #if DEBUG
        .onAppear(perform: applyLaunchHook)
        #endif
    }

    #if DEBUG
    /// LLE_SCREEN opens a screen directly for tests and screenshots, e.g. "element:79" or "ask:What is gold used for?".
    private func applyLaunchHook() {
        guard let value = ProcessInfo.processInfo.environment["LLE_SCREEN"] else { return }
        let parts = value.split(separator: ":", maxSplits: 1).map(String.init)
        switch parts[0] {
        case "element": if let number = Int(parts.last ?? ""), let element = ElementLibrary.element(number) { router.open(element) }
        case "ask": if parts.count > 1 { router.ask(parts[1], about: nil) } else { router.tab = .ask }
        default: router.tab = AppRouter.Tab(rawValue: parts[0]) ?? .table
        }
    }
    #endif
}
