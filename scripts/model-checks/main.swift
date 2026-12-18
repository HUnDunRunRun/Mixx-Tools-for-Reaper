import AVFoundation
import Foundation

var failures = 0
func check(_ name: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
    if condition {
        print("PASS  \(name)")
    } else {
        failures += 1
        print("FAIL  \(name)  \(detail())")
    }
}

func mono(_ name: String) -> AudioAsset {
    AudioAsset(url: URL(fileURLWithPath: "/tmp/\(name)"), duration: 0, sampleRate: 48_000,
               channels: 1, peaks: [], frequencyBands: [])
}

// Track color palette: fixed numbering, added grays, pinned common colors and
// session-only history ordering.
let trackColorPresets = TrackColorPreset.all
check("54 track color presets", trackColorPresets.count == 54)
check("track color numbers sequential", trackColorPresets.map(\.number) == Array(1...54))
check("chromatic color order stable",
      trackColorPresets[0].numberedName == "01 红 · 浅"
        && trackColorPresets[1].numberedName == "02 红 · 亮"
        && trackColorPresets[47].numberedName == "48 玫红 · 暗")
check("gray family fills last row",
      trackColorPresets[48].numberedName == "49 灰 · 白"
        && trackColorPresets[50].numberedName == "51 灰 · 中"
        && trackColorPresets[53].numberedName == "54 灰 · 黑")
check("preset colors are unique", Set(trackColorPresets.map(\.colorValue)).count == 54)
check("common colors are pinned in order",
      TrackColorPreset.common.map(\.number) == [2, 6, 10, 14, 18, 22, 26, 30, 34, 38, 42, 46, 49, 54])
check("common colors resolve to presets", TrackColorPreset.common.count == 14)
check("preset lookup matches exact RGB",
      TrackColorPreset.matching(TrackColorValue(red: 235, green: 78, blue: 78))?.numberedName == "02 红 · 亮")
check("preset lookup rejects custom RGB",
      TrackColorPreset.matching(TrackColorValue(red: 1, green: 2, blue: 3)) == nil)
let clampedColor = TrackColorValue(red: -5, green: 300, blue: 128)
check("track color values clamp",
      clampedColor.red == 0 && clampedColor.green == 255 && clampedColor.blue == 128)

let historyRed = TrackColorValue(red: 235, green: 78, blue: 78)
let historyCustom = TrackColorValue(red: 1, green: 2, blue: 3)
var trackColorHistory: [TrackColorValue] = []
trackColorHistory = TrackColorHistory.adding(historyRed, to: trackColorHistory)
trackColorHistory = TrackColorHistory.adding(historyCustom, to: trackColorHistory)
trackColorHistory = TrackColorHistory.adding(historyRed, to: trackColorHistory)
check("color history deduplicates and moves to front",
      trackColorHistory == [historyRed, historyCustom])
for index in 0..<20 {
    trackColorHistory = TrackColorHistory.adding(
        TrackColorValue(red: index, green: 7, blue: 9),
        to: trackColorHistory
    )
}
check("color history keeps newest 12",
      trackColorHistory.count == TrackColorHistory.limit
        && trackColorHistory.first?.red == 19
        && trackColorHistory.last?.red == 8)

// Material check findings and duplicate grouping.
func materialCheckAsset(
    _ name: String,
    duration: TimeInterval = 1,
    sampleRate: Double = 48_000,
    channels: Int = 2,
    peak: Float = 0.5,
    truePeak: Double? = nil
) -> AudioAsset {
    AudioAsset(url: URL(fileURLWithPath: "/tmp/\(name)"), duration: duration,
               sampleRate: sampleRate, channels: channels, peaks: [[peak]],
               frequencyBands: [], truePeakDBTP: truePeak)
}
func findingKinds(_ assets: [AudioAsset]) -> [MaterialCheckKind] {
    MaterialCheckBuilder.findings(for: assets).map(\.kind)
}
check("material checks return nothing for empty asset list",
      MaterialCheckBuilder.findings(for: []).isEmpty)
let rateA = materialCheckAsset("rate-a.wav", sampleRate: 48_000)
let rateB = materialCheckAsset("rate-b.wav", sampleRate: 44_100)
check("material check detects mixed sample rates",
      findingKinds([rateA, rateB]) == [.sampleRate]
        && MaterialCheckBuilder.findings(for: [rateA, rateB]).first?.assetIDs == [rateA.id, rateB.id])
let durationA = materialCheckAsset("duration-a.wav", duration: 1.0)
let durationB = materialCheckAsset("duration-b.wav", duration: 2.0)
check("material check detects duration spread",
      findingKinds([durationA, durationB]) == [.durationSpread])
let silent = materialCheckAsset("silent.wav", peak: 0.0001)
check("material check detects silence",
      findingKinds([silent]) == [.silence]
        && MaterialCheckBuilder.findings(for: [silent]).first?.severity == .warning)
let clipped = materialCheckAsset("clipped.wav", peak: 0.999)
check("material check detects clipping", findingKinds([clipped]) == [.clipping])
let hotTruePeak = materialCheckAsset("hot.wav", truePeak: -0.05)
check("material check detects true peak",
      findingKinds([hotTruePeak]) == [.truePeak])
let unpairedLeft = materialCheckAsset("26 Snare_L.wav", channels: 1)
let unpairedRight = materialCheckAsset("27 Snare_R.wav", channels: 1)
check("material check reports unpaired side assets by ID",
      MaterialCheckBuilder.findings(for: [unpairedLeft]).first?.assetIDs == [unpairedLeft.id]
        && MaterialCheckBuilder.findings(for: [unpairedLeft, unpairedRight]).isEmpty
        && LRAutoPairer.unpairedSideAssets([unpairedLeft]).map(\.id) == [unpairedLeft.id])
let mixedMono = materialCheckAsset("mono.wav", channels: 1)
let mixedStereo = materialCheckAsset("stereo.wav", channels: 2)
check("material check detects mixed channel layouts",
      findingKinds([mixedMono, mixedStereo]) == [.mixedChannels])
let duplicateA = UUID(), duplicateB = UUID(), duplicateC = UUID(), singleAssetID = UUID()
let duplicateGroups = MaterialDuplicateGrouping.groups(
    from: [duplicateA: "hash-a", duplicateB: "hash-b", duplicateC: "hash-b", singleAssetID: "hash-single"],
    orderedIDs: [singleAssetID, duplicateB, duplicateC, duplicateA]
)
check("duplicate grouping keeps repeated hashes in asset order",
      duplicateGroups.count == 1
        && duplicateGroups[0].contentHash == "hash-b"
        && duplicateGroups[0].assetIDs == [duplicateB, duplicateC]
        && duplicateGroups[0].assetCount == 2)

// Filename tag suggestions, including the misspelled stem names found in the
// supplied libraries ("Tumpets") and numeric prefixes.
for (name, expected) in [
    ("01 KIK IN", "KICK MIX"),
    ("04 SNR TOP", "SNARE MIX"),
    ("06 TOM1", "TOM MIX"),
    ("10 HAT", "CYMBAL MIX"),
    ("16 COMP_L", "UNCATEGORIZED"),
    ("12_Snare.Sample.Room 2_01.R", "DR ROOM MIX"),
    ("28_OH_01.R", "OVERHEAD MIX"),
    ("35_SPX 90_01.R", "FXS MIX"),
    ("Stac Tumpets", "HORN MIX"),
    ("Vox Stabs L", "VOC MIX"),
    ("01OH L-glued", "OVERHEAD MIX"),
    ("52_GTR2 DI Harms_01", "GTR MIX"),
    ("Piano Main", "ACOUSTIC PIANO MIX"),
    ("Bass Drum", "KICK MIX"),
    ("808 Kick", "KICK MIX"),
    ("808", "BASS MIX"),
    ("Drum Loop", "DRUM MIX"),
    ("Perc Loop", "PERC MIX"),
    ("Conga", "PERC MIX"),
] {
    let tag = AudioAsset.suggestedTag(for: name)
    check("tag \(name)", tag == expected, "got \(tag), expected \(expected)")
}

// A group keeps its stable id when its target name is changed.
var group = MixGroup(name: "OVERHEAD MIX")
group.name = "OH MIX"
check("group id stable after rename", group.id == "OVERHEAD MIX" && group.name == "OH MIX")
let encodedGroups = try! JSONEncoder().encode([group])
let decodedGroups = try! JSONDecoder().decode([MixGroup].self, from: encodedGroups)
check("group codable round trip", decodedGroups.first?.id == "OVERHEAD MIX" && decodedGroups.first?.name == "OH MIX")

// Category classification for group names and the token matcher used to
// choose between groups of the same category.
for (name, expected) in [
    ("OH MIX", AudioTagCategory.overhead),
    ("KICK MIX", .kick),
    ("SNARE MIX", .snare),
    ("TOM MIX", .tom),
    ("CYMBAL MIX", .cymbal),
    ("BASS MIX", .bass),
    ("GTR MIX", .guitar),
    ("KB MIX", .keys),
    ("SYNTH MIX", .synth),
    ("STRING MIX", .strings),
    ("HORN MIX", .horns),
    ("VOC MIX", .vocals),
    ("OVERHEAD MIX", .overhead),
    ("DR ROOM MIX", .room),
    ("ROOM MIX", .room),
    ("A PIANO MIX", .piano),
    ("ACOUSTIC PIANO MIX", .piano),
    ("AC GTR MIX", .acousticGuitar),
    ("AGR MIX", .acousticGuitar),
    ("VOCALS MIX", .vocals),
    ("BV MIX", .backingVocals),
    ("DRUM FX", .fx),
    ("FXS MIX", .fx),
    ("DRUM MIX", .drums),
    ("DRUMS MIX", .drums),
    ("KICKS MIX", .kick),
    ("PERC MIX", .percussion),
    ("PERCS MIX", .percussion),
    ("SYNTHS MIX", .synth),
    ("808 MIX", .bass),
    ("SUB MIX", .bass),
] {
    let category = AudioAsset.groupCategory(name)
    check("group category \(name)", category == expected, "got \(String(describing: category))")
}
check("match tokens room", AudioAsset.matchTokens("DR ROOM MIX") == ["room"], "\(AudioAsset.matchTokens("DR ROOM MIX"))")
check("match tokens piano", AudioAsset.matchTokens("A PIANO MIX") == ["piano"], "\(AudioAsset.matchTokens("A PIANO MIX"))")
check("match tokens vocals stem", AudioAsset.matchTokens("VOCALS MIX") == ["vocal"], "\(AudioAsset.matchTokens("VOCALS MIX"))")
check("match tokens 808", AudioAsset.matchTokens("808 MIX") == ["808"], "\(AudioAsset.matchTokens("808 MIX"))")

// Automatic MIX matching exposes rule-based confidence without changing the
// chosen group. The legacy aliases keep old rule targets resolvable.
let matchGroups = [
    MixGroup(name: "KICK MIX"),
    MixGroup(name: "SNARE MIX"),
    MixGroup(name: "FX MIX"),
    MixGroup(id: "DR ROOM MIX", name: "DR ROOM MIX"),
    MixGroup(id: "custom-kick", name: "KICK BUS")
]
let ruleMatch = AudioTagMatcher.resolve(
    filename: "Snare Top Take.wav",
    rules: [AudioTagRule(keyword: "snare", group: "KICK MIX")],
    groups: matchGroups,
    detectedReaperMixNames: []
)
check("rule match confidence", ruleMatch?.confidence == .rule, "\(String(describing: ruleMatch?.confidence))")
check("rule match keeps rule target", ruleMatch?.groupID == "KICK MIX", ruleMatch?.groupID ?? "nil")
check("rule match evidence", ruleMatch?.evidence.ruleKeyword == "snare")

let disabledRule = AudioTagRule(keyword: "snare", group: "KICK MIX", enabled: false)
let noRuleMatch = AudioTagMatcher.resolve(
    filename: "Snare Top Take.wav",
    rules: [disabledRule],
    groups: matchGroups,
    detectedReaperMixNames: []
)
check("disabled rule ignored", noRuleMatch?.confidence != .rule && noRuleMatch?.groupID == "SNARE MIX")

let highMatch = AudioTagMatcher.resolve(
    filename: "Snare Top.wav",
    rules: [],
    groups: matchGroups,
    detectedReaperMixNames: ["SNARE MIX"]
)
check("high confidence", highMatch?.confidence == .high, "\(String(describing: highMatch?.confidence))")
check("high confidence evidence", highMatch?.evidence.strongEvidenceCount == 3
      && highMatch?.evidence.specificTokenMatches == ["snare"])

let twoSignalHigh = AudioTagMatcher.resolve(
    filename: "Snare Take.wav",
    rules: [],
    groups: matchGroups,
    detectedReaperMixNames: []
)
check("two strong signals are high", twoSignalHigh?.confidence == .high
      && twoSignalHigh?.evidence.hasCanonicalName == true
      && twoSignalHigh?.evidence.specificTokenMatches == ["snare"],
      "\(String(describing: twoSignalHigh?.confidence))")

let canonicalMedium = AudioTagMatcher.resolve(
    filename: "SNR Take.wav",
    rules: [],
    groups: matchGroups,
    detectedReaperMixNames: []
)
check("canonical-only medium", canonicalMedium?.confidence == .medium
      && canonicalMedium?.groupID == "SNARE MIX")

let reaperMedium = AudioTagMatcher.resolve(
    filename: "BD Take.wav",
    rules: [],
    groups: matchGroups,
    detectedReaperMixNames: ["KICK BUS"]
)
check("reaper-only medium", reaperMedium?.confidence == .medium
      && reaperMedium?.groupID == "custom-kick")

let genericMatch = AudioTagMatcher.resolve(
    filename: "FX.wav",
    rules: [],
    groups: matchGroups,
    detectedReaperMixNames: []
)
check("generic-only low", genericMatch?.confidence == .low
      && genericMatch?.evidence.specificTokenMatches.isEmpty == true
      && genericMatch?.evidence.genericTokenMatches == ["fx"])

let tieMatch = AudioTagMatcher.resolve(
    filename: "Kick Take.wav",
    rules: [],
    groups: [MixGroup(id: "kick-a", name: "KICK MIX"), MixGroup(id: "kick-b", name: "KICK MIX")],
    detectedReaperMixNames: ["KICK MIX"]
)
check("tie lowers confidence", tieMatch?.confidence == .low
      && tieMatch?.evidence.tiedGroupNames.count == 2, "\(String(describing: tieMatch))")
check("tie keeps original order", tieMatch?.groupID == "kick-a", tieMatch?.groupID ?? "nil")

let legacyRuleMatch = AudioTagMatcher.resolve(
    filename: "Room Take.wav",
    rules: [AudioTagRule(keyword: "room", group: "ROOM MIX")],
    groups: matchGroups,
    detectedReaperMixNames: []
)
check("legacy group alias resolves", legacyRuleMatch?.groupID == "DR ROOM MIX",
      legacyRuleMatch?.groupID ?? "nil")
check("legacy legacy id lookup", AudioTagMatcher.resolveGroupID("OH MIX", in: [MixGroup(name: "OVERHEAD MIX")]) == "OVERHEAD MIX")

let noCandidate = AudioTagMatcher.resolve(
    filename: "Conga.wav",
    rules: [],
    groups: matchGroups,
    detectedReaperMixNames: []
)
check("unassigned has no confidence", noCandidate == nil, "\(String(describing: noCandidate))")

// L/R pairs whose two sides carry different leading track numbers.
var pairs = [mono("12 OH_L.wav"), mono("13 OH_R.wav"), mono("14 ROOM_L.wav"), mono("15 ROOM_R.wav")]
LRAutoPairer.pair(&pairs)
let pairIDs = Set(pairs.compactMap(\.pairID))
check("numeric-prefixed pairs found", pairIDs.count == 2, "\(pairIDs.count)")
check("OH pan", pairs[0].pan == -1 && pairs[1].pan == 1, "\(pairs[0].pan), \(pairs[1].pan)")
check("ROOM pan", pairs[2].pan == -1 && pairs[3].pan == 1)
check("unpaired report empty", LRAutoPairer.unpairedSideFiles(pairs).isEmpty)

// A pair whose whole name is numeric (808 bass) must still pair.
var numericPair = [mono("808 L.wav"), mono("808 R.wav")]
LRAutoPairer.pair(&numericPair)
check("numeric-only pair found", numericPair.allSatisfy { $0.pairID != nil })

// Different instruments with L/R suffixes must not be paired.
var different = [mono("01 Kick_L.wav"), mono("02 Snare_R.wav")]
LRAutoPairer.pair(&different)
check("different instruments not paired", different.allSatisfy { $0.pairID == nil })

// An unpaired side is still reported.
var single = [mono("27Conga L.wav")]
LRAutoPairer.pair(&single)
check("single side reported", LRAutoPairer.unpairedSideFiles(single) == ["27Conga L"],
      "\(LRAutoPairer.unpairedSideFiles(single))")

// RPP template extraction keeps *_ MIX and DRUM FX, drops ROUGH MIX.
let rppURL = FileManager.default.temporaryDirectory.appendingPathComponent("reaperprep-check-\(UUID().uuidString).rpp")
let rpp = """
<REAPER_PROJECT 0.1 "7.0"
  <TRACK
    NAME "OH MIX"
  >
  <TRACK
    NAME "ROUGH MIX"
  >
  <TRACK
    NAME "DRUM FX"
  >
  <TRACK
    NAME "VOCALS"
    <ITEM
      NAME "ITEM MIX"
      <TAKE
        NAME "TAKE MIX"
      >
    >
  >
>
"""
try! rpp.write(to: rppURL, atomically: true, encoding: .utf8)
let mixGroups = try! RPPTemplateReader.mixGroups(at: rppURL)
check("RPP groups ignore item and take names", Set(mixGroups.map(\.name)) == ["OH MIX", "DRUM FX"], "\(mixGroups.map(\.name))")
try? FileManager.default.removeItem(at: rppURL)

// Batch routing planner: one-to-many, many-to-one, many-to-many and cycles.
let oneToMany = RouteBatchPlanner.additions(sourceGUIDs: ["A"], destinationGUIDs: ["B", "C"], existing: [:])
check("route one-to-many", oneToMany.edges.map { "\($0.0)->\($0.1)" } == ["A->B", "A->C"] && oneToMany.skipped == 0)
let manyToOne = RouteBatchPlanner.additions(sourceGUIDs: ["A", "B"], destinationGUIDs: ["C"], existing: [:])
check("route many-to-one", manyToOne.edges.count == 2 && manyToOne.skipped == 0)
let mutual = RouteBatchPlanner.additions(sourceGUIDs: ["A", "B"], destinationGUIDs: ["A", "B"], existing: [:])
check("route mutual cycle rejected", mutual.edges.map { "\($0.0)->\($0.1)" } == ["A->B"] && mutual.skipped == 3,
      "\(mutual)")
let existingSkip = RouteBatchPlanner.additions(sourceGUIDs: ["A"], destinationGUIDs: ["B"], existing: ["A": ["B"]])
check("route existing skipped", existingSkip.edges.isEmpty && existingSkip.skipped == 1)
let longCycle = RouteBatchPlanner.additions(sourceGUIDs: ["C"], destinationGUIDs: ["A"],
                                            existing: ["A": ["B"], "B": ["C"]])
check("route long cycle rejected", longCycle.edges.isEmpty && longCycle.skipped == 1)
let maximal = RouteBatchPlanner.additions(sourceGUIDs: ["A", "B", "C"], destinationGUIDs: ["A", "B", "C"], existing: [:])
check("route maximal acyclic batch", maximal.edges.count == 3 && maximal.skipped == 6, "\(maximal)")


// Folder-aware routing graph and exact bridge protocol checks.
let folderGraph = RoutingGraph.effective(
    explicit: ["P": [], "C": []],
    parentByChild: ["C": "P"],
    sendsToMaster: ["C"]
)
check("folder edge included", folderGraph["C"]?.contains("P") == true, "\(folderGraph)")
let folderOff = RoutingGraph.effective(
    explicit: ["P": [], "C": []],
    parentByChild: ["C": "P"],
    sendsToMaster: []
)
check("folder edge omitted when master send off", folderOff["C"]?.contains("P") != true)
let parentToChild = RouteBatchPlanner.additions(
    sourceGUIDs: ["P"], destinationGUIDs: ["C"],
    existing: ["P": [], "C": []],
    cycleGraph: folderGraph
)
check("parent to child blocked by folder edge", parentToChild.edges.isEmpty && parentToChild.skipped == 1,
      "\(parentToChild)")
check("folder graph has no existing cycle", !RoutingGraph.hasCycle(folderGraph))
check("explicit cycle detected", RoutingGraph.hasCycle(["A": ["B"], "B": ["A"]]))
let cycleOrder: [String: Set<String>] = ["A": ["C"], "B": ["A"], "C": ["B"], "D": []]
check("first cycle track follows project order",
      RoutingGraph.firstCycleTrack(in: cycleOrder, order: ["D", "B", "A", "C"]) == "B")
check("first cycle track nil for acyclic graph",
      RoutingGraph.firstCycleTrack(in: ["A": ["B"], "B": []], order: ["A", "B"]) == nil)
check("protocol 14 compatible", BridgeProtocol.isCompatible(14))
check("protocol 13 rejected", !BridgeProtocol.isCompatible(13))
check("protocol 5 rejected", !BridgeProtocol.isCompatible(5))
check("protocol 7 rejected", !BridgeProtocol.isCompatible(7))
var refreshState = PluginCatalogRefreshState()
let refreshStart = Date(timeIntervalSince1970: 100)
refreshState.begin(requestID: "req-1", at: refreshStart)
check("plugin refresh begins", refreshState.isRefreshing && refreshState.requestID == "req-1")
check("plugin refresh rejects wrong request",
      !refreshState.complete(requestID: "other", count: 9, at: refreshStart.addingTimeInterval(1)))
check("plugin refresh keeps pending after wrong request", refreshState.isRefreshing)
check("plugin refresh completes matching request",
      refreshState.complete(requestID: "req-1", count: 9, at: refreshStart.addingTimeInterval(1)))
check("plugin refresh success state",
      refreshState.phase == .succeeded && !refreshState.isRefreshing && refreshState.pluginCount == 9)
var timedRefresh = PluginCatalogRefreshState()
timedRefresh.begin(requestID: "req-2", at: refreshStart)
check("plugin refresh not timed out early",
      !timedRefresh.hasTimedOut(at: refreshStart.addingTimeInterval(14), limit: 15))
check("plugin refresh times out", timedRefresh.hasTimedOut(at: refreshStart.addingTimeInterval(16), limit: 15))
timedRefresh.fail("timeout")
check("plugin refresh failure state",
      timedRefresh.phase == .failed && timedRefresh.errorMessage == "timeout" && !timedRefresh.isRefreshing)
timedRefresh.noteCatalog(count: 5, at: refreshStart.addingTimeInterval(20))
check("catalog arrival clears failure", timedRefresh.phase == .succeeded && timedRefresh.errorMessage == nil)
check("mix group name valid", MixGroupName.normalized("  VOC MIX  ") == "VOC MIX")
check("mix group name drum fx", MixGroupName.normalized("DRUM FX") == "DRUM FX")
check("mix group name invalid", MixGroupName.normalized("VOCALS") == nil)
check("mix group name case same", MixGroupName.same("voc mix", "VOC MIX"))
check("mix group folded", MixGroupName.folded("VOC MIX") == MixGroupName.folded("voc mix"))

// Project documents are local JSON and must round-trip without REAPER.
let projectRecord = AppProjectAsset(
    path: "/tmp/kick.wav", tag: "KICK MIX", isAutoTagged: false,
    pan: -1, pairID: UUID(), pairSide: .left
)
let projectDoc = AppProjectDocument(
    name: "Test Project", savedAt: Date(timeIntervalSince1970: 1_000),
    assets: [projectRecord],
    groups: [MixGroup(id: "KICK MIX", name: "KICK MIX")],
    tagRules: [AudioTagRule(keyword: "KIK", group: "KICK MIX")],
    tagHistory: [TagAssignmentRecord(
        assetID: nil, filename: "kick.wav", fromTag: "UNCATEGORIZED", fromName: "未分配",
        toTag: "KICK MIX", toName: "KICK MIX", source: .manual, note: "单条"
    )]
)
let projectData = try! JSONEncoder().encode(projectDoc)
let projectDecoded = try! JSONDecoder().decode(AppProjectDocument.self, from: projectData)
check("project document round trip", projectDecoded.name == "Test Project" &&
      projectDecoded.assets.first?.pairSide == .left &&
      projectDecoded.assets.first?.pairID == projectRecord.pairID &&
      projectDecoded.tagHistory?.first?.toName == "KICK MIX")
let templateDoc = AppProjectTemplate(
    name: "Template", savedAt: Date(timeIntervalSince1970: 2_000),
    groups: projectDoc.groups, tagRules: projectDoc.tagRules
)
let templateDecoded = try! JSONDecoder().decode(AppProjectTemplate.self, from: JSONEncoder().encode(templateDoc))
check("project template round trip", templateDecoded.groups.count == 1 && templateDecoded.tagRules.count == 1)
let recoveryDoc = AppRecoveryDocument(
    savedAt: Date(timeIntervalSince1970: 3_000),
    projectURL: "/tmp/Test.mixxproj",
    document: projectDoc
)
let recoveryDecoded = try! JSONDecoder().decode(AppRecoveryDocument.self, from: JSONEncoder().encode(recoveryDoc))
check("recovery document round trip", recoveryDecoded.projectURL == "/tmp/Test.mixxproj" &&
      recoveryDecoded.document.name == "Test Project" &&
      recoveryDecoded.document.assets.count == 1)
check("project supports relative asset paths", AppProjectAsset(
    path: "Media/kick.wav", tag: "KICK MIX", isAutoTagged: false,
    pan: 0, pairID: nil, pairSide: nil
).path == "Media/kick.wav")

// Peak analysis + band analysis through the real Accelerate path.
func writeTone(url: URL, frequency: Double) throws {
    let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
    let file = try AVAudioFile(forWriting: url, settings: format.settings)
    let frameCount = AVAudioFrameCount(48_000 * 2)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
    buffer.frameLength = frameCount
    let samples = buffer.floatChannelData![0]
    for frame in 0..<Int(frameCount) {
        samples[frame] = Float(0.5 * sin(2 * .pi * frequency * Double(frame) / 48_000))
    }
    try file.write(from: buffer)
}

let lowURL = FileManager.default.temporaryDirectory.appendingPathComponent("reaperprep-low-\(UUID().uuidString).caf")
let highURL = FileManager.default.temporaryDirectory.appendingPathComponent("reaperprep-high-\(UUID().uuidString).caf")
do {
    try writeTone(url: lowURL, frequency: 100)
    try writeTone(url: highURL, frequency: 8_000)
    let low = try AudioAnalyzer.read(lowURL)
    let high = try AudioAnalyzer.read(highURL)
    check("peak amplitude", abs(low.peakAmplitude - 0.5) < 0.02, "\(low.peakAmplitude)")
    let lowBands = low.frequencyBands[0]
    let highBands = high.frequencyBands[0]
    check("100 Hz lands in low band", (lowBands[0].max() ?? 0) > (lowBands[2].max() ?? 0) * 2,
          "\(lowBands[0].max() ?? 0) vs \(lowBands[2].max() ?? 0)")
    check("8 kHz lands in high band", (highBands[2].max() ?? 0) > (highBands[0].max() ?? 0) * 2,
          "\(highBands[2].max() ?? 0) vs \(highBands[0].max() ?? 0)")
    check("integrated LUFS computed", (low.integratedLUFS ?? 0) < -8 && (low.integratedLUFS ?? 0) > -12,
          "\(low.integratedLUFS ?? .nan)")
    check("true peak computed", (low.truePeakDBTP ?? -99) > -7 && (low.truePeakDBTP ?? -99) < -5.5,
          "\(low.truePeakDBTP ?? .nan)")
    check("high-frequency tone is louder after K-weighting", (high.integratedLUFS ?? 0) > (low.integratedLUFS ?? 0),
          "\(high.integratedLUFS ?? .nan) vs \(low.integratedLUFS ?? .nan)")
} catch {
    check("audio analysis", false, "\(error)")
}
try? FileManager.default.removeItem(at: lowURL)
try? FileManager.default.removeItem(at: highURL)

print(failures == 0 ? "\nAll model checks passed." : "\n\(failures) check(s) failed.")
exit(failures == 0 ? 0 : 1)
