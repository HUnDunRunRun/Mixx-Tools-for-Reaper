import SwiftUI
import Foundation

enum HelpChapter: String, CaseIterable, Identifiable {
    case quickStart
    case connection
    case importing
    case groups
    case tracks
    case routing
    case playback
    case safety
    case shortcuts
    case about

    var id: String { rawValue }

    var number: String {
        guard let index = Self.allCases.firstIndex(of: self) else { return "00" }
        return String(format: "%02d", index + 1)
    }

    var title: String {
        switch self {
        case .quickStart: return "快速开始"
        case .connection: return "连接 REAPER"
        case .importing: return "素材整理与导入"
        case .groups: return "Mix 分组与自动识别"
        case .tracks: return "轨道管理与插件"
        case .routing: return "路由、发送与接收"
        case .playback: return "试听与播放"
        case .safety: return "撤销、安全与数据"
        case .shortcuts: return "快捷键与常见问题"
        case .about: return "关于本应用"
        }
    }

    var subtitle: String {
        switch self {
        case .quickStart: return "五分钟了解完整工作流"
        case .connection: return "安装桥接、检查状态与排错"
        case .importing: return "选文件、试听、打标签并送入工程"
        case .groups: return "命名规则、绿色识别与管理"
        case .tracks: return "批量命名、改色、插件与操作记录"
        case .routing: return "一对多、多对一、ROUTE 窗口"
        case .playback: return "波形定位、输出设备与试听音量"
        case .safety: return "撤销边界、数据位置与恢复"
        case .shortcuts: return "键盘操作与常见问题速查"
        case .about: return "版本、环境与使用说明"
        }
    }

    var icon: String {
        switch self {
        case .quickStart: return "bolt.fill"
        case .connection: return "cable.connector"
        case .importing: return "waveform"
        case .groups: return "square.stack.3d.up"
        case .tracks: return "slider.horizontal.3"
        case .routing: return "arrow.triangle.branch"
        case .playback: return "play.circle"
        case .safety: return "arrow.uturn.backward.circle"
        case .shortcuts: return "keyboard"
        case .about: return "info.circle"
        }
    }

    var keywords: String {
        switch self {
        case .quickStart:
            return "开始 工作流 流程 新手 导入 连接 标签 建轨"
        case .connection:
            return "桥接 脚本 protocol 10 Action List ReaScript 资源目录 未连接 重启 旧实例"
        case .importing:
            return "音频 WAV AIFF MP3 M4A FLAC 波形 采样率 声道 时长 L/R 配对 声像 素材检查 标签规则 批量 导入 REAPER LUFS 响度 真峰值 dBTP"
        case .groups:
            return "MIX DRUM FX 分组 自动识别 绿色 管理 新增 删除 重命名 模板 标签规则 缺失 重名"
        case .tracks:
            return "轨道 改名 批量命名 前缀 后缀 查找替换 序号 顺序前缀 统一名称 阿拉伯数字 罗马数字 颜色 色号 常用颜色 本次已用 编号 自定义 RGB 插件 VST VST3 AU JS CLAP DX 乐器 FX 链 预设 拖动 操作记录 复制 旁通 移除 同步 选中 新建 删除 文件夹 撤销 重做 历史 MASTER 总线 主输出"
        case .routing:
            return "路由 发送 接收 ROUTE 一对多 多对一 MASTER 父级 循环 自路由 目标 GUID 批量 通道 箭头 筛选 基础输出 无输出"
        case .playback:
            return "试听 播放 暂停 停止 空格 波形 定位 音量 输出设备 峰值 归一化"
        case .safety:
            return "撤销 undo 操作记录 全局 撤销栈 数据 保存 UserDefaults 素材 消失 安全 RPP 桥接 自动保存 恢复 备份 重定位 缺失 恢复快照 导出 清单 CSV"
        case .shortcuts:
            return "快捷键 空格 Esc Return Enter 常见问题 FAQ 故障 排错"
        case .about:
            return "版本 许可 免费 隐私 本机 Apple Silicon macOS 14 签名 Gatekeeper 作者"
        }
    }

    var minutes: Int {
        switch self {
        case .quickStart: return 3
        case .connection: return 4
        case .importing: return 6
        case .groups: return 5
        case .tracks: return 5
        case .routing: return 6
        case .playback: return 3
        case .safety: return 4
        case .shortcuts: return 5
        case .about: return 2
        }
    }
}

struct HelpGuideView: View {
    @Binding var isPresented: Bool
    var onOpenSetup: () -> Void

    @State private var selectedChapter: HelpChapter = .quickStart
    @State private var searchText = ""

    private var version: String { AppVersion.current }

    private var filteredChapters: [HelpChapter] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return HelpChapter.allCases }
        return HelpChapter.allCases.filter {
            ($0.title + " " + $0.subtitle + " " + $0.keywords)
                .localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                sidebar
                    .frame(width: 238)
                Divider()
                if filteredChapters.isEmpty && !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    searchEmptyState
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    article
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            Divider()
            footer
        }
        .frame(width: 1020, height: 720)
        .background(Palette.canvas)
        .onChange(of: searchText) { _, _ in
            guard !filteredChapters.isEmpty else { return }
            if !filteredChapters.contains(selectedChapter), let first = filteredChapters.first {
                selectedChapter = first
            }
        }
        .onExitCommand { isPresented = false }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 20))
                .foregroundStyle(Palette.accent)
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 11).fill(Palette.accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 3) {
                Text("使用指南")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text("Mixx Tools for Reaper · 完整功能手册")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Text("v\(version)")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(Capsule().fill(Palette.accent.opacity(0.10)))
                .foregroundStyle(Palette.accent)
            Button { isPresented = false } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Palette.sidebar))
            }.buttonStyle(.plain).accessibilityLabel("关闭使用指南")
                .mixtooltip(title: "关闭使用指南", detail: "关闭帮助窗口，返回当前工作区。")
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .background(.regularMaterial)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("目录").font(.system(size: 12, weight: .bold))
                Spacer()
                Text("\(filteredChapters.count) 章")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(.secondary)
                TextField("搜索章节或关键词", text: $searchText)
                    .textFieldStyle(.plain).font(.system(size: 11))
                    .mixtooltip(title: "搜索帮助", detail: "按章节标题、副标题或关键词搜索使用指南。")
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }.buttonStyle(.plain)
                        .accessibilityLabel("清除帮助搜索")
                        .mixtooltip(title: "清除搜索", detail: "清空帮助搜索条件，显示全部章节。")
                }
            }
            .padding(.horizontal, 9).frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(Palette.surface))

            ScrollView {
                VStack(spacing: 3) {
                    ForEach(filteredChapters) { chapter in
                        chapterButton(chapter)
                    }
                }
            }.scrollIndicators(.visible)

            Divider()
            VStack(alignment: .leading, spacing: 3) {
                Text("文档版本 v\(version)").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                Text("macOS 14+ · Apple Silicon").font(.system(size: 9)).foregroundStyle(.tertiary)
                Text("所有处理均在本机完成").font(.system(size: 9)).foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .background(Palette.sidebar)
    }

    private func chapterButton(_ chapter: HelpChapter) -> some View {
        let selected = chapter == selectedChapter
        return Button { selectedChapter = chapter } label: {
            HStack(spacing: 9) {
                Text(chapter.number)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(selected ? Palette.accent : .secondary)
                    .frame(width: 25, height: 25)
                    .background(Circle().fill(selected ? Palette.accent.opacity(0.14) : Palette.surface))
                Image(systemName: chapter.icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(selected ? Palette.accent : .secondary)
                    .frame(width: 16)
                VStack(alignment: .leading, spacing: 1) {
                    Text(chapter.title)
                        .font(.system(size: 11, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Palette.accent : .primary)
                        .lineLimit(1)
                    Text(chapter.subtitle)
                        .font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Palette.accent)
                }
            }
            .padding(.horizontal, 7).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Palette.accent.opacity(0.10) : .clear))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .mixtooltip(title: chapter.title, detail: chapter.subtitle)
    }

    private var searchEmptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 30, weight: .light)).foregroundStyle(Palette.accent)
            Text("没有匹配的章节").font(.system(size: 16, weight: .semibold))
            Text("试试“导入”“路由”“撤销”或“桥接”等关键词。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
            Button("清除搜索") { searchText = "" }
                .buttonStyle(.bordered).controlSize(.small)
                .mixtooltip(title: "清除搜索", detail: "清空搜索条件，显示全部帮助章节。")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var article: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 6) {
                    Text("使用指南").foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.system(size: 7, weight: .bold)).foregroundStyle(.tertiary)
                    Text(selectedChapter.title).foregroundStyle(Palette.accent)
                }.font(.system(size: 9, weight: .medium))

                HStack(alignment: .top, spacing: 13) {
                    Text(selectedChapter.number)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Palette.accent.opacity(0.11)))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(selectedChapter.title)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                        Text(selectedChapter.subtitle)
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Label("约 \(selectedChapter.minutes) 分钟", systemImage: "clock")
                            Text("·")
                            Text("适用于 v\(version)")
                        }.font(.system(size: 9)).foregroundStyle(.tertiary)
                    }
                    Spacer()
                }

                Divider()
                chapterContent(selectedChapter)
                Divider()
                relatedLinks(selectedChapter)
            }
            .padding(28)
        }
        .id(selectedChapter)
        .background(Palette.canvas)
    }

    private var footer: some View {
        HStack(spacing: 9) {
            Button { onOpenSetup() } label: {
                Label("连接设置", systemImage: "cable.connector")
            }.buttonStyle(.bordered).controlSize(.regular)
                .mixtooltip(title: "连接设置", detail: "关闭指南并打开 REAPER 桥接连接设置。")
            Button { selectedChapter = .shortcuts } label: {
                Label("常见问题", systemImage: "questionmark.bubble")
            }.buttonStyle(.bordered).controlSize(.regular)
                .mixtooltip(title: "常见问题", detail: "跳到快捷键与常见故障排查章节。")
            Spacer()
            Text("所有素材与工程数据仅保存在本机")
                .font(.system(size: 9)).foregroundStyle(.tertiary)
            Button("完成") { isPresented = false }
                .buttonStyle(.borderedProminent).tint(Palette.accent)
                .keyboardShortcut(.defaultAction)
                .mixtooltip(title: "完成", detail: "关闭帮助窗口，返回当前工作区。")
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(.regularMaterial)
    }

    @ViewBuilder
    private func chapterContent(_ chapter: HelpChapter) -> some View {
        switch chapter {
        case .quickStart: quickStartContent
        case .connection: connectionContent
        case .importing: importingContent
        case .groups: groupsContent
        case .tracks: tracksContent
        case .routing: routingContent
        case .playback: playbackContent
        case .safety: safetyContent
        case .shortcuts: shortcutsContent
        case .about: aboutContent
        }
    }

    private var quickStartContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("Mixx Tools for Reaper 把混音前期准备拆成一条可回退的流程：在 REAPER 打开目标工程，连接桥接，导入并检查分轨，按 Mix 分组，最后一次性建轨、导入并完成基础整理。")

            section("开始之前") {
                bullets([
                    "系统要求：macOS 14 或更新版本；当前发布包为 Apple Silicon（arm64）构建。",
                    "确认 REAPER 与目标工程已经打开；应用只读取并操作 REAPER 当前活动工程。",
                    "素材文件不需要移动到工程目录；应用只读取原文件，不会生成归一化副本。",
                    "未保存为应用工程时，退出后素材列表不会保留；可用顶部工程菜单保存/打开自己的工程。"
                ])
            }

            section("界面导航") {
                keyValueRows([
                    ("素材整理", "导入、检查、试听、分组与发送到 REAPER。"),
                    ("轨道管理", "轨道层级、批量改名/改色、插件/FX 链与路由地图。"),
                    ("使用指南", "打开本手册；可搜索章节并跳转相关主题。"),
                    ("菜单栏图标", "左键打开主窗口；右键或 Control-点击打开菜单，查看工程/REAPER 状态、REAPER 撤销/重做操作名与刷新、最近工程、工作区、外观与退出；悬停图标可查看实时连接状态。"),
                    ("工程菜单", "新建、打开、保存应用工程，或保存/从模板新建；显示当前工程名与未保存圆点。"),
                    ("读取 RPP 分组…", "读取 .rpp 中的 Mix 名称并合并到分组；与应用工程/模板是两回事。"),
                    ("连接状态", "安装/更新桥接、检查连接与查看排错步骤。"),
                    ("外观按钮", "切换浅色/深色界面，不影响音频或 REAPER。"),
                    ("底部状态栏", "显示连接状态、最近一次操作结果、导入进度与文件数量。")
                ])
            }

            section("应用内工程与模板") {
                keyValueRows([
                    ("新建工程", "清空当前素材、分组、标签规则与分配记录，恢复默认 Mix 分组；不会对 REAPER 做任何操作。"),
                    ("打开工程…", "读取 .mixxproj，按保存的文件路径重新分析素材，恢复标签、分组、标签规则和分配记录；分析过程可取消，缺失素材会保留并允许重新定位。"),
                    ("保存工程 / 另存为", "只保存应用自身工程：素材文件引用、标签、分组、标签规则和分配记录；不写入 REAPER 工程。保存前会保留滚动备份。"),
                    ("保存为模板…", "只保存当前分组与标签规则，不含素材；可用“从模板新建…”复用。"),
                    ("读取 RPP 分组…", "读取 REAPER .rpp 里的 Mix 名称，仅补充分组；与应用工程/模板不是同一类文件。")
                ])
                bullets([
                    "工程文件不嵌入音频，只保存文件路径；目录内素材优先保存为相对路径。源文件移动或删除后会保留缺失记录，可在素材页选择文件夹重新定位。",
                    "工程修改后约 2 秒会写入自动恢复快照；崩溃或强制退出后重新启动会询问是否恢复，正式工程文件不会被覆盖。",
                    "保存工程前会在应用支持目录保留滚动备份；正常退出或保存后会清理恢复快照。",
                    "保存或打开工程后会记入菜单栏“工程 → 最近工程”（最多 5 个，最近使用在前）；文件被移动或删除时该项显示“（文件不存在）”并禁用，可随时清除最近工程。",
                    "素材页顶部的撤销/重做可还原批量删除、标签、分组和标签规则变更；它不等于 REAPER 的撤销。",
                    "工程菜单显示当前工程名；橙色圆点表示有未保存更改。",
                    "新建、打开或完全退出前，如果有未保存更改，会询问保存、不保存或取消。",
                    "保存/打开工程、模板操作和完全退出都只作用于软件自身，不会自动修改 REAPER 工程。",
                    "在 Finder 中双击 .mixxproj 会打开工程；双击 .mixxtemplate 会从模板新建。"
                ])
                note("工程和 RPP 模板不是一回事", "“保存为模板”保存 Mixx Tools 的分组和标签规则；REAPER 的 .rpp 模板通过“读取 RPP 分组…”单独读取。", tone: .info)
            }

            section("标准工作流") {
                steps([
                    HelpStep(title: "打开目标工程", text: "先在 REAPER 打开要整理的工程，并确认工程里已有或即将创建对应的 Mix 总线。"),
                    HelpStep(title: "连接 REAPER", text: "顶部点“连接 REAPER”，安装或更新桥接脚本，在 REAPER 的 Action List 中运行 ReaperPrep，再点击“检查连接”。"),
                    HelpStep(title: "导入音频", text: "在“素材整理”点“导入音频”，可一次选择多个文件；等待波形、采样率、声道与时长分析完成。"),
                    HelpStep(title: "检查、试听与分组", text: "用“素材检查”看异常，用试听确认起点与内容；自动标签不合适时手动改，或勾选多条批量设置，必要时用“标签规则”补充关键词。"),
                    HelpStep(title: "创建轨道并导入", text: "点“创建轨道并导入”。若缺少 Mix 总线，确认自动新建；REAPER 会按分组把素材放进对应总线，未分配素材放到工程末尾。"),
                    HelpStep(title: "可选整理", text: "进入“轨道管理”批量改名、改色、插入插件或调整 FX 顺序；进入“路由地图”批量建立发送，或用 ROUTE 查看单轨发送/接收。")
                ])
            }

            note("一次操作，一步撤销", "导入、批量改名、批量改色、插件插入、FX 排序和路由变更都会作为 REAPER 的一次 undo 提交。撤销前请确认最近一步确实来自本应用。", tone: .tip)

            note("先小批量验证", "第一次使用建议先导入 2～3 个文件，确认目标工程、Mix 命名和声像符合预期，再处理整批分轨。", tone: .warning)

        }
    }

    private var connectionContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("应用通过 REAPER 内的 ReaScript 桥接读取当前工程，并通过本地队列提交导入、改名、改色、插件与路由操作。桥接不是常驻后台服务，需要在 REAPER 的 Action List 中手动运行一次。")

            section("首次连接") {
                steps([
                    HelpStep(title: "打开目标工程", text: "先打开要导入素材的 REAPER 工程。应用不会替你切换工程，也不会写入 .RPP 文件。"),
                    HelpStep(title: "安装桥接", text: "点击顶部“连接 REAPER”或状态栏的连接入口，在连接面板点“安装 / 更新桥接脚本”。"),
                    HelpStep(title: "在 REAPER 载入脚本", text: "REAPER 菜单 Actions → Show action list…，点击 New action… → Load ReaScript…；在文件选择窗口按 ⌘⇧G，粘贴脚本路径后打开。"),
                    HelpStep(title: "运行脚本", text: "在 Action List 搜索 ReaperPrep，双击运行或选中后点 Run。脚本会持续轮询，Action List 可以关闭。"),
                    HelpStep(title: "检查连接", text: "回到应用点“检查连接”。状态显示“REAPER 已连接”后即可导入；若显示重启提示，先处理旧桥接实例。")
                ])
            }

            section("桥接脚本位置") {
                Text("~/Library/Application Support/REAPER/ReaperPrep/reaper_bridge.lua")
                    .font(.system(size: 10, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Palette.accent.opacity(0.07)))
                Text("连接面板里的“复制路径”可以直接复制完整路径。当前版本假设 REAPER 使用默认资源目录；便携版或自定义资源路径需要把桥接目录映射到默认位置。")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }

            section("状态说明") {
                keyValueRows([
                    ("REAPER 已连接", "心跳正常，可以读取轨道、插件目录并提交操作。"),
                    ("桥接脚本需重启", "应用检测到协议不匹配、脚本过新或旧实例仍在运行；请使用与当前应用匹配的协议 10 脚本，并在 Action List 中 Terminate 旧实例后重新运行。"),
                    ("连接 REAPER", "尚未检测到当前工程的桥接心跳；按首次连接步骤检查。"),
                    ("等待 REAPER 更新…", "上一批操作已提交，应用正在等待结果；此时轨道操作按钮会暂时禁用。")
                ])
            }

            section("同步与安全") {
                bullets([
                    "桥接每秒发送心跳，并在一批导入或轨道操作的循环中继续按项刷新；应用只在导入或轨道操作正在进行时放宽心跳超时。若 REAPER 意外退出后留下卡在“进行中”的导入进度，应用会在没有活动队列时清理它。",
                    "桥接使用本地文件队列，不会直接修改正在打开的 .RPP；撤销由 REAPER 的全局撤销栈完成。状态、进度、结果、插件目录和心跳都通过实例唯一临时文件原子写入，写入函数会拒绝覆盖未成功关闭的文件；导入失败时会恢复编辑光标和 UI 刷新计数。",
                    "关闭应用不会停止桥接；需要停止时，在 REAPER Action List 中终止 ReaperPrep 脚本实例。",
                    "桥接协议为 10。更新应用后，建议在连接面板重新安装/更新桥接脚本，并在 REAPER Action List 中终止旧实例后运行新脚本；旧脚本可能仍能连接，但不包含本版的可靠性修复。"
                ])
            }

            section("连接不上时") {
                bullets([
                    "确认 REAPER 正在运行、桥接脚本已运行，且当前工程就是目标工程。",
                    "如果状态每秒在版本号之间跳动，说明旧实例还在运行：Action List 中选中 ReaperPrep → Terminate，再运行一次。",
                    "如果之前载入过多个同名脚本，先移除旧 action 再重新载入当前脚本。",
                    "若提示缺少 Mix 轨道，先检查左侧分组名与 REAPER 顶层轨道名是否完全一致，或在导入时确认自动新建。",
                    "便携版 REAPER 需要把资源目录映射到 ~/Library/Application Support/REAPER。"
                ])
            }

        }
    }

    private var importingContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("“素材整理”负责读取音频、显示波形、推断 Mix 分组并准备发送给 REAPER。素材按文件逐个分析，支持一次选择多个文件。")

            section("导入音频") {
                steps([
                    HelpStep(title: "选择文件", text: "点“导入音频”或空状态里的“选择音频文件”，在系统文件选择器中多选。也可以点文件夹图标递归导入整个文件夹，或把文件/文件夹从 Finder 拖到素材页。"),
                    HelpStep(title: "重复处理", text: "如果所选文件中已有同一路径的素材，会询问跳过重复、仍然全部导入或取消。跳过重复不会删除磁盘文件。"),
                    HelpStep(title: "等待分析", text: "应用会读取时长、采样率、声道、峰值波形和低/中/高频包络。导入过程中显示进度与当前文件名，可点“取消”保留已完成的文件。"),
                    HelpStep(title: "检查失败项", text: "无法读取的文件会计入失败数量；状态栏和素材检查会提示。先确认文件没有损坏或被其他程序独占。"),
                    HelpStep(title: "响度与真峰值", text: "检查器显示 BS.1770 综合响度（LUFS）与 4 倍过采样真峰值（dBTP）；真峰值接近 0 dBTP 时会进入素材检查提示。"),
                    HelpStep(title: "逐个或批量确认", text: "点击素材行查看检查器；用行首勾选框选择多条，顶部出现“批量设置分组”，可一次改到同一 Mix 或设为未分配。")
                ])
            }

            section("素材列表与控制") {
                keyValueRows([
                    ("行首勾选", "选择素材用于批量设置分组；不影响当前检查器选择。"),
                    ("播放按钮", "试听该素材；底部播放器同步显示波形和进度。"),
                    ("行主体", "选中素材，右侧检查器显示波形、时长、采样率、声道、声像和分组。"),
                    ("Mix 分组", "行尾菜单可直接改到任一分组，或设为“未分配”。"),
                    ("移除", "行尾 × 只从当前素材列表移除，不会删除磁盘文件。"),
                    ("批量删除", "勾选多条后点“删除所选”，二次确认后只从软件列表移除；不会删除磁盘文件，也不会改变 REAPER 工程。"),
                    ("搜索", "按文件名或当前分组名筛选。"),
                    ("左侧分组", "点击分组只显示该组素材；绿色表示 REAPER 当前存在同名顶层轨道。")
                ])
            }

            section("自动标签如何工作") {
                bullets([
                    "先匹配自定义“标签规则”，按规则顺序取第一条命中的关键词；关键词不区分大小写。",
                    "没有自定义规则时，从文件名识别类别关键词，例如 KICK/KIK/BD、SNARE/SNR、TOM、OH/OVERHEAD、ROOM、HH/RIDE/CRASH、GTR、VOC/VOX、BV、SYNTH、STRINGS、HORN 等。",
                    "在同类分组中，优先选择 REAPER 当前存在的分组，再看标准默认名和文件名/分组名的词元重合度。",
                    "手动改过的标签不会被分组增删、重命名或“重新自动识别”覆盖；只有自动标签会重新计算。",
                    "新增或删除标签规则会重新计算现有自动标签；手动标签保持不变。"
                ])
                keyValueRows([
                    ("鼓组", "KICK / KIK / BD / BDI；SNARE / SNR / RIM；TOM / FTOM；HH / HAT / RIDE / CRASH；OH / OVERHEAD；ROOM / AMB；DRUM / KIT；PERC / CONGA / SHAKER"),
                    ("贝斯", "BASS / BS / SUB / UPRIGHT / 808"),
                    ("吉他", "GTR / GUITAR / EG / STRAT / TELE；AGR / ACOUSTIC + GUITAR"),
                    ("键盘 / 钢琴", "KB / KEYS / ORGAN / RHODES / WURLI；PIANO / PNO"),
                    ("合成器 / 弦乐 / 管乐", "SYNTH / PAD / ARP / PLUCK；STRING / VIOLIN / CELLO；HORN / BRASS / SAX / FLUTE"),
                    ("人声", "VOC / VOX / VOCAL / LV；BV / BGV / BACKING / HARMONY / CHOIR"),
                    ("效果", "FX / SFX / RISER / SWEEP / IMPACT / WHOOSH / PLATE / DELAY / REVERB 等；命名效果返回优先于乐器关键词")
                ])
            }

            section("标签规则") {
                Text("在素材整理页点“标签规则”，输入文件名关键词并选择目标 Mix。规则按添加顺序匹配，先添加的优先。例如先加“ROOM → DR ROOM MIX”，再加“OH → OVERHEAD MIX”，则包含 ROOM 的文件不会被 OH 规则抢走。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                note("规则不是通配符", "规则只做“文件名包含关键词”的匹配；关键词越具体越好。规则只影响分组标签，不会修改文件名。", tone: .info)
            }

            section("标签分配记录") {
                bullets([
                    "素材页顶部的“分配记录”会保存导入后的单条、批量和自动分组变更，最多保留 300 条，并跨应用启动保留。",
                    "每条记录显示文件名、原 Mix → 新 Mix、时间、来源（手动/批量/自动）和变更原因。",
                    "可以按文件名、原/目标分组或备注搜索，并用“全部 / 手动 / 批量 / 自动”筛选。",
                    "点“定位”会把素材列表筛选到该文件名并选中素材；如果素材已不在当前列表中，定位按钮会禁用。",
                    "“清除记录…”只清除历史，不会改变当前素材标签或 REAPER 工程。"
                ])
                note("首次导入不写入记录", "首次导入时的自动初始标签不会写入历史，避免几十条初始记录淹没真正的手动变更；导入之后的重新分配都会记录。", tone: .info)
            }

            section("L/R 单声道配对") {
                bullets([
                    "识别 _L/_R、.L/.R、-L/-R 以及以空格分隔的 L/R 后缀。",
                    "配对前会忽略文件名开头的轨道序号，因此“12 OH_L / 13 OH_R”和“01OH L-glued / 02OH R-glued”都能配对。",
                    "配对后的两条单声道会以极左/极右声像导入；未配对的单声道默认居中，立体声保持立体声。",
                    "配对只在当前素材列表内进行；移除其中一条会解除配对。"
                ])
            }

            section("导入前素材检查") {
                Text("左侧底部“素材检查”会汇总需要人工确认的项目：采样率不统一、音频时长差异较大、疑似静音、峰值接近满刻度、疑似未配对 L/R，以及单声道/多声道混合。它不能替代试听，起点对齐、相位和录音削波仍建议逐条确认。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            section("发送到 REAPER") {
                steps([
                    HelpStep(title: "确认分组", text: "已分组素材会成为对应 Mix 总线的子轨道；未分配素材会追加到工程末尾并以文件名建轨。"),
                    HelpStep(title: "处理缺失总线", text: "如果目标 Mix 不在当前工程，应用会列出缺失项并请求确认；确认后由桥接在工程末尾新建总线。"),
                    HelpStep(title: "处理重名", text: "如果工程里存在多个同名目标轨道，应用会停止并提示先改名，避免导入到错误位置。"),
                    HelpStep(title: "提交并等待", text: "点“创建轨道并导入”。导入从工程时间 0 开始，全部文件通常作为一个 REAPER undo 批次；底部状态栏显示进度与当前文件。")
                ])
            }

            note("素材随工程保存", "应用工程会保存素材引用，退出后可用工程重新打开；如果还没有保存为工程，素材列表只存在于本次运行的记忆中。分组、标签规则、FX 预设和操作记录也会保留。", tone: .warning)

        }
    }

    private var groupsContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("左侧 Mix 分组是标签和导入目标的唯一来源。应用启动时带有一组推荐分组，并会自动识别 REAPER 当前工程里的顶层 Mix 总线。")

            section("推荐命名") {
                Text("为了获得最高自动识别率，建议一个类别只保留一条总线，并使用下列名称：")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                keyValueRows([
                    ("鼓组", "KICK MIX · SNARE MIX · TOM MIX · CYMBAL MIX · OVERHEAD MIX · DR ROOM MIX · DRUM MIX · PERC MIX"),
                    ("鼓效果", "DRUM FX（顶层轨道，名称完全一致）"),
                    ("低频与吉他", "BASS MIX · GTR MIX · AGR MIX"),
                    ("键盘与合成器", "KB MIX · ACOUSTIC PIANO MIX · SYNTH MIX"),
                    ("管弦", "STRING MIX · HORN MIX"),
                    ("人声", "VOC MIX · BV MIX"),
                    ("效果返回", "FXS MIX")
                ])
            }

            section("自动识别规则") {
                bullets([
                    "REAPER 中任意顶层轨道，只要名称以“ MIX”结尾，或名称正好是“DRUM FX”，就会被自动加入左侧分组。",
                    "绿色表示该分组当前在 REAPER 中存在；普通颜色表示应用里有这个分组，但当前工程没有对应顶层轨道。",
                    "识别只作用于顶层轨道；子轨道不会作为新的 Mix 分组。",
                    "同一类别建议只保留一条总线；多个不同名字的总线会让自动标签和导入目标变得不确定。",
                    "新增、删除、重命名或自动检测到分组后，自动标签会重新计算；手动改过的标签不会被覆盖。"
                ])
            }

            section("管理分组") {
                steps([
                    HelpStep(title: "打开管理", text: "在“分组”标题右侧点“管理”。"),
                    HelpStep(title: "批量新增", text: "输入框支持逗号或换行分隔，例如“STRINGS MIX, PERC MIX, DRUM MIX”，一次添加多个。名称应以“ MIX”结尾（DRUM FX 除外）。"),
                    HelpStep(title: "重命名", text: "在行内点名称直接编辑。重命名会改变 REAPER 导入目标名，但保留内部稳定 ID，已有标签和规则会继续跟随。"),
                    HelpStep(title: "删除", text: "可用行尾垃圾桶删除单个，或勾选多行后“删除选中”。这不会删除 REAPER 工程里的轨道；相关素材会变为未分配，自动标签会重新匹配。"),
                    HelpStep(title: "恢复被删除的名称", text: "删除过的名称会被记住，自动识别不会立刻把它加回来；再次手动添加同名分组会解除这个抑制。")
                ])
            }

            section("模板与重新识别") {
                bullets([
                    "“读取 RPP 分组…”读取一个 .rpp 文件里的 Mix 轨道名，并合并到当前分组列表；不会替换已有分组或自定义名称。",
                    "模板只用于补充分组，不会打开或修改那个工程。",
                    "“重新自动识别”按当前分组和规则重算所有自动标签，适合在大量改名或增删分组后使用。",
                    "手动标签永远优先，重新识别不会改动它们。"
                ])
            }

            note("绿色不是“已启用”", "绿色只说明 REAPER 当前工程里找到了同名顶层轨道。导入前仍需确认轨道名称、层级和路由是否符合预期。", tone: .info)

            note("重名会导致导入停止", "同一个 Mix 名称在工程中出现多条时，应用无法安全决定导入目标，会要求先改名。请保持每个 Mix 名称在顶层唯一。", tone: .warning)

        }
    }

    private var tracksContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("“轨道管理”读取 REAPER 当前工程的轨道层级、通道数、FX 数量、颜色和直接输出。所有更改通过 REAPER GUID 定位轨道，即使轨道重名也不会改错对象。")

            section("界面与同步") {
                bullets([
                    "顶部搜索框按轨道名、路由文本或插件名筛选；只影响显示，不改变选择。",
                    "“刷新”立即重新读取连接状态；“操作记录”查看本应用最近提交的批次。",
                    "轨道列表显示层级、通道数、FX 数量、直接输出摘要和颜色；MASTER 总线固定在列表顶部，不随轨道滚动，也不参与勾选、搜索或批量操作。",
                    "点击 MASTER 总线行展开/收起 MASTER FX 检查器；面板固定在轨道列表上方，不随轨道滚动。MASTER 的行和面板不改变已勾选轨道或聚焦轨道，也不参与搜索与文件夹折叠。",
                    "MASTER 行显示 MASTER 的 FX 数量，以及直达 MASTER 的顶层轨道数量；子轨道发往父级文件夹的输出不计入“直达 MASTER”。",
                    "父级文件夹使用青绿色底色、文件夹图标和折叠箭头。点击箭头折叠或展开全部子级轨道；折叠后已勾选的隐藏轨道仍参与批量操作。搜索时临时显示全部匹配轨道并禁用折叠按钮，清除搜索后恢复原来的折叠状态。",
                    "点击轨道主体展开/收起 FX 链；点击“改名”进入行内编辑。",
                    "连接后名称、FX、颜色和路由约每秒同步。"
                ])
            }

            section("单轨改名与改色") {
                bullets([
                    "改名：点行内“改名”，输入后按 Return 或点“保存”；空名称会被拒绝。",
                    "改色：点行尾颜色按钮打开调色板，可选 54 种带固定编号的预设颜色、常用置顶颜色、本次已用颜色或自定义 RGB，也可以恢复 REAPER 默认颜色。",
                    "预设色号 01–54 固定；常用 14 色和本次运行最近 12 个已用颜色固定在面板顶部，历史颜色不持久化。当前轨道颜色相同时会高亮对应色块。",
                    "颜色只改变 REAPER 轨道颜色，不影响音频或路由。"
                ])
            }

            section("批量命名") {
                Text("勾选多条轨道后，顶部出现“批量命名”。按 REAPER 工程中的轨道顺序应用，提交前会显示前四条预览。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                keyValueRows([
                    ("添加前缀", "在每条原名前加同一段文字。"),
                    ("添加后缀", "在每条原名后加同一段文字。"),
                    ("查找替换", "不区分大小写地替换名称中的指定文字；查找为空时不改变名称。"),
                    ("序号命名", "使用指定前缀 + 所选编号样式生成新名称（不保留原名），起始序号可调。"),
                    ("顺序前缀", "保留原名称，按所选轨道顺序在名称开头加编号；可设置编号前的前缀文字。"),
                    ("统一名称", "所有所选轨道改为同一个名称；允许重名，REAPER 通过 GUID 区分轨道。")
                ])
                Text("编号样式支持阿拉伯数字（01 或 1）和罗马数字（大写 I 或小写 i）；编号超过 3999 时回退为阿拉伯数字。名称支持中文、英文、阿拉伯数字、罗马数字等 REAPER 支持的字符。预览按“原名称 / 新名称”两列对齐，过长名称末尾省略。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("起始序号必须是 1–9999 的整数，最后一条生成的编号也不能超过 9999；空替换、空统一名称或整批名称都没有变化时，应用按钮会禁用并显示原因。提交被 REAPER 拒绝时，面板保持打开并显示错误，便于修改后重试。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            section("批量改色") {
                Text("勾选轨道后点“批量改色”，选择 54 种带编号的预设颜色、常用置顶颜色、本次已用颜色或自定义 RGB 后一次应用；也可以恢复默认颜色。面板顶部固定显示常用 14 色和本次运行最近 12 个已用颜色，历史仅保存在内存中；当前目标颜色相同时会高亮对应色块。批量操作是一条 REAPER undo。应用被 REAPER 拒绝时，面板保持打开并显示错误；只有成功应用后才写入“本次已用”历史。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            section("MASTER 总线") {
                bullets([
                    "点击顶部 MASTER 总线行展开固定面板；面板列出 MASTER 的 FX 链，可逐项旁通/启用、上下移动、拖动排序或移除。",
                    "面板菜单可保存、应用或经确认删除 MASTER FX 预设，把 MASTER 链追加到已勾选轨道，全部旁通/启用，或经确认移除全部 MASTER FX；整批作为一次 REAPER undo。删除预设只移除预设记录，不会改动当前 MASTER 的 FX 链。",
                    "MASTER 面板展开时，右侧插件库会显示“插入到 MASTER”，使用当前选中的插件显式插入 MASTER；原有“插入到所选轨道/当前轨道”仍按轨道目标工作。",
                    "MASTER 面板只管理 FX，不提供主推子、静音、独奏、电平表、监听、硬件输出或 MASTER 改名/改色；这些请在 REAPER 中操作。"
                ])
            }

            section("插件与 FX 链") {
                steps([
                    HelpStep(title: "选择轨道", text: "勾选轨道可批量插入插件；未勾选时点击轨道主体展开 FX 链，右侧插件库会以当前轨道为插入目标。"),
                    HelpStep(title: "搜索插件", text: "搜索名称、标识、厂商或插件类型；支持 VST3 / VST / AU / JS / CLAP / DX / 乐器 / 效果等类型关键词。"),
                    HelpStep(title: "筛选厂商", text: "格式选项是第一次筛选；下方厂商下拉是第二次筛选，只列出当前格式实际存在的厂商。切换格式时厂商会重置为全部厂商，避免旧筛选隐藏其他插件。"),
                    HelpStep(title: "收藏与最近", text: "插件行右侧星标可收藏；搜索框右侧的星标只看收藏，时钟只看最近使用。插入插件后会自动记录最近使用，最多 20 个。"),
                    HelpStep(title: "插入插件", text: "选中插件后点“插入到所选轨道”或“插入到当前轨道”；有勾选轨道时插入到所有已选轨道的 FX 链末尾，整批作为一次 REAPER 撤销；未勾选时使用当前展开轨道。MASTER 面板展开时还可用独立的“插入到 MASTER”按钮。"),
                    HelpStep(title: "调整顺序", text: "展开 FX 链后拖动插件行，或用每行的 ↑ ↓ 按钮调整顺序。"),
                    HelpStep(title: "FX 预设", text: "轨道 FX 菜单和 MASTER FX 菜单都可保存当前链的插件顺序；之后可追加到对应轨道或 MASTER，或经确认删除预设。删除只移除预设，不会改动当前轨道或 MASTER 的 FX 链。"),
                    HelpStep(title: "复制/旁通/移除", text: "轨道 FX 菜单可把当前链复制到所选轨道、旁通/启用所选轨道全部 FX，或经确认移除全部 FX；MASTER 菜单提供同样的 MASTER 操作，并可把 MASTER 链复制到所选轨道。每个 FX 行有电源和移除按钮；整批操作可作为一次 REAPER 撤销。"),
                    HelpStep(title: "同步选中", text: "轨道管理工具条的“同步选中”会把应用聚焦轨道与 REAPER 选中轨道双向同步；REAPER 中选中的轨道会在行内标记。"),
                    HelpStep(title: "新建/删除轨道", text: "工具条“新建轨道”会在工程末尾追加空轨道。勾选轨道后在“轨道操作”菜单删除；文件夹父轨道需先取消文件夹，删除会同时移除轨道及其中的媒体项，整批可撤销。"),
                    HelpStep(title: "文件夹结构", text: "“轨道操作”可把同一文件夹层级中连续的叶轨道包进一个新文件夹，顶层和嵌套层级都适用，也可取消所选文件夹父轨道。创建后的文件夹自动展开，可用行内折叠箭头折叠/展开；更复杂的移动或重排仍请在 REAPER 时间线中完成。"),
                    HelpStep(title: "撤销/重做", text: "操作记录底部显示 REAPER 下一步可撤销/重做的操作名称、撤销栈项数和状态，并提供撤销、重做与手动刷新按钮；它们操作的是 REAPER 全局撤销栈。")
                ])
            }

            note("插件参数不在本页", "这里管理插件插入、旁通、移除、复制与顺序；不提供插件参数或预设内部编辑，这些仍请在 REAPER 的 FX 窗口中操作。", tone: .info)

            section("操作记录与撤销") {
                bullets([
                    "“操作记录”列出本应用提交的批次标题、时间与涉及轨道，并显示 REAPER 下一步可撤销/重做的操作名称、撤销栈项数和状态；“刷新状态”会立即重新读取。",
                    "撤销与重做按钮调用 REAPER 全局撤销栈，而不是应用自己的历史；执行前会显示下一步操作名称，使用前确认最近一步确实来自本应用。",
                    "插入/移除/旁通插件、移动 FX、改名、改色、轨道增删、文件夹调整和路由变更都会作为一次 undo；MASTER FX 操作以“MASTER · 操作”记录在同一列表中。"
                ])
            }

        }
    }

    private var routingContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("路由地图以 REAPER 轨道发送为单位工作：把一条或多条来源轨道连接到目标总线。它不修改硬件输出、发送增益、声像、MIDI 或通道映射，这些参数仍由 REAPER 原生路由窗口管理。")

            section("两种查看方式") {
                keyValueRows([
                    ("轨道与插件", "查看轨道层级、FX 和颜色，适合单轨整理。"),
                    ("路由地图", "左侧勾选来源，右侧点击目标建立/移除发送，适合批量路由。"),
                    ("ROUTE 按钮", "每行右侧显示分支图标、ROUTE 与 ↑发送 / ↓接收 数量；有显式路由时蓝色填充，无显式路由时为灰色虚线描边，并显示基础输出状态。")
                ])
            }

            section("路由状态识别") {
                bullets([
                    "每条轨道右侧的 ROUTE ↑2 ↓0 表示显式发送 2 条、接收 0 条；接收数来自其他轨道对本轨的发送。",
                    "有显式发送或接收时按钮为蓝色填充并带分支图标，行底色有极淡蓝色提示；无显式路由时按钮为灰色虚线描边。",
                    "没有显式路由时，行尾显示“仅MASTER”“仅父级”或“无输出”，用于区分基础输出与完全无输出。",
                    "顶部汇总显示有路由、仅基础输出和无输出的轨道数量；可按“全部 / 有路由 / 无路由”筛选，不匹配的轨道只淡化、不隐藏，保留文件夹层级。"
                ])
            }

            section("批量路由") {
                steps([
                    HelpStep(title: "勾选来源", text: "在左侧轨道行首勾选一条或多条来源；顶部方框可全选/取消，清除按钮取消选择。"),
                    HelpStep(title: "看右侧状态", text: "未勾选时右侧编辑当前轨道；勾选后右侧显示所选来源的聚合状态。"),
                    HelpStep(title: "点击目标", text: "目标行显示“添加 / 补齐 / 已连接”。没有连接时点一下为全部适用来源建立发送；部分连接时点一下补齐缺失；全部连接时再点一下断开全部。"),
                    HelpStep(title: "MASTER/父级", text: "MASTER 行同样按所选来源聚合：全部开启时点一下关闭，部分开启时点一下补齐。")
                ])
                bullets([
                    "一条来源 × 多个目标 = 一对多",
                    "多条来源 × 一个目标 = 多对一",
                    "多条来源 × 多个目标 = 多对多"
                ])
            }

            section("ROUTE 详情窗口") {
                bullets([
                    "标题显示轨道序号、名称、通道数、FX 数、发送数和接收数。",
                    "MASTER/父级行可开启或关闭该轨道的 B_MAINSEND。",
                    "“发送”列列出本轨发往的目标，可逐条删除；顶部“添加发送…”列出其他轨道，已连接和会形成循环的目标会禁用。",
                    "“接收”列列出所有发送到本轨的来源，可逐条删除；顶部“添加接收…”选择一个来源，建立“来源 → 本轨”的发送。",
                    "选中多条轨道时，可用“清空所选发送…”一次移除这些来源的全部显式发送；MASTER/父级基础输出和接收关系保持不变，执行前会确认，整批是一条 REAPER undo。",
                    "所有增删即时提交，等待 REAPER 更新时按钮禁用；一次增删是一条 REAPER undo。"
                ])
            }

            section("安全规则") {
                bullets([
                    "自身路由会被跳过。",
                    "已存在的连接会被跳过，不会重复建立。",
                    "会形成循环的目标会被禁用或跳过；批量操作会按当前图为整批检查，例如 A→B 与 B→A 同时选择也只保留一条。",
                    "目标轨道使用 GUID 定位，同名轨道也能区分；目标不存在、自路由或循环会在路由检查中提示。",
                    "子轨道的 B_MAINSEND 指向父级文件夹，因此 MASTER 行在子轨道上会显示为 MASTER/父级。"
                ])
            }

            section("路由检查") {
                Text("路由地图右上角显示轨道数与检查项。应用会提示：目标已不存在、存在自路由、没有直接输出目标、检测到循环路由。先处理这些提示，再做批量导入或路由整理。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            note("一次点击的范围", "右侧一次点击会作用于所有已勾选来源。若只想改一条轨道，先点“清除”取消多选，或只勾选这一条。", tone: .tip)

            note("ROUTE 窗口不显示全部参数", "当前桥接只提供发送目标关系，不读取发送增益、声像、MIDI、通道映射和硬件输出；需要调整这些参数时请使用 REAPER 原生 I/O 窗口。", tone: .info)

        }
    }

    private var playbackContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("试听在应用内完成，使用当前选中的素材和系统输出设备。它不会控制 REAPER 的走带，也不会写入或修改音频文件。")

            section("底部播放器") {
                keyValueRows([
                    ("播放 / 暂停", "圆形按钮或空格键；空格键在搜索框输入时不会触发。"),
                    ("停止", "停止播放并把试听位置归零。"),
                    ("波形", "点击波形任意位置会跳转并开始播放。"),
                    ("进度滑杆", "拖动定位；松开后从新位置播放。"),
                    ("时间", "显示当前时间 / 素材总时长。"),
                    ("预览增益", "峰值归一化在音频图中完成，最多 +24 dB，不生成归一化副本。"),
                    ("输出设备", "菜单选择系统音频输出设备，可点“刷新输出设备”。"),
                    ("试听音量", "独立于 REAPER 的监听音量。")
                ])
            }

            section("试听建议") {
                bullets([
                    "先确认分轨起点是否一致；时长差异大时，素材检查会提示。",
                    "单声道 L/R 配对后会以极左/极右试听；未配对单声道居中。",
                    "波形颜色用于区分低频、中频和高频能量，不能替代电平表。",
                    "试听输出设备与 REAPER 的监听设备可以不同，切换前确认不会误判。"
                ])
            }

            note("峰值归一化只影响试听", "预览增益只作用于应用内播放链路，不会改变导出或 REAPER 工程中的音频。", tone: .info)

        }
    }

    private var safetyContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("本应用把危险操作尽量收束为“一次提交、一次撤销”，但 REAPER 的撤销栈是全局的，仍需在提交前确认目标工程和操作范围。")

            section("撤销边界") {
                bullets([
                    "导入、批量命名、批量改色、插件插入/排序、路由增删都通过桥接提交，并按批次形成一个 REAPER undo。",
                    "应用内“撤销 REAPER 最近操作…”调用的是 REAPER 全局 undo，不是应用私有历史；使用前确认最近一步来源。素材页顶部和“编辑”菜单中的“撤销应用操作”只处理应用私有历史。",
                    "操作记录只保存本应用提交批次的标题、时间和涉及轨道，并显示 REAPER 下一步撤销/重做操作名；它不是完整的 REAPER 撤销浏览器。",
                    "如果中途取消应用内音频分析，已完成的素材会保留，已发送给 REAPER 的批次不会自动回滚。",
                    "素材页顶部的撤销/重做只处理应用本地操作：批量删除、标签修改、分组增删改名和标签规则；不调用 REAPER，也不会删除磁盘文件。",
                    "打开工程可以取消；缺失素材会保留为记录，可用“重新定位…”按文件名递归查找并恢复。"
                ])
            }

            section("提交前检查") {
                bullets([
                    "确认 REAPER 当前活动工程就是目标工程。",
                    "确认目标 Mix 名称唯一且为顶层轨道；重名会让导入停止。",
                    "确认缺少的 Mix 是否允许自动新建；新建的总线会追加在工程末尾。",
                    "大批量操作前先用少量素材验证标签、声像和路由。",
                    "重要工程先保存一次 REAPER 工程。"
                ])
            }

            section("数据保存在哪里") {
                keyValueRows([
                    ("分组与抑制名单", "UserDefaults：MixxTools.mixGroups / MixxTools.suppressedMixGroups"),
                    ("标签规则", "UserDefaults：MixxTools.audioTagRules"),
                    ("FX 预设", "UserDefaults：MixxTools.fxChainPresets"),
                    ("操作记录", "UserDefaults：MixxTools.operationSnapshots"),
                    ("标签分配记录", "UserDefaults：MixxTools.tagAssignmentHistory"),
                    ("插件收藏与最近使用", "UserDefaults：MixxTools.favoritePlugins / MixxTools.recentPlugins"),
                    ("最近工程", "UserDefaults：MixxTools.recentProjects"),
                    ("应用工程 / 模板", "用户选择的 .mixxproj / .mixxtemplate 文件；只存引用和分组，不嵌入音频"),
                    ("工程备份", "~/Library/Application Support/MixxTools/Backups/，每个工程保留最近 10 份"),
                    ("恢复快照", "~/Library/Application Support/MixxTools/Recovery/recovery.mixxrecovery；正常退出后清理"),
                    ("素材列表", "保存为工程时写入引用；未保存工程时仅当前运行内存"),
                    ("桥接文件", "~/Library/Application Support/REAPER/ReaperPrep/")
                ])
                Text("应用本身不会复制音频文件，也不会生成归一化副本；是否把媒体复制到工程目录取决于 REAPER 的导入设置。素材与工程数据不会上传，所有分析、试听和文件队列都在本机完成。")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }

            section("恢复建议") {
                bullets([
                    "应用内误删除或误改标签：用素材页顶部撤销/重做；工程类的自动恢复可在重新启动时选择恢复。",
                    "素材列表消失：打开已保存的应用工程；未保存工程时重新导入文件。分组、规则和预设仍在。",
                    "源文件移动：打开工程后在缺失素材提示条点“重新定位…”，选择包含原文件的文件夹。",
                    "需要核对或交付清单：在素材页点“导出清单”，生成包含素材、缺失记录和 REAPER 轨道的 CSV。",
                    "误撤销：在 REAPER 中重做（Redo），或重新执行需要的操作。",
                    "桥接状态异常：终止旧 ReaperPrep 实例，重新运行脚本，再检查连接。",
                    "工程被改错：优先使用 REAPER 自己的 Undo/Redo 与工程备份；应用不维护工程快照。"
                ])
            }

            note("不要同时运行多个桥接实例", "多个实例会争用队列和状态文件，表现为状态跳动、操作无响应或重复执行。一个 REAPER 工程只保留一个运行中的 ReaperPrep 脚本。", tone: .warning)

        }
    }

    private var shortcutsContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("应用内快捷键保持精简，避免与 REAPER 的系统快捷键冲突。大多数操作通过界面按钮完成。")

            section("应用内快捷键") {
                shortcutRows([
                    ("Space", "播放 / 暂停当前选中素材（搜索框输入时不触发）。"),
                    ("⌥⌘Z", "撤销最近一次应用内操作（素材、标签、分组、规则），不调用 REAPER；文本输入框的 ⌘Z 仍用于撤销输入。"),
                    ("⇧⌥⌘Z", "重做最近一次被撤销的应用内操作。"),
                    ("⌘N", "新建应用工程。"),
                    ("⌘O", "打开 .mixxproj 应用工程。"),
                    ("⌘S", "保存当前应用工程；未命名时打开另存为面板。"),
                    ("⇧⌘S", "应用工程另存为。"),
                    ("⌥⌘S", "保存当前分组和标签规则为应用模板。"),
                    ("⌘I", "打开系统音频选择器，导入音频文件。"),
                    ("⇧⌘I", "选择文件夹，递归导入其中的音频文件。"),
                    ("Esc", "关闭当前使用指南、设置、规则或操作记录面板。"),
                    ("Return", "在轨道改名或输入框中确认提交。"),
                    ("点击波形", "跳转到点击位置并开始试听。")
                ])
            }

            section("界面提示") {
                bullets([
                    "悬停应用内按钮、菜单触发按钮、筛选器、滑块或输入框约 400ms 后显示工具提示；在同一区域移动到相邻控件时缩短到约 80ms。",
                    "提示通常包含标题、用途说明、快捷键和禁用原因；禁用原因同时作为 VoiceOver 辅助提示提供；点击、滚动、按键、切换窗口或应用失焦时会自动关闭。",
                    "macOS 系统确认对话框的按钮和下拉菜单项目由系统渲染，不显示自定义提示。开启系统“减少动态效果”时，自定义面板过渡和工具提示淡入淡出会停用。",
                ])
            }

            section("窗口与菜单栏") {
                bullets([
                    "顶部右侧的放大按钮、双击顶栏空白/应用图标/名称区域，或系统绿色按钮都可以放大/还原窗口。",
                    "窗口大小/位置会自动恢复；每次启动固定进入素材整理首页，不恢复上次工作区。",
                    "点击主窗口红色关闭按钮会询问“最小化应用 / 完全退出 / 取消”。",
                    "左键点击菜单栏波形图标，或从 Dock 恢复主窗口；右键或 Control-点击图标打开原生菜单。悬停图标会显示当前 REAPER 连接状态。",
                    "菜单栏菜单会显示当前工程与 REAPER 状态、保存/新建/打开工程、最多 5 个最近工程、REAPER 撤销/重做操作与刷新、工作区、外观、使用指南与退出；菜单在打开时按实时状态生成，外观跟随应用当前的深色/浅色设置。",
                    "需要安全确认的操作（有未保存更改、面板打开或工程正在导入/重定位）会禁用对应菜单项；新建、打开和另存为仍会先显示主窗口并走原有确认流程。",
                    "完全退出会关闭应用；如果有未保存的应用工程，会先询问保存/不保存/取消。REAPER 中的桥接脚本不会自动停止，需要在 Action List 中终止。"
                ])
            }

            section("REAPER / macOS 操作") {
                shortcutRows([
                    ("?", "在 REAPER 打开 Action List。"),
                    ("⌘⇧G", "在 macOS 文件选择窗口中跳转到路径，用于载入桥接脚本。"),
                    ("Terminate", "在 REAPER Action List 中停止旧桥接实例。")
                ])
                Text("Action List 的菜单名称会随 REAPER 版本略有差异，例如 New action… → Load ReaScript… 或 ReaScript: Load…。")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }

            section("常见问题") {
                faqItem("显示“连接 REAPER”或一直未连接", "确认 REAPER 正在运行、桥接脚本已在 Action List 中运行、当前工程是目标工程。若脚本刚更新，先 Terminate 旧实例再运行一次。")
                faqItem("状态在版本号之间每秒跳动", "这是旧桥接实例仍在运行。到 REAPER Action List 中选中 ReaperPrep，点 Terminate，然后只运行一次新脚本。")
                faqItem("提示桥接脚本需重启", "应用检测到桥接协议不匹配或旧实例未退出。重新安装/更新脚本，终止旧实例，再运行新脚本并检查连接。")
                faqItem("导入时提示缺少 Mix 轨道", "确认左侧分组名称与 REAPER 顶层轨道名完全一致。也可以在确认对话框里允许自动新建；新总线会追加到工程末尾。")
                faqItem("提示目标轨道重名", "同一个 Mix 名称在工程里出现了多条。先给目标轨道改名，保证每个 Mix 名称在顶层唯一，再重新导入。")
                faqItem("素材自动分组不正确", "检查文件名是否包含类别关键词；在“标签规则”里补充更具体的关键词；或直接手动设置分组。手动标签不会被自动识别覆盖。")
                faqItem("分错 Mix 后怎么找回来？", "打开素材页顶部的“分配记录”，按文件名或原/目标 Mix 搜索，点“定位”回到该素材；记录跨启动保留。")
                faqItem("应用工程会保存音频吗？", "不会嵌入音频，只保存文件路径、标签、分组、标签规则和分配记录。打开工程时会重新读取并分析源文件；源文件移动或删除后会提示失败。")
                faqItem("应用工程/模板会影响 REAPER 吗？", "不会。新建、打开、保存工程和保存模板都只作用于 Mixx Tools 自身；REAPER 工程只有在你使用导入、轨道操作或路由按钮时才会被修改。")
                faqItem("L/R 文件没有配对", "确认文件名以 _L/_R、.L/.R、-L/-R 或空格分隔的 L/R 结尾；开头轨道序号会被忽略。仍不匹配时可在导入前手动设置分组和声像。")
                faqItem("有文件导入失败", "确认文件未损坏、未被其他程序占用，且格式可被 macOS 解码。状态栏会显示失败数量；重新导入剩余文件即可。")
                faqItem("发送到 REAPER 后一直没有进度", "确认桥接正在运行且没有旧实例；检查 REAPER 是否弹出了需要确认的对话框。若队列文件仍存在，等待当前批次结束后再试。")
                faqItem("路由点击没有添加", "目标可能与来源相同、已经连接，或会形成循环。右侧行会显示“已连接/循环”，批量操作会自动跳过这些组合。")
                faqItem("ROUTE 窗口为什么没有增益、声像、MIDI", "当前桥接只提供发送目标关系，不读取发送参数、通道映射和硬件输出。请在 REAPER 原生 I/O 窗口调整这些参数。")
                faqItem("关闭应用后素材都没了", "素材列表和波形不持久化；分组、标签规则、FX 预设和操作记录会保留。重新打开应用后需要重新导入素材。")
                faqItem("撤销撤掉了别的操作", "撤销按钮使用 REAPER 全局撤销栈。请先确认最近一步是本应用提交的操作；误撤销可用 REAPER 的 Redo 恢复。")
                faqItem("macOS 提示无法打开应用", "当前包为 Apple Silicon、ad-hoc 签名且未公证。首次打开可在 Finder 中右键“打开”，或对应用执行一次 xattr -dr com.apple.quarantine。Intel Mac 无法运行当前构建。")
                faqItem("便携版 REAPER 连接不上", "应用当前假设默认资源目录 ~/Library/Application Support/REAPER。便携版需要把桥接目录映射到该默认位置。")
            }

        }
    }

    private var aboutContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            paragraph("Mixx Tools for Reaper 是一个面向混音前期整理的 macOS 工具，围绕 REAPER 模板把素材导入、分组、建轨、路由和基础轨道整理串成一条流程。")

            section("版本与环境") {
                keyValueRows([
                    ("当前文档", "使用指南 v\(version)"),
                    ("系统要求", "macOS 14 或更新版本"),
                    ("处理器", "当前发布包为 Apple Silicon（arm64）"),
                    ("签名", "ad-hoc 签名，未公证；首次打开可能触发 Gatekeeper"),
                    ("桥接协议", "10"),
                    ("REAPER 资源目录", "~/Library/Application Support/REAPER")
                ])
            }

            section("设计原则") {
                bullets([
                    "本地优先：音频分析、试听和队列都在本机完成，不上传素材。",
                    "可回退：批量操作按一次 REAPER undo 提交。",
                    "不接管工程：不直接写 .RPP，所有更改通过运行中的桥接执行。",
                    "手动优先：手动标签不会被自动识别覆盖。"
                ])
            }

            section("许可") {
                Text("Mixx Tools for Reaper 由郁围YUV创作，永久免费、永不付费、无需授权。")
                    .font(.system(size: 12, weight: .medium))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Palette.accent.opacity(0.09)))
            }

            section("文档反馈") {
                Text("本指南随应用版本更新。若界面与文档不一致，以当前应用版本为准；连接与路由的实时状态以 REAPER 和状态栏提示为准。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

        }
    }

    private func relatedLinks(_ chapter: HelpChapter) -> some View {
        let links: [HelpChapter]
        switch chapter {
        case .quickStart: links = [.connection, .importing, .groups]
        case .connection: links = [.quickStart, .safety, .shortcuts]
        case .importing: links = [.groups, .playback, .safety]
        case .groups: links = [.importing, .tracks, .routing]
        case .tracks: links = [.routing, .safety, .groups]
        case .routing: links = [.tracks, .safety, .groups]
        case .playback: links = [.importing, .safety]
        case .safety: links = [.connection, .tracks, .shortcuts]
        case .shortcuts: links = [.connection, .safety, .about]
        case .about: links = [.quickStart, .shortcuts]
        }
        return VStack(alignment: .leading, spacing: 7) {
            Text("相关章节").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            HStack(spacing: 7) {
                ForEach(links) { link in
                    Button {
                        selectedChapter = link
                    } label: {
                        Text("\(link.number) \(link.title)")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .buttonStyle(.bordered).controlSize(.small)
                        .mixtooltip(title: "相关章节：\(link.title)", detail: "跳转到第 \(link.number) 章。")
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2).fill(Palette.accent).frame(width: 3, height: 14)
                Text(title).font(.system(size: 14, weight: .bold))
            }
            content()
        }
    }

    private func steps(_ items: [HelpStep]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .frame(width: 21, height: 21)
                        .background(Circle().fill(Palette.accent))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(step.title).font(.system(size: 12, weight: .semibold))
                        Text(step.text)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 9).fill(Palette.surface))
            }
        }
    }

    private func bullets(_ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(Palette.accent.opacity(0.72)).frame(width: 4, height: 4).padding(.top, 6)
                    Text(item)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func keyValueRows(_ rows: [(String, String)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .top, spacing: 12) {
                    Text(row.0)
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 140, alignment: .leading)
                    Text(row.1)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(index.isMultiple(of: 2) ? Palette.surface : Palette.surface.opacity(0.55))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func shortcutRows(_ rows: [(String, String)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .center, spacing: 12) {
                    Text(row.0)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Palette.sidebar))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Palette.separator, lineWidth: 1))
                        .frame(width: 70, alignment: .leading)
                    Text(row.1)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(index.isMultiple(of: 2) ? Palette.surface : Palette.surface.opacity(0.55))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func faqItem(_ question: String, _ answer: String) -> some View {
        DisclosureGroup {
            Text(answer)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
        } label: {
            Text(question).font(.system(size: 12, weight: .semibold))
        }
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 9).fill(Palette.surface))
    }

    private func note(_ title: String, _ text: String, tone: HelpTone) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: tone.icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tone.color)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 11, weight: .bold))
                Text(text)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 10).fill(tone.color.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(tone.color.opacity(0.22), lineWidth: 1))
    }
}

private struct HelpStep {
    let title: String
    let text: String
}

private enum HelpTone {
    case info, tip, warning, success

    var color: Color {
        switch self {
        case .info: return Palette.accent
        case .tip: return Palette.mint
        case .warning: return .orange
        case .success: return Palette.mint
        }
    }

    var icon: String {
        switch self {
        case .info: return "info.circle.fill"
        case .tip: return "lightbulb.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .success: return "checkmark.seal.fill"
        }
    }
}
