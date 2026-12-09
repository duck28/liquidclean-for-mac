import SwiftUI

public extension View {
    /// Short labels that must never wrap (sizes, badges, pill and button titles):
    /// one line, sized to fit its content so the layout gives way instead of the text.
    func noWrap() -> some View {
        self
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    /// Longer single-line labels (names, titles): one line, shrinks slightly, then truncates.
    func singleLine(minimumScale: CGFloat = 0.85, truncation: Text.TruncationMode = .tail) -> some View {
        self
            .lineLimit(1)
            .minimumScaleFactor(minimumScale)
            .truncationMode(truncation)
    }
}

/// A capsule size badge that never breaks across lines.
public struct SizeBadge: View {
    let text: String
    var fontSize: CGFloat = 10
    var fill: Color = Color.white.opacity(0.18)

    public init(_ text: String, fontSize: CGFloat = 10, fill: Color = Color.white.opacity(0.18)) {
        self.text = text
        self.fontSize = fontSize
        self.fill = fill
    }

    public var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
            .noWrap()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(fill)
            .clipShape(Capsule())
    }
}

/// Lays children out left to right and starts a new row when the next one does not fit,
/// so pill rows wrap as a whole instead of squeezing labels or hiding items.
public struct FlowLayout: Layout {
    var spacing: CGFloat = 10
    var rowSpacing: CGFloat = 10

    public init(spacing: CGFloat = 10, rowSpacing: CGFloat = 10) {
        self.spacing = spacing
        self.rowSpacing = rowSpacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map { $0.width }.max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + rowSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width.map { min($0, width) } ?? width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + rowSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if needed > maxWidth, !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}
