import SwiftUI
import AppKit
import Combine

@MainActor
final class ReaperPrepAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    private weak var mainWindow: NSWindow?
    let sessionModel = SessionModel()
    let uiState = AppUIState()
    private var allowWindowClose = false
    private var isPresentingStatusMenu = false
    private var windowObserver: NSObjectProtocol?
    private var resizeObserver: NSObjectProtocol?
    private var resizeWorkItem: DispatchWorkItem?
    private var statusSubscriptions = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let iconPath = Bundle.main.path(forResource: "AppIcon", ofType: "icns"),
           let icon = NSImage(contentsOfFile: iconPath) {
            NSApp.applicationIconImage = icon
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Mixx Tools for Reaper")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Mixx Tools for Reaper · 左键打开，右键菜单"
            button.setAccessibilityLabel("Mixx Tools for Reaper")
            button.setAccessibilityHelp("左键打开主窗口，右键或按住 Control 点击打开菜单。")
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            _ = button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        statusItem = item
        observeReaperStateForStatusItem()
        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let window = notification.object as? NSWindow else { return }
            MainActor.assumeIsolated {
                self?.registerMainWindow(window)
            }
        }
        for window in NSApp.windows { registerMainWindow(window) }
        NSApp.activate(ignoringOtherApps: true)
    }

    private func observeReaperStateForStatusItem() {
        sessionModel.$reaperReady
            .combineLatest(sessionModel.$bridgeNeedsRestart, sessionModel.$bridgeInstalled)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.updateStatusItemPresentation()
                }
            }
            .store(in: &statusSubscriptions)
    }

    private func updateStatusItemPresentation() {
        guard let button = statusItem?.button else { return }
        let state = reaperMenuState(for: sessionModel)
        let stateText: String
        switch state {
        case .connected: stateText = "REAPER 已连接"
        case .needsRestart: stateText = "桥接脚本需重启"
        case .notInstalled: stateText = "未安装桥接脚本"
        case .disconnected: stateText = "REAPER 未连接"
        }
        button.toolTip = "Mixx Tools for Reaper · \(stateText) · 左键打开主窗口，右键菜单"
        button.setAccessibilityHelp("\(stateText)。左键打开主窗口，右键或按住 Control 点击打开菜单。")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        openLaunchFile(url, with: sessionModel)
    }

    private func openLaunchFile(_ url: URL, with model: SessionModel) {
        switch url.pathExtension.lowercased() {
        case AppProjectFile.projectExtension:
            model.openProject(at: url)
        case AppProjectFile.templateExtension:
            model.newProjectFromTemplate(at: url)
        default:
            break
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        sessionModel.clearRecoveryForCleanExit()
        if let windowObserver { NotificationCenter.default.removeObserver(windowObserver) }
        if let resizeObserver { NotificationCenter.default.removeObserver(resizeObserver) }
        resizeWorkItem?.cancel()
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard sessionModel.projectDirty else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "当前工程有未保存的更改"
        alert.informativeText = "退出前要保存工程吗？"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "保存并退出")
        alert.addButton(withTitle: "不保存退出")
        alert.addButton(withTitle: "取消")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            if sessionModel.saveProject() { return .terminateNow }
            allowWindowClose = false
            return .terminateCancel
        case .alertSecondButtonReturn:
            return .terminateNow
        default:
            allowWindowClose = false
            return .terminateCancel
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if allowWindowClose { return true }
        guard sender === mainWindow else { return true }

        let alert = NSAlert()
        alert.messageText = "如何关闭 Mixx Tools for Reaper？"
        alert.informativeText = "最小化会保留菜单栏图标，之后可从菜单栏或 Dock 恢复。完全退出会关闭应用并移除菜单栏图标。"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "最小化应用")
        alert.addButton(withTitle: "完全退出")
        alert.addButton(withTitle: "取消")

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            sender.miniaturize(nil)
        case .alertSecondButtonReturn:
            allowWindowClose = true
            NSApp.terminate(nil)
        default:
            break
        }
        return false
    }

    private func registerMainWindow(_ window: NSWindow) {
        guard window.styleMask.contains(.titled), window.frame.width >= 1100 else { return }
        let isNewMainWindow = mainWindow !== window
        mainWindow = window
        window.delegate = self
        if isNewMainWindow {
            window.setFrameAutosaveName("MixxToolsMainWindow")
            if let resizeObserver { NotificationCenter.default.removeObserver(resizeObserver) }
            resizeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification,
                object: window,
                queue: .main
            ) { [weak self, weak window] _ in
                MainActor.assumeIsolated {
                    self?.scheduleWindowRedraw(window)
                }
            }
        }
        configureWindowSurface(window)
    }

    private func configureWindowSurface(_ window: NSWindow) {
        window.isOpaque = true
        window.backgroundColor = .windowBackgroundColor
        window.animationBehavior = .documentWindow
        window.titlebarAppearsTransparent = false
        window.hasShadow = true
        window.contentView?.wantsLayer = true
        window.contentView?.layer?.backgroundColor = NSColor.clear.cgColor
        window.contentView?.layer?.masksToBounds = true
        window.contentView?.focusRingType = .none
    }

    private func scheduleWindowRedraw(_ window: NSWindow?) {
        guard let window else { return }
        resizeWorkItem?.cancel()
        let work = DispatchWorkItem { [weak window] in
            guard let window, window.isVisible else { return }
            window.invalidateShadow()
            window.contentView?.needsDisplay = true
            window.contentView?.layer?.setNeedsDisplay()
            window.displayIfNeeded()
        }
        resizeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
    }

    // MARK: - Status bar menu

    @objc private func statusItemClicked(_ sender: Any?) {
        guard !isPresentingStatusMenu else { return }
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp
            || event?.type == .rightMouseDown
            || (event?.type == .leftMouseUp && event?.modifierFlags.contains(.control) == true)
        if isRightClick {
            presentStatusMenu()
        } else {
            showMainWindow()
        }
    }

    private func presentStatusMenu() {
        guard let statusItem, let button = statusItem.button else { return }
        isPresentingStatusMenu = true
        defer { isPresentingStatusMenu = false }
        let menu = makeStatusMenu()
        statusItem.menu = menu
        button.performClick(nil)
        statusItem.menu = nil
    }

    private func makeStatusMenu() -> NSMenu {
        let snapshot = makeStatusMenuSnapshot()
        let appearance = NSAppearance(named: snapshot.darkMode ? .darkAqua : .aqua)
        let menu = NSMenu(title: "Mixx Tools for Reaper")
        menu.autoenablesItems = false
        menu.minimumWidth = 280
        menu.appearance = appearance
        appendMenuElements(
            StatusMenuContentBuilder.build(from: snapshot),
            to: menu,
            appearance: appearance
        )
        return menu
    }

    private func appendMenuElements(_ elements: [StatusMenuElement], to menu: NSMenu, appearance: NSAppearance?) {
        for element in elements {
            switch element {
            case let .header(title, version):
                let item = NSMenuItem()
                item.isEnabled = false
                item.image = statusMenuHeaderIcon()
                item.attributedTitle = statusMenuHeaderTitle(title: title, version: version)
                menu.addItem(item)
            case let .status(title, dot):
                let item = NSMenuItem()
                item.isEnabled = false
                item.image = statusMenuDotImage(dot)
                item.attributedTitle = NSAttributedString(
                    string: truncatedMenuTitle(title, maxLength: 46),
                    attributes: [
                        .font: NSFont.systemFont(ofSize: 12, weight: .regular),
                        .foregroundColor: NSColor.secondaryLabelColor
                    ]
                )
                item.toolTip = title
                menu.addItem(item)
            case let .label(text):
                let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
                item.isEnabled = false
                item.attributedTitle = NSAttributedString(
                    string: text,
                    attributes: [
                        .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                        .foregroundColor: NSColor.secondaryLabelColor
                    ]
                )
                menu.addItem(item)
            case .separator:
                menu.addItem(.separator())
            case let .item(entry):
                let item = makeMenuItem(entry)
                menu.addItem(item)
            case let .submenu(title, isEnabled, items):
                let submenu = NSMenu(title: title)
                submenu.autoenablesItems = false
                submenu.appearance = appearance
                submenu.showsStateColumn = containsCheckedItem(items)
                appendMenuElements(items, to: submenu, appearance: appearance)
                let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                item.submenu = submenu
                item.isEnabled = isEnabled
                menu.addItem(item)
            }
        }
    }

    private func containsCheckedItem(_ elements: [StatusMenuElement]) -> Bool {
        for element in elements {
            switch element {
            case let .item(entry):
                if entry.isChecked { return true }
            case let .submenu(_, _, items):
                if containsCheckedItem(items) { return true }
            default:
                break
            }
        }
        return false
    }

    private func makeMenuItem(_ entry: StatusMenuMenuItem) -> NSMenuItem {
        let item = NSMenuItem(title: entry.title, action: #selector(handleStatusMenuItem(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = StatusMenuCommandBox(entry.command)
        item.isEnabled = entry.isEnabled
        item.state = entry.isChecked ? .on : .off
        if let shortcut = entry.shortcut {
            item.keyEquivalent = shortcut.key
            var modifiers: NSEvent.ModifierFlags = []
            if shortcut.command { modifiers.insert(.command) }
            if shortcut.shift { modifiers.insert(.shift) }
            if shortcut.option { modifiers.insert(.option) }
            item.keyEquivalentModifierMask = modifiers
        }
        if entry.isPrimary {
            item.attributedTitle = NSAttributedString(
                string: entry.title,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                    .foregroundColor: NSColor.labelColor
                ]
            )
        }
        if let tooltip = entry.tooltip {
            item.toolTip = tooltip
        } else if case let .openRecentProject(path) = entry.command {
            item.toolTip = path
        }
        return item
    }

    private func statusMenuHeaderTitle(title: String, version: String) -> NSAttributedString {
        let result = NSMutableAttributedString(
            string: title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: NSColor.labelColor
            ]
        )
        if !version.isEmpty {
            result.append(NSAttributedString(
                string: "  v\(version)",
                attributes: [
                    .font: NSFont.monospacedSystemFont(ofSize: 10.5, weight: .regular),
                    .foregroundColor: NSColor.secondaryLabelColor
                ]
            ))
        }
        return result
    }

    private func statusMenuHeaderIcon() -> NSImage? {
        guard let source = NSApp.applicationIconImage else { return nil }
        let target = NSSize(width: 16, height: 16)
        let image = NSImage(size: target)
        image.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        source.draw(in: NSRect(origin: .zero, size: target), from: .zero, operation: .sourceOver, fraction: 1)
        image.unlockFocus()
        return image
    }

    private func statusMenuDotImage(_ dot: StatusMenuDot) -> NSImage? {
        let color: NSColor
        switch dot {
        case .none:
            return nil
        case .green:
            color = .systemGreen
        case .orange:
            color = .systemOrange
        case .gray:
            color = .secondaryLabelColor
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: 7, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        let image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = false
        return image
    }

    private func truncatedMenuTitle(_ title: String, maxLength: Int) -> String {
        guard maxLength > 1, title.count > maxLength else { return title }
        let remaining = maxLength - 1
        let prefixCount = (remaining + 1) / 2
        let suffixCount = remaining - prefixCount
        return String(title.prefix(prefixCount)) + "…" + String(title.suffix(suffixCount))
    }

    private func makeStatusMenuSnapshot() -> StatusMenuSnapshot {
        var snapshot = StatusMenuSnapshot()
        snapshot.version = AppVersion.current
        let model = sessionModel
        let recentPaths = Array(model.recentProjectPaths.prefix(StatusMenuContentBuilder.maxRecentProjects))
        let baseNames = recentPaths.map {
            URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent
        }
        let nameCounts = Dictionary(grouping: baseNames, by: { $0 }).mapValues(\.count)
        let recents = zip(recentPaths, baseNames).map { path, baseName in
            let url = URL(fileURLWithPath: path)
            var name = baseName.isEmpty ? url.lastPathComponent : baseName
            if nameCounts[baseName, default: 0] > 1 {
                let parent = url.deletingLastPathComponent().lastPathComponent
                if !parent.isEmpty { name += " · \(parent)" }
            }
            return StatusMenuRecentProject(
                path: path,
                displayName: truncatedMenuTitle(name, maxLength: 32),
                exists: FileManager.default.fileExists(atPath: path)
            )
        }
        snapshot.isModelAvailable = true
        snapshot.projectName = model.currentProjectName
        snapshot.projectStateText = projectStateText(for: model)
        snapshot.projectDirty = model.projectDirty
        snapshot.reaper = reaperMenuState(for: model)
        snapshot.reaperCanUndo = model.reaperCanUndo
        snapshot.reaperCanRedo = model.reaperCanRedo
        snapshot.reaperUndoDescription = model.reaperUndoDescription
        snapshot.reaperRedoDescription = model.reaperRedoDescription
        snapshot.recentProjects = recents
        snapshot.showTrackManager = uiState.showTrackManager
        snapshot.darkMode = model.darkMode
        snapshot.hasModalPanel = mainWindow?.attachedSheet != nil || NSApp.modalWindow != nil
        snapshot.isProjectBusy = model.isOpeningProject
            || model.isImporting
            || model.isReaperImporting
            || model.isRelinkingMissingAssets
        snapshot.isReaperOperationBusy = snapshot.isProjectBusy
        return snapshot
    }

    private func projectStateText(for model: SessionModel) -> String {
        if model.isOpeningProject {
            return model.projectOpenTotal > 0
                ? "正在打开工程 \(model.projectOpenCompleted)/\(model.projectOpenTotal)"
                : "正在打开工程…"
        }
        if model.isImporting {
            return model.importTotal > 0
                ? "正在导入音频 \(model.importCompleted)/\(model.importTotal)"
                : "正在导入音频…"
        }
        if model.isReaperImporting {
            return model.reaperImportTotal > 0
                ? "正在从 REAPER 导入 \(model.reaperImportCompleted)/\(model.reaperImportTotal)"
                : "正在从 REAPER 导入…"
        }
        if model.isRelinkingMissingAssets { return "正在重定位缺失素材…" }
        if model.projectDirty { return "未保存更改" }
        if model.currentProjectURL == nil { return "尚未保存" }
        return "已保存"
    }

    private func reaperMenuState(for model: SessionModel) -> StatusMenuReaperState {
        if model.bridgeNeedsRestart { return .needsRestart }
        if model.reaperReady { return .connected }
        if !model.bridgeInstalled { return .notInstalled }
        return .disconnected
    }

    @objc private func handleStatusMenuItem(_ sender: NSMenuItem) {
        guard let box = sender.representedObject as? StatusMenuCommandBox else { return }
        performStatusMenuCommand(box.command)
    }

    private func performStatusMenuCommand(_ command: StatusMenuCommand) {
        switch command {
        case .openMainWindow:
            showMainWindow()
        case .saveProject:
            if sessionModel.currentProjectURL == nil {
                showMainWindow()
            } else {
                NSApp.activate(ignoringOtherApps: true)
            }
            _ = sessionModel.saveProject()
        case .newProject:
            showMainWindow()
            sessionModel.newProject()
        case .openProject:
            showMainWindow()
            sessionModel.openProject()
        case let .openRecentProject(path):
            showMainWindow()
            sessionModel.openProject(at: URL(fileURLWithPath: path))
        case .saveProjectAs:
            showMainWindow()
            _ = sessionModel.saveProjectAs()
        case .clearRecentProjects:
            sessionModel.clearRecentProjects()
        case .openConnectionSetup:
            showMainWindow()
            uiState.showSetup = true
        case .reaperUndo:
            confirmReaperMenuOperation(undo: true)
        case .reaperRedo:
            confirmReaperMenuOperation(undo: false)
        case .refreshReaperState:
            sessionModel.refreshReaperHistory()
        case .showHelp:
            showMainWindow()
            uiState.showHelp = true
        case let .selectWorkspace(trackManager):
            showMainWindow()
            uiState.showTrackManager = trackManager
        case let .selectAppearance(dark):
            sessionModel.darkMode = dark
        case .quit:
            NSApp.terminate(nil)
        }
    }

    private func confirmReaperMenuOperation(undo: Bool) {
        let model = sessionModel
        let description = StatusMenuContentBuilder.reaperOperationName(
            undo ? model.reaperUndoDescription : model.reaperRedoDescription,
            fallback: undo ? StatusMenuContentBuilder.undoFallbackName : StatusMenuContentBuilder.redoFallbackName
        )
        let alert = NSAlert()
        alert.messageText = undo ? "撤销 REAPER 操作？" : "重做 REAPER 操作？"
        alert.informativeText = (undo ? "将对 REAPER 执行撤销：" : "将对 REAPER 执行重做：")
            + "\(description)\n\n这会修改 REAPER 当前工程。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: undo ? "撤销" : "重做")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let operation: ReaperTrackCommand = undo ? .undo : .redo
        _ = model.applyTrackOperations([operation])
    }

    @objc private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        guard let window = mainWindow ?? NSApp.windows.first(where: { $0.styleMask.contains(.titled) }) else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }
}

private final class StatusMenuCommandBox: NSObject {
    let command: StatusMenuCommand

    init(_ command: StatusMenuCommand) {
        self.command = command
    }
}

@main
struct ReaperPrepApp: App {
    @NSApplicationDelegateAdaptor(ReaperPrepAppDelegate.self) private var appDelegate
    var body: some Scene {
        WindowGroup {
            ReaperPrepRootView(model: appDelegate.sessionModel, uiState: appDelegate.uiState)
        }
        .windowStyle(.automatic)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建工程") { appDelegate.sessionModel.newProject() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("打开工程…") { appDelegate.sessionModel.openProject() }
                    .keyboardShortcut("o", modifiers: .command)
                Button("从模板新建…") { appDelegate.sessionModel.newProjectFromTemplate() }
                Divider()
                Button("保存工程") { _ = appDelegate.sessionModel.saveProject() }
                    .keyboardShortcut("s", modifiers: .command)
                Button("工程另存为…") { _ = appDelegate.sessionModel.saveProjectAs() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Button("保存为模板…") { appDelegate.sessionModel.saveTemplate() }
                    .keyboardShortcut("s", modifiers: [.command, .option])
                Divider()
                Button("导入音频…") { appDelegate.sessionModel.importAudio() }
                    .keyboardShortcut("i", modifiers: .command)
                Button("导入文件夹…") { appDelegate.sessionModel.importFolder() }
                    .keyboardShortcut("i", modifiers: [.command, .shift])
            }
            UndoRedoCommands(model: appDelegate.sessionModel)
        }
    }
}

private struct UndoRedoCommands: Commands {
    @ObservedObject var model: SessionModel

    var body: some Commands {
        CommandGroup(after: .undoRedo) {
            Button(model.appUndoAvailable ? "撤销应用操作：\(model.appUndoLabel)" : "撤销应用操作") {
                model.undoAppOperation()
            }
            .keyboardShortcut("z", modifiers: [.command, .option])
            .disabled(!model.appUndoAvailable)

            Button(model.appRedoAvailable ? "重做应用操作：\(model.appRedoLabel)" : "重做应用操作") {
                model.redoAppOperation()
            }
            .keyboardShortcut("z", modifiers: [.command, .option, .shift])
            .disabled(!model.appRedoAvailable)
        }
    }
}

private struct ReaperPrepRootView: View {
    @ObservedObject var model: SessionModel
    @ObservedObject var uiState: AppUIState

    var body: some View {
        MainView()
            .environmentObject(model)
            .environmentObject(uiState)
            .frame(minWidth: 1240, minHeight: 760)
            .preferredColorScheme(model.darkMode ? .dark : .light)
            .onAppear { applyAppAppearance() }
            .onChange(of: model.darkMode) { _, _ in applyAppAppearance() }
    }

    private func applyAppAppearance() {
        NSApp.appearance = NSAppearance(named: model.darkMode ? .darkAqua : .aqua)
    }
}
