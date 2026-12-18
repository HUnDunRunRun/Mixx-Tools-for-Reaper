import AVFoundation
import Accelerate
import AppKit
import Foundation

struct TrackColorValue: Hashable, Sendable {
    let red: Int
    let green: Int
    let blue: Int

    init(red: Int, green: Int, blue: Int) {
        self.red = min(255, max(0, red))
        self.green = min(255, max(0, green))
        self.blue = min(255, max(0, blue))
    }

    var hex: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    var preset: TrackColorPreset? {
        TrackColorPreset.matching(self)
    }
}

struct TrackColorPreset: Identifiable, Hashable, Sendable {
    let number: Int
    let name: String
    let red: Int
    let green: Int
    let blue: Int

    var id: Int { number }
    var numberLabel: String { String(format: "%02d", number) }
    var numberedName: String { "\(numberLabel) \(name)" }
    var hex: String { String(format: "#%02X%02X%02X", red, green, blue) }
    var rgbDescription: String { "\(red), \(green), \(blue)" }
    var colorValue: TrackColorValue { TrackColorValue(red: red, green: green, blue: blue) }

    static let all: [TrackColorPreset] = {
        let families: [(String, [(String, Int, Int, Int)])] = [
            ("红", [("浅", 255, 128, 128), ("亮", 235, 78, 78), ("深", 190, 35, 45), ("暗", 112, 25, 36)]),
            ("橙", [("浅", 255, 184, 104), ("亮", 245, 135, 47), ("深", 195, 83, 25), ("暗", 122, 48, 20)]),
            ("黄", [("浅", 255, 224, 112), ("亮", 238, 194, 45), ("深", 178, 136, 20), ("暗", 110, 85, 16)]),
            ("黄绿", [("浅", 211, 231, 105), ("亮", 166, 197, 50), ("深", 108, 145, 29), ("暗", 66, 95, 22)]),
            ("绿", [("浅", 137, 219, 141), ("亮", 70, 180, 91), ("深", 35, 126, 57), ("暗", 20, 82, 43)]),
            ("青绿", [("浅", 112, 219, 197), ("亮", 49, 175, 154), ("深", 26, 123, 111), ("暗", 17, 78, 75)]),
            ("青", [("浅", 115, 207, 231), ("亮", 54, 164, 201), ("深", 35, 114, 158), ("暗", 24, 71, 105)]),
            ("蓝", [("浅", 128, 174, 255), ("亮", 68, 125, 231), ("深", 40, 78, 179), ("暗", 29, 48, 111)]),
            ("靛", [("浅", 156, 158, 248), ("亮", 106, 104, 217), ("深", 67, 62, 158), ("暗", 42, 39, 103)]),
            ("紫", [("浅", 199, 153, 245), ("亮", 155, 102, 218), ("深", 111, 66, 162), ("暗", 70, 42, 111)]),
            ("洋红", [("浅", 239, 147, 211), ("亮", 215, 89, 178), ("深", 160, 49, 126), ("暗", 105, 34, 88)]),
            ("玫红", [("浅", 255, 160, 173), ("亮", 235, 101, 124), ("深", 180, 55, 83), ("暗", 115, 33, 58)]),
            ("灰", [
                ("白", 247, 248, 250), ("浅", 220, 224, 230), ("中", 151, 160, 172),
                ("深", 90, 100, 113), ("暗", 38, 43, 52), ("黑", 16, 17, 21)
            ])
        ]
        var presets: [TrackColorPreset] = []
        for (family, shades) in families {
            for (shade, red, green, blue) in shades {
                presets.append(
                    TrackColorPreset(
                        number: presets.count + 1,
                        name: "\(family) · \(shade)",
                        red: red,
                        green: green,
                        blue: blue
                    )
                )
            }
        }
        return presets
    }()

    private static let commonNumbers = [2, 6, 10, 14, 18, 22, 26, 30, 34, 38, 42, 46, 49, 54]
    static let common: [TrackColorPreset] = commonNumbers.compactMap { number in
        all.first { $0.number == number }
    }

    static func matching(_ value: TrackColorValue) -> TrackColorPreset? {
        all.first { $0.colorValue == value }
    }
}

enum TrackColorHistory {
    static let limit = 12

    static func adding(_ color: TrackColorValue, to history: [TrackColorValue], limit: Int = limit) -> [TrackColorValue] {
        let cap = max(1, limit)
        var updated = history.filter { $0 != color }
        updated.insert(color, at: 0)
        return Array(updated.prefix(cap))
    }
}

enum MaterialCheckSeverity: String, Hashable, Sendable {
    case warning
    case info
}

enum MaterialCheckKind: String, Hashable, Sendable {
    case sampleRate
    case durationSpread
    case silence
    case clipping
    case truePeak
    case unpairedChannels
    case mixedChannels
}

struct MaterialCheckFinding: Identifiable, Hashable, Sendable {
    let kind: MaterialCheckKind
    let severity: MaterialCheckSeverity
    let title: String
    let detail: String
    let assetIDs: [UUID]

    var id: String { kind.rawValue }
}

struct MaterialDuplicateGroup: Identifiable, Hashable, Sendable {
    let contentHash: String
    let assetIDs: [UUID]

    var id: String { contentHash }
    var assetCount: Int { assetIDs.count }
}

enum MaterialDuplicateGrouping {
    /// Groups assets by content hash while preserving the asset list order
    /// inside each group and the first-seen order between groups.
    static func groups(from hashes: [UUID: String], orderedIDs: [UUID]) -> [MaterialDuplicateGroup] {
        var byHash: [String: [UUID]] = [:]
        var firstIndex: [String: Int] = [:]
        var seen: Set<UUID> = []
        for (index, id) in orderedIDs.enumerated() where seen.insert(id).inserted {
            guard let hash = hashes[id] else { continue }
            if firstIndex[hash] == nil { firstIndex[hash] = index }
            byHash[hash, default: []].append(id)
        }
        return byHash.compactMap { hash, ids in
            ids.count > 1 ? MaterialDuplicateGroup(contentHash: hash, assetIDs: ids) : nil
        }.sorted { lhs, rhs in
            if lhs.assetIDs.count != rhs.assetIDs.count {
                return lhs.assetIDs.count > rhs.assetIDs.count
            }
            return (firstIndex[lhs.contentHash] ?? Int.max) < (firstIndex[rhs.contentHash] ?? Int.max)
        }
    }
}

enum AudioTagCategory: String, CaseIterable, Sendable {
    case overhead, kick, snare, tom, cymbal, room, fx, bass, guitar, acousticGuitar
    case keys, piano, synth, strings, horns, vocals, backingVocals, drums, percussion

    var canonicalGroupName: String {
        switch self {
        case .overhead: return "OVERHEAD MIX"
        case .kick: return "KICK MIX"
        case .snare: return "SNARE MIX"
        case .tom: return "TOM MIX"
        case .cymbal: return "CYMBAL MIX"
        case .room: return "DR ROOM MIX"
        case .fx: return "FXS MIX"
        case .bass: return "BASS MIX"
        case .guitar: return "GTR MIX"
        case .acousticGuitar: return "AGR MIX"
        case .keys: return "KB MIX"
        case .piano: return "ACOUSTIC PIANO MIX"
        case .synth: return "SYNTH MIX"
        case .strings: return "STRING MIX"
        case .horns: return "HORN MIX"
        case .vocals: return "VOC MIX"
        case .backingVocals: return "BV MIX"
        case .drums: return "DRUM MIX"
        case .percussion: return "PERC MIX"
        }
    }
}

struct AudioAsset: Identifiable, Hashable, Sendable {
    let id: UUID
    let url: URL
    let duration: TimeInterval
    let sampleRate: Double
    let channels: Int
    let peaks: [[Float]]
    /// Highest absolute sample in any channel. Computed once at import so peak
    /// normalization and diagnostics do not copy every waveform repeatedly.
    let peakAmplitude: Float
    /// Per-channel low, mid, and high frequency envelopes for DJ-style waveforms.
    let frequencyBands: [[[Float]]]
    /// BS.1770 K-weighted integrated loudness and a 4x-oversampled true-peak estimate.
    let integratedLUFS: Double?
    let truePeakDBTP: Double?
    var tag: String
    /// True while the tag came from filename/rule matching. A manual tag is
    /// never overwritten when groups change.
    var isAutoTagged: Bool
    var pan: Double
    var pairID: UUID?
    var pairSide: PairSide?

    init(url: URL, duration: TimeInterval, sampleRate: Double, channels: Int, peaks: [[Float]], frequencyBands: [[[Float]]] = [], tag: String? = nil, pan: Double = 0, pairID: UUID? = nil, pairSide: PairSide? = nil, integratedLUFS: Double? = nil, truePeakDBTP: Double? = nil) {
        self.id = UUID()
        self.url = url
        self.duration = duration
        self.sampleRate = sampleRate
        self.channels = channels
        self.peaks = peaks
        self.peakAmplitude = peaks.flatMap { $0 }.max() ?? 0
        self.frequencyBands = frequencyBands
        self.integratedLUFS = integratedLUFS
        self.truePeakDBTP = truePeakDBTP
        self.tag = tag ?? Self.suggestedTag(for: url.deletingPathExtension().lastPathComponent)
        self.isAutoTagged = tag == nil
        self.pan = pan
        self.pairID = pairID
        self.pairSide = pairSide
    }

    var filename: String { url.lastPathComponent }
    var baseName: String { url.deletingPathExtension().lastPathComponent }
    var isMono: Bool { channels == 1 }
    var formattedDuration: String {
        let total = Int(duration.rounded(.down))
        return String(format: "%02d:%02d:%02d", total / 3600, (total / 60) % 60, total % 60)
    }

    static let unassignedTag = "UNCATEGORIZED"

    static func suggestedTag(for text: String) -> String {
        tagCategory(for: text)?.canonicalGroupName ?? unassignedTag
    }

    /// Category of an audio filename. The category, rather than a fixed group
    /// name, is what lets auto-tagging survive arbitrary Mix renames.
    static func tagCategory(for text: String) -> AudioTagCategory? {
        category(for: text, stripLeadingNumber: true)
    }

    /// Category of a Mix group name (`VOCALS MIX`, `DR ROOM MIX`, ...). Unlike
    /// a filename, a leading number can be meaningful here (`808 MIX`).
    static func groupCategory(_ name: String) -> AudioTagCategory? {
        category(for: name, stripLeadingNumber: false)
    }

    private static func category(for text: String, stripLeadingNumber: Bool) -> AudioTagCategory? {
        let lower = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let separated = lower.replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?<=\p{L})(?=\d)|(?<=\d)(?=\p{L})"#, with: " ", options: .regularExpression)
        var tokens = separated.split(whereSeparator: \.isWhitespace).map(String.init)
        if stripLeadingNumber, tokens.count > 1, tokens.first?.allSatisfy(\.isNumber) == true {
            tokens.removeFirst()
        }
        var words = Set(tokens)
        // Accept common plural group names such as PERCS MIX / KICKS MIX /
        // SYNTHS MIX without listing every plural form by hand.
        for token in tokens where token.count > 3 && token.hasSuffix("s") {
            words.insert(String(token.dropLast()))
        }
        let has: ([String]) -> Bool = { values in !words.isDisjoint(with: values) }
        let begins: ([String]) -> Bool = { prefixes in tokens.contains { token in prefixes.contains(where: token.hasPrefix) } }
        let hasNumberAfterT = tokens.enumerated().contains { index, token in
            token == "t" && tokens.dropFirst(index + 1).first?.allSatisfy(\.isNumber) == true
        }
        let hasNumberAfterRackOrFloor = tokens.enumerated().contains { index, token in
            (token == "rack" || token == "floor") && tokens.dropFirst(index + 1).first?.allSatisfy(\.isNumber) == true
        }
        let compact = tokens.joined()
        let hasBassDrumPair = tokens.enumerated().contains { index, token in
            (token == "bass" && tokens.dropFirst(index + 1).first == "drum") ||
            (token == "drum" && tokens.dropFirst(index + 1).first == "bass")
        }

        // Named effect returns are more specific than the instrument that sent them.
        if has(["spx", "h3000", "480", "plate", "echo", "delay", "reverb", "rev", "magic"])
            || compact.contains("h3000") || compact.contains("480l") { return .fx }
        if has(["fx", "fxs", "sfx", "riser", "sweep", "impact", "whoosh", "noise", "reverse", "downlifter"]) { return .fx }
        if has(["room", "rooms", "rm", "amb", "ambience", "ambient", "drumroom", "monoroom"]) { return .room }
        if has(["oh", "ohs", "overhead", "overheads"]) || (has(["over"]) && has(["head"])) { return .overhead }

        // Drum mic abbreviations found in the supplied stem folders.
        if has(["kick", "kik", "kout", "kin", "bd", "bdi", "bdo", "bassdrum"]) || hasBassDrumPair ||
            (has(["k"]) && has(["in", "out"])) || (has(["bd"]) && has(["in", "out"])) { return .kick }
        if has(["snare", "snr", "sn", "rim", "rimshot"]) { return .snare }
        if has(["tom", "toms", "ftom"]) || (has(["floor"]) && has(["tom"])) || hasNumberAfterT || hasNumberAfterRackOrFloor { return .tom }
        if has(["hh", "hihat", "hihats", "hat", "hats", "ride", "crash", "crashes", "splash", "cymbal", "cymbals", "china", "stack"]) { return .cymbal }
        if has(["perc", "percussion", "conga", "congas", "bongo", "bongos", "cowbell", "shaker", "tambourine", "tamb", "clave", "djembe", "cajon", "timpani", "tabla"]) { return .percussion }
        if has(["drum", "drums", "drumkit", "kit", "drumloop", "drumloops"]) { return .drums }

        let namesGuitar = has(["gtr", "gtrs", "guitar", "guitars", "egt", "eg", "strat", "tele", "electric", "elec"]) || begins(["gtr", "egt"])
        if has(["bv", "bvs", "bgv", "bgvs"]) || begins(["bv", "bgv"]) ||
            ((has(["backing", "backings", "background", "harmony", "harm", "choir", "adlib", "adlibs"]) || begins(["harm", "adlib"])) && !namesGuitar) { return .backingVocals }
        if has(["vocal", "vocals", "vox", "vx", "voc", "voice", "singer", "lv"]) || begins(["vox", "vocal", "bgv"]) { return .vocals }
        if has(["synth"]) && has(["lead", "pluck", "arp", "arps"]) { return .synth }
        if has(["lead"]) && !namesGuitar { return .vocals }
        if has(["bass", "basses", "bassline", "bs", "sub", "subs", "upright", "doublebass", "db", "808"]) { return .bass }
        if (has(["ag", "agr", "acoustic"]) && (has(["ag", "agr"]) || has(["guitar"]) || has(["gtr"]))) ||
            (has(["ac"]) && (has(["guitar"]) || has(["gtr"]))) { return .acousticGuitar }
        if has(["gtr", "gtrs", "guitar", "guitars", "egt", "eg", "strat", "tele", "electric", "elec"]) || begins(["gtr", "egt"]) { return .guitar }
        if has(["piano", "pno"]) { return .piano }
        if has(["keys", "key", "kb", "keyboard", "hammond", "organ", "rhodes", "wurlitzer", "wurli", "ep", "epiano", "clav", "cp70"]) { return .keys }
        if has(["synth", "pgm", "mellotron", "pad", "pads", "atmos", "texture", "drone", "arp", "arps", "pluck"]) { return .synth }
        if has(["string", "strings", "harp", "bow", "violin", "violins", "viola", "cello", "celli", "vln", "vc"]) { return .strings }
        if has(["horn", "horns", "brass", "trumpet", "tpt", "trombone", "tbn", "sax", "flute", "clarinet", "oboe"]) || begins(["tumpet"]) { return .horns }
        if has(["effect", "effects"]) { return .fx }
        return nil
    }

    /// Tokens used to prefer a group whose name is closer to the filename
    /// (`SUB MIX` over `BASS MIX` for an 808 sub, `DRUM FX` over `FXS MIX` for
    /// a drum effect, ...). Plurals are folded and generic words are ignored.
    private static let ignoredMatchTokens: Set<String> = [
        "mix", "bus", "dr", "a", "an", "the", "st", "mono", "stereo", "main", "stem", "stems"
    ]

    static func matchTokens(_ text: String) -> Set<String> {
        let lower = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let separated = lower.replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?<=\p{L})(?=\d)|(?<=\d)(?=\p{L})"#, with: " ", options: .regularExpression)
        var result: Set<String> = []
        for token in separated.split(whereSeparator: \.isWhitespace).map(String.init) {
            if token.allSatisfy(\.isNumber) {
                result.insert(token)
                continue
            }
            if ignoredMatchTokens.contains(token) { continue }
            var normalized = token
            if normalized.count > 3 && normalized.hasSuffix("s") { normalized.removeLast() }
            if !normalized.isEmpty { result.insert(normalized) }
        }
        return result
    }
}

enum PairSide: String, Codable, Hashable, Sendable { case left = "L", right = "R" }

struct MixGroup: Identifiable, Hashable, Sendable, Codable {
    /// Stable internal key. Asset tags and tag rules keep pointing at the same
    /// group when the user renames the target track.
    let id: String
    var name: String

    init(id: String? = nil, name: String) {
        self.id = id ?? name
        self.name = name
    }
}

enum MixGroupName {
    /// Trim and validate a target name. Returns the original spelling so group
    /// display names stay user-controlled.
    static func normalized(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        guard name.uppercased().hasSuffix(" MIX") || name == "DRUM FX" else { return nil }
        return name
    }

    static func same(_ lhs: String, _ rhs: String) -> Bool {
        lhs.caseInsensitiveCompare(rhs) == .orderedSame
    }

    static func folded(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }
}

struct FXChainPreset: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var fxNames: [String]
}

struct AudioTagRule: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var keyword: String
    var group: String
    var enabled = true
}

/// Confidence attached to an automatic MIX match. This is a rule-based
/// explanation of the evidence, not a statistical probability.
enum AudioMatchConfidence: String, Equatable, Sendable {
    case rule
    case high
    case medium
    case low

    var title: String {
        switch self {
        case .rule: return "规则匹配"
        case .high: return "高吻合"
        case .medium: return "中吻合"
        case .low: return "低吻合"
        }
    }

    var shortLabel: String {
        switch self {
        case .rule: return "规则"
        case .high: return "高"
        case .medium: return "中"
        case .low: return "低"
        }
    }

    /// Number of illuminated bars in the confidence signal indicator.
    var signalBars: Int {
        switch self {
        case .rule: return 0
        case .high: return 3
        case .medium: return 2
        case .low: return 1
        }
    }
}

struct AudioMatchEvidence: Equatable, Sendable {
    var ruleKeyword: String?
    var hasReaperGroup = false
    var hasCanonicalName = false
    var specificTokenMatches: [String] = []
    var genericTokenMatches: [String] = []
    var tiedGroupNames: [String] = []

    var strongEvidenceCount: Int {
        (hasReaperGroup ? 1 : 0)
            + (hasCanonicalName ? 1 : 0)
            + (specificTokenMatches.isEmpty ? 0 : 1)
    }

    /// Short, user-facing explanation used by tooltips, inspector text and
    /// VoiceOver values. It intentionally avoids percentages.
    var reasonText: String {
        if let ruleKeyword {
            return "命中标签规则“\(ruleKeyword)”"
        }
        var parts: [String] = []
        if hasReaperGroup { parts.append("REAPER 中已有该 MIX") }
        if hasCanonicalName { parts.append("MIX 名称符合标准名称") }
        if !specificTokenMatches.isEmpty {
            parts.append("专属关键词重合 \(specificTokenMatches.count) 个（\(specificTokenMatches.joined(separator: "、"))）")
        }
        if !genericTokenMatches.isEmpty {
            parts.append("通用效果词重合 \(genericTokenMatches.count) 个（\(genericTokenMatches.joined(separator: "、"))）")
        }
        if parts.isEmpty {
            parts.append("未命中 REAPER 分组、标准名称或关键词")
        }
        if tiedGroupNames.count > 1 {
            parts.append("最高分并列：\(tiedGroupNames.joined(separator: "、"))；沿用原有顺序选择")
        }
        return parts.joined(separator: "；")
    }
}

struct AudioMatchResult: Equatable, Sendable {
    let groupID: String
    let groupName: String
    let confidence: AudioMatchConfidence
    let evidence: AudioMatchEvidence
}

/// Pure automatic-MIX resolver shared by SessionModel and the UI. It preserves
/// the historical assignment order while exposing the evidence behind it.
enum AudioTagMatcher {
    static let legacyGroupAliases: [String: String] = [
        "OH MIX": "OVERHEAD MIX",
        "A PIANO MIX": "ACOUSTIC PIANO MIX",
        "ROOM MIX": "DR ROOM MIX"
    ]

    private static let genericEffectTokens: Set<String> = ["fx", "fxs", "sfx", "effect", "effects"]

    static func resolveGroupID(_ id: String, in groups: [MixGroup]) -> String? {
        if groups.contains(where: { $0.id == id }) { return id }
        if let canonical = legacyGroupAliases[id], groups.contains(where: { $0.id == canonical }) {
            return canonical
        }
        return nil
    }

    static func resolve(filename: String,
                        rules: [AudioTagRule],
                        groups: [MixGroup],
                        detectedReaperMixNames: Set<String>) -> AudioMatchResult? {
        let folded = filename.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let matchingRule = rules.first(where: {
            $0.enabled && folded.localizedCaseInsensitiveContains($0.keyword)
        })
        if let rule = matchingRule,
           let id = resolveGroupID(rule.group, in: groups),
           let group = groups.first(where: { $0.id == id }) {
            let evidence = AudioMatchEvidence(ruleKeyword: rule.keyword)
            return AudioMatchResult(groupID: group.id, groupName: group.name, confidence: .rule, evidence: evidence)
        }

        guard let category = AudioAsset.tagCategory(for: filename) else { return nil }
        let candidates = groups.enumerated().filter {
            groupCategory($0.element) == category
        }
        guard !candidates.isEmpty else { return nil }
        let fileTokens = AudioAsset.matchTokens(filename)

        func score(_ group: MixGroup) -> Int {
            var value = 0
            if detectedReaperMixNames.contains(where: { MixGroupName.same($0, group.name) }) {
                value += 10
            }
            if group.id == category.canonicalGroupName {
                value += 3
            }
            for token in fileTokens.intersection(AudioAsset.matchTokens(group.name)) {
                value += genericEffectTokens.contains(token) ? 1 : 4
            }
            return value
        }

        var bestScore = Int.min
        var top: [(group: MixGroup, score: Int)] = []
        for candidate in candidates {
            let value = score(candidate.element)
            if top.isEmpty || value > bestScore {
                bestScore = value
                top = [(candidate.element, value)]
            } else if value == bestScore {
                top.append((candidate.element, value))
            }
        }
        guard let chosen = top.first else { return nil }

        let shared = fileTokens.intersection(AudioAsset.matchTokens(chosen.group.name))
        let specific = shared.filter { !genericEffectTokens.contains($0) }.sorted()
        let generic = shared.filter { genericEffectTokens.contains($0) }.sorted()
        let hasReaper = detectedReaperMixNames.contains {
            MixGroupName.same($0, chosen.group.name)
        }
        let hasCanonical = MixGroupName.same(chosen.group.name, category.canonicalGroupName)
        let tiedNames = top.count > 1 ? top.map(\.group.name) : []
        let evidence = AudioMatchEvidence(
            ruleKeyword: nil,
            hasReaperGroup: hasReaper,
            hasCanonicalName: hasCanonical,
            specificTokenMatches: specific,
            genericTokenMatches: generic,
            tiedGroupNames: tiedNames
        )

        let confidence: AudioMatchConfidence
        if !tiedNames.isEmpty {
            confidence = .low
        } else if evidence.strongEvidenceCount >= 2 {
            confidence = .high
        } else if evidence.strongEvidenceCount == 1 {
            confidence = .medium
        } else {
            confidence = .low
        }
        return AudioMatchResult(
            groupID: chosen.group.id,
            groupName: chosen.group.name,
            confidence: confidence,
            evidence: evidence
        )
    }

    private static func groupCategory(_ group: MixGroup) -> AudioTagCategory? {
        AudioAsset.groupCategory(group.name) ?? AudioAsset.groupCategory(group.id)
    }
}

enum TagAssignmentSource: String, Codable, CaseIterable, Sendable {
    case manual
    case batch
    case automatic

    var label: String {
        switch self {
        case .manual: return "手动"
        case .batch: return "批量"
        case .automatic: return "自动"
        }
    }
}

struct TagAssignmentRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let date: Date
    let assetID: UUID?
    let filename: String
    let fromTag: String
    let fromName: String
    let toTag: String
    let toName: String
    let source: TagAssignmentSource
    let note: String

    init(id: UUID = UUID(), date: Date = .now, assetID: UUID?, filename: String,
         fromTag: String, fromName: String, toTag: String, toName: String,
         source: TagAssignmentSource, note: String = "") {
        self.id = id
        self.date = date
        self.assetID = assetID
        self.filename = filename
        self.fromTag = fromTag
        self.fromName = fromName
        self.toTag = toTag
        self.toName = toName
        self.source = source
        self.note = note
    }
}

struct TrackOperationSnapshot: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var date = Date()
    var title: String
    var tracks: [String]
}

struct AppProjectAsset: Codable, Hashable, Sendable {
    var path: String
    var tag: String
    var isAutoTagged: Bool
    var pan: Double
    var pairID: UUID?
    var pairSide: PairSide?
}

struct AppProjectDocument: Codable, Sendable {
    static let currentVersion = 1

    var version: Int = Self.currentVersion
    var name: String
    var savedAt: Date
    var assets: [AppProjectAsset]
    var groups: [MixGroup]
    var tagRules: [AudioTagRule]
    var tagHistory: [TagAssignmentRecord]?
}

struct AppProjectTemplate: Codable, Sendable {
    static let currentVersion = 1

    var version: Int = Self.currentVersion
    var name: String
    var savedAt: Date
    var groups: [MixGroup]
    var tagRules: [AudioTagRule]
}

struct AppRecoveryDocument: Codable, Sendable {
    static let currentVersion = 1

    var version: Int = Self.currentVersion
    var savedAt: Date
    var projectURL: String?
    var document: AppProjectDocument
}

enum AudioAnalyzer {
    private static let spectralWindowSize = 1024
    private static let hannWindow: [Float] = {
        var window = Array(repeating: Float(0), count: spectralWindowSize)
        vDSP_hann_window(&window, vDSP_Length(spectralWindowSize), Int32(vDSP_HANN_NORM))
        return window
    }()

    static func read(_ url: URL, peakCount: Int = 1200) throws -> AudioAsset {
        if Task.isCancelled { throw CancellationError() }
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        let frameCount = Int64(file.length)
        let duration = format.sampleRate > 0 ? Double(frameCount) / format.sampleRate : 0
        let channelCount = Int(format.channelCount)
        let bucketCount = max(1, min(peakCount, Int(frameCount)))
        var peaks = Array(repeating: Array(repeating: Float(0), count: bucketCount), count: channelCount)
        var frequencyBands = Array(repeating: Array(repeating: Array(repeating: Float(0), count: bucketCount), count: 3), count: channelCount)
        var analyzedSpectrum = Array(repeating: Array(repeating: false, count: bucketCount), count: channelCount)
        let fftSize = spectralWindowSize
        let fftHalf = fftSize / 2
        let fftLog2 = 10
        guard let fftSetup = vDSP_create_fftsetup(vDSP_Length(fftLog2), FFTRadix(kFFTRadix2)) else {
            throw NSError(domain: "ReaperPrep.AudioAnalyzer", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "无法创建音频频谱分析器"])
        }
        defer { vDSP_destroy_fftsetup(fftSetup) }
        var fftReal = Array(repeating: Float(0), count: fftHalf)
        var fftImaginary = Array(repeating: Float(0), count: fftHalf)
        let framesPerBucket = max(1, Int(frameCount) / bucketCount)
        let chunkSize: AVAudioFrameCount = 16_384
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkSize) else {
            throw NSError(domain: "ReaperPrep.AudioAnalyzer", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "无法分配音频缓冲区"])
        }
        var frameOffset = 0
        while file.framePosition < frameCount {
            if Task.isCancelled { throw CancellationError() }
            let remaining = frameCount - file.framePosition
            let requested = AVAudioFrameCount(min(Int64(chunkSize), remaining))
            try file.read(into: buffer, frameCount: requested)
            let frames = Int(buffer.frameLength)
            guard frames > 0 else { break }
            guard let data = buffer.floatChannelData else {
                frameOffset += frames
                continue
            }
            var localOffset = 0
            while localOffset < frames {
                if Task.isCancelled { throw CancellationError() }
                let absoluteFrame = frameOffset + localOffset
                let bucket = min(bucketCount - 1, absoluteFrame / framesPerBucket)
                let bucketEnd = bucket == bucketCount - 1 ? Int(frameCount) : (bucket + 1) * framesPerBucket
                let segmentFrames = min(frames - localOffset, max(1, bucketEnd - absoluteFrame))
                for channel in 0..<channelCount {
                    var maximum: Float = 0
                    vDSP_maxmgv(data[channel].advanced(by: localOffset), 1, &maximum, vDSP_Length(segmentFrames))
                    peaks[channel][bucket] = max(peaks[channel][bucket], maximum)
                    // Analyze a 1024-frame window at every other bucket. The
                    // bucket itself can be shorter than the FFT (short loops,
                    // one-shots); the surrounding chunk still has enough data.
                    if bucket.isMultiple(of: 2), !analyzedSpectrum[channel][bucket], frames - localOffset >= fftSize {
                        let windowStart = segmentFrames >= fftSize
                            ? localOffset + (segmentFrames - fftSize) / 2
                            : localOffset
                        // vDSP's real FFT expects the real signal in split-complex
                        // form: even samples in realp, odd samples in imagp.
                        for index in 0..<fftHalf {
                            fftReal[index] = data[channel][windowStart + 2 * index] * hannWindow[2 * index]
                            fftImaginary[index] = data[channel][windowStart + 2 * index + 1] * hannWindow[2 * index + 1]
                        }
                        fftReal.withUnsafeMutableBufferPointer { realPointer in
                            fftImaginary.withUnsafeMutableBufferPointer { imaginaryPointer in
                                guard let realBase = realPointer.baseAddress,
                                      let imaginaryBase = imaginaryPointer.baseAddress else { return }
                                var split = DSPSplitComplex(realp: realBase, imagp: imaginaryBase)
                                vDSP_fft_zrip(fftSetup, &split, 1, vDSP_Length(fftLog2), FFTDirection(FFT_FORWARD))
                            }
                        }
                        let lastRegularBin = fftHalf - 1
                        let lowEnd = min(lastRegularBin, Int(250 * Double(fftSize) / format.sampleRate))
                        let midEnd = min(lastRegularBin, Int(4_000 * Double(fftSize) / format.sampleRate))
                        var energies = Array(repeating: Float(0), count: 3)
                        for bin in 1...lastRegularBin {
                            let band = bin <= lowEnd ? 0 : bin <= midEnd ? 1 : 2
                            let real = fftReal[bin]
                            let imaginary = fftImaginary[bin]
                            energies[band] += real * real + imaginary * imaginary
                        }
                        // The real FFT packs Nyquist into imagp[0].
                        energies[2] += fftImaginary[0] * fftImaginary[0]
                        let scale = Float(2) / Float(fftSize)
                        for band in 0..<3 {
                            frequencyBands[channel][band][bucket] = sqrt(energies[band]) * scale
                        }
                        analyzedSpectrum[channel][bucket] = true
                    }
                }
                localOffset += segmentFrames
            }
            frameOffset += frames
        }
        // Spectral analysis at every other display bucket keeps import responsive; fill the gaps smoothly.
        for channel in 0..<channelCount {
            for bucket in 0..<bucketCount where !analyzedSpectrum[channel][bucket] {
                let before = bucket > 0 ? stride(from: bucket - 1, through: 0, by: -1).first(where: { analyzedSpectrum[channel][$0] }) : nil
                let after = ((bucket + 1)..<bucketCount).first(where: { analyzedSpectrum[channel][$0] })
                for band in 0..<3 {
                    switch (before, after) {
                    case let (left?, right?):
                        let fraction = Float(bucket - left) / Float(right - left)
                        frequencyBands[channel][band][bucket] = frequencyBands[channel][band][left] * (1 - fraction) + frequencyBands[channel][band][right] * fraction
                    case let (left?, nil): frequencyBands[channel][band][bucket] = frequencyBands[channel][band][left]
                    case let (nil, right?): frequencyBands[channel][band][bucket] = frequencyBands[channel][band][right]
                    case (nil, nil): frequencyBands[channel][band][bucket] = peaks[channel][bucket]
                    }
                }
            }
        }
        let loudness = loudnessMetrics(for: url)
        return AudioAsset(
            url: url,
            duration: duration,
            sampleRate: format.sampleRate,
            channels: channelCount,
            peaks: peaks,
            frequencyBands: frequencyBands,
            integratedLUFS: loudness.integrated,
            truePeakDBTP: loudness.truePeak
        )
    }

    private struct Biquad {
        var b0: Double
        var b1: Double
        var b2: Double
        var a1: Double
        var a2: Double
        var x1 = 0.0
        var x2 = 0.0
        var y1 = 0.0
        var y2 = 0.0

        mutating func process(_ value: Double) -> Double {
            let output = b0 * value + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1
            x1 = value
            y2 = y1
            y1 = output
            return output
        }
    }

    private static func kWeightingFilters(sampleRate: Double) -> (Biquad, Biquad) {
        let pi = Double.pi
        // ITU-R BS.1770 pre-filter (high shelf) and RLB high-pass.
        let shelfFrequency = 1681.974450955533
        let shelfGain = 3.999843853973347
        let shelfQ = 0.7071752369554196
        let shelfK = tan(pi * shelfFrequency / sampleRate)
        let vh = pow(10.0, shelfGain / 20.0)
        let vb = pow(vh, 0.4996667741545416)
        let shelfA0 = 1.0 + shelfK / shelfQ + shelfK * shelfK
        let shelf = Biquad(
            b0: (vh + vb * shelfK / shelfQ + shelfK * shelfK) / shelfA0,
            b1: 2.0 * (shelfK * shelfK - vh) / shelfA0,
            b2: (vh - vb * shelfK / shelfQ + shelfK * shelfK) / shelfA0,
            a1: 2.0 * (shelfK * shelfK - 1.0) / shelfA0,
            a2: (1.0 - shelfK / shelfQ + shelfK * shelfK) / shelfA0
        )
        let highPassFrequency = 38.13547087602444
        let highPassQ = 0.5003270373238773
        let highPassK = tan(pi * highPassFrequency / sampleRate)
        let highPassA0 = 1.0 + highPassK / highPassQ + highPassK * highPassK
        let highPass = Biquad(
            b0: 1.0 / highPassA0,
            b1: -2.0 / highPassA0,
            b2: 1.0 / highPassA0,
            a1: 2.0 * (highPassK * highPassK - 1.0) / highPassA0,
            a2: (1.0 - highPassK / highPassQ + highPassK * highPassK) / highPassA0
        )
        return (shelf, highPass)
    }

    /// Computes BS.1770 integrated loudness and a 4x-oversampled true-peak
    /// estimate. The pass is separate from waveform analysis so a poor or
    /// unusual file can still be imported if loudness analysis fails.
    private static func loudnessMetrics(for url: URL) -> (integrated: Double?, truePeak: Double?) {
        guard let file = try? AVAudioFile(forReading: url) else { return (nil, nil) }
        let format = file.processingFormat
        let sampleRate = format.sampleRate
        let frameCount = Int64(file.length)
        let channelCount = Int(format.channelCount)
        guard sampleRate > 0, frameCount > 0, channelCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_384) else {
            return (nil, nil)
        }
        let hopSamples = max(1, Int((sampleRate * 0.1).rounded()))
        let blockSamples = hopSamples * 4
        var preFilters = Array(repeating: kWeightingFilters(sampleRate: sampleRate).0, count: channelCount)
        var rlbFilters = Array(repeating: kWeightingFilters(sampleRate: sampleRate).1, count: channelCount)
        var hopEnergy = 0.0
        var hopCount = 0
        var hopEnergies: [Double] = []
        var blockEnergies: [Double] = []
        var totalEnergy = 0.0
        var totalFrames = 0
        var truePeak: Double = 0

        while file.framePosition < frameCount {
            if Task.isCancelled { return (nil, nil) }
            let remaining = frameCount - file.framePosition
            let requested = AVAudioFrameCount(min(Int64(16_384), remaining))
            guard (try? file.read(into: buffer, frameCount: requested)) != nil else { break }
            let frames = Int(buffer.frameLength)
            guard frames > 0, let data = buffer.floatChannelData else { break }

            for channel in 0..<channelCount {
                let samples = data[channel]
                for index in 0..<frames {
                    truePeak = max(truePeak, abs(Double(samples[index])))
                }
                if frames >= 4 {
                    for index in 1..<(frames - 2) {
                        let y0 = Double(samples[index - 1])
                        let y1 = Double(samples[index])
                        let y2 = Double(samples[index + 1])
                        let y3 = Double(samples[index + 2])
                        let a = -0.5 * y0 + 1.5 * y1 - 1.5 * y2 + 0.5 * y3
                        let b = y0 - 2.5 * y1 + 2.0 * y2 - 0.5 * y3
                        let c = -0.5 * y0 + 0.5 * y2
                        let d = y1
                        for phase in 1...3 {
                            let t = Double(phase) / 4.0
                            let value = ((a * t + b) * t + c) * t + d
                            truePeak = max(truePeak, abs(value))
                        }
                    }
                }
            }

            for frame in 0..<frames {
                for channel in 0..<channelCount {
                    let sample = Double(data[channel][frame])
                    let shelf = preFilters[channel].process(sample)
                    let filtered = rlbFilters[channel].process(shelf)
                    let energy = filtered * filtered
                    hopEnergy += energy
                    totalEnergy += energy
                }
                totalFrames += 1
                hopCount += 1
                if hopCount == hopSamples {
                    hopEnergies.append(hopEnergy)
                    hopEnergy = 0
                    hopCount = 0
                    if hopEnergies.count >= 4 {
                        let sum = hopEnergies.suffix(4).reduce(0, +)
                        blockEnergies.append(sum / Double(blockSamples))
                    }
                    if hopEnergies.count > 4 {
                        hopEnergies.removeFirst(hopEnergies.count - 4)
                    }
                }
            }
        }

        if blockEnergies.isEmpty, totalFrames > 0 {
            blockEnergies = [totalEnergy / Double(totalFrames)]
        }
        let absoluteGated = blockEnergies.filter { energy in
            energy > 0 && -0.691 + 10.0 * log10(energy) > -70.0
        }
        var integrated: Double?
        if !absoluteGated.isEmpty {
            let absoluteMean = absoluteGated.reduce(0, +) / Double(absoluteGated.count)
            let relativeThreshold = -0.691 + 10.0 * log10(max(absoluteMean, 1e-30)) - 10.0
            let relativeGated = absoluteGated.filter { -0.691 + 10.0 * log10($0) > relativeThreshold }
            if !relativeGated.isEmpty {
                let mean = relativeGated.reduce(0, +) / Double(relativeGated.count)
                integrated = -0.691 + 10.0 * log10(max(mean, 1e-30))
            }
        }
        let truePeakDBTP = truePeak > 0 ? 20.0 * log10(truePeak) : nil
        return (integrated, truePeakDBTP)
    }
}

enum RPPTemplateReader {
    static func mixGroups(at url: URL) throws -> [MixGroup] {
        let text = try String(contentsOf: url, encoding: .utf8)
        let regex = try NSRegularExpression(pattern: #"(?m)^\s*NAME\s+"([^"]*)"\s*$"#)
        var stack: [String] = []
        var names: [String] = []
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("<") {
                let block = trimmed.dropFirst()
                    .split(whereSeparator: { $0 == " " || $0 == "\t" })
                    .first
                    .map(String.init) ?? ""
                stack.append(block)
                continue
            }
            if trimmed.hasPrefix(">") {
                if !stack.isEmpty { stack.removeLast() }
                continue
            }
            // Track names are direct children of a TRACK block. Item, take,
            // envelope, and source NAME lines must not create Mix groups.
            guard stack.last == "TRACK" else { continue }
            let range = NSRange(line.startIndex..., in: line)
            guard let match = regex.firstMatch(in: line, range: range),
                  let nameRange = Range(match.range(at: 1), in: line) else { continue }
            names.append(String(line[nameRange]))
        }
        var seen: Set<String> = []
        let groups = names.filter {
            let upper = $0.uppercased()
            guard (upper.hasSuffix(" MIX") && upper != "ROUGH MIX") || upper == "DRUM FX" else { return false }
            return seen.insert(MixGroupName.folded($0)).inserted
        }
        return groups.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }.map { MixGroup(name: $0) }
    }
}

enum LRAutoPairer {
    private static let pattern = try! NSRegularExpression(pattern: #"(?i)(?:^|[._\-\s]+)(LEFT|RIGHT|L|R|CH1|CH2|CHANNEL1|CHANNEL2)(?:$|[._\-\s]+)"#)

    static func pair(_ assets: inout [AudioAsset]) {
        var candidates: [String: [PairSide: Int]] = [:]
        for index in assets.indices where assets[index].isMono && assets[index].pairID == nil {
            let base = assets[index].url.deletingPathExtension().lastPathComponent
            let range = NSRange(base.startIndex..., in: base)
            guard let match = pattern.matches(in: base, range: range).last,
                  let sideRange = Range(match.range(at: 1), in: base),
                  let fullRange = Range(match.range, in: base),
                  let side = sideForToken(String(base[sideRange])) else { continue }
            let withoutSide = String(base[..<fullRange.lowerBound]) + " " + String(base[fullRange.upperBound...])
            guard let key = pairingKey(withoutSide) else { continue }
            // Two stem files from different folders can share a name. Keep the
            // first candidate rather than silently replacing it.
            if candidates[key]?[side] == nil { candidates[key, default: [:]][side] = index }
        }
        for pair in candidates.values {
            guard let left = pair[.left], let right = pair[.right], left != right else { continue }
            let pairID = UUID()
            assets[left].pairID = pairID; assets[left].pairSide = .left; assets[left].pan = -1
            assets[right].pairID = pairID; assets[right].pairSide = .right; assets[right].pan = 1
            if assets[right].tag == AudioAsset.unassignedTag {
                assets[right].tag = assets[left].tag
                assets[right].isAutoTagged = assets[left].isAutoTagged
            }
        }
    }

    static func sideForToken(_ token: String) -> PairSide? {
        switch token.uppercased() {
        case "L", "LEFT", "CH1", "CHANNEL1": return .left
        case "R", "RIGHT", "CH2", "CHANNEL2": return .right
        default: return nil
        }
    }

    /// Normalized key for a candidate pair. Leading track numbers are dropped
    /// because stem exports commonly name a pair `12 OH_L` / `13 OH_R` or
    /// `01OH L-glued` / `02OH R-glued`.
    private static func pairingKey(_ text: String) -> String? {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let separated = folded
            .replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?<=\p{L})(?=\d)|(?<=\d)(?=\p{L})"#, with: " ", options: .regularExpression)
        var tokens = separated.split(whereSeparator: \.isWhitespace).map(String.init)
        // Drop track-number prefixes, but keep a name that is entirely numeric
        // (e.g. an "808 L" / "808 R" bass pair).
        let numericPrefix = tokens.prefix { $0.allSatisfy(\.isNumber) }.count
        if numericPrefix < tokens.count { tokens.removeFirst(numericPrefix) }
        guard !tokens.isEmpty else { return nil }
        return tokens.joined(separator: " ")
    }

    static func unpairedSideFiles(_ assets: [AudioAsset]) -> [String] {
        unpairedSideAssets(assets).map(\.baseName).sorted()
    }

    /// Same detection as `unpairedSideFiles`, but returns the source assets
    /// so checks can navigate back to the material list by stable ID.
    static func unpairedSideAssets(_ assets: [AudioAsset]) -> [AudioAsset] {
        var candidates: [String: [PairSide: AudioAsset]] = [:]
        for asset in assets where asset.isMono && asset.pairID == nil {
            let base = asset.url.deletingPathExtension().lastPathComponent
            let range = NSRange(base.startIndex..., in: base)
            guard let match = pattern.matches(in: base, range: range).last,
                  let sideRange = Range(match.range(at: 1), in: base),
                  let fullRange = Range(match.range, in: base),
                  let side = sideForToken(String(base[sideRange])) else { continue }
            let remainder = String(base[..<fullRange.lowerBound]) + " " + String(base[fullRange.upperBound...])
            guard let key = pairingKey(remainder) else { continue }
            if candidates[key]?[side] == nil { candidates[key, default: [:]][side] = asset }
        }
        return candidates.values.compactMap { sides in
            sides.count == 1 ? sides.values.first : nil
        }.sorted {
            $0.filename.localizedCaseInsensitiveCompare($1.filename) == .orderedAscending
        }
    }
}

enum MaterialCheckBuilder {
    static func findings(for assets: [AudioAsset]) -> [MaterialCheckFinding] {
        guard !assets.isEmpty else { return [] }
        var findings: [MaterialCheckFinding] = []

        let rates = Set(assets.map { Int($0.sampleRate.rounded()) })
        if rates.count > 1 {
            let labels = rates.sorted().map { "\($0) Hz" }.joined(separator: " / ")
            findings.append(
                MaterialCheckFinding(
                    kind: .sampleRate,
                    severity: .warning,
                    title: "采样率不统一",
                    detail: "发现 \(rates.count) 种采样率：\(labels)。",
                    assetIDs: assets.map(\.id)
                )
            )
        }

        let shortest = assets.min { $0.duration < $1.duration }
        let longest = assets.max { $0.duration < $1.duration }
        if let shortest, let longest, longest.duration - shortest.duration > 0.5 {
            let extremeIDs = Set(
                assets.filter {
                    abs($0.duration - shortest.duration) < 0.0001
                        || abs($0.duration - longest.duration) < 0.0001
                }.map(\.id)
            )
            findings.append(
                MaterialCheckFinding(
                    kind: .durationSpread,
                    severity: .info,
                    title: "音频时长差异较大",
                    detail: "最短 \(formattedTime(shortest.duration))，最长 \(formattedTime(longest.duration))；请确认分轨起点与尾音。",
                    assetIDs: assets.filter { extremeIDs.contains($0.id) }.map(\.id)
                )
            )
        }

        let silent = assets.filter { $0.peakAmplitude < 0.0005 }
        if !silent.isEmpty {
            findings.append(
                MaterialCheckFinding(
                    kind: .silence,
                    severity: .warning,
                    title: "疑似静音文件",
                    detail: "共 \(silent.count) 条，峰值低于 -66 dBFS。",
                    assetIDs: silent.map(\.id)
                )
            )
        }

        let clipped = assets.filter { $0.peakAmplitude >= 0.999 }
        if !clipped.isEmpty {
            findings.append(
                MaterialCheckFinding(
                    kind: .clipping,
                    severity: .warning,
                    title: "峰值接近数字满刻度",
                    detail: "共 \(clipped.count) 条，采样峰值不低于 0.999。",
                    assetIDs: clipped.map(\.id)
                )
            )
        }

        let truePeakClipped = assets.filter { ($0.truePeakDBTP ?? -120) > -0.1 }
        if !truePeakClipped.isEmpty {
            findings.append(
                MaterialCheckFinding(
                    kind: .truePeak,
                    severity: .warning,
                    title: "真峰值接近 0 dBTP",
                    detail: "共 \(truePeakClipped.count) 条，4x 过采样真峰值高于 -0.1 dBTP。",
                    assetIDs: truePeakClipped.map(\.id)
                )
            )
        }

        let unpaired = LRAutoPairer.unpairedSideAssets(assets)
        if !unpaired.isEmpty {
            findings.append(
                MaterialCheckFinding(
                    kind: .unpairedChannels,
                    severity: .warning,
                    title: "疑似未配对的 L/R 分轨",
                    detail: "共 \(unpaired.count) 条带 L/R 标记的单声道文件没有找到对应声道。",
                    assetIDs: unpaired.map(\.id)
                )
            )
        }

        let monoCount = assets.filter { $0.channels == 1 }.count
        if monoCount > 0 && monoCount < assets.count {
            findings.append(
                MaterialCheckFinding(
                    kind: .mixedChannels,
                    severity: .info,
                    title: "单声道与多声道素材混合",
                    detail: "共 \(monoCount) 条单声道、\(assets.count - monoCount) 条多声道文件；确认这是预期的分轨格式。",
                    assetIDs: assets.map(\.id)
                )
            )
        }
        return findings
    }

    private static func formattedTime(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        return String(format: "%02d:%02d:%02d", total / 3600, (total / 60) % 60, total % 60)
    }
}

enum AppVersion {
    static let current: String = {
        if let value = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
           !value.isEmpty {
            return value
        }
        return "开发版"
    }()
}

enum AppPaths {
    static var reaperResource: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/REAPER", isDirectory: true) }
    static var bridgeDirectory: URL { reaperResource.appendingPathComponent("ReaperPrep", isDirectory: true) }
    static var appSupportDirectory: URL {
        if let override = ProcessInfo.processInfo.environment["REAPERPREP_APP_SUPPORT_DIR"], !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/MixxTools", isDirectory: true)
    }
    static var recoveryDirectory: URL { appSupportDirectory.appendingPathComponent("Recovery", isDirectory: true) }
    static var recoveryFile: URL { recoveryDirectory.appendingPathComponent("recovery.mixxrecovery") }
    static var backupDirectory: URL { appSupportDirectory.appendingPathComponent("Backups", isDirectory: true) }
}

enum BridgeProtocol {
    static let current = 14

    static func isCompatible(_ version: Int) -> Bool {
        version == current
    }
}

/// Tracks the lifecycle of an app-initiated plugin-catalog refresh. The bridge
/// echoes the request identifier into the catalog header so completion can be
/// matched without assuming that any newly written catalog answers our click.
struct PluginCatalogRefreshState: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case idle
        case refreshing
        case succeeded
        case failed
    }

    var phase: Phase = .idle
    var requestID: String?
    var startedAt: Date?
    var lastSyncedAt: Date?
    var pluginCount = 0
    var errorMessage: String?

    var isRefreshing: Bool { phase == .refreshing }

    mutating func begin(requestID: String, at date: Date) {
        self.requestID = requestID
        startedAt = date
        phase = .refreshing
        errorMessage = nil
    }

    mutating func noteCatalog(count: Int, at date: Date) {
        pluginCount = count
        lastSyncedAt = date
        if phase == .failed {
            phase = .succeeded
            requestID = nil
            startedAt = nil
            errorMessage = nil
        }
    }

    /// Records the catalog's count/time for every valid catalog load and
    /// reports whether this load completes the pending request.
    @discardableResult
    mutating func complete(requestID: String?, count: Int, at date: Date) -> Bool {
        noteCatalog(count: count, at: date)
        guard phase == .refreshing,
              let pendingID = self.requestID,
              pendingID == requestID else { return false }
        phase = .succeeded
        self.requestID = nil
        startedAt = nil
        errorMessage = nil
        return true
    }

    mutating func fail(_ message: String) {
        guard phase == .refreshing else { return }
        phase = .failed
        requestID = nil
        startedAt = nil
        errorMessage = message
    }

    mutating func cancel() {
        guard phase == .refreshing else { return }
        phase = .idle
        requestID = nil
        startedAt = nil
        errorMessage = nil
    }

    func hasTimedOut(at date: Date, limit: TimeInterval) -> Bool {
        guard phase == .refreshing, let startedAt else { return false }
        return date.timeIntervalSince(startedAt) >= limit
    }
}

enum RoutingGraph {
    /// Explicit sends plus the folder-parent relationship. A child with
    /// B_MAINSEND enabled feeds its parent even when no explicit send exists,
    /// so cycle checks must include that implicit edge.
    static func effective(explicit: [String: Set<String>],
                          parentByChild: [String: String],
                          sendsToMaster: Set<String>) -> [String: Set<String>] {
        var graph = explicit
        for (child, parent) in parentByChild
        where sendsToMaster.contains(child) && parent != child {
            graph[child, default: []].insert(parent)
        }
        return graph
    }

    static func hasCycle(_ graph: [String: Set<String>]) -> Bool {
        var visited: Set<String> = []
        var active: Set<String> = []
        func visit(_ guid: String) -> Bool {
            if active.contains(guid) { return true }
            if visited.contains(guid) { return false }
            active.insert(guid)
            for destination in graph[guid] ?? [] {
                if visit(destination) { return true }
            }
            active.remove(guid)
            visited.insert(guid)
            return false
        }
        return graph.keys.contains { visit($0) }
    }

    static func firstCycleTrack(in graph: [String: Set<String>], order: [String]) -> String? {
        for track in order {
            for destination in graph[track] ?? [] {
                if RouteBatchPlanner.reaches(from: destination, to: track, in: graph) {
                    return track
                }
            }
        }
        return nil
    }
}

/// Pure planning for the routing map's batch operations. It keeps the
/// one-to-many / many-to-one / many-to-many logic testable without SwiftUI or
/// a running REAPER session.
enum RouteBatchPlanner {
    static func reaches(from start: String, to target: String, in graph: [String: Set<String>]) -> Bool {
        guard start != target else { return true }
        var stack = [start]
        var visited: Set<String> = []
        while let current = stack.popLast() {
            if current == target { return true }
            guard visited.insert(current).inserted else { continue }
            stack.append(contentsOf: graph[current] ?? [])
        }
        return false
    }

    /// Pairwise additions, skipping self-routes, existing links and edges that
    /// would close a cycle in the tentative graph. Sources and destinations can
    /// each have any size, so one-to-many, many-to-one and many-to-many all use
    /// the same path.
    static func additions(sourceGUIDs: [String], destinationGUIDs: [String],
                          existing: [String: Set<String>],
                          cycleGraph: [String: Set<String>]? = nil) -> (edges: [(String, String)], skipped: Int) {
        var graph = existing
        var cycles = cycleGraph ?? existing
        var edges: [(String, String)] = []
        var skipped = 0
        for source in sourceGUIDs {
            for destination in destinationGUIDs {
                if source == destination {
                    skipped += 1
                    continue
                }
                if graph[source]?.contains(destination) == true {
                    skipped += 1
                    continue
                }
                if reaches(from: destination, to: source, in: cycles) {
                    skipped += 1
                    continue
                }
                graph[source, default: []].insert(destination)
                cycles[source, default: []].insert(destination)
                edges.append((source, destination))
            }
        }
        return (edges, skipped)
    }


}
