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
                    Text("轨道已不存在").font(.system(size: 16, weight: .semibold))
                    Button("关闭") { onClose() }
                        .buttonStyle(.borderedProminent).tint(Palette.accent)
                        .mixtooltip(title: "关闭路由详情", detail: "轨道已不存在，关闭此路由窗口。")
                }.padding(30).frame(width: 400, height: 220)
            }
        }
    }

    private func content(_ track: SessionModel.TrackSnapshot) -> some View {
        let graph = effectiveGraph
        let sends = track.routeGUIDs.map { (guid: $0, name: trackName(for: $0)) }
        let receives = model.monitoredTracks.filter {
            $0.guid != track.guid && $0.routeGUIDs.contains(track.guid)
        }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("路由：轨道 \(track.index + 1): \(track.name)")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("\(track.channels)ch · FX \(track.fxCount) · 发送 \(sends.count) · 接收 \(receives.count)")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { onClose() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18)).foregroundStyle(.tertiary)
                }.buttonStyle(.plain).accessibilityLabel("关闭路由详情")
                    .mixtooltip(title: "关闭路由详情", detail: "关闭单轨路由详情，返回路由地图。")
            }

            Button { toggleMaster(track) } label: {
                HStack(spacing: 10) {
                    Image(systemName: track.sendsToMaster ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16))
                        .foregroundStyle(track.sendsToMaster ? Palette.mint : Color.secondary.opacity(0.55))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.parentGUID == nil ? "MASTER 主输出" : "MASTER / 父级输出")
                            .font(.system(size: 11, weight: .semibold))
                        Text(track.parentGUID == nil ? "REAPER 主输出通道" : "B_MAINSEND · 发送到父级文件夹")
                            .font(.system(size: 9)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(track.sendsToMaster ? "已连接" : "添加")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(track.sendsToMaster ? Palette.mint : .secondary)
                }.padding(.horizontal, 10).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Palette.surface))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(!canManageTracks)
                .mixtooltip(
                    title: track.parentGUID == nil ? "MASTER 主输出" : "MASTER / 父级输出",
                    detail: track.parentGUID == nil ? "切换当前轨道是否发送到 REAPER MASTER 主输出。" : "切换当前轨道的 B_MAINSEND；子轨道会发送到父级文件夹。",
                    disabledReason: routeDetailDisabledReason
                )

            HStack(alignment: .top, spacing: 14) {
                sendColumn(track, sends: sends, graph: graph)
                Rectangle().fill(Palette.separator).frame(width: 1)
                receiveColumn(track, receives: receives, graph: graph)
            }

            HStack {
                if model.trackOperationPending {
                    ProgressView().controlSize(.small)
                    Text("等待 REAPER 更新…").font(.system(size: 9)).foregroundStyle(.secondary)
                } else if !message.isEmpty {
                    Text(message)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Palette.accent)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("发送 / 接收由 REAPER 实时同步；增删会立即提交，可在 REAPER 中撤销。")
                        .font(.system(size: 9)).foregroundStyle(.tertiary)
                }
                Spacer()
                Button("完成") { onClose() }
                    .buttonStyle(.borderedProminent).tint(Palette.accent)
                    .mixtooltip(title: "完成", detail: "关闭单轨路由详情，返回路由地图。")
            }
        }.padding(20).frame(width: 780, height: 640)
    }

    private func sendColumn(_ track: SessionModel.TrackSnapshot,
                            sends: [(guid: String, name: String)],
                            graph: [String: Set<String>]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("发送").font(.system(size: 12, weight: .bold))
                Text("\(sends.count)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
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
                        .font(.system(size: 10, weight: .semibold))
                }.menuStyle(.borderlessButton).fixedSize().disabled(!canManageTracks)
                    .mixtooltip(
                        title: "添加发送",
                        detail: "选择一条轨道，把当前轨道发送到它；已有、循环或不可用的目标会禁用。",
                        disabledReason: routeDetailDisabledReason
                    )
            }
            ScrollView {
                VStack(spacing: 5) {
                    if sends.isEmpty {
                        Text("还没有发送")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                    } else {
                        ForEach(Array(sends.enumerated()), id: \.offset) { _, send in
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 10)).foregroundStyle(Palette.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(send.name)
                                        .font(.system(size: 11, weight: .semibold)).lineLimit(1)
                                    Text("发送到该轨道")
                                        .font(.system(size: 9)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("删除") {
                                    removeSend(from: track.guid, to: send.guid, label: send.name)
                                }.buttonStyle(.bordered).controlSize(.mini).disabled(!canManageTracks)
                                    .mixtooltip(
                                        title: "删除发送",
                                        detail: "移除到“\(send.name)”的这条发送。",
                                        disabledReason: routeDetailDisabledReason
                                    )
                            }.padding(.horizontal, 9).padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Palette.surface))
                        }
                    }
                }
            }.scrollIndicators(.visible)
        }.frame(maxWidth: .infinity)
    }

    private func receiveColumn(_ track: SessionModel.TrackSnapshot,
                               receives: [SessionModel.TrackSnapshot],
                               graph: [String: Set<String>]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("接收").font(.system(size: 12, weight: .bold))
                Text("\(receives.count)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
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
                        .font(.system(size: 10, weight: .semibold))
                }.menuStyle(.borderlessButton).fixedSize().disabled(!canManageTracks)
                    .mixtooltip(
                        title: "添加接收",
                        detail: "选择一条来源轨道，让它发送到当前轨道；已有、循环或不可用的来源会禁用。",
                        disabledReason: routeDetailDisabledReason
                    )
            }
            ScrollView {
                VStack(spacing: 5) {
                    if receives.isEmpty {
                        Text("没有轨道发送到这里")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                    } else {
                        ForEach(receives) { source in
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.down.left")
                                    .font(.system(size: 10)).foregroundStyle(Palette.mint)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(source.name)
                                        .font(.system(size: 11, weight: .semibold)).lineLimit(1)
                                    Text("→ 本轨道")
                                        .font(.system(size: 9)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("删除") {
                                    removeSend(from: source.guid, to: track.guid,
                                               label: "\(source.name) → \(track.name)")
                                }.buttonStyle(.bordered).controlSize(.mini).disabled(!canManageTracks)
                                    .mixtooltip(
                                        title: "删除接收",
                                        detail: "移除“\(source.name)”发往当前轨道的这条发送。",
                                        disabledReason: routeDetailDisabledReason
                                    )
                            }.padding(.horizontal, 9).padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Palette.surface))
                        }
                    }
                }
            }.scrollIndicators(.visible)
        }.frame(maxWidth: .infinity)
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

    private func removeSend(from sourceGUID: String, to destinationGUID: String, label: String) {
        guard canManageTracks else { message = model.status; return }
        if model.applyTrackOperations([.sendRoute(guid: sourceGUID, destinationGUID: destinationGUID, enabled: false)]) {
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
