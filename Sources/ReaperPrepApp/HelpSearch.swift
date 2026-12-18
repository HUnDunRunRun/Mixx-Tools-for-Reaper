import Foundation

struct HelpSearchDocument: Equatable {
    let id: String
    let order: Int
    let title: String
    let subtitle: String
    let keywords: String
    let body: String
}

struct HelpSearchHit: Equatable {
    let id: String
    let order: Int
    let score: Int
    let hitCount: Int
    let snippet: String
}

struct HelpSearchOutcome: Equatable {
    let query: String
    let hits: [HelpSearchHit]
    let relatedTerms: [String]
    let suggestions: [String]
    let highlightTerms: [String]
    let matchCount: Int

    var isSearching: Bool { !query.isEmpty }

    static let empty = HelpSearchOutcome(
        query: "",
        hits: [],
        relatedTerms: [],
        suggestions: [],
        highlightTerms: [],
        matchCount: 0
    )
}

enum HelpSearchEngine {
    private struct SearchConcept {
        let terms: [String]
        let originalTerms: Set<String>
        let groupIndex: Int?
    }

    private struct SearchField {
        let text: String
        let weight: Int
    }

    private static let termGroups: [[String]] = [
        ["撤销", "撤回", "回退", "undo"],
        ["重做", "redo"],
        ["外观", "主题", "深浅", "浅色", "深色", "暗色", "明色", "亮色", "暗黑", "颜色模式", "配色模式", "theme", "appearance"],
        ["连接", "桥接", "脚本", "重连", "未连接", "连接不上", "连不上", "连接失败", "打不开", "action list", "reascript", "心跳", "协议", "connect", "connection", "bridge"],
        ["路由", "发送", "接收", "连线", "跳线", "route", "routing", "send", "receive"],
        ["导入", "导入音频", "载入", "import"],
        ["素材", "音频", "声音", "文件", "媒体", "分轨", "波形", "waveform", "audio", "file", "media"],
        ["分组", "mix", "总线", "分类", "group", "bus"],
        ["插件", "效果器", "fx", "vst", "vst3", "au", "clap", "js", "乐器", "plugin", "plugins"],
        ["快捷键", "键盘", "热键", "shortcut", "shortcuts"],
        ["窗口", "放大", "缩放", "还原窗口", "最大化", "zoom", "全屏"],
        ["删除", "移除", "去掉", "清除", "remove", "delete"],
        ["颜色", "色彩", "色号", "调色", "色块", "轨道颜色", "color"],
        ["电平", "音量", "增益", "volume", "gain", "db"],
        ["声像", "pan", "居中"],
        ["静音", "mute"],
        ["发送模式", "推子后", "推子前", "pre-fader", "pre-receive", "声像后", "效果后", "预接收"],
        ["帮助", "指南", "手册", "说明", "文档", "help", "guide"],
        ["搜索", "查找", "筛选", "检索", "search", "filter", "find"],
        ["保存", "存储", "备份", "save", "backup"],
        ["导出", "导出清单", "清单", "csv", "export"],
        ["文件夹", "父级", "子轨道", "父子", "folder"],
        ["改名", "重命名", "批量命名", "命名", "前缀", "后缀", "rename"],
        ["检查", "素材检查", "检查中心", "重复", "重复文件", "重复内容", "去重", "定位", "locate", "duplicate"],
        ["预设", "fx 预设", "fx预设", "preset"],
        ["操作记录", "历史记录", "历史", "撤销栈", "history"],
        ["a-b", "循环", "循环播放", "loop", "试听循环"],
        ["l/r", "lr", "配对", "单声道", "立体声"],
        ["试听", "播放", "暂停", "停止", "输出设备", "声卡", "系统输出", "扬声器", "音量", "playback", "play", "pause"],
        ["工程", "项目", "project", "模板", "template"],
        ["安全", "恢复", "恢复快照", "数据", "丢失", "崩溃", "recovery"],
        ["版本", "更新", "版本说明", "version", "about"],
        ["免费", "授权", "许可", "隐私", "license"],
        ["安装", "安装桥接", "重装"]
    ]

    private static let stopwords: Set<String> = [
        "如何", "怎么", "怎样", "为什么", "为何", "什么", "哪里", "在哪", "哪个",
        "能否", "能不能", "可以", "可不可以", "请问", "请", "我想", "想要",
        "需要", "一下", "关于", "的", "了", "吗", "呢", "啊", "呀", "吧",
        "是", "有", "和", "与", "及", "在", "中", "里", "用", "我", "你",
        "他", "它", "我们", "你们", "求助", "怎么用", "如何使用"
    ]

    private static let suggestionTerms = [
        "撤销", "连接 REAPER", "导入音频", "素材检查", "批量改名",
        "发送模式", "路由", "分组", "快捷键", "导出清单"
    ]

    private static let asciiTokenRegex = try? NSRegularExpression(pattern: "[a-z0-9]+")

    private static let snippetContext: Int = 46

    static func search(query: String, documents: [HelpSearchDocument]) -> HelpSearchOutcome {
        let rawQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawQuery.isEmpty else { return .empty }

        let concepts = concepts(for: rawQuery)
        guard !concepts.isEmpty else {
            return HelpSearchOutcome(
                query: rawQuery,
                hits: [],
                relatedTerms: [],
                suggestions: suggestionTerms,
                highlightTerms: [],
                matchCount: 0
            )
        }

        let highlightTerms = uniqueTerms(concepts.flatMap(\.terms))
        let relatedTerms = relatedTerms(for: concepts)

        var hits: [HelpSearchHit] = []
        var totalMatches = 0
        for document in documents {
            let fields = [
                SearchField(text: document.title, weight: 120),
                SearchField(text: document.subtitle, weight: 68),
                SearchField(text: document.keywords, weight: 45),
                SearchField(text: document.body, weight: 18)
            ]

            var score = 0
            var documentMatches = 0
            var conceptsMatched = true
            for concept in concepts {
                var bestContribution = 0
                var conceptMatches = 0
                for field in fields {
                    for term in concept.terms {
                        let count = occurrences(of: term, in: field.text).count
                        guard count > 0 else { continue }
                        let isOriginal = concept.originalTerms.contains(normalize(term))
                        let multiplier = isOriginal ? 1.0 : 0.68
                        let contribution = Int(Double(field.weight) * multiplier)
                            + min(count, 5) * 2
                        bestContribution = max(bestContribution, contribution)
                        conceptMatches += count
                    }
                }
                guard bestContribution > 0 else {
                    conceptsMatched = false
                    break
                }
                score += bestContribution
                documentMatches += conceptMatches
            }
            guard conceptsMatched else { continue }

            hits.append(HelpSearchHit(
                id: document.id,
                order: document.order,
                score: score,
                hitCount: documentMatches,
                snippet: snippet(for: document, concepts: concepts)
            ))
            totalMatches += documentMatches
        }

        hits.sort {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.order < $1.order
        }

        let suggestions: [String]
        if hits.isEmpty {
            suggestions = uniqueTerms(
                relatedTerms + suggestionTerms.filter { $0 != rawQuery }
            ).prefix(8).map { $0 }
        } else {
            suggestions = []
        }

        return HelpSearchOutcome(
            query: rawQuery,
            hits: hits,
            relatedTerms: relatedTerms,
            suggestions: suggestions,
            highlightTerms: highlightTerms,
            matchCount: totalMatches
        )
    }

    static func normalize(_ value: String) -> String {
        value
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "zh_CN")
            )
            .lowercased()
    }

    static func occurrences(of term: String, in text: String) -> [NSRange] {
        let normalizedTerm = normalize(term)
        guard !normalizedTerm.isEmpty, !text.isEmpty else { return [] }

        let source = text as NSString
        let options: NSString.CompareOptions = [
            .caseInsensitive, .diacriticInsensitive, .widthInsensitive
        ]
        let termIsASCII = normalizedTerm.unicodeScalars.allSatisfy { $0.value < 128 }
        let termIsAlphanumeric = normalizedTerm.unicodeScalars.allSatisfy {
            CharacterSet.alphanumerics.contains($0)
        }
        let allowPrefix = termIsASCII && termIsAlphanumeric && normalizedTerm.count >= 3

        var ranges: [NSRange] = []
        var searchRange = NSRange(location: 0, length: source.length)
        while searchRange.length > 0 {
            let found = source.range(of: normalizedTerm, options: options, range: searchRange)
            guard found.location != NSNotFound, found.length > 0 else { break }

            var valid = true
            if termIsASCII {
                if found.location > 0, isASCIIAlphanumeric(source.character(at: found.location - 1)) {
                    valid = false
                }
                if !allowPrefix {
                    let end = found.location + found.length
                    if end < source.length, isASCIIAlphanumeric(source.character(at: end)) {
                        valid = false
                    }
                }
            }
            if valid { ranges.append(found) }

            let nextLocation = found.location + max(found.length, 1)
            if nextLocation >= source.length { break }
            searchRange = NSRange(location: nextLocation, length: source.length - nextLocation)
        }
        return ranges
    }

    private static func concepts(for query: String) -> [SearchConcept] {
        let separated = normalizedSegments(of: query)
        var concepts: [SearchConcept] = []
        var usedGroups = Set<Int>()
        var usedLiterals = Set<String>()

        for segment in separated {
            guard !segment.isEmpty else { continue }
            var matchedAnyGroup = false

            for (index, group) in termGroups.enumerated() {
                let matched = group.filter { occurrences(of: $0, in: segment).isEmpty == false }
                guard !matched.isEmpty else { continue }
                matchedAnyGroup = true
                guard !usedGroups.contains(index) else { continue }
                let normalizedMatched = Set(matched.map(normalize))
                let remaining = group.filter { !normalizedMatched.contains(normalize($0)) }
                usedGroups.insert(index)
                concepts.append(SearchConcept(
                    terms: matched + remaining,
                    originalTerms: normalizedMatched,
                    groupIndex: index
                ))
            }

            guard !matchedAnyGroup else {
                // A mixed query such as “reaper连接” should still preserve
                // the non-lexicon English part instead of widening to all
                // connection-related chapters.
                for token in asciiTokens(in: segment) {
                    guard token.count >= 2, !stopwords.contains(token) else { continue }
                    let alreadyPartOfGroup = concepts.contains { concept in
                        concept.terms.contains { occurrences(of: token, in: $0).isEmpty == false }
                    }
                    guard !alreadyPartOfGroup, usedLiterals.insert(token).inserted else { continue }
                    concepts.append(SearchConcept(
                        terms: [token],
                        originalTerms: [token],
                        groupIndex: nil
                    ))
                }
                continue
            }

            guard !stopwords.contains(segment) else { continue }
            guard usedLiterals.insert(segment).inserted else { continue }
            concepts.append(SearchConcept(
                terms: [segment],
                originalTerms: [segment],
                groupIndex: nil
            ))
        }
        return concepts
    }

    private static func normalizedSegments(of query: String) -> [String] {
        let separators = CharacterSet.whitespacesAndNewlines.union(
            CharacterSet(charactersIn: ",，.。;；:：!！?？、()（）[]【】「」『』<>《》\"“”'‘’·|")
        )
        return normalize(query)
            .split(whereSeparator: { character in
                character.unicodeScalars.allSatisfy { separators.contains($0) }
            })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    private static func asciiTokens(in segment: String) -> [String] {
        guard let regex = asciiTokenRegex else { return [] }
        let normalized = normalize(segment)
        let nsRange = NSRange(location: 0, length: (normalized as NSString).length)
        return regex.matches(in: normalized, options: [], range: nsRange).map {
            (normalized as NSString).substring(with: $0.range)
        }
    }

    private static func relatedTerms(for concepts: [SearchConcept]) -> [String] {
        var result: [String] = []
        for concept in concepts {
            guard let groupIndex = concept.groupIndex else { continue }
            var groupTermsAdded = 0
            for term in termGroups[groupIndex] {
                guard !concept.originalTerms.contains(normalize(term)) else { continue }
                guard !result.contains(where: { normalize($0) == normalize(term) }) else { continue }
                result.append(term)
                groupTermsAdded += 1
                if groupTermsAdded >= 3 || result.count >= 8 { break }
            }
            if result.count >= 8 { return result }
        }
        return result
    }

    private static func uniqueTerms(_ terms: [String]) -> [String] {
        var seen = Set<String>()
        return terms.filter { seen.insert(normalize($0)).inserted }
    }

    private static func isASCIIAlphanumeric(_ unit: unichar) -> Bool {
        (unit >= 48 && unit <= 57)
            || (unit >= 65 && unit <= 90)
            || (unit >= 97 && unit <= 122)
    }

    private static func snippet(for document: HelpSearchDocument, concepts: [SearchConcept]) -> String {
        let body = document.body as NSString
        guard body.length > 0 else { return "" }

        var chosen: NSRange?
        for concept in concepts {
            for term in concept.terms {
                if let first = occurrences(of: term, in: document.body).first {
                    chosen = first
                    break
                }
            }
            if chosen != nil { break }
        }
        guard let match = chosen else { return "" }

        let start = max(0, match.location - snippetContext)
        let end = min(body.length, match.location + match.length + snippetContext)
        var snippet = body.substring(with: NSRange(location: start, length: end - start))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if start > 0 { snippet = "…" + snippet }
        if end < body.length { snippet += "…" }
        return snippet
    }
}

enum HelpSearchHighlighter {
    static func ranges(in text: String, terms: [String]) -> [NSRange] {
        guard !text.isEmpty, !terms.isEmpty else { return [] }
        let all = terms.flatMap { HelpSearchEngine.occurrences(of: $0, in: text) }
        return merged(all)
    }

    private static func merged(_ ranges: [NSRange]) -> [NSRange] {
        guard !ranges.isEmpty else { return [] }
        let sorted = ranges.sorted {
            if $0.location != $1.location { return $0.location < $1.location }
            return $0.length > $1.length
        }
        var result: [NSRange] = []
        for range in sorted {
            if let last = result.last,
               range.location <= last.location + last.length {
                let end = max(last.location + last.length, range.location + range.length)
                result[result.count - 1] = NSRange(location: last.location, length: end - last.location)
            } else {
                result.append(range)
            }
        }
        return result
    }
}
