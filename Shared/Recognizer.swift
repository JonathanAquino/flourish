import Foundation
import CoreGraphics

struct SwipeMatch:Equatable,Sendable {
    let word:String
    let score:Int
    var label:String { word+" "+String(score) }

    // Lower combined costs are better. A fixed scale preserves gaps when the
    // candidate limit changes. One unit behind the best maps to about 37.
    init(word:String,cost:Double,best:Double) {
        self.word = word
        score = Int((100 * exp(-max(0,cost-best))).rounded())
    }
}

struct Recognizer {
    // Tatoeba English first words, in frequency order. See DATA.md.
    static let starters = ["the", "i", "he", "they", "i'm", "she", "you", "we", "in", "a", "it's", "what", "it", "do", "is", "this", "if", "how", "there", "why"]
    static func rankedStarters(_ history:History) -> [String] {
        starters.filter { !history.isHidden($0) }.sorted {
            history.counts[$0,default:0] > history.counts[$1,default:0]
        }
    }
    static let rows = ["qwertyuiop","asdfghjkl","zxcvbnm"]
    static let keys: [Character:CGPoint] = {
        var result = [Character:CGPoint]()
        for (y,row) in rows.enumerated() {
            for (x,c) in row.enumerated() {
                result[c] = CGPoint(x: CGFloat(x) + [0.5,1,2][y], y: CGFloat(y)+0.5)
            }
        }
        return result
    }()
    static func path(_ word: String) -> [CGPoint] {
        word.lowercased().compactMap { keys[$0] }
    }
    static func distance(_ a: CGPoint,_ b: CGPoint) -> CGFloat {
        hypot(a.x-b.x,a.y-b.y)
    }
    // Compare trajectories by distance travelled so a pause doesn't add weight.
    static func sample(_ line: [CGPoint]) -> [CGPoint] {
        guard let start = line.first else { return [] }
        let length = zip(line,line.dropFirst()).reduce(CGFloat.zero) { $0 + distance($1.0,$1.1) }
        if length < 0.001 { return Array(repeating:start,count:24) }
        var result = [start], passed: CGFloat = 0
        for (a,b) in zip(line,line.dropFirst()) {
            let d = distance(a,b)
            if d == 0 { continue }
            while result.count < 23 {
                let t = (length * CGFloat(result.count)/23 - passed)/d
                if t > 1 { break }
                result.append(CGPoint(x:a.x+t*(b.x-a.x), y:a.y+t*(b.y-a.y)))
            }
            passed += d
        }
        while result.count < 24 { result.append(line.last!) }
        return result
    }

    struct Entry {
        let word: String
        let start, end: CGPoint
        let frequency: Double
        init?(_ word: String, _ count: Int) {
            guard let first = word.first, let last = word.last,
                  let a = Recognizer.keys[first], let b = Recognizer.keys[last] else { return nil }
            self.word = word
            start = a
            end = b
            frequency = min(0.32, log1p(Double(count))*0.034)
        }
    }
    private(set) var dictionary = Set<String>()
    var buckets = [Character:[Entry]]()
    var followers = [String:[String:Int]]()
    private var spellings = [String:String]()
    func preferredSpelling(_ word:String,after previous:String) -> String? {
        let cue = previous.lowercased().trimmingCharacters(in:.punctuationCharacters)
        if let spelling = spellings[cue+" "+word] ?? spellings[word] { return spelling }
        for suffix in ["'s","s"] where word.hasSuffix(suffix) {
            if let base = spellings[String(word.dropLast(suffix.count))], base.count > 2, base.first?.isUppercase == true {
                return base+suffix
            }
        }
        return nil
    }
    init(_ corpus: String, casing:String? = nil) {
        let source = casing ?? Bundle.main.url(forResource:"casing",withExtension:"txt").flatMap {
            try? String(contentsOf:$0,encoding:.utf8)
        } ?? ""
        for row in source.split(separator:"\n") {
            if let form = row.split(separator:" ").last { spellings[row.lowercased()] = String(form) }
        }
        for line in corpus.split(separator:"\n") {
            let parts = line.split(separator:" ")
            guard parts.count >= 2, let count = Int(parts[1]),
                  let entry = Entry(String(parts[0]),count) else { continue }
            dictionary.insert(entry.word)
            buckets[entry.word.first!,default:[]].append(entry)
            for pair in parts.dropFirst(2) {
                let fields = pair.split(separator:":")
                if fields.count == 2, let n = Int(fields[1]) {
                    followers[entry.word,default:[:]][String(fields[0])] = n
                }
            }
        }
    }

    // Encode the gesture in keyboard units without sharing coordinates or timing.
    // Keep turns that depart from a straight segment by about three quarters of a key.
    // Timing is optional. A slow stretch can mark a letter even on a straight line.
    static func condensedRoute(_ trace:[CGPoint], times:[TimeInterval] = []) -> String {
        guard let first = trace.first else { return "" }
        let last = trace.count - 1
        var anchors:Set<Int> = [0,last]
        if times.count == trace.count, last > 1 {
            var start = 0
            for end in 1...last {
                while start < end && distance(trace[start],trace[end]) > 0.38 { start += 1 }
                let middle = (start+end)/2
                guard times[end]-times[start] >= 0.09,
                      distance(trace[middle],first) > 0.55,
                      distance(trace[middle],trace[last]) > 0.55,
                      anchors.allSatisfy({ distance(trace[$0],trace[middle]) > 0.5 }) else { continue }
                anchors.insert(middle)
                if anchors.count >= 24 { break }
            }
        }
        // Smooth small stair steps when measuring deviations. Keep the actual
        // touch position for each selected key, especially at reversals.
        var line = trace
        if last > 1 {
            for i in 1..<last {
                let a = trace[i-1], b = trace[i], c = trace[i+1]
                if distance(a,b) <= 1.5 && distance(b,c) <= 1.5 {
                    line[i] = CGPoint(x:(a.x+2*b.x+c.x)/4,y:(a.y+2*b.y+c.y)/4)
                }
            }
        }
        while anchors.count < 24 {
            var best:CGFloat = 0.72
            var split:Int?
            let ordered = anchors.sorted()
            for (lo,hi) in zip(ordered,ordered.dropFirst()) {
                let a = line[lo], b = line[hi], dx = b.x-a.x, dy = b.y-a.y
                let lengthSquared = max(0.000001,dx*dx+dy*dy)
                for i in (lo+1)..<hi {
                    let p = line[i]
                    let t = min(1,max(0,((p.x-a.x)*dx+(p.y-a.y)*dy)/lengthSquared))
                    let deviation = distance(p,CGPoint(x:a.x+t*dx,y:a.y+t*dy))
                    if deviation > best { best = deviation; split = i }
                }
            }
            guard let split else { break }
            anchors.insert(split)
        }
        var groups = [String]()
        for i in anchors.sorted() {
            let nearest = nearbyKeys(trace[i])
            var group = String(nearest[0].0)
            if nearest[1].1 - nearest[0].1 <= 0.3 { group += "/" + String(nearest[1].0) }
            if groups.last != group { groups.append(group) }
        }
        return groups.joined(separator:" → ")
    }

    private static func nearbyKeys(_ point:CGPoint) -> [(Character,CGFloat)] {
        keys.map { ($0.key,distance($0.value,point)) }.sorted { lhs,rhs in
            if lhs.1 == rhs.1 { return lhs.0 < rhs.0 }
            return lhs.1 < rhs.1
        }
    }

    static func route(_ trace:[CGPoint]) -> String {
        var groups = [String]()
        for point in sample(smooth(trace)) {
            let closest = nearbyKeys(point)
            let group = String(closest.prefix(3).map { $0.0 })
            if groups.last != group { groups.append(group) }
        }
        return groups.joined(separator:" ")
    }

    // Suppress short reversals while preserving deliberate turns.
    static func smooth(_ path:[CGPoint]) -> [CGPoint] {
        guard path.count > 4 else { return path }
        var filtered = [path[0]]
        for p in path.dropFirst().dropLast() where distance(filtered.last!,p) > 0.12 {
            filtered.append(p)
        }
        filtered.append(path.last!)
        var result = filtered
        for i in 1..<(filtered.count-1) {
            let a = filtered[i-1], b = filtered[i], c = filtered[i+1]
            if distance(a,b) + distance(b,c) < 1.25 {
                result[i] = CGPoint(x:(a.x+2*b.x+c.x)/4,y:(a.y+2*b.y+c.y)/4)
            }
        }
        return result
    }

    func rank(_ trace:[CGPoint], history:History, previous:String) -> [String] {
        matches(trace,history:history,previous:previous).map(\.word)
    }
    func matches(_ trace:[CGPoint],history:History,previous:String,excluding:String? = nil,minimum:Int = 10) -> [SwipeMatch] {
        let input = Self.sample(Self.smooth(trace))
        guard let a = input.first, let b = input.last else { return [] }
        let context = followers[previous] ?? [:]
        let bias = history.offset
        var scores = [(String,Double)]()
        func score(_ e:Entry) {
            guard e.word != excluding, !history.isHidden(e.word) else { return }
            let first = Self.distance(a,e.start), last = Self.distance(b,e.end)
            guard (first <= 1.65 && last <= 1.65) || history.shapes[e.word] != nil else { return }
            let template = Self.sample(Self.path(e.word))
            var error = 0.0
            for i in input.indices {
                let p = CGPoint(x:template[i].x+bias.x,y:template[i].y+bias.y)
                error += Self.distance(input[i],p)
            }
            var cost = error/24 + 0.22*(first+last)
            if let learned = history.shapes[e.word], learned.count == input.count {
                var personal = 0.0
                for i in input.indices { personal += Self.distance(input[i], learned[i]) }
                personal = personal/24 + 0.22*(Self.distance(a,learned[0])+Self.distance(b,learned[23]))
                cost = min(cost,0.8*personal+0.2*cost)
            }
            let usage = log1p(Double(history.counts[e.word] ?? 0))*0.085
            let pair = log1p(Double(history.pairs[previous+" "+e.word] ?? 0))*0.21
            let language = min(0.32,log1p(Double(context[e.word] ?? 0))*0.054)
            let penalty = history.rejections[e.word] == nil ? 0.0 : history.penalty(e.word, input)
            scores.append((e.word,cost + penalty - e.frequency - language - min(0.64,usage+pair)))
        }
        for (letter,center) in Self.keys where Self.distance(center,a) <= 1.65 {
            for e in buckets[letter] ?? [] where history.names[e.word] == nil { score(e) }
        }
        for word in history.names.keys {
            if let e = Entry(word,150) { score(e) }
        }
        // Include accepted words absent from the corpus, even before a training swipe.
        if !history.counts.isEmpty || !history.shapes.isEmpty {
            let scored = Set(scores.map { $0.0 })
            for word in history.counts.keys where !scored.contains(word) && history.shapes[word] == nil {
                if let e = Entry(word,1) { score(e) }
            }
            for word in history.shapes.keys where !scored.contains(word) {
                if let e = Entry(word,1) { score(e) }
            }
        }
        let ordered = scores.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 < $1.1 }
        guard let best = ordered.first?.1 else { return [] }
        return ordered.prefix(max(minimum,history.value(.swipeCandidates))).map {
            SwipeMatch(word:$0.0,cost:$0.1,best:best)
        }
    }
}

extension Recognizer {
    // Enumerate only single edits. Dictionary lookups are bounded by word
    // length, even when a user has a large personal vocabulary.
    static func edits(of word:String, visit:(String,Double)->Void) {
        guard word.count >= 4, History.valid(word) else { return }
        let letters = Array(word)
        let alphabet = "abcdefghijklmnopqrstuvwxyz'"
        for i in 0...letters.count {
            let left = String(letters.prefix(i))
            let right = String(letters.dropFirst(i))
            if letters.count < 24 {
                for c in alphabet { visit(left+String(c)+right,0.12) }
            }
            guard i < letters.count else { break }
            let tail = String(right.dropFirst())
            visit(left+tail,0.12)
            if i+1 < letters.count && letters[i] != letters[i+1] {
                visit(left+String(letters[i+1])+String(letters[i])+tail.dropFirst(),0.18)
            }
            for c in alphabet where c != letters[i] {
                let nearby = keys[c].flatMap { a in keys[letters[i]].map { distance(a,$0) < 1.6 } } ?? false
                visit(left+String(c)+tail,nearby ? 0.20 : 0.04)
            }
        }
    }

    func predictions(prefix:String, previous:String, history:History) -> [String] {
        tapMatches(prefix:prefix,previous:previous,history:history).map(\.word)
    }
    func tapMatches(prefix:String, previous:String, history:History,minimum:Int = 10) -> [SwipeMatch] {
        var scores = [String:Double]()
        let context = followers[previous] ?? [:]
        func offer(_ word:String, base:Double, correction:Bool = false) {
            guard (correction || word.hasPrefix(prefix)), !history.isHidden(word) else { return }
            let common = log1p(Double(context[word] ?? 0))*0.09
            let personal = log1p(Double(history.counts[word] ?? 0))*0.12
            let pair = log1p(Double(history.pairs[previous+" "+word] ?? 0))*0.4
            let exact = word == prefix && word.count > 1 ? 0.28 : 0
            scores[word] = max(scores[word] ?? 0,base+common+personal+pair+exact)
        }
        if let c = prefix.first {
            for entry in buckets[c] ?? [] where entry.word.hasPrefix(prefix) {
                offer(entry.word,base:entry.frequency)
            }
        } else {
            let starters = previous.isEmpty ? Self.starters : ["the","to","a","you","and","is","it","in"]
            for (i,w) in starters.enumerated() { offer(w,base:0.12-Double(i)*0.01) }
            for w in context.keys { offer(w,base:0.10) }
            if !previous.isEmpty {
                for key in history.pairs.keys where key.hasPrefix(previous+" ") {
                    offer(String(key.dropFirst(previous.count+1)),base:0.12)
                }
            }
        }
        if !prefix.isEmpty {
            for w in history.names.keys { offer(w,base:0.27) }
            for w in history.counts.keys where scores[w] == nil { offer(w,base:0.12) }
        }
        if !scores.keys.contains(where: { $0.count > prefix.count }) {
            Self.edits(of:prefix) { word,weight in
                if dictionary.contains(word) || history.counts[word] != nil || history.names[word] != nil {
                    offer(word,base:weight,correction:true)
                }
            }
        }
        let ordered = scores.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(max(minimum,history.value(.candidates)))
        guard let first = ordered.first else { return [] }
        return ordered.map { SwipeMatch(word:$0.key,cost:-$0.value,best:-first.value) }
    }
}

// Local choices stay on top. A typed literal occupies a local slot but
// remains separate from selectable word IDs so it can keep its exact casing.
struct SuggestionSplit {
    let words:[String]
    let alternatives:[String]
    var pick:String? { alternatives.first }
    init(local:[String],ai:[String],slots:Int,literal:String? = nil,label:(String)->String = { $0 }) {
        let reserved = slots - (literal == nil ? 0 : 1)
        var head = [String]()
        var seen = Set<String>()
        var visible = 0
        for word in local {
            if visible >= reserved { break }
            if seen.insert(word).inserted {
                head.append(word)
                if label(word) != literal { visible += 1 }
            }
        }
        if let literal { seen.insert(literal.wordKey) }
        // The countdown uses the visible local row followed by just the new AI
        // words. Keep the remaining candidates for scoring and diagnostics.
        alternatives = Array(ai.filter { seen.insert($0).inserted }.prefix(slots))
        let pinned = Set(head + alternatives)
        words = head + alternatives + local.filter { !pinned.contains($0) }
    }
}

// Validate each proposal against the actual trace, including personal shapes.
// Only append local fallbacks after all valid model picks have been considered.
struct SwipePicks:Equatable {
    var accepted:[String]
    var ranked:[String]
    var rejected = [String]()
    static func merge(accepted:[String],local:[String]) -> [String] {
        accepted + local.filter { !accepted.contains($0) }
    }
    static func check(_ response:String, candidates:[String], trace:[CGPoint], history:History) -> SwipePicks {
        let input = Recognizer.sample(Recognizer.smooth(trace))
        guard let first = candidates.first, input.count == 24, response.utf8.count < 512 else {
            return SwipePicks(accepted:[],ranked:candidates,rejected:["Missing swipe or candidates, or reply too long"])
        }
        func fit(_ word:String) -> Double {
            func cost(_ points:[CGPoint]) -> Double {
                guard points.count == input.count else { return .infinity }
                let a = Recognizer.distance(points[0],input[0])
                let b = Recognizer.distance(points[23],input[23])
                guard max(a,b) < 1.45 else { return .infinity }
                var sum = 0.0
                for i in input.indices { sum += Recognizer.distance(points[i],input[i]) }
                return sum/24 + 0.22*(a+b)
            }
            let path = Recognizer.sample(Recognizer.path(word)).map {
                CGPoint(x:$0.x+history.offset.x,y:$0.y+history.offset.y)
            }
            return min(cost(path),cost(history.shapes[word] ?? []))
        }
        let supplied = Set(candidates.prefix(history.value(.swipeCandidates)))
        let tokens = response.lowercased().replacingOccurrences(of:"’",with:"'")
            .split { $0.isWhitespace || ",;".contains($0) }
        var accepted = [String]()
        var rejected = [String]()
        for (i,token) in tokens.enumerated() {
            guard i < History.aiBudget(history.slots) else { rejected.append(String(token)+" (over requested count)"); continue }
            let word = String(token).trimmingCharacters(in:CharacterSet(charactersIn:"\".[]"))
            guard word.range(of:"^[a-z]+('[a-z]+)?$",options:.regularExpression) != nil,
                  word.count <= 24 else { rejected.append(String(token)+" (invalid word)"); continue }
            if history.isHidden(word) { rejected.append(word+" (hidden)"); continue }
            if accepted.contains(word) { rejected.append(word+" (duplicate)"); continue }
            let known = supplied.contains(word)
            if !known && history.swipeStrategy == .list {
                rejected.append(word+" (outside supplied list)")
                continue
            }
            // Supplied words already include swipe fit and corrections in their scores.
            // Only a new word needs a geometry check.
            if !known && fit(word) > min(1.05,fit(first)+0.38) {
                rejected.append(word+" (poor swipe match)")
                continue
            }
            accepted.append(word)
        }
        return SwipePicks(accepted:accepted,ranked:merge(accepted:accepted,local:candidates),rejected:rejected)
    }
}
