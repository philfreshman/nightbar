import AppKit

/// Fills one screen corner in the menu bar's background colour. The rest of the view stays clear.
final class CornerView: NSView {
    private let corner: ScreenCorner
    private let radius: CGFloat
    private var fillColour: CGColor

    init(corner: ScreenCorner, radius: CGFloat, fillColour: CGColor) {
        self.corner = corner
        self.radius = radius
        self.fillColour = fillColour
        super.init(frame: CGRect(x: 0, y: 0, width: radius, height: radius))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func setFillColour(_ colour: CGColor) {
        guard fillColour != colour else { return }
        fillColour = colour
        needsDisplay = true
    }

    override func draw(_: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.addPath(corner.filledShape(radius: radius))
        context.setFillColor(fillColour)
        context.fillPath()
    }
}
