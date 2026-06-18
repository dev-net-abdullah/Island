import SwiftUI

struct AudioWaveView: View {
    var isAnimating: Bool
    var color: Color = .primary
    var barCount: Int = 4
    var scale: CGFloat = 1

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { context in
            let time = context.date.timeIntervalSinceReferenceDate

            HStack(alignment: .center, spacing: 2.2 * scale) {
                ForEach(0..<barCount, id: \.self) { index in
                    let phase = Double(index) * 0.85
                    let wave = isAnimating
                        ? abs(sin(time * 3.4 + phase)) * 0.6
                            + abs(sin(time * 5.8 + phase * 1.4)) * 0.25
                            + abs(cos(time * 2.1 + phase * 0.6)) * 0.15
                        : 0.18
                    let height = (5 + wave * 13) * scale

                    Capsule()
                        .fill(color.opacity(isAnimating ? 0.95 : 0.45))
                        .frame(width: 2.2 * scale, height: height)
                        .animation(.easeInOut(duration: 0.2), value: isAnimating)
                }
            }
            .frame(height: 18 * scale)
        }
    }
}
