import Foundation
import CoreGraphics

extension String {
    var wordKey:String { lowercased().replacingOccurrences(of:"’",with:"'") }
}

struct History: Codable {
    private(set) var learningLimits:[String:Int]?
    var wordLimit:Int { LearningLimit.words.value(in:learningLimits) }
    var pairLimit:Int { LearningLimit.pairs.value(in:learningLimits) }
    var counts = [String:Int]()
    var pairs = [String:Int]()
    // Optional so older learning files open with no inferred source history.
    struct Picks:Codable,Equatable {
        var local = 0
        var ai = 0
        var total:Int { local + ai }
        var sourceSummary:String { "\(local) local, \(ai) AI" }
        var aiPercent:Int { total == 0 ? 0 : Int((100 * Double(ai) / Double(total)).rounded()) }
    }
    private(set) var picks:[String:Picks]?
    var pickTotals:Picks {
        (picks ?? [:]).values.reduce(into:Picks()) {
            $0.local += $1.local
            $0.ai += $1.ai
        }
    }
    mutating func recordPick(_ word:String,ai:Bool) {
        guard !paused, !isHidden(word), counts[word] != nil else { return }
        if picks == nil { picks = [:] }
        if ai { picks?[word,default:Picks()].ai += 1 }
        else { picks?[word,default:Picks()].local += 1 }
    }

    // Optional for learning files written before hiding was introduced.
    var hidden:Set<String>?
    func isHidden(_ key:String) -> Bool { hidden?.contains(key) == true }
    mutating func setHidden(_ key:String,_ hide:Bool) {
        if hide {
            if hidden == nil { hidden = [] }
            hidden?.insert(key)
        } else {
            hidden?.remove(key)
        }
    }
    var names = [String:String]()
    var shapes = [String:[CGPoint]]()
    var rejections = [String:[CGPoint]]()
    var recent = [String]()
    // The older "recent" array is swipe-template usage order, not addition order.
    private(set) var recentAdditions:[String]?
    private mutating func noteAddition(_ key:String) {
        guard counts[key] == nil, names[key] == nil else { return }
        recentAdditions = [key] + (recentAdditions ?? []).filter { $0 != key }.prefix(9)
    }
    var offset = CGPoint.zero
    var emojiKey:Bool?
    var opensEmoji:Bool { emojiKey ?? (shortcutLabel == ",") }
    var shortcut:String?
    var shortcutLabel:String { KeyboardPreferences.keyLabel(shortcut) }
    var punctuation:String?
    var themeID:Int?
    var strategy:SwipeStrategy?
    var swipeStrategy:SwipeStrategy { strategy ?? .path }
    var tuning:[String:Int]?
    var cycleEnabled:Bool?
    var swipeDelete:Bool?
    var swipeDeleteEnabled:Bool { swipeDelete != false }
    var useModel:Bool?
    var paused = false
    var steadier = false

    static func valid(_ word:String) -> Bool {
        (2...24).contains(word.count) &&
        word.range(of:"^[A-Za-z]+(['’][A-Za-z]+)?$",options:.regularExpression) != nil
    }
    // Only explicitly saved spellings can contain general punctuation.
    static func validCustom(_ spelling:String) -> Bool {
        guard (2...24).contains(spelling.count) else { return false }
        let chars = Array(spelling)
        func letter(_ c:Character) -> Bool { c.isASCII && c.isLetter }
        guard chars.contains(where:letter) else { return false }
        for (i,c) in chars.enumerated() where !letter(c) {
            guard PunctuationPicker.palette.contains(String(c)) else { return false }
            if c == "'" || c == "’" {
                guard i > 0, i+1 < chars.count, letter(chars[i-1]), letter(chars[i+1]) else { return false }
            }
        }
        return true
    }
    mutating func add(_ spelling:String) -> Bool {
        let key = spelling.wordKey
        guard Self.validCustom(spelling), names.count < 500 || names[key] != nil else { return false }
        setHidden(key,false)
        noteAddition(key)
        names[key] = spelling
        return true
    }
    // Edit a copy so invalid spellings and a full manual list leave learning intact.
    mutating func editCustom(_ old:String, spelling:String) -> Bool {
        let key = spelling.wordKey
        guard names[old] != nil || counts[old] != nil else { return false }
        if key == old { return add(spelling) }
        var updated = self
        updated.names[old] = nil
        updated.recentAdditions?.removeAll { $0 == old }
        guard updated.add(spelling) else { return false }
        if let uses = updated.counts.removeValue(forKey:old) {
            updated.counts[key] = min(100,(updated.counts[key] ?? 0) + uses)
        }
        if let prior = updated.picks?.removeValue(forKey:old) {
            var merged = updated.picks?[key] ?? Picks()
            merged.local += prior.local
            merged.ai += prior.ai
            updated.picks?[key] = merged
        }
        for (pair,uses) in pairs where pair.hasPrefix(old+" ") || pair.hasSuffix(" "+old) {
            updated.pairs[pair] = nil
            let renamed = pair.split(separator:" ").map { $0 == old ? key : String($0) }.joined(separator:" ")
            updated.pairs[renamed] = min(100,(updated.pairs[renamed] ?? 0) + uses)
        }
        // The previous spelling’s geometry is no longer reliable.
        updated.shapes[old] = nil
        updated.rejections[old] = nil
        updated.recent.removeAll { $0 == old }
        self = updated
        return true
    }
    func penalty(_ word:String,_ input:[CGPoint]) -> Double {
        guard let rejected = rejections[word], rejected.count == input.count else { return 0 }
        var d = 0.0
        for i in input.indices { d += Recognizer.distance(input[i],rejected[i]) }
        return max(0,0.4-d/24)
    }
    mutating func accept(_ word:String, after previous:String, trace:[CGPoint], rejected:String? = nil, countUse:Bool = true) {
        guard !paused, !isHidden(word), !trace.isEmpty else { return }
        let points = Recognizer.sample(Recognizer.smooth(trace))
        let template = Recognizer.sample(Recognizer.path(word))
        guard points.count == 24, template.count == 24 else { return }
        if countUse { record(word,after:previous) }
        if let wrong = rejected, wrong != word, !isHidden(wrong) { rejections[wrong] = points }
        rejections.removeValue(forKey:word)
        // Store a rolling average, never a chronological trace log.
        var mean = shapes[word] ?? points
        if mean.count != points.count { mean = points }
        var dx = 0.0, dy = 0.0
        for i in points.indices {
            mean[i].x += (points[i].x-mean[i].x)*0.35
            mean[i].y += (points[i].y-mean[i].y)*0.35
            dx += points[i].x-template[i].x
            dy += points[i].y-template[i].y
        }
        shapes[word] = mean
        offset.x = 0.92*offset.x + 0.08*max(-0.5,min(0.5,dx/24))
        offset.y = 0.92*offset.y + 0.08*max(-0.5,min(0.5,dy/24))
        recent.removeAll { $0 == word }
        recent.append(word)
        if recent.count > 256 { shapes.removeValue(forKey:recent.removeFirst()) }
        if rejections.count > 96, let key = rejections.keys.first { rejections.removeValue(forKey:key) }
    }
    mutating func record(_ word:String,after previous:String) {
        guard !paused, !isHidden(word) else { return }
        // Always admit the newest entry, even when every stored count is higher.
        if counts[word] == nil, counts.count >= wordLimit,
           let victim = counts.lazy.filter({ $0.key != previous }).min(by:{$0.value<$1.value})?.key {
            counts.removeValue(forKey:victim)
            picks?[victim] = nil
            if names[victim] == nil { recentAdditions?.removeAll { $0 == victim } }
        }
        noteAddition(word)
        counts[word] = min(100,(counts[word] ?? 0)+1)
        if counts[previous] != nil {
            let key = previous+" "+word
            if pairs[key] == nil, pairs.count >= pairLimit,
               let victim = pairs.min(by:{$0.value<$1.value})?.key { pairs.removeValue(forKey:victim) }
            pairs[key] = min(100,(pairs[key] ?? 0)+1)
        }
    }
}

struct LocalStore {
    let file:URL
    var transient = false
    static var playground:Self {
        Self(file:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),transient:true)
    }
    // Serialize history operations across sessions. Reads, Forget and Erase must
    // see every earlier snapshot, including those still being written.
    private static let writes = DispatchQueue(label:"Flourish.learning",qos:.userInitiated)
    func load() throws -> History {
        if transient { return History() }
        return try Self.writes.sync {
            if !FileManager.default.fileExists(atPath:file.path) { return History() }
            return try PropertyListDecoder().decode(History.self,from:Data(contentsOf:file))
        }
    }
    func save(_ history:History) throws { try Self.writes.sync { try saveProtected(history) } }
    func saveLater(_ history:History, completion:@escaping @MainActor @Sendable (Bool)->Void) {
        Self.writes.async {
            let ok = (try? saveProtected(history)) != nil
            DispatchQueue.main.async { completion(ok) }
        }
    }
    func saveProtected<T:Encodable>(_ value:T) throws {
        guard !transient else { return }
        var dir = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        #if os(iOS)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try dir.setResourceValues(values)
        #endif
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(value)
        #if os(iOS)
        try data.write(to:file,options:[.atomic,.completeFileProtection])
        #else
        try data.write(to:file,options:.atomic)
        #endif
    }
    func erase() throws {
        guard !transient else { return }
        try Self.writes.sync {
            if FileManager.default.fileExists(atPath:file.path) { try FileManager.default.removeItem(at:file) }
        }
    }
}

extension History {
    func value(_ setting:SwipeSetting) -> Int {
        let spec = setting.spec
        let value = tuning?[setting.rawValue] ?? spec.initial
        return min(spec.range.upperBound,max(spec.range.lowerBound,value))
    }
    // Keep the focused one-word typo request. Normal rows draw from a larger pool.
    static func aiBudget(_ slots:Int) -> Int { slots == 1 ? 1 : 2 * slots }
    var slots:Int { value(.words) }
    var interval:Double { Double(value(.seconds))/2 }
}

extension History {
    // Sort only for a bulk reduction. Break ties consistently across reloads.
    private static func mostFrequent(_ entries:[String:Int],limit:Int) -> [String:Int] {
        let ranked = entries.sorted {
            $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value
        }
        return Dictionary(uniqueKeysWithValues:ranked.prefix(limit).map { ($0.key,$0.value) })
    }

    mutating func use(_ prefs:KeyboardPreferences) {
        if let emoji = prefs.emojiKey { emojiKey = emoji }
        if let shortcut = prefs.shortcut { self.shortcut = KeyboardPreferences.keyLabel(shortcut) }
        if let marks = prefs.punctuation { punctuation = PunctuationPicker(marks).text }
        if let value = prefs.strategy { strategy = value }
        guard prefs.punctuationOnly != true else { return }
        themeID = prefs.theme
        guard prefs.themeOnly != true else { return }
        learningLimits = prefs.learningLimits
        if counts.count > wordLimit {
            counts = Self.mostFrequent(counts,limit:wordLimit)
            picks = picks?.filter { counts[$0.key] != nil }
            recentAdditions = recentAdditions?.filter { counts[$0] != nil || names[$0] != nil }
        }
        if pairs.count > pairLimit {
            pairs = Self.mostFrequent(pairs,limit:pairLimit)
        }
        paused = prefs.paused
        useModel = prefs.live
        steadier = prefs.steady
        swipeDelete = prefs.delete
        cycleEnabled = prefs.cycle
        strategy = prefs.strategy
        tuning = prefs.numbers
    }
    // Undo one accepted occurrence without hiding the spelling or removing a manual entry.
    mutating func undoOccurrence(_ word:String, after previous:String) {
        guard !paused, let uses = counts[word], !isHidden(word) else { return }
        let pair = previous+" "+word
        if let n = pairs[pair] { pairs[pair] = n > 1 ? n-1 : nil }
        if uses > 1 { counts[word] = uses-1; return }
        counts[word] = nil
        picks?[word] = nil
        if names[word] == nil {
            recentAdditions?.removeAll { $0 == word }
            shapes[word] = nil
            recent.removeAll { $0 == word }
        }
    }
    mutating func forget(_ word:String) {
        recentAdditions?.removeAll { $0 == word }
        setHidden(word,true)
        counts[word] = nil
        picks?[word] = nil
        names[word] = nil
        shapes[word] = nil
        rejections[word] = nil
        recent.removeAll { $0 == word }
        pairs = pairs.filter { !$0.key.hasPrefix(word+" ") && !$0.key.hasSuffix(" "+word) }
    }
    mutating func eraseLearning() {
        counts.removeAll()
        picks = nil
        pairs.removeAll()
        names.removeAll()
        hidden = nil
        shapes.removeAll()
        rejections.removeAll()
        recentAdditions = nil
        recent.removeAll()
        offset = .zero
    }
}

extension History {
    struct Frequency:Identifiable {
        let id:String
        let label:String
        let count:Int
        var displayCount:String { count >= 100 ? "100+" : String(count) }
    }
    enum FrequencyGroup:String,CaseIterable {
        case words = "Words", picks = "Picks", pairs = "Pairs", custom = "Custom", recent = "Recent", hidden = "Hidden"
    }
    func customWords(dictionary:Set<String>) -> Set<String> {
        Set(names.keys).union(counts.keys.filter { !dictionary.contains($0) })
    }
    func frequencies(pairs showPairs:Bool,matching query:String) -> [Frequency] {
        frequencies(showPairs ? .pairs : .words,matching:query)
    }
    func frequencies(_ group:FrequencyGroup,matching query:String,custom:Set<String> = []) -> [Frequency] {
        let entries:[String:Int]
        switch group {
        case .recent:
            let needle = query.wordKey
            return (recentAdditions ?? []).compactMap { key in
                guard needle.isEmpty || key.contains(needle) else { return nil }
                return Frequency(id:key,label:names[key] ?? key,count:counts[key] ?? 0)
            }
        case .words: entries = counts
        case .picks: entries = (picks ?? [:]).mapValues(\.total)
        case .pairs: entries = pairs
        case .custom: entries = Dictionary(uniqueKeysWithValues:custom.map { ($0,counts[$0] ?? 0) })
        case .hidden: entries = Dictionary(uniqueKeysWithValues:(hidden ?? []).map { ($0,counts[$0] ?? 0) })
        }
        let needle = query.lowercased().replacingOccurrences(of:"’",with:"'")
        return entries.compactMap { key,value -> Frequency? in
            guard needle.isEmpty || key.contains(needle) else { return nil }
            let label = key.split(separator:" ").map { names[String($0)] ?? String($0) }.joined(separator:" ")
            return Frequency(id:key,label:label,count:value)
        }.sorted { a,b in a.count == b.count ? a.id < b.id : a.count > b.count }
    }
}
