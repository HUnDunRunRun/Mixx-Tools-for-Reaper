import Foundation

enum StatusMenuReaperState: Equatable {
    case connected
    case needsRestart
    case notInstalled
    case disconnected
}

struct StatusMenuRecentProject: Equatable {
    var path: String
    var displayName: String
    var exists: Bool
}

struct StatusMenuSnapshot: Equatable {
    var isModelAvailable = true
    var appName = "Mixx Tools for Reaper"
    var version = ""
    var projectName = "未命名工程"
    var projectStateText = "尚未保存"
    var projectDirty = false
    var reaper: StatusMenuReaperState = .disconnected
    var reaperCanUndo = false
    var reaperCanRedo = false
    var reaperUndoDescription = ""
    var reaperRedoDescription = ""
    var isReaperOperationBusy = false
    var recentProjects: [StatusMenuRecentProject] = []
    var showTrackManager = false
    var darkMode = true
    var hasModalPanel = false
    var isProjectBusy = false
}

enum StatusMenuCommand: Equatable {
    case openMainWindow
    case saveProject
    case newProject
    case openProject
    case openRecentProject(String)
    case clearRecentProjects
    case saveProjectAs
    case openConnectionSetup
    case reaperUndo
    case reaperRedo
    case refreshReaperState
    case showHelp
    case selectWorkspace(trackManager: Bool)
    case selectAppearance(dark: Bool)
    case quit
}

struct StatusMenuShortcut: Equatable {
    var key: String
    var command = false
    var shift = false
    var option = false

    static let quit = StatusMenuShortcut(key: "q", command: true)
    static let save = StatusMenuShortcut(key: "s", command: true)
    static let saveAs = StatusMenuShortcut(key: "s", command: true, shift: true)
    static let newProject = StatusMenuShortcut(key: "n", command: true)
    static let openProject = StatusMenuShortcut(key: "o", command: true)
}

enum StatusMenuDot: Equatable {
    case none
    case green
    case orange
    case gray
}

struct StatusMenuMenuItem: Equatable {
    var title: String
    var command: StatusMenuCommand
    var isEnabled = true
    var isChecked = false
    var isPrimary = false
    var shortcut: StatusMenuShortcut?
    var tooltip: String?
}

indirect enum StatusMenuElement: Equatable {
    case header(title: String, version: String)
    case status(title: String, dot: StatusMenuDot)
    case label(String)
    case separator
    case item(StatusMenuMenuItem)
    case submenu(title: String, isEnabled: Bool, items: [StatusMenuElement])
}

enum StatusMenuContentBuilder {
    static let maxRecentProjects = 5

    static func build(from snapshot: StatusMenuSnapshot) -> [StatusMenuElement] {
        var elements: [StatusMenuElement] = [
            .header(title: snapshot.appName, version: snapshot.version)
        ]
        guard snapshot.isModelAvailable else {
            elements.append(.status(title: "正在启动…", dot: .none))
            elements.append(.separator)
            elements.append(.item(StatusMenuMenuItem(title: "打开主窗口", command: .openMainWindow, isPrimary: true)))
            elements.append(.separator)
            elements.append(.item(StatusMenuMenuItem(title: "退出 Mixx Tools for Reaper", command: .quit, shortcut: .quit)))
            return elements
        }

        let projectDot: StatusMenuDot = snapshot.projectDirty || snapshot.isProjectBusy ? .orange : .none
        elements.append(.status(
            title: "当前工程：\(snapshot.projectName) · \(snapshot.projectStateText)",
            dot: projectDot
        ))
        elements.append(.status(title: reaperStatusTitle(for: snapshot.reaper), dot: reaperDot(for: snapshot.reaper)))
        elements.append(.separator)
        elements.append(.item(StatusMenuMenuItem(title: "打开主窗口", command: .openMainWindow, isPrimary: true)))

        let projectActionsEnabled = !snapshot.hasModalPanel && !snapshot.isProjectBusy
        elements.append(.item(StatusMenuMenuItem(
            title: "保存工程",
            command: .saveProject,
            isEnabled: projectActionsEnabled && snapshot.projectDirty,
            shortcut: .save
        )))
        elements.append(.submenu(
            title: "工程",
            isEnabled: projectActionsEnabled,
            items: projectSubmenu(from: snapshot)
        ))
        elements.append(.separator)
        elements.append(.item(StatusMenuMenuItem(
            title: connectionActionTitle(for: snapshot.reaper),
            command: .openConnectionSetup,
            isEnabled: !snapshot.hasModalPanel
        )))
        elements.append(.submenu(
            title: "REAPER 操作",
            isEnabled: !snapshot.hasModalPanel,
            items: reaperOperationSubmenu(from: snapshot)
        ))
        elements.append(.submenu(title: "工作区", isEnabled: true, items: [
            .item(StatusMenuMenuItem(
                title: "素材整理",
                command: .selectWorkspace(trackManager: false),
                isChecked: !snapshot.showTrackManager
            )),
            .item(StatusMenuMenuItem(
                title: "轨道管理",
                command: .selectWorkspace(trackManager: true),
                isChecked: snapshot.showTrackManager
            ))
        ]))
        elements.append(.submenu(title: "外观", isEnabled: true, items: [
            .item(StatusMenuMenuItem(
                title: "深色",
                command: .selectAppearance(dark: true),
                isChecked: snapshot.darkMode
            )),
            .item(StatusMenuMenuItem(
                title: "浅色",
                command: .selectAppearance(dark: false),
                isChecked: !snapshot.darkMode
            ))
        ]))
        elements.append(.separator)
        elements.append(.item(StatusMenuMenuItem(
            title: "使用指南",
            command: .showHelp,
            isEnabled: !snapshot.hasModalPanel
        )))
        elements.append(.separator)
        elements.append(.item(StatusMenuMenuItem(
            title: "退出 Mixx Tools for Reaper",
            command: .quit,
            shortcut: .quit
        )))
        return elements
    }

    static func reaperStatusTitle(for state: StatusMenuReaperState) -> String {
        switch state {
        case .connected:
            return "REAPER · 已连接"
        case .needsRestart:
            return "REAPER · 桥接脚本需重启"
        case .notInstalled:
            return "REAPER · 未安装桥接脚本"
        case .disconnected:
            return "REAPER · 未连接"
        }
    }

    static func reaperDot(for state: StatusMenuReaperState) -> StatusMenuDot {
        switch state {
        case .connected:
            return .green
        case .needsRestart, .disconnected:
            return .orange
        case .notInstalled:
            return .gray
        }
    }

    static func connectionActionTitle(for state: StatusMenuReaperState) -> String {
        switch state {
        case .connected:
            return "REAPER 连接设置…"
        case .needsRestart:
            return "更新桥接脚本…"
        case .notInstalled:
            return "安装桥接脚本…"
        case .disconnected:
            return "连接设置…"
        }
    }

    static let undoFallbackName = "最近的 REAPER 操作"
    static let redoFallbackName = "下一步 REAPER 操作"

    static func reaperOperationTitle(prefix: String, description: String, fallback: String) -> String {
        let name = reaperOperationName(description, fallback: fallback)
        let text = "\(prefix)：\(name)"
        guard text.count > 36 else { return text }
        return String(text.prefix(35)) + "…"
    }

    static func reaperOperationName(_ description: String, fallback: String) -> String {
        let cleaned = description
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return cleaned.isEmpty ? fallback : cleaned
    }

    private static func reaperOperationSubmenu(from snapshot: StatusMenuSnapshot) -> [StatusMenuElement] {
        let operationsEnabled = snapshot.reaper == .connected
            && !snapshot.hasModalPanel
            && !snapshot.isReaperOperationBusy
        let undoEnabled = operationsEnabled && snapshot.reaperCanUndo
        let redoEnabled = operationsEnabled && snapshot.reaperCanRedo
        let undoName = reaperOperationName(snapshot.reaperUndoDescription, fallback: undoFallbackName)
        let redoName = reaperOperationName(snapshot.reaperRedoDescription, fallback: redoFallbackName)
        let undoTooltip = undoEnabled
            ? undoName
            : (snapshot.reaper != .connected ? "REAPER 未连接，无法执行撤销。" : "REAPER 当前没有可撤销的操作。")
        let redoTooltip = redoEnabled
            ? redoName
            : (snapshot.reaper != .connected ? "REAPER 未连接，无法执行重做。" : "REAPER 当前没有可重做的操作。")
        return [
            .item(StatusMenuMenuItem(
                title: reaperOperationTitle(prefix: "撤销", description: snapshot.reaperUndoDescription, fallback: undoFallbackName),
                command: .reaperUndo,
                isEnabled: undoEnabled,
                tooltip: undoTooltip
            )),
            .item(StatusMenuMenuItem(
                title: reaperOperationTitle(prefix: "重做", description: snapshot.reaperRedoDescription, fallback: redoFallbackName),
                command: .reaperRedo,
                isEnabled: redoEnabled,
                tooltip: redoTooltip
            )),
            .separator,
            .item(StatusMenuMenuItem(
                title: "刷新 REAPER 状态",
                command: .refreshReaperState,
                isEnabled: !snapshot.hasModalPanel,
                tooltip: "重新读取 REAPER 连接、撤销和重做状态。"
            ))
        ]
    }

    private static func projectSubmenu(from snapshot: StatusMenuSnapshot) -> [StatusMenuElement] {
        var items: [StatusMenuElement] = [
            .item(StatusMenuMenuItem(
                title: "新建工程",
                command: .newProject,
                shortcut: .newProject
            )),
            .item(StatusMenuMenuItem(
                title: "打开工程…",
                command: .openProject,
                shortcut: .openProject
            )),
            .separator
        ]

        let recents = Array(snapshot.recentProjects.prefix(maxRecentProjects))
        if recents.isEmpty {
            items.append(.label("暂无最近工程"))
        } else {
            items.append(.label("最近工程"))
            for entry in recents {
                let title = entry.exists ? entry.displayName : "\(entry.displayName)（文件不存在）"
                items.append(.item(StatusMenuMenuItem(
                    title: title,
                    command: .openRecentProject(entry.path),
                    isEnabled: entry.exists
                )))
            }
        }
        items.append(.separator)
        items.append(.item(StatusMenuMenuItem(
            title: "工程另存为…",
            command: .saveProjectAs,
            shortcut: .saveAs
        )))
        items.append(.item(StatusMenuMenuItem(
            title: "清除最近工程",
            command: .clearRecentProjects,
            isEnabled: !recents.isEmpty
        )))
        return items
    }
}
