import SwiftUI

/// Pinch, pan and double-tap to zoom around SwiftUI content, anchored like Photos or Maps.
struct ZoomableTable<Content: View>: UIViewRepresentable {
    let size: CGSize
    @ViewBuilder let content: Content

    func makeCoordinator() -> Coordinator { Coordinator(UIHostingController(rootView: content)) }

    func makeUIView(context: Context) -> ZoomScrollView {
        let view = ZoomScrollView(content: context.coordinator.host.view, size: size)
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: ZoomScrollView, context: Context) {
        context.coordinator.host.rootView = content
    }

    @MainActor final class Coordinator: NSObject, UIScrollViewDelegate {
        let host: UIHostingController<Content>
        init(_ host: UIHostingController<Content>) {
            self.host = host
            host.view.backgroundColor = .clear
            host.safeAreaRegions = []
        }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { host.view }
        func scrollViewDidZoom(_ scrollView: UIScrollView) { (scrollView as? ZoomScrollView)?.centre() }
    }
}

final class ZoomScrollView: UIScrollView {
    private let content: UIView
    private let size: CGSize
    private var laidOut = CGSize.zero

    init(content: UIView, size: CGSize) {
        self.content = content
        self.size = size
        super.init(frame: .zero)
        content.frame = CGRect(origin: .zero, size: size)
        addSubview(content)
        contentSize = size
        maximumZoomScale = 1.4
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        clipsToBounds = false
        let tap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped))
        tap.numberOfTapsRequired = 2
        tap.cancelsTouchesInView = false
        addGestureRecognizer(tap)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private var fit: CGFloat { min(bounds.width / size.width, bounds.height / size.height) }
    /// Whole table when its tiles are big enough to tap, otherwise as tall as the space allows.
    private var comfortable: CGFloat { fit >= 0.46 ? fit : max(fit, min(bounds.height / size.height, 0.72)) }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != laidOut, bounds.width > 0, bounds.height > 0 else { return }
        let first = laidOut == .zero
        laidOut = bounds.size
        minimumZoomScale = fit
        zoomScale = first ? fit : comfortable
        centre()
        contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
        // Open on the whole table while the tiles fly in, then glide closer.
        if first, comfortable > fit {
            UIView.animate(withDuration: 1, delay: 1.5, options: [.curveEaseInOut, .allowUserInteraction]) { [self] in
                zoomScale = comfortable
                centre()
                contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
            }
        }
    }

    func centre() {
        let x = max(0, (bounds.width - size.width * zoomScale) / 2), y = max(0, (bounds.height - size.height * zoomScale) / 2)
        contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
    }

    override func touchesShouldCancel(in view: UIView) -> Bool { true }

    @objc private func doubleTapped(_ tap: UITapGestureRecognizer) {
        if zoomScale > fit * 1.05 { return setZoomScale(fit, animated: true) }
        let point = tap.location(in: content), scale = max(comfortable, 0.9)
        let area = CGSize(width: bounds.width / scale, height: bounds.height / scale)
        zoom(to: CGRect(x: point.x - area.width / 2, y: point.y - area.height / 2, width: area.width, height: area.height), animated: true)
    }
}
