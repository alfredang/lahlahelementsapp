import SwiftUI

/// The full table at its natural size. `ZoomableTable` scales it to the screen.
struct PeriodicTableView: View {
    static let cell: CGFloat = 84, gap: CGFloat = 6, margin: CGFloat = 14, header: CGFloat = 26
    static let size = CGSize(width: margin * 2 + header + 18 * (cell + gap), height: margin * 2 + header + 9.5 * (cell + gap))

    let model: TableModel
    let spotlight: Element
    let open: (Element) -> Void
    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func centre(column: Int, row: Int) -> CGPoint {
        // The two detached rows sit half a row closer than their number suggests.
        let y = row >= 8 ? CGFloat(row) - 0.5 : CGFloat(row)
        return CGPoint(x: margin + header + (CGFloat(column) + 0.5) * (cell + gap), y: margin + header + (y + 0.5) * (cell + gap))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(1...18, id: \.self) { group in
                Text("\(group)").position(x: Self.centre(column: group - 1, row: 0).x, y: Self.margin + Self.header / 2)
            }
            ForEach(1...7, id: \.self) { period in
                Text("\(period)").position(x: Self.margin + Self.header / 2, y: Self.centre(column: 0, row: period - 1).y)
            }
            placeholder("57–71", row: 5)
            placeholder("89–103", row: 6)

            SpotlightTile(element: spotlight, open: open)
                .frame(width: 8.6 * (Self.cell + Self.gap), height: 2.75 * (Self.cell + Self.gap))
                .position(x: Self.centre(column: 6, row: 0).x + 0.5 * Self.cell, y: Self.margin + Self.header + 1.4 * (Self.cell + Self.gap))

            ForEach(ElementLibrary.all) { element in
                let look = model.look(element)
                Button { open(element) } label: { ElementTile(element: element, look: look) }
                    .buttonStyle(TileButtonStyle())
                    .frame(width: Self.cell, height: Self.cell)
                    .scaleEffect(arrived ? 1 : 0.2)
                    .opacity(arrived ? 1 : 0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.35).delay(Double(element.column + element.row) * 0.045), value: arrived)
                    .position(Self.centre(column: element.column, row: element.row))
                    .accessibilityLabel("\(element.name), \(element.symbol), number \(element.number), \(element.category.title)")
                    .accessibilityValue(look.caption ?? "")
                    .accessibilityIdentifier("tile-\(element.symbol)")
            }
        }
        .font(.system(size: 15, weight: .semibold, design: .rounded))
        .foregroundStyle(Theme.muted)
        .frame(width: Self.size.width, height: Self.size.height)
        .onAppear { arrived = true }
    }

    private func placeholder(_ text: String, row: Int) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.muted.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .overlay(Text(text).font(.system(size: 16, weight: .semibold)))
            .frame(width: Self.cell, height: Self.cell)
            .position(Self.centre(column: 2, row: row))
            .accessibilityHidden(true)
    }
}

private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 1.18 : 1)
            .shadow(color: .black.opacity(configuration.isPressed ? 0.25 : 0), radius: 8, y: 4)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct ElementTile: View {
    let element: Element
    let look: TableModel.Look

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(look.fill)
            VStack(spacing: -1) {
                HStack {
                    Text("\(element.number)").font(.system(size: 15, weight: .semibold, design: .rounded))
                    Spacer()
                    if let symbol = look.symbol { Image(systemName: symbol).font(.system(size: 13)) }
                }
                Text(element.symbol).font(.system(size: 36, weight: .bold))
                Text(look.caption ?? element.name).font(.system(size: 12.5, weight: .medium)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 7)
            .foregroundStyle(look.ink)
        }
        .opacity(look.dimmed ? 0.22 : look.hidden ? 0.05 : 1)
        .scaleEffect(look.dimmed ? 0.9 : look.hidden ? 0.5 : 1)
        .animation(.spring(duration: 0.45, bounce: 0.3), value: look)
    }
}

/// Fills the empty top of the table with one element and its moving atom.
private struct SpotlightTile: View {
    let element: Element
    let open: (Element) -> Void

    var body: some View {
        Button { open(element) } label: {
            HStack(spacing: 18) {
                AtomView(element: element, interactive: false).frame(width: 220, height: 220)
                VStack(alignment: .leading, spacing: 6) {
                    Text("In the spotlight").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.accent)
                    Text(element.name).font(.system(size: 42, weight: .bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.5)
                    Text(element.uses[0].title).font(.system(size: 21, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                    Text(element.uses[0].text).font(.system(size: 18)).foregroundStyle(Theme.muted).lineLimit(3)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .id(element)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .accessibilityLabel("In the spotlight: \(element.name). \(element.uses[0].title)")
        .accessibilityIdentifier("spotlight")
    }
}
