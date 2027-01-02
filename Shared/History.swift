import Foundation
import CoreGraphics
import CryptoKit
import zlib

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

struct FlourishBackup: Codable {
    let settings: KeyboardPreferences
    let learning: History

    static let exportSteps = """
    1. In the Flourish app, tap Import / Export.
    2. Under Export, tap Open keyboard.
    3. On the Flourish keyboard, tap ••• → Import / Export.
    4. Tap Export, then Confirm export.
    5. In the app, check the counts and tap Export to Files.
    6. Choose a folder and tap Save.
    """

    static let importSteps = """
    1. In the Flourish app, tap Import / Export.
    2. Tap Import from Files and select the .json.gz file.
    3. Check the counts and tap Prepare import.
    4. To restore settings, tap Restore settings, then Replace settings.
    5. To restore learning, tap Open keyboard under Import.
    6. On the Flourish keyboard, tap ••• → Import / Export → Import.
    7. Check the backup ID and tap Replace word lists and swipe learning.
    8. Tap Done. In the app, tap Delete temporary copy. Your file stays in Files.
    """

    static let instructions = "Export\n" + exportSteps + "\n\nImport\n" + importSteps
    var summary: String {
        "\(learning.counts.count) words · \(learning.pairs.count) pairs · \(learning.names.count) saved spellings · \(learning.hidden?.count ?? 0) hidden · \(learning.picks?.count ?? 0) words with picks · \(learning.shapes.count) swipe patterns · \(learning.rejections.count) corrections\n\(Palette.lookup(settings.theme).name) · \(settings.showDigits ? "Numbers on" : "Numbers off") · \(settings.paused ? "Learning paused" : "Learning on")\nLimits of \(learning.wordLimit) words and \(learning.pairLimit) pairs"
    }
    static let limit = 8_000_000
    static func file() throws -> URL {
        try KeyboardPreferences.file().deletingLastPathComponent().appendingPathComponent("pending-import.json")
    }
    enum Problem: LocalizedError {
        case damaged, version, large, limits, stale, invalid, destination
        var errorDescription:String? {
            switch self {
            case .damaged: return "The backup is incomplete or changed. Try the original file."
            case .version: return "Unsupported backup format. Check for a Flourish update."
            case .large: return "This backup exceeds 8 MB."
            case .limits: return "Increase your learning limits in Keyboard settings or restore the backup’s settings first. Reopen the keyboard and try again."
            case .stale: return "The prepared backup changed. Preview it again."
            case .invalid: return "Invalid backup data. Nothing was imported."
            case .destination: return "Tap Open keyboard under Export in the Flourish app and try again."
            }
        }
    }
    // Hash the original JSON bytes. Re-encoding would reorder sets and could
    // change the representation of floating-point coordinates on another OS.
    private static let header = #"{"format":"Flourish","version":1,"sha256":""#
    private static let separator = #"","payload":"#
    private static func digest(_ data:Data) -> String {
        SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined()
    }
    func encoded() throws -> String {
        try validate()
        let encoder = JSONEncoder()
        // Give Notes short paragraphs instead of one very long line.
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        let body = try encoder.encode(self)
        let text = Self.header + Self.digest(body) + Self.separator + String(decoding:body,as:UTF8.self) + "}"
        guard text.utf8.count <= Self.limit else { throw Problem.large }
        return text
    }
    struct Preview {
        let backup:FlourishBackup
        let hash:String
        var label:String { "Backup \(hash.prefix(10))\n" + backup.summary }
    }
    static func preview(_ text:String) throws -> Preview {
        guard text.utf8.count <= limit + 1024 else { throw Problem.large }
        // A paste may change LF to CRLF. JSON string contents use escaped newlines.
        let bytes = text.trimmingCharacters(in:.whitespacesAndNewlines)
            .replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n").utf8
        guard bytes.starts(with:header.utf8) else { throw Problem.version }
        let rest = bytes.dropFirst(header.utf8.count)
        let content = rest.dropFirst(64)
        guard content.starts(with:separator.utf8), content.last == 125 else { throw Problem.damaged }
        let data = Data(content.dropFirst(separator.utf8.count).dropLast())
        let hash = digest(data)
        guard rest.prefix(64).elementsEqual(hash.utf8) else { throw Problem.damaged }
        guard let value = try? JSONDecoder().decode(Self.self,from:data) else { throw Problem.invalid }
        try value.validate()
        return Preview(backup:value,hash:hash)
    }
    func validate() throws {
        let h = learning
        let forbidden = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)
        func key(_ s:String) -> Bool {
            !s.isEmpty && s.utf8.count <= 128 && s.wordKey == s &&
            !s.unicodeScalars.contains { forbidden.contains($0) }
        }
        func validPaths(_ paths:[String:[CGPoint]]) -> Bool {
            paths.allSatisfy { k,v in key(k) && v.count == 24 && v.allSatisfy { abs($0.x)<100 && abs($0.y)<100 } }
        }
        guard settings.confettiList.count <= 1024, settings.numbers.count < 256, (settings.learningLimits?.count ?? 0) < 64,
              settings.themeOnly != true, settings.punctuationOnly != true,
              settings.learningLimits == h.learningLimits,
              settings.shortcut == nil || KeyboardPreferences.keyLabel(settings.shortcut) == settings.shortcut,
              settings.punctuation == nil || PunctuationPicker(settings.punctuation).text == settings.punctuation,
              h.counts.count <= h.wordLimit, h.pairs.count <= h.pairLimit, h.names.count <= 500,
              h.counts.allSatisfy({ key($0.key) && (1...100).contains($0.value) }),
              h.pairs.allSatisfy({ pair,n in
                  let parts = pair.components(separatedBy:" ")
                  return parts.count == 2 && parts.allSatisfy(key) && (1...100).contains(n)
              }),
              h.names.allSatisfy({ $0.key == $0.value.wordKey && History.validCustom($0.value) }),
              (h.hidden ?? []).allSatisfy(key), h.recent.count <= 256, h.recent.allSatisfy(key),
              (h.recentAdditions ?? []).count <= 10, (h.recentAdditions ?? []).allSatisfy(key),
              (h.picks ?? [:]).allSatisfy({ k,v in key(k) && (0...Int(Int32.max)).contains(v.local) && (0...Int(Int32.max)).contains(v.ai) }),
              abs(h.offset.x) <= 1, abs(h.offset.y) <= 1,
              h.shapes.count <= 256, h.rejections.count <= 96, validPaths(h.shapes), validPaths(h.rejections)
        else { throw Problem.invalid }
    }
    static func stage(_ text:String, expected:String, at url:URL) throws {
        guard try preview(text).hash == expected else { throw Problem.stale }
        var dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let bytes = Data(text.trimmingCharacters(in:.whitespacesAndNewlines).utf8)
        #if os(iOS)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try dir.setResourceValues(values)
        try bytes.write(to:url,options:[.atomic,.completeFileProtection])
        #else
        try bytes.write(to:url,options:.atomic)
        #endif
    }
    static func read(_ url:URL) throws -> Preview {
        try preview(String(contentsOf:url,encoding:.utf8))
    }
    static func clear(_ url:URL) throws {
        do { try FileManager.default.removeItem(at:url) }
        catch CocoaError.fileNoSuchFile {}
        catch CocoaError.fileReadNoSuchFile {}
    }
}

extension History {
    func preferences(digits:Bool,next:Bool,undo:Bool) -> KeyboardPreferences {
        KeyboardPreferences(emojiKey:opensEmoji,shortcut:shortcutLabel,punctuation:PunctuationPicker(punctuation).text,
            theme:themeID ?? 0,paused:paused,live:useModel != false,numberRow:digits,nextWordMode:next,
            learningLimits:learningLimits,steady:steadier,delete:swipeDeleteEnabled,tapUndo:undo,
            cycle:cycleEnabled != false,strategy:swipeStrategy,numbers:tuning ?? [:])
    }
}


// Files contains a single gzip member with the same checksummed JSON used by
// the keyboard. Bound decompression independently of the untrusted gzip size.
enum BackupFile {
    static let maxBytes = FlourishBackup.limit + 65_536
    static func compress(_ text:String) throws -> Data {
        guard text.utf8.count <= FlourishBackup.limit else { throw FlourishBackup.Problem.large }
        return try transform(Data(text.utf8),compressing:true)
    }
    static func decode(_ input:Data) throws -> String {
        guard input.count <= maxBytes else { throw FlourishBackup.Problem.large }
        let bytes = input.starts(with:[0x1f,0x8b]) ? try transform(input,compressing:false) : input
        guard bytes.count <= FlourishBackup.limit else { throw FlourishBackup.Problem.large }
        guard let text = String(data:bytes,encoding:.utf8) else { throw FlourishBackup.Problem.damaged }
        return text
    }
    static func read(_ url:URL) throws -> String {
        let file = try FileHandle(forReadingFrom:url)
        defer { try? file.close() }
        var data = Data()
        while let block = try file.read(upToCount:65536), !block.isEmpty {
            guard data.count + block.count <= maxBytes else { throw FlourishBackup.Problem.large }
            data.append(block)
        }
        return try decode(data)
    }
    private static func transform(_ input:Data,compressing:Bool) throws -> Data {
        var stream = z_stream()
        let size = Int32(MemoryLayout<z_stream>.size)
        let status = compressing
            ? deflateInit2_(&stream,Z_DEFAULT_COMPRESSION,Z_DEFLATED,15+16,8,Z_DEFAULT_STRATEGY,ZLIB_VERSION,size)
            : inflateInit2_(&stream,15+16,ZLIB_VERSION,size)
        guard status == Z_OK else { throw FlourishBackup.Problem.invalid }
        defer {
            if compressing { deflateEnd(&stream) } else { inflateEnd(&stream) }
        }
        let limit = compressing ? maxBytes : FlourishBackup.limit
        var output = Data()
        var buffer = [UInt8](repeating:0,count:65536)
        try input.withUnsafeBytes { (source:UnsafeRawBufferPointer) in
            stream.next_in = UnsafeMutablePointer(mutating:source.bindMemory(to:UInt8.self).baseAddress)
            stream.avail_in = uInt(source.count)
            while true {
                let result = buffer.withUnsafeMutableBufferPointer { destination in
                    stream.next_out = destination.baseAddress
                    stream.avail_out = uInt(destination.count)
                    return compressing ? deflate(&stream,Z_FINISH) : inflate(&stream,Z_NO_FLUSH)
                }
                let count = buffer.count - Int(stream.avail_out)
                guard output.count + count <= limit else { throw FlourishBackup.Problem.large }
                output.append(contentsOf:buffer.prefix(count))
                if result == Z_STREAM_END && stream.avail_in == 0 { break }
                guard (result == Z_OK || (compressing && result == Z_BUF_ERROR)), count > 0 else {
                    throw FlourishBackup.Problem.damaged
                }
            }
        }
        return output
    }
}
