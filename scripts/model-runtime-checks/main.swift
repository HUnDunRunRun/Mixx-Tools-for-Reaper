import Foundation

var failures = 0
func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    print((ok ? "PASS  " : "FAIL  ") + name + (ok ? "" : "  \(detail())"))
    if !ok { failures += 1 }
}

func makeAsset(_ name: String) -> AudioAsset {
    AudioAsset(url: URL(fileURLWithPath: "/tmp/\(name)"), duration: 1, sampleRate: 48_000,
               channels: 1, peaks: [], frequencyBands: [])
}

func allMenuItems(_ elements: [StatusMenuElement]) -> [StatusMenuMenuItem] {
    var result: [StatusMenuMenuItem] = []
    for element in elements {
        switch element {
        case let .item(item):
            result.append(item)
        case let .submenu(_, _, items):
            result.append(contentsOf: allMenuItems(items))
        default:
            break
        }
    }
    return result
}

func menuItem(_ elements: [StatusMenuElement], _ command: StatusMenuCommand) -> StatusMenuMenuItem? {
    allMenuItems(elements).first(where: { $0.command == command })
}

func submenu(_ elements: [StatusMenuElement], title: String) -> (isEnabled: Bool, items: [StatusMenuElement])? {
    for element in elements {
        if case let .submenu(currentTitle, isEnabled, items) = element, currentTitle == title {
            return (isEnabled, items)
        }
    }
    return nil
}

func hasLabel(_ elements: [StatusMenuElement], _ text: String) -> Bool {
    for element in elements {
        switch element {
        case let .label(current):
            if current == text { return true }
        case let .submenu(_, _, items):
            if hasLabel(items, text) { return true }
        default:
            break
        }
    }
    return false
}

func statusDot(_ elements: [StatusMenuElement], containing text: String) -> StatusMenuDot? {
    for element in elements {
        if case let .status(title, dot) = element, title.contains(text) {
            return dot
        }
    }
    return nil
}

Task { @MainActor in
    let defaults = UserDefaults.standard
    let persistenceKeys = [
        "MixxTools.mixGroups", "MixxTools.suppressedMixGroups",
        "MixxTools.audioTagRules", "MixxTools.fxChainPresets",
        "MixxTools.operationSnapshots", "MixxTools.tagAssignmentHistory",
        "MixxTools.favoritePlugins", "MixxTools.recentPlugins",
        "MixxTools.recentProjects"
    ]
    let backup = Dictionary(uniqueKeysWithValues: persistenceKeys.map { ($0, defaults.object(forKey: $0)) })
    func restorePersistence() {
        for key in persistenceKeys {
            if let value = backup[key] { defaults.set(value, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
    }
    for key in persistenceKeys { defaults.removeObject(forKey: key) }

    let model = SessionModel()
    check("defaults contain new names", model.groups.contains(where: { $0.id == "OVERHEAD MIX" && $0.name == "OVERHEAD MIX" }))
    check("defaults contain acoustic piano", model.groups.contains(where: { $0.id == "ACOUSTIC PIANO MIX" }))
    check("defaults contain dr room", model.groups.contains(where: { $0.id == "DR ROOM MIX" }))
    check("mix track names", SessionModel.isMixTrackName("DRUMS MIX") && SessionModel.isMixTrackName("drums mix")
          && SessionModel.isMixTrackName("DRUM FX") && !SessionModel.isMixTrackName("Kick"))

    model.assets = ["Vocal Lead.wav", "Kick In.wav", "Conga.wav", "Drum Loop.wav", "01OH L.wav"].map(makeAsset)
    _ = model.refreshAutoTags()
    @MainActor func tag(_ filename: String) -> String {
        model.assets.first(where: { $0.filename == filename })?.tag ?? "missing"
    }
    check("vocal auto tag", tag("Vocal Lead.wav") == "VOC MIX", tag("Vocal Lead.wav"))
    check("kick auto tag", tag("Kick In.wav") == "KICK MIX", tag("Kick In.wav"))
    check("overhead auto tag", tag("01OH L.wav") == "OVERHEAD MIX", tag("01OH L.wav"))
    check("conga unassigned without PERC", tag("Conga.wav") == "UNCATEGORIZED", tag("Conga.wav"))
    check("drum loop unassigned without DRUM", tag("Drum Loop.wav") == "UNCATEGORIZED", tag("Drum Loop.wav"))

    let addResult = model.addGroups(["PERC MIX", "DRUM MIX", "perc mix", "NOPE"])
    check("batch add groups", addResult.added == 2 && addResult.skipped.count == 2, "\(addResult)")
    _ = model.refreshAutoTags()
    check("conga tagged to PERC", tag("Conga.wav") == "PERC MIX", tag("Conga.wav"))
    check("drum loop tagged to DRUM", tag("Drum Loop.wav") == "DRUM MIX", tag("Drum Loop.wav"))

    check("rename valid", model.renameGroup(id: "OVERHEAD MIX", to: "OH MIX"))
    _ = model.refreshAutoTags()
    check("rename keeps id", model.groupName(forID: "OVERHEAD MIX") == "OH MIX", model.groupName(forID: "OVERHEAD MIX") ?? "nil")
    check("overhead tag still resolves", tag("01OH L.wav") == "OVERHEAD MIX", tag("01OH L.wav"))
    check("rename rejects missing MIX", !model.renameGroup(id: "KICK MIX", to: "KICK"))
    check("rename rejects duplicate", !model.renameGroup(id: "BASS MIX", to: "OH MIX"))

    // Manual tags survive group changes.
    if let index = model.assets.firstIndex(where: { $0.filename == "Kick In.wav" }) {
        model.assets[index].tag = "UNCATEGORIZED"
        model.assets[index].isAutoTagged = false
    }
    _ = model.addGroups(["EXTRA MIX"])
    _ = model.refreshAutoTags()
    check("manual tag preserved", tag("Kick In.wav") == "UNCATEGORIZED", tag("Kick In.wav"))

    // Deleting a group unassigns its automatic assets; re-adding it recovers.
    if let perc = model.groups.first(where: { $0.name == "PERC MIX" }) {
        check("delete PERC group", model.deleteGroups(ids: [perc.id]) == 1)
        check("conga unassigned after delete", tag("Conga.wav") == "UNCATEGORIZED", tag("Conga.wav"))
    }
    let readd = model.addGroups(["PERC MIX"])
    check("re-add PERC group", readd.added == 1)
    check("conga recovered after re-add", tag("Conga.wav") == "PERC MIX", tag("Conga.wav"))

    // Simulated REAPER detection: new Mix names become groups and automatic
    // tags move to the buses that actually exist in the project.
    model.assets = ["Vocal Lead.wav", "01OH L.wav", "Kick In.wav"].map(makeAsset)
    _ = model.refreshAutoTags()
    check("vocal starts on default", tag("Vocal Lead.wav") == "VOC MIX", tag("Vocal Lead.wav"))
    model.applyReaperMixNames(["VOCALS MIX", "OH MIX", "KICK MIX"])
    check("vocal follows detected bus", tag("Vocal Lead.wav") == "VOCALS MIX", tag("Vocal Lead.wav"))
    check("overhead follows detected bus", tag("01OH L.wav") == "OVERHEAD MIX", tag("01OH L.wav"))
    check("detected group green state", model.isGroupInReaper(model.group(forID: "VOCALS MIX")!))
    check("OH name is detected", model.isGroupInReaper(model.group(forID: "OVERHEAD MIX")!))

    model.applyReaperMixNames(["NEW VOCALS MIX", "OH MIX", "KICK MIX"])
    check("renamed bus wins", tag("Vocal Lead.wav") == "NEW VOCALS MIX", tag("Vocal Lead.wav"))
    check("old bus no longer green", !model.isGroupInReaper(model.group(forID: "VOCALS MIX")!))

    // A named effect return beats the generic FX bus, while a plain FX file
    // stays on FXS.
    model.assets = ["Plate.wav", "H3000.wav", "FX.wav"].map(makeAsset)
    model.applyReaperMixNames(["PLATE MIX", "H3000 MIX", "FXS MIX"])
    check("plate goes to named bus", tag("Plate.wav") == "PLATE MIX", tag("Plate.wav"))
    check("H3000 goes to named bus", tag("H3000.wav") == "H3000 MIX", tag("H3000.wav"))
    check("generic FX stays on FXS", tag("FX.wav") == "FXS MIX", tag("FX.wav"))

    // Case-insensitive REAPER target matching must not create duplicate groups.
    model.assets = [makeAsset("Vocal Lead.wav")]
    model.monitoredTracks = [SessionModel.TrackSnapshot(
        index: 0, guid: "case-voc-guid", name: "voc mix", channels: 2, fxCount: 0,
        hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
        depth: 0, parentGUID: nil, routes: "MASTER", routeGUIDs: [], sendsToMaster: true, fxNames: []
    )]
    model.applyReaperMixNames(["voc mix"])
    check("case-insensitive group not duplicated",
          model.groups.filter { $0.name.caseInsensitiveCompare("VOC MIX") == .orderedSame }.count == 1,
          "\(model.groups.filter { $0.name.caseInsensitiveCompare("VOC MIX") == .orderedSame }.map(\.name))")
    check("case-insensitive group is green", model.isGroupInReaper(model.group(forID: "VOC MIX")!))
    check("case-insensitive import target resolves", model.missingTargetGroupNames.isEmpty && model.ambiguousTargetGroupNames.isEmpty,
          "missing \(model.missingTargetGroupNames), ambiguous \(model.ambiguousTargetGroupNames)")
    model.monitoredTracks.append(SessionModel.TrackSnapshot(
        index: 1, guid: "case-voc-guid-2", name: "VOC MIX", channels: 2, fxCount: 0,
        hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
        depth: 0, parentGUID: nil, routes: "MASTER", routeGUIDs: [], sendsToMaster: true, fxNames: []
    ))
    check("case variants are ambiguous", model.ambiguousTargetGroupNames.contains("VOC MIX"),
          "ambiguous \(model.ambiguousTargetGroupNames)")

    // Adding the same tag keyword again updates the existing rule in place.
    model.addAudioTagRule(keyword: "ROOM", group: "DR ROOM MIX")
    let ruleCount = model.audioTagRules.count
    model.addAudioTagRule(keyword: "room", group: "FXS MIX")
    check("duplicate tag rule updates in place", model.audioTagRules.count == ruleCount)
    check("duplicate tag rule keeps latest group",
          model.audioTagRules.first(where: { $0.keyword.caseInsensitiveCompare("ROOM") == .orderedSame })?.group == "FXS MIX")

    // Batch deletion only changes the app list; it never touches disk or REAPER.
    model.assets = [makeAsset("del-a.wav"), makeAsset("del-b.wav"), makeAsset("del-c.wav")]
    model.selectedForBatch = Set(model.assets.prefix(2).map(\.id))
    let removed = model.removeSelectedForBatch()
    check("batch delete removes selected only", removed == 2 && model.assets.count == 1 && model.assets[0].filename == "del-c.wav")
    check("batch delete clears selection", model.selectedForBatch.isEmpty)

    // Project dirty tracking is local state only.
    let auPlugin = SessionModel.PluginSnapshot(fxName: "AU: De-Feedback (Alpha Labs LLC)", ident: "AU: De-Feedback")
    check("plugin vendor from display suffix", auPlugin.vendor == "Alpha Labs LLC", auPlugin.vendor)
    check("plugin vendor display keeps known vendor", auPlugin.vendorDisplayName == "Alpha Labs LLC", auPlugin.vendorDisplayName)
    let identVendorPlugin = SessionModel.PluginSnapshot(fxName: "VST3: Pro-Q 4", ident: "FabFilter: Pro-Q 4")
    check("plugin vendor from identifier prefix", identVendorPlugin.vendor == "FabFilter", identVendorPlugin.vendor)
    let uadxPlugin = SessionModel.PluginSnapshot(
        fxName: "AU: UADx 175-B Compressor (Universal Audio (UADx))",
        ident: "Universal Audio (UADx): UADx 175-B Compressor"
    )
    check("plugin vendor keeps nested AU developer", uadxPlugin.vendor == "Universal Audio (UADx)", uadxPlugin.vendor)
    let channelSuffixPlugin = SessionModel.PluginSnapshot(
        fxName: "VST3: DTS Neural DownMix 5.1 to St 5.1 (Waves) (6ch)",
        ident: "/Library/Audio/Plug-Ins/VST3/WaveShell1-VST3 17.1.vst3<2036920530"
    )
    check("plugin vendor skips channel descriptor", channelSuffixPlugin.vendor == "Waves", channelSuffixPlugin.vendor)
    let multiSuffixPlugin = SessionModel.PluginSnapshot(
        fxName: "VST: bx_limiter (Plugin Alliance) (8ch)",
        ident: "/Library/Audio/Plug-Ins/VST/Plugin Alliance/bx_limiter.vst"
    )
    check("plugin vendor picks vendor before channel", multiSuffixPlugin.vendor == "Plugin Alliance", multiSuffixPlugin.vendor)
    let jsStockPlugin = SessionModel.PluginSnapshot(fxName: "JS: Chorus (Stereo)", ident: "sstillwell/chorus_stereo")
    check("stock JS developer", jsStockPlugin.vendor == "Cockos", jsStockPlugin.vendor)
    let jsThirdPartyPlugin = SessionModel.PluginSnapshot(
        fxName: "JS: MultiGate (Flat Madness)",
        ident: "Flat Madness/Flat Madness MultiGate.jsfx"
    )
    check("third-party JS developer", jsThirdPartyPlugin.vendor == "Flat Madness", jsThirdPartyPlugin.vendor)
    let unknownVendorPlugin = SessionModel.PluginSnapshot(fxName: "视频处理器", ident: "视频处理器")
    check("plugin unknown vendor fallback", unknownVendorPlugin.vendorDisplayName == SessionModel.PluginSnapshot.unknownVendor,
          unknownVendorPlugin.vendorDisplayName)

    let projectModel = SessionModel()
    check("new model starts clean", !projectModel.projectDirty)
    projectModel.assets = [makeAsset("dirty.wav")]
    check("asset change marks project dirty", projectModel.projectDirty)

    // Recent project history is newest-first, capped, deduplicated and persisted.
    let recentModel = SessionModel()
    check("recent projects start empty", recentModel.recentProjectPaths.isEmpty)
    let recentURLs = (0..<6).map { URL(fileURLWithPath: "/tmp/mixx-recent-\($0).mixxproj") }
    for url in recentURLs { recentModel.recordRecentProject(url) }
    let recentPaths = recentURLs.map(\.standardizedFileURL.path)
    check("recent project history capped",
          recentModel.recentProjectPaths.count == 5
            && recentModel.recentProjectPaths.first == recentPaths[5]
            && recentModel.recentProjectPaths.last == recentPaths[1],
          "\(recentModel.recentProjectPaths)")
    recentModel.recordRecentProject(recentURLs[2])
    check("recent project moves to front without duplicate",
          recentModel.recentProjectPaths.first == recentPaths[2]
            && recentModel.recentProjectPaths.count == 5
            && recentModel.recentProjectPaths.filter { $0 == recentPaths[2] }.count == 1,
          "\(recentModel.recentProjectPaths)")
    recentModel.recordRecentProject(URL(fileURLWithPath: "/tmp/ignored.mixxtemplate"))
    check("recent project ignores non-project files",
          recentModel.recentProjectPaths.count == 5
            && !recentModel.recentProjectPaths.contains("/tmp/ignored.mixxtemplate"))
    let reloadedRecent = SessionModel()
    check("recent projects persisted", reloadedRecent.recentProjectPaths == recentModel.recentProjectPaths)
    recentModel.clearRecentProjects()
    check("recent projects clear", recentModel.recentProjectPaths.isEmpty)
    check("cleared recent projects persisted", SessionModel().recentProjectPaths.isEmpty)

    // Pure status-menu content: ordering, status, enabled rules, recents and submenus.
    var menuSnapshot = StatusMenuSnapshot()
    menuSnapshot.version = "0.26.0"
    menuSnapshot.projectName = "Demo"
    menuSnapshot.projectDirty = true
    menuSnapshot.reaper = .connected
    let menuElements = StatusMenuContentBuilder.build(from: menuSnapshot)
    if let first = menuElements.first, case let .header(title, version) = first {
        check("status menu header", title == "Mixx Tools for Reaper" && version == "0.26.0")
    } else {
        check("status menu header", false)
    }
    check("status menu project dirty dot", statusDot(menuElements, containing: "当前工程") == .orange)
    check("status menu reaper connected dot", statusDot(menuElements, containing: "REAPER") == .green)
    check("status menu open main window primary", menuItem(menuElements, .openMainWindow)?.isPrimary == true)
    check("status menu save enabled when dirty", menuItem(menuElements, .saveProject)?.isEnabled == true)
    check("status menu save shortcut", menuItem(menuElements, .saveProject)?.shortcut == .save)
    check("status menu connected action",
          menuItem(menuElements, .openConnectionSetup)?.title == "REAPER 连接设置…")
    check("status menu quit shortcut", menuItem(menuElements, .quit)?.shortcut == .quit)

    var cleanSnapshot = menuSnapshot
    cleanSnapshot.projectDirty = false
    check("status menu save disabled when clean",
          menuItem(StatusMenuContentBuilder.build(from: cleanSnapshot), .saveProject)?.isEnabled == false)
    var busySnapshot = menuSnapshot
    busySnapshot.isProjectBusy = true
    let busyElements = StatusMenuContentBuilder.build(from: busySnapshot)
    check("status menu busy disables save and project submenu",
          menuItem(busyElements, .saveProject)?.isEnabled == false
            && submenu(busyElements, title: "工程")?.isEnabled == false)
    var modalSnapshot = menuSnapshot
    modalSnapshot.hasModalPanel = true
    let modalElements = StatusMenuContentBuilder.build(from: modalSnapshot)
    check("status menu modal disables conflicting items",
          menuItem(modalElements, .saveProject)?.isEnabled == false
            && menuItem(modalElements, .openConnectionSetup)?.isEnabled == false
            && menuItem(modalElements, .showHelp)?.isEnabled == false
            && submenu(modalElements, title: "工程")?.isEnabled == false)
    check("status menu workspace stays available with modal",
          submenu(modalElements, title: "工作区")?.isEnabled == true
            && submenu(modalElements, title: "外观")?.isEnabled == true)

    var restartSnapshot = menuSnapshot
    restartSnapshot.reaper = .needsRestart
    let restartElements = StatusMenuContentBuilder.build(from: restartSnapshot)
    check("status menu needs restart",
          statusDot(restartElements, containing: "REAPER") == .orange
            && menuItem(restartElements, .openConnectionSetup)?.title == "更新桥接脚本…")
    var missingBridgeSnapshot = menuSnapshot
    missingBridgeSnapshot.reaper = .notInstalled
    let missingBridgeElements = StatusMenuContentBuilder.build(from: missingBridgeSnapshot)
    check("status menu bridge not installed",
          statusDot(missingBridgeElements, containing: "REAPER") == .gray
            && menuItem(missingBridgeElements, .openConnectionSetup)?.title == "安装桥接脚本…")
    var disconnectedSnapshot = menuSnapshot
    disconnectedSnapshot.reaper = .disconnected
    let disconnectedElements = StatusMenuContentBuilder.build(from: disconnectedSnapshot)
    check("status menu disconnected",
          statusDot(disconnectedElements, containing: "REAPER") == .orange
            && menuItem(disconnectedElements, .openConnectionSetup)?.title == "连接设置…")

    var operationSnapshot = menuSnapshot
    operationSnapshot.reaperCanUndo = true
    operationSnapshot.reaperCanRedo = true
    operationSnapshot.reaperUndoDescription = "Volume envelope adjustment"
    operationSnapshot.reaperRedoDescription = "Move item"
    let operationElements = StatusMenuContentBuilder.build(from: operationSnapshot)
    check("status menu has reaper operations submenu",
          submenu(operationElements, title: "REAPER 操作")?.isEnabled == true)
    check("status menu undo command uses description",
          menuItem(operationElements, .reaperUndo)?.title == "撤销：Volume envelope adjustment"
            && menuItem(operationElements, .reaperUndo)?.isEnabled == true
            && menuItem(operationElements, .reaperUndo)?.tooltip == "Volume envelope adjustment")
    check("status menu redo command uses description",
          menuItem(operationElements, .reaperRedo)?.title == "重做：Move item"
            && menuItem(operationElements, .reaperRedo)?.isEnabled == true)
    check("status menu refresh command is enabled",
          menuItem(operationElements, .refreshReaperState)?.isEnabled == true)
    var fallbackOperationSnapshot = operationSnapshot
    fallbackOperationSnapshot.reaperUndoDescription = "  \n "
    fallbackOperationSnapshot.reaperRedoDescription = ""
    let fallbackOperationElements = StatusMenuContentBuilder.build(from: fallbackOperationSnapshot)
    check("status menu operation fallbacks",
          menuItem(fallbackOperationElements, .reaperUndo)?.title == "撤销：最近的 REAPER 操作"
            && menuItem(fallbackOperationElements, .reaperRedo)?.title == "重做：下一步 REAPER 操作")
    var longOperationSnapshot = operationSnapshot
    longOperationSnapshot.reaperUndoDescription = "这是一段非常长的 REAPER 撤销操作名称，用来确认菜单标题会被截断但提示仍保留完整内容。"
    let longOperationElements = StatusMenuContentBuilder.build(from: longOperationSnapshot)
    let longUndo = menuItem(longOperationElements, .reaperUndo)
    check("status menu operation title truncates",
          (longUndo?.title.count ?? 0) <= 36 && longUndo?.title.hasSuffix("…") == true
            && longUndo?.tooltip == longOperationSnapshot.reaperUndoDescription)
    var busyOperationSnapshot = operationSnapshot
    busyOperationSnapshot.isReaperOperationBusy = true
    let busyOperationElements = StatusMenuContentBuilder.build(from: busyOperationSnapshot)
    check("status menu busy disables undo and redo only",
          menuItem(busyOperationElements, .reaperUndo)?.isEnabled == false
            && menuItem(busyOperationElements, .reaperRedo)?.isEnabled == false
            && menuItem(busyOperationElements, .refreshReaperState)?.isEnabled == true)
    var disconnectedOperationSnapshot = operationSnapshot
    disconnectedOperationSnapshot.reaper = .disconnected
    let disconnectedOperationElements = StatusMenuContentBuilder.build(from: disconnectedOperationSnapshot)
    check("status menu disconnected disables undo and redo",
          menuItem(disconnectedOperationElements, .reaperUndo)?.isEnabled == false
            && menuItem(disconnectedOperationElements, .reaperRedo)?.isEnabled == false
            && menuItem(disconnectedOperationElements, .refreshReaperState)?.isEnabled == true)

    var workspaceSnapshot = menuSnapshot
    workspaceSnapshot.showTrackManager = true
    workspaceSnapshot.darkMode = false
    let workspaceElements = StatusMenuContentBuilder.build(from: workspaceSnapshot)
    check("status menu workspace checkmarks",
          menuItem(workspaceElements, .selectWorkspace(trackManager: true))?.isChecked == true
            && menuItem(workspaceElements, .selectWorkspace(trackManager: false))?.isChecked == false)
    check("status menu appearance checkmarks",
          menuItem(workspaceElements, .selectAppearance(dark: false))?.isChecked == true
            && menuItem(workspaceElements, .selectAppearance(dark: true))?.isChecked == false)

    // 素材整理 is the fixed home page: a legacy persisted workspace must not win at launch,
    // and switching workspaces must not restore the previous page on the next launch.
    defaults.set(true, forKey: "MixxTools.showTrackManager")
    let appUIState = AppUIState()
    check("app opens on material home", appUIState.showTrackManager == false)
    appUIState.showTrackManager = true
    check("workspace switches in current session", appUIState.showTrackManager == true)
    let relaunchedUIState = AppUIState()
    check("workspace is not restored on relaunch", relaunchedUIState.showTrackManager == false)
    defaults.removeObject(forKey: "MixxTools.showTrackManager")

    var recentSnapshot = menuSnapshot
    recentSnapshot.recentProjects = [
        StatusMenuRecentProject(path: "/tmp/A.mixxproj", displayName: "A", exists: true),
        StatusMenuRecentProject(path: "/tmp/B.mixxproj", displayName: "B", exists: false),
        StatusMenuRecentProject(path: "/tmp/C.mixxproj", displayName: "C", exists: true),
        StatusMenuRecentProject(path: "/tmp/D.mixxproj", displayName: "D", exists: true),
        StatusMenuRecentProject(path: "/tmp/E.mixxproj", displayName: "E", exists: true),
        StatusMenuRecentProject(path: "/tmp/F.mixxproj", displayName: "F", exists: true)
    ]
    let recentElements = StatusMenuContentBuilder.build(from: recentSnapshot)
    check("status menu recent list capped",
          menuItem(recentElements, .openRecentProject("/tmp/A.mixxproj")) != nil
            && menuItem(recentElements, .openRecentProject("/tmp/E.mixxproj")) != nil
            && menuItem(recentElements, .openRecentProject("/tmp/F.mixxproj")) == nil)
    check("status menu missing recent disabled and marked",
          menuItem(recentElements, .openRecentProject("/tmp/B.mixxproj"))?.isEnabled == false
            && menuItem(recentElements, .openRecentProject("/tmp/B.mixxproj"))?.title == "B（文件不存在）")
    check("status menu existing recent enabled",
          menuItem(recentElements, .openRecentProject("/tmp/A.mixxproj"))?.isEnabled == true
            && menuItem(recentElements, .clearRecentProjects)?.isEnabled == true)
    var emptyRecentSnapshot = menuSnapshot
    emptyRecentSnapshot.recentProjects = []
    let emptyRecentElements = StatusMenuContentBuilder.build(from: emptyRecentSnapshot)
    check("status menu empty recents",
          hasLabel(emptyRecentElements, "暂无最近工程")
            && menuItem(emptyRecentElements, .clearRecentProjects)?.isEnabled == false)

    var startupSnapshot = StatusMenuSnapshot()
    startupSnapshot.version = "0.26.0"
    startupSnapshot.isModelAvailable = false
    let startupElements = StatusMenuContentBuilder.build(from: startupSnapshot)
    check("status menu startup state",
          statusDot(startupElements, containing: "正在启动") == StatusMenuDot.none
            && menuItem(startupElements, .openMainWindow)?.isEnabled == true
            && menuItem(startupElements, .quit) != nil)

    // Assignment history: manual, batch, automatic and clear.
    model.assets = [makeAsset("Kick In.wav")]
    model.selectedForBatch.removeAll()
    _ = model.refreshAutoTags()
    model.clearTagAssignmentHistory()
    let historyAsset = model.assets[0]
    model.setTag("SNARE MIX", for: historyAsset)
    check("manual tag history recorded", model.tagAssignmentHistory.count == 1)
    check("manual history source", model.tagAssignmentHistory.first?.source == .manual)
    check("manual history from/to",
          model.tagAssignmentHistory.first?.fromTag == "KICK MIX" &&
          model.tagAssignmentHistory.first?.toTag == "SNARE MIX",
          "\(model.tagAssignmentHistory.first?.fromTag ?? "nil") -> \(model.tagAssignmentHistory.first?.toTag ?? "nil")")
    model.setTag("SNARE MIX", for: historyAsset)
    check("same tag does not add history", model.tagAssignmentHistory.count == 1)

    model.assets = [makeAsset("A.wav"), makeAsset("B.wav")]
    model.selectedForBatch = Set(model.assets.map(\.id))
    model.setBatchTag("GTR MIX")
    check("batch tag history recorded", model.tagAssignmentHistory.filter { $0.source == .batch }.count == 2)
    check("batch history cleared selection", model.selectedForBatch.isEmpty)

    model.assets = [makeAsset("12 OH_L.wav"), makeAsset("13 OH_R.wav")]
    LRAutoPairer.pair(&model.assets)
    model.clearTagAssignmentHistory()
    model.setTag("SNARE MIX", for: model.assets[0])
    check("paired assignment records both sides", model.tagAssignmentHistory.count == 2,
          "\(model.tagAssignmentHistory.count)")

    model.assets = [makeAsset("Kick In.wav")]
    _ = model.refreshAutoTags()
    model.clearTagAssignmentHistory()
    model.assets[0].tag = AudioAsset.unassignedTag
    model.assets[0].isAutoTagged = true
    let autoChanged = model.refreshAutoTags(reason: "测试自动变更")
    check("automatic tag history recorded", autoChanged == 1 && model.tagAssignmentHistory.first?.source == .automatic)
    check("automatic history reason", model.tagAssignmentHistory.first?.note == "测试自动变更")
    model.clearTagAssignmentHistory()
    check("history clear", model.tagAssignmentHistory.isEmpty)

    let reloaded = SessionModel()
    check("renames and added groups persisted",
          reloaded.groupName(forID: "OVERHEAD MIX") == "OH MIX" &&
          reloaded.groups.contains(where: { $0.name == "PERC MIX" }) &&
          reloaded.groups.contains(where: { $0.name == "DRUM MIX" }))

    // App-local undo/redo for destructive list operations.
    let undoModel = SessionModel()
    undoModel.assets = [makeAsset("undo.wav")]
    let originalUndoTag = undoModel.assets[0].tag
    undoModel.setTag("SNARE MIX", for: undoModel.assets[0])
    check("undo becomes available after tag edit", undoModel.appUndoAvailable && undoModel.appUndoLabel == "修改标签",
          undoModel.appUndoLabel)
    undoModel.undoAppOperation()
    check("undo restores tag", undoModel.assets[0].tag == originalUndoTag, undoModel.assets[0].tag)
    check("redo available after undo", undoModel.appRedoAvailable && undoModel.appRedoLabel == "修改标签")
    undoModel.redoAppOperation()
    check("redo reapplies tag", undoModel.assets[0].tag == "SNARE MIX", undoModel.assets[0].tag)

    undoModel.assets = [makeAsset("undo-a.wav"), makeAsset("undo-b.wav"), makeAsset("undo-c.wav")]
    undoModel.selectedForBatch = Set(undoModel.assets.prefix(2).map(\.id))
    let undoDeleted = undoModel.removeSelectedForBatch()
    check("undo batch delete removes selected", undoDeleted == 2 && undoModel.assets.count == 1)
    undoModel.undoAppOperation()
    check("undo restores deleted assets", undoModel.assets.count == 3 && undoModel.selectedForBatch.count == 2,
          "\(undoModel.assets.count) assets / \(undoModel.selectedForBatch.count) selected")

    if let targetGroup = undoModel.groups.first {
        let groupCountBefore = undoModel.groups.count
        _ = undoModel.deleteGroups(ids: [targetGroup.id])
        undoModel.undoAppOperation()
        check("undo restores deleted group", undoModel.groups.count == groupCountBefore &&
              undoModel.groups.contains(where: { $0.id == targetGroup.id }))
    }

    if let ruleGroup = undoModel.groups.first {
        let rulesBefore = undoModel.audioTagRules.count
        undoModel.addAudioTagRule(keyword: "undo-test", group: ruleGroup.id)
        undoModel.undoAppOperation()
        check("undo restores tag rules", undoModel.audioTagRules.count == rulesBefore,
              "\(undoModel.audioTagRules.count) vs \(rulesBefore)")
    }

    // Folder expansion and duplicate path detection for import.
    let importRoot = FileManager.default.temporaryDirectory.appendingPathComponent("mixx-import-\(UUID().uuidString)")
    do {
        try FileManager.default.createDirectory(at: importRoot.appendingPathComponent("sub"), withIntermediateDirectories: true)
        try Data().write(to: importRoot.appendingPathComponent("a.wav"))
        try Data().write(to: importRoot.appendingPathComponent("b.txt"))
        try Data().write(to: importRoot.appendingPathComponent("sub").appendingPathComponent("c.wav"))
        let expanded = SessionModel.expandedImportURLs([importRoot])
        check("folder import finds nested audio only", expanded.map(\.lastPathComponent).sorted() == ["a.wav", "c.wav"],
              expanded.map(\.lastPathComponent).joined(separator: ", "))
        let deduped = SessionModel.expandedImportURLs([importRoot.appendingPathComponent("a.wav"), importRoot.appendingPathComponent("a.wav")])
        check("folder import deduplicates dropped paths", deduped.count == 1)
        let duplicatePaths = SessionModel.duplicateImportURLs(expanded, existing: [importRoot.appendingPathComponent("a.wav")])
        check("duplicate import detection", duplicatePaths.count == 1 && duplicatePaths[0].lastPathComponent == "a.wav")
    } catch {
        check("folder import test setup", false, "\(error)")
    }
    try? FileManager.default.removeItem(at: importRoot)

    // Protocol 7 track/FX/selection commands.
    check("remove FX command encoding",
          ReaperTrackCommand.removeFX(guid: "guid", index: 2).encoded() == "REMOVE_FX\tguid\t2")
    check("bypass FX command encoding",
          ReaperTrackCommand.setFXEnabled(guid: "guid", index: 1, enabled: false).encoded() == "SET_FX_ENABLED\tguid\t1\t0")
    check("select track command encoding",
          ReaperTrackCommand.selectTrack(guid: "guid").encoded() == "SELECT_TRACK\tguid")
    check("insert track command encoding",
          ReaperTrackCommand.insertTrack(name: "New Track").encoded() == "INSERT_TRACK\t\tNew Track")
    check("delete track command encoding",
          ReaperTrackCommand.deleteTrack(guid: "guid").encoded() == "DELETE_TRACK\tguid")
    check("create folder command encoding",
          ReaperTrackCommand.createFolder(name: "Folder", childGUIDs: ["a", "b"]).encoded()
            == "CREATE_FOLDER\t\tFolder\ta|b")
    check("unfolder command encoding",
          ReaperTrackCommand.unfolder(guid: "guid").encoded() == "UNFOLDER\tguid")
    check("redo command encoding", ReaperTrackCommand.redo.encoded() == "REDO")
    check("clear sends command encoding",
          ReaperTrackCommand.clearSends(guid: "guid").encoded() == "CLEAR_SENDS\tguid")

    func folderTrack(_ index: Int, _ guid: String, depth: Int, parent: String? = nil) -> SessionModel.TrackSnapshot {
        SessionModel.TrackSnapshot(
            index: index, guid: guid, name: guid, channels: 2, fxCount: 0,
            hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
            depth: depth, parentGUID: parent, routes: "MASTER", routeGUIDs: [],
            sendsToMaster: true, fxNames: []
        )
    }
    func namedTrack(_ index: Int, _ guid: String, _ name: String) -> SessionModel.TrackSnapshot {
        SessionModel.TrackSnapshot(
            index: index, guid: guid, name: name, channels: 2, fxCount: 0,
            hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
            depth: 0, parentGUID: nil, routes: "MASTER", routeGUIDs: [],
            sendsToMaster: true, fxNames: []
        )
    }
    let folderTracks = [
        folderTrack(0, "top-a", depth: 0),
        folderTrack(1, "top-b", depth: 0),
        folderTrack(2, "parent", depth: 0),
        folderTrack(3, "child-a", depth: 1, parent: "parent"),
        folderTrack(4, "child-b", depth: 1, parent: "parent"),
        folderTrack(5, "grandchild", depth: 2, parent: "child-b"),
        folderTrack(6, "child-c", depth: 1, parent: "parent"),
        folderTrack(7, "child-d", depth: 1, parent: "parent")
    ]
    check("folder creation accepts same-parent same-depth tracks",
          SessionModel.folderCreationError(for: [folderTracks[6], folderTracks[7]], allTracks: folderTracks) == nil)
    check("folder creation rejects folder parents",
          SessionModel.folderCreationError(for: [folderTracks[3], folderTracks[4]], allTracks: folderTracks + [
            folderTrack(6, "grandchild-2", depth: 2, parent: "child-a")
          ]) == "只能把没有子轨的轨道包进新文件夹")
    check("folder creation rejects mixed depth",
          SessionModel.folderCreationError(for: [folderTracks[1], folderTracks[3]], allTracks: folderTracks)
            == "所选轨道必须位于同一文件夹层级")
    check("folder creation rejects gaps",
          SessionModel.folderCreationError(for: [folderTracks[3], folderTracks[6]], allTracks: folderTracks)
            == "所选轨道必须连续")
    check("folder creation rejects missing tracks",
          SessionModel.folderCreationError(for: [folderTracks[0], folderTrack(99, "gap", depth: 0)], allTracks: folderTracks)
            == "所选轨道必须连续")
    check("folder parent GUIDs",
          SessionModel.folderParentGUIDs(in: folderTracks) == Set(["parent", "child-b"]))
    check("track rows visible without collapse",
          SessionModel.visibleTrackRows(folderTracks, collapsedFolderGUIDs: [], searchQuery: "").map(\.guid)
            == folderTracks.map(\.guid))
    check("collapsing a folder hides all descendants",
          SessionModel.visibleTrackRows(folderTracks, collapsedFolderGUIDs: ["parent"], searchQuery: "").map(\.guid)
            == ["top-a", "top-b", "parent"])
    check("nested collapse hides only its own descendants",
          SessionModel.visibleTrackRows(folderTracks, collapsedFolderGUIDs: ["child-b"], searchQuery: "").map(\.guid)
            == ["top-a", "top-b", "parent", "child-a", "child-b", "child-c", "child-d"])
    check("nested collapsed folders retain outer collapse",
          SessionModel.visibleTrackRows(folderTracks, collapsedFolderGUIDs: ["parent", "child-b"], searchQuery: "").map(\.guid)
            == ["top-a", "top-b", "parent"])
    check("search ignores collapsed folders",
          SessionModel.visibleTrackRows(folderTracks, collapsedFolderGUIDs: ["parent"], searchQuery: "grandchild").map(\.guid)
            == ["grandchild"])
    check("descendant counts include nested folders",
          SessionModel.descendantCount(of: "parent", in: folderTracks) == 5
            && SessionModel.descendantCount(of: "child-b", in: folderTracks) == 1
            && SessionModel.descendantCount(of: "top-a", in: folderTracks) == 0)
    let cycleTracks = [
        folderTrack(0, "cycle-a", depth: 0, parent: "cycle-b"),
        folderTrack(1, "cycle-b", depth: 0, parent: "cycle-a")
    ]
    check("collapse handles cyclic parent links",
          SessionModel.visibleTrackRows(cycleTracks, collapsedFolderGUIDs: ["cycle-a"], searchQuery: "").map(\.guid)
            == ["cycle-a"])

    // CSV manifest covers assets, missing records and REAPER tracks.
    let manifestModel = SessionModel()
    manifestModel.assets = [makeAsset("manifest,a.wav")]
    manifestModel.monitoredTracks = [SessionModel.TrackSnapshot(
        index: 0, guid: "manifest-track", name: "Track 1", channels: 2, fxCount: 1,
        hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
        depth: 0, parentGUID: nil, routes: "MASTER", routeGUIDs: [], sendsToMaster: true,
        fxNames: ["Test FX"], fxEnabled: [true], isSelected: true
    )]
    let manifestCSV = manifestModel.projectManifestCSV()
    check("manifest includes asset row", manifestCSV.contains("ASSET,\"manifest,a.wav\""), manifestCSV.prefix(180).description)
    check("manifest includes track selection", manifestCSV.contains("TRACK,Track 1,,,,2") && manifestCSV.contains(",MASTER,1"),
          manifestCSV.suffix(180).description)

    // Plugin favorites and recent use persist independently from projects.
    let pluginModel = SessionModel()
    let favoritePlugin = SessionModel.PluginSnapshot(fxName: "VST3: Favorite Test (Vendor)", ident: "Vendor: Favorite Test")
    pluginModel.toggleFavoritePlugin(favoritePlugin)
    check("plugin favorite stored", pluginModel.favoritePluginIDs.contains(favoritePlugin.id))
    pluginModel.recordPluginUse(favoritePlugin)
    check("plugin recent stored", pluginModel.recentPluginIDs.first == favoritePlugin.id)
    let reloadedPlugins = SessionModel()
    check("plugin favorites persisted", reloadedPlugins.favoritePluginIDs.contains(favoritePlugin.id))
    check("plugin recents persisted", reloadedPlugins.recentPluginIDs.first == favoritePlugin.id)

    // Batch plugin insertion targets selected tracks, falling back to the focused track.
    let batchPlugin = SessionModel.PluginSnapshot(
        fxName: "VST3: Batch Test (Vendor)",
        ident: "Vendor: Batch Test"
    )
    let batchTracks = [
        folderTrack(10, "batch-a", depth: 0),
        folderTrack(11, "batch-b", depth: 0)
    ]
    let batchCommands = SessionModel.pluginInsertionCommands(for: batchPlugin, on: batchTracks)
    check("plugin insertion creates one command per track", batchCommands.count == 2)
    check("plugin insertion command encoding",
          batchCommands.first?.encoded() == "ADD_FX\tbatch-a\tVendor: Batch Test\tVST3: Batch Test (Vendor)"
            && batchCommands.last?.encoded() == "ADD_FX\tbatch-b\tVendor: Batch Test\tVST3: Batch Test (Vendor)")
    check("plugin insertion prefers selected tracks",
          SessionModel.pluginInsertionTargets(
            selectedTracks: batchTracks,
            focusedTrack: folderTrack(12, "batch-focus", depth: 0)
          ).map(\.guid) == ["batch-a", "batch-b"])
    check("plugin insertion falls back to focused track",
          SessionModel.pluginInsertionTargets(
            selectedTracks: [],
            focusedTrack: batchTracks[0]
          ).map(\.guid) == ["batch-a"])
    check("plugin insertion has no target without selection or focus",
          SessionModel.pluginInsertionTargets(selectedTracks: [], focusedTrack: nil).isEmpty)
    check("plugin insertion deduplicates track commands",
          SessionModel.pluginInsertionCommands(
            for: batchPlugin,
            on: [batchTracks[0], batchTracks[0]]
          ).count == 1)

    // Batch rename modes, Unicode names, and aligned-preview rule helpers.
    let renameTracks = [
        namedTrack(20, "rename-a", "中文 Kick"),
        namedTrack(21, "rename-b", "English Snare Ⅱ")
    ]
    check("batch rename prefix keeps unicode names",
          SessionModel.BatchRenameRule(mode: .prefix, text: "鼓 ").name(for: "Kick Ⅱ", ordinal: 0)
            == "鼓 Kick Ⅱ")
    check("batch rename suffix keeps unicode names",
          SessionModel.BatchRenameRule(mode: .suffix, text: " Ⅰ").name(for: "轨道", ordinal: 0)
            == "轨道 Ⅰ")
    check("batch rename replacement ignores case",
          SessionModel.BatchRenameRule(mode: .replace, findText: "kick", replaceText: "鼓")
            .name(for: "KICK 01", ordinal: 0) == "鼓 01")
    check("arabic numbering styles",
          BatchRenameNumberStyle.arabicPadded.numberText(for: 2) == "02"
            && BatchRenameNumberStyle.arabicPlain.numberText(for: 2) == "2")
    check("roman numbering styles",
          BatchRenameNumberStyle.romanUpper.numberText(for: 4) == "IV"
            && BatchRenameNumberStyle.romanLower.numberText(for: 4) == "iv"
            && BatchRenameNumberStyle.romanUpper.numberText(for: 3999) == "MMMCMXCIX")
    check("roman numbering falls back beyond 3999",
          BatchRenameNumberStyle.romanUpper.numberText(for: 4000) == "4000")
    let romanSequenceRule = SessionModel.BatchRenameRule(
        mode: .sequence, text: "轨", start: 1, numberStyle: .romanUpper
    )
    check("sequence naming supports roman numerals",
          romanSequenceRule.name(for: "ignored", ordinal: 3) == "轨 IV")
    let orderedPrefixRule = SessionModel.BatchRenameRule(
        mode: .orderedPrefix, text: "GTR", start: 1, numberStyle: .arabicPadded
    )
    check("ordered prefix preserves original names",
          orderedPrefixRule.name(for: "Kick", ordinal: 0) == "GTR 01 Kick"
            && orderedPrefixRule.name(for: "军鼓", ordinal: 1) == "GTR 02 军鼓")
    check("ordered prefix supports roman numerals",
          SessionModel.BatchRenameRule(
            mode: .orderedPrefix, start: 1, numberStyle: .romanUpper
          ).name(for: "军鼓", ordinal: 1) == "II 军鼓")
    let uniformRule = SessionModel.BatchRenameRule(
        mode: .uniform, uniformName: "统一 轨道 Ⅰ 123"
    )
    check("uniform naming reuses the same name",
          uniformRule.name(for: "Kick", ordinal: 0) == "统一 轨道 Ⅰ 123"
            && uniformRule.name(for: "Snare", ordinal: 5) == "统一 轨道 Ⅰ 123")
    check("uniform naming requires a nonempty name",
          SessionModel.BatchRenameRule(mode: .uniform, uniformName: "   ")
            .validationError(for: renameTracks) == "统一名称不能为空")
    check("batch rename rejects empty generated names",
          SessionModel.BatchRenameRule(mode: .replace, findText: "中文 Kick", replaceText: "")
            .validationError(for: [renameTracks[0]]) == "生成的轨道名称不能为空")
    check("valid batch rename passes validation",
          orderedPrefixRule.validationError(for: renameTracks) == nil)
    check("batch rename rejects invalid start numbers",
          SessionModel.BatchRenameRule(mode: .sequence, start: 0)
            .validationError(for: renameTracks) == "起始序号必须在 1 到 9999 之间"
            && SessionModel.BatchRenameRule(mode: .orderedPrefix, start: 10000)
            .validationError(for: renameTracks) == "起始序号必须在 1 到 9999 之间")
    check("batch rename rejects numbering beyond 9999",
          SessionModel.BatchRenameRule(mode: .sequence, start: 9999)
            .validationError(for: renameTracks) == "编号超过上限 9999，请减小起始序号")
    check("batch rename rejects names that do not change",
          SessionModel.BatchRenameRule(mode: .prefix, text: "")
            .validationError(for: renameTracks) == "所有生成名称均与原名相同")
    let batchRenameCommands = orderedPrefixRule.commands(for: renameTracks)
    check("batch rename creates one command per track", batchRenameCommands.count == 2)
    check("batch rename commands carry unicode and ordered names",
          batchRenameCommands.first?.encoded() == "RENAME\trename-a\tGTR 01 中文 Kick"
            && batchRenameCommands.last?.encoded() == "RENAME\trename-b\tGTR 02 English Snare Ⅱ")

    // MASTER FX state/command helpers.
    let masterFields = ["MASTER", "2", "A\u{001F}B", "1\u{001F}0"]
    let masterSnapshot = SessionModel.masterBusSnapshot(from: masterFields)
    check("MASTER state parses FX names and enabled flags",
          masterSnapshot.fxNames == ["A", "B"]
            && masterSnapshot.fxEnabled == [true, false]
            && masterSnapshot.fxCount == 2)
    check("MASTER state accepts empty chain",
          SessionModel.masterBusSnapshot(from: ["MASTER", "0", "", ""]).isEmpty)
    check("MASTER state rejects mismatched fields",
          SessionModel.masterBusSnapshot(from: ["MASTER", "2", "A", "1"]).isEmpty
            && SessionModel.masterBusSnapshot(from: ["MASTER", "x", "A", "1"]).isEmpty)
    check("MASTER add FX command encoding",
          ReaperTrackCommand.addMasterFX(
            fxName: "Vendor: FX",
            alias: "VST3: FX (Vendor)"
          ).encoded() == "MASTER_ADD_FX\t\tVendor: FX\tVST3: FX (Vendor)")
    check("MASTER move FX command encoding",
          ReaperTrackCommand.moveMasterFX(from: 2, to: 0).encoded() == "MASTER_MOVE_FX\t\t2\t0")
    check("MASTER remove FX command encoding",
          ReaperTrackCommand.removeMasterFX(index: 1).encoded() == "MASTER_REMOVE_FX\t\t1")
    check("MASTER enable command encoding",
          ReaperTrackCommand.setMasterFXEnabled(index: 1, enabled: false).encoded()
            == "MASTER_SET_FX_ENABLED\t\t1\t0")
    let masterPreset = FXChainPreset(name: "Master Chain", fxNames: ["A", "B"])
    check("MASTER preset creates append commands",
          SessionModel.masterPresetCommands(for: masterPreset).map { $0.encoded() }
            == ["MASTER_ADD_FX\t\tA\t", "MASTER_ADD_FX\t\tB\t"])
    let masterCopyCommands = SessionModel.masterCopyCommands(
        fxNames: ["A", "B"],
        to: [batchTracks[0], batchTracks[0], batchTracks[1]]
    )
    check("MASTER chain copy deduplicates tracks",
          masterCopyCommands.count == 4
            && masterCopyCommands.filter { $0.encoded().hasPrefix("ADD_FX\tbatch-a\t") }.count == 2
            && masterCopyCommands.filter { $0.encoded().hasPrefix("ADD_FX\tbatch-b\t") }.count == 2)
    let directMasterTracks = [
        SessionModel.TrackSnapshot(
            index: 0, guid: "direct-a", name: "Direct A", channels: 2, fxCount: 0,
            hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
            depth: 0, parentGUID: nil, routes: "MASTER", routeGUIDs: [],
            sendsToMaster: true, fxNames: []
        ),
        SessionModel.TrackSnapshot(
            index: 1, guid: "direct-off", name: "Direct Off", channels: 2, fxCount: 0,
            hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
            depth: 0, parentGUID: nil, routes: "", routeGUIDs: [],
            sendsToMaster: false, fxNames: []
        ),
        folderTrack(2, "direct-child", depth: 1, parent: "direct-a")
    ]
    check("direct MASTER count includes top-level tracks only",
          SessionModel.directMasterTrackCount(in: directMasterTracks) == 1)

    // Track color history is MRU, capped, and scoped to this SessionModel
    // instance rather than persisted to disk.
    let colorModel = SessionModel()
    check("recent track colors start empty", colorModel.recentTrackColors.isEmpty)
    let recentRed = TrackColorValue(red: 235, green: 78, blue: 78)
    let recentCustom = TrackColorValue(red: 1, green: 2, blue: 3)
    colorModel.recordTrackColorUse(recentRed)
    colorModel.recordTrackColorUse(recentCustom)
    colorModel.recordTrackColorUse(recentRed)
    check("recent track colors move to front",
          colorModel.recentTrackColors == [recentRed, recentCustom])
    for index in 0..<15 {
        colorModel.recordTrackColorUse(TrackColorValue(red: index, green: 7, blue: 9))
    }
    check("recent track colors cap at 12",
          colorModel.recentTrackColors.count == TrackColorHistory.limit
            && colorModel.recentTrackColors.first?.red == 14)
    check("recent track colors are not persisted",
          SessionModel().recentTrackColors.isEmpty)
    colorModel.clearRecentTrackColors()
    check("recent track colors clear", colorModel.recentTrackColors.isEmpty)

    // Let recovery tasks from earlier test models finish before testing one
    // specific autosave writer.
    try? await Task.sleep(for: .seconds(2.3))
    try? FileManager.default.removeItem(at: AppPaths.recoveryFile)
    // Autosave writes a recovery envelope; a clean exit clears it.
    let recoveryModel = SessionModel()
    recoveryModel.assets = [makeAsset("recovery.wav")]
    try? await Task.sleep(for: .seconds(2.2))
    let recoveryFile = AppPaths.recoveryFile
    check("autosave writes recovery snapshot", FileManager.default.fileExists(atPath: recoveryFile.path),
          recoveryFile.path)
    let recoveryDecoder = JSONDecoder()
    recoveryDecoder.dateDecodingStrategy = .iso8601
    if let data = try? Data(contentsOf: recoveryFile),
       let recovery = try? recoveryDecoder.decode(AppRecoveryDocument.self, from: data) {
        check("recovery contains unsaved asset", recovery.document.assets.contains(where: { $0.path.hasSuffix("recovery.wav") }),
              recovery.document.assets.map(\.path).joined(separator: ", "))
    } else {
        check("recovery decodes", false)
    }
    recoveryModel.clearRecoveryForCleanExit()
    check("clean exit clears recovery", !FileManager.default.fileExists(atPath: recoveryFile.path))

    restorePersistence()
    print(failures == 0 ? "\nAll model runtime checks passed." : "\n\(failures) model runtime check(s) failed.")
    exit(failures == 0 ? 0 : 1)
}
RunLoop.main.run()
