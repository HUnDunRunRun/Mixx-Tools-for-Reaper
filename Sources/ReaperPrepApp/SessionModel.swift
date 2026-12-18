import AVFoundation
import AudioToolbox
import AppKit
import SwiftUI
import UniformTypeIdentifiers
import Darwin
import os
import CryptoKit

enum PersistenceKeys {
    static let mixGroups = "MixxTools.mixGroups"
    static let suppressedMixGroups = "MixxTools.suppressedMixGroups"
    static let fxChainPresets = "MixxTools.fxChainPresets"
    static let audioTagRules = "MixxTools.audioTagRules"
    static let operationSnapshots = "MixxTools.operationSnapshots"
    static let tagAssignmentHistory = "MixxTools.tagAssignmentHistory"
    static let favoritePlugins = "MixxTools.favoritePlugins"
    static let recentPlugins = "MixxTools.recentPlugins"
    static let recentProjects = "MixxTools.recentProjects"
    static let batchRenamePresets = "MixxTools.batchRenamePresets"
    static let showRoutingMap = "MixxTools.showRoutingMap"
    static let syncReaperSelection = "MixxTools.syncReaperSelection"
    static let outputDevice = "ReaperPrep.outputDevice"
    static let darkMode = "ReaperPrep.darkMode"
}

private let persistenceLog = Logger(subsystem: "com.mixxtools.reaper", category: "persistence")

enum AppProjectFile {
    static let projectType = UTType(exportedAs: "com.mixxtools.reaper.project", conformingTo: .json)
    static let templateType = UTType(exportedAs: "com.mixxtools.reaper.template", conformingTo: .json)
    static let projectExtension = "mixxproj"
    static let templateExtension = "mixxtemplate"
}

enum BatchRenameMode: String, CaseIterable, Identifiable, Codable {
    case prefix = "添加前缀"
    case suffix = "添加后缀"
    case replace = "查找替换"
    case sequence = "序号命名"
    case orderedPrefix = "顺序前缀"
    case uniform = "统一名称"

    var id: String { rawValue }

    var usesNumbering: Bool {
        self == .sequence || self == .orderedPrefix
    }
}

enum BatchRenameNumberStyle: String, CaseIterable, Identifiable, Codable {
    case arabicPadded = "01"
    case arabicPlain = "1"
    case romanUpper = "I"
    case romanLower = "i"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .arabicPadded:
            return "阿拉伯数字（补齐为两位，例如 01）"
        case .arabicPlain:
            return "阿拉伯数字（例如 1）"
        case .romanUpper:
            return "罗马数字（大写，例如 I、IV）"
        case .romanLower:
            return "罗马数字（小写，例如 i、iv）"
        }
    }

    func numberText(for value: Int) -> String {
        let value = max(1, value)
        switch self {
        case .arabicPadded:
            return String(format: "%02d", value)
        case .arabicPlain:
            return String(value)
        case .romanUpper, .romanLower:
            guard let roman = Self.romanNumeral(value) else { return String(value) }
            return self == .romanUpper ? roman : roman.lowercased()
        }
    }

    private static func romanNumeral(_ value: Int) -> String? {
        guard (1...3999).contains(value) else { return nil }
        let symbols: [(Int, String)] = [
            (1000, "M"), (900, "CM"), (500, "D"), (400, "CD"),
            (100, "C"), (90, "XC"), (50, "L"), (40, "XL"),
            (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")
        ]
        var remaining = value
        var result = ""
        for (amount, symbol) in symbols {
            while remaining >= amount {
                result += symbol
                remaining -= amount
            }
        }
        return result
    }
}

enum DuplicateScanPhase: Equatable {
    case idle
    case scanning
    case completed
    case cancelled
}

enum ReaperTrackCommand {
    case rename(guid: String, name: String)
    case color(guid: String, red: Int, green: Int, blue: Int)
    case clearColor(guid: String)
    case addFX(guid: String, fxName: String, alias: String = "")
    case moveFX(guid: String, from: Int, to: Int, expectedName: String)
    case removeFX(guid: String, index: Int, expectedName: String)
    case setFXEnabled(guid: String, index: Int, enabled: Bool, expectedName: String)
    case addMasterFX(fxName: String, alias: String = "")
    case moveMasterFX(from: Int, to: Int, expectedName: String)
    case removeMasterFX(index: Int, expectedName: String)
    case setMasterFXEnabled(index: Int, enabled: Bool, expectedName: String)
    case selectTrack(guid: String)
    case insertTrack(name: String)
    case deleteTrack(guid: String)
    case createFolder(name: String, childGUIDs: [String])
    case unfolder(guid: String)
    case sendRoute(guid: String, destinationGUID: String, enabled: Bool)
    case masterSend(guid: String, enabled: Bool)
    case clearSends(guid: String)
    case setSend(guid: String, destinationGUID: String, index: Int, volumeLinear: Double, muted: Bool, mode: Int, mono: Bool, pan: Double)
    case removeSend(guid: String, destinationGUID: String, index: Int)
    case undo
    case redo

    func encoded() -> String {
        switch self {
        case let .rename(guid, name):
            return ["RENAME", guid, name].map(escapeTrackCommandField).joined(separator: "\t")
        case let .color(guid, red, green, blue):
            return ["COLOR", guid, String(red), String(green), String(blue)].map(escapeTrackCommandField).joined(separator: "\t")
        case let .clearColor(guid):
            return ["CLEAR_COLOR", guid].map(escapeTrackCommandField).joined(separator: "\t")
        case let .addFX(guid, fxName, alias):
            return ["ADD_FX", guid, fxName, alias].map(escapeTrackCommandField).joined(separator: "\t")
        case let .moveFX(guid, from, to, expectedName):
            return ["MOVE_FX", guid, String(from), String(to), expectedName].map(escapeTrackCommandField).joined(separator: "\t")
        case let .removeFX(guid, index, expectedName):
            return ["REMOVE_FX", guid, String(index), expectedName].map(escapeTrackCommandField).joined(separator: "\t")
        case let .setFXEnabled(guid, index, enabled, expectedName):
            return ["SET_FX_ENABLED", guid, String(index), enabled ? "1" : "0", expectedName].map(escapeTrackCommandField).joined(separator: "\t")
        case let .addMasterFX(fxName, alias):
            return ["MASTER_ADD_FX", "", fxName, alias].map(escapeTrackCommandField).joined(separator: "\t")
        case let .moveMasterFX(from, to, expectedName):
            return ["MASTER_MOVE_FX", "", String(from), String(to), expectedName].map(escapeTrackCommandField).joined(separator: "\t")
        case let .removeMasterFX(index, expectedName):
            return ["MASTER_REMOVE_FX", "", String(index), expectedName].map(escapeTrackCommandField).joined(separator: "\t")
        case let .setMasterFXEnabled(index, enabled, expectedName):
            return ["MASTER_SET_FX_ENABLED", "", String(index), enabled ? "1" : "0", expectedName].map(escapeTrackCommandField).joined(separator: "\t")
        case let .selectTrack(guid):
            return ["SELECT_TRACK", guid].map(escapeTrackCommandField).joined(separator: "\t")
        case let .insertTrack(name):
            return ["INSERT_TRACK", "", name].map(escapeTrackCommandField).joined(separator: "\t")
        case let .deleteTrack(guid):
            return ["DELETE_TRACK", guid].map(escapeTrackCommandField).joined(separator: "\t")
        case let .createFolder(name, childGUIDs):
            return ["CREATE_FOLDER", "", name, childGUIDs.joined(separator: "|")].map(escapeTrackCommandField).joined(separator: "\t")
        case let .unfolder(guid):
            return ["UNFOLDER", guid].map(escapeTrackCommandField).joined(separator: "\t")
        case let .sendRoute(guid, destinationGUID, enabled):
            return ["SEND_ROUTE", guid, destinationGUID, enabled ? "1" : "0"].map(escapeTrackCommandField).joined(separator: "\t")
        case let .masterSend(guid, enabled):
            return ["MASTER_SEND", guid, enabled ? "1" : "0"].map(escapeTrackCommandField).joined(separator: "\t")
        case let .clearSends(guid):
            return ["CLEAR_SENDS", guid].map(escapeTrackCommandField).joined(separator: "\t")
        case let .setSend(guid, destinationGUID, index, volumeLinear, muted, mode, mono, pan):
            return ["SET_SEND", guid, destinationGUID, String(index), String(volumeLinear),
                    muted ? "1" : "0", String(mode), mono ? "1" : "0", String(pan)]
                .map(escapeTrackCommandField).joined(separator: "\t")
        case let .removeSend(guid, destinationGUID, index):
            return ["REMOVE_SEND", guid, destinationGUID, String(index)]
                .map(escapeTrackCommandField).joined(separator: "\t")
        case .undo:
            return "UNDO"
        case .redo:
            return "REDO"
        }
    }
}

private func escapeTrackCommandField(_ value: String) -> String {
    value.replacingOccurrences(of: "%", with: "%25")
        .replacingOccurrences(of: "\t", with: "%09")
        .replacingOccurrences(of: "\n", with: "%0A")
        .replacingOccurrences(of: "\r", with: "%0D")
}

private extension ReaperTrackCommand {
    var isMasterFX: Bool {
        switch self {
        case .addMasterFX, .moveMasterFX, .removeMasterFX, .setMasterFXEnabled:
            return true
        default:
            return false
        }
    }
}

@MainActor
final class PlaybackState: ObservableObject {
    @Published var playingID: UUID?
    @Published var isPlaying = false
    @Published var isPreparing = false
    @Published var previewGainDB: Double = 0
    @Published var previewVolume: Float = 1
    @Published var audioDevices: [AudioOutputDevice] = AudioOutputDevices.available()
    @Published var selectedOutputID = UserDefaults.standard.string(forKey: PersistenceKeys.outputDevice) ?? AudioOutputDevice.systemDefault.id
}

@MainActor
final class PlaybackPosition: ObservableObject {
    @Published var currentTime: TimeInterval = 0
    @Published var isSeeking = false
}

@MainActor
final class SessionModel: ObservableObject {
    // Process-scoped flag: a fresh app launch gets one welcome presentation,
    // while restoring a minimized window in the same process does not.
    var hasPresentedWelcomeThisLaunch = false
    @Published var assets: [AudioAsset] = [] {
        didSet {
            markProjectDirty()
            handleAssetIDChange()
        }
    }
    @Published var groups: [MixGroup] = SessionModel.loadStored(
        [MixGroup].self,
        key: PersistenceKeys.mixGroups,
        defaultValue: SessionModel.defaultGroups
    ) {
        didSet { markProjectDirty() }
    }
    @Published var selectedID: UUID?
    @Published var selectedForBatch: Set<UUID> = []
    @Published var isImporting = false
    @Published var importProgress = 0.0
    @Published var importCompleted = 0
    @Published var importTotal = 0
    @Published var importCurrentFilename = ""
    @Published var importFailureCount = 0
    @Published var isReaperImporting = false
    @Published var reaperImportProgress = 0.0
    @Published var reaperImportCompleted = 0
    @Published var reaperImportTotal = 0
    @Published var reaperImportCurrentFile = ""
    @Published var trackOperationPending = false
    @Published var bridgeNeedsRestart = false
    let playback = PlaybackState()
    let playbackPosition = PlaybackPosition()
    @Published var darkMode: Bool = UserDefaults.standard.object(forKey: PersistenceKeys.darkMode) as? Bool ?? true {
        didSet { UserDefaults.standard.set(darkMode, forKey: PersistenceKeys.darkMode) }
    }
    @Published var status = "导入音频开始整理" {
        didSet { statusUpdatedAt = Date() }
    }
    @Published var reaperReady = false
    @Published var bridgeInstalled = FileManager.default.fileExists(
        atPath: AppPaths.bridgeDirectory.appendingPathComponent("reaper_bridge.lua").path
    )
    @Published var templateName = "未载入模板"
    @Published var reaperTracks: [String] = []
    /// Mix names currently present in REAPER. Green sidebar entries are the
    /// groups the app can see in the active project right now.
    @Published private(set) var detectedReaperMixNames: Set<String> = []
    @Published var monitoredTracks: [TrackSnapshot] = []
    @Published var reaperPlugins: [PluginSnapshot] = []
    @Published var favoritePluginIDs: Set<String> = Set(
        SessionModel.loadStored([String].self, key: PersistenceKeys.favoritePlugins, defaultValue: [])
    )
    @Published var recentPluginIDs: [String] = SessionModel.loadStored(
        [String].self, key: PersistenceKeys.recentPlugins, defaultValue: []
    )
    @Published private(set) var pluginVendorDisplayNames: [String: String] = [:]
    @Published private(set) var pluginCatalogRefresh = PluginCatalogRefreshState()
    private(set) var pluginCatalogIndex = PluginCatalogIndex()
    @Published var recentActivity: [String] = []
    @Published var fxChainPresets: [FXChainPreset] = SessionModel.loadStored([FXChainPreset].self, key: PersistenceKeys.fxChainPresets, defaultValue: [])
    @Published var batchRenamePresets: [BatchRenamePreset] = SessionModel.loadStored(
        [BatchRenamePreset].self,
        key: PersistenceKeys.batchRenamePresets,
        defaultValue: []
    ) {
        didSet { store(batchRenamePresets, key: PersistenceKeys.batchRenamePresets) }
    }
    @Published var audioTagRules: [AudioTagRule] = SessionModel.loadStored([AudioTagRule].self, key: PersistenceKeys.audioTagRules, defaultValue: []) {
        didSet { markProjectDirty() }
    }
    @Published var operationSnapshots: [TrackOperationSnapshot] = SessionModel.loadStored([TrackOperationSnapshot].self, key: PersistenceKeys.operationSnapshots, defaultValue: [])
    @Published var tagAssignmentHistory: [TagAssignmentRecord] = SessionModel.loadStored(
        [TagAssignmentRecord].self, key: PersistenceKeys.tagAssignmentHistory, defaultValue: []
    ) {
        didSet { markProjectDirty() }
    }
    @Published var currentProjectURL: URL?
    @Published var currentProjectName = "未命名工程"
    @Published private(set) var recentProjectPaths: [String] = SessionModel.loadStored(
        [String].self,
        key: PersistenceKeys.recentProjects,
        defaultValue: []
    )
    @Published var projectRevision = 0
    @Published private(set) var projectDirty = false
    @Published var isOpeningProject = false
    @Published var projectOpenProgress = 0.0
    @Published var projectOpenCompleted = 0
    @Published var projectOpenTotal = 0
    @Published var projectOpenCurrentFilename = ""
    @Published var projectOpenFailureCount = 0
    @Published var missingProjectAssets: [AppProjectAsset] = []
    @Published var isRelinkingMissingAssets = false
    @Published private(set) var appUndoAvailable = false
    @Published private(set) var appUndoLabel = ""
    @Published private(set) var appRedoAvailable = false
    @Published private(set) var appRedoLabel = ""
    @Published var reaperCPU: Double?
    @Published var reaperCanUndo = false
    @Published var reaperCanRedo = false
    @Published var reaperUndoEntries = 0
    @Published var reaperUndoDescription = ""
    @Published var reaperRedoDescription = ""
    @Published private(set) var masterBus = MasterBusSnapshot()
    @Published private(set) var duplicateScanPhase: DuplicateScanPhase = .idle
    @Published private(set) var duplicateGroups: [MaterialDuplicateGroup] = []
    @Published private(set) var duplicateScanCompleted = 0
    @Published private(set) var duplicateScanTotal = 0
    @Published private(set) var duplicateScanFailed = 0
    @Published private(set) var duplicateScanCurrentFile = ""
    /// Colors applied during this process run. Session-only: never persisted.
    @Published private(set) var recentTrackColors: [TrackColorValue] = []
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var playbackGainUnit: AVAudioUnitEQ?
    private var playingFile: AVAudioFile?
    private var playbackOffset: TimeInterval = 0
    private var importTask: Task<Void, Never>?
    private var projectLoadTask: Task<Void, Never>?
    private var missingRelinkTask: Task<Void, Never>?
    private var recoveryTask: Task<Void, Never>?
    private var duplicateScanTask: Task<Void, Never>?
    private var duplicateScanToken = UUID()
    private var duplicateScanAssetIDs: Set<UUID> = []
    private var isApplyingProject = false
    private var hasCheckedRecovery = false
    private var hasUnresolvedRecovery = false
    private var openingRecovery = false
    private var playbackRequestID = UUID()
    private var previousCPU: (nanoseconds: UInt64, date: Date)?
    private var cpuPID: pid_t?
    private var reaperProcess: NSRunningApplication?
    private var lastCPUSample = Date.distantPast
    private var statusUpdatedAt = Date()
    private var previousBridgeVersion: Int?
    private var bridgeVersionBeforeLast: Int?
    private var bridgeVersionChangeAt: Date?
    private var lastStateStamp: FileStamp?
    private var lastPluginCatalogStamp: FileStamp?
    private var suppressedGroupNames: Set<String> = Set(
        SessionModel.loadStored([String].self, key: PersistenceKeys.suppressedMixGroups, defaultValue: [])
    )

    private struct FileStamp: Equatable {
        let date: Date
        let size: Int
    }

    private struct DuplicateScanEntry: Sendable {
        let id: UUID
        let url: URL
    }

    private struct AppUndoSnapshot {
        let label: String
        let assets: [AudioAsset]
        let missingProjectAssets: [AppProjectAsset]
        let groups: [MixGroup]
        let audioTagRules: [AudioTagRule]
        let tagAssignmentHistory: [TagAssignmentRecord]
        let suppressedGroupNames: Set<String>
        let selectedID: UUID?
        let selectedForBatch: Set<UUID>
    }

    private var appUndoStack: [AppUndoSnapshot] = []
    private var appRedoStack: [AppUndoSnapshot] = []
    private let appUndoLimit = 30
    private let recoveryEnabled = ProcessInfo.processInfo.environment["REAPERPREP_DISABLE_RECOVERY"] != "1"

    struct TrackSendSnapshot: Identifiable, Hashable {
        let index: Int
        let destinationGUID: String
        let volumeLinear: Double
        let isMuted: Bool
        let mode: Int
        let isMono: Bool
        let pan: Double
        var id: String { "\(index)|\(destinationGUID)" }

        var gainDB: Double {
            volumeLinear <= 0 ? -120 : 20 * log10(volumeLinear)
        }

        var modeTitle: String {
            switch mode {
            case 0: return "推子后（声像后）"
            case 1: return "Pre-Fader (Pre-FX)"
            case 2: return "推子前（旧）"
            case 3: return "推子前（效果后）"
            case 8: return "Pre-Receive (media and monitoring only)"
            default: return "模式 \(mode)"
            }
        }
    }

    struct TrackSnapshot: Identifiable, Hashable {
        let index: Int
        let guid: String
        let name: String
        let channels: Int
        let fxCount: Int
        let hasCustomColor: Bool
        let colorRed: Int
        let colorGreen: Int
        let colorBlue: Int
        let depth: Int
        let parentGUID: String?
        let routes: String
        let routeGUIDs: [String]
        let sendsToMaster: Bool
        let fxNames: [String]
        var fxEnabled: [Bool] = []
        var isSelected: Bool = false
        var sends: [TrackSendSnapshot] = []
        var id: String { guid }

        /// Folder children send to their parent, not to the master bus. The
        /// bridge reports "MASTER" for the master/parent send, so label it
        /// correctly when the track lives inside a folder.
        var routeDescription: String {
            guard parentGUID != nil else { return routes }
            if routes == "MASTER" { return "父级文件夹" }
            let suffix = " → MASTER"
            if routes.hasSuffix(suffix) {
                return String(routes.dropLast(suffix.count)) + " → 父级文件夹"
            }
            return routes
        }
    }

    struct MasterBusSnapshot: Equatable {
        var fxNames: [String] = []
        var fxEnabled: [Bool] = []

        var fxCount: Int { fxNames.count }
        var isEmpty: Bool { fxNames.isEmpty }
    }

    struct BatchRenameRule: Hashable, Codable {
        static let allowedStartRange = 1...9999

        var mode: BatchRenameMode = .prefix
        var text = ""
        var findText = ""
        var replaceText = ""
        var start = 1
        var numberStyle: BatchRenameNumberStyle = .arabicPadded
        var uniformName = ""

        func name(for originalName: String, ordinal: Int) -> String {
            switch mode {
            case .prefix:
                return text + originalName
            case .suffix:
                return originalName + text
            case .replace:
                return findText.isEmpty
                    ? originalName
                    : originalName.replacingOccurrences(
                        of: findText,
                        with: replaceText,
                        options: .caseInsensitive
                    )
            case .sequence:
                let number = sequenceNumber(ordinal)
                return text.isEmpty ? number : "\(text) \(number)"
            case .orderedPrefix:
                let number = sequenceNumber(ordinal)
                return text.isEmpty
                    ? "\(number) \(originalName)"
                    : "\(text) \(number) \(originalName)"
            case .uniform:
                return uniformName
            }
        }

        func commands(for tracks: [TrackSnapshot]) -> [ReaperTrackCommand] {
            tracks.enumerated().map { ordinal, track in
                .rename(guid: track.guid, name: name(for: track.name, ordinal: ordinal))
            }
        }

        func validationError(for tracks: [TrackSnapshot]) -> String? {
            guard !tracks.isEmpty else { return "请先勾选轨道" }
            if let structuralError = structuralValidationError() {
                return structuralError
            }
            if mode.usesNumbering {
                let (last, overflow) = start.addingReportingOverflow(max(0, tracks.count - 1))
                if overflow || last > Self.allowedStartRange.upperBound {
                    return "编号超过上限 9999，请减小起始序号"
                }
            }
            if mode == .uniform
                && uniformName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "统一名称不能为空"
            }
            var hasChange = false
            for (ordinal, track) in tracks.enumerated() {
                let newName = name(for: track.name, ordinal: ordinal)
                if newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return "生成的轨道名称不能为空"
                }
                if newName != track.name { hasChange = true }
            }
            if !hasChange { return "所有生成名称均与原名相同" }
            return nil
        }

        /// Checks that do not depend on the tracks being renamed, so a preset
        /// can be saved even while the selection is empty or temporarily changed.
        func structuralValidationError() -> String? {
            if mode.usesNumbering {
                guard Self.allowedStartRange.contains(start) else {
                    return "起始序号必须在 1 到 9999 之间"
                }
            }
            if mode == .uniform
                && uniformName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "统一名称不能为空"
            }
            return nil
        }

        private var resolvedStart: Int { max(1, start) }

        private func sequenceNumber(_ ordinal: Int) -> String {
            let (value, overflow) = resolvedStart.addingReportingOverflow(ordinal)
            return numberStyle.numberText(for: overflow ? Int.max : value)
        }
    }

    struct BatchRenamePreset: Identifiable, Hashable, Codable {
        let id: UUID
        var name: String
        var rule: BatchRenameRule
    }

    struct PluginSnapshot: Identifiable, Hashable {
        let fxName: String
        let ident: String
        var id: String { ident + "|" + fxName }
        var isInstrument: Bool {
            guard let token = Self.prefixToken(fxName) ?? Self.prefixToken(ident) else { return false }
            return token.hasSuffix("I")
        }
        var format: String {
            guard let token = Self.prefixToken(fxName) ?? Self.prefixToken(ident) else { return "FX" }
            let base = token.hasSuffix("I") ? String(token.dropLast()) : token
            switch base {
            case "VST3": return "VST3"
            case "VST", "VST2": return "VST"
            case "AU": return "AU"
            case "JS": return "JS"
            case "CLAP": return "CLAP"
            case "DX": return "DX"
            default: return "FX"
            }
        }
        /// REAPER's plugin identifiers resolve unambiguously in
        /// TrackFX_AddByName, unlike localized or duplicate display names.
        var insertName: String { ident.isEmpty ? fxName : ident }
        static let unknownVendor = "未标注厂商"
        private static let stockJSFolders: Set<String> = [
            "analysis", "delay", "dynamics", "filters", "guitar", "IX", "Liteon",
            "loopsamplers", "loser", "meters", "midi", "misc", "pitch",
            "synthesis", "utility", "video", "waveform", "sstillwell"
        ]

        var vendor: String {
            let fmt = format
            if fmt == "JS" {
                if let jsVendor = Self.jsVendor(ident: ident) { return jsVendor }
            } else if let identVendor = Self.identifierVendor(ident, format: fmt) {
                return identVendor
            }
            if let candidate = Self.trailingParentheticalGroups(fxName).first(where: { !Self.isDescriptor($0) }) {
                return candidate
            }
            if fmt != "JS", let identVendor = Self.identifierVendor(ident, format: fmt) {
                return identVendor
            }
            return fmt
        }

        var vendorDisplayName: String {
            let value = vendor.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty, value.caseInsensitiveCompare(format) != .orderedSame else {
                return Self.unknownVendor
            }
            return value
        }

        private static func identifierVendor(_ ident: String, format: String) -> String? {
            guard let colon = ident.firstIndex(of: ":") else { return nil }
            let prefix = String(ident[..<colon]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !prefix.isEmpty, !prefix.contains("/"), !prefix.contains("\\") else { return nil }
            guard prefixToken(ident) == nil else { return nil }
            guard prefix.caseInsensitiveCompare(format) != .orderedSame else { return nil }
            return prefix
        }

        private static func jsVendor(ident: String) -> String? {
            let normalized = ident.replacingOccurrences(of: "\\", with: "/")
            guard let first = normalized.split(separator: "/").first else { return nil }
            let folder = String(first).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !folder.isEmpty else { return nil }
            if stockJSFolders.contains(folder) { return "Cockos" }
            return folder
        }

        private static func trailingParentheticalGroups(_ value: String) -> [String] {
            var groups: [String] = []
            var index = value.endIndex
            while index > value.startIndex {
                while index > value.startIndex, value[value.index(before: index)] == " " {
                    index = value.index(before: index)
                }
                guard index > value.startIndex, value[value.index(before: index)] == ")" else { break }
                var depth = 0
                var cursor = index
                var openIndex: String.Index?
                while cursor > value.startIndex {
                    cursor = value.index(before: cursor)
                    let character = value[cursor]
                    if character == ")" {
                        depth += 1
                    } else if character == "(" {
                        depth -= 1
                        if depth == 0 {
                            openIndex = cursor
                            break
                        }
                    }
                }
                guard let open = openIndex else { break }
                let content = String(value[value.index(after: open)..<value.index(before: index)])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !content.isEmpty { groups.append(content) }
                index = open
            }
            return groups
        }

        private static func isDescriptor(_ value: String) -> Bool {
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower.isEmpty { return true }
            if ["mono", "stereo", "lcr", "5.1", "7.1", "atmos", "vst", "vst2", "vst3",
                "au", "js", "clap", "dx", "fx", "instrument", "乐器", "效果"].contains(lower) {
                return true
            }
            if lower.hasSuffix(" out") {
                let head = lower.dropLast(4)
                if !head.isEmpty, head.allSatisfy({ $0.isNumber || $0 == "-" || $0 == ">" || $0 == " " }) {
                    return true
                }
            }
            if lower.hasSuffix(" in") {
                let head = lower.dropLast(3)
                if !head.isEmpty, head.allSatisfy({ $0.isNumber || $0 == "-" || $0 == ">" || $0 == " " }) {
                    return true
                }
            }
            if lower.hasSuffix("ch") {
                let head = lower.dropLast(2)
                if !head.isEmpty, head.allSatisfy({ $0.isNumber || $0 == "-" || $0 == ">" || $0 == " " }) {
                    return true
                }
            }
            return false
        }

        private static let knownPrefixes: Set<String> = [
            "VST3", "VST3I", "VST", "VST2", "VSTI", "AU", "AUI",
            "JS", "CLAP", "CLAPI", "DX", "DXI", "REWIRE", "LV2", "LADSPA"
        ]

        private static func prefixToken(_ value: String) -> String? {
            guard let colon = value.firstIndex(of: ":"), colon > value.startIndex else { return nil }
            let token = value[..<colon].uppercased()
            return knownPrefixes.contains(token) ? token : nil
        }
    }

    /// Precomputed plugin-library views. The catalog is small enough to keep in
    /// memory, but rebuilding vendor groups and lowercased search keys on every
    /// SwiftUI body evaluation adds noticeable latency with thousands of plugins.
    struct PluginCatalogIndex: Equatable, Sendable {
        struct SearchFields: Equatable, Sendable {
            let name: String
            let ident: String
            let vendor: String
        }

        static let formatFilters = ["全部", "VST3", "VST", "AU", "JS", "CLAP", "DX", "乐器", "其他"]

        let plugins: [PluginSnapshot]
        let pluginsByID: [String: PluginSnapshot]
        let searchFields: [String: SearchFields]
        let pluginsByFormat: [String: [PluginSnapshot]]
        let vendorsByFormat: [String: [String]]

        init(plugins: [PluginSnapshot] = [], vendorNames: [String: String] = [:]) {
            self.plugins = plugins
            var byID: [String: PluginSnapshot] = [:]
            var fields: [String: SearchFields] = [:]
            for plugin in plugins {
                byID[plugin.id] = plugin
                fields[plugin.id] = SearchFields(
                    name: plugin.fxName.lowercased(),
                    ident: plugin.ident.lowercased(),
                    vendor: plugin.vendorDisplayName.lowercased()
                )
            }
            pluginsByID = byID
            searchFields = fields

            var byFormat: [String: [PluginSnapshot]] = [:]
            for filter in Self.formatFilters {
                let selection: [PluginSnapshot]
                switch filter {
                case "全部": selection = plugins
                case "乐器": selection = plugins.filter(\.isInstrument)
                case "其他": selection = plugins.filter { $0.format == "FX" }
                default: selection = plugins.filter { $0.format == filter }
                }
                byFormat[filter] = selection
            }
            pluginsByFormat = byFormat

            var vendorTables: [String: [String]] = [:]
            for filter in Self.formatFilters {
                let base = byFormat[filter] ?? []
                var counts: [String: [String: Int]] = [:]
                for plugin in base {
                    let display = vendorNames[plugin.id] ?? plugin.vendorDisplayName
                    counts[display.lowercased(), default: [:]][display, default: 0] += 1
                }
                let vendors = counts.values.compactMap { entries -> String? in
                    entries.max { lhs, rhs in
                        if lhs.value != rhs.value { return lhs.value < rhs.value }
                        return lhs.key > rhs.key
                    }?.key
                }.sorted { lhs, rhs in
                    if lhs == PluginSnapshot.unknownVendor { return false }
                    if rhs == PluginSnapshot.unknownVendor { return true }
                    return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
                }
                vendorTables[filter] = vendors
            }
            vendorsByFormat = vendorTables
        }

        func plugins(for filter: String) -> [PluginSnapshot] {
            pluginsByFormat[filter] ?? plugins
        }

        func vendors(for filter: String) -> [String] {
            vendorsByFormat[filter] ?? []
        }
    }

    private static let maxTagAssignmentHistory = 300

    static let defaultGroups: [MixGroup] = [
        MixGroup(id: "OVERHEAD MIX", name: "OVERHEAD MIX"),
        MixGroup(id: "KICK MIX", name: "KICK MIX"),
        MixGroup(id: "SNARE MIX", name: "SNARE MIX"),
        MixGroup(id: "TOM MIX", name: "TOM MIX"),
        MixGroup(id: "CYMBAL MIX", name: "CYMBAL MIX"),
        MixGroup(id: "DR ROOM MIX", name: "DR ROOM MIX"),
        MixGroup(id: "DRUM FX", name: "DRUM FX"),
        MixGroup(id: "BASS MIX", name: "BASS MIX"),
        MixGroup(id: "GTR MIX", name: "GTR MIX"),
        MixGroup(id: "AGR MIX", name: "AGR MIX"),
        MixGroup(id: "KB MIX", name: "KB MIX"),
        MixGroup(id: "ACOUSTIC PIANO MIX", name: "ACOUSTIC PIANO MIX"),
        MixGroup(id: "SYNTH MIX", name: "SYNTH MIX"),
        MixGroup(id: "STRING MIX", name: "STRING MIX"),
        MixGroup(id: "HORN MIX", name: "HORN MIX"),
        MixGroup(id: "VOC MIX", name: "VOC MIX"),
        MixGroup(id: "BV MIX", name: "BV MIX"),
        MixGroup(id: "FXS MIX", name: "FXS MIX")
    ]

    var selectedAsset: AudioAsset? { assets.first(where: { $0.id == selectedID }) }

    private func markProjectDirty() {
        guard !isApplyingProject else { return }
        if !projectDirty { projectDirty = true }
        scheduleRecoverySave()
    }

    private func handleAssetIDChange() {
        let ids = Set(assets.map(\.id))
        guard ids != duplicateScanAssetIDs else { return }
        invalidateDuplicateScan(assetIDs: ids)
    }

    private func invalidateDuplicateScan(assetIDs: Set<UUID>? = nil) {
        duplicateScanTask?.cancel()
        duplicateScanTask = nil
        duplicateScanToken = UUID()
        if let assetIDs { duplicateScanAssetIDs = assetIDs }
        guard duplicateScanPhase != .idle else { return }
        duplicateScanPhase = .idle
        duplicateGroups = []
        duplicateScanCompleted = 0
        duplicateScanTotal = 0
        duplicateScanFailed = 0
        duplicateScanCurrentFile = ""
    }

    // MARK: - App-local undo / redo

    private func makeAppUndoSnapshot(label: String) -> AppUndoSnapshot {
        AppUndoSnapshot(
            label: label,
            assets: assets,
            missingProjectAssets: missingProjectAssets,
            groups: groups,
            audioTagRules: audioTagRules,
            tagAssignmentHistory: tagAssignmentHistory,
            suppressedGroupNames: suppressedGroupNames,
            selectedID: selectedID,
            selectedForBatch: selectedForBatch
        )
    }

    private func pushAppUndo(_ snapshot: AppUndoSnapshot) {
        appUndoStack.append(snapshot)
        if appUndoStack.count > appUndoLimit { appUndoStack.removeFirst() }
        appRedoStack.removeAll()
        updateAppUndoState()
    }

    private func updateAppUndoState() {
        appUndoAvailable = !appUndoStack.isEmpty
        appUndoLabel = appUndoStack.last?.label ?? ""
        appRedoAvailable = !appRedoStack.isEmpty
        appRedoLabel = appRedoStack.last?.label ?? ""
    }

    private func clearAppUndoHistory() {
        appUndoStack.removeAll()
        appRedoStack.removeAll()
        updateAppUndoState()
    }

    private func applyAppUndoSnapshot(_ snapshot: AppUndoSnapshot) {
        if let playingID = playback.playingID,
           !snapshot.assets.contains(where: { $0.id == playingID }) {
            stopPlayback()
        }
        isApplyingProject = true
        assets = snapshot.assets
        missingProjectAssets = snapshot.missingProjectAssets
        groups = snapshot.groups
        audioTagRules = snapshot.audioTagRules
        tagAssignmentHistory = snapshot.tagAssignmentHistory
        suppressedGroupNames = snapshot.suppressedGroupNames
        selectedID = snapshot.selectedID
        selectedForBatch = snapshot.selectedForBatch
        isApplyingProject = false
        projectDirty = true
        persistGroups()
        persistSuppression()
        store(audioTagRules, key: PersistenceKeys.audioTagRules)
        persistTagAssignmentHistory()
        scheduleRecoverySave()
    }

    func undoAppOperation() {
        guard !isOpeningProject, !isImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再撤销"
            return
        }
        guard let snapshot = appUndoStack.popLast() else {
            status = "没有可撤销的应用操作"
            updateAppUndoState()
            return
        }
        let current = makeAppUndoSnapshot(label: snapshot.label)
        appRedoStack.append(current)
        if appRedoStack.count > appUndoLimit { appRedoStack.removeFirst() }
        applyAppUndoSnapshot(snapshot)
        updateAppUndoState()
        status = "已撤销：\(snapshot.label)"
    }

    func redoAppOperation() {
        guard !isOpeningProject, !isImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再重做"
            return
        }
        guard let snapshot = appRedoStack.popLast() else {
            status = "没有可重做的应用操作"
            updateAppUndoState()
            return
        }
        let current = makeAppUndoSnapshot(label: snapshot.label)
        appUndoStack.append(current)
        if appUndoStack.count > appUndoLimit { appUndoStack.removeFirst() }
        applyAppUndoSnapshot(snapshot)
        updateAppUndoState()
        status = "已重做：\(snapshot.label)"
    }

    // MARK: - Recovery scheduling

    private func scheduleRecoverySave() {
        guard recoveryEnabled else { return }
        recoveryTask?.cancel()
        recoveryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.writeRecoveryIfNeeded()
        }
    }

    private static func loadStored<T: Decodable>(_ type: T.Type, key: String, defaultValue: T) -> T {
        guard let data = UserDefaults.standard.data(forKey: key) else { return defaultValue }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            persistenceLog.error("Failed to decode \(key, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return defaultValue
        }
    }

    private func store<T: Encodable>(_ value: T, key: String) {
        do {
            let data = try JSONEncoder().encode(value)
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            persistenceLog.error("Failed to encode \(key, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    func groupName(forID id: String) -> String? {
        groups.first(where: { $0.id == id })?.name
    }

    func group(forID id: String) -> MixGroup? {
        groups.first(where: { $0.id == id })
    }

    func resolvedGroupID(_ id: String) -> String? {
        AudioTagMatcher.resolveGroupID(id, in: groups)
    }

    static func isMixTrackName(_ name: String) -> Bool {
        let upper = name.uppercased()
        return upper.hasSuffix(" MIX") || upper == "DRUM FX"
    }

    func isGroupInReaper(_ group: MixGroup) -> Bool {
        detectedReaperMixNames.contains { MixGroupName.same($0, group.name) }
    }

    func isDefaultGroup(_ group: MixGroup) -> Bool {
        Self.defaultGroups.contains(where: { $0.id == group.id })
    }

    func tagRuleGroupName(_ group: String) -> String {
        if let id = resolvedGroupID(group) { return groupName(forID: id) ?? id }
        return group
    }

    private func historyTagName(_ tag: String) -> String {
        tag == AudioAsset.unassignedTag ? "未分配素材" : (groupName(forID: tag) ?? tag)
    }

    private func recordTagAssignment(asset: AudioAsset, fromTag: String, toTag: String,
                                     source: TagAssignmentSource, note: String = "",
                                     fromName: String? = nil, toName: String? = nil) {
        guard fromTag != toTag else { return }
        let record = TagAssignmentRecord(
            assetID: asset.id,
            filename: asset.filename,
            fromTag: fromTag,
            fromName: fromName ?? historyTagName(fromTag),
            toTag: toTag,
            toName: toName ?? historyTagName(toTag),
            source: source,
            note: note
        )
        tagAssignmentHistory.insert(record, at: 0)
        // Keep manual/batch records longer than noisy automatic re-tags.
        while tagAssignmentHistory.count > Self.maxTagAssignmentHistory,
              let index = tagAssignmentHistory.lastIndex(where: { $0.source == .automatic }) {
            tagAssignmentHistory.remove(at: index)
        }
        if tagAssignmentHistory.count > Self.maxTagAssignmentHistory {
            tagAssignmentHistory.removeLast(tagAssignmentHistory.count - Self.maxTagAssignmentHistory)
        }
    }

    private func persistTagAssignmentHistory() {
        store(tagAssignmentHistory, key: PersistenceKeys.tagAssignmentHistory)
    }

    func clearTagAssignmentHistory() {
        guard !tagAssignmentHistory.isEmpty else { return }
        let undo = makeAppUndoSnapshot(label: "清除分配记录")
        tagAssignmentHistory.removeAll()
        store([TagAssignmentRecord](), key: PersistenceKeys.tagAssignmentHistory)
        pushAppUndo(undo)
        status = "已清除标签分配记录"
    }

    private func hasGroup(idOrName: String, excluding id: String? = nil) -> Bool {
        groups.contains { group in
            group.id != id && (MixGroupName.same(group.id, idOrName) || MixGroupName.same(group.name, idOrName))
        }
    }

    private func removeSuppressedName(_ name: String) {
        suppressedGroupNames = suppressedGroupNames.filter { !MixGroupName.same($0, name) }
    }

    private func isSuppressedName(_ name: String) -> Bool {
        suppressedGroupNames.contains { MixGroupName.same($0, name) }
    }

    private func persistGroups() {
        store(groups, key: PersistenceKeys.mixGroups)
    }

    private func persistSuppression() {
        store(Array(suppressedGroupNames).sorted(), key: PersistenceKeys.suppressedMixGroups)
    }

    @discardableResult
    func renameGroup(id: String, to proposedName: String) -> Bool {
        guard !proposedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            status = "Mix 分组名称不能为空"
            return false
        }
        guard let name = MixGroupName.normalized(proposedName) else {
            status = "Mix 分组名称需以 MIX 结尾（DRUM FX 除外）"
            return false
        }
        guard let index = groups.firstIndex(where: { $0.id == id }) else { return false }
        guard !hasGroup(idOrName: name, excluding: id) else {
            status = "已有同名 Mix 分组：\(name)"
            return false
        }
        let oldName = groups[index].name
        guard oldName != name else { return true }
        let undo = makeAppUndoSnapshot(label: "重命名分组")
        groups[index].name = name
        removeSuppressedName(name)
        persistGroups()
        persistSuppression()
        let retagged = refreshAutoTags(reason: "重命名 Mix 分组")
        pushAppUndo(undo)
        status = "已将 Mix 分组“\(oldName)”重命名为“\(name)”" + (retagged > 0 ? "，更新 \(retagged) 条自动标签" : "")
        return true
    }

    @discardableResult
    func addGroups(_ names: [String]) -> (added: Int, skipped: [String]) {
        let undo = makeAppUndoSnapshot(label: "添加分组")
        var added = 0
        var skipped: [String] = []
        for raw in names {
            guard let name = MixGroupName.normalized(raw) else {
                skipped.append(raw)
                continue
            }
            guard !hasGroup(idOrName: name) else { skipped.append(name); continue }
            groups.append(MixGroup(id: name, name: name))
            removeSuppressedName(name)
            added += 1
        }
        if added > 0 {
            persistGroups()
            persistSuppression()
            let retagged = refreshAutoTags(reason: "新增 Mix 分组")
            pushAppUndo(undo)
            status = "已添加 \(added) 个 Mix 分组" + (retagged > 0 ? "，更新 \(retagged) 条自动标签" : "")
        } else {
            status = "没有添加分组：名称需以 MIX 结尾且不能与现有分组重复"
        }
        return (added, skipped)
    }

    @discardableResult
    func deleteGroups(ids: Set<String>) -> Int {
        let removed = groups.filter { ids.contains($0.id) }
        guard !removed.isEmpty else { return 0 }
        let undo = makeAppUndoSnapshot(label: "删除分组")
        groups.removeAll { ids.contains($0.id) }
        for group in removed {
            // Suppress both the current name and the stable id so a renamed
            // discovered group is not recreated from its REAPER track name.
            suppressedGroupNames.insert(group.id)
            suppressedGroupNames.insert(group.name)
        }
        let removedNames = Dictionary(uniqueKeysWithValues: removed.map { ($0.id, $0.name) })
        for index in assets.indices where ids.contains(assets[index].tag) {
            let oldTag = assets[index].tag
            assets[index].tag = AudioAsset.unassignedTag
            recordTagAssignment(asset: assets[index], fromTag: oldTag, toTag: AudioAsset.unassignedTag,
                                source: .automatic, note: "删除 Mix 分组",
                                fromName: removedNames[oldTag], toName: "未分配素材")
        }
        audioTagRules.removeAll { ids.contains($0.group) }
        store(audioTagRules, key: PersistenceKeys.audioTagRules)
        persistGroups()
        persistSuppression()
        let retagged = refreshAutoTags(reason: "删除 Mix 分组")
        persistTagAssignmentHistory()
        pushAppUndo(undo)
        status = "已删除 \(removed.count) 个 Mix 分组" + (retagged > 0 ? "，更新 \(retagged) 条自动标签" : "")
        return removed.count
    }

    private func syncDiscoveredGroups(_ names: Set<String>) -> Int {
        var added = 0
        var existingFolded = Set(groups.flatMap { [MixGroupName.folded($0.id), MixGroupName.folded($0.name)] })
        for name in names.sorted() {
            let folded = MixGroupName.folded(name)
            guard !existingFolded.contains(folded), !isSuppressedName(name) else { continue }
            groups.append(MixGroup(id: name, name: name))
            existingFolded.insert(folded)
            added += 1
        }
        if added > 0 { persistGroups() }
        return added
    }

    func saveFXChainPreset(name: String, fxNames: [String]) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, !fxNames.isEmpty else { return }
        fxChainPresets.insert(FXChainPreset(name: cleaned, fxNames: fxNames), at: 0)
        store(fxChainPresets, key: PersistenceKeys.fxChainPresets)
        status = "已保存 FX 链预设：\(cleaned)"
    }

    func deleteFXChainPreset(_ preset: FXChainPreset) {
        fxChainPresets.removeAll { $0.id == preset.id }
        store(fxChainPresets, key: PersistenceKeys.fxChainPresets)
    }

    func batchRenamePreset(named name: String) -> BatchRenamePreset? {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return batchRenamePresets.first {
            $0.name.localizedCaseInsensitiveCompare(cleaned) == .orderedSame
        }
    }

    @discardableResult
    func saveBatchRenamePreset(name: String, rule: BatchRenameRule) -> Bool {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            status = "预设名称不能为空"
            return false
        }
        if let error = rule.structuralValidationError() {
            status = "无法保存命名预设：\(error)"
            return false
        }
        if let index = batchRenamePresets.firstIndex(where: {
            $0.name.localizedCaseInsensitiveCompare(cleaned) == .orderedSame
        }) {
            let id = batchRenamePresets[index].id
            batchRenamePresets[index] = BatchRenamePreset(id: id, name: cleaned, rule: rule)
            status = "已更新命名预设：\(cleaned)"
        } else {
            batchRenamePresets.insert(
                BatchRenamePreset(id: UUID(), name: cleaned, rule: rule),
                at: 0
            )
            status = "已保存命名预设：\(cleaned)"
        }
        return true
    }

    func deleteBatchRenamePreset(_ preset: BatchRenamePreset) {
        batchRenamePresets.removeAll { $0.id == preset.id }
        status = "已删除命名预设：\(preset.name)"
    }

    func addAudioTagRule(keyword: String, group: String) {
        let cleaned = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let groupID = resolvedGroupID(group) else { return }
        let undo = makeAppUndoSnapshot(label: "修改标签规则")
        if let index = audioTagRules.firstIndex(where: { MixGroupName.same($0.keyword, cleaned) }) {
            audioTagRules[index].group = groupID
            audioTagRules[index].enabled = true
            store(audioTagRules, key: PersistenceKeys.audioTagRules)
            let retagged = refreshAutoTags(reason: "更新标签规则")
            pushAppUndo(undo)
            status = "已更新标签规则：\(cleaned) → \(groupName(forID: groupID) ?? groupID)"
                + (retagged > 0 ? "，更新 \(retagged) 条自动标签" : "")
            return
        }
        audioTagRules.append(AudioTagRule(keyword: cleaned, group: groupID))
        store(audioTagRules, key: PersistenceKeys.audioTagRules)
        let retagged = refreshAutoTags(reason: "新增标签规则")
        pushAppUndo(undo)
        status = "已添加标签规则：\(cleaned) → \(groupName(forID: groupID) ?? groupID)"
            + (retagged > 0 ? "，更新 \(retagged) 条自动标签" : "")
    }

    func deleteAudioTagRule(_ rule: AudioTagRule) {
        guard audioTagRules.contains(where: { $0.id == rule.id }) else { return }
        let undo = makeAppUndoSnapshot(label: "删除标签规则")
        audioTagRules.removeAll { $0.id == rule.id }
        store(audioTagRules, key: PersistenceKeys.audioTagRules)
        let retagged = refreshAutoTags(reason: "删除标签规则")
        pushAppUndo(undo)
        status = "已删除标签规则" + (retagged > 0 ? "，更新 \(retagged) 条自动标签" : "")
    }

    /// Best current group for a filename. User rules win; otherwise the
    /// filename category is matched against the groups currently in the app,
    /// preferring groups that exist in REAPER and have a similar name. The
    /// returned ID is unchanged from earlier versions; confidence is derived
    /// separately and never persisted.
    func autoTag(for filename: String) -> String? {
        autoMatchResult(for: filename)?.groupID
    }

    /// Resolve a filename to a group and its evidence. The assignment matches
    /// `autoTag(for:)`; a nil result means no candidate MIX (unassigned).
    func autoMatchResult(for filename: String) -> AudioMatchResult? {
        AudioTagMatcher.resolve(
            filename: filename,
            rules: audioTagRules,
            groups: groups,
            detectedReaperMixNames: detectedReaperMixNames
        )
    }

    /// Confidence is shown only for assets still owned by automatic matching
    /// and pointing at the group the current resolver would choose. Manual
    /// tags, explicitly unassigned files and stale tags have no confidence.
    func autoMatchResult(for asset: AudioAsset) -> AudioMatchResult? {
        guard asset.isAutoTagged, asset.tag != AudioAsset.unassignedTag else { return nil }
        guard let result = autoMatchResult(for: asset.baseName),
              result.groupID == asset.tag else { return nil }
        return result
    }

    /// Re-evaluate tags for assets that were tagged automatically. Manual tags
    /// and explicitly unassigned files are left alone.
    @discardableResult
    func refreshAutoTags(reason: String = "自动识别") -> Int {
        var changed = 0
        for index in assets.indices where assets[index].isAutoTagged {
            let newTag = autoTag(for: assets[index].baseName) ?? AudioAsset.unassignedTag
            let oldTag = assets[index].tag
            if oldTag != newTag {
                recordTagAssignment(asset: assets[index], fromTag: oldTag, toTag: newTag,
                                    source: .automatic, note: reason)
                assets[index].tag = newTag
                changed += 1
            }
        }
        if changed > 0 { persistTagAssignmentHistory() }
        return changed
    }

    @discardableResult
    func refreshAutoTagsFromUser() -> Int {
        clearAppUndoHistory()
        return refreshAutoTags(reason: "重新自动识别")
    }

    func applyFXChainPreset(_ preset: FXChainPreset, to tracks: [TrackSnapshot]) {
        guard !tracks.isEmpty else { status = "请选择至少一条目标轨道"; return }
        let commands = tracks.flatMap { track in preset.fxNames.map { ReaperTrackCommand.addFX(guid: track.guid, fxName: $0) } }
        applyTrackOperations(commands)
    }

    static func masterBusSnapshot(from fields: [String]) -> MasterBusSnapshot {
        guard fields.first == "MASTER",
              fields.count >= 4,
              let count = Int(fields[1]),
              count >= 0 else { return MasterBusSnapshot() }
        let names = fields[2].isEmpty ? [] : fields[2].components(separatedBy: "\u{001F}")
        let enabled = fields[3].isEmpty
            ? []
            : fields[3].components(separatedBy: "\u{001F}").map { $0 == "1" }
        guard count == names.count, count == enabled.count else { return MasterBusSnapshot() }
        return MasterBusSnapshot(fxNames: names, fxEnabled: enabled)
    }

    static func directMasterTrackCount(in tracks: [TrackSnapshot]) -> Int {
        tracks.filter { $0.parentGUID == nil && $0.sendsToMaster }.count
    }

    static func masterPresetCommands(for preset: FXChainPreset) -> [ReaperTrackCommand] {
        preset.fxNames.map { .addMasterFX(fxName: $0) }
    }

    static func masterCopyCommands(
        fxNames: [String],
        to tracks: [TrackSnapshot]
    ) -> [ReaperTrackCommand] {
        var seen = Set<String>()
        return tracks.flatMap { track -> [ReaperTrackCommand] in
            guard seen.insert(track.guid).inserted else { return [] }
            return fxNames.map { ReaperTrackCommand.addFX(guid: track.guid, fxName: $0) }
        }
    }

    static func trackSendSnapshot(from fields: [String]) -> (sourceGUID: String, send: TrackSendSnapshot)? {
        guard fields.first == "SEND", fields.count >= 9 else { return nil }
        let sourceGUID = fields[1]
        let destinationGUID = fields[2]
        guard !sourceGUID.isEmpty, !destinationGUID.isEmpty, let index = Int(fields[3]) else { return nil }
        return (
            sourceGUID,
            TrackSendSnapshot(
                index: index,
                destinationGUID: destinationGUID,
                volumeLinear: Double(fields[4]) ?? 1,
                isMuted: fields[5] == "1",
                mode: Int(fields[6]) ?? 0,
                isMono: fields[7] == "1",
                pan: Double(fields[8]) ?? 0
            )
        )
    }

    func applyFXChainPresetToMaster(_ preset: FXChainPreset) -> Bool {
        let commands = Self.masterPresetCommands(for: preset)
        guard !commands.isEmpty else { status = "预设没有可插入的 FX"; return false }
        return applyTrackOperations(commands)
    }

    @discardableResult
    func insertMasterPlugin(_ plugin: PluginSnapshot) -> Bool {
        let succeeded = applyTrackOperations([
            .addMasterFX(fxName: plugin.insertName, alias: plugin.fxName)
        ])
        if succeeded { recordPluginUse(plugin) }
        return succeeded
    }

    @discardableResult
    func moveMasterFX(from: Int, to: Int) -> Bool {
        guard from != to,
              masterBus.fxNames.indices.contains(from),
              masterBus.fxNames.indices.contains(to) else {
            status = "MASTER 插件位置已变化，请刷新后重试"
            return false
        }
        return applyTrackOperations([
            .moveMasterFX(from: from, to: to, expectedName: masterBus.fxNames[from])
        ])
    }

    @discardableResult
    func removeMasterFX(index: Int) -> Bool {
        guard masterBus.fxNames.indices.contains(index) else {
            status = "MASTER 插件位置已变化，请刷新后重试"
            return false
        }
        return applyTrackOperations([
            .removeMasterFX(index: index, expectedName: masterBus.fxNames[index])
        ])
    }

    @discardableResult
    func setMasterFXEnabled(index: Int, enabled: Bool) -> Bool {
        guard masterBus.fxNames.indices.contains(index) else {
            status = "MASTER 插件位置已变化，请刷新后重试"
            return false
        }
        return applyTrackOperations([
            .setMasterFXEnabled(index: index, enabled: enabled, expectedName: masterBus.fxNames[index])
        ])
    }

    @discardableResult
    func setAllMasterFX(enabled: Bool) -> Bool {
        let commands = masterBus.fxNames.indices.map {
            ReaperTrackCommand.setMasterFXEnabled(index: $0, enabled: enabled, expectedName: masterBus.fxNames[$0])
        }
        guard !commands.isEmpty else { status = "MASTER 没有 FX"; return false }
        return applyTrackOperations(commands)
    }

    @discardableResult
    func removeAllMasterFX() -> Bool {
        guard !masterBus.fxNames.isEmpty else { status = "MASTER 没有 FX"; return false }
        let alert = NSAlert()
        alert.messageText = "移除 MASTER 的全部 FX？"
        alert.informativeText = "将从 MASTER 移除 \(masterBus.fxNames.count) 个插件；整批可以作为一次 REAPER 撤销。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "移除全部 FX")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        let commands = masterBus.fxNames.indices.reversed().map {
            ReaperTrackCommand.removeMasterFX(index: $0, expectedName: masterBus.fxNames[$0])
        }
        return applyTrackOperations(commands)
    }

    @discardableResult
    func copyMasterFXChain(to tracks: [TrackSnapshot]) -> Bool {
        guard !masterBus.fxNames.isEmpty else { status = "MASTER 没有可复制的 FX"; return false }
        let commands = Self.masterCopyCommands(fxNames: masterBus.fxNames, to: tracks)
        guard !commands.isEmpty else { status = "请先勾选至少一条目标轨道"; return false }
        return applyTrackOperations(commands)
    }

    static func pluginInsertionTargets(
        selectedTracks: [TrackSnapshot],
        focusedTrack: TrackSnapshot?
    ) -> [TrackSnapshot] {
        if !selectedTracks.isEmpty { return selectedTracks }
        if let focusedTrack { return [focusedTrack] }
        return []
    }

    static func pluginInsertionCommands(
        for plugin: PluginSnapshot,
        on tracks: [TrackSnapshot]
    ) -> [ReaperTrackCommand] {
        var seen = Set<String>()
        return tracks.compactMap { track in
            guard seen.insert(track.guid).inserted else { return nil }
            return .addFX(guid: track.guid, fxName: plugin.insertName, alias: plugin.fxName)
        }
    }

    @discardableResult
    func insertPlugin(_ plugin: PluginSnapshot, on tracks: [TrackSnapshot]) -> Bool {
        let commands = Self.pluginInsertionCommands(for: plugin, on: tracks)
        guard !commands.isEmpty else {
            status = "请先勾选至少一条目标轨道"
            return false
        }
        let succeeded = applyTrackOperations(commands)
        if succeeded { recordPluginUse(plugin) }
        return succeeded
    }

    @discardableResult
    func copyFXChain(from source: TrackSnapshot, to targets: [TrackSnapshot]) -> Bool {
        guard !source.fxNames.isEmpty else { status = "来源轨道没有可复制的 FX"; return false }
        let destinations = targets.filter { $0.guid != source.guid }
        guard !destinations.isEmpty else { status = "请先勾选至少一条其他目标轨道"; return false }
        let commands = destinations.flatMap { target in
            source.fxNames.map { ReaperTrackCommand.addFX(guid: target.guid, fxName: $0) }
        }
        return applyTrackOperations(commands)
    }

    @discardableResult
    func setAllFX(enabled: Bool, on tracks: [TrackSnapshot]) -> Bool {
        let commands = tracks.flatMap { track in
            track.fxNames.indices.map {
                ReaperTrackCommand.setFXEnabled(guid: track.guid, index: $0, enabled: enabled, expectedName: track.fxNames[$0])
            }
        }
        guard !commands.isEmpty else { status = "所选轨道没有 FX"; return false }
        return applyTrackOperations(commands)
    }

    @discardableResult
    func removeAllFX(from tracks: [TrackSnapshot]) -> Bool {
        let targets = tracks.filter { !$0.fxNames.isEmpty }
        let total = targets.reduce(0) { $0 + $1.fxNames.count }
        guard !targets.isEmpty else { status = "所选轨道没有 FX"; return false }
        let alert = NSAlert()
        alert.messageText = "移除所选轨道的全部 FX？"
        alert.informativeText = "将从 \(targets.count) 条轨道移除 \(total) 个插件；整批可以作为一次 REAPER 撤销。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "移除全部 FX")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        let commands = targets.flatMap { track in
            track.fxNames.indices.reversed().map {
                ReaperTrackCommand.removeFX(guid: track.guid, index: $0, expectedName: track.fxNames[$0])
            }
        }
        return applyTrackOperations(commands)
    }

    @discardableResult
    func removeFX(_ track: TrackSnapshot, index: Int) -> Bool {
        guard track.fxNames.indices.contains(index) else { return false }
        return applyTrackOperations([
            .removeFX(guid: track.guid, index: index, expectedName: track.fxNames[index])
        ])
    }

    @discardableResult
    func setFXEnabled(_ track: TrackSnapshot, index: Int, enabled: Bool) -> Bool {
        guard track.fxNames.indices.contains(index) else { return false }
        return applyTrackOperations([
            .setFXEnabled(guid: track.guid, index: index, enabled: enabled, expectedName: track.fxNames[index])
        ])
    }

    @discardableResult
    func moveFX(_ track: TrackSnapshot, from: Int, to: Int) -> Bool {
        guard from != to, track.fxNames.indices.contains(from), track.fxNames.indices.contains(to) else {
            status = "插件位置已变化，请刷新后重试"
            return false
        }
        return applyTrackOperations([
            .moveFX(guid: track.guid, from: from, to: to, expectedName: track.fxNames[from])
        ])
    }

    @discardableResult
    func selectTrackInReaper(guid: String) -> Bool {
        guard monitoredTracks.contains(where: { $0.guid == guid }) else { return false }
        return applyTrackOperations([.selectTrack(guid: guid)])
    }

    func undoLastTrackOperation() {
        applyTrackOperations([.undo])
    }

    func redoLastTrackOperation() {
        applyTrackOperations([.redo])
    }

    @discardableResult
    func insertTrack(name: String) -> Bool {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { status = "轨道名称不能为空"; return false }
        return applyTrackOperations([.insertTrack(name: cleaned)])
    }

    private func isFolderParent(_ track: TrackSnapshot) -> Bool {
        monitoredTracks.contains { $0.parentGUID == track.guid }
    }

    static func folderParentGUIDs(in tracks: [TrackSnapshot]) -> Set<String> {
        let ids = Set(tracks.map(\.guid))
        return Set(tracks.compactMap(\.parentGUID)).intersection(ids)
    }

    private static func parentMap(in tracks: [TrackSnapshot]) -> [String: String] {
        var map: [String: String] = [:]
        map.reserveCapacity(tracks.count)
        for track in tracks {
            if let parentGUID = track.parentGUID {
                map[track.guid] = parentGUID
            }
        }
        return map
    }

    static func descendantCount(of guid: String, in tracks: [TrackSnapshot]) -> Int {
        guard folderParentGUIDs(in: tracks).contains(guid) else { return 0 }
        let parentByChild = parentMap(in: tracks)
        return tracks.reduce(0) { count, track in
            guard track.guid != guid else { return count }
            var current = track.guid
            var visited: Set<String> = [track.guid]
            while let parent = parentByChild[current] {
                if parent == guid { return count + 1 }
                guard visited.insert(parent).inserted else { break }
                current = parent
            }
            return count
        }
    }

    static func visibleTrackRows(
        _ tracks: [TrackSnapshot],
        collapsedFolderGUIDs: Set<String>,
        searchQuery: String
    ) -> [TrackSnapshot] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            return tracks.filter {
                $0.name.localizedCaseInsensitiveContains(query)
                    || $0.routes.localizedCaseInsensitiveContains(query)
                    || $0.fxNames.contains(where: { $0.localizedCaseInsensitiveContains(query) })
            }
        }
        guard !collapsedFolderGUIDs.isEmpty else { return tracks }
        let parentByChild = parentMap(in: tracks)
        return tracks.filter { track in
            var current = track.guid
            var visited: Set<String> = [track.guid]
            while let parent = parentByChild[current] {
                if parent == track.guid { break }
                if collapsedFolderGUIDs.contains(parent) { return false }
                guard visited.insert(parent).inserted else { break }
                current = parent
            }
            return true
        }
    }

    static func folderCreationError(for tracks: [TrackSnapshot], allTracks: [TrackSnapshot]) -> String? {
        let children = tracks.sorted { $0.index < $1.index }
        guard !children.isEmpty else { return "请先勾选要放入新文件夹的轨道" }
        let parentGUIDs = Set(allTracks.compactMap(\.parentGUID))
        if children.contains(where: { parentGUIDs.contains($0.guid) }) {
            return "只能把没有子轨的轨道包进新文件夹"
        }
        guard let first = children.first,
              children.allSatisfy({ $0.depth == first.depth && $0.parentGUID == first.parentGUID }) else {
            return "所选轨道必须位于同一文件夹层级"
        }
        let indices = children.map(\.index)
        guard indices == Array(indices[0]...indices[indices.count - 1]) else {
            return "所选轨道必须连续"
        }
        return nil
    }

    @discardableResult
    func createFolder(around childGUIDs: [String], name: String) -> Bool {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { status = "文件夹名称不能为空"; return false }
        let children = monitoredTracks.filter { childGUIDs.contains($0.guid) }.sorted { $0.index < $1.index }
        if let error = Self.folderCreationError(for: children, allTracks: monitoredTracks) {
            status = error
            return false
        }
        return applyTrackOperations([.createFolder(name: cleaned, childGUIDs: children.map(\.guid))])
    }

    @discardableResult
    func clearSends(_ tracks: [TrackSnapshot]) -> Bool {
        let targets = tracks.filter { !$0.routeGUIDs.isEmpty }.sorted { $0.index < $1.index }
        guard !targets.isEmpty else { status = "所选来源没有显式发送"; return false }
        let sendCount = targets.reduce(0) { $0 + $1.routeGUIDs.count }
        let alert = NSAlert()
        alert.messageText = "清空所选的 \(targets.count) 条轨道的显式发送？"
        alert.informativeText = "将移除共 \(sendCount) 条发送路由；MASTER / 父级基础输出和接收关系保持不变，整批可以作为一次 REAPER 撤销。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "清空发送")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        return applyTrackOperations(targets.map { .clearSends(guid: $0.guid) })
    }

    @discardableResult
    func setSendInfo(guid: String, destinationGUID: String, index: Int, volumeLinear: Double,
                     muted: Bool, mode: Int, mono: Bool, pan: Double) -> Bool {
        applyTrackOperations([.setSend(guid: guid, destinationGUID: destinationGUID, index: index,
                                        volumeLinear: volumeLinear, muted: muted, mode: mode, mono: mono, pan: pan)])
    }

    @discardableResult
    func removeSend(guid: String, destinationGUID: String, index: Int) -> Bool {
        applyTrackOperations([.removeSend(guid: guid, destinationGUID: destinationGUID, index: index)])
    }

    @discardableResult
    func unfolderTracks(_ tracks: [TrackSnapshot]) -> Bool {
        let folders = tracks.filter { isFolderParent($0) }
        guard !folders.isEmpty else { status = "所选轨道中没有文件夹父轨道"; return false }
        return applyTrackOperations(folders.map { .unfolder(guid: $0.guid) })
    }

    @discardableResult
    func deleteTracks(_ tracks: [TrackSnapshot]) -> Bool {
        guard !tracks.isEmpty else { return false }
        let targets = tracks.sorted { $0.index < $1.index }
        guard targets.allSatisfy({ !isFolderParent($0) }) else {
            status = "文件夹父轨道不能直接删除；请先取消文件夹"
            return false
        }
        let alert = NSAlert()
        alert.messageText = "删除所选的 \(targets.count) 条轨道？"
        alert.informativeText = "REAPER 会删除这些轨道及其中的媒体项；整批可以作为一次 REAPER 撤销。Mix 分组和应用内素材列表不会自动删除。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "删除轨道")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        return applyTrackOperations(targets.map { .deleteTrack(guid: $0.guid) })
    }

    func importAudio() {
        guard !isImporting, !isOpeningProject, !isRelinkingMissingAssets else {
            status = isOpeningProject ? "请等待工程打开完成" : "请等待当前操作完成后再导入"
            return
        }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "导入"
        guard panel.runModal() == .OK else { return }
        prepareImport(urls: panel.urls)
    }

    func importFolder() {
        guard !isImporting, !isOpeningProject, !isRelinkingMissingAssets else {
            status = isOpeningProject ? "请等待工程打开完成" : "请等待当前操作完成后再导入"
            return
        }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "导入文件夹"
        panel.message = "递归读取文件夹内可解码的音频文件。"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        prepareImport(urls: [folder])
    }

    func importDroppedURLs(_ urls: [URL]) {
        guard !isImporting, !isOpeningProject, !isRelinkingMissingAssets else {
            status = isOpeningProject ? "请等待工程打开完成" : "请等待当前操作完成后再导入"
            return
        }
        prepareImport(urls: urls)
    }

    nonisolated private static func normalizedImportPath(_ url: URL) -> String {
        url.standardizedFileURL.path.lowercased()
    }

    nonisolated private static func isAudioFile(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .audio)
    }

    nonisolated static func expandedImportURLs(_ urls: [URL]) -> [URL] {
        var result: [URL] = []
        var seen = Set<String>()
        func appendIfNew(_ url: URL) {
            let key = url.standardizedFileURL.path.lowercased()
            guard seen.insert(key).inserted else { return }
            result.append(url)
        }
        for url in urls {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
                guard let enumerator = FileManager.default.enumerator(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                ) else { continue }
                var files: [URL] = []
                for case let file as URL in enumerator {
                    guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey]),
                          values.isRegularFile == true,
                          Self.isAudioFile(file) else { continue }
                    files.append(file)
                }
                files.sort { $0.path.localizedCaseInsensitiveCompare($1.path) == .orderedAscending }
                for file in files { appendIfNew(file) }
            } else if Self.isAudioFile(url) {
                appendIfNew(url)
            }
        }
        return result
    }

    nonisolated static func duplicateImportURLs(_ urls: [URL], existing: [URL]) -> [URL] {
        let existingKeys = Set(existing.map { normalizedImportPath($0) })
        return urls.filter { existingKeys.contains(normalizedImportPath($0)) }
    }

    private func prepareImport(urls: [URL]) {
        let expanded = Self.expandedImportURLs(urls)
        guard !expanded.isEmpty else {
            status = "没有找到可导入的音频文件"
            return
        }
        let duplicates = Self.duplicateImportURLs(expanded, existing: assets.map(\.url))
        var toImport = expanded
        var skipped = 0
        if !duplicates.isEmpty {
            let alert = NSAlert()
            alert.messageText = "发现 \(duplicates.count) 个已导入的文件"
            alert.informativeText = "跳过重复文件可以避免工程素材列表出现重复条目；仍然导入会保留两份引用。"
            alert.alertStyle = .warning
            alert.addButton(withTitle: "跳过重复并导入")
            alert.addButton(withTitle: "仍然全部导入")
            alert.addButton(withTitle: "取消")
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                let duplicateKeys = Set(duplicates.map { Self.normalizedImportPath($0) })
                toImport = expanded.filter { !duplicateKeys.contains(Self.normalizedImportPath($0)) }
                skipped = duplicates.count
            case .alertSecondButtonReturn:
                break
            default:
                return
            }
        }
        guard !toImport.isEmpty else {
            status = "所选音频都已导入，没有新增文件"
            return
        }
        let urls = toImport
        let skippedDuplicates = skipped
        isImporting = true
        importProgress = 0
        importCompleted = 0
        importTotal = urls.count
        importCurrentFilename = ""
        importFailureCount = 0
        status = "正在读取 \(urls.count) 个音频文件…"
        importTask = Task.detached(priority: .userInitiated) {
            var firstImportedID: UUID?
            var failed = 0
            for (index, url) in urls.enumerated() {
                if Task.isCancelled { break }
                var imported: AudioAsset?
                do {
                    imported = try AudioAnalyzer.read(url)
                    if firstImportedID == nil { firstImportedID = imported?.id }
                } catch is CancellationError {
                    break
                } catch {
                    failed += 1
                }
                let completed = index + 1
                let failedSnapshot = failed
                let importedSnapshot = imported
                await MainActor.run {
                    if var asset = importedSnapshot {
                        asset.tag = self.autoTag(for: asset.baseName) ?? AudioAsset.unassignedTag
                        asset.isAutoTagged = true
                        self.assets.append(asset)
                    }
                    self.importCompleted = completed
                    self.importProgress = Double(completed) / Double(max(1, urls.count))
                    self.importCurrentFilename = url.lastPathComponent
                    self.importFailureCount = failedSnapshot
                }
            }
            let cancelled = Task.isCancelled
            let failedSnapshot = failed
            let firstID = firstImportedID
            await MainActor.run {
                LRAutoPairer.pair(&self.assets)
                if self.selectedID == nil { self.selectedID = firstID ?? self.assets.first?.id }
                self.isImporting = false
                self.importTask = nil
                self.clearAppUndoHistory()
                self.scheduleRecoverySave()
                let importedCount = urls.count - failedSnapshot
                var text: String
                if cancelled {
                    text = "已取消导入 · 已载入 \(self.assets.count) 个文件"
                } else if failedSnapshot > 0 {
                    text = "导入完成 · \(importedCount) 个成功，\(failedSnapshot) 个文件无法读取"
                } else {
                    text = "已载入 \(importedCount) 个音频文件"
                }
                if skippedDuplicates > 0 && !cancelled {
                    text += "，跳过 \(skippedDuplicates) 个重复文件"
                }
                self.status = text
            }
        }
    }

    func cancelImport() {
        guard isImporting else { return }
        importTask?.cancel()
        status = "正在停止导入…"
    }

    func remove(_ asset: AudioAsset) {
        guard assets.contains(where: { $0.id == asset.id }) else { return }
        let undo = makeAppUndoSnapshot(label: "删除素材")
        removeAssetInternal(asset)
        pushAppUndo(undo)
    }

    private func removeAssetInternal(_ asset: AudioAsset) {
        if playback.playingID == asset.id { stopPlayback() }
        if let pairID = asset.pairID {
            for index in assets.indices where assets[index].pairID == pairID && assets[index].id != asset.id {
                assets[index].pairID = nil
                assets[index].pairSide = nil
                assets[index].pan = 0
            }
        }
        assets.removeAll { $0.id == asset.id }
        selectedForBatch.remove(asset.id)
        if selectedID == asset.id { selectedID = assets.first?.id }
    }

    func select(_ asset: AudioAsset) {
        if let playingID = playback.playingID, playingID != asset.id { stopPlayback() }
        selectedID = asset.id
    }

    func toggleBatchSelection(_ asset: AudioAsset) {
        if selectedForBatch.contains(asset.id) { selectedForBatch.remove(asset.id) }
        else { selectedForBatch.insert(asset.id) }
    }

    func toggleBatchSelection(for assets: [AudioAsset]) {
        let ids = Set(assets.map(\.id))
        if ids.isSubset(of: selectedForBatch) { selectedForBatch.subtract(ids) }
        else { selectedForBatch.formUnion(ids) }
    }

    func setBatchTag(_ tag: String) {
        let undo = makeAppUndoSnapshot(label: "批量修改标签")
        let batchCount = selectedForBatch.count
        var indices = Set<Int>()
        for id in selectedForBatch {
            guard let index = assets.firstIndex(where: { $0.id == id }) else { continue }
            indices.insert(index)
            if let pairID = assets[index].pairID {
                for pairIndex in assets.indices where assets[pairIndex].pairID == pairID {
                    indices.insert(pairIndex)
                }
            }
        }
        var changed = 0
        for index in indices.sorted() {
            let oldTag = assets[index].tag
            assets[index].tag = tag
            assets[index].isAutoTagged = false
            if oldTag != tag {
                recordTagAssignment(asset: assets[index], fromTag: oldTag, toTag: tag,
                                    source: .batch, note: "批量 \(batchCount) 条")
                changed += 1
            }
        }
        if changed > 0 {
            persistTagAssignmentHistory()
            pushAppUndo(undo)
        }
        selectedForBatch.removeAll()
        let label = historyTagName(tag)
        status = "已为 \(batchCount) 条素材设置标签：\(label)"
    }

    func setTag(_ tag: String, for asset: AudioAsset) {
        guard let i = assets.firstIndex(where: { $0.id == asset.id }) else { return }
        let undo = makeAppUndoSnapshot(label: "修改标签")
        var indices: Set<Int> = [i]
        if let pairID = assets[i].pairID {
            for j in assets.indices where assets[j].pairID == pairID {
                indices.insert(j)
            }
        }
        var changed = 0
        for index in indices.sorted() {
            let oldTag = assets[index].tag
            assets[index].tag = tag
            assets[index].isAutoTagged = false
            if oldTag != tag {
                recordTagAssignment(asset: assets[index], fromTag: oldTag, toTag: tag,
                                    source: .manual, note: "单条")
                changed += 1
            }
        }
        if changed > 0 {
            persistTagAssignmentHistory()
            pushAppUndo(undo)
        }
    }

    func play(_ asset: AudioAsset) {
        if playback.playingID == asset.id && playback.isPreparing { return }
        if playback.playingID == asset.id && playback.isPlaying { pausePlayback(); return }
        let offset = playback.playingID == asset.id ? playbackPosition.currentTime : 0
        selectedID = asset.id
        preparePlayback(asset, at: offset)
    }

    func pausePlayback() {
        // A preview may still be normalizing in the background. Invalidate it
        // so a late task cannot unexpectedly start playing after Pause.
        if playback.isPreparing {
            playbackRequestID = UUID()
            playback.isPreparing = false
        }
        updatePlaybackClock()
        playerNode?.pause()
        engine?.pause()
        playback.isPlaying = false
        status = "已暂停：\(selectedAsset?.filename ?? "")"
    }

    func stopPlayback() {
        playbackRequestID = UUID()
        playback.isPreparing = false
        playerNode?.stop(); engine?.stop()
        playerNode = nil; engine = nil; playingFile = nil; playbackGainUnit = nil
        playback.previewGainDB = 0
        playback.playingID = nil; playback.isPlaying = false; playbackPosition.currentTime = 0; playbackOffset = 0
        status = "试听已停止"
    }

    func seek(to time: TimeInterval) {
        let bounded = min(max(0, time), selectedAsset?.duration ?? 0)
        playbackPosition.currentTime = bounded
        guard let asset = selectedAsset else { return }
        if playback.isPlaying { preparePlayback(asset, at: bounded) }
        else { playbackOffset = bounded }
    }

    func seekAndPlay(to time: TimeInterval) {
        guard let asset = selectedAsset else { return }
        let bounded = min(max(0, time), asset.duration)
        selectedID = asset.id
        preparePlayback(asset, at: bounded)
    }

    func updatePlaybackClock() {
        guard playback.isPlaying, !playbackPosition.isSeeking, let node = playerNode, let file = playingFile,
              let renderTime = node.lastRenderTime,
              let playerTime = node.playerTime(forNodeTime: renderTime) else { return }
        playbackPosition.currentTime = min(selectedAsset?.duration ?? .greatestFiniteMagnitude,
                          playbackOffset + Double(playerTime.sampleTime) / file.processingFormat.sampleRate)
        if let duration = selectedAsset?.duration, playbackPosition.currentTime >= duration - 0.03 {
            playerNode?.stop(); engine?.stop(); playerNode = nil; engine = nil; playingFile = nil; playbackGainUnit = nil
            playback.isPlaying = false; playback.playingID = nil; playbackPosition.currentTime = duration; status = "试听完成"
        }
    }

    func chooseOutput(_ id: String) {
        playback.selectedOutputID = id
        UserDefaults.standard.set(id, forKey: PersistenceKeys.outputDevice)
        guard let asset = selectedAsset else { return }
        let position = playbackPosition.currentTime
        if playback.isPlaying { preparePlayback(asset, at: position) }
    }

    func refreshOutputDevices() {
        playback.audioDevices = AudioOutputDevices.available()
        if !playback.audioDevices.contains(where: { $0.id == playback.selectedOutputID }) {
            playback.selectedOutputID = AudioOutputDevice.systemDefault.id
            UserDefaults.standard.set(playback.selectedOutputID, forKey: PersistenceKeys.outputDevice)
        }
    }

    func setPreviewVolume(_ value: Float) {
        playback.previewVolume = min(1, max(0, value))
        engine?.mainMixerNode.outputVolume = playback.previewVolume
    }

    private func preparePlayback(_ asset: AudioAsset, at offset: TimeInterval) {
        let requestID = UUID()
        playbackRequestID = requestID
        playback.isPreparing = true
        status = "准备试听：\(asset.filename)"
        playerNode?.stop(); engine?.stop()
        playerNode = nil; engine = nil; playingFile = nil; playbackGainUnit = nil
        playback.playingID = asset.id; playback.isPlaying = false
        playback.previewGainDB = 0
        let startOffset = min(max(0, offset), asset.duration)
        playbackPosition.currentTime = startOffset
        Task { @MainActor in
            do {
                guard playback.playingID == asset.id, playbackRequestID == requestID else { return }
                let file = try AVAudioFile(forReading: asset.url)
                let gainDB = Self.previewGainDB(for: asset)
                let audioEngine = AVAudioEngine()
                let node = AVAudioPlayerNode()
                let gainUnit = AVAudioUnitEQ(numberOfBands: 0)
                gainUnit.globalGain = Float(gainDB)
                audioEngine.attach(node)
                audioEngine.attach(gainUnit)
                audioEngine.connect(node, to: gainUnit, format: file.processingFormat)
                audioEngine.connect(gainUnit, to: audioEngine.mainMixerNode, format: file.processingFormat)
                audioEngine.mainMixerNode.outputVolume = playback.previewVolume
                if playback.selectedOutputID != AudioOutputDevice.systemDefault.id,
                   let device = playback.audioDevices.first(where: { $0.id == playback.selectedOutputID }) {
                    var deviceID = device.deviceID
                    if let outputUnit = audioEngine.outputNode.audioUnit {
                        let result = AudioUnitSetProperty(outputUnit, kAudioOutputUnitProperty_CurrentDevice,
                                                          kAudioUnitScope_Global, 0, &deviceID,
                                                          UInt32(MemoryLayout<AudioDeviceID>.size))
                        if result != noErr { status = "无法切换输出设备（\(result)），改用系统默认输出" }
                    }
                }
                audioEngine.prepare()
                try audioEngine.start()
                let startFrame = AVAudioFramePosition(min(Double(file.length), max(0, startOffset * file.processingFormat.sampleRate)))
                let remaining = max(0, file.length - startFrame)
                guard remaining > 0 else {
                    playback.isPreparing = false
                    playbackPosition.currentTime = asset.duration
                    playback.isPlaying = false; playback.playingID = nil
                    status = "已到音频末尾"
                    return
                }
                node.scheduleSegment(file, startingFrame: startFrame,
                                     frameCount: AVAudioFrameCount(min(Int64(UInt32.max), remaining)), at: nil,
                                     completionCallbackType: .dataPlayedBack) { [weak self] _ in
                    Task { @MainActor in
                        guard let self, self.playbackRequestID == requestID, self.playback.playingID == asset.id else { return }
                        self.playerNode?.stop(); self.engine?.stop()
                        self.playerNode = nil; self.engine = nil; self.playingFile = nil; self.playbackGainUnit = nil
                        self.playback.isPlaying = false; self.playback.playingID = nil
                        self.playbackPosition.currentTime = asset.duration; self.status = "试听完成"
                    }
                }
                node.play()
                engine = audioEngine; playerNode = node; playingFile = file; playbackGainUnit = gainUnit
                playbackOffset = Double(startFrame) / file.processingFormat.sampleRate
                playbackPosition.currentTime = playbackOffset; playback.previewGainDB = gainDB; playback.isPlaying = true; playback.isPreparing = false
                status = "试听：\(asset.filename) · 自动增益 +\(Int(gainDB.rounded())) dB"
            } catch {
                guard playbackRequestID == requestID else { return }
                playback.isPreparing = false
                playback.isPlaying = false; playback.playingID = nil
                status = "播放失败：\(error.localizedDescription)"
            }
        }
    }

    /// Peak-normalize the preview with an EQ gain stage instead of writing a
    /// normalized copy of the whole file to disk. AVAudioUnitEQ supports up to
    /// +24 dB, which covers practical stem levels without a temp file cache.
    private static func previewGainDB(for asset: AudioAsset) -> Double {
        let peak = Double(asset.peakAmplitude)
        guard peak > 0 else { return 0 }
        return min(24, max(0, -1 - 20 * log10(peak)))
    }

    func loadTemplate() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.init(filenameExtension: "rpp")!]; panel.allowsMultipleSelection = false; panel.prompt = "读取模板"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let found = try RPPTemplateReader.mixGroups(at: url)
            guard !found.isEmpty else { status = "模板中未找到名称以 MIX 结尾的轨道"; return }
            // The app's group list is the source of truth; a template only adds
            // buses it has that the app does not know yet. Existing names and
            // custom renames are preserved.
            var existingFolded = Set(groups.flatMap { [MixGroupName.folded($0.id), MixGroupName.folded($0.name)] })
            var added = 0
            for group in found {
                let canonical = AudioTagMatcher.legacyGroupAliases.first {
                    MixGroupName.same($0.key, group.name)
                }?.value ?? group.name
                let folded = MixGroupName.folded(canonical)
                guard !existingFolded.contains(folded) else { continue }
                groups.append(MixGroup(id: canonical, name: canonical))
                existingFolded.insert(folded)
                added += 1
            }
            templateName = url.lastPathComponent
            persistGroups()
            let retagged = added > 0 ? refreshAutoTags(reason: "载入模板") : 0
            clearAppUndoHistory()
            var text = added > 0
                ? "已从模板读取 \(found.count) 个 Mix 分组，新增 \(added) 个"
                : "模板中的 \(found.count) 个 Mix 分组已全部存在，保留当前名称"
            if retagged > 0 { text += "，更新 \(retagged) 条自动标签" }
            status = text
        } catch { status = "读取模板失败：\(error.localizedDescription)" }
    }

    // MARK: - Manifest export

    func projectManifestCSV() -> String {
        let header = [
            "type", "name", "path", "tag", "group", "channels", "duration_seconds",
            "sample_rate", "integrated_lufs", "true_peak_dbtp", "track_index", "fx_count",
            "routes", "reaper_selected"
        ]
        var rows: [[String]] = [header]
        rows.append(["PROJECT", currentProjectName, currentProjectURL?.path ?? "", "", "", "", "", "", "", "", "", "", "", ""])
        for asset in assets {
            rows.append([
                "ASSET", asset.filename, asset.url.path, asset.tag,
                groupName(forID: asset.tag) ?? (asset.tag == AudioAsset.unassignedTag ? "未分配素材" : asset.tag),
                String(asset.channels), String(format: "%.3f", asset.duration),
                String(format: "%.1f", asset.sampleRate),
                asset.integratedLUFS.map { String(format: "%.1f", $0) } ?? "",
                asset.truePeakDBTP.map { String(format: "%.1f", $0) } ?? "",
                "", "", "", ""
            ])
        }
        for record in missingProjectAssets {
            rows.append([
                "MISSING", URL(fileURLWithPath: record.path).lastPathComponent, record.path,
                record.tag,
                groupName(forID: record.tag) ?? (record.tag == AudioAsset.unassignedTag ? "未分配素材" : record.tag),
                "", "", "", "", "", "", "", "", ""
            ])
        }
        for track in monitoredTracks {
            rows.append([
                "TRACK", track.name, "", "", "", String(track.channels),
                "", "", "", "", String(track.index), String(track.fxCount),
                track.routes, track.isSelected ? "1" : "0"
            ])
        }
        return rows.map { row in row.map(Self.csvField).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }

    private static func csvField(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") else {
            return value
        }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    func exportManifest() {
        guard !isOpeningProject, !isImporting else {
            status = "请等待当前操作完成后再导出清单"
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "MixxTools-manifest.csv"
        panel.isExtensionHidden = false
        panel.allowsOtherFileTypes = false
        panel.canCreateDirectories = true
        panel.prompt = "导出清单"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try projectManifestCSV().write(to: url, atomically: true, encoding: .utf8)
            status = "已导出素材/轨道清单：\(url.lastPathComponent)"
        } catch {
            status = "导出清单失败：\(error.localizedDescription)"
        }
    }

    // MARK: - App project (local only)

    private func projectDocument(named name: String, baseURL: URL?) -> AppProjectDocument {
        let sourceBaseURL = currentProjectURL
        let assetRecords = assets.map { asset in
            AppProjectAsset(
                path: Self.storedProjectPath(asset.url.path, baseURL: baseURL),
                tag: asset.tag,
                isAutoTagged: asset.isAutoTagged,
                pan: asset.pan,
                pairID: asset.pairID,
                pairSide: asset.pairSide
            )
        }
        let missingRecords = missingProjectAssets.map { record in
            var copy = record
            let sourceURL = Self.resolveProjectAssetPath(record.path, projectURL: sourceBaseURL)
            copy.path = Self.storedProjectPath(sourceURL.path, baseURL: baseURL)
            return copy
        }
        return AppProjectDocument(
            name: name,
            savedAt: .now,
            assets: assetRecords + missingRecords,
            groups: groups,
            tagRules: audioTagRules,
            tagHistory: tagAssignmentHistory
        )
    }

    private static func storedProjectPath(_ path: String, baseURL: URL?) -> String {
        guard path.hasPrefix("/"), let baseURL else { return path }
        let baseDirectory = baseURL.deletingLastPathComponent().standardizedFileURL.path
        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        guard standardized.hasPrefix(baseDirectory + "/") else { return path }
        return String(standardized.dropFirst(baseDirectory.count + 1))
    }

    nonisolated private static func resolveProjectAssetPath(_ path: String, projectURL: URL?) -> URL {
        if path.hasPrefix("/") { return URL(fileURLWithPath: path) }
        guard let projectURL else { return URL(fileURLWithPath: path) }
        return projectURL.deletingLastPathComponent().appendingPathComponent(path)
    }

    private func writeRecoveryIfNeeded() {
        guard recoveryEnabled, projectDirty, !isApplyingProject, !isImporting, !isOpeningProject else { return }
        let recovery = AppRecoveryDocument(
            savedAt: .now,
            projectURL: currentProjectURL?.path,
            document: projectDocument(named: currentProjectName, baseURL: currentProjectURL)
        )
        do {
            try FileManager.default.createDirectory(at: AppPaths.recoveryDirectory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(recovery).write(to: AppPaths.recoveryFile, options: .atomic)
        } catch {
            persistenceLog.error("Failed to write recovery: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func clearRecoveryFile() {
        guard recoveryEnabled else { return }
        recoveryTask?.cancel()
        recoveryTask = nil
        hasUnresolvedRecovery = false
        try? FileManager.default.removeItem(at: AppPaths.recoveryFile)
    }

    /// Called only after a normal application termination. A crash leaves the
    /// recovery file in place for the next launch prompt.
    func clearRecoveryForCleanExit() {
        guard !hasUnresolvedRecovery else { return }
        clearRecoveryFile()
    }

    private func sanitizedProjectName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty || trimmed == "未命名工程" ? "未命名工程" : trimmed
        return base.replacingOccurrences(of: "/", with: "-")
    }

    private func projectSavePanel() -> NSSavePanel {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [AppProjectFile.projectType]
        panel.nameFieldStringValue = "\(sanitizedProjectName(currentProjectName)).\(AppProjectFile.projectExtension)"
        panel.isExtensionHidden = false
        panel.allowsOtherFileTypes = false
        panel.canCreateDirectories = true
        panel.prompt = "保存工程"
        return panel
    }

    private func templateSavePanel() -> NSSavePanel {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [AppProjectFile.templateType]
        panel.nameFieldStringValue = "\(sanitizedProjectName(currentProjectName)).\(AppProjectFile.templateExtension)"
        panel.isExtensionHidden = false
        panel.allowsOtherFileTypes = false
        panel.canCreateDirectories = true
        panel.prompt = "保存模板"
        return panel
    }

    private func projectOpenPanel() -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [AppProjectFile.projectType]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "打开工程"
        return panel
    }

    private func templateOpenPanel() -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [AppProjectFile.templateType]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "从模板新建"
        return panel
    }

    private func confirmDiscardProjectChanges() -> Bool {
        guard projectDirty else { return true }
        let alert = NSAlert()
        alert.messageText = "当前工程有未保存的更改"
        alert.informativeText = "新建或打开工程会丢弃这些更改。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "保存并继续")
        alert.addButton(withTitle: "不保存继续")
        alert.addButton(withTitle: "取消")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            return saveProject()
        case .alertSecondButtonReturn:
            return true
        default:
            return false
        }
    }

    private func writeProject(_ document: AppProjectDocument, to url: URL) -> Bool {
        do {
            backupProjectFile(at: url)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(document).write(to: url, options: .atomic)
            currentProjectURL = url
            currentProjectName = url.deletingPathExtension().lastPathComponent
            recordRecentProject(url)
            projectDirty = false
            clearRecoveryFile()
            status = "已保存工程：\(currentProjectName)"
            return true
        } catch {
            status = "保存工程失败：\(error.localizedDescription)"
            return false
        }
    }

    private func backupProjectFile(at url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.createDirectory(at: AppPaths.backupDirectory, withIntermediateDirectories: true)
            let base = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension.isEmpty ? AppProjectFile.projectExtension : url.pathExtension
            let stamp = Int(Date().timeIntervalSince1970)
            let destination = AppPaths.backupDirectory
                .appendingPathComponent("\(base)-\(stamp).\(ext)")
            try FileManager.default.copyItem(at: url, to: destination)
            let backups = try FileManager.default.contentsOfDirectory(
                at: AppPaths.backupDirectory,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )
            let matching = backups.filter { $0.lastPathComponent.hasPrefix("\(base)-") }
                .sorted { lhs, rhs in
                    let left = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    let right = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    return left > right
                }
            for old in matching.dropFirst(10) {
                try? FileManager.default.removeItem(at: old)
            }
        } catch {
            persistenceLog.error("Failed to back up project: \(error.localizedDescription, privacy: .public)")
        }
    }

    @discardableResult
    func saveProject() -> Bool {
        guard !isOpeningProject, !isImporting else {
            status = "请等待当前操作完成后再保存工程"
            return false
        }
        if let url = currentProjectURL {
            return writeProject(projectDocument(named: currentProjectName, baseURL: url), to: url)
        }
        return saveProjectAs()
    }

    @discardableResult
    func saveProjectAs() -> Bool {
        guard !isOpeningProject, !isImporting else {
            status = "请等待当前操作完成后再保存工程"
            return false
        }
        let panel = projectSavePanel()
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        return writeProject(projectDocument(named: url.deletingPathExtension().lastPathComponent, baseURL: url), to: url)
    }

    // MARK: - Recent projects

    private static let maxRecentProjects = 5

    func recordRecentProject(_ url: URL) {
        guard url.pathExtension.lowercased() == AppProjectFile.projectExtension else { return }
        let path = url.standardizedFileURL.path
        guard !path.isEmpty else { return }
        var updated = recentProjectPaths.filter { $0 != path }
        updated.insert(path, at: 0)
        if updated.count > Self.maxRecentProjects {
            updated = Array(updated.prefix(Self.maxRecentProjects))
        }
        guard updated != recentProjectPaths else { return }
        recentProjectPaths = updated
        store(updated, key: PersistenceKeys.recentProjects)
    }

    func clearRecentProjects() {
        guard !recentProjectPaths.isEmpty else { return }
        recentProjectPaths = []
        store([String](), key: PersistenceKeys.recentProjects)
    }

    func newProject() {
        guard !isOpeningProject, !isImporting, !isReaperImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再新建工程"
            return
        }
        guard confirmDiscardProjectChanges() else { return }
        stopPlayback()
        isApplyingProject = true
        assets = []
        missingProjectAssets = []
        selectedID = nil
        selectedForBatch = []
        groups = Self.defaultGroups
        audioTagRules = []
        tagAssignmentHistory = []
        templateName = "未载入模板"
        currentProjectURL = nil
        currentProjectName = "未命名工程"
        projectRevision &+= 1
        isOpeningProject = false
        projectDirty = false
        isApplyingProject = false
        clearAppUndoHistory()
        clearRecoveryFile()
        persistGroups()
        store([AudioTagRule](), key: PersistenceKeys.audioTagRules)
        persistTagAssignmentHistory()
        status = "已新建工程"
    }

    func openProject() {
        guard !isOpeningProject, !isImporting, !isReaperImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再打开工程"
            return
        }
        guard confirmDiscardProjectChanges() else { return }
        let panel = projectOpenPanel()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openProjectFile(url)
    }

    func openProject(at url: URL) {
        guard !isOpeningProject, !isImporting, !isReaperImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再打开工程"
            return
        }
        guard confirmDiscardProjectChanges() else { return }
        openProjectFile(url)
    }

    private func openProjectFile(_ url: URL) {
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let document = try decoder.decode(AppProjectDocument.self, from: Data(contentsOf: url))
            guard document.version <= AppProjectDocument.currentVersion else {
                status = "工程格式版本过新（\(document.version)），当前应用支持到版本 \(AppProjectDocument.currentVersion)"
                return
            }
            loadProject(document, projectURL: url, isRecovery: false)
        } catch {
            status = "打开工程失败：\(error.localizedDescription)"
        }
    }

    private func loadProject(_ document: AppProjectDocument, projectURL: URL?, isRecovery: Bool) {
        stopPlayback()
        openingRecovery = isRecovery
        isOpeningProject = true
        projectOpenProgress = 0
        projectOpenCompleted = 0
        projectOpenTotal = document.assets.count
        projectOpenCurrentFilename = ""
        projectOpenFailureCount = 0
        status = isRecovery ? "正在恢复未保存的工程…" : "正在打开工程：\(document.name)"
        let records = document.assets
        projectLoadTask = Task.detached(priority: .userInitiated) {
            var loaded: [AudioAsset] = []
            var missing: [AppProjectAsset] = []
            for (index, record) in records.enumerated() {
                if Task.isCancelled { break }
                let fileURL = Self.resolveProjectAssetPath(record.path, projectURL: projectURL)
                do {
                    var asset = try AudioAnalyzer.read(fileURL)
                    asset.tag = record.tag
                    asset.isAutoTagged = record.isAutoTagged
                    asset.pan = record.pan
                    asset.pairID = record.pairID
                    asset.pairSide = record.pairSide
                    loaded.append(asset)
                } catch {
                    missing.append(record)
                }
                let completed = index + 1
                let failedSnapshot = missing.count
                await MainActor.run {
                    self.projectOpenCompleted = completed
                    self.projectOpenProgress = Double(completed) / Double(max(1, records.count))
                    self.projectOpenCurrentFilename = URL(fileURLWithPath: record.path).lastPathComponent
                    self.projectOpenFailureCount = failedSnapshot
                }
            }
            let finalAssets = loaded
            let finalMissing = missing
            let cancelled = Task.isCancelled
            await MainActor.run {
                if cancelled {
                    self.finishCancelledProjectOpen()
                } else {
                    self.finishOpeningProject(
                        document,
                        projectURL: projectURL,
                        isRecovery: isRecovery,
                        assets: finalAssets,
                        missing: finalMissing
                    )
                }
            }
        }
    }

    func cancelProjectOpen() {
        guard isOpeningProject else { return }
        if let projectLoadTask {
            projectLoadTask.cancel()
            status = "正在取消打开工程…"
        } else {
            finishCancelledProjectOpen()
        }
    }

    private func finishCancelledProjectOpen() {
        if openingRecovery {
            hasUnresolvedRecovery = true
        }
        openingRecovery = false
        isOpeningProject = false
        projectLoadTask = nil
        projectOpenProgress = 0
        projectOpenCompleted = 0
        projectOpenTotal = 0
        projectOpenCurrentFilename = ""
        projectOpenFailureCount = 0
        status = "已取消打开工程，仍保留当前工程"
    }

    private func finishOpeningProject(_ document: AppProjectDocument, projectURL: URL?, isRecovery: Bool,
                                      assets loaded: [AudioAsset], missing: [AppProjectAsset]) {
        isApplyingProject = true
        assets = loaded
        missingProjectAssets = missing
        groups = document.groups
        audioTagRules = document.tagRules
        tagAssignmentHistory = document.tagHistory ?? []
        templateName = "未载入模板"
        selectedID = loaded.first?.id
        selectedForBatch = []
        currentProjectURL = projectURL
        let fallbackName = projectURL?.deletingPathExtension().lastPathComponent ?? "未命名工程"
        currentProjectName = document.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? fallbackName
            : document.name
        if !isRecovery, let projectURL {
            recordRecentProject(projectURL)
        }
        projectRevision &+= 1
        projectDirty = isRecovery
        isApplyingProject = false
        isOpeningProject = false
        projectOpenProgress = 1
        projectOpenCurrentFilename = ""
        projectOpenFailureCount = missing.count
        projectLoadTask = nil
        openingRecovery = false
        if isRecovery {
            hasUnresolvedRecovery = false
        } else {
            clearRecoveryFile()
        }
        clearAppUndoHistory()
        persistGroups()
        store(audioTagRules, key: PersistenceKeys.audioTagRules)
        persistTagAssignmentHistory()
        var text = isRecovery
            ? "已恢复未保存的工程：\(currentProjectName) · \(loaded.count) 条素材"
            : "已打开工程：\(currentProjectName) · \(loaded.count) 条素材"
        if !missing.isEmpty { text += "，\(missing.count) 条素材缺失，可重新定位" }
        status = text
        if isRecovery { scheduleRecoverySave() }
    }

    /// Ask once per launch whether to restore an autosaved project. The
    /// recovery file is kept until the user saves, opens another project or
    /// quits cleanly, so a second crash still has something to recover.
    func checkForRecoveryOnLaunch() {
        guard recoveryEnabled, !hasCheckedRecovery else { return }
        hasCheckedRecovery = true
        let fileURL = AppPaths.recoveryFile
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        hasUnresolvedRecovery = true
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let recovery = try decoder.decode(AppRecoveryDocument.self, from: Data(contentsOf: fileURL))
            guard recovery.version <= AppRecoveryDocument.currentVersion else {
                status = "恢复数据版本过新（\(recovery.version)），请升级应用后再恢复"
                return
            }
            let alert = NSAlert()
            alert.messageText = "发现未保存的工程恢复数据"
            alert.informativeText = """
            工程：\(recovery.document.name)
            保存时间：\(recovery.savedAt.formatted(date: .abbreviated, time: .shortened))
            素材：\(recovery.document.assets.count) 条

            恢复后可以继续编辑；正式工程文件不会被覆盖。
            """
            alert.alertStyle = .warning
            alert.addButton(withTitle: "恢复")
            alert.addButton(withTitle: "稍后")
            alert.addButton(withTitle: "丢弃")
            hasUnresolvedRecovery = true
            let response = alert.runModal()
            if response == .alertThirdButtonReturn {
                clearRecoveryFile()
                return
            }
            guard response == .alertFirstButtonReturn else {
                return
            }
            let projectURL = recovery.projectURL.map { URL(fileURLWithPath: $0) }
            loadProject(recovery.document, projectURL: projectURL, isRecovery: true)
        } catch {
            status = "恢复数据无法读取：\(error.localizedDescription)"
            persistenceLog.error("Failed to read recovery: \(error.localizedDescription, privacy: .public)")
        }
    }

    func relinkMissingProjectAssets() {
        guard !missingProjectAssets.isEmpty else { return }
        guard !isOpeningProject, !isImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再重新定位"
            return
        }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "重新定位"
        panel.message = "选择包含缺失素材的文件夹；应用会按文件名递归查找。"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let targets = missingProjectAssets
        isRelinkingMissingAssets = true
        status = "正在重新定位 \(targets.count) 条缺失素材…"
        missingRelinkTask = Task.detached(priority: .userInitiated) {
            let index = Self.audioFileIndex(in: folder)
            var loaded: [AudioAsset] = []
            var stillMissing: [AppProjectAsset] = []
            for record in targets {
                let filename = URL(fileURLWithPath: record.path).lastPathComponent.lowercased()
                guard let fileURL = index[filename] else {
                    stillMissing.append(record)
                    continue
                }
                do {
                    var asset = try AudioAnalyzer.read(fileURL)
                    asset.tag = record.tag
                    asset.isAutoTagged = record.isAutoTagged
                    asset.pan = record.pan
                    asset.pairID = record.pairID
                    asset.pairSide = record.pairSide
                    loaded.append(asset)
                } catch {
                    stillMissing.append(record)
                }
            }
            let finalLoaded = loaded
            let finalStillMissing = stillMissing
            await MainActor.run {
                self.finishRelinkingMissingAssets(loaded: finalLoaded, stillMissing: finalStillMissing)
            }
        }
    }

    nonisolated private static func audioFileIndex(in folder: URL) -> [String: URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [:] }
        var index: [String: URL] = [:]
        for case let url as URL in enumerator {
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey]),
                  values.isRegularFile == true,
                  let type = UTType(filenameExtension: url.pathExtension),
                  type.conforms(to: .audio) else { continue }
            let key = url.lastPathComponent.lowercased()
            if index[key] == nil {
                index[key] = url
            }
        }
        return index
    }

    private func finishRelinkingMissingAssets(loaded: [AudioAsset], stillMissing: [AppProjectAsset]) {
        if !loaded.isEmpty {
            assets.append(contentsOf: loaded)
            if selectedID == nil { selectedID = loaded.first?.id }
            clearAppUndoHistory()
        }
        missingProjectAssets = stillMissing
        isRelinkingMissingAssets = false
        missingRelinkTask = nil
        if loaded.isEmpty {
            status = "没有找到可重新定位的素材；仍缺失 \(stillMissing.count) 条"
        } else if stillMissing.isEmpty {
            status = "已重新定位 \(loaded.count) 条缺失素材"
        } else {
            status = "已重新定位 \(loaded.count) 条，仍有 \(stillMissing.count) 条缺失"
        }
    }

    func saveTemplate() {
        guard !isOpeningProject else { status = "请等待工程打开完成"; return }
        let panel = templateSavePanel()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let template = AppProjectTemplate(
            name: url.deletingPathExtension().lastPathComponent,
            savedAt: .now,
            groups: groups,
            tagRules: audioTagRules
        )
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(template).write(to: url, options: .atomic)
            status = "已保存模板：\(template.name)"
        } catch {
            status = "保存模板失败：\(error.localizedDescription)"
        }
    }

    func newProjectFromTemplate() {
        guard !isOpeningProject, !isImporting, !isReaperImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再从模板新建"
            return
        }
        guard confirmDiscardProjectChanges() else { return }
        let panel = templateOpenPanel()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        applyTemplateFile(url)
    }

    func newProjectFromTemplate(at url: URL) {
        guard !isOpeningProject, !isImporting, !isReaperImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再从模板新建"
            return
        }
        guard confirmDiscardProjectChanges() else { return }
        applyTemplateFile(url)
    }

    private func applyTemplateFile(_ url: URL) {
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let template = try decoder.decode(AppProjectTemplate.self, from: Data(contentsOf: url))
            guard template.version <= AppProjectTemplate.currentVersion else {
                status = "模板格式版本过新（\(template.version)），当前应用支持到版本 \(AppProjectTemplate.currentVersion)"
                return
            }
            stopPlayback()
            isApplyingProject = true
            assets = []
            missingProjectAssets = []
            selectedID = nil
            selectedForBatch = []
            groups = template.groups
            audioTagRules = template.tagRules
            tagAssignmentHistory = []
            templateName = "未载入模板"
            currentProjectURL = nil
            currentProjectName = "未命名工程"
            projectRevision &+= 1
            projectDirty = false
            isApplyingProject = false
            clearAppUndoHistory()
            clearRecoveryFile()
            persistGroups()
            store(audioTagRules, key: PersistenceKeys.audioTagRules)
            persistTagAssignmentHistory()
            status = "已从模板新建工程：\(template.name)"
        } catch {
            status = "读取模板失败：\(error.localizedDescription)"
        }
    }

    @discardableResult
    func removeSelectedForBatch() -> Int {
        guard !isOpeningProject else { status = "请等待工程打开完成"; return 0 }
        let selected = assets.filter { selectedForBatch.contains($0.id) }
        guard !selected.isEmpty else { return 0 }
        let undo = makeAppUndoSnapshot(label: "批量删除 \(selected.count) 条素材")
        for asset in selected { removeAssetInternal(asset) }
        selectedForBatch.removeAll()
        pushAppUndo(undo)
        status = "已移除 \(selected.count) 条素材（不会删除磁盘文件）"
        return selected.count
    }

    func scanDuplicateContent() {
        guard !isImporting, !isOpeningProject, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再检测重复内容"
            return
        }
        guard duplicateScanPhase != .scanning else { return }
        let entries = assets.map { DuplicateScanEntry(id: $0.id, url: $0.url) }
        guard !entries.isEmpty else {
            status = "请先导入音频素材"
            return
        }

        invalidateDuplicateScan()
        let token = UUID()
        duplicateScanToken = token
        duplicateScanAssetIDs = Set(entries.map(\.id))
        duplicateGroups = []
        duplicateScanCompleted = 0
        duplicateScanTotal = entries.count
        duplicateScanFailed = 0
        duplicateScanCurrentFile = ""
        duplicateScanPhase = .scanning
        let progress: @Sendable (Int, Int, String) async -> Void = { [weak self] completed, failed, filename in
            await self?.updateDuplicateScanProgress(
                token: token,
                completed: completed,
                failed: failed,
                filename: filename
            )
        }
        duplicateScanTask = Task { [weak self] in
            let result = await Self.hashAudioFiles(entries, progress: progress)
            guard !Task.isCancelled, let self, self.duplicateScanToken == token else { return }
            self.finishDuplicateScan(token: token, entries: entries, result: result)
        }
    }

    func cancelDuplicateScan() {
        guard duplicateScanPhase == .scanning else { return }
        duplicateScanTask?.cancel()
        duplicateScanTask = nil
        duplicateScanToken = UUID()
        duplicateScanPhase = .cancelled
        duplicateScanCurrentFile = ""
        duplicateGroups = []
        status = "已取消重复内容检测"
    }

    @discardableResult
    func removeDuplicateAssets(in group: MaterialDuplicateGroup, keeping keepID: UUID) -> Int {
        guard !isOpeningProject, !isImporting, !isRelinkingMissingAssets else {
            status = "请等待当前操作完成后再移除重复素材"
            return 0
        }
        guard assets.contains(where: { $0.id == keepID }) else {
            status = "要保留的素材已不在列表中"
            return 0
        }
        let ids = Set(group.assetIDs)
        let selected = assets.filter { ids.contains($0.id) && $0.id != keepID }
        guard !selected.isEmpty else {
            status = "这一组没有可移除的重复项"
            return 0
        }
        let undo = makeAppUndoSnapshot(label: "移除重复素材 \(selected.count) 条")
        for asset in selected { removeAssetInternal(asset) }
        pushAppUndo(undo)
        status = "已移除 \(selected.count) 条重复素材（保留 1 条，不删除磁盘文件）"
        return selected.count
    }

    private func updateDuplicateScanProgress(
        token: UUID,
        completed: Int,
        failed: Int,
        filename: String
    ) {
        guard token == duplicateScanToken, duplicateScanPhase == .scanning else { return }
        duplicateScanCompleted = completed
        duplicateScanFailed = failed
        duplicateScanCurrentFile = filename
    }

    private func finishDuplicateScan(
        token: UUID,
        entries: [DuplicateScanEntry],
        result: (hashes: [UUID: String], failed: Int)
    ) {
        guard token == duplicateScanToken, duplicateScanPhase == .scanning else { return }
        let orderedIDs = entries.map(\.id)
        duplicateGroups = MaterialDuplicateGrouping.groups(
            from: result.hashes,
            orderedIDs: orderedIDs
        )
        duplicateScanCompleted = entries.count
        duplicateScanFailed = result.failed
        duplicateScanCurrentFile = ""
        duplicateScanPhase = .completed
        duplicateScanTask = nil
        if duplicateGroups.isEmpty {
            status = result.failed > 0
                ? "内容检测完成：没有发现完全相同的文件（\(result.failed) 个无法读取）"
                : "内容检测完成：没有发现完全相同的文件"
        } else {
            status = "发现 \(duplicateGroups.count) 组内容相同的文件"
        }
    }

    private nonisolated static func hashAudioFiles(
        _ entries: [DuplicateScanEntry],
        progress: @escaping @Sendable (Int, Int, String) async -> Void
    ) async -> (hashes: [UUID: String], failed: Int) {
        var hashes: [UUID: String] = [:]
        var failed = 0
        var completed = 0
        for entry in entries {
            if Task.isCancelled { break }
            let name = entry.url.lastPathComponent
            await progress(completed, failed, name)
            if let hash = sha256Hex(of: entry.url) {
                hashes[entry.id] = hash
            } else {
                failed += 1
            }
            completed += 1
        }
        return (hashes, failed)
    }

    private nonisolated static func sha256Hex(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        do {
            while let data = try handle.read(upToCount: 262_144), !data.isEmpty {
                if Task.isCancelled { return nil }
                hasher.update(data: data)
            }
        } catch {
            return nil
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    func installBridge() {
        guard let source = Self.bridgeScriptURL() else {
            status = "找不到随应用提供的 REAPER 桥接脚本"; return
        }
        do {
            try FileManager.default.createDirectory(at: AppPaths.bridgeDirectory, withIntermediateDirectories: true)
            let target = AppPaths.bridgeDirectory.appendingPathComponent("reaper_bridge.lua")
            let temporary = AppPaths.bridgeDirectory
                .appendingPathComponent("reaper_bridge.lua.tmp-\(UUID().uuidString)")
            try FileManager.default.copyItem(at: source, to: temporary)
            do {
                if FileManager.default.fileExists(atPath: target.path) {
                    _ = try FileManager.default.replaceItemAt(target, withItemAt: temporary)
                } else {
                    try FileManager.default.moveItem(at: temporary, to: target)
                }
            } catch {
                try? FileManager.default.removeItem(at: temporary)
                throw error
            }
            bridgeInstalled = true
            bridgeNeedsRestart = true
            status = "已安装桥接脚本；请在 REAPER 中运行该脚本后连接（若之前运行过旧版，请先终止旧实例）"
        } catch { status = "安装失败：\(error.localizedDescription)" }
    }

    private static func bridgeScriptURL() -> URL? {
        var candidates: [URL] = []
        if let bundled = Bundle.main.url(forResource: "reaper_bridge", withExtension: "lua") {
            candidates.append(bundled)
        }
        if let resources = Bundle.main.resourceURL {
            candidates.append(resources.appendingPathComponent("reaper_bridge.lua"))
            candidates.append(resources.appendingPathComponent("ReaperPrep_ReaperPrepApp.bundle/reaper_bridge.lua"))
        }
        let executableFolder = Bundle.main.bundleURL.deletingLastPathComponent()
        candidates.append(executableFolder.appendingPathComponent("ReaperPrep_ReaperPrepApp.bundle/reaper_bridge.lua"))
        candidates.append(executableFolder.appendingPathComponent("reaper_bridge.lua"))
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func fileStamp(of url: URL) -> FileStamp? {
        guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
              let date = values.contentModificationDate,
              let size = values.fileSize else { return nil }
        return FileStamp(date: date, size: size)
    }

    /// Applies the Mix buses currently found in REAPER. Unknown names become
    /// new groups and automatic tags are re-evaluated, preferring the buses
    /// that actually exist in the project.
    func applyReaperMixNames(_ names: Set<String>) {
        guard names != detectedReaperMixNames else { return }
        detectedReaperMixNames = names
        let added = syncDiscoveredGroups(names)
        let retagged = refreshAutoTags(reason: "REAPER 自动识别")
        if added > 0 || retagged > 0 { clearAppUndoHistory() }
        if !bridgeNeedsRestart && !isImporting && !isReaperImporting && !trackOperationPending {
            if added > 0 {
                status = "已从 REAPER 识别 \(added) 个 Mix 分组"
                    + (retagged > 0 ? "，更新 \(retagged) 条自动标签" : "")
            } else if retagged > 0 {
                status = "已根据 REAPER Mix 分组更新 \(retagged) 条自动标签"
            }
        }
    }

    func refreshConnection() {
        refreshReaperImportProgress()
        refreshTrackOperationResult()
        refreshPluginCatalog()
        if pluginCatalogRefresh.isRefreshing,
           pluginCatalogRefresh.hasTimedOut(at: Date(), limit: 15) {
            pluginCatalogRefresh.fail("等待 REAPER 响应超时")
            status = "插件目录刷新未完成：等待 REAPER 响应超时，请重试"
        }
        let stateURL = AppPaths.bridgeDirectory.appendingPathComponent("state.txt")
        let heartbeatURL = AppPaths.bridgeDirectory.appendingPathComponent("heartbeat.txt")
        let heartbeat = (try? String(contentsOf: heartbeatURL, encoding: .utf8)).flatMap(TimeInterval.init)
        let bridgeBusy = isReaperImporting || trackOperationPending
        let heartbeatTimeout: TimeInterval = bridgeBusy ? 60 : 5
        let heartbeatFresh = heartbeat.map { abs(Date().timeIntervalSince1970 - $0) < heartbeatTimeout } ?? false
        guard heartbeatFresh, let stateStamp = fileStamp(of: stateURL) else {
            reaperReady = false
            monitoredTracks = []; reaperTracks = []
            masterBus = MasterBusSnapshot()
            detectedReaperMixNames = []
            isReaperImporting = false
            trackOperationPending = false
            reaperCanUndo = false
            reaperCanRedo = false
            reaperUndoEntries = 0
            reaperUndoDescription = ""
            reaperRedoDescription = ""
            lastStateStamp = nil
            previousBridgeVersion = nil
            bridgeVersionBeforeLast = nil
            bridgeVersionChangeAt = nil
            pluginCatalogRefresh.fail("REAPER 连接已断开")
            if bridgeNeedsRestart {
                status = bridgeInstalled
                    ? "桥接脚本已更新，请在 REAPER 中运行后连接"
                    : "桥接脚本版本过旧，请重新安装并运行脚本"
            } else if !isImporting && !playback.isPreparing && !playback.isPlaying,
                      Date().timeIntervalSince(statusUpdatedAt) > 5 {
                status = bridgeInstalled ? "REAPER 未连接：请在 REAPER 中运行 ReaperPrep 桥接脚本" : "尚未安装 REAPER 桥接脚本"
            }
            updateCPU()
            return
        }
        if lastStateStamp != stateStamp || !reaperReady {
            guard let state = try? String(contentsOf: stateURL, encoding: .utf8) else {
                updateCPU()
                return
            }
            lastStateStamp = stateStamp
            let wasReady = reaperReady
            let wasBridgeNeedsRestart = bridgeNeedsRestart
            var tracks: [TrackSnapshot] = []
            var bridgeVersion = 0
            var canUndo = false
            var canRedo = false
            var undoEntries = 0
            var undoDescription = ""
            var redoDescription = ""
            var parsedMasterBus = MasterBusSnapshot()
            var sendsBySource: [String: [TrackSendSnapshot]] = [:]
            for line in state.split(separator: "\n").map(String.init) {
                let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map { Self.unescapeTSV(String($0)) }
                if fields.first == "BRIDGE", fields.count >= 2 {
                    bridgeVersion = Int(fields[1]) ?? 0
                } else if fields.first == "HISTORY", fields.count >= 4 {
                    canUndo = fields[1] == "1"
                    canRedo = fields[2] == "1"
                    undoEntries = Int(fields[3]) ?? 0
                    undoDescription = fields.count >= 6 ? fields[4] : ""
                    redoDescription = fields.count >= 6 ? fields[5] : ""
                } else if fields.first == "MASTER" {
                    parsedMasterBus = Self.masterBusSnapshot(from: fields)
                } else if fields.first == "TRACK", fields.count >= 12 {
                    let routeNames = fields[11].components(separatedBy: " → ").filter { !$0.isEmpty }
                    tracks.append(TrackSnapshot(
                        index: Int(fields[1]) ?? tracks.count,
                        guid: fields[2],
                        name: fields[3],
                        channels: Int(fields[4]) ?? 2,
                        fxCount: Int(fields[5]) ?? 0,
                        hasCustomColor: fields[6] == "1",
                        colorRed: Int(fields[7]) ?? 0,
                        colorGreen: Int(fields[8]) ?? 0,
                        colorBlue: Int(fields[9]) ?? 0,
                        depth: Int(fields[10]) ?? 0,
                        parentGUID: fields.count >= 15 && !fields[14].isEmpty ? fields[14] : nil,
                        routes: fields[11],
                        routeGUIDs: fields.count >= 14 ? fields[13].components(separatedBy: "\u{001F}").filter { !$0.isEmpty } : [],
                        sendsToMaster: fields.count >= 18 ? fields[17] == "1" : routeNames.contains("MASTER"),
                        fxNames: fields.count >= 13
                            ? fields[12].components(separatedBy: "\u{001F}").filter { !$0.isEmpty }
                            : [],
                        fxEnabled: fields.count >= 17 && !fields[16].isEmpty
                            ? fields[16].components(separatedBy: "\u{001F}").map { $0 == "1" }
                            : [],
                        isSelected: fields.count >= 16 && fields[15] == "1"
                    ))
                } else if fields.first == "TRACK", fields.count >= 5 {
                    let index = tracks.count
                    tracks.append(TrackSnapshot(index: index, guid: "legacy-\(index)-\(fields[1])", name: fields[1],
                                                channels: Int(fields[2]) ?? 2, fxCount: Int(fields[3]) ?? 0,
                                                hasCustomColor: false, colorRed: 0, colorGreen: 0, colorBlue: 0,
                                                depth: 0, parentGUID: nil, routes: fields[4], routeGUIDs: [],
                                                sendsToMaster: fields[4].contains("MASTER"), fxNames: [],
                                                fxEnabled: [], isSelected: false))
                } else if let parsed = Self.trackSendSnapshot(from: fields) {
                    sendsBySource[parsed.sourceGUID, default: []].append(parsed.send)
                }
            }
            if !sendsBySource.isEmpty {
                for trackIndex in tracks.indices {
                    if let sends = sendsBySource[tracks[trackIndex].guid] {
                        tracks[trackIndex].sends = sends.sorted { $0.index < $1.index }
                    }
                }
            }
            // Mix buses are top-level tracks. Imported children are depth > 0,
            // so a file named "... Mix" cannot accidentally become a group.
            let detected = Set(tracks.filter { $0.depth == 0 }.map(\.name).filter { Self.isMixTrackName($0) })
            if monitoredTracks != tracks { monitoredTracks = tracks }
            reaperCanUndo = canUndo
            reaperCanRedo = canRedo
            reaperUndoEntries = undoEntries
            reaperUndoDescription = canUndo ? undoDescription : ""
            reaperRedoDescription = canRedo ? redoDescription : ""
            if masterBus != parsedMasterBus { masterBus = parsedMasterBus }
            let detectedList = detected.sorted()
            if reaperTracks != detectedList { reaperTracks = detectedList }
            reaperReady = true
            if let previousBridgeVersion, previousBridgeVersion != bridgeVersion {
                // A single version bump is a normal bridge update. Only a
                // version that comes back to the one before last indicates two
                // instances alternately writing state.
                if bridgeVersionBeforeLast == bridgeVersion { bridgeVersionChangeAt = Date() }
                bridgeVersionBeforeLast = previousBridgeVersion
            }
            previousBridgeVersion = bridgeVersion
            let versionsFlapping = bridgeVersionChangeAt.map { Date().timeIntervalSince($0) < 9 } ?? false
            bridgeNeedsRestart = !BridgeProtocol.isCompatible(bridgeVersion) || versionsFlapping
            if bridgeNeedsRestart {
                pluginCatalogRefresh.fail("桥接脚本需要重启或版本不兼容")
            }
            if versionsFlapping {
                status = "检测到多个桥接脚本实例（版本号 \(bridgeVersion) 与旧实例交替写入）；请在 REAPER 的 Action List 中终止旧的 ReaperPrep 实例"
            } else if !BridgeProtocol.isCompatible(bridgeVersion) {
                if bridgeVersion > BridgeProtocol.current {
                    status = "REAPER 已连接，但桥接脚本协议版本 \(bridgeVersion) 高于当前应用支持的 \(BridgeProtocol.current)；请使用匹配的桥接与应用程序版本"
                } else {
                    status = "REAPER 已连接，但桥接脚本版本过旧；请安装 / 更新并重新运行脚本"
                }
            } else if !wasReady || wasBridgeNeedsRestart || status == "导入音频开始整理" ||
                        status == "等待 REAPER 桥接脚本运行" || status.hasPrefix("已安装桥接脚本") || status.hasPrefix("已更新桥接脚本") {
                status = "REAPER 已连接 · \(tracks.count) 条轨道 / \(detected.count) 个 Mix 分组"
            }
            applyReaperMixNames(detected)
        } else {
            reaperReady = true
        }
        updateCPU()
        consumeImportResult()
    }

    func refreshReaperHistory() {
        refreshConnection()
        guard reaperReady, !bridgeNeedsRestart else {
            if bridgeNeedsRestart {
                status = "REAPER 桥接脚本需重启，无法刷新撤销/重做状态"
            } else if !reaperReady {
                status = bridgeInstalled ? "REAPER 未连接，无法刷新撤销/重做状态" : "尚未安装 REAPER 桥接脚本"
            }
            return
        }
        let undo = reaperCanUndo
            ? Self.singleLineDescription(reaperUndoDescription, fallback: "最近的 REAPER 操作", limit: 24)
            : "无"
        let redo = reaperCanRedo
            ? Self.singleLineDescription(reaperRedoDescription, fallback: "下一步 REAPER 操作", limit: 24)
            : "无"
        status = "已刷新 REAPER 状态 · 撤销：\(undo) · 重做：\(redo)"
    }

    private func consumeImportResult() {
        let resultURL = AppPaths.bridgeDirectory.appendingPathComponent("result.txt")
        guard let result = try? String(contentsOf: resultURL, encoding: .utf8) else { return }
        try? FileManager.default.removeItem(at: resultURL)
        let rows = result.split(separator: "\n").map(String.init)
        let succeeded = rows.filter { $0.hasPrefix("OK\t") }.count
        let failed = rows.count - succeeded
        let timestamp = Date.now.formatted(date: .omitted, time: .shortened)
        recentActivity.insert("\(timestamp)  完成 \(succeeded) 条，\(failed) 条失败", at: 0)
        recentActivity = Array(recentActivity.prefix(6))
        isReaperImporting = false
        reaperImportProgress = 1
        reaperImportCurrentFile = ""
        var text = "REAPER 已处理 \(succeeded) 条素材\(failed > 0 ? "，\(failed) 条失败" : "")"
        if let detail = Self.failureDetail(in: rows) { text += "：\(detail)" }
        status = text
    }

    private func refreshReaperImportProgress() {
        let progressURL = AppPaths.bridgeDirectory.appendingPathComponent("import-progress.tsv")
        guard let line = try? String(contentsOf: progressURL, encoding: .utf8).split(separator: "\n").first else { return }
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map { Self.unescapeTSV(String($0)) }
        guard fields.count >= 5, fields[0] == "IMPORT" else { return }
        let completed = Int(fields[1]) ?? 0
        let total = Int(fields[2]) ?? 0
        let filename = fields[3]
        let phase = fields[4]
        if phase == "RUNNING", !isReaperImporting {
            // A RUNNING progress file can survive a REAPER crash or reset.
            // Only trust it when this app session owns the active batch.
            try? FileManager.default.removeItem(at: progressURL)
            reaperImportCompleted = 0
            reaperImportTotal = 0
            reaperImportCurrentFile = ""
            reaperImportProgress = 0
            return
        }
        reaperImportCompleted = completed
        reaperImportTotal = total
        reaperImportCurrentFile = filename
        reaperImportProgress = total > 0 ? min(1, Double(completed) / Double(total)) : 0
        isReaperImporting = phase == "RUNNING"
        if phase == "COMPLETE" {
            reaperImportProgress = 1
            let resultURL = AppPaths.bridgeDirectory.appendingPathComponent("result.txt")
            isReaperImporting = FileManager.default.fileExists(atPath: resultURL.path)
        }
        if phase == "RUNNING" {
            status = completed == 0
                ? "REAPER 正在准备导入 \(total) 条素材…"
                : "REAPER 正在导入 \(completed) / \(total)：\(filename)"
        }
    }

    private func refreshTrackOperationResult() {
        let resultURL = AppPaths.bridgeDirectory.appendingPathComponent("track-operations-result.tsv")
        guard let result = try? String(contentsOf: resultURL, encoding: .utf8) else { return }
        try? FileManager.default.removeItem(at: resultURL)
        let rows = result.split(separator: "\n").map(String.init)
        let succeeded = rows.filter { $0.hasPrefix("OK\t") }.count
        let failed = rows.count - succeeded
        trackOperationPending = false
        var text = "轨道操作完成：成功 \(succeeded) 项\(failed > 0 ? "，\(failed) 项失败" : "")"
        if let detail = Self.failureDetail(in: rows) { text += "：\(detail)" }
        status = text
    }

    func toggleFavoritePlugin(_ plugin: PluginSnapshot) {
        if favoritePluginIDs.contains(plugin.id) {
            favoritePluginIDs.remove(plugin.id)
            status = "已取消收藏：\(plugin.fxName)"
        } else {
            favoritePluginIDs.insert(plugin.id)
            status = "已收藏：\(plugin.fxName)"
        }
        store(Array(favoritePluginIDs).sorted(), key: PersistenceKeys.favoritePlugins)
    }

    func recordPluginUse(_ plugin: PluginSnapshot) {
        recentPluginIDs.removeAll { $0 == plugin.id }
        recentPluginIDs.insert(plugin.id, at: 0)
        if recentPluginIDs.count > 20 {
            recentPluginIDs = Array(recentPluginIDs.prefix(20))
        }
        store(recentPluginIDs, key: PersistenceKeys.recentPlugins)
    }

    func recordTrackColorUse(_ color: TrackColorValue) {
        recentTrackColors = TrackColorHistory.adding(color, to: recentTrackColors)
    }

    func clearRecentTrackColors() {
        recentTrackColors = []
    }

    func pluginVendorName(for plugin: PluginSnapshot) -> String {
        pluginVendorDisplayNames[plugin.id] ?? plugin.vendorDisplayName
    }

    /// Parses a complete catalog written by the bridge. The header carries the
    /// protocol version, optional request ID and the expected plugin count.
    /// Anything malformed, truncated or from another protocol is rejected so a
    /// stale partial file can never replace a good in-memory catalog.
    static func parsePluginCatalog(_ contents: String) -> (
        plugins: [PluginSnapshot], requestID: String?, count: Int
    )? {
        let lines = contents.split(separator: "\n", omittingEmptySubsequences: false)
        guard let first = lines.first else { return nil }
        let headerLine = first.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
        let header = headerLine.split(separator: "\t", omittingEmptySubsequences: false).map { Self.unescapeTSV(String($0)) }
        guard header.count >= 4,
              header[0] == "CATALOG",
              Int(header[1]) == BridgeProtocol.current,
              !header[2].isEmpty,
              let declaredCount = Int(header[3]),
              declaredCount >= 0 else { return nil }
        var plugins: [PluginSnapshot] = []
        plugins.reserveCapacity(declaredCount)
        for line in lines.dropFirst() {
            let value = line.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
            if value.isEmpty { continue }
            let fields = value.split(separator: "\t", omittingEmptySubsequences: false).map { Self.unescapeTSV(String($0)) }
            guard fields.count >= 3, fields[0] == "PLUGIN", !fields[1].isEmpty, !fields[2].isEmpty else { return nil }
            plugins.append(PluginSnapshot(fxName: fields[1], ident: fields[2]))
        }
        guard plugins.count == declaredCount else { return nil }
        return (plugins, header[2] == "-" ? nil : header[2], declaredCount)
    }

    private func applyPluginCatalog(_ plugins: [PluginSnapshot]) {
        let vendorNames = Dictionary(
            plugins.map { ($0.id, $0.vendorDisplayName) },
            uniquingKeysWith: { first, _ in first }
        )
        let index = PluginCatalogIndex(plugins: plugins, vendorNames: vendorNames)
        if pluginCatalogIndex != index { pluginCatalogIndex = index }
        if pluginVendorDisplayNames != vendorNames { pluginVendorDisplayNames = vendorNames }
        if reaperPlugins != plugins { reaperPlugins = plugins }
    }

    private func refreshPluginCatalog() {
        let url = AppPaths.bridgeDirectory.appendingPathComponent("plugin-catalog.tsv")
        guard let stamp = fileStamp(of: url), stamp != lastPluginCatalogStamp else { return }
        guard let contents = try? String(contentsOf: url, encoding: .utf8) else { return }
        lastPluginCatalogStamp = stamp
        guard let catalog = Self.parsePluginCatalog(contents) else {
            if pluginCatalogRefresh.isRefreshing {
                pluginCatalogRefresh.fail("REAPER 返回的插件目录不完整或格式不兼容")
                status = "插件目录刷新未完成：REAPER 返回的目录格式异常，请重试"
            }
            return
        }
        applyPluginCatalog(catalog.plugins)
        let startedAt = pluginCatalogRefresh.startedAt
        let elapsed = startedAt.map { max(0, Date().timeIntervalSince($0)) } ?? 0
        if pluginCatalogRefresh.complete(
            requestID: catalog.requestID,
            count: catalog.count,
            at: stamp.date
        ) {
            var text = "插件目录已同步：\(catalog.count) 个插件"
            if elapsed >= 0.1 { text += " · \(String(format: "%.1f", elapsed)) 秒" }
            status = text
        }
    }

    private static func failureDetail(in rows: [String]) -> String? {
        for row in rows where row.hasPrefix("ERROR\t") {
            let fields = row.split(separator: "\t", omittingEmptySubsequences: false)
            guard let raw = fields.last else { continue }
            let message = Self.unescapeTSV(String(raw))
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !message.isEmpty { return String(message.prefix(160)) }
        }
        return nil
    }

    func requestPluginCatalogRefresh() {
        guard reaperReady, !bridgeNeedsRestart else { status = "请先连接并更新 REAPER 桥接脚本"; return }
        guard !pluginCatalogRefresh.isRefreshing else { return }
        let requestURL = AppPaths.bridgeDirectory.appendingPathComponent("plugin-catalog-request.txt")
        let requestID = UUID().uuidString
        pluginCatalogRefresh.begin(requestID: requestID, at: Date())
        do {
            try "REFRESH\t\(requestID)".write(to: requestURL, atomically: true, encoding: .utf8)
            status = "正在刷新 REAPER 已扫描的插件目录…"
        } catch {
            pluginCatalogRefresh.fail("无法写入刷新请求")
            status = "无法刷新插件目录：\(error.localizedDescription)"
        }
    }

    private func updateCPU() {
        let now = Date()
        guard now.timeIntervalSince(lastCPUSample) >= 3 else { return }
        lastCPUSample = now
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let process: NSRunningApplication?
        if let cached = reaperProcess, !cached.isTerminated {
            process = cached
        } else {
            process = NSWorkspace.shared.runningApplications.first(where: { app in
                app.processIdentifier != ownPID &&
                (app.bundleIdentifier == "com.cockos.reaper" ||
                 (app.bundleIdentifier == nil && app.localizedName?.caseInsensitiveCompare("REAPER") == .orderedSame))
            })
            reaperProcess = process
        }
        guard let process else {
            reaperCPU = nil; previousCPU = nil; cpuPID = nil; reaperProcess = nil; return
        }
        let pid = process.processIdentifier
        if cpuPID != pid { cpuPID = pid; previousCPU = nil }
        var usage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &usage) { buffer in
            buffer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        guard result == 0 else { return }
        let nanos = usage.ri_user_time + usage.ri_system_time
        if let previousCPU, now.timeIntervalSince(previousCPU.date) > 0 {
            let value = min(999, Double(nanos &- previousCPU.nanoseconds) / (now.timeIntervalSince(previousCPU.date) * 1_000_000_000) * 100)
            if reaperCPU == nil || abs((reaperCPU ?? 0) - value) > 0.05 { reaperCPU = value }
        }
        previousCPU = (nanos, now)
    }

    private struct ImportTargetPlan {
        var destinations: [String: String] = [:]
        var groupByTag: [String: MixGroup] = [:]
        var missing: [String] = []
        var ambiguous: [String] = []
    }

    struct ReaperImportPreflight {
        struct GroupSummary: Identifiable, Equatable {
            enum Status: Equatable { case existing, create, ambiguous, unassigned }

            let id: String
            let name: String
            let assetCount: Int
            let status: Status
        }

        struct AssetSummary: Identifiable, Equatable {
            let id: UUID
            let filename: String
            let destination: String
            let status: GroupSummary.Status
        }

        let assetCount: Int
        let assignedCount: Int
        let unassignedCount: Int
        let existingBusCount: Int
        let missingBusCount: Int
        let ambiguousBusCount: Int
        let newTrackCount: Int
        let mixFolderCount: Int
        let missingGroups: [String]
        let ambiguousGroups: [String]
        let groups: [GroupSummary]
        let assets: [AssetSummary]

        var canImport: Bool { !assets.isEmpty && ambiguousGroups.isEmpty }
        var operationCount: Int { assetCount + mixFolderCount }
    }

    private func importTargetPlan() -> ImportTargetPlan {
        let groupByID = Dictionary(groups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let tracksByFoldedName = Dictionary(grouping: monitoredTracks.filter { $0.depth == 0 && $0.sendsToMaster }) {
            MixGroupName.folded($0.name)
        }
        var plan = ImportTargetPlan()
        for tag in Set(assets.map(\.tag)) {
            guard let group = groupByID[tag] else { continue }
            plan.groupByTag[tag] = group
            let matches = tracksByFoldedName[MixGroupName.folded(group.name)] ?? []
            if matches.count == 1 {
                plan.destinations[tag] = matches[0].guid
            } else if matches.count > 1 {
                plan.ambiguous.append(group.name)
            } else {
                plan.missing.append(group.name)
            }
        }
        plan.missing.sort()
        plan.ambiguous.sort()
        return plan
    }

    private func orderedAssetsForImport() -> [AudioAsset] {
        var groupOrder: [String: Int] = [:]
        for (index, group) in groups.enumerated() where groupOrder[group.id] == nil {
            groupOrder[group.id] = index
        }
        return assets.enumerated().sorted { lhs, rhs in
            let left = groupOrder[lhs.element.tag] ?? Int.max
            let right = groupOrder[rhs.element.tag] ?? Int.max
            return left == right ? lhs.offset < rhs.offset : left < right
        }.map(\.element)
    }

    var importPreflight: ReaperImportPreflight {
        let plan = importTargetPlan()
        let ordered = orderedAssetsForImport()
        let missingNames = Set(plan.missing)
        let ambiguousNames = Set(plan.ambiguous)
        var summaries: [ReaperImportPreflight.GroupSummary] = []
        for group in groups {
            let assetCount = assets.filter { $0.tag == group.id }.count
            guard assetCount > 0 else { continue }
            let status: ReaperImportPreflight.GroupSummary.Status
            if ambiguousNames.contains(group.name) {
                status = .ambiguous
            } else if missingNames.contains(group.name) {
                status = .create
            } else if plan.destinations[group.id] != nil {
                status = .existing
            } else {
                status = .create
            }
            summaries.append(.init(
                id: group.id,
                name: group.name,
                assetCount: assetCount,
                status: status
            ))
        }
        let unassigned = assets.filter { plan.groupByTag[$0.tag] == nil }
        if !unassigned.isEmpty {
            summaries.append(.init(
                id: AudioAsset.unassignedTag,
                name: "未分配素材",
                assetCount: unassigned.count,
                status: .unassigned
            ))
        }
        let rows = ordered.map { asset -> ReaperImportPreflight.AssetSummary in
            if let group = plan.groupByTag[asset.tag] {
                let status: ReaperImportPreflight.GroupSummary.Status
                if ambiguousNames.contains(group.name) {
                    status = .ambiguous
                } else if missingNames.contains(group.name) {
                    status = .create
                } else {
                    status = .existing
                }
                return .init(id: asset.id, filename: asset.filename, destination: group.name, status: status)
            }
            return .init(
                id: asset.id,
                filename: asset.filename,
                destination: "未分配素材",
                status: .unassigned
            )
        }
        return .init(
            assetCount: assets.count,
            assignedCount: assets.count - unassigned.count,
            unassignedCount: unassigned.count,
            existingBusCount: plan.destinations.count,
            missingBusCount: plan.missing.count,
            ambiguousBusCount: plan.ambiguous.count,
            newTrackCount: unassigned.count + plan.missing.count,
            mixFolderCount: plan.missing.count,
            missingGroups: plan.missing,
            ambiguousGroups: plan.ambiguous,
            groups: summaries,
            assets: rows
        )
    }

    /// Mix groups used by the current batch that do not exist in REAPER yet.
    var missingTargetGroupNames: [String] { importTargetPlan().missing }

    var ambiguousTargetGroupNames: [String] { importTargetPlan().ambiguous }

    @discardableResult
    func sendToReaper() -> Bool {
        guard !isReaperImporting else { status = "REAPER 正在处理当前批次，请稍候"; return false }
        guard reaperReady, !assets.isEmpty else { status = "请先连接 REAPER 并导入音频"; return false }
        guard !bridgeNeedsRestart else { status = "请先更新并重新运行 REAPER 桥接脚本"; return false }
        let plan = importTargetPlan()
        guard plan.ambiguous.isEmpty else {
            status = "REAPER 工程中有重名的目标轨道：\(plan.ambiguous.joined(separator: ", "))；请先改名后重试"
            return false
        }
        let queueURL = AppPaths.bridgeDirectory.appendingPathComponent("queue.tsv")
        guard !FileManager.default.fileExists(atPath: queueURL.path) else { status = "REAPER 还有一批素材待处理，请稍候"; return false }
        do {
            try FileManager.default.createDirectory(at: AppPaths.bridgeDirectory, withIntermediateDirectories: true)
            let progressURL = AppPaths.bridgeDirectory.appendingPathComponent("import-progress.tsv")
            let resultURL = AppPaths.bridgeDirectory.appendingPathComponent("result.txt")
            try? FileManager.default.removeItem(at: progressURL)
            try? FileManager.default.removeItem(at: resultURL)
            let orderedAssets = orderedAssetsForImport()
            let content = orderedAssets.map { asset in
                let group = plan.groupByTag[asset.tag]
                let destination: String
                let label: String
                if let group {
                    label = group.name
                    destination = plan.destinations[asset.tag] ?? "CREATE:\(group.id)"
                } else {
                    destination = ""
                    label = ""
                }
                let trackName = asset.url.deletingPathExtension().lastPathComponent
                return [asset.url.path, trackName, destination, String(asset.pan), label].map(Self.escapeTSV).joined(separator: "\t")
            }.joined(separator: "\n")
            let queueContent = "JOB\t\(UUID().uuidString)\t\(orderedAssets.count)" + (content.isEmpty ? "" : "\n" + content)
            try queueContent.write(to: queueURL, atomically: true, encoding: .utf8)
            let assignedCount = assets.filter { plan.groupByTag[$0.tag] != nil }.count
            let unassignedCount = assets.count - assignedCount
            isReaperImporting = true
            reaperImportProgress = 0
            reaperImportCompleted = 0
            reaperImportTotal = assets.count
            reaperImportCurrentFile = ""
            var statusText = "已发送 \(assets.count) 轨（未分配素材 \(unassignedCount) 轨"
            if !plan.missing.isEmpty { statusText += "；将自动新建 \(plan.missing.count) 个 Mix 轨道" }
            statusText += "）；等待 REAPER 开始导入"
            status = statusText
            var activity = "已发送 \(assets.count) 条，未分配素材 \(unassignedCount) 条"
            if !plan.missing.isEmpty { activity += "，新建 \(plan.missing.count) 个 Mix" }
            recentActivity.insert("\(Date.now.formatted(date: .omitted, time: .shortened))  \(activity)", at: 0)
            recentActivity = Array(recentActivity.prefix(6))
            return true
        } catch { status = "无法发送到 REAPER：\(error.localizedDescription)"; return false }
    }

    @discardableResult
    func applyTrackOperations(_ operations: [ReaperTrackCommand]) -> Bool {
        guard !operations.isEmpty else { return false }
        guard reaperReady else { status = "请先连接 REAPER"; return false }
        guard !bridgeNeedsRestart else { status = "请先更新并重新运行 REAPER 桥接脚本"; return false }
        guard !isReaperImporting else { status = "请等待当前音频导入完成后再管理轨道"; return false }
        guard !trackOperationPending else { status = "REAPER 正在处理上一批轨道操作"; return false }
        let queueURL = AppPaths.bridgeDirectory.appendingPathComponent("track-operations.tsv")
        let resultURL = AppPaths.bridgeDirectory.appendingPathComponent("track-operations-result.tsv")
        guard !FileManager.default.fileExists(atPath: queueURL.path) else { status = "REAPER 还有一批轨道操作待处理"; return false }
        do {
            try FileManager.default.createDirectory(at: AppPaths.bridgeDirectory, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: resultURL)
            let queueContent = "JOB\t\(UUID().uuidString)\t\(operations.count)\n" + operations.map { $0.encoded() }.joined(separator: "\n")
            try queueContent.write(to: queueURL, atomically: true, encoding: .utf8)
            let title = operationTitle(for: operations)
            let guids = operations.compactMap { command -> String? in
                switch command {
                case let .rename(guid, _), let .color(guid, _, _, _), let .clearColor(guid),
                     let .addFX(guid, _, _), let .moveFX(guid, _, _, _), let .removeFX(guid, _, _),
                     let .setFXEnabled(guid, _, _, _), let .selectTrack(guid), let .masterSend(guid, _),
                     let .deleteTrack(guid), let .unfolder(guid), let .clearSends(guid),
                     let .sendRoute(guid, _, _), let .setSend(guid, _, _, _, _, _, _, _),
                     let .removeSend(guid, _, _): return guid
                case .undo, .redo, .insertTrack, .createFolder,
                     .addMasterFX, .moveMasterFX, .removeMasterFX, .setMasterFXEnabled:
                    return nil
                }
            }
            let routeTargets = operations.compactMap { command -> String? in
                if case let .sendRoute(_, destinationGUID, _) = command { return destinationGUID }
                if case let .setSend(_, destinationGUID, _, _, _, _, _, _) = command { return destinationGUID }
                if case let .removeSend(_, destinationGUID, _) = command { return destinationGUID }
                return nil
            }
            let selectionOnly = operations.allSatisfy { command in
                if case .selectTrack = command { return true }
                return false
            }
            if !selectionOnly {
                let includesMaster = operations.contains { $0.isMasterFX }
                let targetNames = (guids + routeTargets).compactMap { guid in
                    monitoredTracks.first(where: { $0.guid == guid })?.name
                }
                let names = Array(Set(targetNames + (includesMaster ? ["MASTER"] : []))).sorted()
                operationSnapshots.insert(TrackOperationSnapshot(title: title, tracks: names), at: 0)
                operationSnapshots = Array(operationSnapshots.prefix(30))
                store(operationSnapshots, key: PersistenceKeys.operationSnapshots)
            }
            trackOperationPending = true
            if selectionOnly {
                status = "正在同步 REAPER 选中轨道…"
            } else if operations.contains(where: { if case .undo = $0 { return true }; return false }) {
                status = "正在请求 REAPER 撤销："
                    + Self.singleLineDescription(reaperUndoDescription, fallback: "最近的 REAPER 操作", limit: 40)
            } else if operations.contains(where: { if case .redo = $0 { return true }; return false }) {
                status = "正在请求 REAPER 重做："
                    + Self.singleLineDescription(reaperRedoDescription, fallback: "下一步 REAPER 操作", limit: 40)
            } else {
                let isMasterOnly = operations.allSatisfy { $0.isMasterFX }
                status = "已发送 \(operations.count) 项\(isMasterOnly ? " MASTER " : "轨道")操作，等待 REAPER 更新"
            }
            return true
        } catch {
            status = "无法发送轨道操作：\(error.localizedDescription)"
            return false
        }
    }

    private func operationTitle(for operations: [ReaperTrackCommand]) -> String {
        if operations.contains(where: { if case .undo = $0 { return true }; return false }) {
            return "撤销：" + Self.singleLineDescription(reaperUndoDescription, fallback: "最近的 REAPER 操作", limit: 80)
        }
        if operations.contains(where: { if case .redo = $0 { return true }; return false }) {
            return "重做：" + Self.singleLineDescription(reaperRedoDescription, fallback: "下一步 REAPER 操作", limit: 80)
        }
        let kinds = Set(operations.map { command -> String in
            switch command {
            case .rename: return "批量改名"
            case .color, .clearColor: return "批量改色"
            case .addFX: return "插入插件"
            case .moveFX: return "调整插件顺序"
            case .removeFX: return "移除插件"
            case .setFXEnabled: return "旁通/启用插件"
            case .addMasterFX: return "插入插件"
            case .moveMasterFX: return "调整插件顺序"
            case .removeMasterFX: return "移除插件"
            case .setMasterFXEnabled: return "旁通/启用插件"
            case .selectTrack: return "同步选中轨道"
            case .insertTrack: return "新建轨道"
            case .deleteTrack: return "删除轨道"
            case .createFolder: return "新建文件夹"
            case .unfolder: return "取消文件夹"
            case .sendRoute, .masterSend: return "调整路由"
            case .clearSends: return "清空显式发送"
            case .setSend: return "调整发送"
            case .removeSend: return "移除发送"
            case .undo: return "撤销操作"
            case .redo: return "重做操作"
            }
        })
        let isMasterOnly = operations.allSatisfy { $0.isMasterFX }
        return (isMasterOnly ? "MASTER · " : "") + kinds.sorted().joined(separator: "、") + "（\(operations.count) 项）"
    }

    private static func singleLineDescription(_ raw: String, fallback: String, limit: Int) -> String {
        let cleaned = raw
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        let text = cleaned.isEmpty ? fallback : cleaned
        guard text.count > limit else { return text }
        return String(text.prefix(max(1, limit - 1))) + "…"
    }

    private static func escapeTSV(_ value: String) -> String {
        value.replacingOccurrences(of: "%", with: "%25").replacingOccurrences(of: "\t", with: "%09").replacingOccurrences(of: "\n", with: "%0A").replacingOccurrences(of: "\r", with: "%0D")
    }

    static func escapeCommandField(_ value: String) -> String {
        escapeTSV(value)
    }

    private static func unescapeTSV(_ value: String) -> String {
        value.removingPercentEncoding ?? value
    }
}
