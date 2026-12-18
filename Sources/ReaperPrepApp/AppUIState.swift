import SwiftUI

@MainActor
final class AppUIState: ObservableObject {
    @Published var showSetup = false
    @Published var showHelp = false
    @Published var showTrackManager = false
}

enum MaterialWorkspaceLayout {
    static let compactBreakpoint: CGFloat = 1320
    static let regularSidebarWidth: CGFloat = 238
    static let regularInspectorWidth: CGFloat = 310
    static let compactSidebarWidth: CGFloat = 200
    static let compactInspectorWidth: CGFloat = 264
    static let dividerWidth: CGFloat = 1

    static func isCompact(forWindowWidth width: CGFloat) -> Bool {
        width < compactBreakpoint
    }

    static func sidebarWidth(forWindowWidth width: CGFloat) -> CGFloat {
        isCompact(forWindowWidth: width) ? compactSidebarWidth : regularSidebarWidth
    }

    static func inspectorWidth(forWindowWidth width: CGFloat) -> CGFloat {
        isCompact(forWindowWidth: width) ? compactInspectorWidth : regularInspectorWidth
    }

    static func contentWidth(forWindowWidth width: CGFloat) -> CGFloat {
        let available = max(0, width - sidebarWidth(forWindowWidth: width)
            - inspectorWidth(forWindowWidth: width) - (dividerWidth * 2))
        return available
    }
}

enum MaterialTableLayout {
    static let contentInset: CGFloat = 24
    static let rowOuterInset: CGFloat = 12
    static let rowInnerInset: CGFloat = 12
    static let rowHeight: CGFloat = 64
    static let tableHeaderHeight: CGFloat = 32
    static let columnSpacing: CGFloat = 8
    static let selectionWidth: CGFloat = 30
    static let playbackWidth: CGFloat = 30
    static let nameWidth: CGFloat = 138
    static let pairColumnWidth: CGFloat = 34
    static let channelWidth: CGFloat = 42
    static let durationWidth: CGFloat = 64
    static let sampleRateWidth: CGFloat = 52
    static let mixWidth: CGFloat = 162
    static let confidenceWidth: CGFloat = 38
    static let removeWidth: CGFloat = 24
    static let pairBadgeWidth: CGFloat = 20
    static let pairBadgeHeight: CGFloat = 18
    static let confidenceBadgeWidth: CGFloat = 28
    static let confidenceBadgeHeight: CGFloat = 18
    static let mixMenuWidth: CGFloat = 136
    static let searchFieldHeight: CGFloat = 36
    static let sidebarCardInnerInset: CGFloat = 12
    static let playbackOuterInset: CGFloat = 12
    static let playbackInnerInset: CGFloat = 12

    static var rowContentInset: CGFloat {
        rowOuterInset + rowInnerInset
    }

    static var baseFixedWidth: CGFloat {
        selectionWidth + playbackWidth + nameWidth + pairColumnWidth
            + channelWidth + durationWidth + sampleRateWidth + mixWidth
            + confidenceWidth + removeWidth
    }

    static var baseTableWidth: CGFloat {
        baseFixedWidth + columnSpacing * 9
    }

    static func tableWidth(forWindowWidth width: CGFloat) -> CGFloat {
        max(0, MaterialWorkspaceLayout.contentWidth(forWindowWidth: width) - rowContentInset * 2)
    }

    static func columns(forTableWidth width: CGFloat) -> MaterialColumnWidths {
        let extra = max(0, width - baseTableWidth)
        let growthWeights = selectionWidth + playbackWidth + pairColumnWidth
            + channelWidth + durationWidth + sampleRateWidth + mixWidth
            + confidenceWidth + removeWidth
        let factor = growthWeights > 0 ? extra / growthWeights : 0
        return MaterialColumnWidths(
            selection: selectionWidth + selectionWidth * factor,
            playback: playbackWidth + playbackWidth * factor,
            name: nameWidth,
            pair: pairColumnWidth + pairColumnWidth * factor,
            channel: channelWidth + channelWidth * factor,
            duration: durationWidth + durationWidth * factor,
            sampleRate: sampleRateWidth + sampleRateWidth * factor,
            mix: mixWidth + mixWidth * factor,
            confidence: confidenceWidth + confidenceWidth * factor,
            remove: removeWidth + removeWidth * factor
        )
    }

    static func columns(forWindowWidth width: CGFloat) -> MaterialColumnWidths {
        columns(forTableWidth: tableWidth(forWindowWidth: width))
    }
}

struct MaterialColumnWidths: Equatable {
    let selection: CGFloat
    let playback: CGFloat
    let name: CGFloat
    let pair: CGFloat
    let channel: CGFloat
    let duration: CGFloat
    let sampleRate: CGFloat
    let mix: CGFloat
    let confidence: CGFloat
    let remove: CGFloat

    var fixedWidth: CGFloat {
        selection + playback + name + pair + channel + duration + sampleRate
            + mix + confidence + remove
    }

    var totalWidth: CGFloat {
        fixedWidth + MaterialTableLayout.columnSpacing * 9
    }
}

enum MaterialNameMarqueePolicy {
    static let hoverDelaySeconds: Double = 0.3
    static let leadInSeconds: Double = 0.4
    static let speed: CGFloat = 32
    static let overflowTolerance: CGFloat = 0.5

    static func overflow(textWidth: CGFloat, containerWidth: CGFloat) -> CGFloat {
        max(0, textWidth - containerWidth)
    }

    static func shouldScroll(textWidth: CGFloat, containerWidth: CGFloat) -> Bool {
        overflow(textWidth: textWidth, containerWidth: containerWidth) > overflowTolerance
    }

    static func scrollDuration(textWidth: CGFloat, containerWidth: CGFloat) -> TimeInterval {
        let distance = overflow(textWidth: textWidth, containerWidth: containerWidth)
        guard distance > overflowTolerance, speed > 0 else { return 0 }
        return Double(distance / speed)
    }
}

enum MainWindowLayout {
    static let minimumWidth: CGFloat = 1200
    static let minimumSavedFrameWidth: CGFloat = 1200
    static let minimumSavedFrameHeight: CGFloat = 700

    static func isMainWindowCandidate(
        isSheet: Bool,
        hasSheetParent: Bool,
        isPanel: Bool,
        isTitled: Bool,
        hasParentWindow: Bool,
        width: CGFloat
    ) -> Bool {
        isTitled
            && !isSheet
            && !hasSheetParent
            && !isPanel
            && !hasParentWindow
            && width >= minimumWidth
    }

    static func isPlausibleSavedFrame(width: CGFloat, height: CGFloat) -> Bool {
        width >= minimumSavedFrameWidth && height >= minimumSavedFrameHeight
    }
}

enum MaterialPlaybackShortcutPolicy {
    static func shouldHandleSpace(
        isMaterialWorkspace: Bool,
        hasModalPanel: Bool,
        isEditingText: Bool,
        hasSelectedAsset: Bool,
        hasModifiers: Bool
    ) -> Bool {
        isMaterialWorkspace && !hasModalPanel && !isEditingText && hasSelectedAsset && !hasModifiers
    }
}

struct UndoRedoMenuSnapshot: Equatable {
    var canUndo = false
    var undoLabel = ""
    var canRedo = false
    var redoLabel = ""
}

@MainActor
final class UndoRedoMenuModel: ObservableObject {
    @Published private(set) var snapshot = UndoRedoMenuSnapshot()

    func update(canUndo: Bool, undoLabel: String, canRedo: Bool, redoLabel: String) {
        let next = UndoRedoMenuSnapshot(
            canUndo: canUndo,
            undoLabel: undoLabel,
            canRedo: canRedo,
            redoLabel: redoLabel
        )
        guard next != snapshot else { return }
        snapshot = next
    }
}
