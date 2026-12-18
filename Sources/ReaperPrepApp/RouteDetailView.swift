import SwiftUI

struct RouteDetailView: View {
    @ObservedObject var model: SessionModel
    let trackGUID: String
    var onClose: () -> Void

    @State private var message = ""

    private var track: SessionModel.TrackSnapshot? {
        model.monitoredTracks.first { $0.guid == trackGUID }
    }

    private var canManageTracks: Bool {
        model.reaperReady && !model.bridgeNeedsRestart
            && !model.trackOperationPending && !model.isReaperImporting
    }

    private var routeDetailDisabledReason: String? {
        if model.bridgeNeedsRestart { return "请先重启桥接脚本。" }
        if !model.reaperReady { return "请先连接 REAPER。" }
        if model.trackOperationPending { return "REAPER 正在处理上一批轨道操作。" }
        if model.isReaperImporting { return "REAPER 导入正在进行中。" }
        return nil
    }

    private var effectiveGraph: [String: Set<String>] {
        let tracks = model.monitoredTracks
        var parents: [String: String] = [:]
        var masterSends: Set<String> = []
        for item in tracks {
            if let parent = item.parentGUID, parent != item.guid { parents[item.guid] = parent }
            if item.sendsToMaster { masterSends.insert(item.guid) }
        }
        let explicit = Dictionary(uniqueKeysWithValues: tracks.map { ($0.guid, Set($0.routeGUIDs)) })
        return RoutingGraph.effective(explicit: explicit, parentByChild: parents, sendsToMaster: masterSends)
    }

    var body: some View {
        Group {
            if let track {
                content(track)
            } else {
                VStack(spacing: 12) {
                    Text("轨道已不存在").font(MixxType.font(size: 16, weight: .semibold))
                    Button("关闭") { onClose() }
                        .buttonStyle(MixxPrimaryButtonStyle())
                        .mixtooltip(title: "关闭路由详情", detail: "轨道已不存在，关闭此路由窗口。", priority: .none)
                }.padding(30).frame(width: 400, height: 220)
            }
        }
    }

    private func content(_ track: SessionModel.TrackSnapshot) -> some View {
        let graph = effectiveGraph
        let sends = track.sends.sorted { $0.index < $1.index }.map {
            (send: $0, name: trackName(for: $0.destinationGUID))
        }
        let receives = model.monitoredTracks.flatMap { source -> [IncomingSend] in
            source.sends.filter { $0.destinationGUID == track.guid }.map {
                IncomingSend(source: source, send: $0)
            }
        }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11).fill(MixxTheme.accent.opacity(0.14))
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(MixxType.font(size: 20, weight: .semibold)).foregroundStyle(MixxTheme.accent)
                }.frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 5) {
                    Text("轨道 \(track.index + 1) · \(track.name)")
                        .font(MixxType.pageTitle)
                    HStack(spacing: 7) {
                        routeStatChip("\(track.channels)ch")
                        routeStatChip("FX \(track.fxCount)")
                        routeStatChip("发送 \(sends.count)", tint: MixxTheme.accent)
                        routeStatChip("接收 \(receives.count)", tint: MixxTheme.mint)
                    }
                }
                Spacer()
                Button { onClose() } label: {
                    Image(systemName: "xmark")
                        .font(MixxType.captionBold).foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(MixxTheme.glassFill))
                }.buttonStyle(.plain).accessibilityLabel("关闭路由详情")
                    .mixtooltip(title: "关闭路由详情", detail: "关闭单轨路由详情，返回路由地图。", priority: .none)
            }

            Button { toggleMaster(track) } label: {
                HStack(spacing: 10) {
                    Image(systemName: track.sendsToMaster ? "checkmark.circle.fill" : "circle")
                        .font(MixxType.font(size: 17))
                        .foregroundStyle(track.sendsToMaster ? MixxTheme.mint : Color.secondary.opacity(0.55))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.parentGUID == nil ? "MASTER 主输出" : "MASTER / 父级输出")
                            .font(MixxType.bodyStrong)
                        Text(track.parentGUID == nil ? "REAPER 主输出通道" : "B_MAINSEND · 发送到父级文件夹")
                            .font(MixxType.microRegular).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(track.sendsToMaster ? "已连接" : "添加")
                        .font(MixxType.microStrong)
                        .foregroundStyle(track.sendsToMaster ? MixxTheme.mint : .secondary)
                }.padding(.horizontal, 13).padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(MixxTheme.glassFill))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(
                        track.sendsToMaster ? MixxTheme.mint.opacity(0.38) : MixxTheme.glassBorder,
                        lineWidth: 0.8
                    ))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(!canManageTracks)
                .mixtooltip(
                    title: track.parentGUID == nil ? "MASTER 主输出" : "MASTER / 父级输出",
                    detail: track.parentGUID == nil ? "切换当前轨道是否发送到 REAPER MASTER 主输出。" : "切换当前轨道的 B_MAINSEND；子轨道会发送到父级文件夹。",
                    disabledReason: routeDetailDisabledReason, priority: .essential
                )

            HStack(alignment: .top, spacing: 18) {
                sendColumn(track, sends: sends, graph: graph)
                Rectangle()
                    .fill(MixxTheme.separator.opacity(0.35))
                    .frame(width: 1)
                    .padding(.vertical, 4)
                receiveColumn(track, receives: receives, graph: graph)
            }.padding(16).mixxGlass(radius: 18, tint: MixxTheme.glassFill)

            HStack(spacing: 12) {
                if model.trackOperationPending {
                    ProgressView().controlSize(.small)
                    Text("等待 REAPER 更新…").font(MixxType.caption).foregroundStyle(.secondary)
                } else if !message.isEmpty {
                    Text(message)
                        .font(MixxType.captionMedium)
                        .foregroundStyle(MixxTheme.accent)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("发送 / 接收由 REAPER 实时同步；增删、电平、静音、声像和发送模式调整会立即提交，可在 REAPER 中撤销。")
                        .font(MixxType.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("完成") { onClose() }
                    .buttonStyle(MixxPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .mixtooltip(title: "完成", detail: "关闭单轨路由详情，返回路由地图。", priority: .none)
            }
        }.padding(24).frame(width: 1120, height: 720)
            .background(MixxSheetBackground())
            .onExitCommand { onClose() }
    }

    private func routeStatChip(_ text: String, tint: Color = .secondary) -> some View {
        Text(text)
            .font(MixxType.microStrong)
            .foregroundStyle(tint)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(tint.opacity(0.11)))
            .overlay(Capsule().stroke(tint.opacity(0.22), lineWidth: 0.5))
    }

    private func sendColumn(_ track: SessionModel.TrackSnapshot,
                            sends: [(send: SessionModel.TrackSendSnapshot, name: String)],
                            graph: [String: Set<String>]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.up.right")
                    .font(MixxType.microBold).foregroundStyle(MixxTheme.accent)
                Text("发送").font(MixxType.font(size: 16, weight: .bold))
                Text("\(sends.count)")
                    .font(MixxType.font(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(MixxTheme.accent)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(MixxTheme.accent.opacity(0.13)))
                Spacer(minLength: 0)
                sendAddMenu(track, graph: graph)
            }
            ScrollView {
                LazyVStack(spacing: 8) {
                    if sends.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "arrow.up.right.circle").font(MixxType.font(size: 22))
                                .foregroundStyle(.tertiary)
                            Text("还没有发送").font(MixxType.bodyMedium).foregroundStyle(.secondary)
                            Text("使用顶部“添加发送…”连接目标轨道").font(MixxType.microRegular).foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 36)
                    } else {
                        ForEach(Array(sends.enumerated()), id: \.offset) { _, item in
                            SendControlRow(
                                title: item.name,
                                subtitle: "发送到该轨道",
                                send: item.send,
                                canManage: canManageTracks,
                                disabledReason: routeDetailDisabledReason,
                                onGain: { gainDB in
                                    updateSend(sourceGUID: track.guid, send: item.send, destinationName: item.name, gainDB: gainDB)
                                },
                                onMute: { muted in
                                    updateSend(sourceGUID: track.guid, send: item.send, destinationName: item.name, muted: muted)
                                },
                                onMode: { mode in
                                    updateSend(sourceGUID: track.guid, send: item.send, destinationName: item.name, mode: mode)
                                },
                                onPan: { pan in
                                    updateSend(sourceGUID: track.guid, send: item.send, destinationName: item.name, pan: pan)
                                },
                                onDelete: {
                                    removeSend(from: track.guid, send: item.send, label: item.name)
                                }
                            )
                        }
                    }
                }
            }.scrollIndicators(.visible)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func receiveColumn(_ track: SessionModel.TrackSnapshot,
                               receives: [IncomingSend],
                               graph: [String: Set<String>]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.left")
                    .font(MixxType.microBold).foregroundStyle(MixxTheme.mint)
                Text("接收").font(MixxType.font(size: 16, weight: .bold))
                Text("\(receives.count)")
                    .font(MixxType.font(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(MixxTheme.mint)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(MixxTheme.mint.opacity(0.13)))
                Spacer()
                Menu {
                    ForEach(model.monitoredTracks.filter { $0.guid != track.guid }) { source in
                        let connected = source.routeGUIDs.contains(track.guid)
                        let cycle = RouteBatchPlanner.reaches(from: track.guid, to: source.guid, in: graph)
                        Button {
                            addReceive(from: source, to: track)
                        } label: {
                            Text(source.name + (connected ? " · 已接收" : cycle ? " · 循环" : ""))
                        }.disabled(connected || cycle || !canManageTracks)
                    }
                } label: {
                    Label("添加接收…", systemImage: "plus")
                        .font(MixxType.captionStrong)
                }.menuStyle(.borderlessButton).fixedSize().disabled(!canManageTracks)
                    .mixtooltip(
                        title: "添加接收",
                        detail: "选择一条来源轨道，让它发送到当前轨道；已有、循环或不可用的来源会禁用。",
                        disabledReason: routeDetailDisabledReason, priority: .none
                    )
            }
            ScrollView {
                LazyVStack(spacing: 8) {
                    if receives.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "arrow.down.left.circle").font(MixxType.font(size: 22))
                                .foregroundStyle(.tertiary)
                            Text("没有轨道发送到这里").font(MixxType.bodyMedium).foregroundStyle(.secondary)
                            Text("使用顶部“添加接收…”连接来源轨道").font(MixxType.microRegular).foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 36)
                    } else {
                        ForEach(receives) { item in
                            SendControlRow(
                                title: item.source.name,
                                subtitle: "→ 本轨道",
                                send: item.send,
                                canManage: canManageTracks,
                                disabledReason: routeDetailDisabledReason,
                                onGain: { gainDB in
                                    updateSend(sourceGUID: item.source.guid, send: item.send,
                                               destinationName: track.name, gainDB: gainDB)
                                },
                                onMute: { muted in
                                    updateSend(sourceGUID: item.source.guid, send: item.send,
                                               destinationName: track.name, muted: muted)
                                },
                                onMode: { mode in
                                    updateSend(sourceGUID: item.source.guid, send: item.send,
                                               destinationName: track.name, mode: mode)
                                },
                                onPan: { pan in
                                    updateSend(sourceGUID: item.source.guid, send: item.send,
                                               destinationName: track.name, pan: pan)
                                },
                                onDelete: {
                                    removeSend(from: item.source.guid, send: item.send,
                                               label: "\(item.source.name) → \(track.name)")
                                }
                            )
                        }
                    }
                }
            }.scrollIndicators(.visible)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func sendAddMenu(_ track: SessionModel.TrackSnapshot,
                             graph: [String: Set<String>]) -> some View {
        Menu {
            ForEach(model.monitoredTracks.filter { $0.guid != track.guid }) { destination in
                let connected = track.routeGUIDs.contains(destination.guid)
                let cycle = RouteBatchPlanner.reaches(from: destination.guid, to: track.guid, in: graph)
                Button {
                    addSend(from: track, to: destination)
                } label: {
                    Text(destination.name + (connected ? " · 已连接" : cycle ? " · 循环" : ""))
                }.disabled(connected || cycle || !canManageTracks)
            }
        } label: {
            Label("添加发送…", systemImage: "plus")
                .font(MixxType.captionStrong)
        }
        .menuStyle(.borderlessButton).fixedSize()
        .disabled(!canManageTracks)
        .mixtooltip(
            title: "添加发送",
            detail: "选择一条轨道，把当前轨道发送到它；已有、循环或不可用的目标会禁用。",
            disabledReason: routeDetailDisabledReason, priority: .none
        )
    }

    private func trackName(for guid: String) -> String {
        model.monitoredTracks.first { $0.guid == guid }?.name ?? "已不存在的轨道"
    }

    private func addSend(from source: SessionModel.TrackSnapshot,
                         to destination: SessionModel.TrackSnapshot) {
        guard canManageTracks else { message = model.status; return }
        if model.applyTrackOperations([.sendRoute(guid: source.guid, destinationGUID: destination.guid, enabled: true)]) {
            message = "已提交发送：→ \(destination.name)"
        } else {
            message = model.status
        }
    }

    private func addReceive(from source: SessionModel.TrackSnapshot,
                            to destination: SessionModel.TrackSnapshot) {
        guard canManageTracks else { message = model.status; return }
        if model.applyTrackOperations([.sendRoute(guid: source.guid, destinationGUID: destination.guid, enabled: true)]) {
            message = "已提交接收：\(source.name) → \(destination.name)"
        } else {
            message = model.status
        }
    }

    private func updateSend(sourceGUID: String, send: SessionModel.TrackSendSnapshot,
                            destinationName: String, gainDB: Double? = nil,
                            muted: Bool? = nil, mode: Int? = nil, pan: Double? = nil) {
        guard canManageTracks else { message = model.status; return }
        guard let source = model.monitoredTracks.first(where: { $0.guid == sourceGUID }),
              let current = source.sends.first(where: {
                  $0.index == send.index && $0.destinationGUID == send.destinationGUID
              }) else {
            message = "发送位置已变化，请刷新后重试"
            return
        }
        let volume = gainDB.map { $0 <= -60 ? 0 : pow(10.0, $0 / 20.0) } ?? current.volumeLinear
        if model.setSendInfo(guid: sourceGUID, destinationGUID: current.destinationGUID,
                             index: current.index, volumeLinear: volume,
                             muted: muted ?? current.isMuted,
                             mode: mode ?? current.mode,
                             mono: current.isMono,
                             pan: pan ?? current.pan) {
            if let gainDB {
                message = "已提交发送电平：\(destinationName) \(SendFaderText.gain(gainDB))"
            } else if muted != nil {
                message = "已提交发送静音状态：\(destinationName)"
            } else if mode != nil {
                message = "已提交发送模式：\(destinationName)"
            } else if let pan {
                message = "已提交发送声像：\(destinationName) \(SendFaderText.pan(pan))"
            }
        } else {
            message = model.status
        }
    }

    private func removeSend(from sourceGUID: String, send: SessionModel.TrackSendSnapshot, label: String) {
        guard canManageTracks else { message = model.status; return }
        if model.removeSend(guid: sourceGUID, destinationGUID: send.destinationGUID, index: send.index) {
            message = "已移除：\(label)"
        } else {
            message = model.status
        }
    }

    private func toggleMaster(_ track: SessionModel.TrackSnapshot) {
        guard canManageTracks else { message = model.status; return }
        let enabled = !track.sendsToMaster
        if model.applyTrackOperations([.masterSend(guid: track.guid, enabled: enabled)]) {
            message = enabled ? "已开启 MASTER/父级输出" : "已关闭 MASTER/父级输出"
        } else {
            message = model.status
        }
    }
}

private struct IncomingSend: Identifiable {
    let source: SessionModel.TrackSnapshot
    let send: SessionModel.TrackSendSnapshot

    var id: String { "\(source.guid)|\(send.id)" }
}

private struct SendControlRow: View {
    let title: String
    let subtitle: String
    let send: SessionModel.TrackSendSnapshot
    let canManage: Bool
    let disabledReason: String?
    let onGain: (Double) -> Void
    let onMute: (Bool) -> Void
    let onMode: (Int) -> Void
    let onPan: (Double) -> Void
    let onDelete: () -> Void

    @State private var gainDB: Double
    @State private var gainText: String
    @State private var pan: Double
    @State private var panText: String
    @State private var isDraggingGain = false
    @State private var isDraggingPan = false
    @FocusState private var gainFocused: Bool
    @FocusState private var panFocused: Bool

    init(title: String, subtitle: String, send: SessionModel.TrackSendSnapshot,
         canManage: Bool, disabledReason: String?,
         onGain: @escaping (Double) -> Void, onMute: @escaping (Bool) -> Void,
         onMode: @escaping (Int) -> Void, onPan: @escaping (Double) -> Void,
         onDelete: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.send = send
        self.canManage = canManage
        self.disabledReason = disabledReason
        self.onGain = onGain
        self.onMute = onMute
        self.onMode = onMode
        self.onPan = onPan
        self.onDelete = onDelete
        _gainDB = State(initialValue: send.gainDB)
        _gainText = State(initialValue: SendFaderText.gainEdit(send.gainDB))
        let clampedPan = min(1, max(-1, send.pan))
        _pan = State(initialValue: clampedPan)
        _panText = State(initialValue: SendFaderText.pan(clampedPan))
    }

    private var isIncoming: Bool { subtitle.hasPrefix("→") }
    private var tint: Color { isIncoming ? MixxTheme.mint : MixxTheme.accent }
    private var directionLabel: String { isIncoming ? "接收" : "发送" }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            header
            controlLine
            faderLine
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MixxTheme.glassFill))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(
            send.isMuted ? MixxTheme.masterAccent.opacity(0.45) : MixxTheme.glassBorder,
            lineWidth: 0.8
        ))
        .onChange(of: send) { _, newSend in
            if !isDraggingGain && !gainFocused {
                gainDB = newSend.gainDB
                gainText = SendFaderText.gainEdit(newSend.gainDB)
            }
            if !isDraggingPan && !panFocused {
                let value = min(1, max(-1, newSend.pan))
                pan = value
                panText = SendFaderText.pan(value)
            }
        }
        .onChange(of: gainFocused) { wasFocused, isFocused in
            if wasFocused && !isFocused { commitGainText() }
        }
        .onChange(of: panFocused) { wasFocused, isFocused in
            if wasFocused && !isFocused { commitPanText() }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint.opacity(0.16))
                Image(systemName: isIncoming ? "arrow.down.left" : "arrow.up.right")
                    .font(MixxType.captionBold).foregroundStyle(tint)
            }.frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(MixxType.subtitle).lineLimit(1)
                Text(subtitle).font(MixxType.microRegular).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button { onDelete() } label: {
                Image(systemName: "trash")
                    .font(MixxType.captionStrong).foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(MixxTheme.glassStrong))
            }.buttonStyle(.plain).disabled(!canManage)
                .accessibilityLabel(isIncoming ? "删除接收" : "删除发送")
                .mixtooltip(
                    title: isIncoming ? "删除接收" : "删除发送",
                    detail: "移除这条发送；只移除该发送，不会移除其他连接到同一目标的发送。",
                    disabledReason: disabledReason, priority: .helpful
                )
        }
    }

    private var controlLine: some View {
        HStack(alignment: .bottom, spacing: 7) {
            gainField
            panField
            Spacer(minLength: 2)
            muteButton
            modeMenu
        }
    }

    private var faderLine: some View {
        HStack(alignment: .top, spacing: 14) {
            SendFaderControl(
                kind: .gain,
                value: gainBinding,
                tint: tint,
                isDisabled: !canManage,
                disabledReason: disabledReason,
                accessibilityName: "\(directionLabel)电平",
                onEditingChanged: { editing in
                    if editing && gainFocused { commitGainText() }
                    gainFocused = false
                    isDraggingGain = editing
                },
                onCommit: { value in
                    let normalized = SendFaderMath.roundedGain(value)
                    gainDB = normalized
                    gainText = SendFaderText.gainEdit(normalized)
                    if abs(normalized - send.gainDB) > 0.0001 {
                        onGain(normalized)
                    }
                }
            )
            .frame(maxWidth: .infinity)

            SendFaderControl(
                kind: .pan,
                value: panBinding,
                tint: tint,
                isDisabled: !canManage,
                disabledReason: disabledReason,
                accessibilityName: "\(directionLabel)声像",
                onEditingChanged: { editing in
                    if editing && panFocused { commitPanText() }
                    panFocused = false
                    isDraggingPan = editing
                },
                onCommit: { value in
                    let normalized = SendFaderMath.roundedPan(value)
                    pan = normalized
                    panText = SendFaderText.pan(normalized)
                    if abs(normalized - send.pan) > 0.0001 {
                        onPan(normalized)
                    }
                }
            )
            .frame(width: 140)
        }
    }

    private var gainField: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("电平").font(MixxType.micro).foregroundStyle(.secondary)
            HStack(spacing: 4) {
                TextField("", text: $gainText)
                    .textFieldStyle(.plain)
                    .font(MixxType.font(size: 12, weight: .semibold, design: .monospaced))
                    .multilineTextAlignment(.trailing)
                    .frame(width: 56)
                    .focused($gainFocused)
                    .disabled(!canManage)
                    .onSubmit { commitGainText() }
                    .onExitCommand { revertGainText() }
                    .accessibilityLabel("\(directionLabel)电平数值")
                    .mixtooltip(
                        title: "输入\(directionLabel)电平",
                        detail: "输入 −60 到 +24 dB，或输入 −∞ 表示零增益；回车或失焦提交，Esc 还原。",
                        disabledReason: disabledReason, priority: .helpful
                    )
                Text("dB").font(MixxType.micro).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 7).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(MixxTheme.glassFill))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(
                gainFocused ? tint : MixxTheme.controlBorder, lineWidth: gainFocused ? 1.5 : 1
            ))
        }.frame(width: 102, alignment: .leading)
    }

    private var panField: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("声像").font(MixxType.micro).foregroundStyle(.secondary)
            TextField("", text: $panText)
                .textFieldStyle(.plain)
                .font(MixxType.font(size: 12, weight: .semibold, design: .monospaced))
                .multilineTextAlignment(.center)
                .frame(width: 68)
                .padding(.horizontal, 4).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(MixxTheme.glassFill))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(
                    panFocused ? tint : MixxTheme.controlBorder, lineWidth: panFocused ? 1.5 : 1
                ))
                .focused($panFocused)
                .disabled(!canManage)
                .onSubmit { commitPanText() }
                .onExitCommand { revertPanText() }
                .accessibilityLabel("\(directionLabel)声像数值")
                .mixtooltip(
                    title: "输入\(directionLabel)声像",
                    detail: "输入 正中 / L 30 / R 30，或 -30 / 30 / C；回车或失焦提交，Esc 还原。",
                    disabledReason: disabledReason, priority: .helpful
                )
        }.frame(width: 78, alignment: .leading)
    }

    private var muteButton: some View {
        Button {
            onMute(!send.isMuted)
        } label: {
            Text("M")
                .font(MixxType.font(size: 11, weight: .heavy))
                .foregroundStyle(send.isMuted ? MixxTheme.masterAccent : .secondary)
                .frame(width: 28, height: 29)
                .background(RoundedRectangle(cornerRadius: 6).fill(
                    send.isMuted ? MixxTheme.masterAccent.opacity(0.16) : MixxTheme.glassStrong
                ))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(
                    send.isMuted ? MixxTheme.masterAccent : MixxTheme.controlBorder, lineWidth: 1
                ))
        }.buttonStyle(.plain).disabled(!canManage)
            .accessibilityLabel(send.isMuted ? "取消静音" : "静音")
            .mixtooltip(
                title: send.isMuted ? "取消静音" : "静音发送",
                detail: "切换这条发送的静音状态。",
                disabledReason: disabledReason, priority: .none
            )
    }

    private var modeMenu: some View {
        Menu {
            if !routeSendModes.contains(send.mode) {
                Button(sendModeTitle(send.mode) + "（当前）") {}.disabled(true)
                Divider()
            }
            ForEach(routeSendModes, id: \.self) { mode in
                Button {
                    onMode(mode)
                } label: {
                    Text(sendModeTitle(mode) + (mode == send.mode ? " ✓" : ""))
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(send.modeTitle).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .font(MixxType.microBold).foregroundStyle(.tertiary)
            }
            .font(MixxType.microStrong)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(width: 168, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(MixxTheme.glassFill))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(MixxTheme.controlBorder, lineWidth: 1))
        }
        .menuStyle(.borderlessButton).disabled(!canManage)
        .mixtooltip(
            title: "发送模式",
            detail: "选择推子后（声像后）、推子前（效果后）、Pre-Fader (Pre-FX) 或 Pre-Receive。",
            disabledReason: disabledReason, priority: .essential
        )
    }

    private var gainBinding: Binding<Double> {
        Binding(get: { min(max(gainDB, -60), 24) }, set: { newValue in
            let clamped = min(24, max(-60, newValue))
            gainDB = clamped
            gainText = SendFaderText.gainEdit(clamped)
        })
    }

    private var panBinding: Binding<Double> {
        Binding(get: { min(1, max(-1, pan)) }, set: { newValue in
            let clamped = min(1, max(-1, newValue))
            pan = clamped
            panText = SendFaderText.pan(clamped)
        })
    }

    private func commitGainText() {
        let previous = gainDB
        guard let parsed = SendFaderText.parseGain(gainText) else {
            gainDB = previous
            gainText = SendFaderText.gainEdit(previous)
            return
        }
        let clamped = SendFaderMath.roundedGain(parsed)
        gainDB = clamped
        gainText = SendFaderText.gainEdit(clamped)
        if abs(clamped - previous) > 0.0001 {
            onGain(clamped)
        }
    }

    private func revertGainText() {
        gainText = SendFaderText.gainEdit(gainDB)
        gainFocused = false
    }

    private func commitPanText() {
        let previous = pan
        guard let parsed = SendFaderText.parsePan(panText) else {
            pan = previous
            panText = SendFaderText.pan(previous)
            return
        }
        let clamped = SendFaderMath.roundedPan(parsed)
        pan = clamped
        panText = SendFaderText.pan(clamped)
        if abs(clamped - previous) > 0.0001 {
            onPan(clamped)
        }
    }

    private func revertPanText() {
        panText = SendFaderText.pan(pan)
        panFocused = false
    }
}

private let routeSendModes = [0, 3, 1, 8]

private func sendModeTitle(_ mode: Int) -> String {
    switch mode {
    case 0: return "推子后（声像后）"
    case 1: return "Pre-Fader (Pre-FX)"
    case 2: return "推子前（旧）"
    case 3: return "推子前（效果后）"
    case 8: return "Pre-Receive (media and monitoring only)"
    default: return "模式 \(mode)"
    }
}
