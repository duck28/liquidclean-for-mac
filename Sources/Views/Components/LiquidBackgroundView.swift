import SwiftUI

public struct LiquidBackgroundView: View {
    @AppStorage(AppTheme.storageKey) private var themeRaw: String = AppTheme.liquid.rawValue

    public init() {}

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .liquid }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let offset1 = sin(time * 0.4) * 80
            let offset2 = cos(time * 0.35) * 70
            let offset3 = sin(time * 0.25 + 2.0) * 90
            let offset4 = cos(time * 0.3 + 1.0) * 80
            let blobs = theme.blobColors
            let k = theme.blobOpacity

            ZStack {
                LinearGradient(colors: theme.baseColors, startPoint: .topLeading, endPoint: .bottomTrailing)

                blob(blobs[0], core: 0.40 * k, edge: 0.15 * k, start: 40, end: 280, size: 560, blur: 70)
                    .offset(x: -160 + offset1, y: -120 + offset2)

                blob(blobs[1], core: 0.42 * k, edge: 0.12 * k, start: 50, end: 300, size: 600, blur: 80)
                    .offset(x: 220 + offset2, y: 140 + offset1)

                blob(blobs[2], core: 0.30 * k, edge: 0.08 * k, start: 30, end: 240, size: 480, blur: 65)
                    .offset(x: 180 + offset3, y: -180 + offset4)

                blob(blobs[3], core: 0.24 * k, edge: 0, start: 20, end: 200, size: 400, blur: 75)
                    .offset(x: -240 + offset4, y: 220 + offset3)

                // Glass sheen overlay
                Color.white.opacity(0.015)
                    .blendMode(.overlay)
            }
            .animation(.easeInOut(duration: 0.6), value: themeRaw)
        }
        .ignoresSafeArea()
    }

    private func blob(_ color: Color, core: Double, edge: Double, start: CGFloat, end: CGFloat, size: CGFloat, blur: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [color.opacity(core), color.opacity(edge), .clear],
                    center: .center,
                    startRadius: start,
                    endRadius: end
                )
            )
            .frame(width: size, height: size)
            .blur(radius: blur)
    }
}
