import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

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

private struct RoutingIssue {
    let trackGUID: String?
    let message: String
}

private struct RoutingIssueJumpRequest: Equatable {
    let id = UUID()
    let trackGUID: String
}

private enum StatusTone {
    case action, error, progress, success, notice

    var color: Color {
        switch self {
        case .action: return .orange
        case .error: return .red
        case .progress: return MixxTheme.accent
        case .success: return MixxTheme.mint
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

private func isUnassignedGroupName(_ name: String) -> Bool {
    name == AudioAsset.unassignedTag || name == "未分配" || name == "未分配素材"
}

private func groupTint(_ group: String) -> Color {
    if isUnassignedGroupName(group) { return MixxTheme.unassigned }
    switch group {
    case "DRUM MIX", "BASS MIX", "GTR MIX", "AGR MIX", "KB MIX", "ACOUSTIC PIANO MIX", "SYNTH MIX", "STRING MIX", "HORN MIX", "VOC MIX", "BV MIX", "FXS MIX": return MixxTheme.accent
    default: return MixxTheme.mint
    }
}

/// Unassigned tags use a hollow dashed ring instead of a solid warning-colored
/// dot. Assigned groups keep their existing solid color dot.
private struct TagColorDot: View {
    let name: String
    var size: CGFloat = 7

    var body: some View {
        Group {
            if isUnassignedGroupName(name) {
                Circle()
                    .strokeBorder(MixxTheme.unassigned, style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [1.6, 1.6]))
                    .frame(width: size + 4, height: size + 4)
            } else {
                Circle().fill(groupTint(name)).frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Paired mono L/R markers live in their own narrow lane so they never shift
/// the filename or the metadata columns. They use the neutral glass language
/// rather than the accent/mint fills used for play state and Mix identity.
private struct PairSideBadge: View {
    let side: PairSide

    var body: some View {
        Text(side.rawValue)
            .font(MixxType.microBold)
            .foregroundStyle(.secondary)
            .frame(width: MaterialTableLayout.pairBadgeWidth,
                   height: MaterialTableLayout.pairBadgeHeight)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(MixxTheme.glassFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.7)
            )
            .accessibilityLabel(side == .left ? "左声道" : "右声道")
    }
}

/// Compact automatic-match confidence indicator. It uses the same neutral
/// transparent square language as the L/R badge so it never competes with the
/// color that already identifies the Mix group. It is informational only and
/// never a nested control inside a row.
private struct AudioMatchBadge: View {
    let match: AudioMatchResult
    var showsTooltip = true

    private var mark: some View {
        Text(match.confidence.shortLabel)
            .font(MixxType.microBold)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(width: MaterialTableLayout.confidenceBadgeWidth,
                   height: MaterialTableLayout.confidenceBadgeHeight)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(MixxTheme.glassFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.7)
            )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("自动匹配度：\(match.confidence.title)")
        .accessibilityValue("依据：\(match.evidence.reasonText)")
    }

    var body: some View {
        if showsTooltip {
            mark.mixtooltip(
                title: "自动匹配度：\(match.confidence.title)",
                detail: match.evidence.reasonText,
                priority: .helpful
            )
        } else {
            mark
        }
    }
}

/// A filename line that keeps its ellipsis at rest and reveals the full name
/// with a slow horizontal marquee after a deliberate hover. The state is
/// intentionally local to the cell so it never affects selection or scroll.
private struct MaterialFilenameMarquee: View {
    let text: String
    let resetToken: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var containerWidth: CGFloat = 0
    @State private var textWidth: CGFloat = 0
    @State private var isScrolling = false
    @State private var offset: CGFloat = 0
    @State private var marqueeTask: Task<Void, Never>?

    private var overflow: CGFloat {
        MaterialNameMarqueePolicy.overflow(textWidth: textWidth, containerWidth: containerWidth)
    }

    private var overflows: Bool {
        MaterialNameMarqueePolicy.shouldScroll(textWidth: textWidth, containerWidth: containerWidth)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                if overflows && !reduceMotion && isScrolling {
                    Text(text)
                        .font(MixxType.bodyStrong)
                        .fixedSize(horizontal: true, vertical: false)
                        .offset(x: -offset)
                } else if overflows && reduceMotion {
                    Text(text)
                        .font(MixxType.bodyStrong)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(text)
                } else {
                    Text(text)
                        .font(MixxType.bodyStrong)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(width: proxy.size.width, alignment: .leading)
            .clipped()
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering {
                    startMarqueeIfNeeded()
                } else {
                    resetMarquee()
                }
            }
            .onAppear {
                containerWidth = proxy.size.width
                textWidth = measuredTextWidth(text)
            }
            .onChange(of: proxy.size.width) { _, newWidth in
                containerWidth = newWidth
                resetMarquee()
            }
            .onChange(of: text) { _, newText in
                textWidth = measuredTextWidth(newText)
                resetMarquee()
            }
            .onChange(of: resetToken) { _, _ in
                resetMarquee()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                resetMarquee()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSView.boundsDidChangeNotification)) { _ in
                resetMarquee()
            }
            .onDisappear {
                resetMarquee()
            }
        }
        .frame(height: 18)
        .accessibilityLabel(text)
    }

    private func measuredTextWidth(_ value: String) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold)
        ]
        return (value as NSString).size(withAttributes: attributes).width
    }

    private func startMarqueeIfNeeded() {
        guard !reduceMotion, overflows else { return }
        marqueeTask?.cancel()
        marqueeTask = Task { @MainActor in
            let delay = MaterialNameMarqueePolicy.hoverDelaySeconds + MaterialNameMarqueePolicy.leadInSeconds
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            let distance = overflow
            let duration = MaterialNameMarqueePolicy.scrollDuration(
                textWidth: textWidth,
                containerWidth: containerWidth
            )
            guard distance > 0, duration > 0 else { return }
            isScrolling = true
            withAnimation(.linear(duration: duration)) {
                offset = distance
            }
        }
    }

    private func resetMarquee() {
        marqueeTask?.cancel()
        marqueeTask = nil
        isScrolling = false
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            offset = 0
        }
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
                    if playback.isPreparing { ProgressView().controlSize(.small).tint(MixxTheme.onAccent) }
                    else { Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill").font(MixxType.font(size: 15, weight: .bold)) }
                }
                .foregroundStyle(MixxTheme.onAccent).frame(width: 44, height: 44)
                .background(Circle().fill(asset == nil ? MixxTheme.accent.opacity(0.35) : MixxTheme.accent))
                .contentShape(Circle())
            }.buttonStyle(.plain).disabled(asset == nil)
                .accessibilityLabel(playback.isPlaying ? "暂停试听" : "播放试听")
                .mixtooltip(
                    title: playback.isPlaying ? "暂停试听" : "播放试听",
                    detail: "播放或暂停当前选中素材；空格键也可切换。",
                    disabledReason: asset == nil ? "请先在素材列表中选择一个素材。" : nil, priority: .none
                )
            Button { model.stopPlayback() } label: {
                Image(systemName: "stop.fill").font(MixxType.captionBold)
                    .foregroundStyle(.secondary).frame(width: 36, height: 36)
                    .background(Circle().fill(MixxTheme.glassFill))
                    .overlay(Circle().strokeBorder(MixxTheme.glassBorder, lineWidth: 0.7))
            }.buttonStyle(.plain).disabled(asset == nil)
                .accessibilityLabel("停止试听")
                .mixtooltip(
                    title: "停止试听",
                    detail: "停止播放并回到当前素材开头。",
                    disabledReason: asset == nil ? "请先在素材列表中选择一个素材。" : nil, priority: .none
                )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(asset?.filename ?? "选择素材后试听").font(MixxType.bodyStrong).lineLimit(1)
                    if playback.previewGainDB > 0 {
                        Text("+\(Int(playback.previewGainDB.rounded())) dB").font(MixxType.font(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(MixxTheme.mint)
                    }
                    Spacer(minLength: 8)
                    Text("\(formattedTime(position.currentTime)) / \(formattedTime(asset?.duration ?? 0))")
                        .font(MixxType.font(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                if let asset {
                    WaveformView(
                        peaks: asset.peaks,
                        frequencyBands: asset.frequencyBands
                    ).frame(height: 44)
                        .overlay {
                            GeometryReader { proxy in
                                let width = max(1, proxy.size.width)
                                let xForTime: (TimeInterval) -> CGFloat = { time in
                                    guard asset.duration > 0 else { return 0 }
                                    let fraction = min(1, max(0, time / asset.duration))
                                    return CGFloat(fraction) * width
                                }
                                ZStack(alignment: .leading) {
                                    Color.clear.contentShape(Rectangle())
                                    if asset.duration > 0 {
                                        let playheadX = xForTime(position.currentTime)
                                        if playheadX >= 0 && playheadX <= width {
                                            Capsule().fill(MixxTheme.accent).frame(width: 2, height: 34)
                                                .offset(x: playheadX)
                                                .allowsHitTesting(false)
                                        }
                                    }
                                }
                                .contentShape(Rectangle())
                                .gesture(SpatialTapGesture().onEnded { tap in
                                    let local = min(1, max(0, Double(tap.location.x) / Double(width)))
                                    model.seekAndPlay(to: local * asset.duration)
                                })
                            }
                        }.mixtooltip(title: "定位试听", detail: "点击波形任意位置，从该位置开始播放。", priority: .essential)
                    Slider(value: Binding(get: { position.currentTime }, set: { position.currentTime = $0 }),
                           in: 0...max(0.01, asset.duration), onEditingChanged: { editing in
                        position.isSeeking = editing
                        if !editing { model.seek(to: position.currentTime) }
                    }).controlSize(.mini).tint(MixxTheme.accent)
                        .mixtooltip(title: "试听进度", detail: "拖动以调整当前素材的试听位置。", priority: .helpful)
                } else {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(MixxTheme.glassFill).frame(height: 44)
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
                    .font(MixxType.micro).lineLimit(1).frame(maxWidth: 126)
            }.menuStyle(.borderlessButton).fixedSize()
                .mixtooltip(title: "输出设备", detail: "选择试听使用的音频输出设备；菜单内可刷新设备列表。", priority: .none)

            HStack(spacing: 7) {
                Image(systemName: "speaker.wave.2").font(MixxType.caption).foregroundStyle(.secondary)
                Slider(value: Binding(get: { Double(playback.previewVolume) }, set: { model.setPreviewVolume(Float($0)) }), in: 0...1)
                    .frame(width: 86).tint(MixxTheme.accent)
                    .mixtooltip(title: "试听音量", detail: "调整预览音量，不影响素材文件或 REAPER 轨道。", priority: .none)
                Text("\(Int((playback.previewVolume * 100).rounded()))%")
                    .font(MixxType.font(size: 11, weight: .medium, design: .monospaced))
                    .monospacedDigit().foregroundStyle(.secondary).frame(width: 36, alignment: .trailing)
            }
        }.padding(.horizontal, MaterialTableLayout.playbackInnerInset).padding(.vertical, 10)
            .mixxGlass(radius: 14, elevated: true)
            .padding(.horizontal, MaterialTableLayout.playbackOuterInset)
            .padding(.top, 4)
            .padding(.bottom, 10)
    }
}

private struct AssetPlayButton: View {
    let asset: AudioAsset
    @ObservedObject var model: SessionModel
    @ObservedObject var playback: PlaybackState
    @State private var isHovering = false

    private var isCurrent: Bool { playback.playingID == asset.id }
    private var isPlaying: Bool { isCurrent && playback.isPlaying }

    var body: some View {
        Button { model.play(asset) } label: {
            Group {
                if isCurrent && playback.isPreparing { ProgressView().controlSize(.small).tint(MixxTheme.accent) }
                else { Image(systemName: isPlaying ? "pause.fill" : "play.fill").font(MixxType.microBold) }
            }
            .foregroundStyle(isPlaying ? MixxTheme.onMint : (isCurrent || isHovering ? MixxTheme.accent : .secondary))
            .frame(width: 30, height: 30)
            .background(
                Circle().fill(isPlaying ? MixxTheme.mint : (isHovering ? MixxTheme.accent.opacity(0.14) : Color.clear))
            )
            .overlay(
                Circle().strokeBorder(
                    isPlaying ? Color.clear : (isHovering || isCurrent ? MixxTheme.accent.opacity(0.7) : MixxTheme.controlBorder),
                    lineWidth: 1
                )
            )
            .contentShape(Circle())
        }.buttonStyle(.plain)
            .onHover { isHovering = $0 }
            .mixtooltip(
                title: isPlaying ? "暂停试听" : "试听素材",
                detail: (isPlaying ? "暂停当前素材：" : "在应用内试听：") + asset.filename, priority: .none
            )
    }
}

private struct ImportPreflightSheet: View {
    @ObservedObject var model: SessionModel
    @Binding var isPresented: Bool

    @State private var submitError: String?

    private var preflight: SessionModel.ReaperImportPreflight { model.importPreflight }
    private var busy: Bool { model.isImporting || model.isOpeningProject || model.isReaperImporting }
    private var disabledReason: String? {
        if preflight.assets.isEmpty { return "请先导入素材。" }
        if !preflight.ambiguousGroups.isEmpty { return "REAPER 工程中存在重名的目标轨道，请先重命名后再试。" }
        if !model.reaperReady { return "请先连接 REAPER。" }
        if model.bridgeNeedsRestart { return "请先更新并重新运行 REAPER 桥接脚本。" }
        if busy { return "当前有导入或工程任务进行中。" }
        return nil
    }

    var body: some View {
        MixxSheetShell(
            title: "导入到 REAPER",
            subtitle: "确认目标轨道和新建项后一次发送全部素材；整个批次只产生一次 REAPER 撤销。",
            icon: "square.and.arrow.down",
            tint: MixxTheme.mint,
            width: 720,
            height: 660,
            scrolls: false,
            accessory: AnyView(
                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(preflight.assetCount) 条素材").font(MixxType.captionStrong)
                    Text("\(preflight.groups.count) 个目标组").font(MixxType.microRegular).foregroundStyle(.secondary)
                }
            ),
            onClose: { isPresented = false },
            closeLabel: "关闭导入确认"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    summaryStat(title: "已分组", value: "\(preflight.assignedCount)")
                    summaryStat(title: "未分配素材", value: "\(preflight.unassignedCount)")
                    summaryStat(title: "已有 Mix", value: "\(preflight.existingBusCount)")
                    summaryStat(title: "新建 Mix", value: "\(preflight.missingBusCount)")
                    summaryStat(title: "新建轨道", value: "\(preflight.newTrackCount)")
                    summaryStat(title: "操作", value: "\(preflight.operationCount)")
                }

                if !preflight.ambiguousGroups.isEmpty {
                    Label("以下目标轨道在 REAPER 中重名：\(preflight.ambiguousGroups.joined(separator: "、"))。请先改名后再导入。",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(MixxType.caption).foregroundStyle(.orange)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: MixxRadius.field).fill(Color.orange.opacity(0.09)))
                } else if preflight.missingBusCount > 0 {
                    Label("\(preflight.missingBusCount) 个缺少的 Mix 轨道会在工程末尾新建，并作为导入素材的父级总线。",
                          systemImage: "plus.circle.fill")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: MixxRadius.field).fill(MixxTheme.accent.opacity(0.07)))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("目标轨道").font(MixxType.captionStrong)
                    ScrollView {
                        VStack(spacing: 5) {
                            ForEach(preflight.groups) { group in
                                groupRow(group)
                            }
                        }
                    }.frame(maxHeight: 150)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("文件明细").font(MixxType.captionStrong)
                        Spacer()
                        Text("按分组顺序发送").font(MixxType.microRegular).foregroundStyle(.tertiary)
                    }
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(preflight.assets) { asset in
                                assetRow(asset)
                            }
                        }
                    }.frame(maxHeight: .infinity)
                }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 10) {
                if let error = submitError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(MixxType.caption).foregroundStyle(.orange)
                } else if let disabledReason {
                    Label(disabledReason, systemImage: "info.circle")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                } else {
                    Text("只会在 REAPER 中创建/导入轨道；不会修改磁盘上的音频文件。")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    Spacer()
                    Button("取消") { isPresented = false }
                        .keyboardShortcut(.cancelAction)
                    Button("创建轨道并导入") {
                        if model.sendToReaper() {
                            submitError = nil
                            isPresented = false
                        } else {
                            submitError = model.status
                        }
                    }
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(disabledReason != nil)
                    .mixtooltip(title: "创建轨道并导入", detail: "按确认的目标轨道创建缺少的 Mix 轨道并导入全部素材。", disabledReason: disabledReason, priority: .none)
                }
            }
        }
        .onAppear { submitError = nil }
    }

    private func summaryStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(MixxType.font(size: 18, weight: .bold)).monospacedDigit()
            Text(title).font(MixxType.microRegular).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mixxGlass(radius: 10)
    }

    private func statusDetails(_ status: SessionModel.ReaperImportPreflight.GroupSummary.Status) -> (String, Color) {
        switch status {
        case .existing: return ("使用已有 Mix", MixxTheme.mint)
        case .create: return ("将新建 Mix", MixxTheme.accent)
        case .ambiguous: return ("重名冲突", .orange)
        case .unassigned: return ("新建独立轨道", MixxTheme.unassigned)
        }
    }

    private func statusIcon(_ status: SessionModel.ReaperImportPreflight.GroupSummary.Status) -> String {
        switch status {
        case .existing: return "checkmark.circle.fill"
        case .create: return "plus.circle.fill"
        case .ambiguous: return "exclamationmark.triangle.fill"
        case .unassigned: return "circle.dashed"
        }
    }

    private func groupRow(_ group: SessionModel.ReaperImportPreflight.GroupSummary) -> some View {
        let details = statusDetails(group.status)
        return HStack(spacing: 8) {
            Image(systemName: statusIcon(group.status))
                .font(MixxType.microRegular).foregroundStyle(details.1)
            Text(group.name).font(MixxType.microStrong).lineLimit(1)
            Text("\(group.assetCount) 条").font(MixxType.microRegular).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(details.0).font(MixxType.micro).foregroundStyle(details.1)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(MixxTheme.glassFill))
    }

    private func assetRow(_ asset: SessionModel.ReaperImportPreflight.AssetSummary) -> some View {
        let details = statusDetails(asset.status)
        return HStack(spacing: 8) {
            Image(systemName: "waveform").font(MixxType.microRegular).foregroundStyle(.secondary)
            Text(asset.filename).font(MixxType.microRegular).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 8)
            Text(asset.destination).font(MixxType.micro).foregroundStyle(details.1).lineLimit(1)
            Text(details.0).font(MixxType.microRegular).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(MixxTheme.glassFill))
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

private enum MaterialCheckSection: String, CaseIterable, Identifiable {
    case findings = "检查项"
    case duplicates = "重复文件"

    var id: String { rawValue }
}

private struct MaterialCheckSheet: View {
    @ObservedObject var model: SessionModel
    @Binding var isPresented: Bool
    var onLocate: ([UUID]) -> Void

    @State private var section: MaterialCheckSection = .findings
    @State private var keepSelections: [String: UUID] = [:]
    @State private var notice: String?

    private var findings: [MaterialCheckFinding] { MaterialCheckBuilder.findings(for: model.assets) }
    private var affectedCount: Int { Set(findings.flatMap(\.assetIDs)).count }
    private var busy: Bool { model.isImporting || model.isOpeningProject || model.isRelinkingMissingAssets }
    private var scanning: Bool { model.duplicateScanPhase == .scanning }

    var body: some View {
        MixxSheetShell(
            title: "素材检查",
            subtitle: "结构化检查采样率、时长、峰值与 L/R 配对；重复文件按内容逐字节比对。",
            icon: "checklist",
            width: 820,
            height: 660,
            scrolls: false,
            accessory: model.assets.isEmpty ? nil : AnyView(
                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(model.assets.count) 条素材").font(MixxType.captionStrong)
                    if !findings.isEmpty {
                        Text("\(affectedCount) 条涉及检查项").font(MixxType.microRegular).foregroundStyle(.secondary)
                    }
                }
            ),
            onClose: { isPresented = false },
            closeLabel: "关闭素材检查"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                MixxSegmentedControl(
                    selection: $section,
                    options: MaterialCheckSection.allCases.map { MixxSegmentedOption($0, $0.rawValue) }
                )
                .accessibilityLabel("检查范围")

                if model.assets.isEmpty {
                    ContentUnavailableView("还没有导入素材", systemImage: "waveform", description: Text("先导入音频，检查结果和重复文件扫描会在这里显示。"))
                } else {
                    switch section {
                    case .findings:
                        findingsSection
                    case .duplicates:
                        duplicatesSection
                    }
                }
                Spacer(minLength: 0)
            }
        } footer: {
            HStack(spacing: 10) {
                Text("检查结果只读，不会修改磁盘文件或 REAPER 工程。")
                    .font(MixxType.caption).foregroundStyle(.secondary)
                Spacer()
                Button("完成") { isPresented = false }
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .mixtooltip(title: "完成", detail: "关闭素材检查，返回素材整理。", priority: .none)
            }
        }
        .onAppear { syncKeepSelections() }
        .onChange(of: model.duplicateGroups) { _, _ in syncKeepSelections() }
        .onChange(of: model.assets.map(\.id)) { _, _ in syncKeepSelections() }
    }

    private var findingsSection: some View {
        Group {
            if findings.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("目前没有发现明显异常", systemImage: "checkmark.seal.fill")
                        .font(MixxType.subtitle).foregroundStyle(MixxTheme.mint)
                    Text("自动检查不能代替试听。建议重点确认起点对齐、相位和录音本身的削波。")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                }.padding(.vertical, 10)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(findings) { finding in
                            findingRow(finding)
                        }
                    }
                }.frame(maxHeight: .infinity, alignment: .top)
            }
        }
    }

    private func findingRow(_ finding: MaterialCheckFinding) -> some View {
        let isWarning = finding.severity == .warning
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: isWarning ? "exclamationmark.triangle.fill" : "info.circle.fill")
                .font(MixxType.body).foregroundStyle(isWarning ? Color.orange : MixxTheme.accent)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(finding.title).font(MixxType.bodyStrong)
                    Spacer(minLength: 8)
                    Text("\(finding.assetIDs.count) 条素材")
                        .font(MixxType.micro).foregroundStyle(.secondary)
                }
                Text(finding.detail).font(MixxType.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !finding.assetIDs.isEmpty {
                    Text(assetPreview(finding.assetIDs))
                        .font(MixxType.microRegular).foregroundStyle(.tertiary)
                        .lineLimit(2).truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)
            Button("定位到素材") { onLocate(finding.assetIDs) }
                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                .disabled(busy || finding.assetIDs.isEmpty)
                .mixtooltip(
                    title: "定位到素材",
                    detail: "清除素材筛选并勾选这些素材，关闭检查面板。",
                    disabledReason: busy ? "当前有导入或工程任务进行中。" : (finding.assetIDs.isEmpty ? "这条检查项没有可定位的素材。" : nil), priority: .none
                )
        }
        .padding(12)
        .mixxGlass(radius: 12)
    }

    private var duplicatesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("重复文件扫描").font(MixxType.sectionTitle)
                    Text("按文件内容计算 SHA-256；只读扫描，不会移动或删除磁盘文件。")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if scanning {
                    Button("取消扫描") { model.cancelDuplicateScan() }
                        .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
                        .mixtooltip(title: "取消扫描", detail: "停止读取文件内容，保留当前素材列表。", priority: .none)
                } else {
                    Button(model.duplicateScanPhase == .completed ? "重新扫描" : "扫描重复文件") {
                        notice = nil
                        model.scanDuplicateContent()
                    }
                    .buttonStyle(MixxPrimaryButtonStyle()).controlSize(.regular)
                    .disabled(busy)
                    .mixtooltip(
                        title: "扫描重复文件",
                        detail: "逐字节读取每个素材并计算 SHA-256，只找出内容完全相同的文件。",
                        disabledReason: busy ? "当前有导入或工程任务进行中。" : nil, priority: .helpful
                    )
                }
            }

            if let notice {
                Label(notice, systemImage: "checkmark.circle.fill")
                    .font(MixxType.micro)
                    .foregroundStyle(MixxTheme.mint)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 9).fill(MixxTheme.mint.opacity(0.09)))
                    .accessibilityElement(children: .combine)
            }

            switch model.duplicateScanPhase {
            case .idle:
                VStack(spacing: 8) {
                    Image(systemName: "doc.on.doc").font(MixxType.font(size: 28, weight: .light)).foregroundStyle(MixxTheme.accent)
                    Text("尚未扫描重复文件").font(MixxType.subtitle)
                    Text("扫描后可逐组选择要保留的素材，并一次移除其余重复项。")
                        .font(MixxType.microRegular).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            case .scanning:
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("正在读取文件内容…").font(MixxType.microStrong)
                        Spacer()
                        Text("\(model.duplicateScanCompleted) / \(model.duplicateScanTotal)")
                            .font(MixxType.font(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    if model.duplicateScanTotal > 0 {
                        ProgressView(value: Double(model.duplicateScanCompleted), total: Double(model.duplicateScanTotal))
                            .tint(MixxTheme.accent).progressViewStyle(.linear)
                    }
                    Text(model.duplicateScanCurrentFile.isEmpty ? "正在准备扫描" : model.duplicateScanCurrentFile)
                        .font(MixxType.microRegular).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
                .padding(14)
                .mixxGlass(radius: 12)
                Spacer(minLength: 0)
            case .cancelled:
                VStack(spacing: 8) {
                    Image(systemName: "xmark.circle").font(MixxType.font(size: 26, weight: .light)).foregroundStyle(.secondary)
                    Text("已取消重复文件扫描").font(MixxType.subtitle)
                    Text("点击上方“扫描重复文件”重新开始。").font(MixxType.microRegular).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            case .completed:
                if model.duplicateGroups.isEmpty {
                    VStack(spacing: 8) {
                        Label("没有发现内容完全相同的文件", systemImage: "checkmark.seal.fill")
                            .font(MixxType.subtitle).foregroundStyle(MixxTheme.mint)
                        if model.duplicateScanFailed > 0 {
                            Text("\(model.duplicateScanFailed) 个文件无法读取，可能已移动或删除；结果可能不完整。")
                                .font(MixxType.microRegular).foregroundStyle(.orange)
                        } else {
                            Text("只比较文件内容；名称相似或标签相同不会被误判为重复。")
                                .font(MixxType.microRegular).foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    if model.duplicateScanFailed > 0 {
                        Label("\(model.duplicateScanFailed) 个文件无法读取，可能已移动或删除；结果可能不完整。",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(MixxType.micro).foregroundStyle(.orange)
                            .padding(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.08)))
                    }
                    ScrollView {
                        VStack(spacing: 10) {
                            ForEach(model.duplicateGroups) { group in
                                duplicateGroupCard(group)
                            }
                        }
                    }.frame(maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func duplicateGroupCard(_ group: MaterialDuplicateGroup) -> some View {
        let assets = group.assetIDs.compactMap { id in model.assets.first(where: { $0.id == id }) }
        let keepID = keepSelections[group.id] ?? assets.first?.id
        let remaining = max(0, assets.count - 1)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("\(assets.count) 条内容相同", systemImage: "doc.on.doc.fill")
                    .font(MixxType.captionStrong)
                Spacer(minLength: 8)
                Text(String(group.contentHash.prefix(12)) + "…")
                    .font(MixxType.font(size: 11, design: .monospaced)).foregroundStyle(.tertiary)
                Button("定位这组") { onLocate(group.assetIDs) }
                    .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                    .disabled(busy)
                    .mixtooltip(title: "定位这组素材", detail: "清除素材筛选并勾选这一组素材。", priority: .none)
            }
            Divider()
            ForEach(assets) { asset in
                Button { keepSelections[group.id] = asset.id } label: {
                    HStack(spacing: 10) {
                        Image(systemName: keepID == asset.id ? "largecircle.fill.circle" : "circle")
                            .font(MixxType.body)
                            .foregroundStyle(keepID == asset.id ? MixxTheme.accent : Color.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(asset.filename).font(MixxType.microStrong)
                                .lineLimit(1).truncationMode(.middle)
                            Text(duplicateAssetMeta(asset)).font(MixxType.microRegular).foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        if keepID == asset.id {
                            Text("保留").font(MixxType.microStrong).foregroundStyle(MixxTheme.accent)
                        }
                    }
                    .padding(.horizontal, 8).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(keepID == asset.id ? MixxTheme.accent.opacity(0.08) : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("保留 \(asset.filename)")
                .accessibilityValue(keepID == asset.id ? "已选择" : "未选择")
                .accessibilityAddTraits(keepID == asset.id ? .isSelected : [])
                .mixtooltip(title: "保留 \(asset.filename)", detail: "将这一条作为保留项；同组其他文件会被移除。", priority: .none)
            }
            HStack(spacing: 8) {
                Text("保留 1 条，移除其余 \(remaining) 条；操作可从应用撤销。")
                    .font(MixxType.microRegular).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button("移除其余 \(remaining) 条", role: .destructive) {
                    guard let keepID else { return }
                    let removed = model.removeDuplicateAssets(in: group, keeping: keepID)
                    if removed > 0 {
                        keepSelections[group.id] = nil
                        notice = "已移除 \(removed) 条重复素材，保留 1 条；不会删除磁盘文件。"
                    }
                }
                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                .disabled(remaining == 0 || busy || keepID == nil)
                .mixtooltip(
                    title: "移除重复素材",
                    detail: "只从应用当前列表移除所选保留项以外的文件，不删除磁盘文件，也不修改 REAPER。",
                    disabledReason: busy ? "当前有导入或工程任务进行中。" : (remaining == 0 ? "这一组没有可以移除的重复项。" : nil), priority: .essential
                )
            }
        }
        .padding(12)
        .mixxGlass(radius: 12)
    }

    private func duplicateAssetMeta(_ asset: AudioAsset) -> String {
        "\(asset.channels == 1 ? "MONO" : "ST \(asset.channels)") · \(asset.formattedDuration) · \(Int(asset.sampleRate.rounded())) Hz"
    }

    private func assetPreview(_ ids: [UUID]) -> String {
        let names = ids.compactMap { id in model.assets.first(where: { $0.id == id })?.filename }
        let shown = names.prefix(3).joined(separator: "、")
        return names.count > 3 ? "\(shown) 等 \(names.count) 条" : shown
    }

    private func syncKeepSelections() {
        let assetIDs = Set(model.assets.map(\.id))
        var next: [String: UUID] = [:]
        for group in model.duplicateGroups {
            let candidates = group.assetIDs.filter { assetIDs.contains($0) }
            guard let first = candidates.first else { continue }
            if let current = keepSelections[group.id], candidates.contains(current) {
                next[group.id] = current
            } else {
                next[group.id] = first
            }
        }
        if next != keepSelections { keepSelections = next }
    }
}

struct MainView: View {
    @EnvironmentObject private var model: SessionModel
    @EnvironmentObject private var uiState: AppUIState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var search = ""
    @State private var activeGroup: String?
    @State private var showWelcome = false
    @State private var showMaterialCheck = false
    @State private var materialScrollTarget: UUID?
    @State private var materialScrollTrigger = 0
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
    private var fxPresetSaveMessage: String {
        fxPresetSource?.saveMessage ?? "保存当前 FX 链的插件顺序。"
    }
    private var fxPresetSaveDisabled: Bool {
        fxPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || fxPresetSourceFXNames.isEmpty
    }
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
    @State private var routingIssueJumpIndex = 0
    @State private var routingIssueJumpRequest: RoutingIssueJumpRequest?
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
    @State private var showBatchRenamePresetAlert = false
    @State private var batchRenamePresetName = ""
    @State private var batchRenamePresetPendingDeletion: SessionModel.BatchRenamePreset?
    @State private var showTrackPalette = false
    @State private var trackPaletteError: String?
    @State private var trackColorTargetIDs: Set<String> = []
    @State private var customTrackColor = Color(red: 0.25, green: 0.48, blue: 0.88)
    @State private var showGroupRename = false
    @State private var groupNameDraft = ""
    @State private var groupToRename: String?
    @State private var showImportPreflight = false
    @State private var showGroupManager = false
    @State private var groupSelection: Set<String> = []
    @State private var newGroupDraft = ""
    @State private var groupManagerMessage = ""
    @State private var confirmDeleteGroups = false
    @State private var editingGroupID: String?
    @State private var editingGroupName = ""
    @FocusState private var searchFocused: Bool
    @FocusState private var trackSearchFocused: Bool
    @FocusState private var routeSearchFocused: Bool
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
        tag == AudioAsset.unassignedTag ? "未分配素材" : (model.groupName(forID: tag) ?? tag)
    }

    private var activeGroupTitle: String {
        guard let activeGroup else { return "音频素材" }
        if activeGroup == AudioAsset.unassignedTag { return "未分配素材" }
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
        guard model.reaperReady, !model.bridgeNeedsRestart, !model.isImporting, !model.isOpeningProject,
              !model.isReaperImporting, !model.assets.isEmpty else {
            model.sendToReaper()
            return
        }
        showImportPreflight = true
    }

    private var materialCheckFindings: [MaterialCheckFinding] {
        MaterialCheckBuilder.findings(for: model.assets)
    }

    private var materialCheckAffectedCount: Int {
        Set(materialCheckFindings.flatMap(\.assetIDs)).count
    }

    private func locateMaterialCheckAssets(_ ids: [UUID]) {
        materialScrollTarget = nil
        let assetsByID = Dictionary(uniqueKeysWithValues: model.assets.map { ($0.id, $0) })
        let available = ids.compactMap { assetsByID[$0] }
        if !available.isEmpty {
            search = ""
            activeGroup = nil
            model.selectedForBatch = Set(available.map(\.id))
            if let first = available.first {
                model.select(first)
                materialScrollTarget = first.id
            }
        }
        showMaterialCheck = false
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
        if pluginScope == .all {
            return model.pluginCatalogIndex.plugins(for: pluginFormatFilter)
        }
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
            return model.pluginCatalogIndex.plugins
        case .favorites:
            return model.pluginCatalogIndex.plugins.filter { model.favoritePluginIDs.contains($0.id) }
        case .recent:
            let index = model.pluginCatalogIndex
            return model.recentPluginIDs.compactMap { index.pluginsByID[$0] }
        }
    }

    private func pluginVendors(from formatPlugins: [SessionModel.PluginSnapshot]) -> [String] {
        if pluginScope == .all {
            return model.pluginCatalogIndex.vendors(for: pluginFormatFilter)
        }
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
                let fields = model.pluginCatalogIndex.searchFields[plugin.id]
                let name = fields?.name ?? plugin.fxName.lowercased()
                let ident = fields?.ident ?? plugin.ident.lowercased()
                let vendor = fields?.vendor ?? plugin.vendorDisplayName.lowercased()
                matchesSearch = name.contains(lowerQuery)
                    || ident.contains(lowerQuery)
                    || vendor.contains(lowerQuery)
            }
            return matchesVendor && matchesSearch
        }
    }

    private var pluginCatalogSummary: String {
        let refresh = model.pluginCatalogRefresh
        if refresh.isRefreshing { return "正在同步 REAPER 已扫描的插件目录…" }
        if refresh.phase == .failed, let error = refresh.errorMessage {
            return "插件目录刷新未完成：\(error)"
        }
        if model.reaperReady && !model.bridgeNeedsRestart {
            if model.reaperPlugins.isEmpty { return "REAPER 已连接 · 等待插件目录" }
            if let synced = refresh.lastSyncedAt {
                return "REAPER 已扫描 · \(model.reaperPlugins.count) 个可用插件 · 同步于 \(pluginCatalogTime(synced))"
            }
            return "REAPER 已扫描 · \(model.reaperPlugins.count) 个可用插件"
        }
        if model.reaperPlugins.count > 0 {
            return "上次目录 · \(model.reaperPlugins.count) 个缓存插件"
        }
        return "连接 REAPER 后扫描插件目录"
    }

    private func pluginCatalogTime(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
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

    private var routingIssueEntries: [RoutingIssue] {
        let known = Set(model.monitoredTracks.map(\.guid))
        let graph = effectiveRoutingGraph()
        var issues: [RoutingIssue] = []
        for track in model.monitoredTracks {
            if track.routeGUIDs.contains(where: { !known.contains($0) }) {
                issues.append(RoutingIssue(trackGUID: track.guid, message: "\(track.name)：路由目标已不存在"))
            }
            if track.routeGUIDs.contains(track.guid) {
                issues.append(RoutingIssue(trackGUID: track.guid, message: "\(track.name)：存在自路由"))
            }
            if track.routeGUIDs.isEmpty && !track.sendsToMaster {
                issues.append(RoutingIssue(trackGUID: track.guid, message: "\(track.name)：没有直接输出目标"))
            }
        }
        if RoutingGraph.hasCycle(graph) {
            issues.append(RoutingIssue(
                trackGUID: RoutingGraph.firstCycleTrack(in: graph, order: model.monitoredTracks.map(\.guid)),
                message: "检测到循环路由"
            ))
        }
        return issues
    }

    private var routingIssueTargetTracks: [String] {
        var seen = Set<String>()
        var targets: [String] = []
        for issue in routingIssueEntries {
            guard let guid = issue.trackGUID, seen.insert(guid).inserted else { continue }
            targets.append(guid)
        }
        return targets
    }

    private func jumpToNextRoutingIssue() {
        let targets = routingIssueTargetTracks
        guard !targets.isEmpty else { return }
        let nextIndex = routingIssueJumpIndex % targets.count
        routingIssueJumpIndex = (nextIndex + 1) % targets.count
        let target = targets[nextIndex]
        focusedRouteGUID = target
        routingIssueJumpRequest = RoutingIssueJumpRequest(trackGUID: target)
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
        contentWithSearchSync
    }

    private var mainLayout: some View {
        VStack(spacing: 0) {
            topBar
            if uiState.showTrackManager {
                trackManager.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { geometry in
                    let windowWidth = geometry.size.width
                    let tableColumns = MaterialTableLayout.columns(forWindowWidth: windowWidth)
                    HStack(spacing: 0) {
                        sidebar.frame(width: MaterialWorkspaceLayout.sidebarWidth(forWindowWidth: windowWidth))
                        Rectangle().fill(MixxTheme.separator).frame(width: MaterialWorkspaceLayout.dividerWidth)
                        content(columns: tableColumns).frame(maxWidth: .infinity, maxHeight: .infinity)
                        Rectangle().fill(MixxTheme.separator).frame(width: MaterialWorkspaceLayout.dividerWidth)
                        inspector.frame(width: MaterialWorkspaceLayout.inspectorWidth(forWindowWidth: windowWidth))
                    }
                    .frame(width: geometry.size.width, height: geometry.size.height)
                }
            }
            Rectangle().fill(MixxTheme.separator).frame(height: 1)
            statusBar
        }
    }

    private var contentWithSheets: some View {
        mainLayout
            .background(MixxSceneBackground())
            .sheet(isPresented: $uiState.showSetup) { setupSheet }
            .sheet(isPresented: $showWelcome) { welcomeSheet }
            .sheet(isPresented: $uiState.showHelp) {
                HelpGuideView(isPresented: $uiState.showHelp) {
                    uiState.showHelp = false
                    DispatchQueue.main.async { uiState.showSetup = true }
                }
            }
            .sheet(isPresented: $showMaterialCheck, onDismiss: {
                if materialScrollTarget != nil { materialScrollTrigger += 1 }
            }) {
                MaterialCheckSheet(model: model, isPresented: $showMaterialCheck) { ids in
                    locateMaterialCheckAssets(ids)
                }
            }
            .sheet(isPresented: $showImportPreflight) {
                ImportPreflightSheet(model: model, isPresented: $showImportPreflight)
            }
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
    }

    private var contentWithAlerts: some View {
        contentWithSheets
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
                }.disabled(fxPresetSaveDisabled)
            } message: {
                Text(fxPresetSaveMessage)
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
            .confirmationDialog("撤销 REAPER 的最近一步操作？", isPresented: $confirmUndoLatest, titleVisibility: .visible) {
                Button("撤销", role: .destructive) { model.undoLastTrackOperation() }
                Button("取消", role: .cancel) { }
            } message: { Text("将撤销：\(reaperUndoName)。REAPER 的编辑历史包含所有操作，不只本应用提交的批次。") }
            .confirmationDialog("重做 REAPER 的最近一步操作？", isPresented: $confirmRedoLatest, titleVisibility: .visible) {
                Button("重做") { model.redoLastTrackOperation() }
                Button("取消", role: .cancel) { }
            } message: { Text("将重做：\(reaperRedoName)。REAPER 会重新执行编辑历史中的下一步。") }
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
    }

    private var contentWithFocusEvents: some View {
        contentWithAlerts
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(.space, phases: .down) { press in
                let hasModifier = press.modifiers.contains(.command)
                    || press.modifiers.contains(.option)
                    || press.modifiers.contains(.control)
                    || press.modifiers.contains(.shift)
                guard let asset = model.selectedAsset,
                      MaterialPlaybackShortcutPolicy.shouldHandleSpace(
                          isMaterialWorkspace: !uiState.showTrackManager,
                          hasModalPanel: isAnyPanelOpenForShortcut,
                          isEditingText: isEditingTextForShortcut,
                          hasSelectedAsset: true,
                          hasModifiers: hasModifier
                      ) else { return .ignored }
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
    }

    private var contentWithTrackSync: some View {
        contentWithFocusEvents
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
    }

    private var contentWithGroupSync: some View {
        contentWithTrackSync
            .onChange(of: model.groups) { _, groups in
                guard let activeGroup, activeGroup != AudioAsset.unassignedTag else { return }
                let exists = groups.contains { $0.id == activeGroup }
                if !exists { self.activeGroup = nil }
            }
            .onChange(of: model.projectRevision) { _, _ in
                search = ""
                activeGroup = nil
                selectedTrackIDs.removeAll()
                collapsedFolderGUIDs.removeAll()
                routeSearch = ""
            }
    }

    private var contentWithSearchSync: some View {
        contentWithGroupSync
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

    private var isAnyPanelOpenForShortcut: Bool {
        NSApp.modalWindow != nil || NSApp.windows.contains(where: { $0.isSheet })
    }

    private var isEditingTextForShortcut: Bool {
        guard let responder = NSApp.keyWindow?.firstResponder else { return false }
        return responder is NSTextView || responder is NSTextField || responder is NSText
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
                Image(systemName: "doc.text").font(MixxType.micro)
                Text(model.currentProjectName)
                    .font(MixxType.microStrong)
                    .lineLimit(1).frame(maxWidth: 140, alignment: .leading)
                if model.projectDirty {
                    Circle().fill(Color.orange).frame(width: 6, height: 6)
                }
                Image(systemName: "chevron.down").font(MixxType.microBold).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10).frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(MixxTheme.glassFill))
        }
        .menuStyle(.borderlessButton).fixedSize()
        .accessibilityLabel(model.projectDirty ? "工程菜单，当前工程有未保存更改" : "工程菜单")
        .disabled(model.isOpeningProject)
        .mixtooltip(
            title: "工程",
            detail: "新建、打开、保存工程，或保存为模板；读取 RPP 分组是独立操作。",
            disabledReason: model.isOpeningProject ? "工程正在打开，完成前不能切换工程。" : nil, priority: .none
        )
    }

    private func toggleWindowZoom() {
        guard let window = NSApp.keyWindow?.sheetParent ?? NSApp.keyWindow ?? NSApp.mainWindow else { return }
        window.zoom(nil)
    }

    private var topBarBrand: some View {
        HStack(spacing: 10) {
            Group {
                if let icon = NSImage(named: "AppIcon") {
                    Image(nsImage: icon).resizable().aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: "waveform.path").resizable().scaledToFit().padding(8)
                        .background(LinearGradient(colors: [MixxTheme.accent, MixxTheme.mint], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
            }.frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { toggleWindowZoom() }
                .mixtooltip(title: "窗口缩放", detail: "双击应用图标放大或还原窗口。", priority: .none)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mixx Tools for Reaper").font(MixxType.sectionTitle)
                HStack(spacing: 6) {
                    Text("MIX SESSION PREP").font(MixxType.microStrong).tracking(1.3).foregroundStyle(.secondary)
                    Text("v\(AppVersion.current)")
                        .font(MixxType.font(size: 11, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(MixxTheme.sidebar))
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { toggleWindowZoom() }
            .mixtooltip(title: "窗口缩放", detail: "双击应用名称放大或还原窗口。", priority: .none)
        }
    }

    private var topBarWorkspaceSwitch: some View {
        HStack(spacing: 2) {
            modeButton("素材整理", icon: "waveform", selected: !uiState.showTrackManager) { uiState.showTrackManager = false }
            modeButton("轨道管理", icon: "slider.horizontal.3", selected: uiState.showTrackManager) { uiState.showTrackManager = true }
        }
        .padding(3)
        .mixxGlass(radius: 14, tint: MixxTheme.glassFill)
    }

    private var topBarConnectionButton: some View {
        Button { uiState.showSetup = true } label: {
            HStack(spacing: 8) {
                Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? MixxTheme.mint : .orange).frame(width: 8, height: 8)
                Text(connectionLabel)
            }.padding(.horizontal, 3)
        }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
            .accessibilityLabel("REAPER 连接")
            .accessibilityValue(connectionLabel)
            .mixtooltip(
                title: "REAPER 连接",
                detail: model.reaperReady && !model.bridgeNeedsRestart ? "查看连接状态、桥接脚本路径和当前工程信息。" : "打开连接设置，安装或重启桥接脚本以连接 REAPER。", priority: .none
            )
    }

    private var topBarActions: some View {
        HStack(spacing: 10) {
            projectMenu
            topBarConnectionButton
            utilityMenu
        }
    }

    private var topBar: some View {
        ZStack {
            HStack(spacing: 12) {
                topBarBrand
                Spacer(minLength: 12)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { toggleWindowZoom() }
                    .mixtooltip(title: "窗口缩放", detail: "双击顶栏空白处放大或还原窗口。", priority: .none)
                topBarActions
            }
            topBarWorkspaceSwitch
        }
        .padding(.horizontal, 24).padding(.vertical, 8)
            .mixxWindowGlassBar()
    }

    private var utilityMenu: some View {
        Menu {
            Button { uiState.showHelp = true } label: {
                Label("使用指南", systemImage: "questionmark.circle")
            }
            Button { model.darkMode.toggle() } label: {
                Label(model.darkMode ? "切换到浅色外观" : "切换到深色外观",
                      systemImage: model.darkMode ? "sun.max.fill" : "moon.fill")
            }
            Divider()
            Button { toggleWindowZoom() } label: {
                Label("放大或还原窗口", systemImage: "arrow.up.left.and.arrow.down.right")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "ellipsis.circle")
                Text("更多")
                    .font(MixxType.bodyMedium)
            }
            .padding(.horizontal, 10).frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(MixxTheme.glassFill))
        }
        .menuStyle(.borderlessButton).fixedSize()
        .accessibilityLabel("更多操作")
        .mixtooltip(title: "更多操作", detail: "打开使用指南、切换明暗外观，或放大/还原窗口。", priority: .none)
    }

    private func modeButton(_ title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(MixxType.font(size: 12, weight: selected ? .semibold : .medium))
                .padding(.horizontal, 12).frame(minWidth: 108, minHeight: 32)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selected ? MixxTheme.glassStrong : .clear))
                .foregroundStyle(selected ? MixxTheme.accent : Color.secondary)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).contentShape(Rectangle())
            .mixtooltip(
                title: title,
                detail: title == "轨道管理"
                    ? "切换到轨道管理工作区：改名、改色、效果器链和 REAPER 路由。"
                    : "切换到素材整理工作区：导入、试听、标签、分组和响度检查。", priority: .none
            )
            .accessibilityLabel(title)
            .accessibilityAddTraits(selected ? .isSelected : [])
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
                    Text("REAPER 轨道").font(MixxType.font(size: 26, weight: .bold))
                    Text("\(model.monitoredTracks.count) 条轨道 · 单轨或多轨快速改名、改色")
                        .font(MixxType.bodyMedium).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(MixxType.caption).foregroundStyle(.secondary)
                    TextField("搜索轨道或路由", text: $trackSearch).textFieldStyle(.plain).font(MixxType.body)
                        .frame(minWidth: 150, maxWidth: 240).focused($trackSearchFocused)
                        .accessibilityLabel("搜索轨道或路由")
                        .mixtooltip(title: "搜索轨道", detail: "按轨道名、插件名或路由目标筛选轨道。", priority: .none)
                    if !trackSearch.isEmpty {
                        Button { trackSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                            .buttonStyle(.plain).accessibilityLabel("清除轨道搜索")
                            .mixtooltip(title: "清除搜索", detail: "清空轨道和路由搜索条件。", priority: .none)
                    }
                }.padding(.horizontal, 12).frame(height: 38).mixxFieldBackground()
                    Button { showOperationHistory = true } label: { Label("操作记录", systemImage: "clock.arrow.circlepath") }
                    .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
                    .mixtooltip(title: "操作记录", detail: "查看本应用提交的 REAPER 操作记录，以及 REAPER 撤销/重做状态。", priority: .none)
                    Button { model.refreshConnection() } label: { Label("刷新", systemImage: "arrow.clockwise") }
                    .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
                    .mixtooltip(title: "刷新连接", detail: "立即重新读取 REAPER 轨道、FX、选中状态和编辑历史。", priority: .none)
            }.padding(.horizontal, 24).padding(.vertical, 18)

            HStack(spacing: 7) {
                Button { showRoutingMap = false } label: {
                    Label("轨道与插件", systemImage: "slider.horizontal.3")
                        .font(MixxType.bodyStrong).padding(.horizontal, 14).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(!showRoutingMap ? MixxTheme.accent.opacity(0.18) : MixxTheme.glassFill))
                        .foregroundStyle(!showRoutingMap ? MixxTheme.accent : .secondary)
                }.buttonStyle(.plain)
                    .mixtooltip(title: "轨道与插件", detail: "查看轨道层级、FX 链、颜色和批量操作。", priority: .none)
                    .accessibilityAddTraits(!showRoutingMap ? .isSelected : [])
                Button { showRoutingMap = true } label: {
                    Label("路由地图", systemImage: "point.3.connected.trianglepath.dotted")
                        .font(MixxType.bodyStrong).padding(.horizontal, 14).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(showRoutingMap ? MixxTheme.accent.opacity(0.18) : MixxTheme.glassFill))
                        .foregroundStyle(showRoutingMap ? MixxTheme.accent : .secondary)
                }.buttonStyle(.plain)
                    .mixtooltip(title: "路由地图", detail: "查看轨道输出与发送/接收关系，批量建立或移除路由。", priority: .none)
                    .accessibilityAddTraits(showRoutingMap ? .isSelected : [])
                Button { toggleReaperSelectionSync() } label: {
                    Label("同步选中", systemImage: "arrow.left.arrow.right")
                        .font(MixxType.captionMedium).padding(.horizontal, 10).frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(canManageTracks && syncReaperSelection ? MixxTheme.accent.opacity(0.16) : MixxTheme.glassFill))
                        .foregroundStyle(canManageTracks && syncReaperSelection ? MixxTheme.accent : Color.secondary)
                }.buttonStyle(.plain).disabled(!canManageTracks)
                    .accessibilityLabel("同步 REAPER 选中轨道")
                    .accessibilityValue(syncReaperSelection ? "已开启" : "已关闭")
                    .mixtooltip(
                        title: "同步选中",
                        detail: syncReaperSelection ? "已开启：应用聚焦轨道与 REAPER 选中轨道双向同步；点击关闭。" : "已关闭：点击开启，让应用聚焦轨道与 REAPER 选中轨道双向同步。",
                        disabledReason: trackManagementDisabledReason, priority: .helpful
                    )
                Button { newTrackName = ""; showCreateTrackPrompt = true } label: {
                    Label("新建轨道", systemImage: "plus")
                        .font(MixxType.captionMedium).padding(.horizontal, 10).frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MixxTheme.glassFill))
                        .foregroundStyle(Color.secondary)
                }.buttonStyle(.plain).disabled(!canManageTracks)
                    .accessibilityLabel("新建轨道")
                    .mixtooltip(
                        title: "新建轨道",
                        detail: "在 REAPER 当前工程末尾新建一条空轨道。",
                        disabledReason: trackManagementDisabledReason, priority: .none
                    )
                Spacer()
                if showRoutingMap {
                    Label("\(model.monitoredTracks.count) 轨道 · \(routingIssueEntries.count) 项检查", systemImage: routingIssueEntries.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(MixxType.micro).foregroundStyle(routingIssueEntries.isEmpty ? MixxTheme.mint : .orange)
                }
            }.padding(.horizontal, 22).padding(.bottom, 10)

            if showRoutingMap {
                routingManager
            } else {
            if !selectedTracks.isEmpty {
                HStack(spacing: 11) {
                    Label("已选 \(selectedTracks.count) 条", systemImage: "checkmark.circle.fill")
                        .font(MixxType.subtitle).foregroundStyle(MixxTheme.accent)
                    Rectangle().fill(MixxTheme.separator).frame(width: 1, height: 18)
                    Button { prepareBatchRename() } label: { Label("批量命名", systemImage: "textformat") }
                        .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small).disabled(!canManageTracks)
                        .mixtooltip(
                            title: "批量命名",
                            detail: "按前缀、后缀、查找替换、序号、顺序前缀或统一名称，为所选轨道批量改名。",
                            disabledReason: trackManagementDisabledReason, priority: .none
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
                            disabledReason: trackManagementDisabledReason, priority: .none
                        )
                    Button { selectedTrackIDs.removeAll() } label: {
                        Label("取消选择", systemImage: "xmark.circle")
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                        .mixtooltip(title: "取消选择", detail: "清除当前勾选的轨道。", priority: .none)
                    Spacer()
                    if model.trackOperationPending {
                        ProgressView().controlSize(.small)
                        Text("等待 REAPER 更新…").font(MixxType.microRegular).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 24).padding(.vertical, 11).background(MixxTheme.accent.opacity(0.08))
            }

            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Button { toggleAllVisibleTracks() } label: {
                            Image(systemName: allVisibleTracksSelected ? "checkmark.square.fill" : "square")
                                .font(MixxType.font(size: 16)).foregroundStyle(MixxTheme.accent).frame(width: 30, height: 32)
                        }.buttonStyle(.plain)
                            .accessibilityLabel("全选或取消选择当前筛选结果")
                            .accessibilityValue(allVisibleTracksSelected ? "已全选" : "未全选")
                            .mixtooltip(title: "全选当前轨道", detail: "勾选或取消勾选当前搜索筛选结果中的所有轨道。", priority: .none)
                        Text("轨道 / FX 插件").frame(maxWidth: .infinity, alignment: .leading)
                        Text("颜色").frame(width: 95, alignment: .leading)
                    }.font(MixxType.bodyStrong).foregroundStyle(.secondary)
                        .padding(.horizontal, 20).padding(.vertical, 12).background(MixxTheme.glassFill)
                    if !model.reaperReady {
                        VStack(spacing: 12) {
                            Image(systemName: "cable.connector").font(MixxType.font(size: 28)).foregroundStyle(MixxTheme.accent)
                            Text("连接 REAPER 后显示工程轨道").font(MixxType.font(size: 16, weight: .semibold))
                            Text("名称、插件链、颜色、轨道层级和输出路由会自动同步。")
                                .font(MixxType.body).foregroundStyle(.secondary)
                            Button("连接设置") { uiState.showSetup = true }.buttonStyle(MixxPrimaryButtonStyle())
                                .mixtooltip(title: "连接设置", detail: "打开 REAPER 桥接安装、重启和连接状态说明。", priority: .none)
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
                                .padding(.vertical, 6)
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                Rectangle().fill(MixxTheme.separator).frame(width: 1)
                pluginBrowser.frame(width: 360).frame(maxHeight: .infinity)
            }.background(Color.clear)
            }

            HStack(spacing: 8) {
                Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? MixxTheme.mint : .orange).frame(width: 8, height: 8)
                Text(model.trackOperationPending || model.bridgeNeedsRestart || statusTone == .error || statusTone == .action ? model.status : "轨道、插件链和颜色每秒同步；更改可在 REAPER 中撤销。")
                    .font(MixxType.font(size: 12, weight: model.bridgeNeedsRestart || statusTone == .error || statusTone == .action ? .semibold : .regular))
                    .foregroundStyle(model.bridgeNeedsRestart || statusTone == .error ? .red : statusTone == .action ? .orange : .secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Text("\(visibleTracks.count) / \(model.monitoredTracks.count) 条轨道")
                    .font(MixxType.font(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
            }.padding(.horizontal, 18).padding(.vertical, 10)
                .mixxGlassPane(tint: MixxTheme.footer)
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
            : MixxTheme.separator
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
                    .font(MixxType.bodyMedium)
                    .foregroundStyle(batchSelected ? MixxTheme.accent : Color.secondary.opacity(0.6))
                    .frame(width: 22, height: 30)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("选为批量路由来源")
                .mixtooltip(title: "选为路由来源", detail: "勾选此轨道作为批量路由来源；右侧可一次编辑多条来源。", priority: .none)
                .accessibilityValue(batchSelected ? "已选择" : "未选择")

            Button { focusedRouteGUID = track.guid } label: {
                HStack(spacing: 10) {
                    Text(String(format: "%02d", track.index + 1)).font(MixxType.font(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary).frame(width: 24, alignment: .trailing)
                    RoundedRectangle(cornerRadius: 2).fill(trackColor).frame(width: 4, height: 22)
                    if track.depth > 0 {
                        Image(systemName: "arrow.turn.down.right").font(MixxType.microRegular).foregroundStyle(MixxTheme.accent)
                    }
                    Text(track.name).font(MixxType.bodyStrong).lineLimit(1).foregroundStyle(.primary)
                    Text("\(track.channels)ch").font(MixxType.font(size: 11, design: .monospaced)).foregroundStyle(.tertiary)
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }.buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .leading)
                .mixtooltip(title: "查看此轨道", detail: "在右侧打开这条轨道的路由设置。", priority: .helpful)

            routeDetailButton(track, sendCount: sendCount, receiveCount: receiveCount, hasExplicit: hasExplicit)
            if !hasExplicit {
                Text(baseOutputLabel(track) == "无输出" ? "无输出" : "仅\(baseOutputLabel(track))")
                    .font(MixxType.micro)
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .mixtooltip(title: "基础输出", detail: "当前轨道没有显式路由时的默认输出：\(baseOutputLabel(track))。", priority: .helpful)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .padding(.leading, CGFloat(min(track.depth, 5)) * 16)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(focused ? MixxTheme.accent.opacity(0.15) : batchSelected ? MixxTheme.accent.opacity(0.08) : hasExplicit ? MixxTheme.routeRowTint : MixxTheme.glassFill))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(focused ? MixxTheme.accent.opacity(0.30) : MixxTheme.glassBorder.opacity(0.7), lineWidth: 0.7))
        .contentShape(Rectangle())
        .opacity(matchesFilter ? 1 : 0.3)
    }

    private func routeDetailButton(_ track: SessionModel.TrackSnapshot, sendCount: Int, receiveCount: Int, hasExplicit: Bool) -> some View {
        let foreground = hasExplicit ? MixxTheme.routeActiveForeground : MixxTheme.routeInactiveForeground
        let background = hasExplicit ? MixxTheme.routeActive : MixxTheme.routeInactiveBackground
        let border = hasExplicit ? MixxTheme.routeActiveBorder : MixxTheme.routeInactiveBorder
        let label = HStack(spacing: 5) {
            Image(systemName: "arrow.triangle.branch").font(MixxType.microStrong)
            Text("ROUTE").font(MixxType.microBold)
            Text("↑\(sendCount) ↓\(receiveCount)")
                .font(MixxType.font(size: 11, weight: .bold, design: .monospaced))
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
                detail: "显式发送 \(sendCount) 条，接收 \(receiveCount) 条。点击查看发送、接收和基础输出。", priority: .none
            )
    }

    private var routingManager: some View {
        let metrics = routingMetrics()
        let inspectorIsEmpty = activeRouteSources.isEmpty
        return Group {
            if inspectorIsEmpty {
                // With no selected source, the right pane's top edge must match the
                // left "Output target" header. Split the page into two rows so the
                // alignment comes from layout rather than measured coordinates.
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 0) {
                        routingOverview(metrics: metrics)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        Color.clear.frame(width: 341, height: 1)
                    }
                    HStack(alignment: .top, spacing: 0) {
                        VStack(spacing: 0) {
                            routingTableHeader
                            routingTrackList(metrics: metrics)
                        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        Color.clear.frame(width: 1, height: 1)
                        routeInspector
                            .frame(width: 340)
                            .frame(maxHeight: .infinity, alignment: .top)
                    }.frame(maxHeight: .infinity)
                }
                .overlay(alignment: .trailing) {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Rectangle().fill(MixxTheme.separator).frame(width: 1)
                        Color.clear.frame(width: 340, height: 1)
                    }
                    .frame(maxHeight: .infinity)
                    .allowsHitTesting(false)
                }
            } else {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        routingOverview(metrics: metrics)
                        routingTableHeader
                        routingTrackList(metrics: metrics)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    Rectangle().fill(MixxTheme.separator).frame(width: 1)
                    routeInspector
                        .frame(width: 340)
                        .frame(maxHeight: .infinity, alignment: .center)
                }
            }
        }.background(Color.clear)
            .onAppear {
                let ids = Set(model.monitoredTracks.map(\.guid))
                batchRouteSourceIDs.formIntersection(ids)
            }
            .onChange(of: model.monitoredTracks) { _, tracks in
                let ids = Set(tracks.map(\.guid))
                batchRouteSourceIDs.formIntersection(ids)
            }
            .onChange(of: routingIssueTargetTracks) { _, _ in
                routingIssueJumpIndex = 0
            }
    }

    private func routingOverview(metrics: RoutingMetrics) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Text("路由地图").font(MixxType.pageTitle)
                Text("按 REAPER 轨道层级浏览每条轨道的直接输出；选择轨道后可添加或移除连接。")
                    .font(MixxType.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.padding(16)
            HStack(spacing: 8) {
                Button { toggleAllRoutingSources() } label: {
                    Image(systemName: allRoutingSourcesSelected ? "checkmark.square.fill" : "square")
                        .font(MixxType.bodyMedium).foregroundStyle(MixxTheme.accent)
                }.buttonStyle(.plain)
                    .accessibilityLabel("全选或取消全选路由来源")
                    .accessibilityValue(allRoutingSourcesSelected ? "已全选" : "未全选")
                    .mixtooltip(title: "全选路由来源", detail: "勾选或取消勾选全部轨道作为批量路由来源。", priority: .none)
                Text(batchRouteSourceIDs.isEmpty
                     ? "全选；右侧直接点击目标即可路由"
                     : "已选 \(batchRouteSourceIDs.count) 条来源 · 右侧直接点击目标即可批量路由")
                    .font(MixxType.micro).foregroundStyle(.secondary).lineLimit(1)
                if !batchRouteSourceIDs.isEmpty {
                    Button("清除") { batchRouteSourceIDs.removeAll() }
                        .buttonStyle(.plain).font(MixxType.micro).foregroundStyle(.secondary)
                        .mixtooltip(title: "清除路由来源", detail: "清除当前勾选的批量路由来源。", priority: .none)
                }
                Spacer(minLength: 6)
            }.padding(.horizontal, 16).padding(.bottom, 8)
            HStack(spacing: 8) {
                Circle().fill(MixxTheme.routeActive).frame(width: 6, height: 6)
                Text("有路由 \(metrics.withRoutes) · 仅基础输出 \(metrics.onlyBase) · 无输出 \(metrics.noOutput)")
                    .font(MixxType.micro).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 6)
                Text("↑ 发送 · ↓ 接收").font(MixxType.micro).foregroundStyle(MixxTheme.routeActive)
                MixxSegmentedControl(
                    selection: $routeFilter,
                    options: RouteFilter.allCases.map { MixxSegmentedOption($0, $0.rawValue) },
                    height: 24,
                    compact: true
                )
                    .frame(width: 205)
                    .mixtooltip(title: "路由筛选", detail: "全部、有路由或无路由；不匹配的轨道只淡化，保留文件夹层级。", priority: .none)
            }.padding(.horizontal, 16).padding(.bottom, 10)
            if !routingIssueEntries.isEmpty {
                Button {
                    jumpToNextRoutingIssue()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Label("发现 \(routingIssueEntries.count) 项需要检查", systemImage: "exclamationmark.triangle.fill")
                                .font(MixxType.microStrong).foregroundStyle(.orange)
                            Spacer(minLength: 6)
                            if !routingIssueTargetTracks.isEmpty {
                                Text("点击跳转")
                                    .font(MixxType.microRegular).foregroundStyle(.orange.opacity(0.85))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 8, weight: .semibold))
                                    .foregroundStyle(.orange.opacity(0.85))
                            }
                        }
                        ForEach(Array(routingIssueEntries.prefix(4).enumerated()), id: \.offset) { _, issue in
                            Text("• \(issue.message)").font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1)
                        }
                        if routingIssueEntries.count > 4 {
                            Text("另有 \(routingIssueEntries.count - 4) 项")
                                .font(MixxType.microRegular).foregroundStyle(.tertiary)
                        }
                    }
                    .padding(11).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.08)))
                    .contentShape(RoundedRectangle(cornerRadius: 10))
                }.buttonStyle(.plain)
                    .disabled(routingIssueTargetTracks.isEmpty)
                    .accessibilityLabel("路由检查，共 \(routingIssueEntries.count) 项")
                    .accessibilityValue(routingIssueTargetTracks.isEmpty
                                        ? "没有可跳转的轨道"
                                        : "可跳转 \(routingIssueTargetTracks.count) 条轨道")
                    .accessibilityHint("点击跳转到下一条提示的轨道；多项提示按列表从上到下的顺序循环。")
                    .mixtooltip(
                        title: "路由检查",
                        detail: "点击跳转到提示对应的轨道；有多项提示时按从上到下的顺序循环。",
                        disabledReason: routingIssueTargetTracks.isEmpty ? "当前检查项没有可定位的轨道。" : nil,
                        priority: .helpful
                    )
                    .padding(.horizontal, 12).padding(.bottom, 10)
            }
        }
    }

    private var routingTableHeader: some View {
        HStack {
            Text("轨道与总线").font(MixxType.captionStrong).foregroundStyle(.secondary)
            Spacer()
            Text("输出目标").font(MixxType.captionStrong).foregroundStyle(.secondary)
        }.padding(.horizontal, 16).padding(.vertical, 9).background(MixxTheme.glassFill)
    }

    @ViewBuilder
    private func routingTrackList(metrics: RoutingMetrics) -> some View {
        if model.monitoredTracks.isEmpty {
            ContentUnavailableView("尚无轨道数据", systemImage: "point.3.connected.trianglepath.dotted", description: Text("连接 REAPER 并运行桥接脚本后，路由结构会显示在这里。"))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 7) {
                        ForEach(model.monitoredTracks) { track in
                            routingMapRow(track, metrics: metrics).id(track.guid)
                        }
                    }.padding(12)
                }.scrollIndicators(.visible)
                    .onChange(of: routingIssueJumpRequest, initial: true) { _, request in
                        guard let request else { return }
                        if reduceMotion {
                            proxy.scrollTo(request.trackGUID, anchor: .center)
                        } else {
                            withAnimation(.easeInOut(duration: 0.22)) {
                                proxy.scrollTo(request.trackGUID, anchor: .center)
                            }
                        }
                    }
            }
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
                        .font(MixxType.sheetTitle)
                    VStack(alignment: .leading, spacing: 5) {
                        if sources.count == 1, let source = sources.first {
                            Text(source.name).font(MixxType.font(size: 16, weight: .semibold)).lineLimit(2)
                            Text("直接输出目标").font(MixxType.micro).foregroundStyle(.secondary)
                            if !source.routeDescription.isEmpty {
                                Text(source.routeDescription)
                                    .font(MixxType.microRegular).foregroundStyle(MixxTheme.routeActive)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            let receiveCount = model.monitoredTracks.filter { $0.routeGUIDs.contains(source.guid) }.count
                            Text("显式发送 \(source.routeGUIDs.count) · 接收 \(receiveCount) · 基础输出 \(baseOutputLabel(source))")
                                .font(MixxType.micro).foregroundStyle(.secondary)
                            if source.routeGUIDs.isEmpty && receiveCount == 0 {
                                Text("此轨道尚无显式路由；点击右侧目标轨道添加。")
                                    .font(MixxType.microRegular).foregroundStyle(.tertiary)
                            }
                        } else {
                            Text("已选 \(sources.count) 条来源").font(MixxType.font(size: 16, weight: .semibold))
                            Text(sources.map(\.name).joined(separator: "、"))
                                .font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Text(batchMode ? "点击右侧目标轨道：对全部来源建立连接；全部已连接时再点一次会断开。" : "点击目标轨道添加或移除发送。")
                            .font(MixxType.microRegular).foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(MixxTheme.glassFill))
                    masterRouteRow(sources)
                    if explicitSendCount > 0 {
                        HStack(spacing: 8) {
                            Label("显式发送 \(explicitSendCount) 条", systemImage: "arrow.triangle.branch")
                                .font(MixxType.micro).foregroundStyle(.secondary)
                            Spacer()
                            Button("清空所选发送…", systemImage: "trash") {
                                _ = model.clearSends(sources)
                            }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small).disabled(!canManageTracks)
                                .mixtooltip(
                                    title: "清空所选发送",
                                    detail: "移除所选来源的全部显式发送；MASTER / 父级基础输出和接收关系不受影响，确认后作为一次 REAPER 撤销。",
                                    disabledReason: trackManagementDisabledReason, priority: .essential
                                )
                        }
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("搜索目标轨道", text: $routeSearch).textFieldStyle(.plain).font(MixxType.caption)
                            .focused($routeSearchFocused)
                            .accessibilityLabel("搜索目标轨道")
                            .mixtooltip(title: "搜索目标轨道", detail: "按名称筛选右侧可添加的发送目标。", priority: .none)
                        if !routeSearch.isEmpty {
                            Button { routeSearch = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                            }.buttonStyle(.plain).accessibilityLabel("清除目标搜索")
                                .mixtooltip(title: "清除目标搜索", detail: "清空目标轨道搜索条件。", priority: .none)
                        }
                    }.padding(9).background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MixxTheme.glassFill)).padding(.top, 2)
                }.padding(14)

                Text("发送到轨道").font(MixxType.captionStrong).foregroundStyle(.secondary)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading).background(MixxTheme.glassFill)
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
        }.mixxGlassPane(tint: MixxTheme.sidebar.opacity(0.45))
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
                    .font(MixxType.font(size: 16))
                    .foregroundStyle(allConnected ? MixxTheme.mint : partial ? MixxTheme.accent : Color.secondary.opacity(0.55))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(destination.name).font(MixxType.captionStrong).foregroundStyle(.primary).lineLimit(1)
                        if isSource {
                            Text("也是来源").font(MixxType.microStrong)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(MixxTheme.accent.opacity(0.14)))
                                .foregroundStyle(MixxTheme.accent)
                        }
                    }
                    Text(subtitle).font(MixxType.microRegular)
                        .foregroundStyle(state.blocked ? Color.orange : partial ? MixxTheme.accent : Color.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                Text(trailing).font(MixxType.micro)
                    .foregroundStyle(allConnected ? MixxTheme.mint : partial ? MixxTheme.accent : .secondary)
            }.padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MixxTheme.glassFill))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!canManageTracks || state.blocked)
            .mixtooltip(
                title: "发送到：\(destination.name)",
                detail: subtitle + "；点击" + trailing + "。",
                disabledReason: !canManageTracks ? trackManagementDisabledReason : (state.blocked ? "此连接会形成循环路由或没有可用来源。" : nil), priority: .none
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
                    .font(MixxType.font(size: 16))
                    .foregroundStyle(allOn ? MixxTheme.mint : partial ? MixxTheme.accent : Color.secondary.opacity(0.55))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(MixxType.captionStrong)
                    Text(total > 1 ? "\(on) / \(total) 条来源已开启"
                         : (sources.first?.parentGUID == nil ? "REAPER 主输出通道" : "B_MAINSEND · 发送到父级文件夹"))
                        .font(MixxType.microRegular).foregroundStyle(.secondary)
                }
                Spacer()
                Text(allOn ? "已连接" : partial ? "补齐" : "添加").font(MixxType.micro)
                    .foregroundStyle(allOn ? MixxTheme.mint : partial ? MixxTheme.accent : .secondary)
            }.padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MixxTheme.glassFill))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!canManageTracks)
            .mixtooltip(
                title: title,
                detail: total > 1 ? "对所选来源统一开启或关闭基础输出（\(on) / \(total) 已开启）。" : (sources.first?.parentGUID == nil ? "切换当前轨道的 REAPER 主输出发送。" : "切换当前轨道的 B_MAINSEND；子轨道的 B_MAINSEND 发送到父级文件夹。"),
                disabledReason: trackManagementDisabledReason, priority: .essential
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
                    Text("插件库").font(MixxType.pageTitle)
                    Text(pluginCatalogSummary)
                        .font(MixxType.bodyMedium)
                        .foregroundStyle(model.pluginCatalogRefresh.phase == .failed ? MixxTheme.warning : Color.secondary)
                }
                Spacer(minLength: 8)
                Button { model.requestPluginCatalogRefresh() } label: {
                    if model.pluginCatalogRefresh.isRefreshing {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                    .buttonStyle(MixxSecondaryButtonStyle())
                    .disabled(!model.reaperReady || model.bridgeNeedsRestart || model.pluginCatalogRefresh.isRefreshing)
                    .accessibilityLabel("刷新插件目录")
                    .mixtooltip(
                        title: "刷新插件目录",
                        detail: "请求 REAPER 核对已安装的插件并返回当前目录；已有目录会在下次启动时直接复用。",
                        disabledReason: !model.reaperReady
                            ? "请先连接 REAPER。"
                            : (model.bridgeNeedsRestart
                               ? "请先重启桥接脚本。"
                               : (model.pluginCatalogRefresh.isRefreshing ? "插件目录正在同步。" : nil)), priority: .helpful
                    )
            }.padding(16)

            HStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("搜索名称、厂商或类型", text: $pluginSearch).textFieldStyle(.plain).font(MixxType.body)
                        .mixtooltip(title: "搜索插件", detail: "按插件名称、厂商或类型筛选插件库。", priority: .none)
                    if !pluginSearch.isEmpty {
                        Button { pluginSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain)
                            .mixtooltip(title: "清除搜索", detail: "清空插件名称、厂商和类型搜索条件。", priority: .none)
                    }
                }.padding(.horizontal, 12).frame(height: 38).mixxFieldBackground()
                Button {
                    pluginScope = pluginScope == .favorites ? .all : .favorites
                } label: {
                    Image(systemName: pluginScope == .favorites ? "star.fill" : "star")
                        .font(MixxType.bodyStrong)
                        .foregroundStyle(pluginScope == .favorites ? MixxTheme.accent : Color.secondary)
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(
                            pluginScope == .favorites ? MixxTheme.accent.opacity(0.16) : MixxTheme.glassFill
                        ))
                }.buttonStyle(.plain).accessibilityLabel("只看收藏插件")
                    .mixtooltip(title: "收藏插件", detail: pluginScope == .favorites ? "正在只看收藏插件；点击恢复全部插件。" : "点击只显示已收藏的插件。", priority: .helpful)
                Button {
                    pluginScope = pluginScope == .recent ? .all : .recent
                } label: {
                    Image(systemName: pluginScope == .recent ? "clock.fill" : "clock")
                        .font(MixxType.bodyStrong)
                        .foregroundStyle(pluginScope == .recent ? MixxTheme.accent : Color.secondary)
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(
                            pluginScope == .recent ? MixxTheme.accent.opacity(0.16) : MixxTheme.glassFill
                        ))
                }.buttonStyle(.plain).accessibilityLabel("只看最近使用的插件")
                    .mixtooltip(title: "最近使用", detail: pluginScope == .recent ? "正在只看最近使用的插件；点击恢复全部插件。" : "点击只显示最近插入过的插件。", priority: .helpful)
            }.padding(.horizontal, 14)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(["全部", "VST3", "VST", "AU", "JS", "CLAP", "DX", "乐器", "其他"], id: \.self) { format in
                        Button(format) { pluginFormatFilter = format }
                            .font(MixxType.captionStrong)
                            .padding(.horizontal, 11).padding(.vertical, 6)
                            .background(Capsule().fill(pluginFormatFilter == format ? MixxTheme.accent.opacity(0.18) : MixxTheme.glassFill))
                            .foregroundStyle(pluginFormatFilter == format ? MixxTheme.accent : Color.secondary)
                            .buttonStyle(.plain)
                            .mixtooltip(
                                title: "插件格式：\(format)",
                                detail: format == "全部" ? "显示所有格式的插件。" : "只显示 \(format) 格式的插件；上方的厂商筛选会随格式更新。", priority: .none
                            )
                    }
                }.padding(.horizontal, 14).padding(.vertical, 11)
            }

            HStack(spacing: 8) {
                Image(systemName: "building.2").font(MixxType.microRegular).foregroundStyle(.secondary)
                Text("厂商").font(MixxType.microStrong).foregroundStyle(.secondary)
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
                        disabledReason: vendors.isEmpty ? "当前格式下没有可筛选的厂商。" : nil, priority: .none
                    )
                Text("\(plugins.count) 个")
                    .font(MixxType.font(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.tertiary)
                Spacer(minLength: 2)
                if effectiveVendor != pluginAllVendors {
                    Button("清除厂商") { pluginVendorFilter = pluginAllVendors }
                        .buttonStyle(.plain).font(MixxType.micro).foregroundStyle(.secondary)
                        .mixtooltip(title: "清除厂商", detail: "取消厂商筛选，恢复当前格式下的全部厂商。", priority: .none)
                }
            }.padding(.horizontal, 14).padding(.bottom, 10)

            Rectangle().fill(MixxTheme.separator).frame(height: 1)
            if model.reaperPlugins.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: model.bridgeNeedsRestart ? "arrow.triangle.2.circlepath" : "puzzlepiece.extension")
                        .font(MixxType.font(size: 25)).foregroundStyle(MixxTheme.accent)
                    Text(model.bridgeNeedsRestart ? "更新桥接脚本以读取插件" : "等待 REAPER 插件目录")
                        .font(MixxType.subtitle)
                    Text(model.bridgeNeedsRestart ? "在 REAPER 中重新运行 ReaperPrep 脚本。" : "插件由 REAPER 扫描并提供，包含可用的 VST、AU、JS 等格式。")
                        .font(MixxType.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
                                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(isSelected ? MixxTheme.accent : MixxTheme.glassFill)
                                            .frame(width: 36, height: 36)
                                            .overlay(Image(systemName: "puzzlepiece.extension").font(MixxType.font(size: 15)).foregroundStyle(isSelected ? MixxTheme.onAccent : MixxTheme.accent))
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(plugin.fxName).font(MixxType.bodyStrong).foregroundStyle(.primary).lineLimit(1)
                                            Text([plugin.format, plugin.isInstrument ? "乐器" : nil, model.pluginVendorName(for: plugin)]
                                                .compactMap { $0 }.joined(separator: "  ·  "))
                                                .font(MixxType.micro).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                        if isSelected { Image(systemName: "checkmark.circle.fill").foregroundStyle(MixxTheme.accent) }
                                    }.padding(8)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isSelected ? MixxTheme.accent.opacity(0.12) : .clear))
                                    .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                    .accessibilityLabel(plugin.fxName)
                                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                                    .mixtooltip(title: "选择插件", detail: "选择此插件；下方可插入到已勾选的轨道，未勾选时使用当前展开轨道；MASTER 面板展开时也可单独插入到 MASTER。", priority: .none)
                                Button { model.toggleFavoritePlugin(plugin) } label: {
                                    Image(systemName: isFavorite ? "star.fill" : "star")
                                        .font(MixxType.captionStrong)
                                        .foregroundStyle(isFavorite ? Color.yellow : Color.secondary.opacity(0.65))
                                        .frame(width: 30, height: 36)
                                        .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                    .accessibilityLabel(isFavorite ? "取消收藏插件" : "收藏插件")
                                    .mixtooltip(title: isFavorite ? "取消收藏" : "收藏插件", detail: isFavorite ? "从收藏中移除此插件。" : "收藏此插件，方便在收藏范围中查看。", priority: .helpful)
                            }
                        }
                    }.padding(10)
                }.scrollIndicators(.visible)
            }

            Rectangle().fill(MixxTheme.separator).frame(height: 1)
            VStack(alignment: .leading, spacing: 10) {
                if insertionTargets.count == 1, let track = insertionTargets.first {
                    HStack(spacing: 6) {
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                        Text(track.name)
                    }.font(MixxType.captionStrong).foregroundStyle(.primary).lineLimit(1)
                } else if insertionTargets.count > 1 {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("已选 \(insertionTargets.count) 条轨道")
                    }.font(MixxType.captionStrong).foregroundStyle(.primary)
                } else {
                    Text(isMasterInspectorExpanded && model.reaperReady
                        ? "勾选轨道或展开轨道 FX 链；也可插入到 MASTER"
                        : "勾选轨道，或点击一条轨道展开 FX 链")
                        .font(MixxType.captionMedium).foregroundStyle(.secondary)
                }
                Button {
                    guard let plugin = selected else { return }
                    model.insertPlugin(plugin, on: insertionTargets)
                } label: {
                    Label(insertionTitle, systemImage: "plus.rectangle.on.rectangle")
                        .frame(maxWidth: .infinity).frame(height: 38)
                }.buttonStyle(MixxPrimaryButtonStyle())
                    .disabled(!canManageTracks || insertionTargets.isEmpty || selected == nil)
                    .mixtooltip(
                        title: insertionTitle,
                        detail: insertionDetail,
                        disabledReason: insertionDisabledReason, priority: .helpful
                    )
                if isMasterInspectorExpanded && model.reaperReady {
                    Button {
                        guard let plugin = selected else { return }
                        model.insertMasterPlugin(plugin)
                    } label: {
                        Label("插入到 MASTER", systemImage: "speaker.wave.2.fill")
                            .frame(maxWidth: .infinity).frame(height: 34)
                    }.buttonStyle(MixxSecondaryButtonStyle()).tint(MixxTheme.masterAccent)
                        .disabled(!canManageTracks || selected == nil)
                        .mixtooltip(
                            title: "插入到 MASTER",
                            detail: "把当前选中的插件插入到 MASTER FX 链末尾；不会改变已勾选轨道的插入目标，整批操作可作为一次 REAPER 撤销。",
                            disabledReason: masterInsertionDisabledReason, priority: .helpful
                        )
                }
            }.padding(14).mixxGlassPane(tint: MixxTheme.footer)
        }.mixxGlassPane(tint: MixxTheme.sidebar.opacity(0.36))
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
                    .fill(MixxTheme.masterAccent)
                    .frame(width: 4, height: 34)
                Image(systemName: "pin.fill")
                    .font(MixxType.captionStrong)
                    .foregroundStyle(MixxTheme.masterAccent)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("MASTER")
                                .font(MixxType.font(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(MixxTheme.masterAccent)
                        Text("总线")
                            .font(MixxType.font(size: 16, weight: .semibold))
                    }
                    Text("工程主输出 · 固定置顶 · \(model.masterBus.fxCount) 个 FX · \(directMasterTrackCount) 条直达 MASTER")
                        .font(MixxType.captionMedium)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    Text("固定")
                        .font(MixxType.microStrong)
                        .foregroundStyle(MixxTheme.masterAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(MixxTheme.masterAccent.opacity(0.12), in: Capsule())
                    Image(systemName: "chevron.right")
                        .font(MixxType.microBold)
                        .foregroundStyle(MixxTheme.masterAccent)
                        .rotationEffect(.degrees(isMasterInspectorExpanded ? 90 : 0))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                MixxTheme.masterAccent.opacity(0.17),
                                MixxTheme.masterSurface.opacity(0.46),
                                MixxTheme.masterSurface.opacity(0.24)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(MixxTheme.masterAccent.opacity(0.28), lineWidth: 0.7)
            }
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [.clear, MixxTheme.masterAccent.opacity(0.65), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 1)
                .padding(.horizontal, 28)
                .offset(y: -0.5)
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("MASTER 总线，工程主输出，固定置顶，\(model.masterBus.fxCount) 个 FX，\(directMasterTrackCount) 条轨道直达 MASTER，\(isMasterInspectorExpanded ? "已展开" : "已折叠")")
        .accessibilityHint("点击切换 MASTER FX 链面板。")
        .mixtooltip(
            title: "MASTER 总线 · \(model.masterBus.fxCount) 个 FX",
            detail: "工程主输出，固定显示在轨道列表顶部，不随轨道滚动，也不会被搜索或文件夹折叠隐藏。点击\(isMasterInspectorExpanded ? "收起" : "展开") MASTER FX 链面板；当前有 \(model.masterBus.fxCount) 个 FX，\(directMasterTrackCount) 条顶层轨道直达 MASTER。", priority: .helpful
        )
    }

    private var masterInspectorPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "slider.horizontal.3").foregroundStyle(MixxTheme.masterAccent)
                Text("MASTER FX 链").font(MixxType.bodyStrong)
                Text("\(model.masterBus.fxCount) 个插件").font(MixxType.captionMedium).foregroundStyle(.secondary)
                Text("· \(directMasterTrackCount) 条直达").font(MixxType.microRegular).foregroundStyle(.tertiary)
                Spacer()
                Text("可用 ↑ ↓ 调整顺序").font(MixxType.microRegular).foregroundStyle(.tertiary)
                masterFXPresetMenu
            }
            if model.masterBus.fxNames.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle").foregroundStyle(MixxTheme.masterAccent)
                    Text("MASTER 尚未插入插件；在右侧插件库选中插件后点击“插入到 MASTER”。")
                        .font(MixxType.caption).foregroundStyle(.secondary)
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
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mixxGlass(radius: 14, tint: MixxTheme.masterSurface.opacity(0.55), elevated: true)
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 6)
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
                .font(MixxType.micro)
        }.menuStyle(.borderlessButton).fixedSize().disabled(!canManageTracks)
            .mixtooltip(
                title: "MASTER FX 预设",
                detail: "保存或应用 MASTER 的 FX 链，把 MASTER FX 复制到已勾选轨道，或整批旁通、启用、移除 MASTER FX。",
                disabledReason: trackManagementDisabledReason, priority: .none
            )
    }

    private func masterFXRow(index: Int, name: String, enabled: Bool) -> some View {
        HStack(spacing: 9) {
            Text(String(format: "%02d", index + 1))
                .font(MixxType.font(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 23, alignment: .trailing)
            Image(systemName: "puzzlepiece.extension")
                .font(MixxType.caption)
                .foregroundStyle(enabled ? MixxTheme.masterAccent : .secondary)
            Text(name)
                .font(MixxType.captionMedium)
                .lineLimit(1)
                .foregroundStyle(.primary)
            Spacer(minLength: 4)
            Button {
                _ = model.setMasterFXEnabled(index: index, enabled: !enabled)
            } label: {
                Image(systemName: "power").frame(width: 25, height: 25)
                    .foregroundStyle(enabled ? MixxTheme.masterAccent : Color.secondary)
            }
                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini).disabled(!canManageTracks)
                .accessibilityLabel(enabled ? "旁通 MASTER 插件" : "启用 MASTER 插件")
                .mixtooltip(
                    title: enabled ? "旁通插件" : "启用插件",
                    detail: enabled ? "暂时旁通 MASTER 的此插件，保留它在 FX 链中的位置。" : "重新启用 MASTER 的此插件。",
                    disabledReason: trackManagementDisabledReason, priority: .none
                )
            Button {
                _ = model.moveMasterFX(from: index, to: index - 1)
            } label: {
                Image(systemName: "arrow.up").frame(width: 25, height: 25)
            }
                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini).disabled(index == 0 || !canManageTracks)
                .mixtooltip(
                    title: "上移插件",
                    detail: "将此插件在 MASTER FX 链中向前移动一位。",
                    disabledReason: !canManageTracks
                        ? trackManagementDisabledReason
                        : (index == 0 ? "已经是 MASTER FX 链中的第一个插件。" : nil), priority: .none
                )
            Button {
                _ = model.moveMasterFX(from: index, to: index + 1)
            } label: {
                Image(systemName: "arrow.down").frame(width: 25, height: 25)
            }
                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini)
                .disabled(index == model.masterBus.fxNames.count - 1 || !canManageTracks)
                .mixtooltip(
                    title: "下移插件",
                    detail: "将此插件在 MASTER FX 链中向后移动一位。",
                    disabledReason: !canManageTracks
                        ? trackManagementDisabledReason
                        : (index == model.masterBus.fxNames.count - 1 ? "已经是 MASTER FX 链中的最后一个插件。" : nil), priority: .none
                )
            Button {
                _ = model.removeMasterFX(index: index)
            } label: {
                Image(systemName: "trash").frame(width: 25, height: 25)
            }
                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini).disabled(!canManageTracks)
                .accessibilityLabel("移除 MASTER 插件")
                .mixtooltip(
                    title: "移除插件",
                    detail: "从 MASTER 的 FX 链中移除此插件；本批操作可撤销。",
                    disabledReason: trackManagementDisabledReason, priority: .none
                )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(MixxTheme.glassFill))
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
                    Image(systemName: selected ? "checkmark.square.fill" : "square").font(MixxType.font(size: 17))
                        .foregroundStyle(selected ? MixxTheme.accent : Color.secondary.opacity(0.65)).frame(width: 30, height: 40)
                }.buttonStyle(.plain)
                    .accessibilityLabel("选择轨道进行批量操作")
                    .accessibilityValue(selected ? "已选择" : "未选择")
                    .mixtooltip(title: "勾选轨道", detail: "勾选此轨道以使用批量命名、改色、文件夹和删除操作。", priority: .none)
                Text(String(format: "%02d", track.index + 1)).font(MixxType.font(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary).frame(width: 27, alignment: .trailing)
                RoundedRectangle(cornerRadius: 3).fill(rowColor).frame(width: 5, height: 44)

                if isEditing {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            if hasHierarchy { trackHierarchyControl(track) }
                            TextField("轨道名称", text: $editingTrackName)
                                .textFieldStyle(.mixx).font(MixxType.font(size: 15)).focused($trackNameFocused)
                                .onSubmit { commitTrackRename(track) }
                                .mixtooltip(title: "轨道名称", detail: "输入新的轨道名称并按回车保存。", priority: .none)
                            Button("保存") { commitTrackRename(track) }
                                .buttonStyle(MixxPrimaryButtonStyle()).controlSize(.small)
                                .mixtooltip(title: "保存轨道名", detail: "把新名称提交到 REAPER；空名称不会保存。", priority: .none)
                            Button("取消") { editingTrackID = nil }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                                .mixtooltip(title: "取消改名", detail: "放弃本次编辑并恢复原轨道名。", priority: .none)
                        }
                        trackMetadata(track)
                    }.frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
                } else {
                    HStack(alignment: .top, spacing: 6) {
                        if hasHierarchy {
                            trackHierarchyControl(track)
                                .padding(.top, 2)
                        }
                        Button { toggleFocusedTrack(track) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(track.name).font(MixxType.sectionTitle).lineLimit(1).foregroundStyle(.primary)
                                trackMetadata(track)
                            }
                            .padding(.vertical, 5)
                            .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .mixtooltip(
                            title: isFocused ? "收起 FX 链" : "展开 FX 链",
                            detail: isFocused ? "收起 FX 链并取消当前聚焦轨道。" : "展开此轨道的 FX 链，并在右侧插件库中显示可用插件。", priority: .helpful
                        )
                    }

                    Button("改名", systemImage: "pencil") {
                        editingTrackID = track.guid
                        editingTrackName = track.name
                        DispatchQueue.main.async { trackNameFocused = true }
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small).disabled(!canManageTracks)
                        .mixtooltip(
                            title: "轨道改名",
                            detail: "编辑这条轨道的名称并提交到 REAPER。",
                            disabledReason: trackManagementDisabledReason, priority: .none
                        )
                }
                singleColorButton(for: track).frame(width: 100, alignment: .leading)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background {
                ZStack {
                    if isFolderParent { MixxTheme.folderParentSurface.opacity(0.92) }
                    if isFocused {
                        LinearGradient(colors: [MixxTheme.accent.opacity(0.15), MixxTheme.accent.opacity(0.04)],
                                       startPoint: .leading, endPoint: .trailing)
                    } else if selected {
                        MixxTheme.accent.opacity(0.06)
                    }
                }
            }
            .overlay(alignment: .leading) {
                if isFolderParent {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(MixxTheme.folderParentAccent.opacity(0.9))
                        .frame(width: 3)
                        .padding(.vertical, 10)
                        .padding(.leading, 4)
                }
            }

          if isFocused {
              fxChainRow(track)
          }
          Rectangle().fill(MixxTheme.separator).frame(height: 1).padding(.leading, 48)
        }
        .opacity(model.reaperReady ? 1 : 0.72)
    }

    @ViewBuilder
    private func trackIndentGuides(_ track: SessionModel.TrackSnapshot) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<min(track.depth, 6), id: \.self) { level in
                RoundedRectangle(cornerRadius: 1).fill(MixxTheme.separator)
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
                    .font(MixxType.captionStrong)
                    .foregroundStyle(MixxTheme.folderParentAccent)
            } else if track.depth > 0 {
                Image(systemName: "arrow.turn.down.right").font(MixxType.micro).foregroundStyle(MixxTheme.accent)
            }
        }.fixedSize()
    }

    private func folderDisclosureButton(_ track: SessionModel.TrackSnapshot) -> some View {
        let collapsed = isFolderCollapsed(track)
        return Button {
            toggleFolderCollapse(track)
        } label: {
            Image(systemName: "chevron.right")
                .font(MixxType.microBold)
                .foregroundStyle(MixxTheme.folderParentAccent)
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
            disabledReason: isTrackSearchActive ? "搜索时显示全部匹配轨道；清除搜索后可折叠。" : nil, priority: .none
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
                Text(folderSummaryText(track)).foregroundStyle(MixxTheme.folderParentAccent)
            }
            if !track.routeDescription.isEmpty { Text("→ \(track.routeDescription)").lineLimit(1) }
            if track.isSelected {
                HStack(spacing: 3) {
                    Image(systemName: "cursorarrow.rays")
                    Text("REAPER 选中")
                }.foregroundStyle(MixxTheme.accent)
            }
        }.font(MixxType.captionMedium).foregroundStyle(.secondary).lineLimit(1)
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
                Image(systemName: "slider.horizontal.3").foregroundStyle(MixxTheme.accent)
                Text("FX 链").font(MixxType.subtitle)
                Text("\(track.fxNames.count) 个插件").font(MixxType.micro).foregroundStyle(.secondary)
                Spacer()
                Text("可用 ↑ ↓ 调整顺序").font(MixxType.microRegular).foregroundStyle(.tertiary)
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
                        .font(MixxType.micro)
                }.menuStyle(.borderlessButton).fixedSize().disabled(!canManageTracks)
                    .mixtooltip(
                        title: "FX 预设",
                        detail: "保存、复制、旁通、启用或移除此轨道的 FX 链；预设可追加到所选轨道。",
                        disabledReason: trackManagementDisabledReason, priority: .none
                    )
            }
            if track.fxNames.isEmpty {
                Text("此轨道尚未插入插件；从右侧插件库选择后插入。")
                    .font(MixxType.caption).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 4) {
                    ForEach(Array(track.fxNames.enumerated()), id: \.offset) { index, name in
                        let enabled = track.fxEnabled.indices.contains(index) ? track.fxEnabled[index] : true
                        HStack(spacing: 9) {
                            Text(String(format: "%02d", index + 1)).font(MixxType.font(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
                                .frame(width: 23, alignment: .trailing)
                            Image(systemName: "puzzlepiece.extension").font(MixxType.caption).foregroundStyle(enabled ? MixxTheme.accent : .secondary)
                            Text(name).font(MixxType.bodyMedium).lineLimit(1).foregroundStyle(.primary)
                            Spacer(minLength: 4)
                            Button {
                                _ = model.setFXEnabled(track, index: index, enabled: !enabled)
                            } label: {
                                Image(systemName: "power").frame(width: 25, height: 25)
                                    .foregroundStyle(enabled ? MixxTheme.accent : Color.secondary)
                            }
                                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini).disabled(!canManageTracks)
                                .accessibilityLabel(enabled ? "旁通插件" : "启用插件")
                                .mixtooltip(
                                    title: enabled ? "旁通插件" : "启用插件",
                                    detail: enabled ? "暂时旁通此插件，保留它在 FX 链中的位置。" : "重新启用此插件。",
                                    disabledReason: trackManagementDisabledReason, priority: .none
                                )
                            Button {
                                _ = model.moveFX(track, from: index, to: index - 1)
                            } label: { Image(systemName: "arrow.up").frame(width: 25, height: 25) }
                                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini).disabled(index == 0 || !canManageTracks)
                                .mixtooltip(
                                    title: "上移插件",
                                    detail: "将此插件在 FX 链中向前移动一位。",
                                    disabledReason: !canManageTracks ? trackManagementDisabledReason : (index == 0 ? "已经是 FX 链中的第一个插件。" : nil), priority: .none
                                )
                            Button {
                                _ = model.moveFX(track, from: index, to: index + 1)
                            } label: { Image(systemName: "arrow.down").frame(width: 25, height: 25) }
                                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini).disabled(index == track.fxNames.count - 1 || !canManageTracks)
                                .mixtooltip(
                                    title: "下移插件",
                                    detail: "将此插件在 FX 链中向后移动一位。",
                                    disabledReason: !canManageTracks ? trackManagementDisabledReason : (index == track.fxNames.count - 1 ? "已经是 FX 链中的最后一个插件。" : nil), priority: .none
                                )
                            Button {
                                _ = model.removeFX(track, index: index)
                            } label: { Image(systemName: "trash").frame(width: 25, height: 25) }
                                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini).disabled(!canManageTracks)
                                .accessibilityLabel("移除插件")
                                .mixtooltip(
                                    title: "移除插件",
                                    detail: "从这条轨道的 FX 链中移除此插件；本批操作可撤销。",
                                    disabledReason: trackManagementDisabledReason, priority: .none
                                )
                        }.padding(.horizontal, 8).padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(MixxTheme.glassFill))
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
                                    _ = model.moveFX(track, from: from, to: to)
                                }
                            ))
                    }
                }
            }
        }.padding(.leading, 74).padding(.trailing, 112).padding(.top, 10).padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MixxTheme.accent.opacity(0.055))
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
                Circle().fill(track.hasCustomColor ? Color(.sRGB, red: Double(track.colorRed) / 255, green: Double(track.colorGreen) / 255, blue: Double(track.colorBlue) / 255, opacity: 1) : MixxTheme.sidebar)
                    .frame(width: 17, height: 17).overlay(Circle().stroke(MixxTheme.separator, lineWidth: 1))
                Text(track.hasCustomColor ? "更改颜色" : "选择颜色").font(MixxType.captionMedium)
                Image(systemName: "chevron.down").font(MixxType.microStrong).foregroundStyle(.tertiary)
            }.frame(height: 34, alignment: .leading)
        }.buttonStyle(.plain).disabled(!canManageTracks)
            .mixtooltip(
                title: "轨道颜色",
                detail: "打开颜色面板，为这条轨道选择预设颜色或自定义颜色。",
                disabledReason: trackManagementDisabledReason, priority: .none
            )
    }

    private var batchColorMenu: some View {
        Button { beginColorSelection(for: Set(selectedTracks.map(\.guid))) } label: {
            Label("批量改色", systemImage: "paintpalette")
        }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small).disabled(!canManageTracks)
            .mixtooltip(
                title: "批量改色",
                detail: "为所选轨道统一设置预设颜色或自定义 RGB 颜色。",
                disabledReason: trackManagementDisabledReason, priority: .none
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
                    .stroke(MixxTheme.accent, lineWidth: 2)
                    .frame(width: diameter + 6, height: diameter + 6)
                Image(systemName: "checkmark")
                    .font(MixxType.font(size: max(10, diameter * 0.40), weight: .bold))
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
                    .font(MixxType.micro)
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
            detail: "色号 \(preset.numberLabel) · RGB \(preset.rgbDescription) · \(preset.hex)\(isCurrent ? " · 当前颜色" : "")", priority: .helpful
        )
    }

    private func commonColorButton(_ preset: TrackColorPreset) -> some View {
        let isCurrent = currentTrackColorNumber == preset.number
        return Button { applyColor(preset) } label: {
            VStack(spacing: 3) {
                colorSwatch(red: preset.red, green: preset.green, blue: preset.blue, diameter: 22, isCurrent: isCurrent)
                Text(preset.numberLabel)
                    .font(MixxType.micro)
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? MixxTheme.accent : Color.secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("应用常用颜色 \(preset.numberedName)")
        .mixtooltip(
            title: "应用颜色：\(preset.numberedName)",
            detail: "固定置顶的常用颜色。色号 \(preset.numberLabel) · RGB \(preset.rgbDescription) · \(preset.hex)\(isCurrent ? " · 当前颜色" : "")", priority: .helpful
        )
    }

    private func historyColorButton(_ value: TrackColorValue) -> some View {
        let isCurrent = value == currentTrackColorValue
        let preset = value.preset
        return Button { applyTrackColor(value) } label: {
            VStack(spacing: 3) {
                colorSwatch(red: value.red, green: value.green, blue: value.blue, diameter: 22, isCurrent: isCurrent)
                Text(preset?.numberLabel ?? "自定")
                    .font(MixxType.micro)
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? MixxTheme.accent : Color.secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("应用历史颜色 \(preset?.numberedName ?? value.hex)")
        .mixtooltip(
            title: "应用历史颜色：\(preset?.numberedName ?? value.hex)",
            detail: "本次运行已用 · RGB \(value.red), \(value.green), \(value.blue) · \(value.hex)\(isCurrent ? " · 当前颜色" : "")", priority: .helpful
        )
    }

    private var pinnedColorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("常用颜色", systemImage: "pin.fill")
                    .font(MixxType.microStrong)
                    .foregroundStyle(MixxTheme.accent)
                Text("固定置顶")
                    .font(MixxType.microRegular)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(currentTrackColorSummary)
                    .font(MixxType.micro)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .mixtooltip(
                        title: "当前颜色",
                        detail: "所选轨道的当前颜色：\(currentTrackColorSummary.replacingOccurrences(of: "当前：", with: ""))", priority: .none
                    )
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: TrackColorPreset.common.count), spacing: 0) {
                ForEach(TrackColorPreset.common) { preset in
                    commonColorButton(preset)
                }
            }
            Divider().overlay(MixxTheme.separator)
            HStack(spacing: 8) {
                Label("本次已用", systemImage: "clock.arrow.circlepath")
                    .font(MixxType.microStrong)
                    .foregroundStyle(.secondary)
                Text("仅本次运行")
                    .font(MixxType.microRegular)
                    .foregroundStyle(.tertiary)
                Spacer()
                if !model.recentTrackColors.isEmpty {
                    Button("清除记录") { model.clearRecentTrackColors() }
                        .buttonStyle(.plain)
                        .font(MixxType.micro)
                        .foregroundStyle(MixxTheme.accent)
                        .accessibilityLabel("清除本次已用颜色")
                        .mixtooltip(title: "清除本次已用颜色", detail: "只清空本次运行的颜色历史，不影响预设色序，也不修改 REAPER。", priority: .none)
                }
            }
            if model.recentTrackColors.isEmpty {
                Text("本次运行还没有应用颜色；应用后会显示在这里。")
                    .font(MixxType.microRegular)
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
                .fill(MixxTheme.sidebar)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(MixxTheme.separator.opacity(0.65), lineWidth: 1)
        )
    }

    private var trackPaletteSheet: some View {
        MixxSheetShell(
            title: "轨道颜色",
            subtitle: "\(TrackColorPreset.all.count) 种带编号颜色及自定义 RGB · 应用于 \(trackColorTargetIDs.count) 条轨道",
            icon: "paintpalette",
            width: 640,
            height: 650,
            scrolls: false,
            onClose: { showTrackPalette = false },
            closeLabel: "关闭颜色面板"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                pinnedColorSection
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 9) {
                        ForEach(TrackColorPreset.all) { preset in
                            galleryColorButton(preset)
                        }
                    }.padding(.vertical, 2)
                }.frame(maxHeight: 300).scrollIndicators(.visible)
                Spacer(minLength: 0)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                sheetErrorMessage(trackPaletteError)
                HStack(spacing: 12) {
                    ColorPicker("自定义颜色", selection: $customTrackColor, supportsOpacity: false)
                        .font(MixxType.bodyMedium)
                        .mixtooltip(title: "自定义轨道颜色", detail: "选择任意 RGB 颜色，再点击“应用自定义颜色”提交。", priority: .none)
                    Spacer()
                    Button("恢复默认颜色") { clearSelectedTrackColors() }.buttonStyle(MixxSecondaryButtonStyle())
                        .mixtooltip(title: "恢复默认颜色", detail: "清除所选轨道的自定义颜色，恢复 REAPER 默认轨道颜色。", priority: .none)
                    Button("应用自定义颜色") { applyCustomTrackColor() }
                        .buttonStyle(MixxPrimaryButtonStyle())
                        .mixtooltip(title: "应用自定义颜色", detail: "把当前选中的自定义颜色应用到所选轨道。", priority: .none)
                }
            }
        }
            .onChange(of: customTrackColor) { _, _ in trackPaletteError = nil }
            .onChange(of: trackColorTargetIDs) { _, _ in trackPaletteError = nil }
    }

    private func prepareBatchRename() {
        batchRenameMode = .prefix; batchRenameText = ""; batchFindText = ""; batchReplaceText = ""; sequenceStartText = "1"
        batchNumberStyle = .arabicPadded; batchUniformName = ""
        batchRenameError = nil
        showBatchRename = true
    }

    private var batchRenamePresetSaveMessage: String {
        let name = batchRenamePresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = model.batchRenamePreset(named: name) {
            return "将覆盖同名预设“\(existing.name)”的规则；不会修改当前轨道或命名设置。"
        }
        return "保存当前命名规则，之后可在任意轨道选择中重新应用。"
    }

    private func beginSavingBatchRenamePreset() {
        if let error = batchRenameRule.structuralValidationError() {
            batchRenameError = error
            return
        }
        batchRenamePresetName = ""
        showBatchRenamePresetAlert = true
    }

    private func saveBatchRenamePresetFromAlert() {
        let saved = model.saveBatchRenamePreset(name: batchRenamePresetName, rule: batchRenameRule)
        batchRenamePresetName = ""
        showBatchRenamePresetAlert = false
        if !saved { batchRenameError = model.status }
    }

    private func applyBatchRenamePreset(_ preset: SessionModel.BatchRenamePreset) {
        let rule = preset.rule
        batchRenameMode = rule.mode
        batchRenameText = rule.text
        batchFindText = rule.findText
        batchReplaceText = rule.replaceText
        sequenceStartText = String(rule.start)
        batchNumberStyle = rule.numberStyle
        batchUniformName = rule.uniformName
        batchRenameError = nil
        model.status = "已应用命名预设：\(preset.name)"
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
            .font(MixxType.microStrong)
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
                .mixtooltip(title: "起始序号", detail: "第一条所选轨道的编号；后续轨道依次加一。", priority: .none)
            Text("编号样式").font(MixxType.microRegular).foregroundStyle(.secondary)
            MixxSegmentedControl(
                selection: $batchNumberStyle,
                options: BatchRenameNumberStyle.allCases.map { MixxSegmentedOption($0, $0.rawValue) },
                height: 26,
                compact: true
            )
                .frame(width: 156)
                .accessibilityLabel("编号样式")
                .mixtooltip(
                    title: "编号样式",
                    detail: "支持阿拉伯数字（01 或 1）与罗马数字（I 或 i）；编号超过 3999 时回退为阿拉伯数字。", priority: .none
                )
        }
    }

    private var batchRenamePresetMenu: some View {
        Menu {
            if model.batchRenamePresets.isEmpty {
                Text("暂无命名预设")
            } else {
                ForEach(model.batchRenamePresets) { preset in
                    Button(preset.name) { applyBatchRenamePreset(preset) }
                }
            }
            Divider()
            Button("保存当前规则为预设…") { beginSavingBatchRenamePreset() }
                .disabled(batchRenameRule.structuralValidationError() != nil)
            if !model.batchRenamePresets.isEmpty {
                Divider()
                Menu("删除预设") {
                    ForEach(model.batchRenamePresets) { preset in
                        Button("删除“\(preset.name)”…", role: .destructive) {
                            batchRenamePresetPendingDeletion = preset
                        }
                    }
                }
            }
        } label: {
            Label("命名预设", systemImage: "bookmark")
        }
        .buttonStyle(MixxSecondaryButtonStyle())
        .controlSize(.regular)
        .mixtooltip(title: "命名预设", detail: "应用已保存的命名规则，或把当前规则保存为预设。", priority: .none)
    }

    private var batchRenameSheet: some View {
        MixxSheetShell(
            title: "批量命名",
            subtitle: "按 REAPER 工程中的轨道顺序应用到 \(selectedTracks.count) 条轨道",
            icon: "textformat",
            width: 560,
            accessory: AnyView(batchRenamePresetMenu),
            onClose: { showBatchRename = false },
            closeLabel: "关闭批量命名"
        ) {
            VStack(alignment: .leading, spacing: 16) {
                MixxSegmentedControl(
                    selection: $batchRenameMode,
                    options: BatchRenameMode.allCases.map { MixxSegmentedOption($0, $0.rawValue) }
                )
                    .mixtooltip(
                        title: "命名方式",
                        detail: "选择在名称前/后追加、查找替换、按序号生成、按顺序添加编号前缀，或统一名称。", priority: .none
                    )

                Group {
                    switch batchRenameMode {
                    case .prefix:
                        TextField("添加到名称开头", text: $batchRenameText)
                            .mixtooltip(title: "前缀", detail: "将这段文字添加到每条轨道名称开头。", priority: .none)
                    case .suffix:
                        TextField("添加到名称末尾", text: $batchRenameText)
                            .mixtooltip(title: "后缀", detail: "将这段文字添加到每条轨道名称末尾。", priority: .none)
                    case .replace:
                        TextField("查找文字", text: $batchFindText)
                            .mixtooltip(title: "查找文字", detail: "在轨道名称中查找这段文字，默认忽略大小写。", priority: .none)
                        TextField("替换为", text: $batchReplaceText)
                            .mixtooltip(title: "替换为", detail: "将找到的文字替换为这段内容；留空为删除。", priority: .none)
                    case .sequence:
                        TextField("轨道名称前缀（可留空）", text: $batchRenameText)
                            .mixtooltip(title: "序号前缀", detail: "添加在编号之前的名称前缀；可按需留空。", priority: .none)
                        batchRenameNumberFields
                    case .orderedPrefix:
                        TextField("编号前缀（可留空，例如 GTR）", text: $batchRenameText)
                            .mixtooltip(
                                title: "顺序前缀",
                                detail: "按轨道顺序生成编号并加到原名称开头，保留原名称；这段文字放在编号之前，可留空。", priority: .none
                            )
                        batchRenameNumberFields
                    case .uniform:
                        TextField("统一名称", text: $batchUniformName)
                            .mixtooltip(
                                title: "统一名称",
                                detail: "所有所选轨道都会使用这个名称；允许重名，REAPER 轨道通过 GUID 区分。", priority: .none
                            )
                        Text("名称支持中文、英文、阿拉伯数字、罗马数字等 REAPER 支持的字符；统一名称可重复。")
                            .font(MixxType.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }.textFieldStyle(.mixx).font(MixxType.body)

                VStack(alignment: .leading, spacing: 6) {
                    Text(selectedTracks.count > 4 ? "名称预览（前 4 条）" : "名称预览")
                        .font(MixxType.captionStrong).foregroundStyle(.secondary)
                    if selectedTracks.isEmpty {
                        Text("请先勾选轨道。").font(MixxType.caption).foregroundStyle(.secondary)
                    } else {
                        HStack(spacing: 10) {
                            Text("原名称").frame(maxWidth: .infinity, alignment: .leading)
                            Color.clear.frame(width: 16, height: 1)
                            Text("新名称").frame(maxWidth: .infinity, alignment: .leading)
                        }.font(MixxType.captionStrong).foregroundStyle(.secondary)
                        Divider()
                        ForEach(Array(selectedTracks.prefix(4).enumerated()), id: \.element.guid) { index, track in
                            HStack(spacing: 10) {
                                Text(track.name)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "arrow.right")
                                    .font(MixxType.caption)
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 16)
                                Text(renamedName(track.name, ordinal: index))
                                    .font(MixxType.bodyMedium)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }.font(MixxType.body)
                            if index < min(selectedTracks.count, 4) - 1 {
                                Divider().padding(.vertical, 2)
                            }
                        }
                    }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: MixxRadius.field, style: .continuous).fill(MixxTheme.glassFill))
            }
        } footer: {
            VStack(alignment: .leading, spacing: 10) {
                sheetErrorMessage(batchRenameError)
                HStack {
                    Spacer()
                    Button("取消") { showBatchRename = false }.keyboardShortcut(.cancelAction)
                        .mixtooltip(title: "取消", detail: "不修改任何轨道名称，关闭批量命名。", priority: .none)
                    Button("应用到 \(selectedTracks.count) 条轨道") {
                        guard batchRenameValidationError == nil else { return }
                        if model.applyTrackOperations(batchRenameRule.commands(for: selectedTracks)) {
                            batchRenameError = nil
                            showBatchRename = false
                        } else {
                            batchRenameError = model.status
                        }
                    }.buttonStyle(MixxPrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canManageTracks || batchRenameValidationError != nil)
                        .mixtooltip(
                            title: "应用批量命名",
                            detail: "将当前命名规则应用到 \(selectedTracks.count) 条所选轨道；作为一次 REAPER 撤销。",
                            disabledReason: !canManageTracks
                                ? trackManagementDisabledReason
                                : batchRenameValidationError.map { "\($0)。" }, priority: .none
                        )
                }
            }
        }
        .onChange(of: batchRenameRule) { _, _ in batchRenameError = nil }
        .alert("保存命名预设", isPresented: $showBatchRenamePresetAlert) {
            TextField("预设名称", text: $batchRenamePresetName)
                .textFieldStyle(.mixx)
            Button("取消", role: .cancel) { batchRenamePresetName = "" }
            Button("保存") { saveBatchRenamePresetFromAlert() }
                .disabled(batchRenamePresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } message: {
            Text(batchRenamePresetSaveMessage)
        }
        .confirmationDialog(
            "删除命名预设？",
            isPresented: Binding(
                get: { batchRenamePresetPendingDeletion != nil },
                set: { if !$0 { batchRenamePresetPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: batchRenamePresetPendingDeletion
        ) { preset in
            Button("删除“\(preset.name)”", role: .destructive) {
                model.deleteBatchRenamePreset(preset)
                batchRenamePresetPendingDeletion = nil
            }
            Button("取消", role: .cancel) { batchRenamePresetPendingDeletion = nil }
        } message: { preset in
            Text("预设“\(preset.name)”将只从应用预设列表移除，不会修改当前命名设置或轨道，且无法撤销。")
        }
    }

    private var tagRulesSheet: some View {
        MixxSheetShell(
            title: "文件名自动分组规则",
            subtitle: "导入时按规则顺序匹配关键词；第一个匹配项优先。未匹配文件仍使用自动识别结果。",
            icon: "tag",
            width: 650,
            height: 470,
            scrolls: false,
            onClose: { showTagRules = false },
            closeLabel: "关闭规则编辑"
        ) {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 8) {
                    TextField("文件名关键词，例如 KIK", text: $newTagKeyword)
                        .textFieldStyle(.mixx).font(MixxType.body)
                        .mixtooltip(title: "文件名关键词", detail: "导入文件名包含这段文字时，按所选分组自动分类。", priority: .none)
                    Picker("分组", selection: $newTagGroup) {
                        ForEach(model.groups) { Text($0.name).tag($0.id) }
                    }.frame(width: 150)
                        .mixtooltip(title: "目标分组", detail: "关键词匹配时把素材放入这个 Mix 分组。", priority: .none)
                    Button("添加") {
                        model.addAudioTagRule(keyword: newTagKeyword, group: newTagGroup)
                        newTagKeyword = ""
                    }.buttonStyle(MixxPrimaryButtonStyle()).disabled(newTagKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.groups.isEmpty)
                        .mixtooltip(
                            title: "添加规则",
                            detail: "保存一条按关键词自动分组的规则，只影响之后导入的素材。",
                            disabledReason: model.groups.isEmpty ? "还没有可用的 Mix 分组。" : (newTagKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "请输入文件名关键词。" : nil), priority: .none
                        )
                }
                if model.audioTagRules.isEmpty {
                    ContentUnavailableView("还没有自定义规则", systemImage: "tag", description: Text("例如关键词“ROOM”自动分到 DR ROOM MIX。规则只影响之后导入的素材。"))
                } else {
                    List {
                        ForEach(model.audioTagRules) { rule in
                            HStack(spacing: 9) {
                                Image(systemName: "text.magnifyingglass").foregroundStyle(MixxTheme.accent)
                                Text("文件名包含“\(rule.keyword)”")
                                Image(systemName: "arrow.right").foregroundStyle(.tertiary)
                                Text(model.tagRuleGroupName(rule.group)).fontWeight(.semibold)
                                Spacer()
                                Button(role: .destructive) { model.deleteAudioTagRule(rule) } label: {
                                    Image(systemName: "trash").frame(width: 28, height: 28)
                                }.buttonStyle(.plain).accessibilityLabel("删除标签规则")
                                    .mixtooltip(title: "删除规则", detail: "删除这条关键词自动分组规则；已分类素材不会改变。", priority: .none)
                            }.font(MixxType.body)
                        }
                    }.listStyle(.inset).frame(maxHeight: .infinity)
                }
            }
        } footer: {
            HStack {
                Text("规则只影响之后导入的素材；已分类素材不会被追溯修改。")
                    .font(MixxType.caption).foregroundStyle(.secondary)
                Spacer()
                Button("完成") { showTagRules = false }.keyboardShortcut(.defaultAction)
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .mixtooltip(title: "完成", detail: "关闭规则编辑；应用内规则会保留。", priority: .none)
            }
        }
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
        case .manual: return MixxTheme.accent
        case .batch: return MixxTheme.mint
        case .automatic: return .secondary
        }
    }

    private func tagHistoryRow(_ record: TagAssignmentRecord) -> some View {
        let locatable = historyAsset(for: record) != nil
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(record.filename).font(MixxType.captionStrong).lineLimit(1)
                    Text(record.source.label)
                        .font(MixxType.microBold)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(tagHistorySourceColor(record.source).opacity(0.13)))
                        .foregroundStyle(tagHistorySourceColor(record.source))
                }
                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                    .font(MixxType.microRegular).foregroundStyle(.tertiary)
            }.frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    TagColorDot(name: record.fromName)
                    Text(record.fromName).font(MixxType.micro).lineLimit(1)
                    Image(systemName: "arrow.right").font(MixxType.microRegular).foregroundStyle(.tertiary)
                    TagColorDot(name: record.toName)
                    Text(record.toName).font(MixxType.microStrong).lineLimit(1)
                }
                if !record.note.isEmpty {
                    Text(record.note).font(MixxType.microRegular).foregroundStyle(.tertiary).lineLimit(1)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)

            Button("定位") { locateHistoryRecord(record) }
                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini)
                .disabled(!locatable)
                .accessibilityLabel("定位素材")
                .mixtooltip(
                    title: "定位素材",
                    detail: locatable ? "在素材列表中定位并搜索这条素材。" : "该素材已不在当前列表中。",
                    disabledReason: locatable ? nil : "该素材已不在当前列表中。", priority: .none
                )
        }.padding(10)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MixxTheme.glassFill))
    }

    private var tagAssignmentHistorySheet: some View {
        MixxSheetShell(
            title: "标签分配记录",
            subtitle: "追踪素材被分到哪个 Mix；记录导入后的单条、批量与自动变更，最多保留 300 条。",
            icon: "clock.arrow.circlepath",
            width: 860,
            height: 640,
            scrolls: false,
            onClose: { showTagHistory = false },
            closeLabel: "关闭标签分配记录"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass").font(MixxType.captionMedium).foregroundStyle(.secondary)
                        TextField("搜索文件名或 Mix 分组", text: $tagHistorySearch).textFieldStyle(.plain).font(MixxType.body)
                            .mixtooltip(title: "搜索记录", detail: "按文件名、来源或目标 Mix 分组筛选分配记录。", priority: .none)
                        if !tagHistorySearch.isEmpty {
                            Button { tagHistorySearch = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                            }.buttonStyle(.plain).accessibilityLabel("清除记录搜索")
                                .mixtooltip(title: "清除记录搜索", detail: "清空分配记录搜索条件。", priority: .none)
                        }
                    }.padding(.horizontal, 10).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: MixxRadius.field, style: .continuous).fill(MixxTheme.glassFill))
                    MixxSegmentedControl(
                        selection: $tagHistoryFilter,
                        options: TagHistoryFilter.allCases.map { MixxSegmentedOption($0, $0.rawValue) },
                        height: 28,
                        compact: true
                    )
                        .frame(width: 300)
                        .mixtooltip(title: "来源筛选", detail: "按手动、批量或自动来源筛选标签分配记录。", priority: .none)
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
            }
        } footer: {
            HStack(spacing: 10) {
                Text("\(filteredTagAssignmentHistory.count) / \(model.tagAssignmentHistory.count) 条")
                    .font(MixxType.font(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
                Text("清除记录不会改变当前标签或 REAPER 工程。")
                    .font(MixxType.caption).foregroundStyle(.tertiary)
                Spacer()
                Button("清除记录…", role: .destructive) { confirmClearTagHistory = true }
                    .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                    .disabled(model.tagAssignmentHistory.isEmpty)
                    .mixtooltip(
                        title: "清除记录",
                        detail: "清除全部标签分配历史；不会改变当前素材标签或 REAPER 工程，且不可恢复。",
                        disabledReason: model.tagAssignmentHistory.isEmpty ? "当前没有分配记录。" : nil, priority: .essential
                    )
                Button("完成") { showTagHistory = false }
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .mixtooltip(title: "完成", detail: "关闭标签分配记录窗口。", priority: .none)
            }
        }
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
                    .font(MixxType.font(size: 15, weight: .medium))
                    .foregroundStyle(selected ? MixxTheme.accent : Color.secondary.opacity(0.65))
                    .frame(width: 24, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .mixtooltip(title: "勾选分组", detail: "勾选此分组以进行批量删除。", priority: .none)

            VStack(alignment: .leading, spacing: 3) {
                if editingGroupID == group.id {
                    HStack(spacing: 6) {
                        TextField("分组名称", text: $editingGroupName)
                            .textFieldStyle(.mixx).font(MixxType.caption)
                            .onSubmit { commitGroupRename(group) }
                            .mixtooltip(title: "分组名称", detail: "输入新的分组名称并按回车保存。", priority: .none)
                        Button("保存") { commitGroupRename(group) }
                            .buttonStyle(MixxPrimaryButtonStyle()).controlSize(.mini)
                            .mixtooltip(title: "保存分组名", detail: "保存新名称；空名称或重复名称不会保存。", priority: .none)
                        Button("取消") { editingGroupID = nil }
                            .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini)
                            .mixtooltip(title: "取消改名", detail: "放弃本次分组名称编辑。", priority: .none)
                    }
                } else {
                    HStack(spacing: 5) {
                        Text(group.name).font(MixxType.captionStrong)
                            .foregroundStyle(detected ? MixxTheme.mint : .primary).lineLimit(1)
                        if detected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(MixxType.microBold).foregroundStyle(MixxTheme.mint)
                        }
                    }
                    Text(groupSourceLabel(group)).font(MixxType.micro)
                        .foregroundStyle(detected ? MixxTheme.mint : .secondary)
                }
            }
            Spacer(minLength: 6)
            if editingGroupID != group.id {
                Button {
                    editingGroupID = group.id
                    editingGroupName = group.name
                    groupManagerMessage = ""
                } label: {
                    Image(systemName: "pencil").font(MixxType.microStrong)
                }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini)
                    .mixtooltip(title: "重命名分组", detail: "编辑“\(group.name)”的名称。", priority: .none)
                Button(role: .destructive) {
                    groupSelection = [group.id]
                    confirmDeleteGroups = true
                } label: {
                    Image(systemName: "trash").font(MixxType.microStrong)
                        .accessibilityLabel("删除分组")
                }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.mini)
                    .mixtooltip(title: "删除分组", detail: "从应用列表删除“\(group.name)”；不会删除 REAPER 轨道。", priority: .helpful)
            }
        }.padding(.horizontal, 9).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(MixxTheme.glassFill))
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
        MixxSheetShell(
            title: "管理 Mix 分组",
            subtitle: "绿色 = REAPER 中已找到；普通 = 软件默认或自定义。名称需以 MIX 结尾（DRUM FX 除外）。",
            icon: "folder",
            width: 640,
            height: 660,
            scrolls: false,
            onClose: { showGroupManager = false },
            closeLabel: "关闭分组管理"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    TextField("分组名称，可用逗号或换行一次添加多个", text: $newGroupDraft)
                        .textFieldStyle(.mixx).font(MixxType.body)
                        .onSubmit { addGroupsFromDraft() }
                        .mixtooltip(title: "新分组名称", detail: "可一次输入多个名称，用逗号、分号或换行分隔；名称需以 MIX 结尾（DRUM FX 除外）。", priority: .none)
                    Button("添加") { addGroupsFromDraft() }
                        .buttonStyle(MixxPrimaryButtonStyle())
                        .disabled(newGroupDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .mixtooltip(
                            title: "添加分组",
                            detail: "把输入的名称添加为应用内 Mix 分组；不会直接修改 REAPER 轨道。",
                            disabledReason: newGroupDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "请输入至少一个分组名称。" : nil, priority: .none
                        )
                }
                Text("批量示例：STRINGS MIX, PERC MIX, DRUM MIX")
                    .font(MixxType.caption).foregroundStyle(.tertiary)
                if !groupManagerMessage.isEmpty {
                    Text(groupManagerMessage).font(MixxType.captionMedium).foregroundStyle(MixxTheme.accent)
                }

                HStack(spacing: 10) {
                    Button(allGroupsSelected ? "取消全选" : "全选") {
                        if allGroupsSelected { groupSelection.removeAll() }
                        else { groupSelection = Set(model.groups.map(\.id)) }
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                        .mixtooltip(title: allGroupsSelected ? "取消全选分组" : "全选分组", detail: "勾选或取消勾选全部 Mix 分组，用于批量删除。", priority: .none)
                    Text("\(groupSelection.count) / \(model.groups.count) 已选")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(role: .destructive) { confirmDeleteGroups = true } label: {
                        Label("删除选中", systemImage: "trash")
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small).disabled(groupSelection.isEmpty)
                        .mixtooltip(
                            title: "删除所选分组",
                            detail: "从应用分组列表删除所选分组；不会删除 REAPER 轨道。",
                            disabledReason: groupSelection.isEmpty ? "请先勾选要删除的分组。" : nil, priority: .helpful
                        )
                }

                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(model.groups) { group in groupManagerRow(group) }
                    }
                }.scrollIndicators(.visible)
            }
        } footer: {
            HStack {
                Button("重新自动识别") {
                    let changed = model.refreshAutoTagsFromUser()
                    groupManagerMessage = changed > 0 ? "已更新 \(changed) 条自动标签" : "自动标签没有变化"
                }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                    .mixtooltip(title: "重新自动识别", detail: "按当前分组重新计算所有自动标签；手动改过的标签不会改变。", priority: .helpful)
                Spacer()
                Button("完成") { showGroupManager = false }
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .mixtooltip(title: "完成", detail: "关闭分组管理窗口，保留已保存的分组。", priority: .none)
            }
        }
            .confirmationDialog("删除选中的 Mix 分组？", isPresented: $confirmDeleteGroups, titleVisibility: .visible) {
                Button("删除 \(groupSelection.count) 个分组", role: .destructive) { deleteSelectedGroups() }
                Button("取消", role: .cancel) { }
            } message: {
                Text("REAPER 工程中的轨道不会被删除；这些分组下的素材会变为未分配素材，自动标签素材会按当前分组重新匹配。")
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
        MixxSheetShell(
            title: "轨道操作记录",
            subtitle: "详细撤销历史由 REAPER 管理；这里记录 Mixx Tools 最近提交的操作。",
            icon: "clock.arrow.circlepath",
            width: 620,
            height: 560,
            scrolls: false,
            onClose: { showOperationHistory = false },
            closeLabel: "关闭操作记录"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text("REAPER 编辑历史：\(model.reaperUndoEntries) 项 · 可撤销 \(model.reaperCanUndo ? "是" : "否") · 可重做 \(model.reaperCanRedo ? "是" : "否")")
                    .font(MixxType.caption).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 5) {
                    Text("REAPER 下一步").font(MixxType.captionStrong).foregroundStyle(.secondary)
                    Text("撤销：\(model.reaperCanUndo ? reaperUndoName : "无")")
                        .font(MixxType.bodyMedium).lineLimit(2)
                    Text("重做：\(model.reaperCanRedo ? reaperRedoName : "无")")
                        .font(MixxType.bodyMedium).lineLimit(2)
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .mixxGlass(radius: 12)
                HStack(spacing: 9) {
                    Image(systemName: "info.circle.fill").foregroundStyle(MixxTheme.accent)
                    Text("撤销和重做作用于 REAPER 的完整编辑历史，不只本应用提交的批次。执行前会再次确认。")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                }.padding(12).background(RoundedRectangle(cornerRadius: MixxRadius.field).fill(MixxTheme.accent.opacity(0.08)))
                if !model.recentActivity.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("最近批次").font(MixxType.captionStrong).foregroundStyle(.secondary)
                        ForEach(Array(model.recentActivity.enumerated()), id: \.offset) { _, entry in
                            Text(entry).font(MixxType.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: MixxRadius.field, style: .continuous).fill(MixxTheme.glassFill))
                }
                if model.operationSnapshots.isEmpty {
                    ContentUnavailableView("暂无操作记录", systemImage: "clock.arrow.circlepath", description: Text("改名、改色、路由、插件插入和顺序调整会记录在这里。"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(model.operationSnapshots) { entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.title).font(MixxType.bodyStrong)
                                HStack {
                                    Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                                    if !entry.tracks.isEmpty { Text("· \(entry.tracks.joined(separator: ", "))") }
                                }.font(MixxType.caption).foregroundStyle(.secondary).lineLimit(1)
                            }.padding(.vertical, 3)
                        }
                    }.listStyle(.inset).frame(maxHeight: .infinity)
                }
            }
        } footer: {
            HStack(spacing: 9) {
                Button("刷新状态", systemImage: "arrow.clockwise") {
                    model.refreshReaperHistory()
                }.buttonStyle(MixxSecondaryButtonStyle())
                    .mixtooltip(title: "刷新 REAPER 状态", detail: "重新读取 REAPER 连接、编辑历史和下一步撤销/重做操作名称。", priority: .helpful)
                Spacer()
                Button("重做 REAPER 操作…", systemImage: "arrow.uturn.forward") {
                    confirmRedoLatest = true
                    showOperationHistory = false
                }.buttonStyle(MixxSecondaryButtonStyle()).disabled(!canManageTracks || !model.reaperCanRedo)
                    .mixtooltip(
                        title: "重做 REAPER 操作",
                        detail: "重做下一步：\(reaperRedoName)。",
                        disabledReason: !canManageTracks ? trackManagementDisabledReason : (!model.reaperCanRedo ? "REAPER 当前没有可重做的操作。" : nil), priority: .essential
                    )
                Button("撤销 REAPER 最近操作…", systemImage: "arrow.uturn.backward") {
                    confirmUndoLatest = true
                    showOperationHistory = false
                }.buttonStyle(MixxSecondaryButtonStyle()).disabled(!canManageTracks || !model.reaperCanUndo)
                    .mixtooltip(
                        title: "撤销 REAPER 操作",
                        detail: "撤销最近一步：\(reaperUndoName)。",
                        disabledReason: !canManageTracks ? trackManagementDisabledReason : (!model.reaperCanUndo ? "REAPER 当前没有可撤销的操作。" : nil), priority: .essential
                    )
                Button("完成") { showOperationHistory = false }
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .mixtooltip(title: "完成", detail: "关闭操作记录窗口。", priority: .none)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 8) {
                    Text("分组").font(MixxType.sectionTitle)
                    Spacer()
                    Button { showGroupManager = true } label: {
                        Label("管理", systemImage: "square.and.pencil")
                            .font(MixxType.microStrong)
                    }
                    .buttonStyle(MixxSecondaryButtonStyle()).tint(MixxTheme.accent).controlSize(.small)
                    .mixtooltip(title: "管理分组", detail: "添加、删除或重命名 Mix 分组；不会直接修改 REAPER 中的轨道。", priority: .none)
                }
                HStack(spacing: 5) {
                    Text("\(model.groups.count) MIX").font(MixxType.microStrong).tracking(0.8).foregroundStyle(.tertiary)
                    Spacer()
                    Circle().fill(MixxTheme.mint).frame(width: 5, height: 5)
                    Text("绿色 = REAPER 已识别").font(MixxType.micro).foregroundStyle(.secondary)
                }
            }.padding(.horizontal, MaterialTableLayout.contentInset).padding(.top, 22)

            ScrollView {
                VStack(spacing: 3) {
                    filterRow("全部素材", icon: "square.stack.3d.up", count: model.assets.count, tag: nil, color: MixxTheme.accent)
                    filterRow("未分配素材", icon: "circle.dashed", count: unassignedCount, tag: AudioAsset.unassignedTag, color: MixxTheme.unassigned)
                    Rectangle().fill(MixxTheme.separator).frame(height: 1).padding(.vertical, 8).padding(.horizontal, 12)
                    ForEach(model.groups) { group in
                        filterRow(group.name, icon: "waveform", count: groupCounts[group.id, default: 0],
                                  tag: group.id, color: groupTint(group.name),
                                  detected: model.isGroupInReaper(group))
                            .contextMenu {
                                Button("重命名“\(group.name)”…") { beginRenameGroup(group) }
                            }
                    }
                    if model.groups.isEmpty {
                        Text("新建工程或读取 RPP 分组后显示 Mix 分组").font(MixxType.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(12)
                    }
                }.padding(.horizontal, 12).padding(.bottom, 12)
            }.scrollIndicators(.hidden)

            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Label("本次整理", systemImage: "waveform.path.ecg").font(MixxType.microStrong)
                    Spacer()
                    Text(model.isImporting ? "读取中" : "就绪").font(MixxType.micro).foregroundStyle(model.isImporting ? MixxTheme.accent : .secondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(model.assets.count)").font(MixxType.font(size: 26, weight: .semibold)).monospacedDigit()
                    Text("个音频").font(MixxType.microRegular).foregroundStyle(.secondary)
                    Spacer()
                    if unassignedCount > 0 {
                        Label("\(unassignedCount) 待分配", systemImage: "tag.slash").font(MixxType.micro).foregroundStyle(MixxTheme.unassigned)
                    }
                }
                Button { showMaterialCheck = true } label: {
                    Label(materialCheckFindings.isEmpty ? "素材检查" : "检查素材 \(materialCheckFindings.count)", systemImage: materialCheckFindings.isEmpty ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(MixxType.micro)
                }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small).frame(maxWidth: .infinity, alignment: .leading)
                    .mixtooltip(
                        title: materialCheckFindings.isEmpty ? "素材检查" : "检查素材",
                        detail: materialCheckFindings.isEmpty
                            ? "检查当前素材的音频诊断项，并扫描内容相同的重复文件。"
                            : "当前有 \(materialCheckFindings.count) 个检查项，涉及 \(materialCheckAffectedCount) 条素材；可定位或扫描重复文件。", priority: .none
                    )
            }.padding(.horizontal, MaterialTableLayout.sidebarCardInnerInset)
                .padding(.vertical, 12).mixxGlass(radius: 14, elevated: true)
                .padding(.horizontal, 12).padding(.bottom, 12)
        }.mixxGlassPane(tint: MixxTheme.sidebar.opacity(0.55))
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
                Image(systemName: icon).font(MixxType.bodyMedium)
                    .foregroundStyle(detected ? MixxTheme.mint : (isActive ? color : .secondary)).frame(width: 18)
                Text(title).font(MixxType.font(size: 13, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(detected ? MixxTheme.mint : (isActive ? color : .primary)).lineLimit(1)
                Spacer(minLength: 4)
                Text("\(count)").font(MixxType.font(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(isActive ? color : Color.secondary)
            }.padding(.horizontal, 12).frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isActive ? color.opacity(0.14) : .clear))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isActive ? color.opacity(0.28) : .clear, lineWidth: 0.7))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain)
            .accessibilityLabel("\(title)，\(count) 条")
            .accessibilityAddTraits(isActive ? .isSelected : [])
            .mixtooltip(
                title: "筛选：\(title)",
                detail: title == "全部素材"
                    ? "显示当前应用中的全部素材。"
                    : (detected ? "REAPER 已自动识别这个 Mix 分组；点击筛选该分组素材。" : "点击筛选该分组素材；可通过“管理”新增、删除或重命名分组。"), priority: .none
            )
    }

    private func content(columns: MaterialColumnWidths) -> some View {
        let marqueeResetToken = "\(activeGroup ?? "all")|\(search)"
        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(activeGroupTitle)
                            .font(MixxType.pageTitle)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Text("检查波形与标签，然后将每条音频整理到 REAPER 的 Mix 轨道")
                            .font(MixxType.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.tail)
                    }.layoutPriority(1)
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(MixxType.caption).foregroundStyle(.secondary)
                        TextField("搜索文件名或标签", text: $search).textFieldStyle(.plain).font(MixxType.body)
                            .frame(minWidth: 130, maxWidth: 210).focused($searchFocused)
                            .accessibilityLabel("搜索素材")
                            .mixtooltip(title: "搜索素材", detail: "按文件名或 Mix 标签筛选素材列表。", priority: .none)
                        if !search.isEmpty {
                            Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.plain)
                                .accessibilityLabel("清除素材搜索")
                                .mixtooltip(title: "清除搜索", detail: "清空文件名和标签搜索条件。", priority: .none)
                        }
                    }.padding(.horizontal, 12).frame(height: MaterialTableLayout.searchFieldHeight).mixxFieldBackground()
                    Button { model.importFolder() } label: {
                        Image(systemName: "folder.badge.plus").frame(width: 20, height: 20)
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
                        .disabled(model.isImporting || model.isOpeningProject || model.isRelinkingMissingAssets)
                        .accessibilityLabel("导入文件夹")
                        .mixtooltip(
                            title: "导入文件夹",
                            detail: "递归扫描所选文件夹中的音频文件，并加入素材整理列表。",
                            disabledReason: materialImportDisabledReason(includeRelink: true), priority: .helpful
                        )
                    Button { model.importAudio() } label: {
                        Label(model.isImporting ? "正在导入" : "导入音频", systemImage: model.isImporting ? "arrow.down.circle" : "plus")
                            .font(MixxType.bodyStrong)
                    }.buttonStyle(MixxPrimaryButtonStyle()).controlSize(.regular)
                        .disabled(model.isImporting || model.isOpeningProject || model.isRelinkingMissingAssets)
                        .mixtooltip(
                            title: "导入音频",
                            detail: "选择一个或多个音频文件，加入素材整理列表。",
                            disabledReason: materialImportDisabledReason(includeRelink: true), priority: .none
                        )
                }
                HStack(spacing: 8) {
                    Button { model.undoAppOperation() } label: {
                        Image(systemName: "arrow.uturn.backward").frame(width: 18, height: 18)
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
                        .disabled(!model.appUndoAvailable || model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets)
                        .accessibilityLabel("撤销应用操作")
                        .mixtooltip(
                            title: "撤销应用操作",
                            detail: model.appUndoAvailable ? "撤销：\(model.appUndoLabel)。只操作应用内的素材、标签、分组与规则，不是 REAPER 撤销。" : "撤销最近一次应用内操作；只涉及素材、标签、分组与规则，不调用 REAPER。",
                            disabledReason: !model.appUndoAvailable ? "当前没有可撤销的应用操作。" : (model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets ? "当前有导入或工程任务进行中，完成后再撤销。" : nil), priority: .essential
                        )
                    Button { model.redoAppOperation() } label: {
                        Image(systemName: "arrow.uturn.forward").frame(width: 18, height: 18)
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
                        .disabled(!model.appRedoAvailable || model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets)
                        .accessibilityLabel("重做应用操作")
                        .mixtooltip(
                            title: "重做应用操作",
                            detail: model.appRedoAvailable ? "重做：\(model.appRedoLabel)。只操作应用内的素材、标签、分组与规则，不是 REAPER 撤销。" : "重做最近一次被撤销的应用内操作；不调用 REAPER。",
                            disabledReason: !model.appRedoAvailable ? "当前没有可重做的应用操作。" : (model.isOpeningProject || model.isImporting || model.isRelinkingMissingAssets ? "当前有导入或工程任务进行中，完成后再重做。" : nil), priority: .essential
                        )
                    Menu {
                        Button { showTagRules = true } label: {
                            Label("标签规则", systemImage: "tag")
                        }
                        Button { showTagHistory = true } label: {
                            Label("分配记录", systemImage: "clock.arrow.circlepath")
                        }
                    } label: {
                        Label("标签", systemImage: "tag")
                            .font(MixxType.micro)
                    }.menuStyle(.borderlessButton).fixedSize()
                        .disabled(model.isOpeningProject)
                        .accessibilityLabel("标签")
                        .mixtooltip(
                            title: "标签",
                            detail: "打开标签规则或分配记录；规则与记录保存在应用内，不直接修改 REAPER。",
                            disabledReason: model.isOpeningProject ? "工程正在打开。" : nil, priority: .none
                        )
                    Menu {
                        Button { model.exportManifest() } label: {
                            Label("导出清单", systemImage: "square.and.arrow.up")
                        }
                    } label: {
                        Label("更多", systemImage: "ellipsis.circle")
                            .font(MixxType.micro)
                    }.menuStyle(.borderlessButton).fixedSize()
                        .disabled(model.isOpeningProject || model.isImporting)
                        .accessibilityLabel("更多")
                        .mixtooltip(
                            title: "更多",
                            detail: "导出包含素材、缺失素材、REAPER 轨道、路由和选中状态的 CSV 清单。",
                            disabledReason: model.isOpeningProject ? "工程正在打开。" : (model.isImporting ? "音频仍在导入。" : nil), priority: .none
                        )
                    Spacer(minLength: 0)
                }
            }.padding(.horizontal, 24).padding(.vertical, 16)

            if !model.selectedForBatch.isEmpty {
                HStack(spacing: 10) {
                    Text("已选 \(model.selectedForBatch.count) 条").font(MixxType.captionStrong)
                    Rectangle().fill(MixxTheme.separator).frame(width: 1, height: 18).padding(.horizontal, 2)
                    Menu {
                        ForEach(model.groups) { group in Button(group.name) { model.setBatchTag(group.id) } }
                        Divider()
                        Button("取消标签 · 导入到工程底部") { model.setBatchTag(AudioAsset.unassignedTag) }
                    } label: {
                        Label("批量设置分组", systemImage: "tag").font(MixxType.micro)
                    }.menuStyle(.borderlessButton)
                        .mixtooltip(title: "批量设置分组", detail: "把所选素材统一放入某个 Mix 分组，或取消分组并导入到工程底部。", priority: .none)
                    HStack(spacing: 8) {
                        Button(role: .destructive) { confirmBatchDelete = true } label: {
                            Label("删除所选", systemImage: "trash")
                                .font(MixxType.micro)
                        }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                            .accessibilityLabel("批量删除所选素材")
                            .mixtooltip(
                                title: "删除所选素材",
                                detail: "从应用当前列表移除所选素材，不删除磁盘文件，也不修改 REAPER 工程。",
                                disabledReason: model.isOpeningProject ? "工程正在打开。" : nil, priority: .essential
                            )
                        Button { model.selectedForBatch.removeAll() } label: {
                            Label("取消选择", systemImage: "xmark.circle")
                                .font(MixxType.micro)
                        }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                            .mixtooltip(title: "取消选择", detail: "清除当前批量勾选的素材。", priority: .none)
                    }
                    Spacer()
                }.padding(.horizontal, MaterialTableLayout.contentInset).padding(.vertical, 10)
                    .mixxGlassPane(tint: MixxTheme.accent.opacity(0.08))
                    .disabled(model.isOpeningProject)
            }

            if model.isImporting {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small).tint(MixxTheme.accent)
                    Text("正在读取音频并生成波形").font(MixxType.micro)
                    Text("\(model.importCompleted) / \(model.importTotal)").font(MixxType.font(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                    Spacer()
                    Text(model.importCurrentFilename).font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Button("取消") { model.cancelImport() }.buttonStyle(.plain).font(MixxType.micro).foregroundStyle(.secondary)
                        .mixtooltip(title: "取消导入", detail: "停止当前正在进行的音频读取。", priority: .none)
                }.padding(.horizontal, MaterialTableLayout.contentInset).padding(.vertical, 10)
                    .mixxGlassPane(tint: MixxTheme.accent.opacity(0.05))
                ProgressView(value: model.importProgress).tint(MixxTheme.accent).progressViewStyle(.linear).frame(height: 2)
            }

            if model.isOpeningProject {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small).tint(MixxTheme.mint)
                    Text("正在打开工程").font(MixxType.micro)
                    Text("\(model.projectOpenCompleted) / \(model.projectOpenTotal)").font(MixxType.font(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                    Spacer()
                    Text(model.projectOpenCurrentFilename).font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Button("取消") { model.cancelProjectOpen() }.buttonStyle(.plain).font(MixxType.micro).foregroundStyle(.secondary)
                        .mixtooltip(title: "取消打开工程", detail: "停止读取当前工程，保留已经打开的原工程。", priority: .none)
                }.padding(.horizontal, MaterialTableLayout.contentInset).padding(.vertical, 10)
                    .mixxGlassPane(tint: MixxTheme.mint.opacity(0.045))
                ProgressView(value: model.projectOpenProgress).tint(MixxTheme.mint).progressViewStyle(.linear).frame(height: 2)
            }

            if !model.missingProjectAssets.isEmpty && !model.isOpeningProject {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("缺失 \(model.missingProjectAssets.count) 条素材").font(MixxType.microStrong)
                        Text(missingProjectAssetPreview + (model.missingProjectAssets.count > 3 ? " 等" : ""))
                            .font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if model.isRelinkingMissingAssets {
                        ProgressView().controlSize(.small)
                        Text("正在查找…").font(MixxType.microRegular).foregroundStyle(.secondary)
                    } else {
                        Button("重新定位…") { model.relinkMissingProjectAssets() }
                            .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                            .mixtooltip(title: "重新定位缺失素材", detail: "查找缺失素材的位置，并按文件夹重新定位。", priority: .none)
                    }
                }.padding(.horizontal, MaterialTableLayout.contentInset).padding(.vertical, 8).background(Color.orange.opacity(0.06))
            }

            listHeader(columns: columns)
            if visibleAssets.isEmpty {
                emptyState.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .disabled(model.isOpeningProject)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(visibleAssets) { asset in
                                assetRow(asset, columns: columns, resetToken: marqueeResetToken).id(asset.id)
                            }
                        }.padding(.horizontal, MaterialTableLayout.rowOuterInset)
                            .padding(.bottom, 8)
                    }.scrollIndicators(.visible)
                        .disabled(model.isOpeningProject)
                        .onChange(of: materialScrollTrigger) { _, _ in
                            guard let target = materialScrollTarget else { return }
                            DispatchQueue.main.async {
                                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                                    proxy.scrollTo(target, anchor: .top)
                                }
                                materialScrollTarget = nil
                            }
                        }
                }
            }

            VStack(spacing: 8) {
                if model.isReaperImporting {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.to.line").foregroundStyle(MixxTheme.mint)
                        Text("正在导入 REAPER").font(MixxType.microStrong)
                        Text(model.reaperImportCurrentFile.isEmpty ? "等待 REAPER 开始…" : model.reaperImportCurrentFile)
                            .font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 4)
                        Text("\(model.reaperImportCompleted) / \(model.reaperImportTotal)")
                            .font(MixxType.font(size: 11, weight: .semibold, design: .monospaced)).monospacedDigit()
                    }
                    ProgressView(value: model.reaperImportProgress).tint(MixxTheme.mint).progressViewStyle(.linear)
                }
                HStack(spacing: 12) {
                    Image(systemName: "info.circle").foregroundStyle(MixxTheme.accent)
                    Text("已分组音频位于对应 Mix 轨道下；缺少的 Mix 轨道会在导入时新建；未分配素材会在工程末尾新建轨道。")
                        .font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 8)
                    Button { beginReaperImport() } label: {
                        Label(model.isReaperImporting ? "正在导入…" : "创建轨道并导入",
                              systemImage: model.isReaperImporting ? "arrow.triangle.2.circlepath" : "arrow.up.forward.app")
                            .font(MixxType.captionStrong)
                    }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.regular)
                        .mixtooltip(
                            title: "创建轨道并导入",
                            detail: "把已分组素材发送到 REAPER；缺少的 Mix 轨道会新建，随后把素材导入对应轨道。",
                            disabledReason: reaperImportDisabledReason, priority: .none
                        )
        .disabled(!model.reaperReady || model.bridgeNeedsRestart || model.assets.isEmpty || model.isImporting || model.isOpeningProject || model.isReaperImporting)
                }
            }.padding(.horizontal, MaterialTableLayout.contentInset).padding(.vertical, 12)
                .mixxGlassPane(tint: MixxTheme.footer)
                .overlay(alignment: .top) { Rectangle().fill(MixxTheme.glassBorder.opacity(0.8)).frame(height: 1) }
            PlaybackDockView(model: model, playback: model.playback, position: model.playbackPosition)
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
                    RoundedRectangle(cornerRadius: 14).fill(MixxTheme.accent.opacity(0.12))
                    RoundedRectangle(cornerRadius: 14).stroke(MixxTheme.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    VStack(spacing: 8) {
                        Image(systemName: "arrow.down.doc").font(MixxType.font(size: 30, weight: .semibold))
                        Text("释放以导入音频或文件夹").font(MixxType.subtitle)
                        Text("文件夹会递归读取其中的音频文件").font(MixxType.microRegular).foregroundStyle(.secondary)
                    }.foregroundStyle(MixxTheme.accent)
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

    private func listHeader(columns: MaterialColumnWidths) -> some View {
        HStack(spacing: MaterialTableLayout.columnSpacing) {
            Button { model.toggleBatchSelection(for: visibleAssets) } label: {
                Image(systemName: !visibleAssets.isEmpty && visibleAssets.allSatisfy { model.selectedForBatch.contains($0.id) } ? "checkmark.square.fill" : "square")
                    .font(MixxType.body).foregroundStyle(MixxTheme.accent)
                    .frame(width: columns.selection, height: MaterialTableLayout.tableHeaderHeight).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("全选或取消全选当前素材")
                .mixtooltip(title: "全选当前结果", detail: "勾选当前筛选结果中的所有素材，用于批量分组或删除。", priority: .none)
            Spacer().frame(width: columns.playback)
            Text("素材名称").frame(width: columns.name, alignment: .leading)
            Text("配对").frame(width: columns.pair, alignment: .center)
            Text("声道").frame(width: columns.channel, alignment: .center)
            Text("时长").frame(width: columns.duration, alignment: .center)
            Text("采样率").frame(width: columns.sampleRate, alignment: .center)
            Text("Mix 分组").frame(width: columns.mix, alignment: .center)
            Text("匹配度").frame(width: columns.confidence, alignment: .center)
            Spacer().frame(width: columns.remove)
        }.font(MixxType.captionStrong).foregroundStyle(.secondary)
            .padding(.horizontal, MaterialTableLayout.rowInnerInset)
            .frame(height: MaterialTableLayout.tableHeaderHeight)
            .overlay(alignment: .bottom) {
                Rectangle().fill(MixxTheme.separator.opacity(0.8)).frame(height: 1)
            }
            .padding(.horizontal, MaterialTableLayout.rowOuterInset)
            .padding(.bottom, 6)
            .disabled(model.isOpeningProject)
    }

    private func assetRow(_ asset: AudioAsset, columns: MaterialColumnWidths, resetToken: String) -> some View {
        let selected = asset.id == model.selectedID
        let checked = model.selectedForBatch.contains(asset.id)
        return HStack(spacing: MaterialTableLayout.columnSpacing) {
            Button { model.toggleBatchSelection(asset) } label: {
                Image(systemName: checked ? "checkmark.square.fill" : "square").font(MixxType.body)
                    .foregroundStyle(checked ? MixxTheme.accent : .secondary.opacity(0.65))
                    .frame(width: columns.selection, height: 34).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("选择素材进行批量打标签")
                .mixtooltip(title: "勾选素材", detail: "勾选此素材以进行批量分组或删除。", priority: .none)
                .accessibilityValue(checked ? "已选择" : "未选择")
            AssetPlayButton(asset: asset, model: model, playback: model.playback)
                .frame(width: columns.playback, alignment: .center)
            Button { model.select(asset) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    MaterialFilenameMarquee(text: asset.filename, resetToken: resetToken)
                    Text(asset.url.pathExtension.uppercased()).font(MixxType.micro).tracking(0.7).foregroundStyle(.tertiary)
                }.frame(width: columns.name, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel(asset.filename)
                .mixtooltip(title: "查看素材", detail: "选择此素材，在右侧查看波形、声道、分组和响度信息。", priority: .none)
            Group {
                if let side = asset.pairSide {
                    PairSideBadge(side: side)
                } else {
                    Color.clear
                }
            }.frame(width: columns.pair,
                    height: MaterialTableLayout.rowHeight)
            Text(asset.channels == 1 ? "MONO" : "ST \(asset.channels)")
                .font(MixxType.caption).foregroundStyle(.secondary).monospacedDigit()
                .frame(width: columns.channel, alignment: .center)
            Text(asset.formattedDuration)
                .font(MixxType.caption).foregroundStyle(.secondary).monospacedDigit()
                .frame(width: columns.duration, alignment: .center)
            Text("\(Int(asset.sampleRate / 1000)) kHz")
                .font(MixxType.caption).foregroundStyle(.secondary).monospacedDigit()
                .frame(width: columns.sampleRate, alignment: .center)
            HStack(spacing: 0) {
                Menu {
                    ForEach(model.groups) { group in Button(group.name) { model.setTag(group.id, for: asset) } }
                    Divider(); Button("未分配素材") { model.setTag(AudioAsset.unassignedTag, for: asset) }
                } label: {
                    HStack(spacing: 6) {
                        TagColorDot(name: tagDisplayName(asset.tag))
                        Text(tagDisplayName(asset.tag)).font(MixxType.micro).lineLimit(1)
                        Image(systemName: "chevron.down").font(MixxType.microStrong).foregroundStyle(.tertiary)
                    }.padding(.horizontal, 7)
                        .frame(width: MaterialTableLayout.mixMenuWidth, height: 30, alignment: .center)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(MixxTheme.glassFill))
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .mixtooltip(title: "更改 Mix 分组", detail: "把此素材放入指定的 Mix 分组。", priority: .none)
            }.frame(width: columns.mix, alignment: .center)
            Group {
                if let match = model.autoMatchResult(for: asset) {
                    AudioMatchBadge(match: match)
                } else {
                    Color.clear
                }
            }.frame(width: columns.confidence, height: MaterialTableLayout.rowHeight, alignment: .center)
            Button { model.remove(asset) } label: {
                Image(systemName: "xmark").font(MixxType.microStrong).foregroundStyle(.tertiary)
                    .frame(width: columns.remove, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("移除素材")
                .mixtooltip(title: "移除素材", detail: "从应用当前列表移除，不删除磁盘文件，也不影响 REAPER。", priority: .essential)
        }
        .padding(.horizontal, MaterialTableLayout.rowInnerInset).frame(minHeight: MaterialTableLayout.rowHeight)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selected ? MixxTheme.accent.opacity(0.10) : Color.clear))
        .overlay(alignment: .bottom) {
            Rectangle().fill(MixxTheme.glassBorder.opacity(0.45)).frame(height: 1)
                .padding(.leading, columns.selection
                    + (MaterialTableLayout.columnSpacing * 2)
                    + columns.playback)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(LinearGradient(colors: [MixxTheme.accent.opacity(0.12), MixxTheme.mint.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 74, height: 68)
                Image(systemName: "waveform.path").font(MixxType.font(size: 30, weight: .light)).foregroundStyle(MixxTheme.accent)
            }
            Text(search.isEmpty ? "从音频开始整理" : "没有匹配的素材").font(MixxType.font(size: 17, weight: .semibold))
            Text(search.isEmpty ? "导入后会自动识别常见分轨命名，并生成波形和时长。" : "试试其他文件名或 Mix 标签。")
                .font(MixxType.caption).foregroundStyle(.secondary)
            if search.isEmpty {
                Button { model.importAudio() } label: { Label("选择音频文件", systemImage: "plus") }
                    .buttonStyle(MixxPrimaryButtonStyle()).controlSize(.regular)
                    .disabled(model.isImporting || model.isOpeningProject)
                    .mixtooltip(
                        title: "导入音频",
                        detail: "选择音频文件加入素材整理列表。",
                        disabledReason: materialImportDisabledReason(includeRelink: false), priority: .none
                    )
            } else {
                Button("清除搜索") { search = "" }.buttonStyle(MixxSecondaryButtonStyle())
                    .mixtooltip(title: "清除搜索", detail: "清空搜索条件并恢复全部素材。", priority: .none)
            }
        }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var inspector: some View {
        GeometryReader { geometry in
            VStack(alignment: .leading, spacing: 14) {
                Text("检查器")
                    .font(MixxType.sectionTitle)
                    .padding(.horizontal, MaterialTableLayout.contentInset)
                    .padding(.top, 22)
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 18) {
                        if let asset = model.selectedAsset {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(asset.filename).font(MixxType.bodyStrong).lineLimit(2)
                                WaveformView(
                                    peaks: asset.peaks,
                                    frequencyBands: asset.frequencyBands
                                ).frame(height: 76)
                                Rectangle().fill(MixxTheme.separator).frame(height: 1)
                                infoLine("时长", asset.formattedDuration)
                                infoLine("格式", asset.url.pathExtension.uppercased())
                                infoLine("采样率", "\(Int(asset.sampleRate)) Hz")
                                infoLine("声道", asset.channels == 1 ? "单声道" : "\(asset.channels) 声道")
                                infoLine("综合响度", asset.integratedLUFS.map { String(format: "%.1f LUFS", $0) } ?? "—")
                                infoLine("真峰值", asset.truePeakDBTP.map { String(format: "%.1f dBTP · 4×", $0) } ?? "—")
                                infoLine("声像", asset.pairSide == .left ? "极左 · L 配对" : asset.pairSide == .right ? "极右 · R 配对" : "居中")
                                Menu {
                                    ForEach(model.groups) { group in Button(group.name) { model.setTag(group.id, for: asset) } }
                                    Divider(); Button("未分配素材") { model.setTag(AudioAsset.unassignedTag, for: asset) }
                                } label: {
                                    HStack {
                                        Label("Mix 分组", systemImage: "tag")
                                        Spacer()
                                        HStack(spacing: 5) {
                                            TagColorDot(name: tagDisplayName(asset.tag))
                                            Text(tagDisplayName(asset.tag)).foregroundStyle(groupTint(tagDisplayName(asset.tag)))
                                        }
                                        Image(systemName: "chevron.up.chevron.down").font(MixxType.microRegular).foregroundStyle(.tertiary)
                                    }.font(MixxType.micro).padding(10).background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MixxTheme.glassFill))
                                }.menuStyle(.borderlessButton)
                                    .mixtooltip(title: "Mix 分组", detail: "更改当前素材的 Mix 分组。", priority: .none)
                                if let match = model.autoMatchResult(for: asset) {
                                    Rectangle().fill(MixxTheme.separator).frame(height: 1)
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(spacing: 8) {
                                            Text("自动匹配度").font(MixxType.microStrong).foregroundStyle(.secondary)
                                            Spacer()
                                            AudioMatchBadge(match: match, showsTooltip: false)
                                        }
                                        Text(match.evidence.reasonText)
                                            .font(MixxType.microRegular)
                                            .foregroundStyle(match.confidence == .low ? MixxTheme.unassigned : .secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                            }.padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MixxTheme.glassFill))
                        } else {
                            Text("选择素材以查看波形、声道、时长和分组。")
                                .font(MixxType.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MixxTheme.glassFill))
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("REAPER", systemImage: "cable.connector").font(MixxType.captionStrong)
                                Spacer()
                                Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? MixxTheme.mint : .orange).frame(width: 7, height: 7)
                                Text(model.bridgeNeedsRestart ? "需重启脚本" : model.reaperReady ? "已连接" : "未连接")
                                    .font(MixxType.micro).foregroundStyle(model.bridgeNeedsRestart ? .orange : .secondary)
                            }
                            HStack(spacing: 8) {
                                metricTile("轨道", "\(model.monitoredTracks.count)")
                                metricTile("Mix", "\(model.reaperTracks.count)")
                                metricTile("CPU", model.reaperCPU.map { String(format: "%.1f%%", $0) } ?? "—")
                            }
                            Button { uiState.showSetup = true } label: { Label("连接设置", systemImage: "slider.horizontal.3") }
                                .buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                                .mixtooltip(title: "连接设置", detail: "查看 REAPER 连接状态、桥接脚本路径和安装步骤。", priority: .none)
                        }.padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MixxTheme.glassFill))
                    }
                    .padding(.horizontal, MaterialTableLayout.contentInset)
                    .padding(.top, 2)
                    .padding(.bottom, 2)
                }
                .frame(maxHeight: geometry.size.height * 0.66)
                .scrollIndicators(.visible)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("实时路由", systemImage: "arrow.triangle.branch").font(MixxType.captionStrong)
                        Spacer()
                        Text("\(model.monitoredTracks.count)").font(MixxType.font(size: 11, design: .monospaced)).foregroundStyle(.tertiary)
                    }
                    if model.monitoredTracks.isEmpty {
                        Text("连接 REAPER 后显示轨道及输出目标").font(MixxType.microRegular).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    } else {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(model.monitoredTracks) { track in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 5) {
                                            Text(track.name).font(MixxType.micro).lineLimit(1)
                                            Spacer(minLength: 0)
                                            Text("\(track.channels)ch · FX \(track.fxCount)").font(MixxType.font(size: 11, design: .monospaced)).foregroundStyle(.tertiary)
                                        }
                                        Text(track.routeDescription.isEmpty ? "无输出" : "→ \(track.routeDescription)").font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1)
                                    }.padding(.vertical, 6).overlay(alignment: .bottom) { Rectangle().fill(MixxTheme.separator).frame(height: 1) }
                                }
                            }
                        }.scrollIndicators(.visible)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MixxTheme.glassFill))
                .padding(.horizontal, MaterialTableLayout.contentInset)
                .padding(.bottom, 12)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
        }
        .mixxGlassPane(tint: MixxTheme.sidebar.opacity(0.52))
    }

    private func metricTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(MixxType.micro).foregroundStyle(.secondary)
            Text(value).font(MixxType.subtitle).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading).padding(9).background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MixxTheme.glassFill))
    }

    private var welcomeSheet: some View {
        MixxSheetShell(
            title: "Mixx Tools for Reaper",
            subtitle: "为 REAPER 混音准备而生",
            icon: "waveform.path",
            width: 560,
            height: 570,
            onClose: { dismissWelcome() },
            closeLabel: "关闭介绍"
        ) {
            VStack(alignment: .leading, spacing: 15) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles").foregroundStyle(MixxTheme.accent)
                    Text("郁围YUV × GPT × DeepSeek 联合创作")
                        .font(MixxType.bodyStrong)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Spacer()
                    Text("MIX SESSION PREP").font(MixxType.microBold).tracking(1).foregroundStyle(.secondary)
                }.padding(12).background(RoundedRectangle(cornerRadius: MixxRadius.field).fill(MixxTheme.accent.opacity(0.1)))

                HStack(spacing: 10) {
                    welcomeValueCard("永久免费", detail: "无订阅、无付费功能", icon: "infinity", tint: MixxTheme.mint)
                    welcomeValueCard("无需授权", detail: "无需序列号或许可", icon: "checkmark.seal", tint: MixxTheme.accent)
                }
                HStack(spacing: 10) {
                    welcomeValueCard("本地工作流", detail: "直接与本机 REAPER 协作", icon: "macbook", tint: MixxTheme.accent)
                    welcomeValueCard("混音准备", detail: "整理素材、轨道与插件链", icon: "slider.horizontal.3", tint: MixxTheme.mint)
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("从这里开始").font(MixxType.helpBodyStrong)
                    Text("在 REAPER 打开目标工程，连接桥接脚本后即可整理音频、试听和分组，也可以在轨道管理页搜索插件、查看 FX 链并调整顺序。")
                        .font(MixxType.body).foregroundStyle(.primary.opacity(0.82)).fixedSize(horizontal: false, vertical: true)
                }.padding(14).background(RoundedRectangle(cornerRadius: MixxRadius.field, style: .continuous).fill(MixxTheme.glassFill))

                HStack(spacing: 7) {
                    Image(systemName: "heart.fill").foregroundStyle(.pink)
                    Text("由郁围YUV创作 · 永久免费 · 永不付费 · 无授权")
                        .font(MixxType.captionMedium).foregroundStyle(.secondary)
                }.padding(.horizontal, 2)
            }
        } footer: {
            HStack(spacing: 7) {
                Text("当前版本").font(MixxType.caption).foregroundStyle(.secondary)
                Text("v\(AppVersion.current)")
                    .font(MixxType.font(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(MixxTheme.accent)
                Spacer()
                Button("开始整理") { dismissWelcome() }
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .mixtooltip(title: "开始整理", detail: "关闭介绍并进入素材整理。", priority: .none)
            }
        }
    }

    private func welcomeValueCard(_ title: String, detail: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(MixxType.font(size: 17, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 34, height: 34).background(Circle().fill(tint.opacity(0.12)))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(MixxType.captionBold)
                Text(detail).font(MixxType.micro).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }.padding(11).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(MixxTheme.glassFill))
    }

    private func dismissWelcome() {
        showWelcome = false
    }

    private var setupSheet: some View {
        MixxSheetShell(
            title: "连接 REAPER",
            subtitle: model.bridgeNeedsRestart ? "桥接脚本已更新，请在 REAPER 中重新运行" : model.reaperReady ? "已连接到当前打开的工程" : "首次使用需安装并运行桥接脚本",
            icon: "cable.connector",
            width: 610,
            height: 620,
            onClose: { uiState.showSetup = false },
            closeLabel: "关闭连接说明"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Text("请先在 REAPER 打开要导入素材的工程。ReaperPrep 会根据当前工程里的 Mix 轨道创建新轨、导入音频并设置路由。工程中的 Mix 轨道名称需要与素材标签完全一致。")
                    .font(MixxType.body).foregroundStyle(.primary.opacity(0.82)).fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 12) {
                    instruction("1", "安装桥接脚本", "点击下面的“安装 / 更新桥接脚本”。应用会将脚本复制到 REAPER 用户资源目录。此操作只需在首次使用或更新应用后进行。")
                    pathRow
                    instruction("2", "在 REAPER 打开 Actions 列表", "切换到 REAPER，选择菜单 Actions → Show action list…；也可以按 ? 打开 Action List。")
                    instruction("3", "载入 ReaScript 文件", "在 Action List 中点击 New action… → Load ReaScript…（部分版本显示为 ReaScript: Load…）。在文件选择窗口按 ⌘⇧G，粘贴上方脚本路径并打开。")
                    instruction("4", "运行桥接脚本", "载入后，在 Action List 的搜索框输入 ReaperPrep，选中该脚本并双击，或选中后点击 Run。脚本会持续运行，Action List 可以关闭。")
                    instruction("5", "确认连接并导入", "回到本应用点击“检查连接”。显示“已连接”后，读取 RPP 分组或使用应用工程、为音频选择 Mix 标签，再点“创建轨道并导入”。")
                }.padding(13).background(RoundedRectangle(cornerRadius: MixxRadius.card).fill(MixxTheme.glassFill))

                VStack(alignment: .leading, spacing: 7) {
                    Label("连接不上时", systemImage: "wrench.and.screwdriver").font(MixxType.bodyStrong)
                    Text("• 确认 REAPER 正在运行，桥接脚本已在 Action List 中执行。")
                    Text("• 确认 REAPER 当前打开的是目标工程；连接只读取当前工程的轨道。")
                    Text("• 若提示缺少 Mix 轨道，导入时可确认自动新建；也可检查左侧分组名称和 REAPER 轨道名是否一致。")
                    Text("• 如果之前运行过脚本仍显示未连接，可在 Action List 重新运行 ReaperPrep 脚本。")
                    Text("• 更新脚本后若版本号每秒跳动，说明还有旧实例在运行：在 Action List 中选中 ReaperPrep → Terminate，再重新运行一次。")
                }.font(MixxType.caption).foregroundStyle(.primary.opacity(0.78)).padding(12)
                    .background(RoundedRectangle(cornerRadius: MixxRadius.card).fill(.orange.opacity(0.08)))
            }
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("安装后仍需在 REAPER 中手动运行桥接脚本一次。")
                    .font(MixxType.caption).foregroundStyle(.secondary)
                HStack(spacing: 9) {
                    Button("安装 / 更新桥接脚本") { model.installBridge() }.buttonStyle(MixxSecondaryButtonStyle())
                        .mixtooltip(title: "安装 / 更新桥接脚本", detail: "把当前版本的桥接脚本复制到 REAPER 用户资源目录；之后仍需在 REAPER 中运行脚本。", priority: .essential)
                    Button("检查连接") { model.refreshConnection() }.buttonStyle(MixxPrimaryButtonStyle())
                        .mixtooltip(title: "检查连接", detail: "重新读取桥接心跳、状态文件和当前工程信息。", priority: .none)
                    Spacer()
                    if model.bridgeInstalled { Label("脚本已安装", systemImage: "checkmark.circle.fill").font(MixxType.caption).foregroundStyle(MixxTheme.mint) }
                    Button("关闭") { uiState.showSetup = false }.keyboardShortcut(.cancelAction).buttonStyle(MixxSecondaryButtonStyle())
                        .mixtooltip(title: "关闭连接说明", detail: "关闭连接设置窗口。", priority: .none)
                }
                HStack(spacing: 6) {
                    Circle().fill(model.reaperReady && !model.bridgeNeedsRestart ? MixxTheme.mint : .orange).frame(width: 7, height: 7)
                    Text(model.bridgeNeedsRestart ? model.status : model.reaperReady ? "桥接运行中 · \(model.monitoredTracks.count) 条轨道" : model.status)
                        .font(MixxType.captionMedium)
                        .foregroundStyle(model.bridgeNeedsRestart ? .orange : .secondary).lineLimit(1)
                }
            }
        }
    }

    private func instruction(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number).font(MixxType.microBold).foregroundStyle(MixxTheme.onAccent).frame(width: 20, height: 20).background(Circle().fill(MixxTheme.accent))
            VStack(alignment: .leading, spacing: 3) { Text(title).font(MixxType.captionStrong); Text(detail).font(MixxType.microRegular).foregroundStyle(.secondary) }
        }
    }

    private var pathRow: some View {
        let path = AppPaths.bridgeDirectory.appendingPathComponent("reaper_bridge.lua").path
        return HStack(spacing: 8) {
            Image(systemName: "doc.text").foregroundStyle(MixxTheme.accent)
            Text(path).font(MixxType.font(size: 11, design: .monospaced)).textSelection(.enabled).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(path, forType: .string)
                model.status = "已复制桥接脚本路径"
            } label: { Label("复制路径", systemImage: "doc.on.doc").font(MixxType.microRegular) }.buttonStyle(MixxSecondaryButtonStyle()).controlSize(.small)
                .mixtooltip(title: "复制桥接脚本路径", detail: "把桥接脚本的完整路径复制到剪贴板，方便在 REAPER 的 Load ReaScript 中使用。", priority: .helpful)
        }.padding(9).background(RoundedRectangle(cornerRadius: 8).fill(MixxTheme.accent.opacity(0.07)))
    }

    private var statusBar: some View {
        let tone = statusTone
        return HStack(spacing: 11) {
            Group {
                if tone == .progress {
                    ProgressView().controlSize(.small).tint(tone.color)
                } else {
                    Image(systemName: tone.icon).font(MixxType.font(size: 17, weight: .semibold)).foregroundStyle(tone.color)
                }
            }.frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(tone.title.uppercased()).font(MixxType.microBold).tracking(0.8).foregroundStyle(tone.color)
                Text(model.status).font(MixxType.microStrong).foregroundStyle(.primary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if tone == .action {
                Button { uiState.showSetup = true } label: { Label("查看步骤", systemImage: "arrow.up.right.square") }
                    .buttonStyle(MixxPrimaryButtonStyle()).controlSize(.small)
                    .mixtooltip(title: "查看连接步骤", detail: "打开 REAPER 连接设置，查看缺失的连接步骤。", priority: .none)
            }
            if model.importFailureCount > 0 && !model.isImporting {
                Label("\(model.importFailureCount) 个文件未读取", systemImage: "exclamationmark.triangle.fill")
                    .font(MixxType.micro).foregroundStyle(.orange)
            }
            Text("\(model.assets.count) FILES").font(MixxType.font(size: 11, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, MaterialTableLayout.contentInset).padding(.vertical, 12)
        .frame(minHeight: 54)
        .mixxGlassPane(tint: MixxTheme.footer)
        .overlay(alignment: .top) { Rectangle().fill(tone.color.opacity(0.35)).frame(height: 1) }
    }

    private func infoLine(_ label: String, _ value: String) -> some View {
        HStack { Text(label).font(MixxType.microRegular).foregroundStyle(.secondary); Spacer(); Text(value).font(MixxType.micro).lineLimit(1) }
    }

    private func groupColor(_ group: String) -> Color {
        groupTint(group)
    }
}
