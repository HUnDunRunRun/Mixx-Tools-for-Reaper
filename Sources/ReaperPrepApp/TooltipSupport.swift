import SwiftUI
import AppKit

struct TooltipContent: Equatable {
    var title: String
    var detail: String
    var shortcut: String?
    var disabledReason: String?
    var priority: TooltipPriority

    init(title: String,
         detail: String,
         shortcut: String? = nil,
         disabledReason: String? = nil,
         priority: TooltipPriority) {
        self.title = title
        self.detail = detail
        self.shortcut = shortcut
        self.disabledReason = disabledReason
        self.priority = priority
    }
}

extension View {
    /// Shows a custom, delayed application tooltip while the pointer is over this view.
    /// The hover sensor is independent of the control's enabled state, so disabled controls
    /// can still explain why they are unavailable.
    func mixtooltip(_ content: TooltipContent) -> some View {
        modifier(TooltipModifier(tooltip: content))
    }

    func mixtooltip(title: String,
                    detail: String,
                    shortcut: String? = nil,
                    disabledReason: String? = nil,
                    priority: TooltipPriority) -> some View {
        mixtooltip(TooltipContent(
            title: title,
            detail: detail,
            shortcut: shortcut,
            disabledReason: disabledReason,
            priority: priority
        ))
    }
}

private struct TooltipModifier: ViewModifier {
    let tooltip: TooltipContent

    @ViewBuilder
    func body(content: Content) -> some View {
        let presentation = TooltipPolicy.presentation(
            priority: tooltip.priority,
            disabledReason: tooltip.disabledReason
        )
        if presentation.showsTooltip {
            let hint = TooltipPolicy.accessibilityHint(
                priority: tooltip.priority,
                detail: tooltip.detail,
                shortcut: tooltip.shortcut,
                disabledReason: tooltip.disabledReason
            ) ?? ""
            content
                .accessibilityHint(hint)
                .overlay {
                    TooltipHoverSensor(content: tooltip)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
        } else {
            content
        }
    }
}

private struct TooltipHoverSensor: NSViewRepresentable {
    let content: TooltipContent

    func makeNSView(context: Context) -> TooltipTrackingView {
        let view = TooltipTrackingView()
        view.setContent(content)
        return view
    }

    func updateNSView(_ nsView: TooltipTrackingView, context: Context) {
        nsView.setContent(content)
    }
}

private final class TooltipTrackingView: NSView {
    private let source = UUID()
    private var content = TooltipContent(title: "", detail: "", priority: .none)
    private var trackingArea: NSTrackingArea?
    private var isHovering = false

    override var isOpaque: Bool { false }

    // Observe hover without participating in click hit-testing. The actual SwiftUI button
    // (or Menu, Picker, slider, text field) continues to receive every mouse event.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    func setContent(_ newContent: TooltipContent) {
        guard newContent != content else { return }
        content = newContent
        if isHovering {
            TooltipCenter.shared.update(source: source, content: newContent, anchor: screenAnchor())
        }
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        TooltipCenter.shared.enter(source: source, content: content, anchor: screenAnchor())
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        TooltipCenter.shared.leave(source: source)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil, isHovering {
            isHovering = false
            TooltipCenter.shared.leave(source: source)
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateTrackingAreas()
    }

    private func screenAnchor() -> NSRect {
        guard let window else { return .zero }
        return window.convertToScreen(convert(bounds, to: nil))
    }
}

@MainActor
final class TooltipCenter {
    static let shared = TooltipCenter()

    private var panel: TooltipPanel?
    private var hostingView: NSHostingView<AnyView>?
    private var pendingShow: Task<Void, Never>?
    private var pendingHide: Task<Void, Never>?
    private var hideAnimation: Task<Void, Never>?
    private var requestedSource: UUID?
    private var requestedContent: TooltipContent?
    private var requestedAnchor: NSRect = .zero
    private var visibleSource: UUID?
    private var isVisible = false
    private var lastHideAt = Date.distantPast
    private var eventMonitor: Any?
    private var observerTokens: [NSObjectProtocol] = []

    private init() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown]
        ) { [weak self] event in
            MainActor.assumeIsolated {
                self?.dismiss()
            }
            return event
        }

        let center = NotificationCenter.default
        let dismissNames: [Notification.Name] = [
            NSApplication.didResignActiveNotification,
            NSApplication.didHideNotification,
            NSWindow.didResignKeyNotification
        ]
        for name in dismissNames {
            observerTokens.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.dismiss()
                }
            })
        }
    }

    func enter(source: UUID, content: TooltipContent, anchor: NSRect) {
        pendingHide?.cancel()
        pendingHide = nil
        hideAnimation?.cancel()
        hideAnimation = nil

        if requestedSource == source, isVisible || pendingShow != nil {
            requestedContent = content
            requestedAnchor = anchor
            if isVisible, visibleSource == source {
                present(content: content, anchor: anchor, source: source, animated: false)
            }
            return
        }

        let wasVisible = isVisible
        let recentlyVisible = Date().timeIntervalSince(lastHideAt) < 0.35
        if wasVisible {
            hide(animated: false)
        }

        requestedSource = source
        requestedContent = content
        requestedAnchor = anchor
        pendingShow?.cancel()
        let delay = (wasVisible || recentlyVisible) ? 80 : 400
        pendingShow = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(delay))
            guard !Task.isCancelled, let self, self.requestedSource == source,
                  let content = self.requestedContent else { return }
            self.pendingShow = nil
            self.present(content: content, anchor: self.requestedAnchor, source: source, animated: true)
        }
    }

    func update(source: UUID, content: TooltipContent, anchor: NSRect) {
        guard requestedSource == source else { return }
        requestedContent = content
        requestedAnchor = anchor
        if isVisible, visibleSource == source {
            present(content: content, anchor: anchor, source: source, animated: false)
        }
    }

    func leave(source: UUID) {
        guard requestedSource == source else { return }
        pendingShow?.cancel()
        pendingShow = nil
        guard isVisible else {
            requestedSource = nil
            requestedContent = nil
            return
        }
        pendingHide?.cancel()
        pendingHide = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.hide(animated: true)
        }
    }

    private func dismiss() {
        pendingShow?.cancel()
        pendingShow = nil
        pendingHide?.cancel()
        pendingHide = nil
        hide(animated: false)
    }

    private func hide(animated: Bool) {
        let shouldAnimate = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        pendingShow?.cancel()
        pendingShow = nil
        pendingHide?.cancel()
        pendingHide = nil
        let wasVisible = isVisible
        isVisible = false
        requestedSource = nil
        requestedContent = nil
        visibleSource = nil

        guard wasVisible else { return }
        lastHideAt = Date()
        guard let panel else { return }
        if shouldAnimate {
            hideAnimation?.cancel()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.10
                panel.animator().alphaValue = 0
            }
            hideAnimation = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled, let self, !self.isVisible else { return }
                self.panel?.orderOut(nil)
            }
        } else {
            hideAnimation?.cancel()
            hideAnimation = nil
            panel.orderOut(nil)
            panel.alphaValue = 1
        }
    }

    private func ensurePanel() -> (TooltipPanel, NSHostingView<AnyView>) {
        if let panel, let hostingView {
            return (panel, hostingView)
        }

        let host = NSHostingView(
            rootView: AnyView(TooltipBubbleView(content: TooltipContent(title: "", detail: "", priority: .none)))
        )
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor
        host.translatesAutoresizingMaskIntoConstraints = true

        let newPanel = TooltipPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.level = .popUpMenu
        newPanel.ignoresMouseEvents = true
        newPanel.isReleasedWhenClosed = false
        newPanel.hidesOnDeactivate = true
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        newPanel.animationBehavior = .none
        newPanel.contentView = host
        newPanel.orderOut(nil)

        panel = newPanel
        hostingView = host
        return (newPanel, host)
    }

    private func present(content: TooltipContent, anchor: NSRect, source: UUID, animated: Bool) {
        let shouldAnimate = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let (panel, host) = ensurePanel()
        hideAnimation?.cancel()
        hideAnimation = nil

        host.rootView = AnyView(TooltipBubbleView(content: content))
        host.layoutSubtreeIfNeeded()
        var size = host.fittingSize
        if size.width < 120 || size.height < 20 {
            size = NSSize(width: 280, height: 72)
        }
        panel.setContentSize(size)
        host.frame = NSRect(origin: .zero, size: size)
        position(panel: panel, size: size, anchor: anchor)

        visibleSource = source
        isVisible = true
        if shouldAnimate {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.10
                panel.animator().alphaValue = 1
            }
        } else {
            panel.alphaValue = 1
            panel.orderFrontRegardless()
        }
    }

    private func position(panel: NSPanel, size: NSSize, anchor: NSRect) {
        let screen = NSScreen.screens.first(where: { $0.frame.intersects(anchor) }) ?? NSScreen.main
        guard let visible = screen?.visibleFrame else {
            panel.setFrameOrigin(NSPoint(x: anchor.midX, y: anchor.minY - size.height - 8))
            return
        }
        let gap: CGFloat = 8
        var x = anchor.midX - size.width / 2
        var y = anchor.minY - size.height - gap
        if y < visible.minY + 4 {
            y = anchor.maxY + gap
        }
        x = min(max(x, visible.minX + 4), max(visible.minX + 4, visible.maxX - size.width - 4))
        y = min(max(y, visible.minY + 4), max(visible.minY + 4, visible.maxY - size.height - 4))
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

private final class TooltipPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private struct TooltipBubbleView: View {
    let content: TooltipContent

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(content.title)
                    .font(MixxType.font(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if content.priority != .none, let shortcut = content.shortcut, !shortcut.isEmpty {
                    Text(shortcut)
                        .font(MixxType.font(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(MixxTheme.accent)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(MixxTheme.sidebar))
                        .fixedSize()
                }
            }
            if content.priority != .none, !content.detail.isEmpty {
                Text(content.detail)
                    .font(MixxType.font(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let reason = content.disabledReason, !reason.isEmpty {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(MixxType.font(size: 11))
                        .foregroundStyle(.orange)
                        .padding(.top, 1)
                    Text(reason)
                        .font(MixxType.font(size: 11, weight: .medium))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .frame(width: 280, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 9).fill(MixxTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(MixxTheme.separator, lineWidth: 1))
    }
}
