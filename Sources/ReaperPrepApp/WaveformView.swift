import SwiftUI
import AppKit

struct WaveformView: View {
    let peaks: [[Float]]
    let frequencyBands: [[[Float]]]

    private static func adaptive(_ light: NSColor, _ dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    private static let bandColors: [Color] = [
        adaptive(NSColor(srgbRed: 0.10, green: 0.34, blue: 0.85, alpha: 1),
                 NSColor(srgbRed: 0.28, green: 0.56, blue: 1.00, alpha: 1)), // low: blue
        adaptive(NSColor(srgbRed: 0.92, green: 0.42, blue: 0.08, alpha: 1),
                 NSColor(srgbRed: 1.00, green: 0.52, blue: 0.16, alpha: 1)), // mid: amber
        adaptive(NSColor(srgbRed: 0.28, green: 0.30, blue: 0.36, alpha: 1),
                 NSColor(srgbRed: 0.93, green: 0.95, blue: 1.00, alpha: 1))  // high
    ]

    var body: some View {
        Canvas { context, size in
            guard let first = peaks.first, !first.isEmpty else { return }
            let channelHeight = size.height / CGFloat(peaks.count)
            for (channel, values) in peaks.enumerated() {
                let centerY = channelHeight * (CGFloat(channel) + 0.5)
                let channelBands = channel < frequencyBands.count ? frequencyBands[channel] : []
                let denominator = CGFloat(max(1, values.count - 1))
                var paths = Array(repeating: Path(), count: 3)
                var fallbackPath = Path()
                for i in 0..<values.count {
                    let peak = values[i]
                    let fraction = values.count > 1 ? CGFloat(i) / denominator : 0.5
                    let x = fraction * size.width
                    let peakHeight = CGFloat(min(1, peak)) * channelHeight * 0.46
                    guard peakHeight > 0.25 else { continue }
                    if channelBands.count == 3, channelBands.allSatisfy({ i < $0.count }) {
                        let levels = channelBands.map { max(0, $0[i]) }
                        let sum = levels.reduce(0, +)
                        guard sum > 0.0001 else { continue }
                        for band in 0..<3 {
                            let contribution = levels[band] / sum
                            let amp = max(0.7, peakHeight * CGFloat(contribution))
                            paths[band].move(to: CGPoint(x: x, y: centerY - amp))
                            paths[band].addLine(to: CGPoint(x: x, y: centerY + amp))
                        }
                    } else {
                        fallbackPath.move(to: CGPoint(x: x, y: centerY - peakHeight))
                        fallbackPath.addLine(to: CGPoint(x: x, y: centerY + peakHeight))
                    }
                }

                let lineWidth = max(1, min(2.5, size.width / CGFloat(max(1, values.count)) * 0.82))
                if !fallbackPath.isEmpty {
                    context.stroke(fallbackPath, with: .color(Self.bandColors[1]), lineWidth: lineWidth)
                }
                for band in 0..<3 where !paths[band].isEmpty {
                    context.stroke(paths[band], with: .color(Self.bandColors[band]), lineWidth: lineWidth)
                }
                var mid = Path(); mid.move(to: CGPoint(x: 0, y: centerY)); mid.addLine(to: CGPoint(x: size.width, y: centerY))
                context.stroke(mid, with: .color(Self.bandColors[0].opacity(0.16)), lineWidth: 0.5)
            }
        }
        .clipped()
        .accessibilityLabel("音频波形")
        .accessibilityValue("完整波形")
    }
}
