import Foundation

/// How much explanatory value a hover tooltip provides.
///
/// - `essential`: hidden interactions, domain semantics, safety or irreversible
///   consequences. The full tooltip is shown.
/// - `helpful`: a useful clarification, but not safety-critical. The concise
///   tooltip is shown.
/// - `none`: the control is self-explanatory, so no hover tooltip is installed.
///   A disabled reason is still shown while the control is unavailable.
enum TooltipPriority: String, CaseIterable, Hashable, Sendable {
    case essential
    case helpful
    case none
}

struct TooltipPresentation: Equatable, Sendable {
    let showsTooltip: Bool
    let showsAccessibilityHint: Bool
    let showsDetail: Bool
}

enum TooltipPolicy {
    static func presentation(priority: TooltipPriority, disabledReason: String?) -> TooltipPresentation {
        let showsTooltip = priority != .none || hasText(disabledReason)
        return TooltipPresentation(
            showsTooltip: showsTooltip,
            showsAccessibilityHint: showsTooltip,
            showsDetail: priority != .none
        )
    }

    static func accessibilityHint(priority: TooltipPriority,
                                  detail: String,
                                  shortcut: String?,
                                  disabledReason: String?) -> String? {
        guard presentation(priority: priority, disabledReason: disabledReason).showsAccessibilityHint else {
            return nil
        }

        let reason = disabledReason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if priority == .none {
            return reason.isEmpty ? nil : "不可用：\(reason)"
        }

        var parts: [String] = []
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedDetail.isEmpty { parts.append(trimmedDetail) }
        if let shortcut = shortcut?.trimmingCharacters(in: .whitespacesAndNewlines), !shortcut.isEmpty {
            parts.append("快捷键：\(shortcut)")
        }
        if !reason.isEmpty { parts.append("不可用：\(reason)") }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    private static func hasText(_ value: String?) -> Bool {
        !(value?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }
}
