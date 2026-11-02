import SwiftUI

/// A compact signal trace used in the menu bar panel.
struct SignalTrace: View {
    let active: Bool
    let color: Color

    var body: some View {
        Canvas { context, size in
            let mid = size.height / 2
            var path = Path()
            path.move(to: CGPoint(x: 0, y: mid))

            if active {
                let points: [(CGFloat, CGFloat)] = [
                    (0.08, 0), (0.13, -0.04), (0.17, 0.03), (0.21, -0.06),
                    (0.25, 0), (0.31, 0), (0.35, -0.40), (0.38, 0.46),
                    (0.41, -0.70), (0.45, 0.08), (0.51, 0), (0.58, 0),
                    (0.62, -0.10), (0.66, 0.07), (0.70, 0), (0.76, 0),
                    (0.80, -0.36), (0.83, 0.31), (0.86, -0.52), (0.89, 0),
                    (0.95, 0), (1, 0),
                ]
                for (fraction, amplitude) in points {
                    path.addLine(to: CGPoint(x: size.width * fraction, y: mid + size.height * amplitude))
                }
            } else {
                path.addLine(to: CGPoint(x: size.width, y: mid))
            }

            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
