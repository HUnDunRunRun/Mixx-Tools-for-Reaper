import Foundation

struct SendFaderSnapResult: Equatable {
    let value: Double
    let detent: Double?

    var didSnap: Bool { detent != nil }
}

enum SendFaderMath {
    static let gainRange: ClosedRange<Double> = -60...24
    static let panRange: ClosedRange<Double> = -1...1
    static let gainDetents: [Double] = [0, -3, -6]

    private static let gainAnchorsDB: [Double] = [-60, -24, -12, -6, -3, 0, 6, 12, 24]
    private static let gainAnchorsPosition: [Double] = [0, 0.18, 0.34, 0.47, 0.55, 0.63, 0.79, 0.90, 1]
    private static let snapEnterPoints = 5.0
    private static let snapExitPoints = 9.0

    static func gainPosition(for gainDB: Double) -> Double {
        let value = clampedGain(gainDB)
        for index in 0..<(gainAnchorsDB.count - 1) {
            let low = gainAnchorsDB[index]
            let high = gainAnchorsDB[index + 1]
            guard value <= high || index == gainAnchorsDB.count - 2 else { continue }
            let progress = (value - low) / (high - low)
            let position = gainAnchorsPosition[index]
                + progress * (gainAnchorsPosition[index + 1] - gainAnchorsPosition[index])
            return min(1, max(0, position))
        }
        return 1
    }

    static func gainValue(at position: Double) -> Double {
        let clamped = min(1, max(0, position))
        for index in 0..<(gainAnchorsPosition.count - 1) {
            let low = gainAnchorsPosition[index]
            let high = gainAnchorsPosition[index + 1]
            guard clamped <= high || index == gainAnchorsPosition.count - 2 else { continue }
            let progress = (clamped - low) / (high - low)
            let value = gainAnchorsDB[index] + progress * (gainAnchorsDB[index + 1] - gainAnchorsDB[index])
            return clampedGain(value)
        }
        return gainRange.upperBound
    }

    static func panPosition(for pan: Double) -> Double {
        (clampedPan(pan) + 1) / 2
    }

    static func panValue(at position: Double) -> Double {
        clampedPan(min(1, max(0, position)) * 2 - 1)
    }

    static func snappedGain(_ rawValue: Double,
                            travelWidth: Double,
                            activeDetent: Double?,
                            bypassSnap: Bool) -> SendFaderSnapResult {
        let value = clampedGain(rawValue)
        guard !bypassSnap, travelWidth > 0 else {
            return SendFaderSnapResult(value: value, detent: nil)
        }
        let position = gainPosition(for: value)
        if let activeDetent {
            let activePosition = gainPosition(for: activeDetent)
            if abs(position - activePosition) * travelWidth <= snapExitPoints {
                return SendFaderSnapResult(value: activeDetent, detent: activeDetent)
            }
        }
        let nearest = gainDetents
            .map { ($0, abs(position - gainPosition(for: $0)) * travelWidth) }
            .filter { $0.1 <= snapEnterPoints }
            .min { $0.1 < $1.1 }
        if let nearest {
            return SendFaderSnapResult(value: nearest.0, detent: nearest.0)
        }
        return SendFaderSnapResult(value: value, detent: nil)
    }

    static func snappedPan(_ rawValue: Double,
                           travelWidth: Double,
                           activeSnap: Bool,
                           bypassSnap: Bool) -> SendFaderSnapResult {
        let value = clampedPan(rawValue)
        guard !bypassSnap, travelWidth > 0 else {
            return SendFaderSnapResult(value: value, detent: nil)
        }
        let distance = abs(panPosition(for: value) - panPosition(for: 0)) * travelWidth
        if (activeSnap && distance <= snapExitPoints) || distance <= snapEnterPoints {
            return SendFaderSnapResult(value: 0, detent: 0)
        }
        return SendFaderSnapResult(value: value, detent: nil)
    }

    static func roundedGain(_ value: Double) -> Double {
        roundedTwoDecimals(clampedGain(value))
    }

    static func roundedPan(_ value: Double) -> Double {
        let rounded = roundedTwoDecimals(clampedPan(value))
        return abs(rounded) < 0.005 ? 0 : rounded
    }

    private static func clampedGain(_ value: Double) -> Double {
        min(gainRange.upperBound, max(gainRange.lowerBound, value))
    }

    private static func clampedPan(_ value: Double) -> Double {
        min(panRange.upperBound, max(panRange.lowerBound, value))
    }

    private static func roundedTwoDecimals(_ value: Double) -> Double {
        let rounded = (value * 100).rounded() / 100
        return abs(rounded) < 0.005 ? 0 : rounded
    }
}

enum SendFaderText {
    static func gainEdit(_ gainDB: Double) -> String {
        guard gainDB > SendFaderMath.gainRange.lowerBound else { return "−∞" }
        return typographicMinus(String(format: "%+.2f", gainDB))
    }

    static func gain(_ gainDB: Double) -> String {
        guard gainDB > SendFaderMath.gainRange.lowerBound else { return "−∞ dB" }
        return typographicMinus(String(format: "%+.2f dB", gainDB))
    }

    static func gainTick(_ value: Double) -> String {
        if abs(value) < 0.005 { return "0" }
        return typographicMinus(String(format: "%.0f", value))
    }

    static func pan(_ pan: Double) -> String {
        if abs(pan) < 0.005 { return "正中" }
        let percent = Int((abs(pan) * 100).rounded())
        return "\(pan < 0 ? "L" : "R") \(percent)"
    }

    static func parseGain(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "dB", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        let lower = normalized.lowercased()
        if lower.contains("∞") || lower.contains("inf") {
            return SendFaderMath.gainRange.lowerBound
        }
        guard let value = Double(normalized), value.isFinite else { return nil }
        return min(SendFaderMath.gainRange.upperBound, max(SendFaderMath.gainRange.lowerBound, value))
    }

    static func parsePan(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "%", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        let lower = normalized.lowercased()
        if ["正中", "c", "center", "centre"].contains(lower) { return 0 }

        var sign = 1.0
        var number = lower
        if number.hasPrefix("l") {
            sign = -1
            number.removeFirst()
        } else if number.hasPrefix("r") {
            number.removeFirst()
        } else if number.hasPrefix("-") {
            sign = -1
            number.removeFirst()
        } else if number.hasPrefix("+") {
            number.removeFirst()
        }
        number = number.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let raw = Double(number), raw.isFinite, raw >= 0 else { return nil }
        let fraction = raw > 1 ? raw / 100 : raw
        return SendFaderMath.roundedPan(min(1, fraction) * sign)
    }

    private static func typographicMinus(_ text: String) -> String {
        text.replacingOccurrences(of: "-", with: "−")
    }
}
