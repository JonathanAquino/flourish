import Foundation

struct EmojiIndex {
    private struct Entry {
        let icon:String
        let name:String
        let searchable:String
    }
    private let rows:[Entry]
    let licence:String
    static let shared = EmojiIndex()
    static let favorites = "😂❤️😊👍🙏👀👎🥰😍🔥😁🎉😘👏😅🤔😎🙌💕✨😢🤗👌💯😆😬🙂💪🎂🐶☕".map(String.init)

    init() {
        var url = Bundle.main.url(forResource:"emoji",withExtension:"txt")
        #if os(macOS)
        if url == nil { url = URL(fileURLWithPath:"emoji.txt") }
        #endif
        let source = url.flatMap { try? String(contentsOf:$0,encoding:.utf8) } ?? ""
        let lines = source.split(separator:"\n")
        let header = lines.prefix { $0.hasPrefix("#") }
        licence = header.map { String($0.dropFirst(2)) }.joined(separator:"\n")
            .components(separatedBy:"\n\n").map { $0.replacingOccurrences(of:"\n",with:" ") }
            .joined(separator:"\n\n")
        rows = lines.dropFirst(header.count).compactMap { line -> Entry? in
            let fields = line.split(separator:"\t")
            guard fields.count >= 2 else { return nil }
            return Entry(icon:String(fields[0]),name:String(fields[1]),
                         searchable:" " + fields.dropFirst().joined(separator:" "))
        }
    }
    func results(_ query:String) -> [String] {
        let words = query.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        guard !words.isEmpty else { return Self.favorites }
        let phrase = words.joined(separator:" ")
        let tokens = words.map { " " + $0 }
        var matches = Array(repeating:[String](),count:5)
        for row in rows where tokens.allSatisfy({ row.searchable.contains($0) }) {
            let score:Int
            if row.name == phrase { score = 0 }
            else if Self.favorites.contains(row.icon) { score = 1 }
            else if row.name.contains("skin tone") && !phrase.contains("tone") { score = 4 }
            else if row.name.hasPrefix(phrase) { score = 2 }
            else { score = 3 }
            matches[score].append(row.icon)
        }
        return matches.flatMap { $0 }
    }
}
