import SwiftUI
import AppKit

enum SendFaderKind {
    case gain
    case pan

    var detents: [Double] {
        switch self {
        case .gain: return SendFaderMath.gainDetents.sorted()
        case .pan: return [0]
        }
    }
}

private struct PendingClickCommit: Equatable {
    let id = UUID()
    let value: Double
}

struct SendFaderControl: View {
    let kind: SendFaderKind
    @Binding var value: Double
    let tint: Color
    let isDisabled: Bool
    let disabledReason: String?
    let accessibilityName: String
    let onEditingChanged: (Bool) -> Void
    let onCommit: (Double) -> Void

    @State private var activeDetent: Double?
    @State private var isDragging = false
    @State private var didMoveDuringGesture = false
    @State private var didResetDuringGesture = false
    @State private var resetOrigin: Double = 0
    @State private var pendingClickCommit: PendingClickCommit?
    @FocusState private var focused: Bool

    private let thumbDiameter: CGFloat = 14
    private let trackHeight: CGFloat = 28
    private let labelHeight: CGFloat = 18
    private let railHeight: CGFloat = 4

    private var clampedValue: Double {
        switch kind {
        case .gain: return SendFaderMath.roundedGain(value)
        case .pan: return SendFaderMath.roundedPan(value)
        }
    }

    private var valuePosition: Double {
        switch kind {
        case .gain: return SendFaderMath.gainPosition(for: value)
        case .pan: return SendFaderMath.panPosition(for: value)
        }
    }

    private var valueText: String {
        switch kind {
        case .gain: return SendFaderText.gain(value)
        case .pan: return SendFaderText.pan(value)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            track
            detentLabels
        }
        .opacity(isDisabled ? 0.52 : 1)
        .task(id: pendingClickCommit) {
            guard let pending = pendingClickCommit else { return }
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard !Task.isCancelled, pendingClickCommit == pending else { return }
            pendingClickCommit = nil
            commit(pending.value)
        }
    }

    private var track: some View {
        GeometryReader { geometry in
            let travel = max(1, geometry.size.width - thumbDiameter)
            let position = valuePosition
            let thumbX = thumbDiameter / 2 + CGFloat(position) * travel

            ZStack {
                Capsule()
                    .fill(MixxTheme.separator.opacity(0.65))
                    .frame(width: travel, height: railHeight)
                    .position(x: geometry.size.width / 2, y: trackHeight / 2)

                if position > 0.0001 {
                    Capsule()
                        .fill(tint.opacity(isDragging ? 0.95 : 0.78))
                        .frame(width: CGFloat(position) * travel, height: railHeight)
                        .position(x: thumbDiameter / 2 + CGFloat(position) * travel / 2,
                                  y: trackHeight / 2)
                }

                ForEach(kind.detents, id: \.self) { detent in
                    let normalizedPosition = CGFloat(valuePosition(for: detent))
                    let detentX: CGFloat = thumbDiameter / 2 + normalizedPosition * travel
                    Rectangle()
                        .fill(isAtDetent(detent) ? tint : MixxTheme.separator.opacity(0.95))
                        .frame(width: 1, height: isAtDetent(detent) ? 10 : 7)
                        .position(x: detentX, y: trackHeight / 2)
                        .allowsHitTesting(false)
                }

                RoundedRectangle(cornerRadius: 4.5)
                    .fill(MixxTheme.surface)
                    .frame(width: thumbDiameter - 2, height: 20)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4.5)
                            .stroke(tint.opacity(isDragging ? 1 : 0.7), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.22), radius: 1.5, y: 1)
                    .position(x: thumbX, y: trackHeight / 2)
                    .allowsHitTesting(false)
            }
            .frame(width: geometry.size.width, height: trackHeight)
            .background {
                RoundedRectangle(cornerRadius: 7)
                    .fill(focused ? tint.opacity(0.08) : Color.clear)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(travelWidth: Double(travel)))
            .focusable(!isDisabled)
            .focused($focused)
            .onKeyPress { press in
                handleKeyPress(press)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityName)
            .accessibilityValue(valueText)
            .accessibilityHint(disabledReason ?? hintText)
            .accessibilityAdjustableAction(adjustAccessibility)
            .mixtooltip(
                title: accessibilityName,
                detail: hintText,
                disabledReason: disabledReason, priority: .helpful
            )
        }
        .frame(height: trackHeight)
    }

    private var detentLabels: some View {
        GeometryReader { geometry in
            let travel = max(1, geometry.size.width - thumbDiameter)
            ZStack {
                ForEach(kind.detents, id: \.self) { detent in
                    let normalizedPosition = CGFloat(valuePosition(for: detent))
                    let x: CGFloat = thumbDiameter / 2 + normalizedPosition * travel
                    Button {
                        setDetent(detent)
                    } label: {
                        Text(detentLabel(detent))
                            .font(MixxType.font(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(isAtDetent(detent) ? tint : Color.secondary)
                            .frame(minWidth: 22, minHeight: labelHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isDisabled)
                    .position(x: x, y: labelHeight / 2)
                    .accessibilityLabel(detentAccessibilityLabel(detent))
                    .mixtooltip(
                        title: detentAccessibilityLabel(detent),
                        detail: detentTooltip(detent),
                        disabledReason: disabledReason, priority: .helpful
                    )
                }
            }
        }
        .frame(height: labelHeight)
    }

    private var hintText: String {
        switch kind {
        case .gain:
            return "拖动调整电平；按住 Option 拖动可临时关闭定位点吸附；双击复位到 0 dB；方向键微调。"
        case .pan:
            return "拖动调整声像；按住 Option 拖动可临时关闭中心吸附；双击或点 C 复位到正中；方向键微调。"
        }
    }

    private func valuePosition(for value: Double) -> Double {
        switch kind {
        case .gain: return SendFaderMath.gainPosition(for: value)
        case .pan: return SendFaderMath.panPosition(for: value)
        }
    }

    private func isAtDetent(_ detent: Double) -> Bool {
        abs(clampedValue - detent) < 0.005 || activeDetent == detent
    }

    private func detentLabel(_ detent: Double) -> String {
        switch kind {
        case .gain: return SendFaderText.gainTick(detent)
        case .pan: return "C"
        }
    }

    private func detentAccessibilityLabel(_ detent: Double) -> String {
        switch kind {
        case .gain: return "设置发送电平 \(SendFaderText.gain(detent))"
        case .pan: return "声像居中 0"
        }
    }

    private func detentTooltip(_ detent: Double) -> String {
        switch kind {
        case .gain: return "将发送电平设为 \(SendFaderText.gain(detent))。"
        case .pan: return "将发送声像设为正中 0。"
        }
    }

    private func dragGesture(travelWidth: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                guard !isDisabled else { return }
                if !isDragging {
                    let clickCount = NSApp.currentEvent?.clickCount ?? 0
                    if clickCount >= 2 {
                        resetOrigin = value
                        pendingClickCommit = nil
                        activeDetent = nil
                        didResetDuringGesture = true
                        didMoveDuringGesture = false
                        isDragging = true
                        focused = true
                        onEditingChanged(true)
                        value = 0
                        return
                    }
                    isDragging = true
                    didResetDuringGesture = false
                    didMoveDuringGesture = false
                    focused = true
                    onEditingChanged(true)
                }
                if didResetDuringGesture { return }
                if abs(gesture.translation.width) > 2 || abs(gesture.translation.height) > 3 {
                    didMoveDuringGesture = true
                }
                let raw = rawValue(at: gesture.location.x, travelWidth: travelWidth)
                let bypass = NSEvent.modifierFlags.contains(.option)
                let result = snap(rawValue: raw, travelWidth: travelWidth, bypassSnap: bypass)
                activeDetent = result.detent
                value = result.value
            }
            .onEnded { _ in
                guard isDragging else { return }
                if didResetDuringGesture {
                    didResetDuringGesture = false
                    isDragging = false
                    onEditingChanged(false)
                    if abs(resetOrigin) > 0.0001 {
                        commit(0)
                    }
                    return
                }
                let moved = didMoveDuringGesture
                isDragging = false
                didMoveDuringGesture = false
                onEditingChanged(false)
                activeDetent = nil
                if moved {
                    pendingClickCommit = nil
                    commit(value)
                } else {
                    pendingClickCommit = PendingClickCommit(value: value)
                }
            }
    }

    private func rawValue(at x: CGFloat, travelWidth: Double) -> Double {
        let usable = max(1, travelWidth)
        let position = min(1, max(0, (Double(x) - Double(thumbDiameter / 2)) / usable))
        switch kind {
        case .gain: return SendFaderMath.gainValue(at: position)
        case .pan: return SendFaderMath.panValue(at: position)
        }
    }

    private func snap(rawValue: Double, travelWidth: Double,
                      bypassSnap: Bool) -> SendFaderSnapResult {
        switch kind {
        case .gain:
            return SendFaderMath.snappedGain(
                rawValue,
                travelWidth: travelWidth,
                activeDetent: activeDetent,
                bypassSnap: bypassSnap
            )
        case .pan:
            return SendFaderMath.snappedPan(
                rawValue,
                travelWidth: travelWidth,
                activeSnap: activeDetent == 0,
                bypassSnap: bypassSnap
            )
        }
    }

    private func rounded(_ value: Double) -> Double {
        switch kind {
        case .gain: return SendFaderMath.roundedGain(value)
        case .pan: return SendFaderMath.roundedPan(value)
        }
    }

    private func commit(_ value: Double) {
        let roundedValue = rounded(value)
        self.value = roundedValue
        onCommit(roundedValue)
    }

    private func setDetent(_ detent: Double) {
        guard !isDisabled else { return }
        pendingClickCommit = nil
        activeDetent = nil
        let roundedValue = rounded(detent)
        guard abs(roundedValue - rounded(value)) > 0.0001 else { return }
        value = roundedValue
        onCommit(roundedValue)
    }

    private func adjustByStep(_ direction: Double, shift: Bool) {
        guard !isDisabled else { return }
        pendingClickCommit = nil
        activeDetent = nil
        let step: Double
        switch kind {
        case .gain: step = shift ? 1 : 0.1
        case .pan: step = shift ? 0.10 : 0.01
        }
        let updated = rounded(value + direction * step)
        guard abs(updated - rounded(value)) > 0.0001 else { return }
        value = updated
        onCommit(updated)
    }

    private func adjustAccessibility(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment:
            adjustByStep(1, shift: false)
        case .decrement:
            adjustByStep(-1, shift: false)
        @unknown default:
            break
        }
    }

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .leftArrow, .downArrow:
            adjustByStep(-1, shift: press.modifiers.contains(.shift))
            return .handled
        case .rightArrow, .upArrow:
            adjustByStep(1, shift: press.modifiers.contains(.shift))
            return .handled
        default:
            return .ignored
        }
    }
}
