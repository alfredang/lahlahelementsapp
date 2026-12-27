import SwiftUI

struct TableScreen: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.horizontalSizeClass) private var width
    @State private var space = CGSize.zero
    @State private var shelf = Array(ElementLibrary.all.prefix(94).shuffled().prefix(3))
    @State private var model = TableModel()
    @State private var spotlight = ElementLibrary.ofTheDay()
    @State private var query = ""

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.path) {
            Group {
                if query.isEmpty { table } else { results }
            }
            .background(Theme.background)
            .navigationTitle("LahLah Elements")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name, symbol, number or use")
            .autocorrectionDisabled()
            .navigationDestination(for: Element.self) { ElementScreen(element: $0) }
        }
        .task { await rotateSpotlight() }
        #if DEBUG
        .onAppear {
            if let name = ProcessInfo.processInfo.environment["LLE_MODE"], let mode = TableModel.Mode(rawValue: name) { model.mode = mode }
        }
        #endif
    }

    @ViewBuilder private var table: some View {
        let canvas = ZoomableTable(size: PeriodicTableView.size) {
            PeriodicTableView(model: model, spotlight: spotlight) { router.path.append($0) }
        }
        .clipped()
        .accessibilityIdentifier("periodic-table")
        if height == .compact {
            HStack(spacing: 0) {
                canvas
                ScrollView { TableControls(model: model).padding(.vertical, 8) }.frame(width: 290)
            }
        } else {
            // On a tall iPad the table is as wide as it can be, so the room below it shows more elements.
            let tableHeight = space.width * PeriodicTableView.size.height / PeriodicTableView.size.width
            let roomy = width == .regular && space.height - tableHeight > 480
            VStack(spacing: 0) {
                canvas.frame(height: roomy ? tableHeight : nil)
                if roomy { shelfView }
                TableControls(model: model)
                    .padding(.vertical, 12)
                    .background(Theme.background)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { space = $0 }
        }
    }

    private var shelfView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Did you know?").font(.title3.bold()).foregroundStyle(Theme.ink)
                Spacer()
                Button("Show others", systemImage: "arrow.clockwise") {
                    withAnimation(.smooth) { shelf = Array(ElementLibrary.all.prefix(94).shuffled().prefix(3)) }
                }
                .font(.subheadline.weight(.medium)).frame(minHeight: 44)
            }
            HStack(alignment: .top, spacing: 14) {
                ForEach(shelf) { element in
                    Button { router.path.append(element) } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            AtomView(element: element, interactive: false).frame(maxHeight: 170).frame(maxWidth: .infinity)
                            HStack(spacing: 10) {
                                SymbolBadge(element: element, size: 38)
                                Text(element.name).font(.headline).foregroundStyle(Theme.ink)
                            }
                            Text(element.fact).font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.leading).lineLimit(4, reservesSpace: true)
                        }
                        .card(padding: 14)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }
        }
        .padding(16)
        .frame(maxHeight: .infinity)
    }

    private var results: some View {
        let found = ElementLibrary.search(query)
        return List(found) { element in
            NavigationLink(value: element) { ElementRow(element: element) }
                .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .overlay { if found.isEmpty { ContentUnavailableView.search(text: query) } }
    }

    private func rotateSpotlight() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(9))
            guard !Task.isCancelled, router.path.isEmpty, router.tab == .table else { continue }
            withAnimation(.smooth(duration: 0.8)) { spotlight = ElementLibrary.all[Int.random(in: 0..<98)] }
        }
    }
}

struct ElementRow: View {
    let element: Element
    var body: some View {
        HStack(spacing: 14) {
            SymbolBadge(element: element, size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(element.name).font(.headline).foregroundStyle(Theme.ink)
                Text("\(element.number) · \(element.category.title)").font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 2)
    }
}

struct SymbolBadge: View {
    let element: Element
    var size: CGFloat = 40
    var body: some View {
        Text(element.symbol)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(Theme.onEmber)
            .frame(width: size, height: size)
            .background(element.category.color, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The mode switch and whatever the current mode needs: legend, slider or play button.
struct TableControls: View {
    @Bindable var model: TableModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row {
                ForEach(TableModel.Mode.allCases) { mode in
                    Chip(title: mode.title, symbol: mode.symbol, selected: model.mode == mode) {
                        model.stop()
                        model.mode = mode
                    }
                }
            }
            Group {
                switch model.mode {
                case .families: families
                case .uses: uses
                case .states: states
                case .trends: trends
                case .timeline: timeline
                }
            }
            .frame(minHeight: 100, alignment: .top)
        }
        .sensoryFeedback(.selection, trigger: model.mode)
        .onDisappear { model.stop() }
    }

    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView(.horizontal) { HStack(spacing: 8, content: content).padding(.horizontal, 16) }.scrollIndicators(.hidden)
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(Theme.muted).lineLimit(2, reservesSpace: true).padding(.horizontal, 18)
    }

    @ViewBuilder private var families: some View {
        VStack(alignment: .leading, spacing: 10) {
            row {
                ForEach(Category.allCases) { family in
                    Chip(title: family.plural, dot: family.color, selected: model.family == family) {
                        model.family = model.family == family ? nil : family
                    }
                }
            }
            note(model.family?.about ?? "Tap an element to explore it. Pinch to zoom, or pick a family to light it up.")
        }
    }

    private var uses: some View {
        VStack(alignment: .leading, spacing: 10) {
            row {
                ForEach(UseArea.allCases) { area in
                    Chip(title: area.title, symbol: area.symbol, selected: model.area == area) { model.area = area }
                }
            }
            note("\(ElementLibrary.all.count { e in e.uses.contains { $0.area == model.area } }) elements at work. Tap one to see how.")
        }
    }

    private var states: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                playButton("Heat the table")
                VStack(spacing: 2) {
                    HStack {
                        Text("\(Int(model.temperature.rounded())) °C").font(.title3.bold().monospacedDigit()).foregroundStyle(Theme.ink)
                        Spacer()
                        ForEach([("Ice", 0.0), ("Room", 25), ("Lava", 1200), ("Sun", 5500)], id: \.0) { name, celsius in
                            Button(name) { model.stop(); withAnimation(.smooth(duration: 0.8)) { model.heat = TableModel.position(of: celsius) } }
                                .font(.subheadline.weight(.medium)).frame(minWidth: 40, minHeight: 32)
                        }
                    }
                    Slider(value: $model.heat) { if $0 { model.stop() } }
                        .accessibilityLabel("Temperature").accessibilityValue("\(Int(model.temperature)) degrees Celsius")
                }
            }
            HStack(spacing: 18) {
                ForEach(Phase.allCases, id: \.self) { phase in
                    Label { Text("\(phase.rawValue) \(model.count(phase))").monospacedDigit() } icon: { Circle().fill(phase.color).frame(width: 11, height: 11) }
                }
            }
            .font(.subheadline).foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 16)
    }

    private var trends: some View {
        VStack(alignment: .leading, spacing: 10) {
            row {
                ForEach(Trend.allCases) { trend in
                    Chip(title: trend.title, selected: model.trend == trend) { model.trend = trend }
                }
            }
            HStack(spacing: 10) {
                Text("Low")
                Capsule().fill(LinearGradient(colors: stride(from: 0, through: 1, by: 0.25).map(Theme.heat), startPoint: .leading, endPoint: .trailing)).frame(width: 70, height: 10)
                Text("High")
                Text(model.trend.about).lineLimit(3).minimumScaleFactor(0.85)
            }
            .font(.footnote).foregroundStyle(Theme.muted).padding(.horizontal, 18)
        }
    }

    private var timeline: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                playButton("Play history")
                VStack(spacing: 2) {
                    HStack {
                        Text(String(Int(model.year))).font(.title3.bold().monospacedDigit()).foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\(model.knownCount) of 118 known").font(.subheadline.monospacedDigit()).foregroundStyle(Theme.muted)
                    }
                    Slider(value: $model.year, in: TableModel.years) { if $0 { model.stop() } }
                        .accessibilityLabel("Year").accessibilityValue(String(Int(model.year)))
                }
            }
            Text("Press play to watch the table fill up through history.").font(.subheadline).foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 16)
    }

    private func playButton(_ label: String) -> some View {
        Button { model.togglePlay() } label: {
            Image(systemName: model.playing ? "pause.fill" : "play.fill")
                .contentTransition(.symbolEffect(.replace))
                .font(.title3).foregroundStyle(Theme.onEmber)
                .frame(width: 52, height: 52).background(Theme.ember, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.playing ? "Pause" : label)
    }
}
