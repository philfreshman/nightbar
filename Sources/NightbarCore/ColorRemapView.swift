import AppKit
import QuartzCore

/// Shows whatever lies behind its window, split into equal rows from top to bottom, each with its
/// own colour matrix applied.
///
/// AppKit has no public way to filter what lies behind a window. This view uses Core Animation's
/// private backdrop layer and colour matrix filter, the same parts macOS uses for its own blur
/// and vibrancy. If a future macOS removes them, the view stays empty and the menu bar looks as
/// macOS draws it.
final class ColorRemapView: NSView {
    /// The backdrop layers of one view share what they capture, so the window server captures the
    /// menu bar once rather than once per row.
    private static let backdropGroupName = "app.nightbar.menu-bar"

    /// One colour matrix per row, from top to bottom.
    var matrices: [[Float]] {
        didSet { applyMatrices() }
    }

    /// One backdrop layer per row, from top to bottom.
    private var rows: [CALayer] = []

    init(matrices: [[Float]]) {
        self.matrices = matrices
        super.init(frame: .zero)
        wantsLayer = true
        applyMatrices()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layOutRows()
        CATransaction.commit()
    }

    /// Swaps the filters at once. Core Animation would otherwise fade from the old colours to the new ones.
    private func applyMatrices() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if rows.count != matrices.count {
            replaceRows()
        }
        for (row, matrix) in zip(rows, matrices) {
            row.filters = Self.makeColorMatrixFilter(matrix).map { [$0] }
        }
        CATransaction.commit()
    }

    /// Makes one backdrop layer per matrix, below the view's subviews.
    private func replaceRows() {
        for row in rows {
            row.removeFromSuperlayer()
        }
        rows = matrices.compactMap { _ in Self.makeBackdropLayer() }
        for (index, row) in rows.enumerated() {
            layer?.insertSublayer(row, at: UInt32(index))
        }
        layOutRows()
    }

    /// Stacks the rows from the top of the view down. Layers count y from the bottom.
    private func layOutRows() {
        guard !rows.isEmpty else { return }
        let rowHeight = bounds.height / CGFloat(rows.count)
        for (index, row) in rows.enumerated() {
            let top = bounds.maxY - CGFloat(index) * rowHeight
            row.frame = CGRect(x: bounds.minX, y: top - rowHeight, width: bounds.width, height: rowHeight)
        }
    }

    /// A layer that shows what lies behind its window, including other apps' windows.
    private static func makeBackdropLayer() -> CALayer? {
        guard let backdropClass = NSClassFromString("CABackdropLayer") as? CALayer.Type else { return nil }
        let backdrop = backdropClass.init()
        backdrop.setValue(true, forKey: "windowServerAware")
        backdrop.setValue(backdropGroupName, forKey: "groupName")
        return backdrop
    }

    private static func makeColorMatrixFilter(_ matrix: [Float]) -> NSObject? {
        let makeFilter = NSSelectorFromString("filterWithType:")
        guard
            let filterClass = NSClassFromString("CAFilter") as? NSObject.Type,
            filterClass.responds(to: makeFilter),
            let filter = filterClass.perform(makeFilter, with: "colorMatrix")?.takeUnretainedValue() as? NSObject
        else { return nil }

        var values = matrix
        let colorMatrix = NSValue(bytes: &values, objCType: "{CAColorMatrix=ffffffffffffffffffff}")
        filter.setValue(colorMatrix, forKey: "inputColorMatrix")
        return filter
    }
}
