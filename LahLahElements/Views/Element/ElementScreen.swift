import SwiftUI

/// Everything about one element: its living atom, uses, properties, history and safety.
struct ElementScreen: View {
    let element: Element
    @Environment(AppRouter.self) private var router
    @Environment(\.horizontalSizeClass) private var width
    @State private var flat = false
    @State private var shown = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if width == .regular {
                    HStack(alignment: .top, spacing: 18) {
                        VStack(spacing: 18) { hero; story; ask }
                        VStack(spacing: 18) { uses; temperature; properties; history }
                    }
                } else {
                    hero; uses; ask; story; temperature; properties; history
                }
                neighbours
            }
            .padding(16)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .background {
            LinearGradient(colors: [element.category.color.opacity(0.5), Theme.background], startPoint: .top, endPoint: .init(x: 0.5, y: 0.5))
                .background(Theme.background).ignoresSafeArea()
        }
        .navigationTitle(element.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: "\(element.name) (\(element.symbol)), element \(element.number). \(element.summary)\n\nDid you know? \(element.fact)") {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
            }
        }
        .onAppear { shown = true }
        .accessibilityIdentifier("element-screen")
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 14) {
            AtomView(element: element, flat: flat)
                .frame(height: width == .regular ? 380 : 300)
                .scaleEffect(shown ? 1 : 0.4)
                .opacity(shown ? 1 : 0)
                .animation(.spring(duration: 0.8, bounce: 0.3), value: shown)
            HStack(alignment: .center, spacing: 14) {
                SymbolBadge(element: element, size: 72)
                VStack(alignment: .leading, spacing: 3) {
                    Text(element.name).font(.largeTitle.bold()).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Text("Element \(element.number) · \(element.category.title)").font(.subheadline).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            Text(element.summary).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            Picker("Atom view", selection: $flat) {
                Text("3D orbits").tag(false)
                Text("Shell diagram").tag(true)
            }
            .pickerStyle(.segmented)
            shells
        }
        .card()
    }

    private var shells: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(element.shells.enumerated()), id: \.offset) { index, count in
                VStack(spacing: 4) {
                    Text("\(count)").font(.subheadline.bold().monospacedDigit()).foregroundStyle(Theme.ink)
                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.ember)
                        .frame(height: shown ? 6 + CGFloat(count) * 1.4 : 6)
                        .animation(.spring(duration: 0.7, bounce: 0.35).delay(0.3 + Double(index) * 0.07), value: shown)
                    Text(["K", "L", "M", "N", "O", "P", "Q"][index]).font(.caption).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: 54)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Electrons per shell: \(element.shells.map(String.init).joined(separator: ", "))")
    }

    // MARK: Uses

    private var uses: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Where it is used").font(.title3.bold()).foregroundStyle(Theme.ink)
            ForEach(Array(element.uses.enumerated()), id: \.offset) { index, use in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: use.area.symbol)
                        .font(.title3)
                        .foregroundStyle(Theme.onEmber)
                        .frame(width: 48, height: 48)
                        .background(element.category.color, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .symbolEffect(.bounce, value: shown)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(use.title).font(.headline).foregroundStyle(Theme.ink)
                        Text(use.text).font(.subheadline).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .offset(x: shown ? 0 : 40)
                .opacity(shown ? 1 : 0)
                .animation(.spring(duration: 0.6, bounce: 0.25).delay(0.15 + Double(index) * 0.09), value: shown)
                .accessibilityElement(children: .combine)
            }
        }
        .card()
    }

    // MARK: Ask

    private var ask: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Ask about \(element.name.lowercased())", systemImage: "sparkles").font(.title3.bold()).foregroundStyle(Theme.ink)
            ForEach(["Explain \(element.name.lowercased()) in simple words", "What would life be like without \(element.name.lowercased())?", "Is \(element.name.lowercased()) safe to handle?"], id: \.self) { question in
                Button { router.ask(question, about: element) } label: {
                    HStack {
                        Text(question).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "arrow.up.circle.fill").font(.title2).foregroundStyle(Theme.ember)
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 14).frame(minHeight: 48)
                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    // MARK: Story

    private var story: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Did you know?", systemImage: "lightbulb.fill").font(.title3.bold()).foregroundStyle(Theme.ink)
            Text(element.fact).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            Divider()
            line("mappin.and.ellipse", "Where it is found", element.found)
            if let safety = element.safety { line("exclamationmark.triangle.fill", "Safety", safety) }
        }
        .card()
    }

    private func line(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Theme.accent).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(text).font(.subheadline).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Temperature

    @ViewBuilder private var temperature: some View {
        if element.boil != nil || element.melt != nil {
            PhaseGauge(element: element).card()
        }
    }

    // MARK: Properties

    private var properties: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Properties").font(.title3.bold()).foregroundStyle(Theme.ink)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                fact("Atomic mass", element.massText)
                fact("Position", "\(element.group.map { "Group \($0)" } ?? "\(element.block)-block"), period \(element.period)")
                fact("Room temperature", element.state.rawValue + (element.predicted ? " (expected)" : ""))
                fact("Density", element.densityText)
                fact("Melting point", element.meltText)
                fact("Boiling point", element.boilText)
                fact("Electronegativity", element.electronegativity.map { $0.formatted(.number.precision(.fractionLength(1...2))) })
                fact("Ionisation energy", Trend.ionization.text(element))
                fact("Electron affinity", element.affinity.map { "\($0.formatted()) eV" })
                fact("Atomic radius", Trend.radius.text(element))
                fact("Oxidation states", element.oxidation)
                fact("Block", element.block + "-block")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Electron configuration").font(.caption).foregroundStyle(Theme.muted)
                Text(element.configText).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink).textSelection(.enabled)
            }
            .padding(.top, 4)
        }
        .card()
    }

    @ViewBuilder private func fact(_ title: String, _ value: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value ?? "Not known").font(.subheadline.weight(.semibold)).foregroundStyle(value == nil ? Theme.muted : Theme.ink)
                .lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .padding(12)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("History").font(.title3.bold()).foregroundStyle(Theme.ink)
            line("calendar", "Discovered", element.yearText)
            line("person.fill", "By", element.by)
            line("character.book.closed.fill", "Name", element.origin)
        }
        .card()
    }

    // MARK: Neighbours

    private var neighbours: some View {
        HStack(spacing: 12) {
            ForEach([element.number - 1, element.number + 1], id: \.self) { number in
                if let next = ElementLibrary.element(number) {
                    Button { router.path = [next] } label: {
                        HStack(spacing: 10) {
                            if number < element.number { Image(systemName: "chevron.left") }
                            SymbolBadge(element: next, size: 36)
                            Text(next.name).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            if number > element.number { Image(systemName: "chevron.right") }
                        }
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(Theme.card, in: Theme.shape)
                        .overlay(Theme.shape.strokeBorder(Theme.hairline))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Drag the temperature and watch the element melt and boil.
private struct PhaseGauge: View {
    let element: Element
    @State private var position = TableModel.position(of: 25)

    private var celsius: Double { TableModel.temperature(position) }

    var body: some View {
        let phase = element.phase(atCelsius: celsius)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Melt it, boil it").font(.title3.bold()).foregroundStyle(Theme.ink)
                    Text("\(Int(celsius.rounded())) °C: \(phase?.rawValue.lowercased() ?? "not known")")
                        .font(.subheadline.monospacedDigit()).foregroundStyle(Theme.muted)
                }
                Spacer()
                ParticleBox(phase: phase ?? .solid, color: element.category.color)
                    .frame(width: 104, height: 84)
                    .opacity(phase == nil ? 0.3 : 1)
                    .accessibilityHidden(true)
            }
            GeometryReader { box in
                let melt = element.melt.map { TableModel.position(of: $0 - 273.15) }
                let boil = element.boil.map { TableModel.position(of: $0 - 273.15) }
                let end = min(boil ?? 1, 1), middle = min(melt ?? end, end)
                HStack(spacing: 0) {
                    Phase.solid.color.frame(width: box.size.width * middle)
                    if melt != nil { Phase.liquid.color.frame(width: box.size.width * (end - middle)) }
                    if boil != nil { Phase.gas.color }
                }
                .clipShape(Capsule())
            }
            .frame(height: 12)
            .accessibilityHidden(true)
            Slider(value: $position)
                .accessibilityLabel("Temperature").accessibilityValue("\(Int(celsius)) degrees, \(phase?.rawValue ?? "not known")")
        }
        .sensoryFeedback(.impact, trigger: phase)
    }
}

/// Atoms locked in a grid, sliding about, or flying free.
private struct ParticleBox: View {
    let phase: Phase
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 86_400)
            Canvas { context, size in
                for index in 0..<20 {
                    let column = Double(index % 5), row = Double(index / 5), seed = Double(index) * 1.7
                    var x = 0.0, y = 0.0
                    switch phase {
                    case .solid:
                        x = 0.5 + (column - 2) * 0.13 + sin(t * 14 + seed) * 0.006
                        y = 0.88 - row * 0.16 + cos(t * 15 + seed) * 0.007
                    case .liquid:
                        x = 0.1 + 0.8 * (0.5 + 0.5 * sin(t * 0.7 + seed * 2.3))
                        y = 0.9 - row * 0.13 + sin(t * 1.8 + seed) * 0.05
                    case .gas:
                        x = bounce(seed * 0.37 + t * (0.25 + 0.03 * column))
                        y = bounce(seed * 0.61 + t * (0.21 + 0.05 * row))
                    }
                    let r = size.height * 0.075
                    let rect = CGRect(x: x * size.width - r, y: y * size.height - r, width: r * 2, height: r * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(color))
                    context.stroke(Path(ellipseIn: rect), with: .color(Theme.ink.opacity(0.35)), lineWidth: 1)
                }
            }
        }
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func bounce(_ v: Double) -> Double {
        let f = v.truncatingRemainder(dividingBy: 2)
        return 0.08 + 0.84 * (f < 1 ? f : 2 - f)
    }
}
