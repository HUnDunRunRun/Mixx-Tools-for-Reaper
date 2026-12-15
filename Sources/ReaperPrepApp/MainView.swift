import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum Palette {
    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
    static let accent = adaptive(light: NSColor(srgbRed: 0.12, green: 0.34, blue: 0.76, alpha: 1), dark: NSColor(srgbRed: 0.42, green: 0.62, blue: 1, alpha: 1))
    static let mint = adaptive(light: NSColor(srgbRed: 0.02, green: 0.48, blue: 0.38, alpha: 1), dark: NSColor(srgbRed: 0.25, green: 0.78, blue: 0.64, alpha: 1))
    static let onAccent = adaptive(light: NSColor.white, dark: NSColor(srgbRed: 0.027, green: 0.067, blue: 0.122, alpha: 1))
    static let onMint = adaptive(light: NSColor.white, dark: NSColor(srgbRed: 0.02, green: 0.09, blue: 0.075, alpha: 1))
    static let canvas = adaptive(light: NSColor(srgbRed: 0.955, green: 0.966, blue: 0.978, alpha: 1), dark: NSColor(srgbRed: 0.075, green: 0.09, blue: 0.11, alpha: 1))
    static let sidebar = adaptive(light: NSColor(srgbRed: 0.92, green: 0.936, blue: 0.954, alpha: 1), dark: NSColor(srgbRed: 0.105, green: 0.125, blue: 0.15, alpha: 1))
    static let surface = adaptive(light: .white, dark: NSColor(srgbRed: 0.13, green: 0.155, blue: 0.185, alpha: 1))
    static let separator = adaptive(light: NSColor(srgbRed: 0.82, green: 0.85, blue: 0.89, alpha: 1), dark: NSColor(srgbRed: 0.24, green: 0.285, blue: 0.34, alpha: 1))
    static let routeActive = adaptive(light: NSColor(srgbRed: 0.122, green: 0.373, blue: 0.749, alpha: 1), dark: NSColor(srgbRed: 0.431, green: 0.659, blue: 1.0, alpha: 1))
    static let routeActiveBorder = adaptive(light: NSColor(srgbRed: 0.086, green: 0.290, blue: 0.588, alpha: 1), dark: NSColor(srgbRed: 0.612, green: 0.761, blue: 1.0, alpha: 1))
    static let routeActiveForeground = adaptive(light: NSColor.white, dark: NSColor(srgbRed: 0.027, green: 0.067, blue: 0.122, alpha: 1))
    static let routeInactiveForeground = adaptive(light: NSColor(srgbRed: 0.278, green: 0.333, blue: 0.412, alpha: 1), dark: NSColor(srgbRed: 0.780, green: 0.824, blue: 0.878, alpha: 1))
    static let routeInactiveBorder = adaptive(light: NSColor(srgbRed: 0.796, green: 0.835, blue: 0.882, alpha: 1), dark: NSColor(srgbRed: 0.322, green: 0.376, blue: 0.443, alpha: 1))
    static let routeInactiveBackground = adaptive(light: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0), dark: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.02))
    static let routeRowTint = adaptive(light: NSColor(srgbRed: 0.122, green: 0.373, blue: 0.749, alpha: 0.07), dark: NSColor(srgbRed: 0.431, green: 0.659, blue: 1.0, alpha: 0.10))
    static let masterSurface = adaptive(light: NSColor(srgbRed: 0.918, green: 0.933, blue: 0.980, alpha: 1), dark: NSColor(srgbRed: 0.082, green: 0.125, blue: 0.220, alpha: 1))
    static let masterAccent = adaptive(light: NSColor(srgbRed: 0.596, green: 0.392, blue: 0.082, alpha: 1), dark: NSColor(srgbRed: 0.961, green: 0.776, blue: 0.412, alpha: 1))
    static let masterBorder = adaptive(light: NSColor(srgbRed: 0.706, green: 0.765, blue: 0.882, alpha: 1), dark: NSColor(srgbRed: 0.243, green: 0.345, blue: 0.557, alpha: 1))
    static let folderParentSurface = adaptive(light: NSColor(srgbRed: 0.914, green: 0.957, blue: 0.945, alpha: 1), dark: NSColor(srgbRed: 0.078, green: 0.137, blue: 0.126, alpha: 1))
    static let folderParentAccent = adaptive(light: NSColor(srgbRed: 0.082, green: 0.427, blue: 0.353, alpha: 1), dark: NSColor(srgbRed: 0.365, green: 0.788, blue: 0.682, alpha: 1))
}

private enum FXPresetSource: Equatable {
    case master
    case track(name: String)

    var saveMessage: String {
        switch self {
        case .master:
            return "保存 MASTER 的插件顺序，之后可追加到 MASTER 或其他轨道。"
        case let .track(name):
            return "保存轨道“\(name)”的插件顺序，之后可追加到其他轨道或 MASTER。"
        }
    }
}

private enum PluginScope: String, CaseIterable {
    case all = "全部"
    case favorites = "收藏"
    case recent = "最近"
}

private enum RouteFilter: String, CaseIterable {
    case all = "全部"
    case withRoutes = "有路由"
    case withoutRoutes = "无路由"
}

private struct RoutingMetrics {
    let receiveCounts: [String: Int]
    let withRoutes: Int
    let onlyBase: Int
    let noOutput: Int
}

private enum StatusTone {
    case action, error, progress, success, notice

    var color: Color {
        switch self {
        case .action: return .orange
        case .error: return .red
        case .progress: return Palette.accent
        case .success: return Palette.mint
        case .notice: return .secondary
        }
    }

    var icon: String {
        switch self {
        case .action: return "exclamationmark.circle.fill"
        case .error: return "xmark.octagon.fill"
        case .progress: return "arrow.triangle.2.circlepath"
        case .success: return "checkmark.circle.fill"
        case .notice: return "info.circle.fill"
        }
    }

    var title: String {
        switch self {
        case .action: return "需要操作"
        case .error: return "发生错误"
        case .progress: return "正在处理"
        case .success: return "已完成"
        case .notice: return "状态"
        }
    }
}

private func groupTint(_ group: String) -> Color {
    switch group {
    case "DRUM MIX", "BASS MIX", "GTR MIX", "AGR MIX", "KB MIX", "ACOUSTIC PIANO MIX", "SYNTH MIX", "STRING MIX", "HORN MIX", "VOC MIX", "BV MIX", "FXS MIX": return Palette.accent
    case "UNCATEGORIZED": return .orange
    default: return Palette.mint
    }
}

private func formattedTime(_ time: TimeInterval) -> String {
    let total = max(0, Int(time))
    return total >= 3600
        ? String(format: "%d:%02d:%02d", total / 3600, (total / 60) % 60, total % 60)
        : String(format: "%02d:%02d", total / 60, total % 60)
}

private extension TrackColorPreset {
    var color: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, opacity: 1)
    }
}

private extension TrackColorValue {
    var color: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, opacity: 1)
    }
}

private enum TagHistoryFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case manual = "手动"
    case batch = "批量"
    case automatic = "自动"

    var id: String { rawValue }

    var source: TagAssignmentSource? {
        switch self {
        case .all: return nil
        case .manual: return .manual
        case .batch: return .batch
        case .automatic: return .automatic
        }
    }
}

private struct PlaybackDockView: View {
    @ObservedObject var model: SessionModel
    @ObservedObject var playback: PlaybackState
    @ObservedObject var position: PlaybackPosition

    private var asset: AudioAsset? { model.selectedAsset }

    var body: some View {
        HStack(spacing: 14) {
            Button {
                if let asset { model.play(asset) }
            } label: {
                Group {
                    if playback.isPreparing { ProgressView().controlSize(.small).tint(Palette.onAccent) }
                    else { Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 13, weight: .bold)) }
                }
                .foregroundStyle(Palette.onAccent).frame(width: 40, height: 40)
                .background(Circle().fill(asset == nil ? Palette.accent.opacity(0.35) : Palette.accent))
                .contentShape(Circle())
            }.buttonStyle(.plain).disabled(asset == nil)
                .accessibilityLabel(playback.isPlaying ? "暂停试听" : "播放试听")
                .mixtooltip(
                    title: playback.isPlaying ? "暂停试听" : "播放试听",
                    detail: "播放或暂停当前选中素材；空格键也可切换。",
                    disabledReason: asset == nil ? "请先在素材列表中选择一个素材。" : nil
                )
            Button { model.stopPlayback() } label: {
                Image(systemName: "stop.fill").font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary).frame(width: 34, height: 34).background(Circle().fill(Palette.sidebar))
            }.buttonStyle(.plain).disabled(asset == nil)
                .accessibilityLabel("停止试听")
                .mixtooltip(
                    title: "停止试听",
                    detail: "停止播放并回到当前素材开头。",
                    disabledReason: asset == nil ? "请先在素材列表中选择一个素材。" : nil
                )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(asset?.filename ?? "选择素材后试听").font(.system(size: 11, weight: .semibold)).lineLimit(1)
                    if playback.previewGainDB > 0 {
                        Text("+\(Int(playback.previewGainDB.rounded())) dB").font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(Palette.mint)
                    }
                    Spacer()
                    Text("\(formattedTime(position.currentTime)) / \(formattedTime(asset?.duration ?? 0))")
                        .font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(.secondary).monospacedDigit()
                }
                if let asset {
                    WaveformView(peaks: asset.peaks, frequencyBands: asset.frequencyBands).frame(height: 38)
                        .overlay {
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Color.clear.contentShape(Rectangle()).gesture(SpatialTapGesture().onEnded { tap in
                                        let fraction = min(1, max(0, tap.location.x / max(1, proxy.size.width)))
                                        model.seekAndPlay(to: fraction * asset.duration)
                                    })
                                    if asset.duration > 0 {
                                        Capsule().fill(Palette.accent).frame(width: 2, height: 30)
                                            .offset(x: proxy.size.width * CGFloat(min(1, position.currentTime / asset.duration)))
                                            .allowsHitTesting(false)
                                    }
                                }
                            }
                        }.mixtooltip(title: "定位试听", detail: "点击波形任意位置，从该位置开始播放。")
                    Slider(value: Binding(get: { position.currentTime }, set: { position.currentTime = $0 }),
                           in: 0...max(0.01, asset.duration), onEditingChanged: { editing in
                        position.isSeeking = editing
                        if !editing { model.seek(to: position.currentTime) }
                    }).controlSize(.mini).tint(Palette.accent)
                        .mixtooltip(title: "试听进度", detail: "拖动以调整当前素材的试听位置。")
                } else {
                    RoundedRectangle(cornerRadius: 3).fill(Palette.sidebar).frame(height: 38)
                }
            }

            Menu {
                Button("刷新输出设备") { model.refreshOutputDevices() }
                Divider()
                ForEach(playback.audioDevices) { device in
                    Button { model.chooseOutput(device.id) } label: {
                        if playback.selectedOutputID == device.id { Label(device.name, systemImage: "checkmark") }
                        else { Text(device.name) }
                    }
                }
            } label: {
                Label(playback.audioDevices.first(where: { $0.id == playback.selectedOutputID })?.name ?? "输出设备", systemImage: "hifispeaker.2")
                    .font(.system(size: 10, weight: .medium)).lineLimit(1).frame(maxWidth: 120)
            }.menuStyle(.borderlessButton).fixedSize()
                .mixtooltip(title: "输出设备", detail: "选择试听使用的音频输出设备；菜单内可刷新设备列表。")

            HStack(spacing: 7) {
                Image(systemName: "speaker.wave.2").font(.system(size: 11)).foregroundStyle(.secondary)
                Slider(value: Binding(get: { Double(playback.previewVolume) }, set: { model.setPreviewVolume(Float($0)) }), in: 0...1)
                    .frame(width: 76).tint(Palette.accent)
                    .mixtooltip(title: "试听音量", detail: "调整预览音量，不影响素材文件或 REAPER 轨道。")
                Text("\(Int((playback.previewVolume * 100).rounded()))%")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .monospacedDigit().foregroundStyle(.secondary).frame(width: 32, alignment: .trailing)
            }
        }.padding(.horizontal, 18).padding(.vertical, 11).background(Palette.sidebar)
            .overlay(alignment: .top) { Rectangle().fill(Palette.separator).frame(height: 1) }
    }
}

private struct AssetPlayButton: View {
    let asset: AudioAsset
    @ObservedObject var model: SessionModel
    @ObservedObject var playback: PlaybackState

    private var isCurrent: Bool { playback.playingID == asset.id }

    var body: some View {
        Button { model.play(asset) } label: {
            Group {
                if isCurrent && playback.isPreparing { ProgressView().controlSize(.small).tint(isCurrent && playback.isPlaying ? Palette.onMint : Palette.onAccent) }
                else { Image(systemName: isCurrent && playback.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 10, weight: .bold)) }
            }
            .foregroundStyle(isCurrent && playback.isPlaying ? Palette.onMint : Palette.onAccent).frame(width: 30, height: 30)
            .background(Circle().fill(isCurrent && playback.isPlaying ? Palette.mint : Palette.accent.opacity(0.88)))
            .contentShape(Circle())
        }.buttonStyle(.plain)
            .mixtooltip(
                title: isCurrent && playback.isPlaying ? "暂停试听" : "试听素材",
                detail: (isCurrent && playback.isPlaying ? "暂停当前素材：" : "在应用内试听：") + asset.filename
            )
    }
}

private struct FXReorderDropDelegate: DropDelegate {
    let destination: Int
    @Binding var draggedIndex: Int?
    let onMove: (Int, Int) -> Void

    func validateDrop(info: DropInfo) -> Bool { draggedIndex != nil }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool {
        guard let source = draggedIndex else { return false }
        if source != destination { onMove(source, destination) }
        draggedIndex = nil
        return true
    }
}

struct MainView: View {
    @EnvironmentObject private var model: SessionModel
    @EnvironmentObject private var uiState: AppUIState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var search = ""
    @State private var activeGroup: String?
    @State private var showWelcome = false
    @State private var showAudioDiagnostics = false
    @State private var showTagRules = false
    @State private var showTagHistory = false
    @State private var tagHistorySearch = ""
    @State private var tagHistoryFilter: TagHistoryFilter = .all
    @State private var confirmClearTagHistory = false
    @State private var confirmBatchDelete = false
    @State private var showOperationHistory = false
    @State private var showFXPresetAlert = false
    @State private var fxPresetSource: FXPresetSource?
    @State private var fxPresetSourceFXNames: [String] = []
    @State private var fxPresetPendingDeletion: FXChainPreset?
    @State private var confirmUndoLatest = false
    @State private var confirmRedoLatest = false
    @State private var showCreateTrackPrompt = false
    @State private var newTrackName = ""
    @State private var showCreateFolderPrompt = false
    @State private var newFolderName = ""
    @State private var folderChildGUIDs: [String] = []
    @State private var fxPresetName = ""
    @State private var newTagKeyword = ""
    @State private var newTagGroup = "KICK MIX"
    @State private var showRoutingMap = UserDefaults.standard.bool(forKey: PersistenceKeys.showRoutingMap)
    @State private var focusedRouteGUID: String?
    @State private var routeSearch = ""
    @State private var routeDetailGUID: String?
    @State private var batchRouteSourceIDs: Set<String> = []
    @State private var routeFilter: RouteFilter = .all
    @State private var trackSearch = ""
    @State private var pluginSearch = ""
    @State private var pluginFormatFilter = "全部"
    @State private var selectedPluginID: String?
    @State private var pluginVendorFilter = "全部厂商"
    @State private var pluginScope: PluginScope = .all
    @State private var pluginSearchDebounced = ""
    @State private var isDropTargeted = false
    private let pluginAllVendors = "全部厂商"
    @State private var focusedTrackID: String?
    @State private var syncReaperSelection = UserDefaults.standard.bool(forKey: PersistenceKeys.syncReaperSelection)
    @State private var pendingReaperSelectionGUID: String?
    @State private var draggedFXIndex: Int?
    @State private var draggedMasterFXIndex: Int?
    @State private var selectedTrackIDs: Set<String> = []
    @State private var isMasterInspectorExpanded = false
    @State private var collapsedFolderGUIDs: Set<String> = []
    @State private var editingTrackID: String?
    @State private var editingTrackName = ""
    @State private var showBatchRename = false
    @State private var batchRenameMode: BatchRenameMode = .prefix
    @State private var batchRenameText = ""
    @State private var batchFindText = ""
    @State private var batchReplaceText = ""
    @State private var sequenceStartText = "1"
    @State private var batchNumberStyle: BatchRenameNumberStyle = .arabicPadded
    @State private var batchUniformName = ""
    @State private var batchRenameError: String?
    @State private var showTrackPalette = false
    @State private var trackPaletteError: String?
    @State private var trackColorTargetIDs: Set<String> = []
    @State private var customTrackColor = Color(red: 0.25, green: 0.48, blue: 0.88)
    @State private var showGroupRename = false
    @State private var groupNameDraft = ""
    @State private var groupToRename: String?
    @State private var showCreateMixConfirmation = false
    @State private var showGroupManager = false
    @State private var groupSelection: Set<String> = []
    @State private var newGroupDraft = ""
    @State private var groupManagerMessage = ""
    @State private var confirmDeleteGroups = false
    @State private var editingGroupID: String?
    @State private var editingGroupName = ""
    @FocusState private var searchFocused: Bool
    @FocusState private var trackSearchFocused: Bool
    @FocusState private var trackNameFocused: Bool

    private var visibleAssets: [AudioAsset] {
        model.assets.filter { asset in
            let matchesGroup = activeGroup == nil || asset.tag == activeGroup
            let groupName = tagDisplayName(asset.tag)
            let matchesSearch = search.isEmpty || asset.filename.localizedCaseInsensitiveContains(search) || groupName.localizedCaseInsensitiveContains(search)
            return matchesGroup && matchesSearch
        }
    }

    private var groupCounts: [String: Int] {
        Dictionary(grouping: model.assets, by: \.tag).mapValues(\.count)
    }

    private var unassignedCount: Int { groupCounts[AudioAsset.unassignedTag, default: 0] }

    private func tagDisplayName(_ tag: String) -> String {
        tag == AudioAsset.unassignedTag ? "未分配" : (model.groupName(forID: tag) ?? tag)
    }

    private var activeGroupTitle: String {
        guard let activeGroup else { return "音频素材" }
        return model.groupName(forID: activeGroup) ?? activeGroup
    }

    private func beginRenameGroup(_ group: MixGroup) {
        groupToRename = group.id
        groupNameDraft = group.name
        showGroupRename = true
    }

    private func saveGroupRename() {
        guard let id = groupToRename else { return }
        _ = model.renameGroup(id: id, to: groupNameDraft)
        groupToRename = nil
    }

    private func beginReaperImport() {
        if !model.ambiguousTargetGroupNames.isEmpty || model.missingTargetGroupNames.isEmpty {
            model.sendToReaper()
        } else {
            showCreateMixConfirmation = true
        }
    }

    private func missingMixSummary(_ names: [String]) -> String {
        let shown = names.prefix(6).joined(separator: "、")
        return names.count > 6 ? "\(shown) 等 \(names.count) 个" : shown
    }

    private var audioDiagnosticFindings: [String] {
        guard !model.assets.isEmpty else { return [] }
        var findings: [String] = []
        let rates = Set(model.assets.map { Int($0.sampleRate.rounded()) })
        if rates.count > 1 { findings.append("采样率不统一：\(rates.sorted().map(String.init).joined(separator: " / ")) Hz") }
        let durations = model.assets.map(\.duration)
        if let shortest = durations.min(), let longest = durations.max(), longest - shortest > 0.5 {
            findings.append("音频时长差异较大：最短 \(formattedTime(shortest))，最长 \(formattedTime(longest))；请确认分轨起点与尾音")
        }
        let silent = model.assets.filter { $0.peakAmplitude < 0.0005 }
        if !silent.isEmpty { findings.append("疑似静音文件：\(silent.map(\.filename).joined(separator: "、"))") }
        let clipped = model.assets.filter { $0.peakAmplitude >= 0.999 }
        if !clipped.isEmpty { findings.append("峰值接近数字满刻度：\(clipped.map(\.filename).joined(separator: "、"))") }
        let truePeakClipped = model.assets.filter { ($0.truePeakDBTP ?? -120) > -0.1 }
        if !truePeakClipped.isEmpty { findings.append("真峰值接近 0 dBTP：\(truePeakClipped.map(\.filename).joined(separator: "、"))") }
        let unpaired = LRAutoPairer.unpairedSideFiles(model.assets)
        if !unpaired.isEmpty { findings.append("疑似未配对的 L/R 分轨：\(unpaired.joined(separator: "、"))") }
        if model.assets.filter({ $0.channels == 1 }).count > 0 && model.assets.contains(where: { $0.channels > 1 }) {
            findings.append("素材同时包含单声道与多声道文件；确认这是预期的分轨格式")
        }
        return findings
    }

    private var visibleTracks: [SessionModel.TrackSnapshot] {
        SessionModel.visibleTrackRows(
            model.monitoredTracks,
            collapsedFolderGUIDs: collapsedFolderGUIDs,
            searchQuery: trackSearch
        )
    }

    private var isTrackSearchActive: Bool {
        !trackSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func formatFilteredPlugins(from base: [SessionModel.PluginSnapshot]) -> [SessionModel.PluginSnapshot] {
        switch pluginFormatFilter {
        case "全部": return base
        case "乐器": return base.filter(\.isInstrument)
        case "其他": return base.filter { $0.format == "FX" }
        default: return base.filter { $0.format == pluginFormatFilter }
        }
    }

    private func pluginScopePlugins() -> [SessionModel.PluginSnapshot] {
        switch pluginScope {
        case .all:
            return model.reaperPlugins
        case .favorites:
            return model.reaperPlugins.filter { model.favoritePluginIDs.contains($0.id) }
        case .recent:
            let byID = Dictionary(model.reaperPlugins.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            return model.recentPluginIDs.compactMap { byID[$0] }
        }
    }

    private func pluginVendors(from formatPlugins: [SessionModel.PluginSnapshot]) -> [String] {
        var counts: [String: [String: Int]] = [:]
        for plugin in formatPlugins {
            let display = model.pluginVendorName(for: plugin)
            counts[display.lowercased(), default: [:]][display, default: 0] += 1
        }
        let vendors = counts.values.compactMap { entries -> String? in
            entries.max { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value < rhs.value }
                return lhs.key > rhs.key
            }?.key
        }
        return vendors.sorted { lhs, rhs in
            if lhs == SessionModel.PluginSnapshot.unknownVendor { return false }
            if rhs == SessionModel.PluginSnapshot.unknownVendor { return true }
            return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
        }
    }

    private func filteredPlugins(
        formatPlugins: [SessionModel.PluginSnapshot],
        vendor: String
    ) -> [SessionModel.PluginSnapshot] {
        let query = pluginSearchDebounced.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty && vendor == pluginAllVendors { return formatPlugins }
        let lowerQuery = query.lowercased()
        let typeQueries: Set<String> = [
            "vst3", "vst2", "vst", "vst3i", "vsti", "au", "aui", "js",
            "clap", "dx", "fx", "乐器", "效果", "instrument"
        ]
        let isTypeQuery = !query.isEmpty && typeQueries.contains(lowerQuery)
        return formatPlugins.filter { plugin in
            let matchesVendor = vendor == pluginAllVendors
                || model.pluginVendorName(for: plugin).caseInsensitiveCompare(vendor) == .orderedSame
            let matchesType: Bool
            switch lowerQuery {
            case "vst3": matchesType = plugin.format == "VST3"
            case "vst2", "vst": matchesType = plugin.format == "VST"
            case "vst3i": matchesType = plugin.format == "VST3" && plugin.isInstrument
            case "vsti": matchesType = plugin.format == "VST" && plugin.isInstrument
            case "au": matchesType = plugin.format == "AU"
            case "aui": matchesType = plugin.format == "AU" && plugin.isInstrument
            case "js": matchesType = plugin.format == "JS"
            case "clap": matchesType = plugin.format == "CLAP"
            case "dx": matchesType = plugin.format == "DX"
            case "fx", "效果": matchesType = plugin.format == "FX"
            case "乐器", "instrument": matchesType = plugin.isInstrument
            default: matchesType = false
            }
            let matchesSearch: Bool
            if query.isEmpty {
                matchesSearch = true
            } else if isTypeQuery {
                matchesSearch = matchesType
            } else {
                matchesSearch = plugin.fxName.localizedCaseInsensitiveContains(query)
                    || plugin.ident.localizedCaseInsensitiveContains(query)
                    || plugin.vendorDisplayName.localizedCaseInsensitiveContains(query)
            }
            return matchesVendor && matchesSearch
        }
    }

    private var selectedTracks: [SessionModel.TrackSnapshot] {
        model.monitoredTracks.filter { selectedTrackIDs.contains($0.guid) }.sorted { $0.index < $1.index }
    }

    private var focusedTrack: SessionModel.TrackSnapshot? {
        model.monitoredTracks.first(where: { $0.guid == focusedTrackID })
    }

    private var focusedRouteTrack: SessionModel.TrackSnapshot? {
        model.monitoredTracks.first(where: { $0.guid == focusedRouteGUID }) ?? model.monitoredTracks.first
    }

    private var routingIssues: [String] {
        let known = Set(model.monitoredTracks.map(\.guid))
        var issues: [String] = []
        for track in model.monitoredTracks {
            if track.routeGUIDs.contains(where: { !known.contains($0) }) {
                issues.append("\(track.name)：路由目标已不存在")
            }
            if track.routeGUIDs.contains(track.guid) { issues.append("\(track.name)：存在自路由") }
            if track.routeGUIDs.isEmpty && !track.sendsToMaster {
                issues.append("\(track.name)：没有直接输出目标")
            }
        }
        if routeGraphHasCycle { issues.append("检测到循环路由") }
        return issues
    }

    private var routeGraphHasCycle: Bool {
        RoutingGraph.hasCycle(effectiveRoutingGraph())
    }

    private func explicitRoutingGraph() -> [String: Set<String>] {
        Dictionary(uniqueKeysWithValues: model.monitoredTracks.map { ($0.guid, Set($0.routeGUIDs)) })
    }

    private func effectiveRoutingGraph() -> [String: Set<String>] {
        let tracks = model.monitoredTracks
        var parents: [String: String] = [:]
        var masterSends: Set<String> = []
        for track in tracks {
            if let parent = track.parentGUID, parent != track.guid { parents[track.guid] = parent }
            if track.sendsToMaster { masterSends.insert(track.guid) }
        }
        return RoutingGraph.effective(explicit: explicitRoutingGraph(),
                                      parentByChild: parents,
                                      sendsToMaster: masterSends)
    }

    private var statusTone: StatusTone {
        let message = model.status
        if message.contains("改用系统默认输出") { return .notice }
        if message.contains("失败") || message.contains("无法") || message.contains("找不到") || message.contains("缺少") || message.contains("不能为空") {
            return .error
        }
        if model.bridgeNeedsRestart || message.hasPrefix("REAPER 未连接") || message == "尚未安装 REAPER 桥接脚本" ||
            message.hasPrefix("已安装桥接脚本") || message.hasPrefix("已更新桥接脚本") ||
            message == "等待 REAPER 桥接脚本运行" || message.contains("请先连接 REAPER") {
            return .action
        }
        if model.isImporting || model.isReaperImporting || model.trackOperationPending ||
            message.contains("等待") || message.hasPrefix("正在") || message.hasPrefix("准备试听") {
            return .progress
        }
        if message.contains("已连接") || message.contains("已完成") || message.contains("已处理") ||
            message.contains("已载入") || message.contains("已安装") || message.contains("已更新") ||
            message.contains("已复制") || message.contains("已暂停") || message.contains("试听已停止") {
            return .success
        }
        return .notice
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Rectangle().fill(Palette.separator).frame(height: 1)
            if uiState.showTrackManager {
                trackManager.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    sidebar.frame(width: 238)
                    Rectangle().fill(Palette.separator).frame(width: 1)
                    content.frame(maxWidth: .infinity, maxHeight: .infinity)
                    Rectangle().fill(Palette.separator).frame(width: 1)
                    inspector.frame(width: 310)
                }
            }
            Rectangle().fill(Palette.separator).frame(height: 1)
            statusBar
        }
        .background(Palette.canvas)
        .sheet(isPresented: $uiState.showSetup) { setupSheet }
        .sheet(isPresented: $showWelcome) { welcomeSheet }
        .sheet(isPresented: $uiState.showHelp) {
            HelpGuideView(isPresented: $uiState.showHelp) {
                uiState.showHelp = false
                DispatchQueue.main.async { uiState.showSetup = true }
            }
        }
        .sheet(isPresented: $showAudioDiagnostics) { audioDiagnosticsSheet }
        .sheet(isPresented: $showTagRules) { tagRulesSheet }
        .sheet(isPresented: $showTagHistory) { tagAssignmentHistorySheet }
        .sheet(isPresented: $showOperationHistory) { operationHistorySheet }
        .sheet(isPresented: $showBatchRename) { batchRenameSheet }
        .sheet(isPresented: $showTrackPalette) { trackPaletteSheet }
        .sheet(isPresented: $showGroupManager) { groupManagerSheet }
        .sheet(isPresented: Binding(
            get: { routeDetailGUID != nil },
            set: { if !$0 { routeDetailGUID = nil } }
        )) {
            RouteDetailView(model: model, trackGUID: routeDetailGUID ?? "") {
                routeDetailGUID = nil
            }
        }
        .alert("保存 FX 链预设", isPresented: $showFXPresetAlert) {
            TextField("预设名称", text: $fxPresetName)
            Button("取消", role: .cancel) { resetFXPresetSave() }
            Button("保存") {
                let names = fxPresetSourceFXNames
                guard !names.isEmpty else {
                    model.status = "目标 FX 链为空，无法保存预设"
                    resetFXPresetSave()
                    return
                }
                model.saveFXChainPreset(name: fxPresetName, fxNames: names)
                resetFXPresetSave()
            }.disabled(fxPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || fxPresetSourceFXNames.isEmpty)
        } message: {
            Text(fxPresetSource?.saveMessage ?? "保存当前 FX 链的插件顺序。")
        }
        .alert("新建轨道", isPresented: $showCreateTrackPrompt) {
            TextField("轨道名称", text: $newTrackName)
            Button("取消", role: .cancel) { newTrackName = "" }
            Button("新建") {
                if model.insertTrack(name: newTrackName) { newTrackName = "" }
            }.disabled(!canManageTracks || newTrackName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } message: { Text("新轨道会追加到 REAPER 当前工程末尾。") }
        .alert("新建文件夹", isPresented: $showCreateFolderPrompt) {
            TextField("文件夹名称", text: $newFolderName)
            Button("取消", role: .cancel) { newFolderName = ""; folderChildGUIDs = [] }
            Button("新建") {
                if model.createFolder(around: folderChildGUIDs, name: newFolderName) {
                    newFolderName = ""
                    folderChildGUIDs = []
                }
            }.disabled(!canManageTracks || newFolderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || folderChildGUIDs.isEmpty)
        } message: { Text("用同一文件夹层级、连续的所选轨道创建一个新的文件夹父轨道。") }
        .confirmationDialog("撤销 REAPER 最近操作？", isPresented: $confirmUndoLatest, titleVisibility: .visible) {
            Button("撤销最近的 REAPER 操作", role: .destructive) { model.undoLastTrackOperation() }
            Button("取消", role: .cancel) { }
        } message: { Text("将撤销：\(reaperUndoName)\n\nREAPER 的撤销栈是全局的。请确认这是 Mixx Tools 提交的操作。") }
        .confirmationDialog("重做 REAPER 最近操作？", isPresented: $confirmRedoLatest, titleVisibility: .visible) {
            Button("重做最近的 REAPER 操作") { model.redoLastTrackOperation() }
            Button("取消", role: .cancel) { }
        } message: { Text("将重做：\(reaperRedoName)\n\n重做会重新执行 REAPER 全局撤销栈中的下一步。") }
        .confirmationDialog(
            "删除 FX 链预设？",
            isPresented: Binding(
                get: { fxPresetPendingDeletion != nil },
                set: { if !$0 { fxPresetPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: fxPresetPendingDeletion
        ) { preset in
            Button("删除“\(preset.name)”", role: .destructive) {
                model.deleteFXChainPreset(preset)
                fxPresetPendingDeletion = nil
            }
            Button("取消", role: .cancel) { fxPresetPendingDeletion = nil }
        } message: { preset in
            Text("预设包含 \(preset.fxNames.count) 个 FX。删除只会移除预设，不会更改当前轨道或 MASTER 的 FX 链，且无法撤销。")
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.space) {
            guard !searchFocused, let asset = model.selectedAsset else { return .ignored }
            model.play(asset)
            return .handled
        }
        .onAppear {
            model.checkForRecoveryOnLaunch()
        }
        .task {
            if !model.hasPresentedWelcomeThisLaunch {
                model.hasPresentedWelcomeThisLaunch = true
                showWelcome = true
            }
            var heartbeatTick = 0
            while !Task.isCancelled {
                model.updatePlaybackClock()
                heartbeatTick += 1
                if heartbeatTick >= 10 { model.refreshConnection(); heartbeatTick = 0 }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        .onChange(of: model.monitoredTracks) { _, tracks in
            let ids = Set(tracks.map(\.guid))
            let folderIDs = SessionModel.folderParentGUIDs(in: tracks)
            collapsedFolderGUIDs.formIntersection(folderIDs)
            let visibleIDs = Set(SessionModel.visibleTrackRows(
                tracks,
                collapsedFolderGUIDs: collapsedFolderGUIDs,
                searchQuery: ""
            ).map(\.guid))
            selectedTrackIDs.formIntersection(ids)
            batchRouteSourceIDs.formIntersection(ids)
            if let focusedTrackID, !ids.contains(focusedTrackID) { self.focusedTrackID = nil }
            if let focusedTrackID, !visibleIDs.contains(focusedTrackID) {
                self.focusedTrackID = nil
                pendingReaperSelectionGUID = nil
            }
            if let focusedRouteGUID, !ids.contains(focusedRouteGUID) { self.focusedRouteGUID = nil }
            if syncReaperSelection {
                if let pending = pendingReaperSelectionGUID {
                    if tracks.contains(where: { $0.guid == pending && $0.isSelected }) {
                        pendingReaperSelectionGUID = nil
                    }
                } else if let selected = tracks.first(where: { $0.isSelected }),
                          selected.guid != focusedTrackID,
                          visibleIDs.contains(selected.guid) {
                    focusedTrackID = selected.guid
                }
            }
        }
        .onChange(of: model.groups) { _, groups in
            guard let activeGroup, activeGroup != AudioAsset.unassignedTag else { return }
            if !groups.contains(where: { $0.id == activeGroup }) { self.activeGroup = nil }
        }
        .onChange(of: model.projectRevision) { _, _ in
            search = ""
            activeGroup = nil
            selectedTrackIDs.removeAll()
            collapsedFolderGUIDs.removeAll()
            routeSearch = ""
        }
        .onChange(of: trackSearch) { _, newValue in
            guard let focusedTrackID else { return }
            let visibleIDs = Set(SessionModel.visibleTrackRows(
                model.monitoredTracks,
                collapsedFolderGUIDs: collapsedFolderGUIDs,
                searchQuery: newValue
            ).map(\.guid))
            if !visibleIDs.contains(focusedTrackID) {
                self.focusedTrackID = nil
                pendingReaperSelectionGUID = nil
            }
        }
        .onChange(of: pluginFormatFilter) { _, _ in
            pluginVendorFilter = pluginAllVendors
        }
        .onChange(of: showRoutingMap) { _, value in
            UserDefaults.standard.set(value, forKey: PersistenceKeys.showRoutingMap)
        }
    }

    private var projectMenu: some View {
        Menu {
            Button("新建工程") { model.newProject() }
            Button("打开工程…") { model.openProject() }
            Button("从模板新建…") { model.newProjectFromTemplate() }
            Divider()
            Button("保存工程") { _ = model.saveProject() }
            Button("工程另存为…") { _ = model.saveProjectAs() }
            Button("保存为模板…") { model.saveTemplate() }
            Divider()
            Button("读取 RPP 分组…") { model.loadTemplate() }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "doc.text").font(.system(size: 11, weight: .medium))
                Text(model.currentProjectName)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1).frame(maxWidth: 140, alignment: .leading)
                if model.projectDirty {
                    Circle().fill(Color.orange).frame(width: 6, height: 6)
                }
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10).frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(Palette.sidebar))
        }
        .menuStyle(.borderlessButton).fixedSize()
        .accessibilityLabel(model.projectDirty ? "工程菜单，当前工程有未保存更改" : "工程菜单")
        .disabled(model.isOpeningProject)
        .mixtooltip(
            title: "工程",
            detail: "新建、打开、保存工程，或保存为模板；读取 RPP 分组是独立操作。",
            disabledReason: model.isOpeningProject ? "工程正在打开，完成前不能切换工程。" : nil
        )
    }

    private func toggleWindowZoom() {
        guard let window = NSApp.keyWindow?.sheetParent ?? NSApp.keyWindow ?? NSApp.mainWindow else { return }
        window.zoom(nil)
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Group {
                if let icon = NSImage(named: "AppIcon") {
                    Image(nsImage: icon).resizable().aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: "waveform.path").resizable().scaledToFit().padding(8)
                        .background(LinearGradient(colors: [Palette.accent, Palette.mint], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
            }.frame(width: 42, height: 42).clipShape(RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { toggleWindowZoom() }
                .mixtooltip(title: "窗口缩放", detail: "双击应用图标放大或还原窗口。")
            VStack(alignment: .leading, spacing: 2) {
                Text("Mixx Tools for Reaper").font(.system(size: 15, weight: .bold, design: .rounded))
                HStack(spacing: 6) {
                    Text("MIX SESSION PREP").font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(1.5).foregroundStyle(.secondary)
                    Text("v\(AppVersion.current)")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Palette.sidebar))
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { toggleWindowZoom() }
            .mixtooltip(title: "窗口缩放", detail: "双击应用名称放大或还原窗口。")
            HStack(spacing: 2) {
                modeButton("素材整理", icon: "waveform", selected: !uiState.showTrackManager) { uiState.showTrackManager = false }
                modeButton("轨道管理", icon: "slider.horizontal.3", selected: uiState.showTrackManager) { uiState.showTrackManager = true }
            }.padding(3).background(RoundedRectangle(cornerRadius: 10).fill(Palette.sidebar)).padding(.leading, 18)
            Spacer(minLength: 12)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { toggleWindowZoom() }
                .mixtooltip(title: "窗口缩放", detail: "双击顶栏空白处放大或还原窗口。")
            Button { uiState.showHelp = true } label: {
                Label("使用指南", systemImage: "questionmark.circle")
            }.buttonStyle(.bordered).controlSize(.regular)
                .mixtooltip(title: "使用指南", detail: "打开内置使用指南，按章节或关键词搜索操作说明。")
            projectMenu
            Button { uiState.showSetup = true } label: {
                HStack(spacing: 8) {
                    Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? Palette.mint : .orange).frame(width: 8, height: 8)
                    Text(connectionLabel)
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                }.padding(.horizontal, 3)
            }.buttonStyle(.bordered).controlSize(.regular)
                .mixtooltip(
                    title: "REAPER 连接",
                    detail: model.reaperReady && !model.bridgeNeedsRestart ? "查看连接状态、桥接脚本路径和当前工程信息。" : "打开连接设置，安装或重启桥接脚本以连接 REAPER。"
                )
            Button { toggleWindowZoom() } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right").frame(width: 20, height: 20)
            }.buttonStyle(.bordered)
                .accessibilityLabel("放大或还原窗口")
                .mixtooltip(title: "窗口缩放", detail: "放大或还原主窗口；也可以用 ⌘⌃F 或双击顶栏。")
            Button { model.darkMode.toggle() } label: {
                Image(systemName: model.darkMode ? "sun.max.fill" : "moon.fill").frame(width: 20, height: 20)
            }.buttonStyle(.bordered)
                .accessibilityLabel("切换明暗外观")
                .mixtooltip(title: "外观", detail: "在浅色和深色外观之间切换。")
        }.padding(.horizontal, 22).padding(.vertical, 12).background(Palette.sidebar)
    }

    private func modeButton(_ title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.system(size: 11, weight: selected ? .semibold : .medium))
                .padding(.horizontal, 13).frame(minWidth: 118, minHeight: 42)
                .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Palette.surface : .clear))
                .foregroundStyle(selected ? Palette.accent : Color.secondary)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).contentShape(Rectangle())
            .mixtooltip(
                title: title,
                detail: title == "轨道管理"
                    ? "切换到轨道管理工作区：改名、改色、效果器链和 REAPER 路由。"
                    : "切换到素材整理工作区：导入、试听、标签、分组和响度检查。"
            )
    }

    private var canManageTracks: Bool {
        model.reaperReady && !model.bridgeNeedsRestart && !model.trackOperationPending && !model.isReaperImporting
    }

    private var trackManagementDisabledReason: String? {
        if model.bridgeNeedsRestart { return "请先重启桥接脚本。" }
        if !model.reaperReady { return "请先连接 REAPER。" }
        if model.trackOperationPending { return "REAPER 正在处理上一批轨道操作。" }
        if model.isReaperImporting { return "REAPER 导入正在进行中。" }
        return nil
    }

    private var connectionLabel: String {
        if model.bridgeNeedsRestart { return "桥接脚本需重启" }
        return model.reaperReady ? "REAPER 已连接" : "连接 REAPER"
    }

    private func materialImportDisabledReason(includeRelink: Bool) -> String? {
        if model.isImporting { return "当前正在导入音频。" }
        if model.isOpeningProject { return "工程正在打开。" }
        if includeRelink && model.isRelinkingMissingAssets { return "正在重新定位缺失素材。" }
        return nil
    }

    private var reaperImportDisabledReason: String? {
        if model.bridgeNeedsRestart { return "请先重启桥接脚本。" }
        if !model.reaperReady { return "请先连接 REAPER。" }
        if model.assets.isEmpty { return "请先导入音频素材。" }
        if model.isImporting { return "音频仍在导入。" }
        if model.isOpeningProject { return "工程正在打开。" }
        if model.isReaperImporting { return "REAPER 导入正在进行中。" }
        return nil
    }

    private var trackManager: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("REAPER 轨道").font(.system(size: 21, weight: .bold, design: .rounded))
                    Text("\(model.monitoredTracks.count) 条轨道 · 单轨或多选快速改名、改色")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(.secondary)
                    TextField("搜索轨道或路由", text: $trackSearch).textFieldStyle(.plain).font(.system(size: 14))
                        .frame(minWidth: 150, maxWidth: 240).focused($trackSearchFocused)
                        .mixtooltip(title: "搜索轨道", detail: "按轨道名、插件名或路由目标筛选轨道。")
                    if !trackSearch.isEmpty {
                        Button { trackSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                            .buttonStyle(.plain).accessibilityLabel("清除轨道搜索")
                            .mixtooltip(title: "清除搜索", detail: "清空轨道和路由搜索条件。")
                    }
                }.padding(.horizontal, 11).frame(height: 36).background(RoundedRectangle(cornerRadius: 10).fill(Palette.sidebar))
                    Button { showOperationHistory = true } label: { Label("操作记录", systemImage: "clock.arrow.circlepath") }
                    .buttonStyle(.bordered).controlSize(.regular)
                    .mixtooltip(title: "操作记录", detail: "查看本应用提交的 REAPER 操作记录，以及 REAPER 撤销/重做状态。")
                    Button { model.refreshConnection() } label: { Label("刷新", systemImage: "arrow.clockwise") }
                    .buttonStyle(.bordered).controlSize(.regular)
                    .mixtooltip(title: "刷新连接", detail: "立即重新读取 REAPER 轨道、FX、选中状态和撤销栈信息。")
            }.padding(.horizontal, 22).padding(.vertical, 18)

            HStack(spacing: 7) {
                Button { showRoutingMap = false } label: {
                    Label("轨道与插件", systemImage: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .semibold)).padding(.horizontal, 12).frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: 8).fill(!showRoutingMap ? Palette.accent.opacity(0.14) : Palette.sidebar))
                        .foregroundStyle(!showRoutingMap ? Palette.accent : .secondary)
                }.buttonStyle(.plain)
                    .mixtooltip(title: "轨道与插件", detail: "查看轨道层级、FX 链、颜色和批量操作。")
                Button { showRoutingMap = true } label: {
                    Label("路由地图", systemImage: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 12, weight: .semibold)).padding(.horizontal, 12).frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: 8).fill(showRoutingMap ? Palette.accent.opacity(0.14) : Palette.sidebar))
                        .foregroundStyle(showRoutingMap ? Palette.accent : .secondary)
                }.buttonStyle(.plain)
                    .mixtooltip(title: "路由地图", detail: "查看轨道输出与发送/接收关系，批量建立或移除路由。")
                Button { toggleReaperSelectionSync() } label: {
                    Label("同步选中", systemImage: "arrow.left.arrow.right")
                        .font(.system(size: 11, weight: .medium)).padding(.horizontal, 9).frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(syncReaperSelection ? Palette.accent.opacity(0.14) : Palette.sidebar))
                        .foregroundStyle(syncReaperSelection ? Palette.accent : Color.secondary)
                }.buttonStyle(.plain)
                    .accessibilityLabel("同步 REAPER 选中轨道")
                    .accessibilityValue(syncReaperSelection ? "已开启" : "已关闭")
                    .mixtooltip(
                        title: "同步选中",
                        detail: syncReaperSelection ? "已开启：应用聚焦轨道与 REAPER 选中轨道双向同步；点击关闭。" : "已关闭：点击开启，让应用聚焦轨道与 REAPER 选中轨道双向同步。"
                    )
                Button { newTrackName = ""; showCreateTrackPrompt = true } label: {
                    Label("新建轨道", systemImage: "plus")
                        .font(.system(size: 11, weight: .medium)).padding(.horizontal, 9).frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Palette.sidebar))
                        .foregroundStyle(Color.secondary)
                }.buttonStyle(.plain).disabled(!canManageTracks)
                    .accessibilityLabel("新建轨道")
                    .mixtooltip(
                        title: "新建轨道",
                        detail: "在 REAPER 当前工程末尾新建一条空轨道。",
                        disabledReason: trackManagementDisabledReason
                    )
                Spacer()
                if showRoutingMap {
                    Label("\(model.monitoredTracks.count) 轨道 · \(routingIssues.count) 项检查", systemImage: routingIssues.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(routingIssues.isEmpty ? Palette.mint : .orange)
                }
            }.padding(.horizontal, 22).padding(.bottom, 10)

            if showRoutingMap {
                routingManager
            } else {
            if !selectedTracks.isEmpty {
                HStack(spacing: 11) {
                    Label("已选 \(selectedTracks.count) 条", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.accent)
                    Rectangle().fill(Palette.separator).frame(width: 1, height: 18)
                    Button { prepareBatchRename() } label: { Label("批量命名", systemImage: "textformat") }
                        .buttonStyle(.bordered).controlSize(.small).disabled(!canManageTracks)
                        .mixtooltip(
                            title: "批量命名",
                            detail: "按前缀、后缀、查找替换、序号、顺序前缀或统一名称，为所选轨道批量改名。",
                            disabledReason: trackManagementDisabledReason
                        )
                    batchColorMenu
                    Menu {
                        Button("用所选轨道新建文件夹…") { prepareCreateFolder() }
                            .disabled(!canCreateFolderFromSelection || !canManageTracks)
                        Button("取消所选文件夹") {
                            _ = model.unfolderTracks(selectedTracks)
                        }.disabled(!canUnfolderSelectedTracks || !canManageTracks)
                        Divider()
                        Button("删除所选轨道…", role: .destructive) {
                            _ = model.deleteTracks(selectedTracks)
                        }.disabled(!canDeleteSelectedTracks || !canManageTracks)
                    } label: {
                        Label("轨道操作", systemImage: "folder")
                    }.menuStyle(.borderlessButton).disabled(!canManageTracks)
                        .mixtooltip(
                            title: "轨道操作",
                            detail: "用同一层级、连续的轨道新建文件夹、取消文件夹，或删除所选轨道。",
                            disabledReason: trackManagementDisabledReason
                        )
                    Button { selectedTrackIDs.removeAll() } label: {
                        Label("取消选择", systemImage: "xmark.circle")
                    }.buttonStyle(.bordered).controlSize(.small)
                        .mixtooltip(title: "取消选择", detail: "清除当前勾选的轨道。")
                    Spacer()
                    if model.trackOperationPending {
                        ProgressView().controlSize(.small)
                        Text("等待 REAPER 更新…").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 22).padding(.vertical, 10).background(Palette.accent.opacity(0.06))
            }

            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Button { toggleAllVisibleTracks() } label: {
                            Image(systemName: allVisibleTracksSelected ? "checkmark.square.fill" : "square")
                                .font(.system(size: 16)).foregroundStyle(Palette.accent).frame(width: 30, height: 32)
                        }.buttonStyle(.plain)
                            .accessibilityLabel("全选或取消选择当前筛选结果")
                            .accessibilityValue(allVisibleTracksSelected ? "已全选" : "未全选")
                            .mixtooltip(title: "全选当前轨道", detail: "勾选或取消勾选当前搜索筛选结果中的所有轨道。")
                        Text("轨道 / FX 插件").frame(maxWidth: .infinity, alignment: .leading)
                        Text("颜色").frame(width: 95, alignment: .leading)
                    }.font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                        .padding(.horizontal, 18).padding(.vertical, 11).background(Palette.sidebar)
                    if !model.reaperReady {
                        VStack(spacing: 12) {
                            Image(systemName: "cable.connector").font(.system(size: 28)).foregroundStyle(Palette.accent)
                            Text("连接 REAPER 后显示工程轨道").font(.system(size: 16, weight: .semibold))
                            Text("名称、插件链、颜色、轨道层级和输出路由会自动同步。")
                                .font(.system(size: 13)).foregroundStyle(.secondary)
                            Button("连接设置") { uiState.showSetup = true }.buttonStyle(.borderedProminent).tint(Palette.accent)
                                .mixtooltip(title: "连接设置", detail: "打开 REAPER 桥接安装、重启和连接状态说明。")
                        }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        masterBusRow
                        if isMasterInspectorExpanded {
                            masterInspectorPanel
                        }
                        if visibleTracks.isEmpty {
                            ContentUnavailableView("没有匹配的轨道", systemImage: "line.3.horizontal.decrease.circle", description: Text(trackSearch.isEmpty ? "当前工程没有普通轨道。" : "试试其他轨道名称或路由。"))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ScrollView {
                                LazyVStack(spacing: 0) {
                                    ForEach(visibleTracks) { track in trackRow(track) }
                                }.padding(.horizontal, 12)
                            }.scrollIndicators(.visible)
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                Rectangle().fill(Palette.separator).frame(width: 1)
                pluginBrowser.frame(width: 360).frame(maxHeight: .infinity)
            }.background(Palette.canvas)
            }

            HStack(spacing: 8) {
                Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? Palette.mint : .orange).frame(width: 8, height: 8)
                Text(model.trackOperationPending || model.bridgeNeedsRestart || statusTone == .error || statusTone == .action ? model.status : "轨道、插件链和颜色每秒同步；更改可在 REAPER 中撤销。")
                    .font(.system(size: 12, weight: model.bridgeNeedsRestart || statusTone == .error || statusTone == .action ? .semibold : .regular))
                    .foregroundStyle(model.bridgeNeedsRestart || statusTone == .error ? .red : statusTone == .action ? .orange : .secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Text("\(visibleTracks.count) / \(model.monitoredTracks.count) 条轨道")
                    .font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
            }.padding(.horizontal, 18).padding(.vertical, 10).background(Palette.sidebar)
        }
        .disabled(model.isOpeningProject)
    }

    private var allVisibleTracksSelected: Bool {
        !visibleTracks.isEmpty && visibleTracks.allSatisfy { selectedTrackIDs.contains($0.guid) }
    }

    private func routingMetrics() -> RoutingMetrics {
        var receiveCounts: [String: Int] = [:]
        for track in model.monitoredTracks {
            for destination in track.routeGUIDs {
                receiveCounts[destination, default: 0] += 1
            }
        }
        var withRoutes = 0
        var onlyBase = 0
        var noOutput = 0
        for track in model.monitoredTracks {
            let explicit = track.routeGUIDs.count + receiveCounts[track.guid, default: 0] > 0
            if explicit {
                withRoutes += 1
            } else if track.parentGUID != nil || track.sendsToMaster {
                onlyBase += 1
            } else {
                noOutput += 1
            }
        }
        return RoutingMetrics(receiveCounts: receiveCounts, withRoutes: withRoutes, onlyBase: onlyBase, noOutput: noOutput)
    }

    private func routingHasExplicit(_ track: SessionModel.TrackSnapshot, metrics: RoutingMetrics) -> Bool {
        track.routeGUIDs.count + metrics.receiveCounts[track.guid, default: 0] > 0
    }

    private func baseOutputLabel(_ track: SessionModel.TrackSnapshot) -> String {
        if track.parentGUID != nil { return "父级" }
        if track.sendsToMaster { return "MASTER" }
        return "无输出"
    }

    private func routingMapRow(_ track: SessionModel.TrackSnapshot, metrics: RoutingMetrics) -> some View {
        let focused = focusedRouteGUID == track.guid
        let batchSelected = batchRouteSourceIDs.contains(track.guid)
        let trackColor = track.hasCustomColor
            ? Color(.sRGB, red: Double(track.colorRed) / 255, green: Double(track.colorGreen) / 255, blue: Double(track.colorBlue) / 255, opacity: 1)
            : Palette.separator
        let sendCount = track.routeGUIDs.count
        let receiveCount = metrics.receiveCounts[track.guid, default: 0]
        let hasExplicit = routingHasExplicit(track, metrics: metrics)
        let matchesFilter: Bool
        switch routeFilter {
        case .all: matchesFilter = true
        case .withRoutes: matchesFilter = hasExplicit
        case .withoutRoutes: matchesFilter = !hasExplicit
        }
        return HStack(spacing: 8) {
            Button { toggleBatchRouteSource(track) } label: {
                Image(systemName: batchSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(batchSelected ? Palette.accent : Color.secondary.opacity(0.6))
                    .frame(width: 22, height: 30)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("选为批量路由来源")
                .mixtooltip(title: "选为路由来源", detail: "勾选此轨道作为批量路由来源；右侧可一次编辑多条来源。")
                .accessibilityValue(batchSelected ? "已选择" : "未选择")

            Button { focusedRouteGUID = track.guid } label: {
                HStack(spacing: 10) {
                    Text(String(format: "%02d", track.index + 1)).font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary).frame(width: 24, alignment: .trailing)
                    RoundedRectangle(cornerRadius: 2).fill(trackColor).frame(width: 4, height: 22)
                    if track.depth > 0 {
                        Image(systemName: "arrow.turn.down.right").font(.system(size: 10)).foregroundStyle(Palette.accent)
                    }
                    Text(track.name).font(.system(size: 12, weight: .semibold)).lineLimit(1).foregroundStyle(.primary)
                    Text("\(track.channels)ch").font(.system(size: 9, design: .monospaced)).foregroundStyle(.tertiary)
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }.buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .leading)
                .mixtooltip(title: "查看此轨道", detail: "在右侧打开这条轨道的路由设置。")

            routeDetailButton(track, sendCount: sendCount, receiveCount: receiveCount, hasExplicit: hasExplicit)
            if !hasExplicit {
                Text(baseOutputLabel(track) == "无输出" ? "无输出" : "仅\(baseOutputLabel(track))")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .mixtooltip(title: "基础输出", detail: "当前轨道没有显式路由时的默认输出：\(baseOutputLabel(track))。")
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .padding(.leading, CGFloat(min(track.depth, 5)) * 16)
        .background(RoundedRectangle(cornerRadius: 10)
            .fill(focused ? Palette.accent.opacity(0.1) : batchSelected ? Palette.accent.opacity(0.05) : hasExplicit ? Palette.routeRowTint : Palette.surface))
        .contentShape(Rectangle())
        .opacity(matchesFilter ? 1 : 0.3)
    }

    private func routeDetailButton(_ track: SessionModel.TrackSnapshot, sendCount: Int, receiveCount: Int, hasExplicit: Bool) -> some View {
        let foreground = hasExplicit ? Palette.routeActiveForeground : Palette.routeInactiveForeground
        let background = hasExplicit ? Palette.routeActive : Palette.routeInactiveBackground
        let border = hasExplicit ? Palette.routeActiveBorder : Palette.routeInactiveBorder
        let label = HStack(spacing: 5) {
            Image(systemName: "arrow.triangle.branch").font(.system(size: 10, weight: .semibold))
            Text("ROUTE").font(.system(size: 10, weight: .bold))
            Text("↑\(sendCount) ↓\(receiveCount)")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 10).frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 8).fill(background))
        .overlay(
            RoundedRectangle(cornerRadius: 8).strokeBorder(
                border,
                style: StrokeStyle(lineWidth: 1, dash: hasExplicit ? [] : [4, 3])
            )
        )
        .contentShape(RoundedRectangle(cornerRadius: 8))
        return Button { routeDetailGUID = track.guid } label: { label }
            .buttonStyle(.plain)
            .accessibilityLabel("路由详情，发送 \(sendCount) 条，接收 \(receiveCount) 条")
            .mixtooltip(
                title: "路由详情",
                detail: "显式发送 \(sendCount) 条，接收 \(receiveCount) 条。点击查看发送、接收和基础输出。"
            )
    }

    private var routingManager: some View {
        let metrics = routingMetrics()
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("路由地图").font(.system(size: 17, weight: .bold, design: .rounded))
                    Text("按 REAPER 轨道层级浏览每条轨道的直接输出；选择轨道后可添加或移除连接。")
                        .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.padding(16)
                HStack(spacing: 8) {
                    Button { toggleAllRoutingSources() } label: {
                        Image(systemName: allRoutingSourcesSelected ? "checkmark.square.fill" : "square")
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(Palette.accent)
                    }.buttonStyle(.plain)
                        .accessibilityLabel("全选或取消全选路由来源")
                        .accessibilityValue(allRoutingSourcesSelected ? "已全选" : "未全选")
                        .mixtooltip(title: "全选路由来源", detail: "勾选或取消勾选全部轨道作为批量路由来源。")
                    Text(batchRouteSourceIDs.isEmpty
                         ? "勾选来源轨道；右侧直接点击目标即可路由"
                         : "已选 \(batchRouteSourceIDs.count) 条来源 · 右侧直接点击目标即可批量路由")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                    if !batchRouteSourceIDs.isEmpty {
                        Button("清除") { batchRouteSourceIDs.removeAll() }
                            .buttonStyle(.plain).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                            .mixtooltip(title: "清除路由来源", detail: "清除当前勾选的批量路由来源。")
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "cursorarrow.click").font(.system(size: 11)).foregroundStyle(.tertiary)
                        .mixtooltip(title: "批量路由提示", detail: "勾选多条来源后，在右侧目标列表点击母线即可批量建立或移除连接；未勾选时编辑当前聚焦轨道。")
                }.padding(.horizontal, 16).padding(.bottom, 8)
                HStack(spacing: 8) {
                    Circle().fill(Palette.routeActive).frame(width: 6, height: 6)
                    Text("有路由 \(metrics.withRoutes) · 仅基础输出 \(metrics.onlyBase) · 无输出 \(metrics.noOutput)")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 6)
                    Text("↑ 发送 · ↓ 接收").font(.system(size: 9, weight: .medium)).foregroundStyle(Palette.routeActive)
                    Picker("路由筛选", selection: $routeFilter) {
                        ForEach(RouteFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented).frame(width: 205).controlSize(.small)
                        .mixtooltip(title: "路由筛选", detail: "全部、有路由或无路由；不匹配的轨道只淡化，保留文件夹层级。")
                }.padding(.horizontal, 16).padding(.bottom, 10)
                if !routingIssues.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("发现 \(routingIssues.count) 项需要检查", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(.orange)
                        ForEach(Array(routingIssues.prefix(4).enumerated()), id: \.offset) { _, issue in
                            Text("• \(issue)").font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                        }
                        if routingIssues.count > 4 { Text("另有 \(routingIssues.count - 4) 项").font(.system(size: 9)).foregroundStyle(.tertiary) }
                    }.padding(11).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.08)))
                        .padding(.horizontal, 12).padding(.bottom, 10)
                }
                HStack {
                    Text("轨道与总线").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    Text("输出目标").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                }.padding(.horizontal, 16).padding(.vertical, 9).background(Palette.sidebar)
                if model.monitoredTracks.isEmpty {
                    ContentUnavailableView("尚无轨道数据", systemImage: "point.3.connected.trianglepath.dotted", description: Text("连接 REAPER 并运行桥接脚本后，路由结构会显示在这里。"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 7) {
                            ForEach(model.monitoredTracks) { track in routingMapRow(track, metrics: metrics) }
                        }.padding(12)
                    }.scrollIndicators(.visible)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            Rectangle().fill(Palette.separator).frame(width: 1)
            routeInspector.frame(width: 340).frame(maxHeight: .infinity)
        }.background(Palette.canvas)
            .onAppear {
                let ids = Set(model.monitoredTracks.map(\.guid))
                batchRouteSourceIDs.formIntersection(ids)
            }
            .onChange(of: model.monitoredTracks) { _, tracks in
                let ids = Set(tracks.map(\.guid))
                batchRouteSourceIDs.formIntersection(ids)
            }
    }

    private var routeInspector: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !activeRouteSources.isEmpty {
                let sources = activeRouteSources
                let batchMode = sources.count > 1
                let explicitGraph = explicitRoutingGraph()
                let cycleGraph = effectiveRoutingGraph()
                let destinations = model.monitoredTracks.filter { destination in
                    sources.contains(where: { $0.guid != destination.guid }) &&
                    (routeSearch.isEmpty || destination.name.localizedCaseInsensitiveContains(routeSearch))
                }
                let states = Dictionary(uniqueKeysWithValues: destinations.map { destination in
                    (destination.guid, routeState(for: destination, sources: sources,
                                                  explicit: explicitGraph, cycleGraph: cycleGraph))
                })
                let explicitSendCount = sources.reduce(0) { $0 + $1.routeGUIDs.count }
                VStack(alignment: .leading, spacing: 11) {
                    Text(batchMode ? "批量路由设置" : "路由设置")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    VStack(alignment: .leading, spacing: 5) {
                        if sources.count == 1, let source = sources.first {
                            Text(source.name).font(.system(size: 14, weight: .semibold)).lineLimit(2)
                            Text("直接输出目标").font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                            if !source.routeDescription.isEmpty {
                                Text(source.routeDescription)
                                    .font(.system(size: 9)).foregroundStyle(Palette.routeActive)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            let receiveCount = model.monitoredTracks.filter { $0.routeGUIDs.contains(source.guid) }.count
                            Text("显式发送 \(source.routeGUIDs.count) · 接收 \(receiveCount) · 基础输出 \(baseOutputLabel(source))")
                                .font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                            if source.routeGUIDs.isEmpty && receiveCount == 0 {
                                Text("此轨道尚无显式路由；点击右侧目标轨道添加。")
                                    .font(.system(size: 9)).foregroundStyle(.tertiary)
                            }
                        } else {
                            Text("已选 \(sources.count) 条来源").font(.system(size: 14, weight: .semibold))
                            Text(sources.map(\.name).joined(separator: "、"))
                                .font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Text(batchMode ? "点击右侧目标轨道：对全部来源建立连接；全部已连接时再点一次会断开。" : "点击目标轨道添加或移除发送。")
                            .font(.system(size: 9)).foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Palette.surface))
                    masterRouteRow(sources)
                    if explicitSendCount > 0 {
                        HStack(spacing: 8) {
                            Label("显式发送 \(explicitSendCount) 条", systemImage: "arrow.triangle.branch")
                                .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                            Spacer()
                            Button("清空所选发送…", systemImage: "trash") {
                                _ = model.clearSends(sources)
                            }.buttonStyle(.bordered).controlSize(.small).disabled(!canManageTracks)
                                .mixtooltip(
                                    title: "清空所选发送",
                                    detail: "移除所选来源的全部显式发送；MASTER / 父级基础输出和接收关系不受影响，确认后作为一次 REAPER 撤销。",
                                    disabledReason: trackManagementDisabledReason
                                )
                        }
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("搜索目标轨道", text: $routeSearch).textFieldStyle(.plain).font(.system(size: 12))
                            .mixtooltip(title: "搜索目标轨道", detail: "按名称筛选右侧可添加的发送目标。")
                        if !routeSearch.isEmpty {
                            Button { routeSearch = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                            }.buttonStyle(.plain).accessibilityLabel("清除目标搜索")
                                .mixtooltip(title: "清除目标搜索", detail: "清空目标轨道搜索条件。")
                        }
                    }.padding(9).background(RoundedRectangle(cornerRadius: 9).fill(Palette.sidebar)).padding(.top, 2)
                }.padding(14)

                Text("发送到轨道").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading).background(Palette.sidebar)
                ScrollView {
                    LazyVStack(spacing: 5) {
                        ForEach(destinations) { destination in
                            routeAggregateRow(destination, state: states[destination.guid] ?? (0, 0, true))
                        }
                    }.padding(12)
                }.scrollIndicators(.visible)
            } else {
                ContentUnavailableView("选择一条轨道", systemImage: "arrow.triangle.branch",
                                       description: Text("从左侧路由地图中选择来源轨道。"))
            }
        }.background(Palette.sidebar.opacity(0.55))
    }

    private var batchRouteSourceTracks: [SessionModel.TrackSnapshot] {
        model.monitoredTracks.filter { batchRouteSourceIDs.contains($0.guid) }.sorted { $0.index < $1.index }
    }

    private var activeRouteSources: [SessionModel.TrackSnapshot] {
        let selected = batchRouteSourceTracks
        if !selected.isEmpty { return selected }
        if let focused = focusedRouteTrack { return [focused] }
        return []
    }

    private var allRoutingSourcesSelected: Bool {
        !model.monitoredTracks.isEmpty && model.monitoredTracks.allSatisfy { batchRouteSourceIDs.contains($0.guid) }
    }

    private func toggleAllRoutingSources() {
        if allRoutingSourcesSelected { batchRouteSourceIDs.removeAll() }
        else { batchRouteSourceIDs = Set(model.monitoredTracks.map(\.guid)) }
    }

    private func toggleBatchRouteSource(_ track: SessionModel.TrackSnapshot) {
        if batchRouteSourceIDs.contains(track.guid) { batchRouteSourceIDs.remove(track.guid) }
        else { batchRouteSourceIDs.insert(track.guid) }
    }

    /// Connection state of one destination across all active sources.
    private func routeState(for destination: SessionModel.TrackSnapshot,
                            sources: [SessionModel.TrackSnapshot],
                            explicit: [String: Set<String>],
                            cycleGraph: [String: Set<String>]) -> (applicable: Int, connected: Int, blocked: Bool) {
        let applicable = sources.filter { $0.guid != destination.guid }
        guard !applicable.isEmpty else { return (0, 0, true) }
        let connected = applicable.filter { $0.routeGUIDs.contains(destination.guid) }
        let missing = applicable.filter { !$0.routeGUIDs.contains(destination.guid) }
        var blocked = false
        if !missing.isEmpty {
            let plan = RouteBatchPlanner.additions(
                sourceGUIDs: missing.map(\.guid),
                destinationGUIDs: [destination.guid],
                existing: explicit,
                cycleGraph: cycleGraph
            )
            blocked = plan.edges.isEmpty
        }
        return (applicable.count, connected.count, blocked)
    }

    /// One click applies to every active source:
    /// none -> connect all, partial -> fill the missing safe links,
    /// all -> disconnect all.
    private func toggleRouteTo(_ destination: SessionModel.TrackSnapshot) {
        let applicable = activeRouteSources.filter { $0.guid != destination.guid }
        guard !applicable.isEmpty, canManageTracks else { return }
        let connected = applicable.filter { $0.routeGUIDs.contains(destination.guid) }
        if connected.count == applicable.count {
            let commands = applicable.map {
                ReaperTrackCommand.sendRoute(guid: $0.guid, destinationGUID: destination.guid, enabled: false)
            }
            _ = model.applyTrackOperations(commands)
            return
        }
        let missing = applicable.filter { !$0.routeGUIDs.contains(destination.guid) }
        let plan = RouteBatchPlanner.additions(
            sourceGUIDs: missing.map(\.guid),
            destinationGUIDs: [destination.guid],
            existing: explicitRoutingGraph(),
            cycleGraph: effectiveRoutingGraph()
        )
        let commands = plan.edges.map {
            ReaperTrackCommand.sendRoute(guid: $0.0, destinationGUID: $0.1, enabled: true)
        }
        guard !commands.isEmpty else {
            model.status = "无法添加到“\(destination.name)”：会形成循环路由或没有可添加的来源"
            return
        }
        if model.applyTrackOperations(commands), plan.skipped > 0 {
            model.status = "已添加 \(commands.count) 条到“\(destination.name)”；跳过 \(plan.skipped) 条循环/自身组合"
        }
    }

    private func toggleMasterForActiveSources() {
        let sources = activeRouteSources
        guard !sources.isEmpty, canManageTracks else { return }
        let allOn = sources.allSatisfy(\.sendsToMaster)
        let desired = !allOn
        let commands = sources
            .filter { $0.sendsToMaster != desired }
            .map { ReaperTrackCommand.masterSend(guid: $0.guid, enabled: desired) }
        guard !commands.isEmpty else { return }
        _ = model.applyTrackOperations(commands)
    }

    private func routeAggregateRow(_ destination: SessionModel.TrackSnapshot,
                                   state: (applicable: Int, connected: Int, blocked: Bool)) -> some View {
        let isSource = activeRouteSources.contains { $0.guid == destination.guid }
        let allConnected = state.applicable > 0 && state.connected == state.applicable
        let partial = state.connected > 0 && state.connected < state.applicable
        let subtitle: String
        if state.blocked {
            subtitle = "添加会形成循环路由"
        } else if state.applicable > 1 {
            subtitle = "\(state.applicable) 条来源 · 已连接 \(state.connected)"
        } else {
            subtitle = destination.depth > 0 ? "子轨道 · \(destination.channels)ch" : "\(destination.channels)ch · FX \(destination.fxCount)"
        }
        let trailing = state.blocked ? "循环" : allConnected ? "已连接" : partial ? "补齐" : "添加"
        return Button { toggleRouteTo(destination) } label: {
            HStack(spacing: 10) {
                Image(systemName: allConnected ? "checkmark.circle.fill" : partial ? "circle.lefthalf.filled" : "circle")
                    .font(.system(size: 16))
                    .foregroundStyle(allConnected ? Palette.mint : partial ? Palette.accent : Color.secondary.opacity(0.55))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(destination.name).font(.system(size: 11, weight: .semibold)).foregroundStyle(.primary).lineLimit(1)
                        if isSource {
                            Text("也是来源").font(.system(size: 8, weight: .semibold))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(Palette.accent.opacity(0.14)))
                                .foregroundStyle(Palette.accent)
                        }
                    }
                    Text(subtitle).font(.system(size: 9))
                        .foregroundStyle(state.blocked ? Color.orange : partial ? Palette.accent : Color.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                Text(trailing).font(.system(size: 9, weight: .medium))
                    .foregroundStyle(allConnected ? Palette.mint : partial ? Palette.accent : .secondary)
            }.padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 9).fill(Palette.surface))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!canManageTracks || state.blocked)
            .mixtooltip(
                title: "发送到：\(destination.name)",
                detail: subtitle + "；点击" + trailing + "。",
                disabledReason: !canManageTracks ? trackManagementDisabledReason : (state.blocked ? "此连接会形成循环路由或没有可用来源。" : nil)
            )
    }

    private func masterRouteRow(_ sources: [SessionModel.TrackSnapshot]) -> some View {
        let total = sources.count
        let on = sources.filter(\.sendsToMaster).count
        let allOn = total > 0 && on == total
        let partial = on > 0 && on < total
        let title = sources.allSatisfy { $0.parentGUID == nil } ? "MASTER 主输出" : "MASTER / 父级输出"
        return Button { toggleMasterForActiveSources() } label: {
            HStack(spacing: 10) {
                Image(systemName: allOn ? "checkmark.circle.fill" : partial ? "circle.lefthalf.filled" : "circle")
                    .font(.system(size: 16))
                    .foregroundStyle(allOn ? Palette.mint : partial ? Palette.accent : Color.secondary.opacity(0.55))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 11, weight: .semibold))
                    Text(total > 1 ? "\(on) / \(total) 条来源已开启"
                         : (sources.first?.parentGUID == nil ? "REAPER 主输出通道" : "B_MAINSEND · 发送到父级文件夹"))
                        .font(.system(size: 9)).foregroundStyle(.secondary)
                }
                Spacer()
                Text(allOn ? "已连接" : partial ? "补齐" : "添加").font(.system(size: 9, weight: .medium))
                    .foregroundStyle(allOn ? Palette.mint : partial ? Palette.accent : .secondary)
            }.padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 9).fill(Palette.surface))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!canManageTracks)
            .mixtooltip(
                title: title,
                detail: total > 1 ? "对所选来源统一开启或关闭基础输出（\(on) / \(total) 已开启）。" : (sources.first?.parentGUID == nil ? "切换当前轨道的 REAPER 主输出发送。" : "切换当前轨道的 B_MAINSEND；子轨道的 B_MAINSEND 发送到父级文件夹。"),
                disabledReason: trackManagementDisabledReason
            )
    }

    private var pluginBrowser: some View {
        let scopedPlugins = pluginScopePlugins()
        let formatPlugins = formatFilteredPlugins(from: scopedPlugins)
        let vendors = pluginVendors(from: formatPlugins)
        let effectiveVendor = vendors.contains(pluginVendorFilter) ? pluginVendorFilter : pluginAllVendors
        let plugins = filteredPlugins(formatPlugins: formatPlugins, vendor: effectiveVendor)
        let selected = plugins.first(where: { $0.id == selectedPluginID }) ?? plugins.first
        let insertionTargets = SessionModel.pluginInsertionTargets(
            selectedTracks: selectedTracks,
            focusedTrack: focusedTrack
        )
        let insertionTitle: String
        if insertionTargets.count > 1 {
            insertionTitle = "插入到 \(insertionTargets.count) 条所选轨道"
        } else if !selectedTracks.isEmpty {
            insertionTitle = "插入到所选轨道"
        } else {
            insertionTitle = "插入到当前轨道"
        }
        let insertionDetail = insertionTargets.count > 1
            ? "把当前选中的插件插入到 \(insertionTargets.count) 条已选轨道的 FX 链末尾；整批作为一次 REAPER 撤销。"
            : "把当前选中的插件插入到目标轨道的 FX 链末尾。"
        let insertionDisabledReason: String?
        if !canManageTracks {
            insertionDisabledReason = trackManagementDisabledReason
        } else if insertionTargets.isEmpty {
            insertionDisabledReason = "请先勾选至少一条轨道，或点击一条轨道展开 FX 链。"
        } else if selected == nil {
            insertionDisabledReason = "请先在插件库中选择一个插件。"
        } else {
            insertionDisabledReason = nil
        }
        let masterInsertionDisabledReason: String?
        if !canManageTracks {
            masterInsertionDisabledReason = trackManagementDisabledReason
        } else if selected == nil {
            masterInsertionDisabledReason = "请先在插件库中选择一个插件。"
        } else {
            masterInsertionDisabledReason = nil
        }
        let vendorBinding = Binding(
            get: { effectiveVendor },
            set: { pluginVendorFilter = $0 }
        )
        let emptyPluginTitle: String
        let emptyPluginIcon: String
        let emptyPluginDescription: String
        if pluginScope == .favorites && model.favoritePluginIDs.isEmpty {
            emptyPluginTitle = "还没有收藏插件"
            emptyPluginIcon = "star"
            emptyPluginDescription = "点击插件右侧的星标即可收藏。"
        } else if pluginScope == .recent && model.recentPluginIDs.isEmpty {
            emptyPluginTitle = "还没有最近使用的插件"
            emptyPluginIcon = "clock"
            emptyPluginDescription = "插入插件后会出现在这里。"
        } else {
            emptyPluginTitle = "没有匹配的插件"
            emptyPluginIcon = "magnifyingglass"
            emptyPluginDescription = effectiveVendor == pluginAllVendors
                ? "更改格式、范围或搜索词。"
                : "当前厂商筛选：\(effectiveVendor)。清除厂商或更改搜索词。"
        }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("插件库").font(.system(size: 19, weight: .bold))
                    Text("REAPER 已扫描 · \(model.reaperPlugins.count) 个可用插件")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button { model.requestPluginCatalogRefresh() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.bordered).disabled(!model.reaperReady || model.bridgeNeedsRestart)
                    .accessibilityLabel("刷新插件目录")
                    .mixtooltip(
                        title: "刷新插件目录",
                        detail: "请求 REAPER 重新扫描并返回当前可用插件。",
                        disabledReason: !model.reaperReady ? "请先连接 REAPER。" : (model.bridgeNeedsRestart ? "请先重启桥接脚本。" : nil)
                    )
            }.padding(16)

            HStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("搜索名称、厂商或类型", text: $pluginSearch).textFieldStyle(.plain).font(.system(size: 13))
                        .mixtooltip(title: "搜索插件", detail: "按插件名称、厂商或类型筛选插件库。")
                    if !pluginSearch.isEmpty {
                        Button { pluginSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain)
                            .mixtooltip(title: "清除搜索", detail: "清空插件名称、厂商和类型搜索条件。")
                    }
                }.padding(.horizontal, 11).frame(height: 37)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Palette.sidebar))
                Button {
                    pluginScope = pluginScope == .favorites ? .all : .favorites
                } label: {
                    Image(systemName: pluginScope == .favorites ? "star.fill" : "star")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(pluginScope == .favorites ? Palette.accent : Color.secondary)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(
                            pluginScope == .favorites ? Palette.accent.opacity(0.12) : Palette.sidebar
                        ))
                }.buttonStyle(.plain).accessibilityLabel("只看收藏插件")
                    .mixtooltip(title: "收藏插件", detail: pluginScope == .favorites ? "正在只看收藏插件；点击恢复全部插件。" : "点击只显示已收藏的插件。")
                Button {
                    pluginScope = pluginScope == .recent ? .all : .recent
                } label: {
                    Image(systemName: pluginScope == .recent ? "clock.fill" : "clock")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(pluginScope == .recent ? Palette.accent : Color.secondary)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(
                            pluginScope == .recent ? Palette.accent.opacity(0.12) : Palette.sidebar
                        ))
                }.buttonStyle(.plain).accessibilityLabel("只看最近使用的插件")
                    .mixtooltip(title: "最近使用", detail: pluginScope == .recent ? "正在只看最近使用的插件；点击恢复全部插件。" : "点击只显示最近插入过的插件。")
            }.padding(.horizontal, 14)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(["全部", "VST3", "VST", "AU", "JS", "CLAP", "DX", "乐器", "其他"], id: \.self) { format in
                        Button(format) { pluginFormatFilter = format }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Capsule().fill(pluginFormatFilter == format ? Palette.accent.opacity(0.16) : Palette.sidebar))
                            .foregroundStyle(pluginFormatFilter == format ? Palette.accent : Color.secondary)
                            .buttonStyle(.plain)
                            .mixtooltip(
                                title: "插件格式：\(format)",
                                detail: format == "全部" ? "显示所有格式的插件。" : "只显示 \(format) 格式的插件；上方的厂商筛选会随格式更新。"
                            )
                    }
                }.padding(.horizontal, 14).padding(.vertical, 11)
            }

            HStack(spacing: 8) {
                Image(systemName: "building.2").font(.system(size: 11)).foregroundStyle(.secondary)
                Text("厂商").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                Picker("厂商", selection: vendorBinding) {
                    Text(pluginAllVendors).tag(pluginAllVendors)
                    ForEach(vendors, id: \.self) { vendor in
                        Text(vendor).tag(vendor)
                    }
                }.pickerStyle(.menu).labelsHidden().controlSize(.small)
                    .frame(maxWidth: 210, alignment: .leading)
                    .disabled(vendors.isEmpty)
                    .mixtooltip(
                        title: "厂商筛选",
                        detail: "先在插件格式筛选后，再按当前格式下可用的厂商筛选。",
                        disabledReason: vendors.isEmpty ? "当前格式下没有可筛选的厂商。" : nil
                    )
                Text("\(plugins.count) 个")
                    .font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(.tertiary)
                Spacer(minLength: 2)
                if effectiveVendor != pluginAllVendors {
                    Button("清除厂商") { pluginVendorFilter = pluginAllVendors }
                        .buttonStyle(.plain).font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                        .mixtooltip(title: "清除厂商", detail: "取消厂商筛选，恢复当前格式下的全部厂商。")
                }
            }.padding(.horizontal, 14).padding(.bottom, 10)

            Rectangle().fill(Palette.separator).frame(height: 1)
            if model.reaperPlugins.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: model.bridgeNeedsRestart ? "arrow.triangle.2.circlepath" : "puzzlepiece.extension")
                        .font(.system(size: 25)).foregroundStyle(Palette.accent)
                    Text(model.bridgeNeedsRestart ? "更新桥接脚本以读取插件" : "等待 REAPER 插件目录")
                        .font(.system(size: 14, weight: .semibold))
                    Text(model.bridgeNeedsRestart ? "在 REAPER 中重新运行 ReaperPrep 脚本。" : "插件由 REAPER 扫描并提供，包含可用的 VST、AU、JS 等格式。")
                        .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }.padding(22).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if plugins.isEmpty {
                ContentUnavailableView(
                    emptyPluginTitle,
                    systemImage: emptyPluginIcon,
                    description: Text(emptyPluginDescription)
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 5) {
                        ForEach(plugins) { plugin in
                            let isSelected = selected?.id == plugin.id
                            let isFavorite = model.favoritePluginIDs.contains(plugin.id)
                            HStack(spacing: 2) {
                                Button { selectedPluginID = plugin.id } label: {
                                    HStack(spacing: 10) {
                                        RoundedRectangle(cornerRadius: 6).fill(isSelected ? Palette.accent : Palette.sidebar)
                                            .frame(width: 34, height: 34)
                                            .overlay(Image(systemName: "puzzlepiece.extension").font(.system(size: 14)).foregroundStyle(isSelected ? Palette.onAccent : Palette.accent))
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(plugin.fxName).font(.system(size: 12, weight: .semibold)).foregroundStyle(.primary).lineLimit(1)
                                            Text([plugin.format, plugin.isInstrument ? "乐器" : nil, model.pluginVendorName(for: plugin)]
                                                .compactMap { $0 }.joined(separator: "  ·  "))
                                                .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                        if isSelected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.accent) }
                                    }.padding(8)
                                    .background(RoundedRectangle(cornerRadius: 9).fill(isSelected ? Palette.accent.opacity(0.09) : .clear))
                                    .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                    .accessibilityLabel(plugin.fxName)
                                    .mixtooltip(title: "选择插件", detail: "选择此插件；下方可插入到已勾选的轨道，未勾选时使用当前展开轨道；MASTER 面板展开时也可单独插入到 MASTER。")
                                Button { model.toggleFavoritePlugin(plugin) } label: {
                                    Image(systemName: isFavorite ? "star.fill" : "star")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(isFavorite ? Color.yellow : Color.secondary.opacity(0.65))
                                        .frame(width: 28, height: 34)
                                        .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                    .accessibilityLabel(isFavorite ? "取消收藏插件" : "收藏插件")
                                    .mixtooltip(title: isFavorite ? "取消收藏" : "收藏插件", detail: isFavorite ? "从收藏中移除此插件。" : "收藏此插件，方便在收藏范围中查看。")
                            }
                        }
                    }.padding(10)
                }.scrollIndicators(.visible)
            }

            Rectangle().fill(Palette.separator).frame(height: 1)
            VStack(alignment: .leading, spacing: 10) {
                if insertionTargets.count == 1, let track = insertionTargets.first {
                    HStack(spacing: 6) {
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                        Text(track.name)
                    }.font(.system(size: 12, weight: .semibold)).foregroundStyle(.primary).lineLimit(1)
                } else if insertionTargets.count > 1 {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("已选 \(insertionTargets.count) 条轨道")
                    }.font(.system(size: 12, weight: .semibold)).foregroundStyle(.primary)
                } else {
                    Text(isMasterInspectorExpanded && model.reaperReady
                        ? "勾选轨道或展开轨道 FX 链；也可插入到 MASTER"
                        : "勾选轨道，或点击一条轨道展开 FX 链")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                }
                Button {
                    guard let plugin = selected else { return }
                    model.insertPlugin(plugin, on: insertionTargets)
                } label: {
                    Label(insertionTitle, systemImage: "plus.rectangle.on.rectangle")
                        .frame(maxWidth: .infinity).frame(height: 38)
                }.buttonStyle(.borderedProminent).tint(Palette.accent)
                    .disabled(!canManageTracks || insertionTargets.isEmpty || selected == nil)
                    .mixtooltip(
                        title: insertionTitle,
                        detail: insertionDetail,
                        disabledReason: insertionDisabledReason
                    )
                if isMasterInspectorExpanded && model.reaperReady {
                    Button {
                        guard let plugin = selected else { return }
                        model.insertMasterPlugin(plugin)
                    } label: {
                        Label("插入到 MASTER", systemImage: "speaker.wave.2.fill")
                            .frame(maxWidth: .infinity).frame(height: 34)
                    }.buttonStyle(.bordered).tint(Palette.masterAccent)
                        .disabled(!canManageTracks || selected == nil)
                        .mixtooltip(
                            title: "插入到 MASTER",
                            detail: "把当前选中的插件插入到 MASTER FX 链末尾；不会改变已勾选轨道的插入目标，整批操作可作为一次 REAPER 撤销。",
                            disabledReason: masterInsertionDisabledReason
                        )
                }
            }.padding(14).background(Palette.surface)
        }.background(Palette.surface)
        .task(id: pluginSearch) {
            try? await Task.sleep(for: .milliseconds(160))
            guard !Task.isCancelled else { return }
            pluginSearchDebounced = pluginSearch
        }
    }

    private func toggleAllVisibleTracks() {
        let ids = Set(visibleTracks.map(\.guid))
        if ids.isSubset(of: selectedTrackIDs) { selectedTrackIDs.subtract(ids) }
        else { selectedTrackIDs.formUnion(ids) }
    }

    private var directMasterTrackCount: Int {
        SessionModel.directMasterTrackCount(in: model.monitoredTracks)
    }

    private var masterFXListHeight: CGFloat {
        let visibleRows = min(max(model.masterBus.fxNames.count, 1), 5)
        return CGFloat(visibleRows) * 38
    }

    private func beginSavingFXPreset(source: FXPresetSource, fxNames: [String]) {
        fxPresetSource = source
        fxPresetSourceFXNames = fxNames
        fxPresetName = ""
        showFXPresetAlert = true
    }

    private func resetFXPresetSave() {
        fxPresetName = ""
        fxPresetSource = nil
        fxPresetSourceFXNames = []
    }

    private var masterBusRow: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
                isMasterInspectorExpanded.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Palette.masterAccent)
                    .frame(width: 4, height: 34)
                Image(systemName: "pin.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.masterAccent)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("MASTER")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Palette.masterAccent)
                        Text("总线")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    Text("工程主输出 · 固定置顶 · \(model.masterBus.fxCount) 个 FX · \(directMasterTrackCount) 条直达 MASTER")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    Text("固定")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.masterAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Palette.masterAccent.opacity(0.12), in: Capsule())
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Palette.masterAccent)
                        .rotationEffect(.degrees(isMasterInspectorExpanded ? 90 : 0))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(Palette.masterSurface)
            .overlay(alignment: .top) {
                Rectangle().fill(Palette.masterBorder.opacity(0.7)).frame(height: 1)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(Palette.masterBorder).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("MASTER 总线，工程主输出，固定置顶，\(model.masterBus.fxCount) 个 FX，\(directMasterTrackCount) 条轨道直达 MASTER，\(isMasterInspectorExpanded ? "已展开" : "已折叠")")
        .accessibilityHint("点击切换 MASTER FX 链面板。")
        .mixtooltip(
            title: "MASTER 总线 · \(model.masterBus.fxCount) 个 FX",
            detail: "工程主输出，固定显示在轨道列表顶部，不随轨道滚动，也不会被搜索或文件夹折叠隐藏。点击\(isMasterInspectorExpanded ? "收起" : "展开") MASTER FX 链面板；当前有 \(model.masterBus.fxCount) 个 FX，\(directMasterTrackCount) 条顶层轨道直达 MASTER。"
        )
    }

    private var masterInspectorPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "slider.horizontal.3").foregroundStyle(Palette.masterAccent)
                Text("MASTER FX 链").font(.system(size: 12, weight: .semibold))
                Text("\(model.masterBus.fxCount) 个插件").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                Text("· \(directMasterTrackCount) 条直达").font(.system(size: 10)).foregroundStyle(.tertiary)
                Spacer()
                Text("可用 ↑ ↓ 调整顺序").font(.system(size: 10)).foregroundStyle(.tertiary)
                masterFXPresetMenu
            }
            if model.masterBus.fxNames.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle").foregroundStyle(Palette.masterAccent)
                    Text("MASTER 尚未插入插件；在右侧插件库选中插件后点击“插入到 MASTER”。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }.padding(.vertical, 4)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(model.masterBus.fxNames.enumerated()), id: \.offset) { index, name in
                            let enabled = model.masterBus.fxEnabled.indices.contains(index)
                                ? model.masterBus.fxEnabled[index]
                                : true
                            masterFXRow(index: index, name: name, enabled: enabled)
                        }
                    }.padding(.vertical, 1)
                }.frame(height: masterFXListHeight)
                    .scrollIndicators(.visible)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.masterSurface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Palette.masterBorder).frame(height: 1)
        }
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
    }

    private var masterFXPresetMenu: some View {
        Menu {
            Button("保存 MASTER 链为预设…") {
                beginSavingFXPreset(source: .master, fxNames: model.masterBus.fxNames)
            }.disabled(model.masterBus.fxNames.isEmpty)
            Button("复制 MASTER 链到所选轨道") {
                _ = model.copyMasterFXChain(to: selectedTracks)
            }.disabled(model.masterBus.fxNames.isEmpty || selectedTracks.isEmpty || !canManageTracks)
            Divider()
            Button("旁通 MASTER 全部 FX") {
                _ = model.setAllMasterFX(enabled: false)
            }.disabled(!canManageTracks || model.masterBus.fxNames.isEmpty)
            Button("启用 MASTER 全部 FX") {
                _ = model.setAllMasterFX(enabled: true)
            }.disabled(!canManageTracks || model.masterBus.fxNames.isEmpty)
            Button("移除 MASTER 全部 FX", role: .destructive) {
                _ = model.removeAllMasterFX()
            }.disabled(!canManageTracks || model.masterBus.fxNames.isEmpty)
            if !model.fxChainPresets.isEmpty {
                Divider()
                ForEach(model.fxChainPresets) { preset in
                    Button("追加到 MASTER：\(preset.name)") {
                        _ = model.applyFXChainPresetToMaster(preset)
                    }.disabled(!canManageTracks)
                }
                Menu("删除预设") {
                    ForEach(model.fxChainPresets) { preset in
                        Button(preset.name, role: .destructive) {
                            fxPresetPendingDeletion = preset
                        }.disabled(!canManageTracks)
                    }
                }
            }
        } label: {
            Label("MASTER FX 预设", systemImage: "square.stack.3d.up")
                .font(.system(size: 10, weight: .medium))
        }.menuStyle(.borderlessButton).fixedSize().disabled(!canManageTracks)
            .mixtooltip(
                title: "MASTER FX 预设",
                detail: "保存或应用 MASTER 的 FX 链，把 MASTER FX 复制到已勾选轨道，或整批旁通、启用、移除 MASTER FX。",
                disabledReason: trackManagementDisabledReason
            )
    }

    private func masterFXRow(index: Int, name: String, enabled: Bool) -> some View {
        HStack(spacing: 9) {
            Text(String(format: "%02d", index + 1))
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 23, alignment: .trailing)
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 12))
                .foregroundStyle(enabled ? Palette.masterAccent : .secondary)
            Text(name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .foregroundStyle(.primary)
            Spacer(minLength: 4)
            Button {
                _ = model.setMasterFXEnabled(index: index, enabled: !enabled)
            } label: {
                Image(systemName: "power").frame(width: 25, height: 25)
                    .foregroundStyle(enabled ? Palette.masterAccent : Color.secondary)
            }
                .buttonStyle(.bordered).controlSize(.mini).disabled(!canManageTracks)
                .accessibilityLabel(enabled ? "旁通 MASTER 插件" : "启用 MASTER 插件")
                .mixtooltip(
                    title: enabled ? "旁通插件" : "启用插件",
                    detail: enabled ? "暂时旁通 MASTER 的此插件，保留它在 FX 链中的位置。" : "重新启用 MASTER 的此插件。",
                    disabledReason: trackManagementDisabledReason
                )
            Button {
                _ = model.moveMasterFX(from: index, to: index - 1)
            } label: {
                Image(systemName: "arrow.up").frame(width: 25, height: 25)
            }
                .buttonStyle(.bordered).controlSize(.mini).disabled(index == 0 || !canManageTracks)
                .mixtooltip(
                    title: "上移插件",
                    detail: "将此插件在 MASTER FX 链中向前移动一位。",
                    disabledReason: !canManageTracks
                        ? trackManagementDisabledReason
                        : (index == 0 ? "已经是 MASTER FX 链中的第一个插件。" : nil)
                )
            Button {
                _ = model.moveMasterFX(from: index, to: index + 1)
            } label: {
                Image(systemName: "arrow.down").frame(width: 25, height: 25)
            }
                .buttonStyle(.bordered).controlSize(.mini)
                .disabled(index == model.masterBus.fxNames.count - 1 || !canManageTracks)
                .mixtooltip(
                    title: "下移插件",
                    detail: "将此插件在 MASTER FX 链中向后移动一位。",
                    disabledReason: !canManageTracks
                        ? trackManagementDisabledReason
                        : (index == model.masterBus.fxNames.count - 1 ? "已经是 MASTER FX 链中的最后一个插件。" : nil)
                )
            Button {
                _ = model.removeMasterFX(index: index)
            } label: {
                Image(systemName: "trash").frame(width: 25, height: 25)
            }
                .buttonStyle(.bordered).controlSize(.mini).disabled(!canManageTracks)
                .accessibilityLabel("移除 MASTER 插件")
                .mixtooltip(
                    title: "移除插件",
                    detail: "从 MASTER 的 FX 链中移除此插件；本批操作可撤销。",
                    disabledReason: trackManagementDisabledReason
                )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 7).fill(Palette.surface))
        .opacity(draggedMasterFXIndex == index ? 0.45 : (enabled ? 1 : 0.55))
        .onDrag {
            draggedMasterFXIndex = index
            return NSItemProvider(object: String(index) as NSString)
        }
        .onDrop(of: [UTType.plainText], delegate: FXReorderDropDelegate(
            destination: index,
            draggedIndex: $draggedMasterFXIndex,
            onMove: { from, to in
                guard canManageTracks else { return }
                _ = model.moveMasterFX(from: from, to: to)
            }
        ))
    }

    private func trackRow(_ track: SessionModel.TrackSnapshot) -> some View {
        let selected = selectedTrackIDs.contains(track.guid)
        let isEditing = editingTrackID == track.guid
        let isFocused = focusedTrackID == track.guid
        let isFolderParent = isFolderParentTrack(track)
        let hasHierarchy = isFolderParent || track.depth > 0
        let rowColor = track.hasCustomColor
            ? Color(.sRGB, red: Double(track.colorRed) / 255, green: Double(track.colorGreen) / 255, blue: Double(track.colorBlue) / 255, opacity: 1)
            : Color.clear
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    if selected { selectedTrackIDs.remove(track.guid) } else { selectedTrackIDs.insert(track.guid) }
                } label: {
                    Image(systemName: selected ? "checkmark.square.fill" : "square").font(.system(size: 17))
                        .foregroundStyle(selected ? Palette.accent : Color.secondary.opacity(0.65)).frame(width: 30, height: 40)
                }.buttonStyle(.plain)
                    .accessibilityLabel("选择轨道进行批量操作")
                    .accessibilityValue(selected ? "已选择" : "未选择")
                    .mixtooltip(title: "勾选轨道", detail: "勾选此轨道以使用批量命名、改色、文件夹和删除操作。")
                Text(String(format: "%02d", track.index + 1)).font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary).frame(width: 27, alignment: .trailing)
                RoundedRectangle(cornerRadius: 3).fill(rowColor).frame(width: 5, height: 44)

                if isEditing {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            if hasHierarchy { trackHierarchyControl(track) }
                            TextField("轨道名称", text: $editingTrackName)
                                .textFieldStyle(.roundedBorder).font(.system(size: 14)).focused($trackNameFocused)
                                .onSubmit { commitTrackRename(track) }
                                .mixtooltip(title: "轨道名称", detail: "输入新的轨道名称并按回车保存。")
                            Button("保存") { commitTrackRename(track) }
                                .buttonStyle(.borderedProminent).controlSize(.small).tint(Palette.accent)
                                .mixtooltip(title: "保存轨道名", detail: "把新名称提交到 REAPER；空名称不会保存。")
                            Button("取消") { editingTrackID = nil }.buttonStyle(.bordered).controlSize(.small)
                                .mixtooltip(title: "取消改名", detail: "放弃本次编辑并恢复原轨道名。")
                        }
                        trackMetadata(track)
                    }.frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
                } else {
                    HStack(alignment: .top, spacing: 6) {
                        if hasHierarchy {
                            trackHierarchyControl(track)
                                .padding(.top, 2)
                        }
                        Button { toggleFocusedTrack(track) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(track.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).foregroundStyle(.primary)
                                trackMetadata(track)
                            }
                            .padding(.vertical, 5)
                            .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .mixtooltip(
                            title: isFocused ? "收起 FX 链" : "展开 FX 链",
                            detail: isFocused ? "收起 FX 链并取消当前聚焦轨道。" : "展开此轨道的 FX 链，并在右侧插件库中显示可用插件。"
                        )
                    }

                    Button("改名", systemImage: "pencil") {
                        editingTrackID = track.guid
                        editingTrackName = track.name
                        DispatchQueue.main.async { trackNameFocused = true }
                    }.buttonStyle(.bordered).controlSize(.small).disabled(!canManageTracks)
                        .mixtooltip(
                            title: "轨道改名",
                            detail: "编辑这条轨道的名称并提交到 REAPER。",
                            disabledReason: trackManagementDisabledReason
                        )
                }
                singleColorButton(for: track).frame(width: 100, alignment: .leading)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 78)
            .background(
                ZStack {
                    if isFolderParent { Palette.folderParentSurface }
                    if isFocused { Palette.accent.opacity(0.09) }
                    else if selected { Palette.accent.opacity(0.045) }
                }
            )
            .overlay(alignment: .leading) {
                if isFolderParent {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Palette.folderParentAccent.opacity(0.9))
                        .frame(width: 3)
                        .padding(.vertical, 10)
                        .padding(.leading, 4)
                }
            }

          if isFocused {
              fxChainRow(track)
          }
          Rectangle().fill(Palette.separator).frame(height: 1).padding(.leading, 48)
        }
        .opacity(model.reaperReady ? 1 : 0.72)
    }

    @ViewBuilder
    private func trackIndentGuides(_ track: SessionModel.TrackSnapshot) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<min(track.depth, 6), id: \.self) { level in
                RoundedRectangle(cornerRadius: 1).fill(Palette.separator)
                    .frame(width: 1, height: 23).padding(.leading, level == 0 ? 0 : 6)
            }
        }.fixedSize()
    }

    @ViewBuilder
    private func trackHierarchyControl(_ track: SessionModel.TrackSnapshot) -> some View {
        HStack(spacing: 4) {
            if track.depth > 0 { trackIndentGuides(track) }
            if isFolderParentTrack(track) {
                folderDisclosureButton(track)
                Image(systemName: "folder.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.folderParentAccent)
            } else if track.depth > 0 {
                Image(systemName: "arrow.turn.down.right").font(.system(size: 11, weight: .medium)).foregroundStyle(Palette.accent)
            }
        }.fixedSize()
    }

    private func folderDisclosureButton(_ track: SessionModel.TrackSnapshot) -> some View {
        let collapsed = isFolderCollapsed(track)
        return Button {
            toggleFolderCollapse(track)
        } label: {
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Palette.folderParentAccent)
                .rotationEffect(.degrees(collapsed ? 0 : 90))
                .frame(width: 20, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isTrackSearchActive)
        .accessibilityLabel(collapsed ? "展开文件夹 \(track.name)" : "折叠文件夹 \(track.name)")
        .accessibilityHint("显示或隐藏此文件夹内的子轨道。")
        .mixtooltip(
            title: collapsed ? "展开文件夹" : "折叠文件夹",
            detail: collapsed ? "显示该文件夹内的全部子轨道。" : "折叠该文件夹内的全部子轨道，已勾选的隐藏轨道仍会参与批量操作。",
            disabledReason: isTrackSearchActive ? "搜索时显示全部匹配轨道；清除搜索后可折叠。" : nil
        )
    }

    private func isFolderCollapsed(_ track: SessionModel.TrackSnapshot) -> Bool {
        !isTrackSearchActive && collapsedFolderGUIDs.contains(track.guid)
    }

    private func toggleFolderCollapse(_ track: SessionModel.TrackSnapshot) {
        guard isFolderParentTrack(track), !isTrackSearchActive else { return }
        let willCollapse = !collapsedFolderGUIDs.contains(track.guid)
        var next = collapsedFolderGUIDs
        if willCollapse { next.insert(track.guid) } else { next.remove(track.guid) }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
            collapsedFolderGUIDs = next
        }
        guard willCollapse, let focusedTrackID else { return }
        let visibleIDs = Set(SessionModel.visibleTrackRows(
            model.monitoredTracks,
            collapsedFolderGUIDs: next,
            searchQuery: ""
        ).map(\.guid))
        if !visibleIDs.contains(focusedTrackID) {
            self.focusedTrackID = nil
            pendingReaperSelectionGUID = nil
        }
    }

    private func trackMetadata(_ track: SessionModel.TrackSnapshot) -> some View {
        HStack(spacing: 8) {
            Text("\(track.channels) ch · FX \(track.fxCount)")
            if isFolderParentTrack(track) {
                Text(folderSummaryText(track)).foregroundStyle(Palette.folderParentAccent)
            }
            if !track.routeDescription.isEmpty { Text("→ \(track.routeDescription)").lineLimit(1) }
            if track.isSelected {
                HStack(spacing: 3) {
                    Image(systemName: "cursorarrow.rays")
                    Text("REAPER 选中")
                }.foregroundStyle(Palette.accent)
            }
        }.font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
    }

    private func folderSummaryText(_ track: SessionModel.TrackSnapshot) -> String {
        let count = SessionModel.descendantCount(of: track.guid, in: model.monitoredTracks)
        return isFolderCollapsed(track) ? "已折叠 \(count) 条子轨" : "文件夹 · \(count) 条子轨"
    }

    private func toggleFocusedTrack(_ track: SessionModel.TrackSnapshot) {
        let newFocus = focusedTrackID == track.guid ? nil : track.guid
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
            focusedTrackID = newFocus
        }
        guard syncReaperSelection, let newFocus else { return }
        pendingReaperSelectionGUID = newFocus
        guard model.selectTrackInReaper(guid: newFocus) else {
            pendingReaperSelectionGUID = nil
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if pendingReaperSelectionGUID == newFocus {
                pendingReaperSelectionGUID = nil
            }
        }
    }

    private func toggleReaperSelectionSync() {
        syncReaperSelection.toggle()
        UserDefaults.standard.set(syncReaperSelection, forKey: PersistenceKeys.syncReaperSelection)
        pendingReaperSelectionGUID = nil
        guard syncReaperSelection else { return }
        if let selected = model.monitoredTracks.first(where: { $0.isSelected }),
           selected.guid != focusedTrackID {
            focusedTrackID = selected.guid
        }
    }

    private func isFolderParentTrack(_ track: SessionModel.TrackSnapshot) -> Bool {
        model.monitoredTracks.contains { $0.parentGUID == track.guid }
    }

    private var canCreateFolderFromSelection: Bool {
        SessionModel.folderCreationError(for: selectedTracks, allTracks: model.monitoredTracks) == nil
    }

    private var canUnfolderSelectedTracks: Bool {
        selectedTracks.contains { isFolderParentTrack($0) }
    }

    private var canDeleteSelectedTracks: Bool {
        !selectedTracks.isEmpty && selectedTracks.allSatisfy { !isFolderParentTrack($0) }
    }

    private func prepareCreateFolder() {
        if let error = SessionModel.folderCreationError(for: selectedTracks, allTracks: model.monitoredTracks) {
            model.status = error
            return
        }
        folderChildGUIDs = selectedTracks.map(\.guid)
        newFolderName = "新建文件夹"
        showCreateFolderPrompt = true
    }

    private var reaperUndoName: String {
        StatusMenuContentBuilder.reaperOperationName(
            model.reaperUndoDescription,
            fallback: StatusMenuContentBuilder.undoFallbackName
        )
    }

    private var reaperRedoName: String {
        StatusMenuContentBuilder.reaperOperationName(
            model.reaperRedoDescription,
            fallback: StatusMenuContentBuilder.redoFallbackName
        )
    }

    private func fxBatchTargets(for track: SessionModel.TrackSnapshot) -> [SessionModel.TrackSnapshot] {
        selectedTracks.isEmpty ? [track] : selectedTracks
    }

    private func fxChainRow(_ track: SessionModel.TrackSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "slider.horizontal.3").foregroundStyle(Palette.accent)
                Text("FX 链").font(.system(size: 12, weight: .semibold))
                Text("\(track.fxNames.count) 个插件").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                Spacer()
                Text("可用 ↑ ↓ 调整顺序").font(.system(size: 10)).foregroundStyle(.tertiary)
                Menu {
                    Button("保存当前链为预设…") {
                        beginSavingFXPreset(source: .track(name: track.name), fxNames: track.fxNames)
                    }.disabled(track.fxNames.isEmpty)
                    Button("复制此 FX 链到所选轨道") {
                        _ = model.copyFXChain(from: track, to: selectedTracks)
                    }.disabled(track.fxNames.isEmpty || !selectedTracks.contains(where: { $0.guid != track.guid }) || !canManageTracks)
                    Divider()
                    Button(selectedTracks.isEmpty ? "旁通此轨道 FX" : "旁通所选轨道 FX") {
                        _ = model.setAllFX(enabled: false, on: fxBatchTargets(for: track))
                    }.disabled(!canManageTracks || !fxBatchTargets(for: track).contains(where: { !$0.fxNames.isEmpty }))
                    Button(selectedTracks.isEmpty ? "启用此轨道 FX" : "启用所选轨道 FX") {
                        _ = model.setAllFX(enabled: true, on: fxBatchTargets(for: track))
                    }.disabled(!canManageTracks || !fxBatchTargets(for: track).contains(where: { !$0.fxNames.isEmpty }))
                    Button(selectedTracks.isEmpty ? "移除此轨道全部 FX" : "移除所选轨道全部 FX", role: .destructive) {
                        _ = model.removeAllFX(from: fxBatchTargets(for: track))
                    }.disabled(!canManageTracks || !fxBatchTargets(for: track).contains(where: { !$0.fxNames.isEmpty }))
                    if !model.fxChainPresets.isEmpty {
                        Divider()
                        ForEach(model.fxChainPresets) { preset in
                            Button("追加：\(preset.name)") {
                                let targets = selectedTracks.isEmpty ? [track] : selectedTracks
                                model.applyFXChainPreset(preset, to: targets)
                            }
                        }
                        Menu("删除预设") {
                            ForEach(model.fxChainPresets) { preset in
                                Button(preset.name, role: .destructive) { fxPresetPendingDeletion = preset }
                            }
                        }
                    }
                } label: {
                    Label("FX 预设", systemImage: "square.stack.3d.up")
                        .font(.system(size: 10, weight: .medium))
                }.menuStyle(.borderlessButton).fixedSize().disabled(!canManageTracks)
                    .mixtooltip(
                        title: "FX 预设",
                        detail: "保存、复制、旁通、启用或移除此轨道的 FX 链；预设可追加到所选轨道。",
                        disabledReason: trackManagementDisabledReason
                    )
            }
            if track.fxNames.isEmpty {
                Text("此轨道尚未插入插件；从右侧插件库选择后插入。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 4) {
                    ForEach(Array(track.fxNames.enumerated()), id: \.offset) { index, name in
                        let enabled = track.fxEnabled.indices.contains(index) ? track.fxEnabled[index] : true
                        HStack(spacing: 9) {
                            Text(String(format: "%02d", index + 1)).font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
                                .frame(width: 23, alignment: .trailing)
                            Image(systemName: "puzzlepiece.extension").font(.system(size: 12)).foregroundStyle(enabled ? Palette.accent : .secondary)
                            Text(name).font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(.primary)
                            Spacer(minLength: 4)
                            Button {
                                _ = model.setFXEnabled(track, index: index, enabled: !enabled)
                            } label: {
                                Image(systemName: "power").frame(width: 25, height: 25)
                                    .foregroundStyle(enabled ? Palette.accent : Color.secondary)
                            }
                                .buttonStyle(.bordered).controlSize(.mini).disabled(!canManageTracks)
                                .accessibilityLabel(enabled ? "旁通插件" : "启用插件")
                                .mixtooltip(
                                    title: enabled ? "旁通插件" : "启用插件",
                                    detail: enabled ? "暂时旁通此插件，保留它在 FX 链中的位置。" : "重新启用此插件。",
                                    disabledReason: trackManagementDisabledReason
                                )
                            Button {
                                model.applyTrackOperations([.moveFX(guid: track.guid, from: index, to: index - 1)])
                            } label: { Image(systemName: "arrow.up").frame(width: 25, height: 25) }
                                .buttonStyle(.bordered).controlSize(.mini).disabled(index == 0 || !canManageTracks)
                                .mixtooltip(
                                    title: "上移插件",
                                    detail: "将此插件在 FX 链中向前移动一位。",
                                    disabledReason: !canManageTracks ? trackManagementDisabledReason : (index == 0 ? "已经是 FX 链中的第一个插件。" : nil)
                                )
                            Button {
                                model.applyTrackOperations([.moveFX(guid: track.guid, from: index, to: index + 1)])
                            } label: { Image(systemName: "arrow.down").frame(width: 25, height: 25) }
                                .buttonStyle(.bordered).controlSize(.mini).disabled(index == track.fxNames.count - 1 || !canManageTracks)
                                .mixtooltip(
                                    title: "下移插件",
                                    detail: "将此插件在 FX 链中向后移动一位。",
                                    disabledReason: !canManageTracks ? trackManagementDisabledReason : (index == track.fxNames.count - 1 ? "已经是 FX 链中的最后一个插件。" : nil)
                                )
                            Button {
                                _ = model.removeFX(track, index: index)
                            } label: { Image(systemName: "trash").frame(width: 25, height: 25) }
                                .buttonStyle(.bordered).controlSize(.mini).disabled(!canManageTracks)
                                .accessibilityLabel("移除插件")
                                .mixtooltip(
                                    title: "移除插件",
                                    detail: "从这条轨道的 FX 链中移除此插件；本批操作可撤销。",
                                    disabledReason: trackManagementDisabledReason
                                )
                        }.padding(.horizontal, 8).padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Palette.surface))
                            .opacity(draggedFXIndex == index ? 0.45 : (enabled ? 1 : 0.55))
                            .onDrag {
                                draggedFXIndex = index
                                return NSItemProvider(object: String(index) as NSString)
                            }
                            .onDrop(of: [UTType.plainText], delegate: FXReorderDropDelegate(
                                destination: index,
                                draggedIndex: $draggedFXIndex,
                                onMove: { from, to in
                                    guard canManageTracks else { return }
                                    model.applyTrackOperations([.moveFX(guid: track.guid, from: from, to: to)])
                                }
                            ))
                    }
                }
            }
        }.padding(.leading, 74).padding(.trailing, 112).padding(.top, 10).padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.accent.opacity(0.035))
    }

    private func commitTrackRename(_ track: SessionModel.TrackSnapshot) {
        let newName = editingTrackName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty else { model.status = "轨道名称不能为空"; return }
        guard newName != track.name else { editingTrackID = nil; return }
        model.applyTrackOperations([.rename(guid: track.guid, name: newName)])
        editingTrackID = nil
    }

    private func singleColorButton(for track: SessionModel.TrackSnapshot) -> some View {
        Button { beginColorSelection(for: [track.guid]) } label: {
            HStack(spacing: 7) {
                Circle().fill(track.hasCustomColor ? Color(.sRGB, red: Double(track.colorRed) / 255, green: Double(track.colorGreen) / 255, blue: Double(track.colorBlue) / 255, opacity: 1) : Palette.sidebar)
                    .frame(width: 17, height: 17).overlay(Circle().stroke(Palette.separator, lineWidth: 1))
                Text(track.hasCustomColor ? "更改颜色" : "选择颜色").font(.system(size: 12, weight: .medium))
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary)
            }.frame(height: 34, alignment: .leading)
        }.buttonStyle(.plain).disabled(!canManageTracks)
            .mixtooltip(
                title: "轨道颜色",
                detail: "打开颜色面板，为这条轨道选择预设颜色或自定义颜色。",
                disabledReason: trackManagementDisabledReason
            )
    }

    private var batchColorMenu: some View {
        Button { beginColorSelection(for: Set(selectedTracks.map(\.guid))) } label: {
            Label("批量改色", systemImage: "paintpalette")
        }.buttonStyle(.bordered).controlSize(.small).disabled(!canManageTracks)
            .mixtooltip(
                title: "批量改色",
                detail: "为所选轨道统一设置预设颜色或自定义 RGB 颜色。",
                disabledReason: trackManagementDisabledReason
            )
    }

    private func beginColorSelection(for ids: Set<String>) {
        trackColorTargetIDs = ids
        trackPaletteError = nil
        showTrackPalette = true
    }

    private var trackColorTargets: [SessionModel.TrackSnapshot] {
        model.monitoredTracks
            .filter { trackColorTargetIDs.contains($0.guid) }
            .sorted { $0.index < $1.index }
    }

    private var trackColorTargetValues: [TrackColorValue?] {
        trackColorTargets.map { track in
            guard track.hasCustomColor else { return nil }
            return TrackColorValue(red: track.colorRed, green: track.colorGreen, blue: track.colorBlue)
        }
    }

    private var currentTrackColorValue: TrackColorValue? {
        let values = trackColorTargetValues
        guard let first = values.first, let value = first else { return nil }
        guard values.allSatisfy({ $0 == value }) else { return nil }
        return value
    }

    private var currentTrackColorNumber: Int? {
        currentTrackColorValue?.preset?.number
    }

    private var currentTrackColorSummary: String {
        let values = trackColorTargetValues
        guard !values.isEmpty else { return "当前：—" }
        if values.allSatisfy({ $0 == nil }) { return "当前：默认颜色" }
        guard let first = values.first, let value = first,
              values.allSatisfy({ $0 == value }) else { return "当前：混合颜色" }
        return value.preset.map { "当前：\($0.numberedName)" } ?? "当前：自定义 \(value.hex)"
    }

    private func trackColorLuminance(red: Int, green: Int, blue: Int) -> Double {
        (0.2126 * Double(red) + 0.7152 * Double(green) + 0.0722 * Double(blue)) / 255
    }

    private func swatchBorderColor(red: Int, green: Int, blue: Int) -> Color {
        let luminance = trackColorLuminance(red: red, green: green, blue: blue)
        return Color.primary.opacity(luminance > 0.8 || luminance < 0.08 ? 0.45 : 0.18)
    }

    private func swatchCheckColor(red: Int, green: Int, blue: Int) -> Color {
        trackColorLuminance(red: red, green: green, blue: blue) > 0.62
            ? Color.black.opacity(0.8)
            : Color.white.opacity(0.95)
    }

    private func colorSwatch(red: Int, green: Int, blue: Int, diameter: CGFloat, isCurrent: Bool) -> some View {
        ZStack {
            Circle()
                .fill(Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, opacity: 1))
                .frame(width: diameter, height: diameter)
                .overlay(Circle().stroke(swatchBorderColor(red: red, green: green, blue: blue), lineWidth: 1))
            if isCurrent {
                Circle()
                    .stroke(Palette.accent, lineWidth: 2)
                    .frame(width: diameter + 6, height: diameter + 6)
                Image(systemName: "checkmark")
                    .font(.system(size: max(8, diameter * 0.38), weight: .bold))
                    .foregroundStyle(swatchCheckColor(red: red, green: green, blue: blue))
            }
        }
        .frame(width: diameter + 8, height: diameter + 8)
    }

    private func applyTrackColor(_ value: TrackColorValue) {
        let targets = trackColorTargets
        let queued = model.applyTrackOperations(
            targets.map { .color(guid: $0.guid, red: value.red, green: value.green, blue: value.blue) }
        )
        if queued {
            model.recordTrackColorUse(value)
            trackPaletteError = nil
            showTrackPalette = false
        } else {
            trackPaletteError = model.status
        }
    }

    private func applyColor(_ preset: TrackColorPreset) {
        applyTrackColor(preset.colorValue)
    }

    private func applyCustomTrackColor() {
        guard let rgb = NSColor(customTrackColor).usingColorSpace(.deviceRGB) else {
            trackPaletteError = "无法读取所选自定义颜色。"
            return
        }
        applyTrackColor(
            TrackColorValue(
                red: Int((rgb.redComponent * 255).rounded()),
                green: Int((rgb.greenComponent * 255).rounded()),
                blue: Int((rgb.blueComponent * 255).rounded())
            )
        )
    }

    private func clearSelectedTrackColors() {
        if model.applyTrackOperations(trackColorTargets.map { .clearColor(guid: $0.guid) }) {
            trackPaletteError = nil
            showTrackPalette = false
        } else {
            trackPaletteError = model.status
        }
    }

    private func galleryColorButton(_ preset: TrackColorPreset) -> some View {
        let isCurrent = currentTrackColorNumber == preset.number
        return Button { applyColor(preset) } label: {
            VStack(spacing: 6) {
                colorSwatch(red: preset.red, green: preset.green, blue: preset.blue, diameter: 27, isCurrent: isCurrent)
                Text(preset.numberedName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("应用颜色 \(preset.numberedName)")
        .mixtooltip(
            title: "应用颜色：\(preset.numberedName)",
            detail: "色号 \(preset.numberLabel) · RGB \(preset.rgbDescription) · \(preset.hex)\(isCurrent ? " · 当前颜色" : "")"
        )
    }

    private func commonColorButton(_ preset: TrackColorPreset) -> some View {
        let isCurrent = currentTrackColorNumber == preset.number
        return Button { applyColor(preset) } label: {
            VStack(spacing: 3) {
                colorSwatch(red: preset.red, green: preset.green, blue: preset.blue, diameter: 22, isCurrent: isCurrent)
                Text(preset.numberLabel)
                    .font(.system(size: 9, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? Palette.accent : Color.secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("应用常用颜色 \(preset.numberedName)")
        .mixtooltip(
            title: "应用颜色：\(preset.numberedName)",
            detail: "固定置顶的常用颜色。色号 \(preset.numberLabel) · RGB \(preset.rgbDescription) · \(preset.hex)\(isCurrent ? " · 当前颜色" : "")"
        )
    }

    private func historyColorButton(_ value: TrackColorValue) -> some View {
        let isCurrent = value == currentTrackColorValue
        let preset = value.preset
        return Button { applyTrackColor(value) } label: {
            VStack(spacing: 3) {
                colorSwatch(red: value.red, green: value.green, blue: value.blue, diameter: 22, isCurrent: isCurrent)
                Text(preset?.numberLabel ?? "自定")
                    .font(.system(size: 9, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? Palette.accent : Color.secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("应用历史颜色 \(preset?.numberedName ?? value.hex)")
        .mixtooltip(
            title: "应用历史颜色：\(preset?.numberedName ?? value.hex)",
            detail: "本次运行已用 · RGB \(value.red), \(value.green), \(value.blue) · \(value.hex)\(isCurrent ? " · 当前颜色" : "")"
        )
    }

    private var pinnedColorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("常用颜色", systemImage: "pin.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                Text("固定置顶")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(currentTrackColorSummary)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .mixtooltip(
                        title: "当前颜色",
                        detail: "所选轨道的当前颜色：\(currentTrackColorSummary.replacingOccurrences(of: "当前：", with: ""))"
                    )
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: TrackColorPreset.common.count), spacing: 0) {
                ForEach(TrackColorPreset.common) { preset in
                    commonColorButton(preset)
                }
            }
            Divider().overlay(Palette.separator)
            HStack(spacing: 8) {
                Label("本次已用", systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("仅本次运行")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                Spacer()
                if !model.recentTrackColors.isEmpty {
                    Button("清除记录") { model.clearRecentTrackColors() }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Palette.accent)
                        .accessibilityLabel("清除本次已用颜色")
                        .mixtooltip(title: "清除本次已用颜色", detail: "只清空本次运行的颜色历史，不影响预设色序，也不修改 REAPER。")
                }
            }
            if model.recentTrackColors.isEmpty {
                Text("本次运行还没有应用颜色；应用后会显示在这里。")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 44, alignment: .leading)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 12), spacing: 0) {
                    ForEach(model.recentTrackColors, id: \.self) { value in
                        historyColorButton(value)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.sidebar)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Palette.separator.opacity(0.65), lineWidth: 1)
        )
    }

    private var trackPaletteSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("轨道颜色").font(.system(size: 19, weight: .bold, design: .rounded))
                    Text("\(TrackColorPreset.all.count) 种带编号颜色及自定义 RGB · 应用于 \(trackColorTargetIDs.count) 条轨道")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { showTrackPalette = false } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 19)).foregroundStyle(.tertiary) }
                    .buttonStyle(.plain).accessibilityLabel("关闭颜色面板")
                    .mixtooltip(title: "关闭颜色面板", detail: "不应用任何更改，返回轨道管理。")
            }
            pinnedColorSection
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 9) {
                    ForEach(TrackColorPreset.all) { preset in
                        galleryColorButton(preset)
                    }
                }.padding(.vertical, 2)
            }.frame(maxHeight: 300).scrollIndicators(.visible)
            HStack(spacing: 12) {
                ColorPicker("自定义颜色", selection: $customTrackColor, supportsOpacity: false)
                    .font(.system(size: 12, weight: .medium))
                    .mixtooltip(title: "自定义轨道颜色", detail: "选择任意 RGB 颜色，再点击“应用自定义颜色”提交。")
                Spacer()
                Button("恢复默认颜色") { clearSelectedTrackColors() }.buttonStyle(.bordered)
                    .mixtooltip(title: "恢复默认颜色", detail: "清除所选轨道的自定义颜色，恢复 REAPER 默认轨道颜色。")
                Button("应用自定义颜色") { applyCustomTrackColor() }
                    .buttonStyle(.borderedProminent).tint(Palette.accent)
                    .mixtooltip(title: "应用自定义颜色", detail: "把当前选中的自定义颜色应用到所选轨道。")
            }
        }.padding(20).frame(width: 640, height: 650)
            .onChange(of: customTrackColor) { _, _ in trackPaletteError = nil }
            .onChange(of: trackColorTargetIDs) { _, _ in trackPaletteError = nil }
    }

    private func prepareBatchRename() {
        batchRenameMode = .prefix; batchRenameText = ""; batchFindText = ""; batchReplaceText = ""; sequenceStartText = "1"
        batchNumberStyle = .arabicPadded; batchUniformName = ""
        batchRenameError = nil
        showBatchRename = true
    }

    private var batchRenameStartNumber: Int? {
        Int(sequenceStartText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var batchRenameRule: SessionModel.BatchRenameRule {
        SessionModel.BatchRenameRule(
            mode: batchRenameMode,
            text: batchRenameText,
            findText: batchFindText,
            replaceText: batchReplaceText,
            start: batchRenameStartNumber ?? 0,
            numberStyle: batchNumberStyle,
            uniformName: batchUniformName
        )
    }

    private var batchRenameValidationError: String? {
        if batchRenameMode.usesNumbering, batchRenameStartNumber == nil {
            return "起始序号必须是 1 到 9999 之间的整数"
        }
        return batchRenameRule.validationError(for: selectedTracks)
    }

    @ViewBuilder
    private func sheetErrorMessage(_ message: String?) -> some View {
        if let message, !message.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                Text(message).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.orange)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 9).fill(Color.orange.opacity(0.1)))
            .accessibilityElement(children: .combine)
        }
    }

    private func renamedName(_ name: String, ordinal: Int) -> String {
        batchRenameRule.name(for: name, ordinal: ordinal)
    }

    private var batchRenameNumberFields: some View {
        HStack(spacing: 10) {
            TextField("起始序号", text: $sequenceStartText).frame(width: 100)
                .mixtooltip(title: "起始序号", detail: "第一条所选轨道的编号；后续轨道依次加一。")
            Text("编号样式").font(.system(size: 11)).foregroundStyle(.secondary)
            Picker("编号样式", selection: $batchNumberStyle) {
                ForEach(BatchRenameNumberStyle.allCases) { style in
                    Text(style.rawValue).tag(style)
                }
            }.pickerStyle(.segmented).labelsHidden()
                .accessibilityLabel("编号样式")
                .mixtooltip(
                    title: "编号样式",
                    detail: "支持阿拉伯数字（01 或 1）与罗马数字（I 或 i）；编号超过 3999 时回退为阿拉伯数字。"
                )
        }
    }

    private var batchRenameSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("批量命名").font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("按 REAPER 工程中的轨道顺序应用到 \(selectedTracks.count) 条轨道")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { showBatchRename = false } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary).font(.system(size: 18)) }
                    .buttonStyle(.plain).accessibilityLabel("关闭批量命名")
                    .mixtooltip(title: "关闭批量命名", detail: "不应用命名规则，返回轨道管理。")
            }
            Picker("命名方式", selection: $batchRenameMode) {
                ForEach(BatchRenameMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
            }.pickerStyle(.segmented)
                .mixtooltip(
                    title: "命名方式",
                    detail: "选择在名称前/后追加、查找替换、按序号生成、按顺序添加编号前缀，或统一名称。"
                )

            Group {
                switch batchRenameMode {
                case .prefix:
                    TextField("添加到名称开头", text: $batchRenameText)
                        .mixtooltip(title: "前缀", detail: "将这段文字添加到每条轨道名称开头。")
                case .suffix:
                    TextField("添加到名称末尾", text: $batchRenameText)
                        .mixtooltip(title: "后缀", detail: "将这段文字添加到每条轨道名称末尾。")
                case .replace:
                    TextField("查找文字", text: $batchFindText)
                        .mixtooltip(title: "查找文字", detail: "在轨道名称中查找这段文字，默认忽略大小写。")
                    TextField("替换为", text: $batchReplaceText)
                        .mixtooltip(title: "替换为", detail: "将找到的文字替换为这段内容；留空为删除。")
                case .sequence:
                    TextField("轨道名称前缀（可留空）", text: $batchRenameText)
                        .mixtooltip(title: "序号前缀", detail: "添加在编号之前的名称前缀；可按需留空。")
                    batchRenameNumberFields
                case .orderedPrefix:
                    TextField("编号前缀（可留空，例如 GTR）", text: $batchRenameText)
                        .mixtooltip(
                            title: "顺序前缀",
                            detail: "按轨道顺序生成编号并加到原名称开头，保留原名称；这段文字放在编号之前，可留空。"
                        )
                    batchRenameNumberFields
                case .uniform:
                    TextField("统一名称", text: $batchUniformName)
                        .mixtooltip(
                            title: "统一名称",
                            detail: "所有所选轨道都会使用这个名称；允许重名，REAPER 轨道通过 GUID 区分。"
                        )
                    Text("名称支持中文、英文、阿拉伯数字、罗马数字等 REAPER 支持的字符；统一名称可重复。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }.textFieldStyle(.roundedBorder).font(.system(size: 12))

            VStack(alignment: .leading, spacing: 6) {
                Text(selectedTracks.count > 4 ? "名称预览（前 4 条）" : "名称预览")
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                if selectedTracks.isEmpty {
                    Text("请先勾选轨道。").font(.system(size: 11)).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 10) {
                        Text("原名称").frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear.frame(width: 16, height: 1)
                        Text("新名称").frame(maxWidth: .infinity, alignment: .leading)
                    }.font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                    Divider()
                    ForEach(Array(selectedTracks.prefix(4).enumerated()), id: \.element.guid) { index, track in
                        HStack(spacing: 10) {
                            Text(track.name)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 9))
                                .foregroundStyle(.tertiary)
                                .frame(width: 16)
                            Text(renamedName(track.name, ordinal: index))
                                .fontWeight(.semibold)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }.font(.system(size: 11))
                        if index < min(selectedTracks.count, 4) - 1 {
                            Divider().padding(.vertical, 2)
                        }
                    }
                }
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: 10).fill(Palette.sidebar))

            sheetErrorMessage(batchRenameError)
            HStack {
                Spacer()
                Button("取消") { showBatchRename = false }.keyboardShortcut(.cancelAction)
                    .mixtooltip(title: "取消", detail: "不修改任何轨道名称，关闭批量命名。")
                Button("应用到 \(selectedTracks.count) 条轨道") {
                    guard batchRenameValidationError == nil else { return }
                    if model.applyTrackOperations(batchRenameRule.commands(for: selectedTracks)) {
                        batchRenameError = nil
                        showBatchRename = false
                    } else {
                        batchRenameError = model.status
                    }
                }.buttonStyle(.borderedProminent).tint(Palette.accent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canManageTracks || batchRenameValidationError != nil)
                    .mixtooltip(
                        title: "应用批量命名",
                        detail: "将当前命名规则应用到 \(selectedTracks.count) 条所选轨道；作为一次 REAPER 撤销。",
                        disabledReason: !canManageTracks
                            ? trackManagementDisabledReason
                            : batchRenameValidationError.map { "\($0)。" }
                    )
            }
        }.padding(20).frame(width: 560)
            .onChange(of: batchRenameRule) { _, _ in batchRenameError = nil }
    }

    private var audioDiagnosticsSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("导入前素材检查").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("检查采样率、时长、峰值、静音、L/R 配对和声道类型。")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Button("关闭") { showAudioDiagnostics = false }.keyboardShortcut(.cancelAction)
                    .mixtooltip(title: "关闭素材检查", detail: "返回素材整理列表，检查结果不会修改素材。")
            }
            if model.assets.isEmpty {
                ContentUnavailableView("还没有导入素材", systemImage: "waveform", description: Text("先导入音频，Mixx Tools 会在这里列出需要人工确认的项目。"))
            } else if audioDiagnosticFindings.isEmpty {
                Label("目前没有发现明显异常", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.mint).padding(.vertical, 12)
                Text("自动检查不能代替试听。建议重点确认起点对齐、相位和录音本身的削波。")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(Array(audioDiagnosticFindings.enumerated()), id: \.offset) { _, finding in
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                                Text(finding).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }.padding(11).background(RoundedRectangle(cornerRadius: 9).fill(Palette.sidebar))
                        }
                    }
                }.frame(maxHeight: 420)
            }
            Spacer(minLength: 0)
        }.padding(20).frame(width: 600, height: 460)
    }

    private var tagRulesSheet: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("文件名自动分组规则").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("导入时按规则顺序匹配关键词；第一个匹配项优先。未匹配文件仍使用自动识别结果。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button("完成") { showTagRules = false }.keyboardShortcut(.cancelAction)
                    .mixtooltip(title: "完成", detail: "关闭规则编辑；应用内规则会保留。")
            }
            HStack(spacing: 8) {
                TextField("文件名关键词，例如 KIK", text: $newTagKeyword).textFieldStyle(.roundedBorder)
                    .mixtooltip(title: "文件名关键词", detail: "导入文件名包含这段文字时，按所选分组自动分类。")
                Picker("分组", selection: $newTagGroup) {
                    ForEach(model.groups) { Text($0.name).tag($0.id) }
                }.frame(width: 150)
                    .mixtooltip(title: "目标分组", detail: "关键词匹配时把素材放入这个 Mix 分组。")
                Button("添加") {
                    model.addAudioTagRule(keyword: newTagKeyword, group: newTagGroup)
                    newTagKeyword = ""
                }.buttonStyle(.borderedProminent).tint(Palette.accent).disabled(newTagKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.groups.isEmpty)
                    .mixtooltip(
                        title: "添加规则",
                        detail: "保存一条按关键词自动分组的规则，只影响之后导入的素材。",
                        disabledReason: model.groups.isEmpty ? "还没有可用的 Mix 分组。" : (newTagKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "请输入文件名关键词。" : nil)
                    )
            }
            if model.audioTagRules.isEmpty {
                ContentUnavailableView("还没有自定义规则", systemImage: "tag", description: Text("例如关键词“ROOM”自动分到 DR ROOM MIX。规则只影响之后导入的素材。"))
            } else {
                List {
                    ForEach(model.audioTagRules) { rule in
                        HStack(spacing: 9) {
                            Image(systemName: "text.magnifyingglass").foregroundStyle(Palette.accent)
                            Text("文件名包含“\(rule.keyword)”")
                            Image(systemName: "arrow.right").foregroundStyle(.tertiary)
                            Text(model.tagRuleGroupName(rule.group)).fontWeight(.semibold)
                            Spacer()
                            Button(role: .destructive) { model.deleteAudioTagRule(rule) } label: {
                                Image(systemName: "trash").frame(width: 27, height: 27)
                            }.buttonStyle(.plain).accessibilityLabel("删除标签规则")
                                .mixtooltip(title: "删除规则", detail: "删除这条关键词自动分组规则；已分类素材不会改变。")
                        }.font(.system(size: 12))
                    }
                }.listStyle(.inset)
            }
        }.padding(20).frame(width: 650, height: 470)
            .onAppear {
                if !model.groups.contains(where: { $0.id == newTagGroup }) {
                    newTagGroup = model.groups.first?.id ?? ""
                }
            }
    }

    private var filteredTagAssignmentHistory: [TagAssignmentRecord] {
        let query = tagHistorySearch.trimmingCharacters(in: .whitespacesAndNewlines)
        return model.tagAssignmentHistory.filter { record in
            let matchesSource = tagHistoryFilter.source == nil || record.source == tagHistoryFilter.source
            let matchesQuery = query.isEmpty
                || record.filename.localizedCaseInsensitiveContains(query)
                || record.fromName.localizedCaseInsensitiveContains(query)
                || record.toName.localizedCaseInsensitiveContains(query)
                || record.note.localizedCaseInsensitiveContains(query)
            return matchesSource && matchesQuery
        }
    }

    private func historyAsset(for record: TagAssignmentRecord) -> AudioAsset? {
        if let id = record.assetID, let asset = model.assets.first(where: { $0.id == id }) {
            return asset
        }
        return model.assets.first { $0.filename == record.filename }
    }

    private func locateHistoryRecord(_ record: TagAssignmentRecord) {
        guard let asset = historyAsset(for: record) else { return }
        model.selectedID = asset.id
        activeGroup = nil
        search = asset.filename
        showTagHistory = false
    }

    private func tagHistorySourceColor(_ source: TagAssignmentSource) -> Color {
        switch source {
        case .manual: return Palette.accent
        case .batch: return Palette.mint
        case .automatic: return .secondary
        }
    }

    private func tagHistoryRow(_ record: TagAssignmentRecord) -> some View {
        let locatable = historyAsset(for: record) != nil
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(record.filename).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Text(record.source.label)
                        .font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(tagHistorySourceColor(record.source).opacity(0.13)))
                        .foregroundStyle(tagHistorySourceColor(record.source))
                }
                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 9)).foregroundStyle(.tertiary)
            }.frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Circle().fill(groupTint(record.fromName)).frame(width: 7, height: 7)
                    Text(record.fromName).font(.system(size: 10, weight: .medium)).lineLimit(1)
                    Image(systemName: "arrow.right").font(.system(size: 8)).foregroundStyle(.tertiary)
                    Circle().fill(groupTint(record.toName)).frame(width: 7, height: 7)
                    Text(record.toName).font(.system(size: 10, weight: .semibold)).lineLimit(1)
                }
                if !record.note.isEmpty {
                    Text(record.note).font(.system(size: 9)).foregroundStyle(.tertiary).lineLimit(1)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)

            Button("定位") { locateHistoryRecord(record) }
                .buttonStyle(.bordered).controlSize(.mini)
                .disabled(!locatable)
                .accessibilityLabel("定位素材")
                .mixtooltip(
                    title: "定位素材",
                    detail: locatable ? "在素材列表中定位并搜索这条素材。" : "该素材已不在当前列表中。",
                    disabledReason: locatable ? nil : "该素材已不在当前列表中。"
                )
        }.padding(10)
            .background(RoundedRectangle(cornerRadius: 9).fill(Palette.surface))
    }

    private var tagAssignmentHistorySheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 20)).foregroundStyle(Palette.accent)
                    .frame(width: 38, height: 38)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Palette.accent.opacity(0.12)))
                VStack(alignment: .leading, spacing: 3) {
                    Text("标签分配记录").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("追踪素材被分到哪个 Mix；记录导入后的单条、批量与自动变更，最多保留 300 条。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { showTagHistory = false } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 18)).foregroundStyle(.tertiary)
                }.buttonStyle(.plain).accessibilityLabel("关闭标签分配记录")
                    .mixtooltip(title: "关闭分配记录", detail: "关闭历史记录窗口，不改动素材或标签。")
            }

            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(.secondary)
                    TextField("搜索文件名或 Mix 分组", text: $tagHistorySearch).textFieldStyle(.plain).font(.system(size: 12))
                        .mixtooltip(title: "搜索记录", detail: "按文件名、来源或目标 Mix 分组筛选分配记录。")
                    if !tagHistorySearch.isEmpty {
                        Button { tagHistorySearch = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                        }.buttonStyle(.plain).accessibilityLabel("清除记录搜索")
                            .mixtooltip(title: "清除记录搜索", detail: "清空分配记录搜索条件。")
                    }
                }.padding(.horizontal, 10).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Palette.sidebar))
                Picker("来源", selection: $tagHistoryFilter) {
                    ForEach(TagHistoryFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }.pickerStyle(.segmented).frame(width: 300).labelsHidden()
                    .mixtooltip(title: "来源筛选", detail: "按手动、批量或自动来源筛选标签分配记录。")
            }

            if filteredTagAssignmentHistory.isEmpty {
                ContentUnavailableView(
                    model.tagAssignmentHistory.isEmpty ? "还没有分配记录" : "没有匹配的记录",
                    systemImage: "clock.arrow.circlepath",
                    description: Text(model.tagAssignmentHistory.isEmpty
                        ? "在素材行或检查器中更改 Mix 分组后，这里会留下记录。"
                        : "试试文件名、分组名或切换来源筛选。")
                ).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(filteredTagAssignmentHistory) { record in
                            tagHistoryRow(record)
                        }
                    }
                }.scrollIndicators(.visible)
            }

            HStack(spacing: 10) {
                Text("\(filteredTagAssignmentHistory.count) / \(model.tagAssignmentHistory.count) 条")
                    .font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
                Text("清除记录不会改变当前标签或 REAPER 工程。")
                    .font(.system(size: 9)).foregroundStyle(.tertiary)
                Spacer()
                Button("清除记录…", role: .destructive) { confirmClearTagHistory = true }
                    .buttonStyle(.bordered).controlSize(.small)
                    .disabled(model.tagAssignmentHistory.isEmpty)
                    .mixtooltip(
                        title: "清除记录",
                        detail: "清除全部标签分配历史；不会改变当前素材标签或 REAPER 工程，且不可恢复。",
                        disabledReason: model.tagAssignmentHistory.isEmpty ? "当前没有分配记录。" : nil
                    )
                Button("完成") { showTagHistory = false }
                    .buttonStyle(.borderedProminent).tint(Palette.accent)
                    .keyboardShortcut(.cancelAction)
                    .mixtooltip(title: "完成", detail: "关闭标签分配记录窗口。")
            }
        }.padding(20).frame(width: 860, height: 640)
            .confirmationDialog("清除全部标签分配记录？", isPresented: $confirmClearTagHistory, titleVisibility: .visible) {
                Button("清除全部记录", role: .destructive) { model.clearTagAssignmentHistory() }
                Button("取消", role: .cancel) { }
            } message: {
                Text("只清除历史记录，不会改变当前素材标签或 REAPER 工程。")
            }
    }

    private var allGroupsSelected: Bool {
        !model.groups.isEmpty && groupSelection.count == model.groups.count
    }

    private func groupSourceLabel(_ group: MixGroup) -> String {
        if model.isGroupInReaper(group) { return "REAPER 中已找到" }
        if model.isDefaultGroup(group) { return "软件默认" }
        return "自定义"
    }

    private func addGroupsFromDraft() {
        let parts = newGroupDraft
            .components(separatedBy: CharacterSet(charactersIn: ",，、;\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return }
        let result = model.addGroups(parts)
        if result.added > 0 { newGroupDraft = "" }
        if result.skipped.isEmpty {
            groupManagerMessage = "已添加 \(result.added) 个分组"
        } else {
            groupManagerMessage = "已添加 \(result.added) 个；跳过 \(result.skipped.count) 个（名称需以 MIX 结尾或已存在）"
        }
    }

    private func deleteSelectedGroups() {
        let removed = model.deleteGroups(ids: groupSelection)
        groupSelection.removeAll()
        if let activeGroup, !model.groups.contains(where: { $0.id == activeGroup }) {
            self.activeGroup = nil
        }
        groupManagerMessage = removed > 0 ? "已删除 \(removed) 个分组" : "没有可删除的分组"
    }

    private func groupManagerRow(_ group: MixGroup) -> some View {
        let selected = groupSelection.contains(group.id)
        let detected = model.isGroupInReaper(group)
        return HStack(spacing: 10) {
            Button {
                if selected { groupSelection.remove(group.id) } else { groupSelection.insert(group.id) }
            } label: {
                Image(systemName: selected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(selected ? Palette.accent : Color.secondary.opacity(0.65))
                    .frame(width: 24, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .mixtooltip(title: "勾选分组", detail: "勾选此分组以进行批量删除。")

            VStack(alignment: .leading, spacing: 3) {
                if editingGroupID == group.id {
                    HStack(spacing: 6) {
                        TextField("分组名称", text: $editingGroupName)
                            .textFieldStyle(.roundedBorder).font(.system(size: 12))
                            .onSubmit { commitGroupRename(group) }
                            .mixtooltip(title: "分组名称", detail: "输入新的分组名称并按回车保存。")
                        Button("保存") { commitGroupRename(group) }
                            .buttonStyle(.borderedProminent).controlSize(.mini).tint(Palette.accent)
                            .mixtooltip(title: "保存分组名", detail: "保存新名称；空名称或重复名称不会保存。")
                        Button("取消") { editingGroupID = nil }
                            .buttonStyle(.bordered).controlSize(.mini)
                            .mixtooltip(title: "取消改名", detail: "放弃本次分组名称编辑。")
                    }
                } else {
                    HStack(spacing: 5) {
                        Text(group.name).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(detected ? Palette.mint : .primary).lineLimit(1)
                        if detected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 9, weight: .bold)).foregroundStyle(Palette.mint)
                        }
                    }
                    Text(groupSourceLabel(group)).font(.system(size: 9, weight: .medium))
                        .foregroundStyle(detected ? Palette.mint : .secondary)
                }
            }
            Spacer(minLength: 6)
            if editingGroupID != group.id {
                Button {
                    editingGroupID = group.id
                    editingGroupName = group.name
                    groupManagerMessage = ""
                } label: {
                    Image(systemName: "pencil").font(.system(size: 10, weight: .semibold))
                }.buttonStyle(.bordered).controlSize(.mini)
                    .mixtooltip(title: "重命名分组", detail: "编辑“\(group.name)”的名称。")
                Button(role: .destructive) {
                    groupSelection = [group.id]
                    confirmDeleteGroups = true
                } label: {
                    Image(systemName: "trash").font(.system(size: 10, weight: .semibold))
                        .accessibilityLabel("删除分组")
                }.buttonStyle(.bordered).controlSize(.mini)
                    .mixtooltip(title: "删除分组", detail: "从应用列表删除“\(group.name)”；不会删除 REAPER 轨道。")
            }
        }.padding(.horizontal, 9).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 8).fill(Palette.surface))
    }

    private func commitGroupRename(_ group: MixGroup) {
        if model.renameGroup(id: group.id, to: editingGroupName) {
            editingGroupID = nil
            groupManagerMessage = model.status
        } else {
            groupManagerMessage = model.status
        }
    }

    private var groupManagerSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("管理 Mix 分组").font(.system(size: 19, weight: .bold, design: .rounded))
                    Text("绿色 = REAPER 中已找到；普通 = 软件默认或自定义。名称需以 MIX 结尾（DRUM FX 除外）。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { showGroupManager = false } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 18)).foregroundStyle(.tertiary)
                }.buttonStyle(.plain)
                    .mixtooltip(title: "关闭分组管理", detail: "关闭分组管理窗口，保留已保存的分组。")
            }

            HStack(spacing: 8) {
                TextField("分组名称，可用逗号或换行一次添加多个", text: $newGroupDraft)
                    .textFieldStyle(.roundedBorder).font(.system(size: 12))
                    .onSubmit { addGroupsFromDraft() }
                    .mixtooltip(title: "新分组名称", detail: "可一次输入多个名称，用逗号、分号或换行分隔；名称需以 MIX 结尾（DRUM FX 除外）。")
                Button("添加") { addGroupsFromDraft() }
                    .buttonStyle(.borderedProminent).tint(Palette.accent)
                    .disabled(newGroupDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .mixtooltip(
                        title: "添加分组",
                        detail: "把输入的名称添加为应用内 Mix 分组；不会直接修改 REAPER 轨道。",
                        disabledReason: newGroupDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "请输入至少一个分组名称。" : nil
                    )
            }
            Text("批量示例：STRINGS MIX, PERC MIX, DRUM MIX")
                .font(.system(size: 9)).foregroundStyle(.tertiary)
            if !groupManagerMessage.isEmpty {
                Text(groupManagerMessage).font(.system(size: 10, weight: .medium)).foregroundStyle(Palette.accent)
            }

            HStack(spacing: 10) {
                Button(allGroupsSelected ? "取消全选" : "全选") {
                    if allGroupsSelected { groupSelection.removeAll() }
                    else { groupSelection = Set(model.groups.map(\.id)) }
                }.buttonStyle(.bordered).controlSize(.small)
                    .mixtooltip(title: allGroupsSelected ? "取消全选分组" : "全选分组", detail: "勾选或取消勾选全部 Mix 分组，用于批量删除。")
                Text("\(groupSelection.count) / \(model.groups.count) 已选")
                    .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) { confirmDeleteGroups = true } label: {
                    Label("删除选中", systemImage: "trash")
                }.buttonStyle(.bordered).controlSize(.small).disabled(groupSelection.isEmpty)
                    .mixtooltip(
                        title: "删除所选分组",
                        detail: "从应用分组列表删除所选分组；不会删除 REAPER 轨道。",
                        disabledReason: groupSelection.isEmpty ? "请先勾选要删除的分组。" : nil
                    )
            }

            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(model.groups) { group in groupManagerRow(group) }
                }
            }.scrollIndicators(.visible)

            HStack {
                Button("重新自动识别") {
                    let changed = model.refreshAutoTagsFromUser()
                    groupManagerMessage = changed > 0 ? "已更新 \(changed) 条自动标签" : "自动标签没有变化"
                }.buttonStyle(.bordered).controlSize(.small)
                    .mixtooltip(title: "重新自动识别", detail: "按当前分组重新计算所有自动标签；手动改过的标签不会改变。")
                Spacer()
                Button("完成") { showGroupManager = false }
                    .buttonStyle(.borderedProminent).tint(Palette.accent)
                    .mixtooltip(title: "完成", detail: "关闭分组管理窗口，保留已保存的分组。")
            }
        }.padding(20).frame(width: 640, height: 660)
            .confirmationDialog("删除选中的 Mix 分组？", isPresented: $confirmDeleteGroups, titleVisibility: .visible) {
                Button("删除 \(groupSelection.count) 个分组", role: .destructive) { deleteSelectedGroups() }
                Button("取消", role: .cancel) { }
            } message: {
                Text("REAPER 工程中的轨道不会被删除；这些分组下的素材会变为未分配，自动标签素材会按当前分组重新匹配。")
            }
            .onAppear {
                groupSelection.formIntersection(Set(model.groups.map(\.id)))
                editingGroupID = nil
            }
            .onChange(of: model.groups) { _, groups in
                groupSelection.formIntersection(Set(groups.map(\.id)))
            }
    }

    private var operationHistorySheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("轨道操作记录").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("详细撤销历史由 REAPER 管理；这里记录 Mixx Tools 最近提交的操作。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                    Text("REAPER 撤销栈：\(model.reaperUndoEntries) 项 · 可撤销 \(model.reaperCanUndo ? "是" : "否") · 可重做 \(model.reaperCanRedo ? "是" : "否")")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                }
                Spacer()
                Button("刷新状态", systemImage: "arrow.clockwise") {
                    model.refreshReaperHistory()
                }.buttonStyle(.bordered)
                    .mixtooltip(title: "刷新 REAPER 状态", detail: "重新读取 REAPER 连接、撤销栈和下一步撤销/重做操作名称。")
                Button("完成") { showOperationHistory = false }.keyboardShortcut(.cancelAction)
                    .mixtooltip(title: "完成", detail: "关闭操作记录窗口。")
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("REAPER 下一步").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Text("撤销：\(model.reaperCanUndo ? reaperUndoName : "无")")
                    .font(.system(size: 12, weight: .medium)).lineLimit(2)
                Text("重做：\(model.reaperCanRedo ? reaperRedoName : "无")")
                    .font(.system(size: 12, weight: .medium)).lineLimit(2)
            }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 9).fill(Palette.sidebar))
            HStack(spacing: 9) {
                Image(systemName: "info.circle.fill").foregroundStyle(Palette.accent)
                Text("撤销按钮会撤销 REAPER 全局撤销栈中的最近一步。使用前请确认它对应本应用的操作。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }.padding(10).background(RoundedRectangle(cornerRadius: 9).fill(Palette.accent.opacity(0.08)))
            if !model.recentActivity.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("最近批次").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    ForEach(Array(model.recentActivity.enumerated()), id: \.offset) { _, entry in
                        Text(entry).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Palette.sidebar))
            }
            if model.operationSnapshots.isEmpty {
                ContentUnavailableView("暂无操作记录", systemImage: "clock.arrow.circlepath", description: Text("改名、改色、路由、插件插入和顺序调整会记录在这里。"))
            } else {
                List {
                    ForEach(model.operationSnapshots) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.title).font(.system(size: 12, weight: .semibold))
                            HStack {
                                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                                if !entry.tracks.isEmpty { Text("· \(entry.tracks.joined(separator: ", "))") }
                            }.font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                        }.padding(.vertical, 3)
                    }
                }.listStyle(.inset)
            }
            HStack(spacing: 9) {
                Spacer()
                Button("重做 REAPER 操作…", systemImage: "arrow.uturn.forward") {
                    confirmRedoLatest = true
                    showOperationHistory = false
                }.buttonStyle(.bordered).disabled(!canManageTracks || !model.reaperCanRedo)
                    .mixtooltip(
                        title: "重做 REAPER 操作",
                        detail: "重做 REAPER 全局撤销栈中的下一步。",
                        disabledReason: !canManageTracks ? trackManagementDisabledReason : (!model.reaperCanRedo ? "REAPER 当前没有可重做的操作。" : nil)
                    )
                Button("撤销 REAPER 最近操作…", systemImage: "arrow.uturn.backward") {
                    confirmUndoLatest = true
                    showOperationHistory = false
                }.buttonStyle(.bordered).disabled(!canManageTracks || !model.reaperCanUndo)
                    .mixtooltip(
                        title: "撤销 REAPER 操作",
                        detail: "将撤销：\(reaperUndoName)。撤销 REAPER 全局撤销栈中的最近一步；操作前会再次确认。",
                        disabledReason: !canManageTracks ? trackManagementDisabledReason : (!model.reaperCanUndo ? "REAPER 当前没有可撤销的操作。" : nil)
                    )
            }
        }.padding(20).frame(width: 620, height: 560)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 8) {
                    Text("分组").font(.system(size: 15, weight: .bold, design: .rounded))
                    Spacer()
                    Button { showGroupManager = true } label: {
                        Label("管理", systemImage: "square.and.pencil")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .buttonStyle(.bordered).tint(Palette.accent).controlSize(.small)
                    .mixtooltip(title: "管理分组", detail: "添加、删除或重命名 Mix 分组；不会直接修改 REAPER 中的轨道。")
                }
                HStack(spacing: 5) {
                    Text("\(model.groups.count) MIX").font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(0.8).foregroundStyle(.tertiary)
                    Spacer()
                    Circle().fill(Palette.mint).frame(width: 5, height: 5)
                    Text("绿色 = REAPER 已识别").font(.system(size: 8, weight: .medium)).foregroundStyle(.secondary)
                }
            }.padding(.horizontal, 22).padding(.top, 20)

            ScrollView {
                VStack(spacing: 3) {
                    filterRow("全部素材", icon: "square.stack.3d.up", count: model.assets.count, tag: nil, color: Palette.accent)
                    filterRow("未分配", icon: "tray", count: unassignedCount, tag: AudioAsset.unassignedTag, color: .orange)
                    Rectangle().fill(Palette.separator).frame(height: 1).padding(.vertical, 8).padding(.horizontal, 12)
                    ForEach(model.groups) { group in
                        filterRow(group.name, icon: "waveform", count: groupCounts[group.id, default: 0],
                                  tag: group.id, color: groupTint(group.name),
                                  detected: model.isGroupInReaper(group))
                            .contextMenu {
                                Button("重命名“\(group.name)”…") { beginRenameGroup(group) }
                            }
                    }
                    if model.groups.isEmpty {
                        Text("新建工程或读取 RPP 分组后显示 Mix 分组").font(.system(size: 12)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(12)
                    }
                }.padding(.horizontal, 12).padding(.bottom, 12)
            }.scrollIndicators(.hidden)

            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Label("本次整理", systemImage: "waveform.path.ecg").font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text(model.isImporting ? "读取中" : "就绪").font(.system(size: 10, weight: .medium)).foregroundStyle(model.isImporting ? Palette.accent : .secondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(model.assets.count)").font(.system(size: 24, weight: .semibold, design: .rounded)).monospacedDigit()
                    Text("个音频").font(.system(size: 11)).foregroundStyle(.secondary)
                    Spacer()
                    if unassignedCount > 0 {
                        Label("\(unassignedCount) 待分配", systemImage: "tag.slash").font(.system(size: 10, weight: .medium)).foregroundStyle(.orange)
                    }
                }
                Button { showAudioDiagnostics = true } label: {
                    Label(audioDiagnosticFindings.isEmpty ? "素材检查" : "检查素材 \(audioDiagnosticFindings.count)", systemImage: audioDiagnosticFindings.isEmpty ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(.system(size: 10, weight: .medium))
                }.buttonStyle(.bordered).controlSize(.small).frame(maxWidth: .infinity, alignment: .leading)
                    .mixtooltip(
                        title: audioDiagnosticFindings.isEmpty ? "素材检查" : "检查素材",
                        detail: audioDiagnosticFindings.isEmpty ? "检查当前素材的音频诊断项。" : "查看当前发现的 \(audioDiagnosticFindings.count) 项素材问题并定位。"
                    )
            }.padding(14).background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface.opacity(0.8)))
                .padding(.horizontal, 12).padding(.bottom, 13)
        }.background(Palette.sidebar)
        .alert("重命名 Mix 分组", isPresented: $showGroupRename) {
            TextField("分组名称", text: $groupNameDraft)
            Button("取消", role: .cancel) { groupToRename = nil }
            Button("保存") { saveGroupRename() }
        } message: {
            Text("新名称会作为 REAPER 中 Mix 轨道的目标名；建议保留 MIX 后缀。已有素材标签会自动跟随这个分组。")
        }
    }

    private func filterRow(_ title: String, icon: String, count: Int, tag: String?, color: Color, detected: Bool = false) -> some View {
        let isActive = activeGroup == tag
        return Button { activeGroup = tag } label: {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 12, weight: .medium))
                    .foregroundStyle(detected ? Palette.mint : (isActive ? color : .secondary)).frame(width: 18)
                Text(title).font(.system(size: 12, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(detected ? Palette.mint : (isActive ? color : .primary)).lineLimit(1)
                Spacer(minLength: 4)
                Text("\(count)").font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(isActive ? color : Color.secondary)
            }.padding(.horizontal, 10).frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 9).fill(isActive ? color.opacity(0.105) : .clear))
                .contentShape(RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain)
            .mixtooltip(
                title: "筛选：\(title)",
                detail: title == "全部素材"
                    ? "显示当前应用中的全部素材。"
                    : (detected ? "REAPER 已自动识别这个 Mix 分组；点击筛选该分组素材。" : "点击筛选该分组素材；可通过“管理”新增、删除或重命名分组。")
            )
    }

    private var content: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(activeGroupTitle)
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Text("检查波形与标签，然后将每条音频整理到 REAPER 的 Mix 轨道")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.tail)
                    }.layoutPriority(1)
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(.secondary)
                        TextField("搜索文件名或标签", text: $search).textFieldStyle(.plain).font(.system(size: 12))
                            .frame(minWidth: 130, maxWidth: 210).focused($searchFocused)
                            .mixtooltip(title: "搜索素材", detail: "按文件名或 Mix 标签筛选素材列表。")
                        if !search.isEmpty {
                            Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.plain)
                                .mixtooltip(title: "清除搜索", detail: "清空文件名和标签搜索条件。")
                        }
                    }.padding(.horizontal, 11).frame(height: 36).background(RoundedRectangle(cornerRadius: 10).fill(Palette.sidebar))
                    Button { model.importFolder() } label: {
                        Image(systemName: "folder.badge.plus").frame(width: 20, height: 20)
                    }.buttonStyle(.bordered).controlSize(.regular)
                        .disabled(model.isImporting || model.isOpeningProject || model.isRelinkingMissingAssets)
                        .accessibilityLabel("导入文件夹")
                        .mixtooltip(
                            title: "导入文件夹",
                            detail: "递归扫描所选文件夹中的音频文件，并加入素材整理列表。",
                            disabledReason: materialImportDisabledReason(includeRelink: true)
                        )
                    Button { model.importAudio() } label: {
                        Label(model.isImporting ? "正在导入" : "导入音频", systemImage: model.isImporting ? "arrow.down.circle" : "plus")
                            .font(.system(size: 12, weight: .semibold))
                    }.buttonStyle(.borderedProminent).tint(Palette.accent).controlSize(.regular)
                        .disabled(model.isImporting || model.isOpeningProject || model.isRelinkingMissingAssets)
                        .mixtooltip(
                            title: "导入音频",
                            detail: "选择一个或多个音频文件，加入素材整理列表。",
                            disabledReason: materialImportDisabledReason(includeRelink: true)
                        )
                }
                HStack(spacing: 8) {
                    Button { model.undoAppOperation() } label: {
                        Image(systemName: "arrow.uturn.backward").frame(width: 18, height: 18)
                    }.buttonStyle(.bordered).controlSize(.regular)
                        .disabled(!model.appUndoAvailable || model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets)
                        .accessibilityLabel("撤销应用操作")
                        .mixtooltip(
                            title: "撤销应用操作",
                            detail: model.appUndoAvailable ? "撤销：\(model.appUndoLabel)。只操作应用内的素材、标签、分组与规则，不是 REAPER 撤销。" : "撤销最近一次应用内操作；只涉及素材、标签、分组与规则，不调用 REAPER。",
                            disabledReason: !model.appUndoAvailable ? "当前没有可撤销的应用操作。" : (model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets ? "当前有导入或工程任务进行中，完成后再撤销。" : nil)
                        )
                    Button { model.redoAppOperation() } label: {
                        Image(systemName: "arrow.uturn.forward").frame(width: 18, height: 18)
                    }.buttonStyle(.bordered).controlSize(.regular)
                        .disabled(!model.appRedoAvailable || model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets)
                        .accessibilityLabel("重做应用操作")
                        .mixtooltip(
                            title: "重做应用操作",
                            detail: model.appRedoAvailable ? "重做：\(model.appRedoLabel)。只操作应用内的素材、标签、分组与规则，不是 REAPER 撤销。" : "重做最近一次被撤销的应用内操作；不调用 REAPER。",
                            disabledReason: !model.appRedoAvailable ? "当前没有可重做的应用操作。" : (model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets ? "当前有导入或工程任务进行中，完成后再重做。" : nil)
                        )
                    Button { showTagRules = true } label: {
                        Label("标签规则", systemImage: "tag")
                            .font(.system(size: 11, weight: .medium))
                    }.buttonStyle(.bordered).controlSize(.regular)
                        .disabled(model.isOpeningProject)
                        .mixtooltip(
                            title: "标签规则",
                            detail: "设置导入文件名自动分组规则；规则保存在应用内，不直接修改 REAPER。",
                            disabledReason: model.isOpeningProject ? "工程正在打开。" : nil
                        )
                    Button { showTagHistory = true } label: {
                        Label("分配记录", systemImage: "clock.arrow.circlepath")
                            .font(.system(size: 11, weight: .medium))
                    }.buttonStyle(.bordered).controlSize(.regular)
                        .disabled(model.isOpeningProject)
                        .mixtooltip(
                            title: "分配记录",
                            detail: "查看最近的标签分配记录，并定位到被分到错误分组的素材。",
                            disabledReason: model.isOpeningProject ? "工程正在打开。" : nil
                        )
                    Button { model.exportManifest() } label: {
                        Label("导出清单", systemImage: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .medium))
                    }.buttonStyle(.bordered).controlSize(.regular)
                        .disabled(model.isOpeningProject || model.isImporting)
                        .mixtooltip(
                            title: "导出清单",
                            detail: "导出包含素材、缺失素材、REAPER 轨道、路由和选中状态的 CSV 清单。",
                            disabledReason: model.isOpeningProject ? "工程正在打开。" : (model.isImporting ? "音频仍在导入。" : nil)
                        )
                    Spacer(minLength: 0)
                }
            }.padding(.horizontal, 22).padding(.vertical, 14)

            if !model.selectedForBatch.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.accent)
                    Text("已选 \(model.selectedForBatch.count) 条").font(.system(size: 12, weight: .semibold))
                    Rectangle().fill(Palette.separator).frame(width: 1, height: 18).padding(.horizontal, 2)
                    Menu {
                        ForEach(model.groups) { group in Button(group.name) { model.setBatchTag(group.id) } }
                        Divider()
                        Button("取消标签 · 导入到工程底部") { model.setBatchTag(AudioAsset.unassignedTag) }
                    } label: {
                        Label("批量设置分组", systemImage: "tag").font(.system(size: 11, weight: .medium))
                    }.menuStyle(.borderlessButton)
                        .mixtooltip(title: "批量设置分组", detail: "把所选素材统一放入某个 Mix 分组，或取消分组并导入到工程底部。")
                    Button(role: .destructive) { confirmBatchDelete = true } label: {
                        Label("删除所选", systemImage: "trash")
                            .font(.system(size: 11, weight: .medium))
                    }.buttonStyle(.bordered).controlSize(.small)
                        .accessibilityLabel("批量删除所选素材")
                        .mixtooltip(
                            title: "删除所选素材",
                            detail: "从应用当前列表移除所选素材，不删除磁盘文件，也不修改 REAPER 工程。",
                            disabledReason: model.isOpeningProject ? "工程正在打开。" : nil
                        )
                    Button("取消选择") { model.selectedForBatch.removeAll() }.buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
                        .mixtooltip(title: "取消选择", detail: "清除当前批量勾选的素材。")
                    Spacer()
                }.padding(.horizontal, 22).padding(.vertical, 9).background(Palette.accent.opacity(0.07))
                    .disabled(model.isOpeningProject)
            }

            if model.isImporting {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small).tint(Palette.accent)
                    Text("正在读取音频并生成波形").font(.system(size: 11, weight: .medium))
                    Text("\(model.importCompleted) / \(model.importTotal)").font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
                    Spacer()
                    Text(model.importCurrentFilename).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Button("取消") { model.cancelImport() }.buttonStyle(.plain).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                        .mixtooltip(title: "取消导入", detail: "停止当前正在进行的音频读取。")
                }.padding(.horizontal, 22).padding(.vertical, 9).background(Palette.accent.opacity(0.035))
                ProgressView(value: model.importProgress).tint(Palette.accent).progressViewStyle(.linear).frame(height: 2)
            }

            if model.isOpeningProject {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small).tint(Palette.mint)
                    Text("正在打开工程").font(.system(size: 11, weight: .medium))
                    Text("\(model.projectOpenCompleted) / \(model.projectOpenTotal)").font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
                    Spacer()
                    Text(model.projectOpenCurrentFilename).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Button("取消") { model.cancelProjectOpen() }.buttonStyle(.plain).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                        .mixtooltip(title: "取消打开工程", detail: "停止读取当前工程，保留已经打开的原工程。")
                }.padding(.horizontal, 22).padding(.vertical, 9).background(Palette.mint.opacity(0.035))
                ProgressView(value: model.projectOpenProgress).tint(Palette.mint).progressViewStyle(.linear).frame(height: 2)
            }

            if !model.missingProjectAssets.isEmpty && !model.isOpeningProject {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("缺失 \(model.missingProjectAssets.count) 条素材").font(.system(size: 11, weight: .semibold))
                        Text(missingProjectAssetPreview + (model.missingProjectAssets.count > 3 ? " 等" : ""))
                            .font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if model.isRelinkingMissingAssets {
                        ProgressView().controlSize(.small)
                        Text("正在查找…").font(.system(size: 10)).foregroundStyle(.secondary)
                    } else {
                        Button("重新定位…") { model.relinkMissingProjectAssets() }
                            .buttonStyle(.bordered).controlSize(.small)
                            .mixtooltip(title: "重新定位缺失素材", detail: "查找缺失素材的位置，并按文件夹重新定位。")
                    }
                }.padding(.horizontal, 22).padding(.vertical, 8).background(Color.orange.opacity(0.06))
            }

            listHeader
            if visibleAssets.isEmpty {
                emptyState.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .disabled(model.isOpeningProject)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(visibleAssets) { asset in assetRow(asset) }
                    }.padding(.horizontal, 12)
                }.scrollIndicators(.visible)
                    .disabled(model.isOpeningProject)
            }

            VStack(spacing: 8) {
                if model.isReaperImporting {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.to.line").foregroundStyle(Palette.mint)
                        Text("正在导入 REAPER").font(.system(size: 11, weight: .semibold))
                        Text(model.reaperImportCurrentFile.isEmpty ? "等待 REAPER 开始…" : model.reaperImportCurrentFile)
                            .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 4)
                        Text("\(model.reaperImportCompleted) / \(model.reaperImportTotal)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced)).monospacedDigit()
                    }
                    ProgressView(value: model.reaperImportProgress).tint(Palette.mint).progressViewStyle(.linear)
                }
                HStack(spacing: 12) {
                    Image(systemName: "info.circle").foregroundStyle(Palette.accent)
                    Text("已分组音频位于对应 Mix 轨道下；缺少的 Mix 轨道会在导入时新建；未分配素材会在工程末尾新建轨道。")
                        .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 8)
                    Button { beginReaperImport() } label: {
                        Label(model.isReaperImporting ? "正在导入…" : "创建轨道并导入",
                              systemImage: model.isReaperImporting ? "arrow.triangle.2.circlepath" : "arrow.up.forward.app")
                            .font(.system(size: 12, weight: .semibold))
                    }.buttonStyle(.borderedProminent).tint(Palette.mint).controlSize(.regular)
                        .mixtooltip(
                            title: "创建轨道并导入",
                            detail: "把已分组素材发送到 REAPER；缺少的 Mix 轨道会新建，随后把素材导入对应轨道。",
                            disabledReason: reaperImportDisabledReason
                        )
        .disabled(!model.reaperReady || model.bridgeNeedsRestart || model.assets.isEmpty || model.isImporting || model.isOpeningProject || model.isReaperImporting)
                }
            }.padding(.horizontal, 18).padding(.vertical, 11).background(Palette.sidebar)
            PlaybackDockView(model: model, playback: model.playback, position: model.playbackPosition)
        }
        .confirmationDialog("自动新建缺少的 Mix 轨道？", isPresented: $showCreateMixConfirmation, titleVisibility: .visible) {
            Button("新建并导入") { model.sendToReaper() }
            Button("取消", role: .cancel) { }
        } message: {
            Text("以下 Mix 轨道在 REAPER 中不存在：\(missingMixSummary(model.missingTargetGroupNames))。将在工程末尾新建它们，并作为导入素材的父级总线。")
        }
        .confirmationDialog("移除所选素材？", isPresented: $confirmBatchDelete, titleVisibility: .visible) {
            Button("移除 \(model.selectedForBatch.count) 条素材", role: .destructive) {
                model.removeSelectedForBatch()
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("只会从当前软件列表移除，不会删除磁盘文件，也不会改变 REAPER 工程。")
        }
        .overlay {
            if isDropTargeted {
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(Palette.accent.opacity(0.12))
                    RoundedRectangle(cornerRadius: 14).stroke(Palette.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    VStack(spacing: 8) {
                        Image(systemName: "arrow.down.doc").font(.system(size: 30, weight: .semibold))
                        Text("释放以导入音频或文件夹").font(.system(size: 14, weight: .semibold))
                        Text("文件夹会递归读取其中的音频文件").font(.system(size: 11)).foregroundStyle(.secondary)
                    }.foregroundStyle(Palette.accent)
                }.padding(10).allowsHitTesting(false)
            }
        }
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $isDropTargeted) { providers in
            guard !model.isImporting, !model.isOpeningProject, !model.isRelinkingMissingAssets else { return false }
            loadDroppedURLs(providers)
            return true
        }
    }

    private func loadDroppedURLs(_ providers: [NSItemProvider]) {
        Task { @MainActor in
            var urls: [URL] = []
            for provider in providers {
                if let url = await Self.fileURL(from: provider) {
                    urls.append(url)
                }
            }
            guard !urls.isEmpty else {
                model.status = "未读取到拖入的文件"
                return
            }
            model.importDroppedURLs(urls)
        }
    }

    private static func fileURL(from provider: NSItemProvider) async -> URL? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
                if let data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private var missingProjectAssetPreview: String {
        model.missingProjectAssets.prefix(3)
            .map { URL(fileURLWithPath: $0.path).lastPathComponent }
            .joined(separator: "、")
    }

    private var listHeader: some View {
        HStack(spacing: 10) {
            Button { model.toggleBatchSelection(for: visibleAssets) } label: {
                Image(systemName: !visibleAssets.isEmpty && visibleAssets.allSatisfy { model.selectedForBatch.contains($0.id) } ? "checkmark.square.fill" : "square")
                    .font(.system(size: 14)).foregroundStyle(Palette.accent).frame(width: 30, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("全选或取消全选当前素材")
                .mixtooltip(title: "全选当前结果", detail: "勾选当前筛选结果中的所有素材，用于批量分组或删除。")
            Text("素材名称").frame(maxWidth: .infinity, alignment: .leading)
            Text("声道 · 时长 · 采样率").frame(width: 190, alignment: .leading)
            Text("Mix 分组").frame(width: 144, alignment: .leading)
            Spacer().frame(width: 27)
        }.font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.horizontal, 16).padding(.vertical, 5).background(Palette.sidebar.opacity(0.8))
            .disabled(model.isOpeningProject)
    }

    private func assetRow(_ asset: AudioAsset) -> some View {
        let selected = asset.id == model.selectedID
        let checked = model.selectedForBatch.contains(asset.id)
        return HStack(spacing: 10) {
            Button { model.toggleBatchSelection(asset) } label: {
                Image(systemName: checked ? "checkmark.square.fill" : "square").font(.system(size: 14))
                    .foregroundStyle(checked ? Palette.accent : .secondary.opacity(0.65)).frame(width: 30, height: 34).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("选择素材进行批量打标签")
                .mixtooltip(title: "勾选素材", detail: "勾选此素材以进行批量分组或删除。")
                .accessibilityValue(checked ? "已选择" : "未选择")
            AssetPlayButton(asset: asset, model: model, playback: model.playback)
            Button { model.select(asset) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(asset.filename).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                        if let side = asset.pairSide {
                            Text(side.rawValue).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(side == .left ? Palette.onAccent : Palette.onMint)
                                .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(side == .left ? Palette.accent : Palette.mint))
                        }
                    }
                    Text(asset.url.pathExtension.uppercased()).font(.system(size: 9, weight: .medium)).tracking(0.7).foregroundStyle(.tertiary)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .mixtooltip(title: "查看素材", detail: "选择此素材，在右侧查看波形、声道、分组和响度信息。")
            HStack(spacing: 12) {
                Text(asset.channels == 1 ? "MONO" : "ST \(asset.channels)").frame(width: 48, alignment: .leading)
                Text(asset.formattedDuration).monospacedDigit().frame(width: 72, alignment: .leading)
                Text("\(Int(asset.sampleRate / 1000)) kHz").monospacedDigit().frame(width: 58, alignment: .leading)
            }.font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
            Menu {
                ForEach(model.groups) { group in Button(group.name) { model.setTag(group.id, for: asset) } }
                Divider(); Button("未分配") { model.setTag(AudioAsset.unassignedTag, for: asset) }
            } label: {
                HStack(spacing: 7) {
                    Circle().fill(groupTint(tagDisplayName(asset.tag))).frame(width: 7, height: 7)
                    Text(tagDisplayName(asset.tag)).font(.system(size: 10, weight: .medium)).lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(.tertiary)
                }.frame(width: 136, height: 32, alignment: .leading).padding(.horizontal, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Palette.sidebar.opacity(0.9)))
            }.menuStyle(.borderlessButton).frame(width: 144)
                .mixtooltip(title: "更改 Mix 分组", detail: "把此素材放入指定的 Mix 分组。")
            Button { model.remove(asset) } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                    .frame(width: 26, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("移除素材")
                .mixtooltip(title: "移除素材", detail: "从应用当前列表移除，不删除磁盘文件，也不影响 REAPER。")
        }
        .padding(.horizontal, 8).frame(minHeight: 58)
        .background(selected ? Palette.accent.opacity(0.065) : .clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.separator).frame(height: 1).padding(.leading, 50) }
    }

    private var emptyState: some View {
        VStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(LinearGradient(colors: [Palette.accent.opacity(0.12), Palette.mint.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 74, height: 68)
                Image(systemName: "waveform.path").font(.system(size: 30, weight: .light)).foregroundStyle(Palette.accent)
            }
            Text(search.isEmpty ? "从音频开始整理" : "没有匹配的素材").font(.system(size: 17, weight: .semibold, design: .rounded))
            Text(search.isEmpty ? "导入后会自动识别常见分轨命名，并生成波形和时长。" : "试试其他文件名或 Mix 标签。")
                .font(.system(size: 12)).foregroundStyle(.secondary)
            if search.isEmpty {
                Button { model.importAudio() } label: { Label("选择音频文件", systemImage: "plus") }
                    .buttonStyle(.borderedProminent).tint(Palette.accent).controlSize(.regular)
                    .disabled(model.isImporting || model.isOpeningProject)
                    .mixtooltip(
                        title: "导入音频",
                        detail: "选择音频文件加入素材整理列表。",
                        disabledReason: materialImportDisabledReason(includeRelink: false)
                    )
            } else {
                Button("清除搜索") { search = "" }.buttonStyle(.bordered)
                    .mixtooltip(title: "清除搜索", detail: "清空搜索条件并恢复全部素材。")
            }
        }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var inspector: some View {
        GeometryReader { geometry in
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("检查器").font(.system(size: 15, weight: .bold, design: .rounded)).padding(.top, 6)
                        if let asset = model.selectedAsset {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(asset.filename).font(.system(size: 13, weight: .semibold)).lineLimit(2)
                                WaveformView(peaks: asset.peaks, frequencyBands: asset.frequencyBands).frame(height: 76)
                                Rectangle().fill(Palette.separator).frame(height: 1)
                                infoLine("时长", asset.formattedDuration)
                                infoLine("格式", asset.url.pathExtension.uppercased())
                                infoLine("采样率", "\(Int(asset.sampleRate)) Hz")
                                infoLine("声道", asset.channels == 1 ? "单声道" : "\(asset.channels) 声道")
                                infoLine("综合响度", asset.integratedLUFS.map { String(format: "%.1f LUFS", $0) } ?? "—")
                                infoLine("真峰值", asset.truePeakDBTP.map { String(format: "%.1f dBTP · 4×", $0) } ?? "—")
                                infoLine("声像", asset.pairSide == .left ? "极左 · L 配对" : asset.pairSide == .right ? "极右 · R 配对" : "居中")
                                Menu {
                                    ForEach(model.groups) { group in Button(group.name) { model.setTag(group.id, for: asset) } }
                                    Divider(); Button("未分配") { model.setTag(AudioAsset.unassignedTag, for: asset) }
                                } label: {
                                    HStack {
                                        Label("Mix 分组", systemImage: "tag")
                                        Spacer()
                                        Text(tagDisplayName(asset.tag)).foregroundStyle(groupTint(tagDisplayName(asset.tag)))
                                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 9)).foregroundStyle(.tertiary)
                                    }.font(.system(size: 11, weight: .medium)).padding(10).background(RoundedRectangle(cornerRadius: 9).fill(Palette.sidebar))
                                }.menuStyle(.borderlessButton)
                                    .mixtooltip(title: "Mix 分组", detail: "更改当前素材的 Mix 分组。")
                            }.padding(14).background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface))
                        } else {
                            Text("选择素材以查看波形、声道、时长和分组。")
                                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(14).background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface))
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("REAPER", systemImage: "cable.connector").font(.system(size: 12, weight: .semibold))
                                Spacer()
                                Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? Palette.mint : .orange).frame(width: 7, height: 7)
                                Text(model.bridgeNeedsRestart ? "需重启脚本" : model.reaperReady ? "已连接" : "未连接")
                                    .font(.system(size: 10, weight: .medium)).foregroundStyle(model.bridgeNeedsRestart ? .orange : .secondary)
                            }
                            HStack(spacing: 8) {
                                metricTile("轨道", "\(model.monitoredTracks.count)")
                                metricTile("Mix", "\(model.reaperTracks.count)")
                                metricTile("CPU", model.reaperCPU.map { String(format: "%.1f%%", $0) } ?? "—")
                            }
                            Button { uiState.showSetup = true } label: { Label("连接设置", systemImage: "slider.horizontal.3") }
                                .buttonStyle(.bordered).controlSize(.small)
                                .mixtooltip(title: "连接设置", detail: "查看 REAPER 连接状态、桥接脚本路径和安装步骤。")
                        }.padding(14).background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface))
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 14)
                    .padding(.bottom, 2)
                }
                .frame(maxHeight: geometry.size.height * 0.66)
                .scrollIndicators(.visible)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("实时路由", systemImage: "arrow.triangle.branch").font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("\(model.monitoredTracks.count)").font(.system(size: 10, design: .monospaced)).foregroundStyle(.tertiary)
                    }
                    if model.monitoredTracks.isEmpty {
                        Text("连接 REAPER 后显示轨道及输出目标").font(.system(size: 11)).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    } else {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(model.monitoredTracks) { track in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 5) {
                                            Text(track.name).font(.system(size: 10, weight: .medium)).lineLimit(1)
                                            Spacer(minLength: 0)
                                            Text("\(track.channels)ch · FX \(track.fxCount)").font(.system(size: 8, design: .monospaced)).foregroundStyle(.tertiary)
                                        }
                                        Text(track.routeDescription.isEmpty ? "无输出" : "→ \(track.routeDescription)").font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                                    }.padding(.vertical, 6).overlay(alignment: .bottom) { Rectangle().fill(Palette.separator).frame(height: 1) }
                                }
                            }
                        }.scrollIndicators(.visible)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface))
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
            .background(Palette.sidebar.opacity(0.55))
        }
        .background(Palette.sidebar.opacity(0.55))
    }

    private func metricTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading).padding(9).background(RoundedRectangle(cornerRadius: 9).fill(Palette.sidebar))
    }

    private var welcomeSheet: some View {
        VStack(spacing: 0) {
            HStack(spacing: 13) {
                if let icon = NSImage(named: "AppIcon") {
                    Image(nsImage: icon).resizable().scaledToFit().frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Mixx Tools for Reaper").font(.system(size: 22, weight: .bold, design: .rounded))
                    Text("为 REAPER 混音准备而生").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { dismissWelcome() } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                        .frame(width: 30, height: 30).background(Circle().fill(Palette.sidebar))
                }.buttonStyle(.plain).accessibilityLabel("关闭介绍")
                    .mixtooltip(title: "关闭介绍", detail: "关闭开始介绍窗口，进入应用主界面。")
            }.padding(.bottom, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles").foregroundStyle(Palette.accent)
                        Text("郁围YUV × GPT × DeepSeek 联合创作")
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                        Spacer()
                        Text("MIX SESSION PREP").font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1).foregroundStyle(.secondary)
                    }.padding(12).background(RoundedRectangle(cornerRadius: 11).fill(Palette.accent.opacity(0.1)))

                    HStack(spacing: 10) {
                        welcomeValueCard("永久免费", detail: "无订阅、无付费功能", icon: "infinity", tint: Palette.mint)
                        welcomeValueCard("无需授权", detail: "无需序列号或许可", icon: "checkmark.seal", tint: Palette.accent)
                    }
                    HStack(spacing: 10) {
                        welcomeValueCard("本地工作流", detail: "直接与本机 REAPER 协作", icon: "macbook.and.iphone", tint: Palette.accent)
                        welcomeValueCard("混音准备", detail: "整理素材、轨道与插件链", icon: "slider.horizontal.3", tint: Palette.mint)
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text("从这里开始").font(.system(size: 14, weight: .bold))
                        Text("在 REAPER 打开目标工程，连接桥接脚本后即可整理音频、试听和分组，也可以在轨道管理页搜索插件、查看 FX 链并调整顺序。")
                            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }.padding(14).background(RoundedRectangle(cornerRadius: 11).fill(Palette.sidebar))

                    HStack(spacing: 7) {
                        Image(systemName: "heart.fill").foregroundStyle(.pink)
                        Text("由郁围YUV创作 · 永久免费 · 永不付费 · 无授权")
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    }.padding(.horizontal, 2)
                }.padding(.vertical, 2)
            }.scrollIndicators(.visible)

            HStack(spacing: 7) {
                Text("当前版本").font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                Text("v\(AppVersion.current)")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(Palette.accent)
            }.padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(Palette.sidebar))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("当前版本 \(AppVersion.current)")
                .padding(.top, 12)
            Text("请点击右上角 × 关闭介绍")
                .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.top, 8)
        }.padding(22).frame(width: 560, height: 570).background(Palette.canvas)
    }

    private func welcomeValueCard(_ title: String, detail: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 34, height: 34).background(Circle().fill(tint.opacity(0.12)))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 12, weight: .bold))
                Text(detail).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }.padding(11).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 11).fill(Palette.surface))
    }

    private func dismissWelcome() {
        showWelcome = false
    }

    private var setupSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "cable.connector").font(.title2).foregroundStyle(Palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("连接 REAPER").font(.system(size: 18, weight: .bold, design: .rounded))
                    Text(model.bridgeNeedsRestart ? "桥接脚本已更新，请在 REAPER 中重新运行" : model.reaperReady ? "已连接到当前打开的工程" : "首次使用需安装并运行桥接脚本")
                        .font(.system(size: 11, weight: model.bridgeNeedsRestart ? .semibold : .regular))
                        .foregroundStyle(model.bridgeNeedsRestart ? .orange : .secondary)
                }
                Spacer()
                Button { uiState.showSetup = false } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                        .frame(width: 28, height: 28).background(Circle().fill(.primary.opacity(0.06)))
                }.buttonStyle(.plain).accessibilityLabel("关闭连接说明")
                    .mixtooltip(title: "关闭连接说明", detail: "关闭连接设置窗口，保留已安装的桥接脚本。")
            }.padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("请先在 REAPER 打开要导入素材的工程。ReaperPrep 会根据当前工程里的 Mix 轨道创建新轨、导入音频并设置路由。工程中的 Mix 轨道名称需要与素材标签完全一致。")
                        .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 12) {
                        instruction("1", "安装桥接脚本", "点击下面的“安装 / 更新桥接脚本”。应用会将脚本复制到 REAPER 用户资源目录。此操作只需在首次使用或更新应用后进行。")
                        pathRow
                        instruction("2", "在 REAPER 打开 Actions 列表", "切换到 REAPER，选择菜单 Actions → Show action list…；也可以按 ? 打开 Action List。")
                        instruction("3", "载入 ReaScript 文件", "在 Action List 中点击 New action… → Load ReaScript…（部分版本显示为 ReaScript: Load…）。在文件选择窗口按 ⌘⇧G，粘贴上方脚本路径并打开。")
                        instruction("4", "运行桥接脚本", "载入后，在 Action List 的搜索框输入 ReaperPrep，选中该脚本并双击，或选中后点击 Run。脚本会持续运行，Action List 可以关闭。")
                        instruction("5", "确认连接并导入", "回到本应用点击“检查连接”。显示“已连接”后，读取 RPP 分组或使用应用工程、为音频选择 Mix 标签，再点“创建轨道并导入”。")
                    }.padding(13).background(RoundedRectangle(cornerRadius: 12).fill(.primary.opacity(0.035)))

                    VStack(alignment: .leading, spacing: 7) {
                        Label("连接不上时", systemImage: "wrench.and.screwdriver").font(.system(size: 11, weight: .semibold))
                        Text("• 确认 REAPER 正在运行，桥接脚本已在 Action List 中执行。")
                        Text("• 确认 REAPER 当前打开的是目标工程；连接只读取当前工程的轨道。")
                        Text("• 若提示缺少 Mix 轨道，导入时可确认自动新建；也可检查左侧分组名称和 REAPER 轨道名是否一致。")
                        Text("• 如果之前运行过脚本仍显示未连接，可在 Action List 重新运行 ReaperPrep 脚本。")
                        Text("• 更新脚本后若版本号每秒跳动，说明还有旧实例在运行：在 Action List 中选中 ReaperPrep → Terminate，再重新运行一次。")
                    }.font(.system(size: 10)).foregroundStyle(.secondary).padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.orange.opacity(0.08)))
                }.padding(.vertical, 2)
            }

            HStack(spacing: 9) {
                Button("安装 / 更新桥接脚本") { model.installBridge() }.buttonStyle(.bordered)
                    .mixtooltip(title: "安装 / 更新桥接脚本", detail: "把当前版本的桥接脚本复制到 REAPER 用户资源目录；之后仍需在 REAPER 中运行脚本。")
                Button("检查连接") { model.refreshConnection() }.buttonStyle(.borderedProminent).tint(Palette.accent)
                    .mixtooltip(title: "检查连接", detail: "重新读取桥接心跳、状态文件和当前工程信息。")
                Spacer()
                if model.bridgeInstalled { Label("脚本已安装", systemImage: "checkmark.circle.fill").font(.system(size: 10)).foregroundStyle(Palette.mint) }
                Button("关闭") { uiState.showSetup = false }.keyboardShortcut(.cancelAction).buttonStyle(.bordered)
                    .mixtooltip(title: "关闭连接说明", detail: "关闭连接设置窗口。")
            }.padding(.top, 13)
            HStack(spacing: 6) {
                Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? Palette.mint : .orange).frame(width: 7, height: 7)
                Text(model.bridgeNeedsRestart ? model.status : model.reaperReady ? "桥接运行中 · \(model.monitoredTracks.count) 条轨道" : model.status)
                    .font(.system(size: 11, weight: model.bridgeNeedsRestart ? .semibold : .medium))
                    .foregroundStyle(model.bridgeNeedsRestart ? .orange : .secondary).lineLimit(1)
            }.padding(.top, 8)
        }.padding(20).frame(width: 610, height: 620)
    }

    private func instruction(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(Palette.onAccent).frame(width: 20, height: 20).background(Circle().fill(Palette.accent))
            VStack(alignment: .leading, spacing: 3) { Text(title).font(.system(size: 11, weight: .semibold)); Text(detail).font(.system(size: 10)).foregroundStyle(.secondary) }
        }
    }

    private var pathRow: some View {
        let path = AppPaths.bridgeDirectory.appendingPathComponent("reaper_bridge.lua").path
        return HStack(spacing: 8) {
            Image(systemName: "doc.text").foregroundStyle(Palette.accent)
            Text(path).font(.system(size: 9, design: .monospaced)).textSelection(.enabled).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(path, forType: .string)
                model.status = "已复制桥接脚本路径"
            } label: { Label("复制路径", systemImage: "doc.on.doc").font(.system(size: 9)) }.buttonStyle(.borderless)
                .mixtooltip(title: "复制桥接脚本路径", detail: "把桥接脚本的完整路径复制到剪贴板，方便在 REAPER 的 Load ReaScript 中使用。")
        }.padding(9).background(RoundedRectangle(cornerRadius: 8).fill(Palette.accent.opacity(0.07)))
    }

    private var statusBar: some View {
        let tone = statusTone
        return HStack(spacing: 11) {
            Group {
                if tone == .progress {
                    ProgressView().controlSize(.small).tint(tone.color)
                } else {
                    Image(systemName: tone.icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(tone.color)
                }
            }.frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(tone.title.uppercased()).font(.system(size: 8, weight: .bold, design: .rounded)).tracking(0.8).foregroundStyle(tone.color)
                Text(model.status).font(.system(size: 11, weight: .semibold)).foregroundStyle(.primary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if tone == .action {
                Button { uiState.showSetup = true } label: { Label("查看步骤", systemImage: "arrow.up.right.square") }
                    .buttonStyle(.borderedProminent).controlSize(.small).tint(tone.color)
                    .mixtooltip(title: "查看连接步骤", detail: "打开 REAPER 连接设置，查看缺失的连接步骤。")
            }
            if model.importFailureCount > 0 && !model.isImporting {
                Label("\(model.importFailureCount) 个文件未读取", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 9, weight: .medium)).foregroundStyle(.orange)
            }
            Text("\(model.assets.count) FILES").font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 18).padding(.vertical, 9)
        .frame(minHeight: 50)
        .background(tone.color.opacity(model.darkMode ? 0.13 : 0.09))
        .overlay(alignment: .top) { Rectangle().fill(tone.color.opacity(0.35)).frame(height: 1) }
    }

    private func infoLine(_ label: String, _ value: String) -> some View {
        HStack { Text(label).font(.system(size: 11)).foregroundStyle(.secondary); Spacer(); Text(value).font(.system(size: 11, weight: .medium)).lineLimit(1) }
    }

    private func groupColor(_ group: String) -> Color {
        groupTint(group)
    }
}
