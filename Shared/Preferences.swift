import Foundation

// Keep a local calendar-day anchor and title together so reordering tips
// doesn't move the reader. No time of day or typing data is persisted.
enum TipPosition {
    static func day(_ date: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for:Date(timeIntervalSince1970:0)),
                                to: calendar.startOfDay(for:date)).day ?? 0
    }
    static func save(title:String, day:Int) -> String { "\(day)|\(title)" }
    static func index(_ saved:String, day:Int, titles:[String]) -> Int {
        let count = titles.count
        guard count > 0 else { return 0 }
        let parts = saved.split(separator:"|",maxSplits:1)
        guard parts.count == 2, let anchor = Int(parts[0]), let start = titles.firstIndex(of:String(parts[1]))
        else { return ((day % count) + count) % count }
        return (start + (day % count) - (anchor % count) + 2 * count) % count
    }
}

enum BackupSample {
    // The app writes a fixed-size synthetic payload. Only the app removes it.
    // A fresh code lets the user distinguish a previous test from the current one.
    static func sharedFile() throws -> URL {
        try KeyboardPreferences.file().deletingLastPathComponent()
            .appendingPathComponent("transfer-test.txt")
    }
    static func payload(_ code:Int) -> Data {
        Data((String(code) + largeText.dropFirst(6)).utf8)
    }
    static func stage(at file:URL) throws -> Int {
        let code = Int.random(in:100000...999999)
        var directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        #if os(iOS)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        try payload(code).write(to:file,options:[.atomic,.completeFileProtection])
        #else
        try payload(code).write(to:file,options:.atomic)
        #endif
        return code
    }
    enum Transfer:Equatable {
        case missing, mismatch(Int), exact(Int)
    }
    static func verify(at file:URL) throws -> Transfer {
        let bytes:Data
        do { bytes = try Data(contentsOf:file) }
        catch CocoaError.fileReadNoSuchFile { return .missing }
        guard bytes.count == largeCount,
              let code = Int(String(decoding:bytes.prefix(6),as:UTF8.self)),
              (100000...999999).contains(code), bytes == payload(code) else {
            return .mismatch(bytes.count)
        }
        return .exact(code)
    }
    static func clear(at file:URL) throws {
        do { try FileManager.default.removeItem(at:file) }
        catch CocoaError.fileNoSuchFile {}
        catch CocoaError.fileReadNoSuchFile {}
    }
    static let text = "Flourish-example"
    static let largeCount = 100_000
    static var largeText: String {
        "Flourish" + String(repeating: "0123456789", count: (largeCount - 10) / 10) + "OK"
    }
    enum Result: Equatable {
        case empty, match(Int), different(Int)
    }
    static func check(_ selection: String) -> Result {
        let count = selection.count
        if selection == text || (count == largeCount && selection == largeText) { return .match(count) }
        return .different(count)
    }
}

extension Bundle {
    var flourishBuild:String { object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "—" }
}

struct PunctuationPicker:Equatable {
    static let standard = "$'!@#,.?"
    static let palette = Array("!@#,'.?;:\"-_/\\()[]{}<>+=*&%$^~|`…’‘“”–—•€£¥°¿¡©®™").map(String.init)
    static let range = 2...8
    private(set) var options:[String]
    var text:String { options.joined() }
    // Keep the period aligned with the key for both layouts.
    var tap:Int { options.last == "." ? options.count-1 : options.count-2 }
    var hint:String { options.reversed().filter { $0 != "." }.prefix(3).reversed().joined() }
    init(_ saved:String? = nil) {
        let values = (saved ?? Self.standard).map(String.init)
        if Self.range.contains(values.count), Set(values).count == values.count, values.suffix(2).contains("."),
           values.allSatisfy({ Self.palette.contains($0) }) {
            options = values
        } else { options = Self.standard.map(String.init) }
    }
    mutating func replace(_ i:Int,with mark:String) {
        guard i != tap, mark != ".", options.indices.contains(i), Self.palette.contains(mark) else { return }
        if let other = options.firstIndex(of:mark) { options.swapAt(i,other) }
        else { options[i] = mark }
    }
    mutating func add() {
        guard options.count < Self.range.upperBound,
              let extra = Self.palette.first(where:{ !options.contains($0) }) else { return }
        options.insert(extra,at:0)
    }
    mutating func remove(_ i:Int) {
        guard options.count > Self.range.lowerBound, options.indices.contains(i) else { return }
        guard i != tap else { return }
        options.remove(at:i)
    }
    func index(_ point:CGPoint, in size:CGSize) -> Int? {
        guard size.width > 0, size.height > 0,
              point.x >= -CGFloat(tap)*size.width, point.x < CGFloat(options.count-tap)*size.width,
              point.y > -2.4*size.height, point.y < 1.55*size.height else { return nil }
        return Int(floor(point.x/size.width))+tap
    }
}

enum SwipeStrategy:String,Codable,CaseIterable {
    case list, path
    var title:String { self == .list ? "List" : "List + swipe path" }
}

enum SwipeSetting:String, CaseIterable, Identifiable {
    case words, pause, seconds, drift, lockDelay, swipeCandidates, candidates, context
    static let timing:[Self] = [.pause,.seconds,.drift,.lockDelay]
    static let aiOptions:[Self] = [.swipeCandidates,.candidates,.context]
    var id:String { rawValue }
    var spec:(title:String, range:ClosedRange<Int>, initial:Int) {
        switch self {
        case .seconds: return ("Time per word",1...20,2)
        case .swipeCandidates: return ("Swipe candidates",1...100,100)
        case .candidates: return ("Next-word candidates",1...100,100)
        case .context: return ("Previous words",0...100,12)
        case .words: return ("Suggestions",2...10,6)
        case .pause: return ("Pause to start",3...20,6)
        case .lockDelay: return ("Swipe lock delay",0...20,6)
        case .drift: return ("Movement tolerance",2...8,4)
        }
    }
    static let lockStepMS = 25
    func label(_ value:Int) -> String {
        switch self {
        case .seconds: return String(format:"%.1f s",Double(value)/2)
        case .words, .context, .candidates, .swipeCandidates: return String(value)
        case .pause: return String(format:"%.1f s",Double(value)/10)
        case .lockDelay: return "\(value * Self.lockStepMS) ms"
        case .drift: return "\(value*10)% of key"
        }
    }
}

enum LearningLimit:String,CaseIterable {
    case words, pairs

    var options:[Int] {
        switch self {
        case .words: return [1_000, 2_500, 5_000, 10_000, 15_000, 20_000, 25_000]
        case .pairs: return [2_500, 5_000, 10_000, 15_000, 25_000, 35_000, 50_000]
        }
    }
    var initial:Int { self == .words ? 10_000 : 25_000 }
    var guide:Guide {
        switch self {
        case .words:
            return Guide("Learned words","How many distinct words Flourish remembers in Word lists. The default is 10,000. More room can help with names and uncommon words, at the cost of more memory and longer saves.\n\nWhen space runs out, a new word replaces a less frequent one. Removing a count also clears its Local and AI picks. Your manually saved spellings and the built-in dictionary stay available. Word pairs have their own limit.")
        case .pairs:
            return Guide("Word pairs","How many distinct two-word combinations Flourish remembers. The default is 25,000. For example, using “good morning” often helps Flourish suggest “morning” after “good”. Larger lists take more memory and can slow saving.\n\nWhen space runs out, a new pair replaces a less frequent one. Lowering this limit affects pair counts only. Individual word counts stay intact.")
        }
    }
    func value(in limits:[String:Int]?) -> Int {
        guard let n = limits?[rawValue], options.contains(n) else { return initial }
        return n
    }
}

// Only preferences cross the app boundary. No keyboard history is encoded here.
struct KeyboardPreferences: Codable, Equatable {
    // A theme chosen before first setup must not reset older keyboard toggles.
    var emojiKey:Bool?
    var shortcut:String?
    static func keyLabel(_ value:String?) -> String {
        guard let value, value.count == 1, value.first?.isWhitespace == false,
              value.unicodeScalars.contains(where:{ !CharacterSet.controlCharacters.contains($0) }) else { return "," }
        return value
    }
    var punctuationOnly:Bool?
    var punctuation:String?
    var popupVersion:Int? = 4
    var themeOnly:Bool?
    var theme = 0
    var paused = false
    var live = true
    var numberRow:Bool?
    var showDigits:Bool { numberRow ?? true }
    var nextWordMode:Bool?
    var predictAfterSwipe:Bool { nextWordMode ?? false }
    var learningLimits:[String:Int]?
    // Only explicit edits get a timestamp. Opening a fresh device cannot
    // publish its defaults over an existing cloud snapshot.
    var editedAt:Date?
    enum SyncAction:Equatable { case keep, publish, restore }
    static func syncAction(local:Self?,remote:Self?) -> SyncAction {
        guard let remote else { return local == nil ? .keep : .publish }
        guard let local else { return .restore }
        if local == remote { return .keep }
        return (local.editedAt ?? .distantPast) > (remote.editedAt ?? .distantPast) ? .publish : .restore
    }
    var steady = false
    var delete = true
    var tapUndo:Bool?
    var tapUndoesSwipe:Bool {
        get { tapUndo ?? false }
        set { tapUndo = newValue }
    }
    var cycle = true
    var strategy:SwipeStrategy?
    var numbers = [String:Int]()
    func value(_ setting:SwipeSetting) -> Int {
        let spec = setting.spec
        return min(spec.range.upperBound,max(spec.range.lowerBound,numbers[setting.rawValue] ?? spec.initial))
    }
    mutating func resetSwipes(includeAI:Bool = true) {
        if includeAI {
            strategy = .path
            numbers = [:]
        } else {
            for setting in SwipeSetting.timing + [.words] { numbers.removeValue(forKey:setting.rawValue) }
        }
        delete = true
        tapUndo = nil
        cycle = true
    }
    // First-run edits must not replace older keyboard-only preferences.
    func immediateSettings(includeTheme:Bool) -> Self {
        Self(emojiKey:emojiKey,shortcut:shortcut,punctuationOnly:includeTheme ? nil : true,
             punctuation:punctuation,themeOnly:includeTheme ? true : nil,theme:theme,strategy:strategy)
    }
    var effectiveStrategy:SwipeStrategy? {
        if themeOnly == true || punctuationOnly == true { return strategy }
        return strategy ?? .path
    }
    static func file() throws -> URL {
        guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.ca.jona.GlideOffline")
            else { throw CocoaError(.fileReadNoPermission) }
        return dir.appending(path:"Preferences/keyboard.plist")
    }
    static func load(from file:URL) throws -> Self? {
        do {
            var prefs = try PropertyListDecoder().decode(Self.self,from:Data(contentsOf:file))
            // Add the new leftmost option without moving any existing swipe target.
            // Saving a new layout, including removing $, preserves that decision.
            if prefs.popupVersion == nil {
                if let marks = prefs.punctuation, !marks.contains("$"),
                   marks.count < PunctuationPicker.range.upperBound {
                    prefs.punctuation = "$" + marks
                }
            }
            if (prefs.popupVersion ?? 0) < 3 {
                if prefs.punctuation == "$!@#,'.?" { prefs.punctuation = PunctuationPicker.standard }
            }
            if (prefs.popupVersion ?? 0) < 4 {
                if prefs.punctuation == "@#$!?',." { prefs.punctuation = PunctuationPicker.standard }
                prefs.popupVersion = 4
            }
            return prefs
        }
        catch CocoaError.fileReadNoSuchFile { return nil }
    }
    func save(to file:URL) throws {
        var dir = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        #if os(iOS)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try dir.setResourceValues(values)
        #endif
        let data = try PropertyListEncoder().encode(self)
        #if os(iOS)
        try data.write(to:file,options:[.atomic,.completeFileProtection])
        #else
        try data.write(to:file,options:.atomic)
        #endif
    }
}

struct Guide {
    let title:String
    let detail:String
    enum Picture { case rows, cycle, picks, delete, punctuation, shortcut, path, timing, next, tolerance, tapUndo, digits, palette, add, learning, context, scores, drift, reports }
    let picture:Picture?
    init(_ title:String,_ detail:String, picture:Picture? = nil) {
        self.title = title
        self.detail = detail
        self.picture = picture
    }
    static let aiRow = Guide("AI suggestions","The sparkles mark extra word suggestions from Apple’s on-device AI. It uses nearby text to offer choices alongside the words in the first row. Tap a word to use it.\n\nThe AI row can have fewer choices when the model repeats words already shown or returns only a few matches. Your typing stays on this device.", picture:.rows)
    static let punctuation = Guide("Punctuation key","Touch the key next to Return to see your symbols. Lift without moving to insert a period. Slide to another symbol and lift, or move outside the picker to cancel. By default, slide right for a question mark or left for a comma. Slide five places left for an apostrophe or six for $.\n\nSelect a position in the preview and then choose a symbol below. Choosing a symbol already in the row swaps the two positions. The period stays aligned with the key so a tap always types a period. All surrounding symbols are editable. Add puts a new symbol on the far left. Remove deletes the selected position. You can keep two to eight symbols. Restore defaults affects only this key.", picture:.punctuation)
    static let minimize = Guide("Minimize keyboard","Hide the keys to see more of the screen. Tap Maximize keyboard on the remaining bar to bring them back.")
    static let pasteTest = Guide("Backup test","Open Backup test in the Flourish app and create a sample. Tap the field, then open ••• → Backup test and check the sample. Compare the codes, then delete the sample in the app. This checks the connection without reading or changing your word lists or settings.")
    static let frequencies = Guide("Word lists","Picks shows how often you chose each suggestion. Both kinds of suggestions come from your device.\n\nLocal means Flourish suggested the word using its dictionary, word pairs, your typing history or the shape of your swipe. These suggestions usually appear in the top row. In an empty field, both rows of sentence starters count as local.\n\nAI means Apple’s on-device language model suggested the word in the row marked with sparkles.\n\nFor example, you might pick “coffee” from AI once. As Flourish learns it, you might pick it six more times from the local row. You’ll see “6 local, 1 AI”. Each pick stays with the row you chose it from. The Picks tab counts “coffee” as one distinct word. The totals and percentages above the list cover all saved selections, even when you search. They include times when AI was unavailable.\n\nA pick counts when you tap a suggestion or keep a word selected during the countdown. Quick swipes, tapping your exact typed spelling and immediate undo are excluded. Pause learning stops counting. Forget removes a word’s picks.\n\nWords and Pairs show your most frequent entries first. Recent shows the last 10 words learned automatically or added manually, newest first. Using a word again updates its count without moving it. Tracking starts with this update. Custom includes words you added and learned words outside the built-in dictionary. Swipe left and tap Edit to change the spelling. Save adds it to your manually saved words and keeps its counts and word pairs. A new spelling starts at zero if unused. In Words, Picks, Recent or Custom, swipe left to reveal Delete. Deleting a word clears its learning and hides it from suggestions. In Pairs, Delete forgets only the association in that order. Both words stay available and Flourish can learn the pair again. Swipe right to cancel. Hidden lists the excluded words. Unhide removes the exclusion without recovering deleted data. The tab totals count distinct entries. Each bar compares a count with the highest count in the current list. Tap the magnifying glass and type part of a word or phrase, then tap Show to see the matches. Search stays inside this screen.\n\nFlourish counts accepted swipes and completed words. A pair is counted when the preceding word is already in your learned words. Word and pair counts stop at 100, shown as 100+. Picks keep counting. The defaults are 10,000 words and 25,000 pairs. Change them under Keyboard settings → Learning limits. Less frequent entries may drop out. Forgetting a word also removes pairs containing it. These counts stay in the keyboard’s private storage and work with swipe diagnostics off.", picture:.picks)
    static let learning = Guide("Pause learning","Flourish remembers accepted swipes, chosen corrections, word pairs and examples of your movements. It also saves words of 2–24 English letters typed in full and finished with a space, punctuation, a swipe or the exact spelling button. These words can include private names and typos. If you edit the word you just finished, Flourish moves that use and its word pair to the corrected spelling. A typo learned once drops out. Manually added spellings stay available. Deleting a whole word without replacing it keeps its history. Long-press a suggestion and tap Forget to remove its saved spelling, usage, word pairs and swipe examples. Flourish keeps the lowercase word in Hidden to block dictionary and AI suggestions. Typing it in full again with learning on or using Add a word brings it back. These stay in Flourish’s private keyboard storage across apps. To correct a swipe, tap the right suggestion or swipe left on ⌫ to delete it, type the correct word and press space.\n\nPause stops automatic learning and automatic AI requests. Saved preferences and vocabulary still influence suggestions. Explicitly adding a word still saves it. Resume to start learning again.", picture:.learning)
    static let shortcut = Guide("Key beside space","Tap the smiley to search emoji. Hold it for the small character shown above it, a comma by default. Turn off Emoji search on tap to swap those actions. Search words stay inside the keyboard and are cleared when you leave search.\n\nChoose a shortcut character. Type or paste a letter, number, symbol or emoji and tap Use. Reopen the keyboard to see the new key on the letter and symbol layouts. Tap Reset to restore the comma.\n\nThe period popup has its own settings. It still includes a comma by default.", picture:.shortcut)
    static let steady = Guide("Tap tolerance","Standard treats movement beyond about 62% of a key’s width as a swipe. Higher raises that threshold to 86%. Use Higher if your finger often drifts while tapping.\n\nIf short swipes start coming out as single letters, try Standard. Movement tolerance in Swipe settings separately controls drift once you pause during a swipe.", picture:.tolerance)
    static let tapUndo = Guide("Tap ⌫ to undo a swipe","By default each tap deletes one character. After swiping “hello”, the first tap removes the space after “hello” and the next removes the “o”. Swipe left on ⌫ to remove the word in one gesture.\n\nTurn this on to undo a fresh swipe with one tap, including any space Flourish added. Once you continue typing, taps delete one character again.", picture:.tapUndo)
    static let delete = Guide("Swipe left on Delete","Start on the backspace key and slide left until the row expands to say Release to delete word. Lift to remove one word, including its trailing spaces and punctuation. Slide back to the key to cancel. Even a long swipe deletes only one word.\n\nThis gesture is on by default. Turning it off leaves the tap setting unchanged.", picture:.delete)
    static let cycle = Guide("Cycle on pause","Keep your finger on the keyboard at the end of a swipe. Flourish highlights suggestions from left to right, one row at a time. Lift on the red × at the end of the suggestions to cancel without typing or learning a word. Keep holding to start over at the top. Lift on the word you want. The countdown line shows how much time is left. Swipe lock delay sets how long you can resume drawing after the countdown starts. Once locked, slide up to the suggestions and lift on a word or the red ×. While you choose, the countdown pauses and the rows stay still. Slide back to the letters to resume.\n\nCycling starts enabled. A sparkle to the left identifies the AI row. Lift to insert the outlined word. There is no time limit on the AI request while you hold. AI alternatives can appear during the countdown. If your finger is in the rows, they wait until you leave. If AI is unavailable or nothing matches, the local loop continues. Turning cycling off still lets you see guesses as you move.", picture:.cycle)
    static let numberRow = Guide("Number row","Show digits above the letters, below the AI suggestions. Turn this off for a shorter keyboard. Tap 123 to get digits on either symbol page, then abc to return to letters.", picture:.digits)
    static let nextWord = Guide("Predict after swiping","Off by default. After lifting, both rows offer corrections for the word you just swiped. Tap a suggestion to replace it. Press space to switch to next-word predictions without adding another space, or type punctuation such as a colon.\n\nTurn this on to predict the next word in the AI row as soon as you lift. The top row still corrects the swipe. In either mode, tapping letters or backspacing into a word offers completions for the current word. Typing numbers suspends suggestions.", picture:.next)
    static let live = Guide("AI","Use Apple’s on-device model for suggestions. Predict after swiping controls what the AI row does when you lift. Turn AI off to use both rows for local suggestions. Flourish still learns from your typing. You can still run the AI sample manually.\n\nLocal suggestions come from Flourish’s dictionary and typing history and appear immediately. Distinct AI alternatives have their own row above the number keys. A sparkle marks the row. Its first word is the highest-ranked new alternative. The AI row shows when the on-device model is working. If it returns no new choices, the row explains whether the reply was empty, did not match, repeated the suggestions above, or failed.\n\nFlourish waits without a time limit after you lift. A new touch cancels pending alternatives. A reply never rewrites inserted text. Pausing learning also pauses AI suggestions.", picture:.rows)
    static let strategy = Guide("Swipe strategy","Your selection saves immediately and applies to the next swipe or AI sample. List asks Apple’s on-device model to pick only from scored candidates. Flourish discards answers outside the list. Swipe candidates sets the list size and Suggestions sets how many picks to request.\n\nList + swipe path is the default. It adds a condensed path with the start, turns, slow spots and end. A slash shows two possible keys, closest first. For example, if the list omits “coffee” after “I take milk in my”, AI can still propose “coffee”. Flourish checks how closely it fits your swipe and excludes hidden words. In Swipe reports, see AI predictions discarded for rejected words and reasons. The route stays on device and appears in the prompt in swipe reports when diagnostics are on.\n\nThis setting only affects swipes. With AI on, tap typing can always suggest words beyond the list, including completions matching your prefix and next words after a space. The exact spelling stays available.", picture:.path)
    static let sample = Guide("Run sample","This asks Apple’s on-device model to complete “I take milk in my ___” using your Suggestions count. List uses the normal ranking for a simulated coffee swipe. List + swipe path uses the same ranking and adds a condensed path. Flourish checks the reply against a simulated coffee swipe. The top pick is the first accepted word. Scroll to compare the raw AI reply with accepted words and see why each rejected suggestion was excluded. You can also check the elapsed time, text and candidates sent. Run again replaces this result. Closing the keyboard tools clears the details.\n\nThe sample uses your candidate and context limits, with up to five preceding words. It never reads your document or trains Flourish. It can run with AI off and waits up to ten seconds, so you can measure slow starts.", picture:.path)
    static let reset = Guide("Erase learning","Tap twice to erase this keyboard’s learned words, corrections, custom names, hidden words and movement patterns. Your preferences and theme stay in place. This affects Flourish in every app on this device. You cannot undo it.\n\nTo keep your vocabulary and theme while resetting only swipe controls, use Restore swipe defaults instead.")
    static let defaults = Guide("Restore swipe defaults","Resets Suggestions to six, restores the timing and AI settings to their defaults, selects List + swipe path and turns cycling and swipe deletion back on. Tapping ⌫ returns to deleting one character. Your theme, learning history, AI switch and tap tolerance stay as they are. This takes effect immediately.")
    static let theme = Guide("Themes","Choose any of 20 colour palettes. A checkmark shows the current one. Apricot Moon is the default. The same palette follows the keyboard across apps, without Full Access.\n\nOn iPhone, tapping a palette in the Flourish app saves it immediately. Reopen the keyboard to see it.", picture:.palette)
    static let practice = Guide("Practice","Follow the dotted path from the ring and lift. If you meant the displayed target, tap Save swipe even if the guess was wrong. This updates your personal swipe pattern and counts one use of the target, even when the first guess was correct. Redo skips that attempt without learning. The score counts first guesses that matched.\n\nPractice stays inside the keyboard and uses no language model. Resume learning first if practice is disabled.")
    static let add = Guide("Add a word","Tap 2 to 24 characters. Include an English letter. Tap the period key for a dot or hold it for your configured punctuation. Put apostrophes between letters, as in Nathan’s. Use Shift for capitals. Tap Save to return to typing. Flourish keeps up to 500 custom spellings.\n\nSaving also brings back a forgotten word. It still works when automatic learning is paused.", picture:.add)
    static func setting(_ option:SwipeSetting) -> Guide {
        let text:String
        switch option {
        case .seconds: text = "This is how long one word stays highlighted during cycling. If you often lift just after the word you want, increase it. If waiting for another pass feels slow, decrease it. The countdown line follows this time."
        case .words: text = "This sets the maximum per row. In an empty field, both visible rows show common sentence starters ordered by your saved word counts. These are local, so there is no sparkle. Six slots show the top twelve starters across two rows. Ten show all twenty. With six slots, Flourish asks for twelve words and displays up to six distinct AI alternatives in their own row. The model may return fewer. Your exact spelling counts as a local choice. Higher counts make each word narrower. Swipe candidates and Next-word candidates control how many examples the on-device model sees."
        case .pause: text = "How long to hold still before the countdown starts. Increase this if you often pause halfway through a word. Local guesses cycle while Apple is working. Swipe lock delay starts with the first countdown. AI alternatives appear as soon as they arrive."
        case .lockDelay: text = "When the first countdown starts, you have this long to resume drawing by moving beyond the movement tolerance. Choose 0 ms to lock immediately, or increase the delay if you sometimes pause mid-word. The default is 150 ms. Adjust it in 25 ms steps up to 500 ms.\n\nOnce locked, you can cross the letters without changing the swipe. Slide into either suggestion row to pause the countdown and AI updates. Return to the letters to resume. Lift to insert the highlighted word. This setting only applies when Cycle on pause is on."
        case .drift: text = "Before cycling begins, this controls how much movement restarts the pause timer. At 40%, a movement under about two fifths of a key is tolerated. Increase it if small wobbles prevent cycling. Once the swipe locks, movement is ignored."
        case .candidates: text = "This limits scored hints for predicting the next word. While you type a word, Flourish asks Apple’s on-device AI to complete your letters using the sentence. If that adds no choices, it tries once more with just the letters. A new touch cancels pending suggestions."
        case .swipeCandidates: text = "Flourish sends up to this many likely words from its local recognizer to the on-device model. For swipes, each word includes a match score combining finger movement, general and personal frequencies, word pairs and corrections. The strongest match scores 100. A close score gives the sentence more room to decide. More options can help if your word is often far down the list, but they can slow the reply. Only List + swipe path allows Apple to suggest a missing word. If fewer words fit your gesture, Flourish sends the available matches."
        case .context: text = "Choose 0 to 100 words before the cursor for on-device AI. The default is 12. A new empty field starts with no context. For example, “milk in my” may help it choose coffee over code. Longer passages can help with earlier topics but may slow replies. When swipe diagnostics are on, reports can also contain that longer passage. Flourish uses at most 1,200 preceding characters, depending on what the app makes available. Zero passes no preceding text and skips AI next-word predictions. The current partial word still goes to the on-device model for completion. Flourish still uses local word pairs."
        }
        let spec = option.spec
        let picture:Picture?
        switch option {
        case .words: picture = .rows
        case .seconds: picture = .cycle
        case .pause, .lockDelay: picture = .timing
        case .context: picture = .context
        case .candidates, .swipeCandidates: picture = .scores
        case .drift: picture = .drift
        }
        return Guide(spec.title,text+"\n\nDefault "+option.label(spec.initial)+". Range "+option.label(spec.range.lowerBound)+" to "+option.label(spec.range.upperBound)+".", picture:picture)
    }
}

// A fresh ID on every enable keeps an off/on cycle from reviving old reports.
struct DiagnosticSettings:Codable {
    let recordingID:UUID?
    static func file() throws -> URL {
        try KeyboardPreferences.file().deletingLastPathComponent().appending(path:"diagnostics.plist")
    }
    static func read() -> UUID? {
        guard let data = try? Data(contentsOf:file()),
              let settings = try? PropertyListDecoder().decode(Self.self,from:data) else { return nil }
        return settings.recordingID
    }
    static func set(_ on:Bool) throws -> UUID? {
        let url = try file()
        var dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try dir.setResourceValues(values)
        let settings = Self(recordingID:on ? UUID() : nil)
        try PropertyListEncoder().encode(settings).write(to:url,options:[.atomic,.completeFileProtection])
        guard try PropertyListDecoder().decode(Self.self,from:Data(contentsOf:url)).recordingID == settings.recordingID else { throw CocoaError(.fileWriteUnknown) }
        return settings.recordingID
    }
}

extension Guide {
    static let diagnostics = Guide("Swipe diagnostics","""
    Turn this on to investigate a prediction. Reopen Flourish’s keyboard and look for the red REC badge. Try a harmless phrase such as “I take milk with my” and swipe coffee. Avoid private messages, passwords and other sensitive text while recording. The switch applies across apps that use Flourish.

    The report list includes swipes and completed AI requests for tap typing, backspacing and next words. Tap and Next word entries can include partial words, nearby text, local suggestions, the prompt, raw reply, errors and reasons for filtering. Cancelled tap requests are skipped. Each swipe entry shows the full sampled path and a condensed path, even in List mode or with AI off. The full path includes keys crossed in transit. The condensed path estimates intended keys from endpoints, turns and slow spots. A slash shows two nearby alternatives, closest first. Only List + swipe path includes the condensed path in the model prompt. The report also records the preceding context allowed by Previous words (up to 1,200 characters), local candidates in order, the prompt and instructions prepared for Apple’s on-device model, its raw reply, accepted words and rejected words with reasons. It also shows the final suggestion order, the inserted word, any suggestion you tap or undo, AI response time, timeouts, cancellations and reasons AI was skipped. A held selection may differ from the first AI match. A quick swipe keeps its inserted word even if AI later suggests another.

    Diagnostics are off by default. Once enabled, recording continues until you switch it off. The keyboard keeps up to 50 recent reports across apps, even after restarting. Reports use a protected file in private keyboard storage excluded from backups. Only the recording switch and session ID are shared with the Flourish app. Older entries drop off first. In List + swipe path mode the recorded prompt includes the condensed path. Raw finger coordinates and touch timestamps are excluded. A typed prefix may contain just one letter. Nearby text can still include tapped words, names and private information. Pause learning disables swipe recording. No network, iCloud or Full Access is needed.

    Tap ••• → Swipe reports on the keyboard in any app that uses Flourish. Browse one swipe at a time. Before AI compares non-AI predictions with the words sent to on-device AI. AI processing shows the reply and any discarded predictions. Result shows the final suggestions and your selection. Scroll to Technical details for the instructions and prompt when AI was requested. Clear removes all reports in that keyboard session without erasing learned words or stopping recording. Turning off diagnostics or pausing learning clears the file when the keyboard next reads settings.

    For a clipboard copy, open Debug → Swipe report editor in the Flourish app. Tap the empty editor and use Flourish’s ••• menu. You can insert several reports, edit them, then tap Copy report or Share. Copy is local to this device and expires after 10 minutes. The editor clears when you leave that screen.

    To share, open a trusted text field, review a report and tap Insert report, then confirm. This inserts that one report, including its context and AI reply, into the active field. That app can read it immediately. Nothing is sent automatically. Remove sensitive details before sending. Clearing reports does not remove copies you inserted elsewhere.
    """, picture:.reports)
}
