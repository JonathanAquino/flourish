import CoreGraphics
import Foundation

@MainActor final class Mock: Document {
    var beforeCursor = ""
    var afterCursor = ""
    var documentID = UUID()
    var selected = false
    var selectedText: String?
    var allowsWordSpacing = true
    var delayInsert = false
    var pending = ""
    func insert(_ text:String) {
        if delayInsert { pending += text } else { beforeCursor += text }
    }
    func flushInsert() { beforeCursor += pending; pending = "" }
    func delete() { if !beforeCursor.isEmpty { beforeCursor.removeLast() } }
    func nextKeyboard() {}
}

@main struct Suite {
    @MainActor static func testRevisit(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        precondition(k.history.value(.recall) == 10)
        k.modelRunner = { _,matches,_,_,_ in (matches[6].word,"") }
        k.tapRunner = { _,_,_,_ in ("","") }
        for c in "very " { k.type(String(c)) }
        k.swipe(Recognizer.path("good"))
        try await Task.sleep(for:.milliseconds(140))
        let top = k.topItems, second = k.secondItems
        precondition(!second.isEmpty && top.first?.candidate == "good")
        k.swipe(Recognizer.path("day"))
        k.type("x")
        while d.beforeCursor.count > "very good".count { k.erase() }
        k.refresh()
        precondition(k.topItems == top && k.secondItems == second && k.history.counts["good"] == 1)
        let other = second[0]
        k.selectBarItem(other)
        precondition(d.beforeCursor == "very "+other.label+" ")
        precondition(k.history.counts["good"] == nil && k.history.counts[other.candidate!] == 1)
        precondition(k.history.pairs["very good"] == nil && k.history.pairs["very "+other.candidate!] == 1)
        k.erase()
        precondition(k.topItems == top && k.secondItems == second)
        k.erase()
        precondition(k.topItems != top)
        k.close()
        k.toggleModel()
        func pick() -> [KeyboardSession.BarItem] {
            k.type("g")
            let rows = k.topItems + k.secondItems
            precondition(!k.secondItems.isEmpty)
            k.selectBarItem(rows.first { $0.candidate == "good" }!)
            return rows
        }
        d.beforeCursor = "very "
        let original = pick()
        k.type("g")
        k.type("o")
        let later = k.topItems + k.secondItems
        k.selectBarItem(later.first { $0.candidate == "good" }!)
        k.erase()
        precondition(k.topItems + k.secondItems == later)
        k.eraseWord()
        k.erase()
        precondition(k.topItems + k.secondItems == original)
        k.close()
        d.beforeCursor = "very "
        k.adjust(.recall,by:-9)
        let oldest = pick()
        _ = pick()
        k.eraseWord()
        k.erase()
        precondition(k.topItems + k.secondItems != oldest && k.topItems.first?.label == "good")
        k.adjust(.recall,by:-1)
        d.beforeCursor = "very "
        _ = pick()
        k.erase()
        precondition(k.topItems.first?.label == "good")
        k.adjust(.recall,by:100)
        precondition(k.history.value(.recall) == 50)
        d.beforeCursor = "very "
        _ = pick()
        d.documentID = UUID()
        k.refresh()
        k.erase()
        precondition(k.topItems.first?.label == "good")

        var prefs = KeyboardPreferences()
        prefs.theme = Palette.customID
        prefs.customColours = Palette.all[9].colours
        prefs.numbers["recall"] = 17
        let restored = try JSONDecoder().decode(KeyboardPreferences.self,from:JSONEncoder().encode(prefs))
        var h = History()
        h.use(restored)
        let exported = h.preferences(digits:true,next:false,undo:false)
        precondition(exported.palette.name == "Custom" && exported.palette.colours == Palette.all[9].colours)
        precondition(exported.value(.recall) == 17)
        precondition(prefs.immediateSettings(includeTheme:true).palette.colours == prefs.customColours)
        prefs.theme = 3
        precondition(prefs.palette.id == 3 && prefs.customColours == Palette.all[9].colours)
    }

    @MainActor static func testSwipeBoundary(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        precondition(!k.nextWordMode && KeyboardPreferences(nextWordMode:true).predictAfterSwipe)
        var contexts = [String]()
        k.tapRunner = { context,prefix,_,_ in
            precondition(prefix.isEmpty)
            contexts.append(context)
            return ("sunshine, tomorrow","")
        }
        k.modelRunner = { _,matches,_,_,_ in (matches[6].word,"") }
        for separator in [" ",":",",",".",";","?","!"] {
            d.beforeCursor = "very "
            let n = contexts.count
            k.swipe(Recognizer.path("good"))
            let inserted = d.beforeCursor
            k.refresh()
            try await Task.sleep(for:.milliseconds(110))
            precondition(!k.aiItems.isEmpty && contexts.count == n && d.beforeCursor == inserted)
            k.type(separator)
            try await Task.sleep(for:.milliseconds(110))
            let expected = String(inserted.dropLast()) + separator
            precondition(d.beforeCursor == expected && contexts.count == n+1)
            precondition(contexts.last == expected.trimmingCharacters(in:.whitespaces))
            k.close()
        }
        d.beforeCursor = "very "
        k.swipe(Recognizer.path("good"))
        try await Task.sleep(for:.milliseconds(110))
        let replacement = k.aiItems[0]
        k.selectBarItem(replacement)
        precondition(d.beforeCursor == "very " + replacement.label + " ")
        k.close()
        print("Swipe corrections on lift, single space, punctuation and next-word handoff passed")
    }

    @MainActor static func testNextWordMode(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        let path = Recognizer.path("good")
        k.nextWordMode = true
        var swipes = 0
        var contexts = [String]()
        k.modelRunner = { _,words,_,_,_ in
            swipes += 1
            return (words[6].word,"")
        }
        k.tapRunner = { context,prefix,_,_ in
            if !prefix.isEmpty { return ("coexample, cexample","") }
            contexts.append(context)
            return ("morning, sunshine, Vancouver","")
        }
        k.swipe(path)
        let corrections = k.localItems
        try await Task.sleep(for:.milliseconds(120))
        precondition(d.beforeCursor == "Good " && contexts == ["Good"] && swipes == 0)
        precondition(k.localItems == corrections && k.aiItems.first?.label == "morning")
        k.selectBarItem(k.aiItems[0])
        precondition(d.beforeCursor == "Good morning " && k.history.pickTotals.ai == 1)
        try await Task.sleep(for:.milliseconds(100))
        precondition(contexts.last == "Good morning")
        k.type("c")
        k.type("o")
        try await Task.sleep(for:.milliseconds(100))
        precondition(k.localItems.first?.label == "co" && k.aiItems.map(\.label) == ["coexample"])
        k.erase()
        try await Task.sleep(for:.milliseconds(100))
        precondition(k.localItems.first?.label == "c" && k.aiItems.map(\.label) == ["coexample","cexample"])
        precondition(contexts.count == 2)
        k.erase()
        try await Task.sleep(for:.milliseconds(100))
        precondition(contexts.count == 3 && !k.aiItems.isEmpty)
        k.close()
        d.beforeCursor = "very "
        k.adjust(.pause,by:-99)
        k.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(140))
        precondition(swipes == 0 && k.showsNumberRow)
        try await Task.sleep(for:.milliseconds(330))
        precondition(swipes == 1 && !k.liveAlternatives.isEmpty)
        k.swipe(path)
        try await Task.sleep(for:.milliseconds(120))
        precondition(k.aiItems.first?.label == "morning" && k.localItems.first?.label == "good")
        k.selectBarItem(k.localItems[1])
        precondition(!d.beforeCursor.contains("morning") && d.beforeCursor != "very good ")
        k.close()
        d.beforeCursor = "very "
        k.swipe(path)
        k.eraseWord()
        try await Task.sleep(for:.milliseconds(120))
        precondition(d.beforeCursor == "very " && contexts.last == "very")
        k.close()
        for end in [" ",":",",",";","!","?","."] {
            d.beforeCursor = ""
            for c in "hello" { k.type(String(c)) }
            let requests = contexts.count
            k.type(end)
            try await Task.sleep(for:.milliseconds(100))
            precondition(contexts.count == requests+1 && contexts.last == (end == " " ? "hello" : "hello"+end))
            let suggestion = k.aiItems.first { $0.candidate == "sunshine" }!
            k.selectBarItem(suggestion)
            let gap = end == " " ? "" : " "
            precondition(d.beforeCursor == "hello"+end+gap+suggestion.label+" ")
            k.close()
        }
        d.beforeCursor = "very "
        k.swipe(path)
        // The earlier correction can change which word wins this swipe.
        let withColon = String(d.beforeCursor.dropLast()) + ":"
        k.type(":")
        try await Task.sleep(for:.milliseconds(120))
        precondition(d.beforeCursor == withColon && contexts.last == withColon)
        k.close()
        print("Tap AI completions, held AI, swipe correction, append, punctuation, backspace and undo passed")
    }

    @MainActor static func testTypos(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        for typo in ["limots","limtis","limts","limiits"] {
            precondition(TapPrompt.matches("limits, oceans, lim000",prefix:typo,count:6) == ["limits"])
            precondition(engine.predictions(prefix:typo,previous:"those",history:History()).contains("limits"))
        }
        precondition(TapPrompt.matches("cat",prefix:"cot",count:6).isEmpty)
        var hidden = History()
        hidden.setHidden("limits",true)
        precondition(!engine.predictions(prefix:"limots",previous:"those",history:hidden).contains("limits"))
        d.beforeCursor = "No just sync those "
        k.tapRunner = { _,_,_,_ in ("limits","") }
        for c in "limots" { k.type(String(c)) }
        precondition(k.localItems.first?.label == "limots" && k.localItems[1].label == "limits")
        try await Task.sleep(for:.milliseconds(130))
        precondition(d.beforeCursor == "No just sync those limots")
        k.selectBarItem(k.localItems[1])
        precondition(d.beforeCursor == "No just sync those limits " && k.history.counts["limots"] == nil)
        k.close()
        let ai = KeyboardSession(document:d,store:.playground,model:Recognizer("hello 10"))
        ai.tapRunner = { _,_,_,_ in ("limits","") }
        d.beforeCursor = "those limots"
        ai.refresh()
        try await Task.sleep(for:.milliseconds(120))
        precondition(ai.aiItems.first?.label == "limits")
        ai.selectBarItem(ai.aiItems[0])
        precondition(d.beforeCursor == "those limits ")
        ai.close()
        print("Typo corrections, exact text, local fallback, AI-only replacement and hidden words passed")
    }

    @MainActor static func testNumbers(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        var calls = 0
        k.tapRunner = { _,_,_,_ in calls += 1; return ("today","") }
        d.beforeCursor = "Pay "
        k.refresh()
        precondition(!k.barItems.isEmpty)
        for c in "1,234.50" {
            k.type(String(c))
            precondition(k.barItems.isEmpty && k.showsNumberRow)
            k.refresh()
            precondition(k.barItems.isEmpty && k.showsNumberRow)
        }
        precondition(d.beforeCursor == "Pay 1,234.50")
        k.erase()
        precondition(k.barItems.isEmpty)
        for value in ["At 12:", "On 2026-12-","Call 604-", "Total ٣"] {
            d.beforeCursor = value
            k.refresh()
            precondition(k.barItems.isEmpty && k.showsNumberRow)
        }
        d.beforeCursor = "Pay "
        d.afterCursor = "23"
        k.refresh()
        precondition(k.barItems.isEmpty)
        d.afterCursor = ""
        d.delayInsert = true
        k.type("1")
        precondition(k.barItems.isEmpty)
        d.flushInsert()
        k.refresh()
        try await Task.sleep(for:.milliseconds(120))
        precondition(k.barItems.isEmpty && k.showsNumberRow && calls == 0)
        d.delayInsert = false
        k.type(" ")
        precondition(!k.localItems.isEmpty)
        k.type("c")
        precondition(k.localItems.first?.label == "c")
        k.close()
        print("Numeric input suppresses local and AI suggestions until the next word")
    }

    @MainActor static func testLongContext(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        var contexts = [String]()
        k.tapRunner = { text,_,_,_ in contexts.append(text); return ("cuttlefish","") }
        k.modelRunner = { text,_,_,_,_ in contexts.append(text); return ("","") }
        let words = (1...110).map { "number"+String($0) }
        let expected = words.suffix(100).joined(separator:" ")
        d.beforeCursor = words.joined(separator:" ")+" "
        precondition(k.history.value(.context) == 12 && expected.count > 480)
        k.adjust(.context,by:150)
        precondition(k.history.value(.context) == 100)
        k.type("c")
        try await Task.sleep(for:.milliseconds(90))
        precondition(contexts == [expected])
        k.close()
        d.beforeCursor.removeLast()
        k.swipe(Recognizer.path("good"))
        try await Task.sleep(for:.milliseconds(90))
        precondition(contexts == [expected,expected])
        d.documentID = UUID()
        d.beforeCursor = ""
        k.refresh()
        precondition(k.showingStarters)
        k.type("b")
        try await Task.sleep(for:.milliseconds(90))
        precondition(contexts == [expected,expected,""])
        k.close()
        print("100-word contexts, tap and swipe, and new field isolation passed")
    }
    @MainActor static func testAIProgress(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        k.refresh()
        precondition(k.aiProgress == .idle)
        k.tapRunner = { _,_,_,_ in ("","Model guardrail triggered") }
        k.type("c")
        precondition(k.aiProgress == .waiting)
        try await Task.sleep(for:.milliseconds(75))
        precondition(k.aiProgress.label == "Model guardrail triggered")
        k.tapRunner = { _,_,_,_ in ("","Empty model reply") }
        k.type("o")
        try await Task.sleep(for:.milliseconds(75))
        precondition(k.aiProgress.label == "AI returned no words")
        k.tapRunner = { _,_,_,_ in ("cof","") }
        k.type("f")
        try await Task.sleep(for:.milliseconds(75))
        precondition(k.aiProgress.label == "AI suggestions already shown above")
        k.close()
        d.beforeCursor = "very "
        k.modelRunner = { _,_,_,_,_ in ("123","") }
        k.swipe(Recognizer.path("good"))
        precondition(k.aiProgress == .waiting)
        try await Task.sleep(for:.milliseconds(75))
        precondition(k.aiProgress.label == "No matching AI suggestions")
        k.close()
        k.swipe(Recognizer.path("good"))
        k.touchBegan()
        try await Task.sleep(for:.milliseconds(75))
        precondition(k.aiProgress == .idle)
        k.close()
        k.nextWordMode = true
        k.tapRunner = { _,_,_,_ in ("","Model timed out") }
        k.swipe(Recognizer.path("good"))
        try await Task.sleep(for:.milliseconds(75))
        precondition(k.aiProgress.label == "Model timed out")
        k.close()
        print("AI row feedback for waiting, errors, no words, duplicates, no matches and cancellation passed")
    }
    @MainActor static func testCompactAndDelete(_ engine:Recognizer,_ file:URL) throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        d.beforeCursor = "very "
        let path = Recognizer.path("good")
        k.swipe(path)
        k.releaseDelete(.zero,moved:false)
        precondition(d.beforeCursor == "very good")
        k.erase()
        precondition(d.beforeCursor == "very goo")
        let original = k.topItems
        k.gear()
        k.minimize()
        k.refresh()
        precondition(k.mode == .minimized && k.boardHeight(wide:false) == 44 && k.boardHeight(wide:true) == 44)
        k.maximize()
        precondition(k.mode == .typing && k.topItems == original && d.beforeCursor == "very goo")
        k.gear()
        k.minimize()
        k.close()
        precondition(k.mode == .typing && k.boardHeight(wide:false) == 308)
        var prefs = KeyboardPreferences()
        precondition(!prefs.tapUndoesSwipe)
        prefs.tapUndoesSwipe = true
        let saved = try PropertyListDecoder().decode(KeyboardPreferences.self,from:PropertyListEncoder().encode(prefs))
        k.tapUndoesSwipe = saved.tapUndoesSwipe
        d.beforeCursor = "very "
        k.swipe(path)
        k.releaseDelete(.zero,moved:false)
        precondition(d.beforeCursor == "very ")
        prefs.resetSwipes()
        precondition(!prefs.tapUndoesSwipe)
        k.resetSwipeSettings()
        k.swipe(path)
        k.releaseDelete(CGSize(width:-70,height:0),moved:true)
        precondition(d.beforeCursor == "very " && !k.tapUndoesSwipe)
        print("Compact bar, restore, default character delete, opt-in tap undo and swipe delete passed")
    }
    @MainActor static func testBackup(_ engine:Recognizer,_ file:URL) throws {
        let dir = file.deletingLastPathComponent().appendingPathComponent("transfer")
        let probe = dir.appendingPathComponent("pending.json")
        let source = LocalStore(file:dir.appendingPathComponent("source"))
        let target = LocalStore(file:dir.appendingPathComponent("target"))
        var h = History()
        h.themeID = 3
        h.shortcut = "👀"
        h.record("hello",after:"")
        h.record("world",after:"hello")
        h.recordPick("world",ai:true)
        h.setHidden("limots",true)
        precondition(h.add("Nathan’s"))
        h.accept("path",after:"world",trace:Recognizer.path("path"),rejected:"pat")
        for i in 0..<9000 { h.record("example\(i)",after:"hello") }
        try source.save(h)
        let d = Mock()
        let k = KeyboardSession(document:d,store:source,model:engine)
        func fails(_ f:() throws -> Void) {
            do { try f(); preconditionFailure("Should have rejected backup") } catch {}
        }
        k.confettiWords = "Celebration, yay"
        let export = { try k.exportBackup(into:d.documentID) }
        fails(export)
        k.mode = .backup
        fails { try k.exportBackup(into:UUID()) }
        d.selected = true
        fails(export)
        d.selected = false
        d.beforeCursor = "other"
        fails(export)
        d.beforeCursor = ""
        try export()
        let text = d.beforeCursor
        precondition(text.hasPrefix(#"{"format":"Topbox","#))
        precondition(text.utf8.count > 100_000 && !text.contains("reports"))
        _ = try JSONSerialization.jsonObject(with:Data(text.utf8))
        let lines = text.split(separator:"\n")
        let longest = lines.map { $0.utf8.count }.max() ?? 0
        precondition(lines.count > 9000 && longest < 256)
        let item = try TopboxBackup.preview(text+"\n")
        let windows = try TopboxBackup.preview(text.replacingOccurrences(of:"\n",with:"\r\n"))
        precondition(windows.hash == item.hash)
        let unsupported = text.replacingOccurrences(of:"Topbox",with:"Other")
        fails { _ = try TopboxBackup.preview(unsupported) }
        print("Notes export passed for \(lines.count) lines, longest \(longest) bytes, plus CRLF and unknown format rejection")
        let compressed = try BackupFile.compress(text)
        precondition(compressed.starts(with:[0x1f,0x8b]) && compressed.count < text.utf8.count)
        let gzip = dir.appendingPathComponent("Topbox.json.gz")
        try compressed.write(to:gzip)
        let unpacked = try BackupFile.read(gzip)
        let plain = try BackupFile.decode(Data(text.utf8))
        precondition(unpacked == text && plain == text)
        var corrupt = compressed
        corrupt[corrupt.count - 8] ^= 1
        for invalid in [Data(compressed.dropLast()),corrupt,compressed + compressed,Data([0x1f,0x8b])] {
            fails { _ = try BackupFile.decode(invalid) }
        }
        print("Gzip file round trip passed for \(compressed.count) bytes")
        let settings = item.backup.settings
        precondition(settings.confettiList == "Celebration, yay")
        try settings.save(to:dir.appendingPathComponent("prefs"))
        let saved = try KeyboardPreferences.load(from:dir.appendingPathComponent("prefs"))
        precondition(saved == settings && saved?.theme == 3 && saved?.shortcut == "👀")
        let importedPrefs = dir.appendingPathComponent("imported-prefs")
        fails { _ = try TopboxBackup.importFile(gzip,pending:probe,preferences:gzip.appendingPathComponent("invalid")) }
        precondition(!FileManager.default.fileExists(atPath:probe.path))
        let imported = try TopboxBackup.importFile(gzip,pending:probe,preferences:importedPrefs)
        let restoredPrefs = try KeyboardPreferences.load(from:importedPrefs)
        precondition(imported.hash == item.hash && restoredPrefs?.theme == 3 && restoredPrefs?.shortcut == "👀")
        for bad in [String(text.prefix(500)),text.replacingOccurrences(of:"hello",with:"jello"),
                    text.replacingOccurrences(of:"\"version\":1",with:"\"version\":2")] {
            fails { try TopboxBackup.stage(bad,expected:item.hash,at:probe) }
        }
        var original = History()
        original.record("previous",after:"")
        original.use(KeyboardPreferences(theme:2,learningLimits:["words":1000]))
        try target.save(original)
        let other = KeyboardSession(document:d,store:target,model:engine)
        other.mode = .backup
        fails { try other.restoreBackup(from:probe,expected:item.hash) }
        let untouched = try target.load()
        precondition(untouched.counts == original.counts)
        original.use(KeyboardPreferences(theme:2))
        try target.save(original)
        let receiver = KeyboardSession(document:d,store:target,model:engine)
        receiver.mode = .backup
        fails { try receiver.restoreBackup(from:probe,expected:"stale") }
        try receiver.restoreBackup(from:probe,expected:item.hash)
        let result = try target.load()
        precondition(result.counts == h.counts && result.pairs == h.pairs && result.hidden == h.hidden &&
            result.names == h.names && result.picks == h.picks && result.shapes == h.shapes &&
            result.rejections == h.rejections && result.offset == h.offset && result.recent == h.recent &&
            result.recentAdditions == h.recentAdditions && result.themeID == 2)
        fails { try TopboxBackup.deleteExport(gzip,expected:"changed") }
        precondition(FileManager.default.fileExists(atPath:gzip.path))
        try TopboxBackup.clear(probe)
        precondition(FileManager.default.fileExists(atPath:gzip.path))
        try TopboxBackup.stage(unpacked,expected:item.hash,at:probe)
        try TopboxBackup.deleteExport(gzip,expected:item.hash)
        precondition(!FileManager.default.fileExists(atPath:gzip.path))
        let stillPending = try TopboxBackup.read(probe)
        precondition(stillPending.hash == item.hash)
        try TopboxBackup.clear(probe)
        try TopboxBackup.clear(probe)
        fails { try receiver.restoreBackup(from:probe,expected:item.hash) }
        print("Backup round trip passed for \(text.utf8.count) bytes, including corruption and restore guards")
    }
    @MainActor static func testStarters(_ engine:Recognizer,_ file:URL) throws {
        let d = Mock()
        let store = LocalStore(file:file)
        var h = History()
        precondition(Recognizer.rankedStarters(h) == Recognizer.starters && Set(Recognizer.starters).count == 20)
        h.record("why",after:"")
        h.record("how",after:"")
        h.record("why",after:"")
        try store.save(h)
        let k = KeyboardSession(document:d,store:store,model:engine)
        k.refresh()
        precondition(k.showingStarters && k.topItems.prefix(3).map(\.label) == ["Why","How","The"])
        let first = k.topItems, second = k.secondItems
        k.gear()
        precondition(k.mode == .settings && k.choices.isEmpty)
        k.gear()
        precondition(k.showingStarters && k.topItems == first && k.secondItems == second)
        d.beforeCursor = "hel"
        k.refresh()
        let completions = k.topItems
        k.gear()
        k.mode = .frequencies
        k.gear()
        precondition(!completions.isEmpty && k.topItems == completions && d.beforeCursor == "hel")
        d.beforeCursor = ""
        k.refresh()
        try testBackup(engine,file)
        print("Done restores starters and completions without a host callback")
        for n in 2...10 {
            k.adjust(.words,by:n-k.history.slots)
            let visible = Array(k.topItems.prefix(n)) + k.secondItems
            precondition(visible.count == 2*n && visible == Array(k.localItems.prefix(2*n)))
            precondition(k.aiItems.isEmpty && k.topItems.count == n && k.secondItems.count == n && Set(visible).count == 2*n)
        }
        k.toggleModel()
        precondition(k.topItems.count == 10 && k.secondItems.count == 10 && k.showsLocalSecondRow)
        k.toggleModel()
        let removed = k.secondItems.last!
        k.requestForget(removed)
        k.confirmForget()
        precondition(!k.barItems.contains(removed) && k.secondItems.count == 9)
        let item = k.secondItems[0]
        k.selectBarItem(item)
        precondition(d.beforeCursor == item.label+" " && !k.showingStarters && k.history.counts[item.candidate!] == 1)
        k.close()
        print("Personal starters, 2–10 slots, both rows, no AI attribution, hiding and selection passed")
    }
    @MainActor static func testEmoji(_ engine:Recognizer,_ file:URL) {
        let d = Mock()
        d.beforeCursor = "keep "
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        let index = EmojiIndex.shared
        precondition(index.licence.hasPrefix("UNICODE LICENSE V3"))
        precondition(index.licence.contains("Unicode, Inc.") && index.licence.hasSuffix("authorization of the copyright holder."))
        precondition(!index.licence.contains("😀"))
        precondition(Array(index.results("").prefix(7)) == ["😂","❤️","😊","👍","🙏","👀","👎"])
        for (q,icon) in [("eyes","👀"),("thumbs down","👎"),("coffee","☕"),("Canada","🇨🇦"),("thumbs up","👍"),("love","❤️"),("lol","😂")] {
            precondition(index.results(q).prefix(10).contains(icon))
        }
        var h = History()
        h.use(KeyboardPreferences(shortcut:";"))
        precondition(!h.opensEmoji)
        h.use(KeyboardPreferences(emojiKey:true,shortcut:";"))
        precondition(h.opensEmoji && h.shortcutLabel == ";")
        k.shortcutKey(held:false)
        k.erase()
        k.eraseWord()
        k.type("c")
        k.type("a")
        k.type("x")
        k.erase()
        k.refresh()
        precondition(k.emojiQuery == "ca" && d.beforeCursor == "keep ")
        k.type("t")
        k.type(" ")
        k.type("d")
        k.eraseWord()
        precondition(k.emojiQuery == "cat")
        k.clearEmoji()
        k.swipe(Recognizer.path("good"))
        precondition(k.emojiQuery?.isEmpty == false && k.reports.isEmpty && k.history.counts.isEmpty)
        k.endEmoji()
        precondition(k.emojiQuery == nil && d.beforeCursor == "keep ")
        k.shortcutKey(held:false)
        for c in "coffee" { k.type(String(c)) }
        k.type("\n")
        precondition(d.beforeCursor == "keep ☕" && k.emojiQuery == nil)
        k.shortcutKey(held:true)
        precondition(d.beforeCursor == "keep ☕,")
        k.shortcutKey(held:false)
        d.documentID = UUID()
        k.endEmoji("😂")
        precondition(d.beforeCursor == "keep ☕,")
        k.close()
        print("Emoji search, swipe, cancellation, shortcut, field changes and insertion passed")
    }
    @MainActor static func testSteering(_ engine:Recognizer,_ file:URL) async throws {
        for gap in [0,44] {
            let frames:[SwipeRegion:CGRect] = [
                .grid:CGRect(x:0,y:88+gap,width:390,height:132),
                .localRow:CGRect(x:0,y:0,width:390,height:44),
                .aiRow:CGRect(x:0,y:44,width:390,height:44),
                .word(0):CGRect(x:32,y:0,width:179,height:44),
                .word(1):CGRect(x:211,y:0,width:179,height:44),
                .word(2):CGRect(x:28,y:44,width:325,height:44),
                .cancel:CGRect(x:353,y:44,width:37,height:44)]
            func hit(_ x:Int,_ y:Int) -> SwipeRegion? {
                SwipeRegion.hit(CGPoint(x:x,y:y-88-gap),frames:frames)
            }
            precondition(hit(10,10) == .localRow && hit(275,30) == .word(1))
            precondition(hit(17,64) == .aiRow && hit(250,64) == .word(2))
            precondition(hit(378,64) == .cancel && hit(90,120+gap) == .grid)
            if gap > 0 { precondition(hit(170,103) == nil) }
        }
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        d.beforeCursor = "very "
        let path = Recognizer.path("good")
        k.adjust(.words,by:-99)
        k.adjust(.pause,by:-99)
        k.adjust(.seconds,by:-99)
        k.adjust(.lockDelay,by:-99)
        var reply = false
        k.modelRunner = { _,words,_,_,_ in
            while !reply && !Task.isCancelled { try? await Task.sleep(for:.milliseconds(10)) }
            return (words[2...3].map(\.word).joined(separator:","),"")
        }
        func start() async throws {
            k.previewSwipe(path)
            k.steerSwipe(.word(1))
            precondition(!k.steeringSwipe)
            let deadline = ContinuousClock.now.advanced(by:.seconds(3))
            while !k.swipeLocked && ContinuousClock.now < deadline {
                try await Task.sleep(for:.milliseconds(10))
            }
            precondition(k.swipeLocked && k.scanIndex == 0)
        }
        try await start()
        k.steerSwipe(.aiRow)
        k.steerSwipe(.word(1))
        let before = k.liveGuesses
        reply = true
        try await Task.sleep(for:.milliseconds(710))
        precondition(k.steeringSwipe && k.scanIndex == 1 && k.liveGuesses == before && !k.scanUsesModel)
        k.steerSwipe(.grid)
        precondition(!k.steeringSwipe && k.scanIndex == 0 && k.liveAlternatives.count == 2)
        try await Task.sleep(for:.milliseconds(580))
        precondition(k.scanIndex == 1)
        k.steerSwipe(.cancel)
        precondition(k.cancelHighlighted)
        k.steerSwipe(.word(2))
        let ai = k.liveAlternatives[0]
        k.swipe(path)
        precondition(k.heldChoice == ai && d.beforeCursor == "very "+ai+" " && !k.steeringSwipe)
        k.eraseWord()
        try await start()
        k.steerSwipe(.cancel)
        k.swipe(path)
        precondition(d.beforeCursor == "very " && !k.steeringSwipe && !k.swipeLocked)
        k.toggleModel()
        try await start()
        precondition(!k.showsAIRow && k.showsLocalSecondRow && k.liveSecondWords.count == 2)
        let local = k.liveSecondWords[0]
        k.steerSwipe(.word(2))
        k.swipe(path)
        precondition(k.heldChoice == local && d.beforeCursor == "very "+local+" ")
        k.close()
        print("Locked steering, row geometry, delayed AI, resume, cancel and local-only selection passed")
    }

    @MainActor static func testLocalPhone(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine,modelSupported:false)
        k.tapRunner = { _,_,_,_ in fatalError("Tap AI on local phone") }
        k.modelRunner = { _,_,_,_,_ in fatalError("Swipe AI on local phone") }
        k.refresh()
        precondition(k.history.useModel != false && !k.showsAIRow && k.showsLocalSecondRow && k.secondItems.count == k.history.slots)
        precondition(k.topItems.count == k.history.slots && k.boardHeight(wide:false) == 308)
        k.numberRowEnabled = false
        precondition(k.typingRows == 6 && k.boardHeight(wide:true) == 222)
        k.toggleSymbols()
        precondition(k.showsNumberRow && k.typingRows == 6 && !k.showsAIRow)
        k.toggleSymbols()
        k.adjust(.words,by:99)
        k.adjust(.candidates,by:-100)
        k.adjust(.swipeCandidates,by:-100)
        d.beforeCursor = "very g"
        k.refresh()
        precondition(k.topItems.count == 10 && k.secondItems.count == 10)
        k.adjust(.words,by:-99)
        d.beforeCursor = "very go"
        k.refresh()
        precondition(k.secondItems.count == 2 && k.secondItems.allSatisfy { !$0.isAI })
        precondition(Set((k.topItems + k.secondItems).map(\.label)).count == 4)
        precondition(k.topItems.contains { $0.label.lowercased() == "good" })
        d.beforeCursor = "very "
        k.refresh()
        k.adjust(.pause,by:-99)
        k.adjust(.lockDelay,by:-99)
        let path = Recognizer.path("good")
        k.previewSwipe(path)
        let limit = ContinuousClock.now.advanced(by:.seconds(3))
        while !k.swipeLocked && ContinuousClock.now < limit { try await Task.sleep(for:.milliseconds(10)) }
        precondition(k.showsSwipeCancel && !k.showsAIRow && !k.liveGuesses.isEmpty)
        precondition(k.liveTopCount == 2 && k.liveSecondWords.count == 2 && k.liveAlternatives.isEmpty)
        k.steerSwipe(.word(2))
        precondition(k.scanIndex == 2 && k.liveGuesses[2] == k.liveSecondWords[0])
        k.steerSwipe(.cancel)
        precondition(k.cancelHighlighted)
        k.swipe(path)
        precondition(d.beforeCursor == "very " && !k.showsSwipeCancel)
        k.swipe(path)
        try await Task.sleep(for:.milliseconds(250))
        precondition(d.beforeCursor == "very good " && !k.topItems.isEmpty && k.secondItems.count == 2)
        let correction = k.secondItems[0]
        k.selectBarItem(correction)
        precondition(d.beforeCursor == "very "+correction.label+" ")
        k.close()
        print("Local phone starters, layout, typing, swipe cancellation and corrections passed")
    }

    @MainActor static func testCancel(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        d.beforeCursor = "very "
        let path = Recognizer.path("good")
        k.adjust(.words,by:-4)
        k.adjust(.pause,by:-99)
        k.adjust(.seconds,by:-99)
        var releaseReply = false
        k.modelRunner = { _,words,_,_,_ in
            while !releaseReply && !Task.isCancelled { try? await Task.sleep(for:.milliseconds(10)) }
            return (words[2...3].map(\.word).joined(separator:","),"")
        }
        k.previewSwipe(path)
        precondition(!k.showsSwipeCancel)
        let deadline = ContinuousClock.now.advanced(by:.seconds(4))
        while !k.cancelHighlighted && ContinuousClock.now < deadline {
            try await Task.sleep(for:.milliseconds(10))
        }
        precondition(k.showsSwipeCancel && k.cancelHighlighted && k.liveGuesses.count == 2)
        releaseReply = true
        try await Task.sleep(for:.milliseconds(120))
        precondition(k.cancelHighlighted && k.liveAlternatives.count == 2)
        k.swipe(path)
        precondition(!k.showsSwipeCancel && k.scanIndex == nil && k.liveGuesses.isEmpty)
        precondition(d.beforeCursor == "very " && k.history.counts.isEmpty && k.history.pickTotals.total == 0)
        k.swipe(path)
        precondition(d.beforeCursor == "very good ")
        k.close()
    }

    @MainActor static func testSplit(_ engine:Recognizer,_ file:URL) async throws {
        for n in 2...10 {
            let request = "Requested word count: \(2*n)"
            precondition(SwipePrompt.make("hello",[],n).contains(request))
            precondition(TapPrompt.make(context:"hello",prefix:"",hints:TapHints(),count:n).contains(request))
        }
        let pool = ["one","two","three","four","five","six","seven","eight","nine","ten","eleven","twelve"]
        let raw = pool.joined(separator:", ")
        let accepted = SwipePicks.check(raw,candidates:pool,trace:Recognizer.path("one"),history:History()).accepted
        for picks in [accepted,TapPrompt.matches(raw,prefix:"",count:History.aiBudget(6))] {
            precondition(SuggestionSplit(local:pool,ai:picks,slots:6).alternatives == Array(pool.suffix(6)))
        }
        print("Double AI request, visible row limit and duplicate filtering passed")
        let local = ["a","b","c","d","e","f","g","h","i","j"]
        precondition(SwipePrompt.make("word",scored(local),6).contains("Already visible: a, b, c, d, e, f."))
        precondition(!SwipePrompt.make("word",scored(local),6,sample:true).contains("Already visible:"))
        for n in 2...10 {
            let split = SuggestionSplit(local:local,ai:["a","b","c","j","i","h","g","f","x","x"],slots:n)
            precondition(split.words.prefix(n) == local.prefix(n))
            precondition(split.alternatives.count <= n && split.pick == split.words[n])
            precondition(Set(split.alternatives).isDisjoint(with:local.prefix(n)))
            precondition(Set(split.words).count == split.words.count)
        }
        let mixed = SuggestionSplit(local:local,ai:["a","b","x","x","j","y"],slots:6)
        precondition(mixed.alternatives == ["x","j","y"] && mixed.pick == "x")
        let duplicate = SuggestionSplit(local:local,ai:["b","a","c"],slots:6)
        precondition(duplicate.pick == nil && duplicate.words == local)
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        let path = Recognizer.path("good")
        k.modelRunner = { _,words,_,_,_ in (words[6..<12].map(\.word).joined(separator:","),"") }
        d.beforeCursor = "very "
        k.swipe(path)
        let first = k.choices.prefix(6)
        precondition(k.showsNumberRow)
        try await Task.sleep(for:.milliseconds(100))
        precondition(k.localItems.prefix(6).compactMap(\.candidate) == Array(first))
        precondition(k.aiItems.count == 6 && k.showsNumberRow && k.showsAIRow && d.beforeCursor == "very good ")
        precondition(Set(k.localItems.compactMap(\.candidate)).isDisjoint(with:k.alternatives))
        precondition(k.typingRows == 7 && k.boardHeight(wide:false) == 308)
        k.numberRowEnabled = false
        precondition(!k.showsNumberRow && k.showsAIRow && k.typingRows == 6 && k.boardHeight(wide:false) == 264)
        k.toggleSymbols()
        precondition(k.showsNumberRow && !k.showsAIRow && k.typingRows == 6)
        k.switchSymbols()
        precondition(k.showsNumberRow)
        k.toggleSymbols()
        precondition(!k.showsNumberRow && k.showsAIRow && k.boardHeight(wide:true) == 222)
        k.numberRowEnabled = true
        precondition(k.showsNumberRow && k.showsAIRow)
        k.eraseWord()
        k.tapRunner = { _,_,_,_ in ("co, coffee, coexample, comore, colast","") }
        k.type("c")
        k.type("o")
        let tapped = k.localItems.prefix(6)
        try await Task.sleep(for:.milliseconds(100))
        precondition(k.localItems.prefix(6) == tapped && k.localItems[0].label == "co")
        precondition(k.aiItems.contains { $0.candidate == "coexample" } && k.showsNumberRow && k.showsAIRow)
        k.selectBarItem(k.aiItems.first { $0.candidate == "coexample" }!)
        precondition(d.beforeCursor == "very coexample ")
        precondition(k.history.pickTotals == History.Picks(local:0,ai:1))
        k.close()
        d.beforeCursor = "very "
        k.adjust(.words,by:-4)
        k.adjust(.pause,by:-99)
        k.adjust(.seconds,by:-99)
        k.modelRunner = { _,words,_,_,_ in (words[2...3].map(\.word).joined(separator:","),"") }
        k.previewSwipe(path)
        for target in [0,1,2,3,4,0,1,2] {
            let deadline = ContinuousClock.now.advanced(by:.seconds(2))
            while k.scanIndex != target && ContinuousClock.now < deadline {
                try await Task.sleep(for:.milliseconds(15))
            }
            precondition(k.showsSwipeCancel && k.cancelHighlighted == (target == 4))
            precondition(k.scanIndex == target && k.liveLocalCount == 2 && k.liveAlternatives.count == 2)
        }
        let bottom = k.liveAlternatives
        let expected = k.suggestion(bottom[0],live:true)
        k.swipe(path)
        precondition(k.heldChoice == bottom[0] && k.alternatives == bottom && d.beforeCursor == "very "+expected+" ")
        k.eraseWord()
        precondition(d.beforeCursor == "very " && k.showsNumberRow)
        k.close()
        precondition(k.history.pickTotals == History.Picks(local:0,ai:1))
        k.previewSwipe(path)
        let limit = ContinuousClock.now.advanced(by:.seconds(4))
        while k.scanIndex != 2 && ContinuousClock.now < limit {
            try await Task.sleep(for:.milliseconds(15))
        }
        precondition(k.scanIndex == 2)
        let choice = k.liveAlternatives[0]
        k.swipe(path)
        k.gear()
        precondition(k.history.picks?[choice]?.ai == 1 && k.history.pickTotals.ai == 2)
        k.close()
        d.beforeCursor = "very "
        k.swipe(path)
        let localPick = k.choices[1]
        k.choose(localPick)
        var saved = try LocalStore(file:file).load()
        precondition(saved.pickTotals == History.Picks(local:1,ai:2))
        precondition(History.Picks(local:3,ai:4).sourceSummary == "3 local, 4 AI")
        precondition(History.Picks(local:5,ai:0).sourceSummary == "5 local, 0 AI")
        precondition(History.Picks(local:0,ai:1).sourceSummary == "0 local, 1 AI")
        saved.paused = true
        saved.recordPick(localPick,ai:false)
        precondition(saved.pickTotals.local == 1)
        saved.forget(localPick)
        precondition(saved.pickTotals.local == 0)
        saved.eraseLearning()
        precondition(saved.pickTotals.total == 0)
        print("Separate local and AI rows, optional dedicated numbers, cycling through both rows, wrap, AI selection and undo passed")
    }

    static func scored(_ words:[String]) -> [SwipeMatch] {
        words.enumerated().map { SwipeMatch(word:$0.element,cost:Double($0.offset)*0.1,best:0) }
    }
    static func testReportSections() throws {
        let words = ["names","name","newness","nannie's","necks","makes","makers","maker's","naked","named"]
        var report = SwipeReport(context:"Can you come up with clearer",local:words,inserted:"names ",
            order:Array(words.prefix(6)),selection:"Held · names",pageSize:6)
        report.status = "AI off"
        let spinner = Recognizer.path("sdffghhjioooikjnhggfdeer")
        let route = Recognizer.condensedRoute(spinner)
        print("Reconstructed spinner condensed path",route)
        precondition(route.hasPrefix("s → ") && route.hasSuffix(" → r") && route.contains("o") && route.contains("n") && route.count < 30)
        precondition(Recognizer.condensedRoute(Recognizer.path("spinner")) == "s → p → i → n → e → r")
        let straight = Recognizer.path("qweertt")
        precondition(Recognizer.condensedRoute(straight,times:[0,0.01,0.02,0.03,0.04,0.05,3]) == "q → t")
        precondition(Recognizer.condensedRoute(straight,times:[0,0.01,0.02,0.14,0.15,0.16,3]) == "q → e → t")
        precondition(Recognizer.condensedRoute([CGPoint(x:8.95,y:0.5)]) == "o/p")
        report.swipePath = "hyu uyg yut"
        precondition(report.text.contains("Full swipe path: h → u → y") && report.text.contains("Path included in AI prompt: No swipe request"))
        precondition(report.sections.count == 3 && report.text.contains("Words sent to on-device AI: None"))
        precondition(report.text.contains("AI response time: No request"))
        report.recordRequest(report.context,scored(words),6)
        precondition(report.text.contains("Path included in AI prompt: No\n") && !report.prompt.contains("hyu uyg"))
        report.started = .now
        precondition(report.text.contains("AI response time: Pending"))
        report.finish("Model guardrail triggered",ms:261)
        precondition(report.text.hasPrefix("Topbox swipe log") && report.text.contains("Non-AI predictions"))
        precondition(report.sections.map(\.title) == ["1. Before AI","2. AI processing","3. Result","Technical details"])
        for field in ["AI status: Model guardrail triggered","AI response time: 261 ms","AI’s predictions: No reply",
                      "AI predictions kept: None","AI predictions discarded: None","Word inserted: names",
                      "How you selected it: Held · names","Words sent to on-device AI: "+scored(words).map(\.label).joined(separator:", ")] {
            precondition(report.text.contains(field))
        }
        report.recordRequest(report.context,scored(["name","names"]),6)
        precondition(report.text.contains("Words sent to on-device AI: name 100, names 90\n"))
        let data = try JSONEncoder().encode(report)
        var old = try JSONSerialization.jsonObject(with:data) as! [String:Any]
        old["swipePath"] = nil
        old["sent"] = nil
        old["instructions"] = nil
        old["prompt"] = "Text so far: hello ___\nSwipe candidates: name, names"
        let legacy = try JSONDecoder().decode(SwipeReport.self,from:JSONSerialization.data(withJSONObject:old))
        precondition(legacy.text.contains("Words sent to on-device AI: name, names\n"))
        precondition(legacy.text.contains("Full swipe path: Not recorded"))
        old["prompt"] = SwipePrompt.make("hello",scored(words),6,route:"hyu uyg").replacingOccurrences(of:"Condensed swipe path:",with:"Swipe path:")
        let recovered = try JSONDecoder().decode(SwipeReport.self,from:JSONSerialization.data(withJSONObject:old))
        precondition(recovered.text.contains("Full swipe path: h → u") && recovered.text.contains("Path included in AI prompt: Full"))
        print("Swipe path display, List privacy, no AI and legacy recovery passed")
    }
    @MainActor static func testCapacity(_ file:URL) throws {
        let store = LocalStore(file:file)
        var full = History()
        full.record("milk",after:"")
        full.record("tea",after:"milk")
        try store.save(full)
        full = try store.load()
        precondition(full.counts["milk"] == 1 && full.pairs["milk tea"] == 1)
        for i in 2..<10000 { full.counts["word"+String(i)] = 3 }
        for i in 1..<25000 { full.pairs["milk word"+String(i)] = 2 }
        full.record("milk",after:"")
        full.record("tea",after:"milk")
        store.saveLater(full) { _ in }
        full = try store.load()
        precondition(full.counts.count == 10000 && full.pairs.count == 25000)
        full.record("coffee",after:"milk")
        precondition(full.counts.count == 10000 && full.pairs.count == 25000)
        precondition(full.counts["coffee"] == 1 && full.pairs["milk coffee"] == 1)
        var custom = full
        let settingsFile = file.appendingPathExtension("settings")
        precondition(custom.wordLimit == 10_000 && custom.pairLimit == 25_000)
        var settings = KeyboardPreferences()
        settings.learningLimits = ["words":25_000,"pairs":50_000]
        settings.resetSwipes()
        try settings.save(to:settingsFile)
        custom.use(try KeyboardPreferences.load(from:settingsFile)!)
        custom.record("latte",after:"milk")
        precondition(custom.counts.count == 10_001 && custom.pairs.count == 25_001)
        custom.recordPick("latte",ai:true)
        custom.counts["milk"] = 99
        custom.pairs["milk tea"] = 99
        custom.recordPick("milk",ai:false)
        precondition(custom.add("Zelvio"))
        settings.learningLimits = ["words":1_000,"pairs":50_000]
        custom.use(settings)
        precondition(custom.counts.count == 1000 && custom.pairs.count == 25_001)
        precondition(custom.counts["milk"] == 99 && custom.pickTotals == History.Picks(local:1,ai:0))
        precondition(custom.names["zelvio"] == "Zelvio" && custom.recentAdditions?.contains("latte") == false)
        settings.learningLimits = ["words":1_000,"pairs":2_500]
        custom.use(settings)
        precondition(custom.pairs.count == 2500 && custom.pairs["milk tea"] == 99)
        custom.use(KeyboardPreferences(themeOnly:true,theme:2))
        custom.record("mocha",after:"milk")
        precondition(custom.counts.count == 1000 && custom.pairs.count == 2500)
        precondition(custom.counts["mocha"] == 1 && custom.pairs["milk mocha"] == 1)
        try store.save(custom)
        custom = try store.load()
        precondition(custom.wordLimit == 1000 && custom.pairLimit == 2500)
        settings.learningLimits = ["words":-1,"pairs":Int.max]
        custom.use(settings)
        precondition(custom.wordLimit == 10000 && custom.pairLimit == 25000)
        print("Learning limits, persistence, independent trimming, manual spellings and legacy defaults passed")
        store.saveLater(full) { _ in }
        full.forget("coffee")
        try store.save(full)
        let forgotten = try store.load()
        precondition(forgotten.counts["coffee"] == nil && forgotten.pairs["milk coffee"] == nil)
        store.saveLater(full) { _ in }
        try store.erase()
        let erased = try store.load()
        precondition(erased.counts.isEmpty && erased.pairs.isEmpty)
        print("10,000 words, 25,000 pairs, replacement, queued save, Forget and Erase passed")
    }
    @MainActor static func testForget(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let store = LocalStore(file:file)
        var h = History()
        h.useModel = false
        precondition(h.add("Zelviox"))
        h.record("word",after:"")
        h.accept("zelviox",after:"word",trace:Recognizer.path("zelviox"))
        h.record("word",after:"zelviox")
        h.record("word",after:"word")
        h.rejections["zelviox"] = Recognizer.path("word")
        try store.save(h)
        let k = KeyboardSession(document:d,store:store,model:engine)
        for c in "zelvio" { k.type(String(c)) }
        let item = k.barItems.first { $0.label == "Zelviox" }!
        k.requestForget(item)
        k.cancelForget()
        precondition(k.history.names["zelviox"] != nil && d.beforeCursor == "zelvio")
        k.requestForget(item)
        k.confirmForget()
        let saved = try store.load()
        precondition(saved.names["zelviox"] == nil && saved.counts["zelviox"] == nil && saved.shapes["zelviox"] == nil)
        precondition(saved.rejections["zelviox"] == nil && saved.recent.isEmpty && saved.pairs == ["word word":1])
        precondition(saved.counts["word"] == 3 && !k.barItems.contains(item) && d.beforeCursor == "zelvio")
        precondition(!engine.predictions(prefix:"zelvio",previous:"",history:saved).contains("zelviox"))
        k.close()
        d.beforeCursor = ""
        for c in "typozz" { k.type(String(c)) }
        k.requestForget(k.barItems[0])
        k.confirmForget()
        k.type(" ")
        precondition(k.history.counts["typozz"] == nil && d.beforeCursor == "typozz ")
        k.close()
        d.beforeCursor = "very "
        k.swipe(Recognizer.path("good"))
        k.requestForget(k.barItems[0])
        k.confirmForget()
        precondition(d.beforeCursor == "very good " && !k.barItems.contains { $0.candidate == "good" })
        k.choose("god")
        precondition(d.beforeCursor == "very god " && k.history.rejections["good"] == nil)
        precondition(k.history.isHidden("good"))
        precondition(!engine.rank(Recognizer.path("good"),history:k.history,previous:"very").contains("good"))
        precondition(k.changeWord("good",restore:true))
        k.close()
        d.beforeCursor = "very "
        k.swipe(Recognizer.path("good"))
        k.requestForget(k.barItems[0])
        k.confirmForget()
        k.type("a")
        precondition(k.history.counts["good"] == nil && d.beforeCursor == "very good a")
        print("Forget confirmation, cancellation, persistence, literal and swipe guards passed")
    }
    @MainActor static func testHiddenWords(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let store = LocalStore(file:file)
        var h = History()
        precondition(h.add("CustomQ") && h.add("Coffee"))
        h.record("tea",after:"")
        h.record("customz",after:"tea")
        h.record("customz",after:"")
        h.record("coffee",after:"tea")
        h.recordPick("coffee",ai:true)
        h.record("tea",after:"coffee")
        let custom = h.customWords(dictionary:engine.dictionary)
        precondition(custom == ["customz","customq","coffee"])
        let chart = h.frequencies(.custom,matching:"CUST",custom:custom)
        precondition(chart.map(\.label) == ["customz","CustomQ"] && chart.map(\.count) == [2,0])
        try store.save(h)
        let k = KeyboardSession(document:d,store:store,model:engine)
        do {
            let edit = KeyboardSession(document:d,store:store,model:engine)
            edit.mode = .frequencies
            edit.editCustomWord("customz")
            precondition(edit.mode == .add && edit.spelling == "customz")
            edit.spelling = "!"
            edit.addName()
            precondition(edit.mode == .add && edit.history.names["customz"] == nil)
            edit.closeWordEditor()
            precondition(edit.mode == .frequencies && edit.listGroup == .custom && edit.history.counts["customz"] == 2)
            edit.editCustomWord("customz")
            edit.spelling = "CustomZ"
            edit.addName()
            precondition(edit.history.names["customz"] == "CustomZ" && edit.history.pairs["tea customz"] == 1)
            edit.editCustomWord("customz")
            precondition(edit.spelling == "CustomZ")
            edit.spelling = "Nathan’s"
            edit.addName()
            let saved = try store.load()
            precondition(saved.names["nathan's"] == "Nathan’s" && saved.counts["nathan's"] == 2)
            precondition(saved.pairs["tea nathan's"] == 1 && !saved.customWords(dictionary:engine.dictionary).contains("customz"))
            precondition(!saved.isHidden("customz") && d.beforeCursor.isEmpty && edit.mode == .frequencies)
            var merged = h
            merged.recordPick("customz",ai:false)
            merged.record("tea",after:"customz")
            precondition(merged.editCustom("customz",spelling:"Coffee"))
            precondition(merged.counts["coffee"] == 3 && merged.pairs["coffee tea"] == 2 && merged.pairs["tea coffee"] == 2)
            precondition(merged.picks?["coffee"]?.total == 2 && merged.picks?["customz"] == nil)
            try store.save(h)
            print("Custom edits, cancel, capitalization, persistence and merged word pairs passed")
        }
        let pair = k.history.frequencies(.pairs,matching:"tea coffee").first!
        precondition(k.deleteListEntry(pair.id,from:.pairs))
        var filtered = try store.load()
        precondition(filtered.pairs["tea coffee"] == nil && filtered.pairs["coffee tea"] == 1)
        precondition(filtered.pairs["tea customz"] == 1 && filtered.counts == h.counts)
        precondition(filtered.names == h.names && filtered.picks == h.picks && !filtered.isHidden("tea") && !filtered.isHidden("coffee"))
        filtered.record("coffee",after:"tea")
        precondition(filtered.pairs["tea coffee"] == 1)
        precondition(k.deleteListEntry("coffee",from:.picks))
        precondition(k.history.picks?["coffee"] == nil && k.history.isHidden("coffee"))
        print("Pair deletion, reverse pair retention, relearning and Picks deletion passed")
        precondition(k.changeWord("customz",restore:false))
        var hidden = try store.load()
        precondition(hidden.pairs.isEmpty && hidden.names["coffee"] == nil && hidden.counts["customz"] == nil)
        precondition(hidden.frequencies(.hidden,matching:"").map(\.id) == ["coffee","customz"])
        precondition(!engine.predictions(prefix:"coff",previous:"",history:hidden).contains("coffee"))
        let picks = SwipePicks.check("coffee",candidates:["code"],trace:Recognizer.path("coffee"),history:hidden)
        precondition(picks.accepted.isEmpty && picks.rejected == ["coffee (hidden)"])
        k.tapRunner = { _,_,_,_ in ("coffee, coffin, coffeemaker","") }
        for c in "coff" { k.type(String(c)) }
        try await Task.sleep(for:.milliseconds(320))
        precondition(!k.choices.contains("coffee") && k.modelPick == "coffin" && k.choices.contains("coffeemaker"))
        k.close()
        d.beforeCursor = "coffee"
        k.refresh()
        k.type(" ")
        precondition(k.history.isHidden("coffee"))
        k.toggleLearning()
        for c in "coffee " { k.type(String(c)) }
        precondition(k.history.isHidden("coffee"))
        k.toggleLearning()
        for c in "coffee " { k.type(String(c)) }
        precondition(!k.history.isHidden("coffee") && k.history.counts["coffee"] == 1)
        for end in ["literal","punctuation","swipe"] {
            precondition(k.changeWord("coffee",restore:false))
            k.close()
            d.beforeCursor = ""
            for c in "coffee" { k.type(String(c)) }
            precondition(k.history.isHidden("coffee") && k.barItems.first?.label == "coffee")
            if end == "literal" { k.selectBarItem(k.barItems[0]) }
            else if end == "swipe" { k.swipe(Recognizer.path("good")) }
            else { k.type("!") }
            precondition(!k.history.isHidden("coffee") && k.history.counts["coffee"] == 1)
        }
        hidden.paused = true
        precondition(hidden.add("CoFfee") && !hidden.isHidden("coffee"))
        hidden.eraseLearning()
        precondition(hidden.hidden == nil)
        print("Custom chart, deletion, hidden local and AI picks, retyping and restoration passed")
    }
    @MainActor static func testCorrections(_ folder:URL) throws {
        for method in ["suffix","middle","middleClose","delete","insert","replace","plural","again","same","saved","other","paused","suggest","punct","swipeReplace","swipeUndo","swipe","singleDelete","dictionary"] {
            let d = Mock()
            let store = LocalStore(file:folder.appendingPathComponent("rewrite-"+method))
            var initial = History()
            initial.useModel = false
            if method == "saved" { _ = initial.add("Limots") }
            try store.save(initial)
            let k = KeyboardSession(document:d,store:store,model:Recognizer("limits 100\nhello 90"))
            func type(_ s:String) { for c in s { k.type(String(c)) } }
            func move(_ suffix:Int) {
                let text = d.beforeCursor + d.afterCursor
                d.beforeCursor = String(text.dropLast(suffix))
                d.afterCursor = String(text.suffix(suffix))
                k.refresh()
            }
            let old = ["dictionary":"hello","insert":"limts","singleDelete":"limiits","plural":"limit"][method] ?? "limots"
            if method == "again" { type("those limots ") }
            type("those "+old+(method == "punct" ? "." : " "))
            precondition(k.history.counts[old] == (method == "again" ? 2 : 1),method)
            switch method {
            case "middle","middleClose","insert","singleDelete":
                move(3)
                if method != "insert" { k.erase() }
                if method != "singleDelete" { type("i") }
                if method == "middleClose" { k.close() } else { move(0) }
            case "swipeReplace","swipeUndo":
                k.eraseWord()
                k.swipe(Recognizer.path("limits"))
                precondition(k.history.counts[old] == 1)
                if method == "swipeUndo" {
                    k.eraseWord()
                    precondition(k.history.counts[old] == 1 && k.history.counts["limits"] == nil)
                    continue
                }
                k.type(" ")
            case "delete","replace","dictionary":
                k.eraseWord()
                if method == "delete" {
                    precondition(k.history.counts[old] == 1 && k.history.pairs["those "+old] == 1)
                    continue
                }
                type("limits ")
            case "plural":
                k.erase(); type("s ")
            case "other","paused":
                if method == "other" { d.documentID = UUID(); k.refresh() } else { k.toggleLearning() }
                for _ in 0..<4 { k.erase() }
                type("its ")
                precondition(k.history.counts[old] == 1 && k.history.counts["limits"] == nil,method)
                continue
            case "same":
                k.erase(); k.erase(); type("s ")
                precondition(k.history.counts[old] == 1 && k.history.pairs["those limots"] == 1)
                continue
            default:
                for _ in 0..<4 { k.erase() }
                if method == "suggest" { k.choose("limits") }
                else if method == "swipe" { type("its"); k.swipe(Recognizer.path("hello")) }
                else { type("its ") }
            }
            precondition(k.history.counts[old] == (method == "again" ? 1 : nil),method)
            precondition(k.history.counts["limits"] == 1 && k.history.pairs["those limits"] == 1,method)
            precondition(k.history.pairs["those "+old] == (method == "again" ? 1 : nil),method)
            precondition(!k.history.isHidden(old),method)
            if method == "saved" { precondition(k.history.names[old] == "Limots") }
            else if method != "again" { precondition(k.history.recentAdditions?.contains(old) != true) }
        }
        print("Edited words, pairs, original spellings and deletion safeguards passed")
    }

    @MainActor static func testSwipeEndings(_ folder:URL) throws {
        for method in ["cursor","deleteSpace","acceptSpace","undo","suggestion","unrelated","paused"] {
            let d = Mock()
            let store = LocalStore(file:folder.appendingPathComponent(method))
            let engine = Recognizer(method == "suggestion" ? "ellipse 20\nellipses 1" : "ellipse 20")
            let k = KeyboardSession(document:d,store:store,model:engine)
            k.toggleModel()
            d.beforeCursor = "long words "
            k.swipe(Recognizer.path("ellipse"))
            precondition(d.beforeCursor == "long words ellipse ")
            switch method {
            case "suggestion":
                k.choose("ellipses")
            case "undo":
                k.eraseWord()
                for letter in "ellipses?" { k.type(String(letter)) }
            case "deleteSpace", "acceptSpace":
                if method == "acceptSpace" { k.type(" ") } else { k.choose("ellipse") }
                k.erase()
                k.type("s")
                k.type("?")
            default:
                if method == "paused" { k.toggleLearning() }
                if method == "unrelated" { d.documentID = UUID() }
                d.beforeCursor.removeLast()
                d.afterCursor = " "
                k.refresh()
                k.type("s")
                k.type("?")
            }
            let learn = method != "unrelated" && method != "paused"
            precondition(k.history.counts["ellipses"] == (learn ? 1 : nil),method)
            if learn { precondition(k.history.counts["ellipse"] == nil,method) }
            k.close()
            let next = KeyboardSession(document:d,store:store,model:engine)
            d.beforeCursor = "different text "
            d.afterCursor = ""
            for letter in "ellipse" { next.type(String(letter)) }
            precondition(next.choices.contains("ellipses") == learn,method)
        }
        print("Swipe ending edits, undo, suggestion, privacy and tap recall passed")
    }

    @MainActor static func testRecentAdditions(_ engine:Recognizer,_ file:URL) throws {
        let d = Mock()
        let store = LocalStore(file:file)
        let k = KeyboardSession(document:d,store:store,model:engine)
        k.toggleModel()
        for c in "Martin's coffee Martin’s " { k.type(String(c)) }
        precondition(k.history.counts["martin's"] == 2)
        precondition(k.history.recentAdditions == ["coffee","martin's"])
        precondition(k.suggestion("martin's") == "Martin's")
        for c in "Martin’" { k.type(String(c)) }
        precondition(k.choices.contains("martin's"))
        k.choose("martin's")
        precondition(k.history.frequencies(.recent,matching:"N’").first?.count == 3)
        var h = try store.load()
        precondition(h.recentAdditions == ["coffee","martin's"])
        h.accept("tea",after:"",trace:Recognizer.path("tea"))
        precondition(h.add("O’Brien") && h.add("Martin’s"))
        precondition(!h.add("abc'") && !h.add("'abc") && !h.add("a''b"))
        precondition(h.frequencies(.recent,matching:"").map(\.label) == ["O’Brien","tea","coffee","Martin’s"])
        h.paused = true
        h.record("paused",after:"")
        precondition(h.recentAdditions?.first == "o'brien")
        h.paused = false
        let words = ["one","two","three","four","five","six","seven","eight","nine","ten","eleven"]
        for word in words { h.record(word,after:"") }
        h.record("one",after:"")
        precondition(h.recentAdditions == Array(words.suffix(10).reversed()))
        h.forget("ten")
        precondition(h.frequencies(.recent,matching:"ten").isEmpty)
        precondition(h.add("Ten") && h.recentAdditions?.first == "ten")
        h.eraseLearning()
        precondition(h.frequencies(.recent,matching:"").isEmpty)
        let scratch = Mock()
        let session = KeyboardSession(document:scratch,store:.playground,model:engine)
        session.toggleModel()
        session.mode = .add
        session.shift = true
        for c in "nathan's" { session.type(String(c)) }
        precondition(session.spelling == "Nathan's")
        session.addName()
        precondition(session.history.names["nathan's"] == "Nathan's" && scratch.beforeCursor.isEmpty)
        precondition(session.mode == .typing)
        for name in ["U.S.","C++","Jean-Luc","A&B"] {
            session.mode = .add
            for c in name { session.type(String(c)) }
            session.addName()
            precondition(session.mode == .typing && session.history.names[name.wordKey] == name)
            precondition(engine.predictions(prefix:String(name.wordKey.dropLast()),previous:"",history:session.history).contains(name.wordKey))
            precondition(!History.valid(name) && scratch.beforeCursor.isEmpty)
        }
        precondition(!History.validCustom("...") && !History.validCustom("two words"))
        print("Saved punctuated custom spellings without starting practice")
        session.close()
        session.mode = .add
        for c in "Martin’s" { session.type(String(c)) }
        session.addName()
        precondition(session.history.names["martin's"] == "Martin’s")
        session.close()
        session.swipe(Recognizer.path("martin"))
        precondition(scratch.beforeCursor.lowercased() == "martin ")
        for c in "'s " { session.type(String(c)) }
        precondition(session.history.counts["martin's"] == 1)
        print("Recent additions, first-use order, case, apostrophes, persistence, deletion and reset passed")
    }
    @MainActor static func testWordLearning(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let store = LocalStore(file:file)
        let k = KeyboardSession(document:d,store:store,model:engine)
        k.toggleModel()
        d.delayInsert = true
        for c in "veloritax " {
            k.type(String(c))
            d.flushInsert()
            k.refresh()
        }
        d.delayInsert = false
        precondition(k.history.counts["veloritax"] == 1, "Delayed taps should learn the complete word")
        d.beforeCursor = "other words "
        for c in "velorit" { k.type(String(c)) }
        precondition(k.choices.contains("veloritax"))
        d.beforeCursor = ""
        d.delayInsert = true
        k.type("z")
        d.flushInsert()
        d.beforeCursor = "pastedz"
        k.refresh()
        d.delayInsert = false
        k.type(" ")
        precondition(k.history.counts["pastedz"] == nil)
        k.eraseLearning()
        k.close()
        d.beforeCursor = "configurable configurab"
        k.refresh()
        precondition(!k.choices.contains("configurable"))
        precondition(k.history.counts.isEmpty)
        k.close()
        d.beforeCursor = ""
        d.delayInsert = true
        for c in "configurable " {
            k.type(String(c))
            d.flushInsert()
            k.refresh()
        }
        d.delayInsert = false
        for c in "a few times now and it doesn't appear when i tap configurab" { k.type(String(c)) }
        precondition(k.barItems.prefix(2).map(\.label) == ["configurab","configurable"])
        let saved = try store.load()
        precondition(saved.counts["configurable"] == 1 && saved.counts["configurab"] == nil)
        precondition(engine.rank(Recognizer.path("configurable"),history:saved,previous:"").contains("configurable"))
        let next = KeyboardSession(document:d,store:store,model:engine)
        d.beforeCursor = "fully "
        for c in "configurab" { next.type(String(c)) }
        precondition(next.barItems.prefix(2).map(\.label) == ["configurab","configurable"])
        next.choose("configurable")
        precondition(d.beforeCursor == "fully configurable ")
        for c in "florbinx" { next.type(String(c)) }
        next.erase()
        next.type("z")
        next.selectBarItem(next.barItems[0])
        precondition(next.history.counts["florbinz"] == 1)
        for c in "zermino!" { next.type(String(c)) }
        precondition(next.history.counts["zermino"] == 1)
        next.close()
        d.beforeCursor = "pastedterm"
        next.refresh()
        next.type(" ")
        precondition(next.history.counts["pastedterm"] == nil)
        d.allowsWordSpacing = false
        for c in "fieldtest " { next.type(String(c)) }
        precondition(next.history.counts["fieldtest"] == nil)
        d.allowsWordSpacing = true
        next.toggleLearning()
        for c in "pausedterm " { next.type(String(c)) }
        precondition(next.history.counts["pausedterm"] == nil)
        next.toggleLearning()
        next.eraseLearning()
        next.toggleModel()
        var requested = 0
        next.tapRunner = { _,prefix,hints,count in
            guard prefix == "configurab", hints.scored.isEmpty else { return ("","") }
            requested = count
            return ("configurable","")
        }
        d.beforeCursor = "fully "
        for c in "configurab" { next.type(String(c)) }
        precondition(next.barItems.count == 1)
        try await Task.sleep(for:.milliseconds(320))
        precondition(requested == next.history.slots && next.barItems.last?.label == "configurable" && next.modelPick == "configurable")
        next.choose("configurable")
        precondition(next.history.counts["configurable"] == 1)
        print("Configurable, no repetition shortcut, tap and swipe recall, restart, privacy guards and one-word model stub passed")
    }
    @MainActor static func testLiteral(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        k.tapRunner = { _,_,_,_ in ("MD","") }
        for typed in ["md","mD","MD","zZqXx","abcdefghijklmnopqrstuvwxyz"] {
            k.close()
            d.beforeCursor = "Add to "
            for c in typed {
                k.shift = c.isUppercase
                k.type(c.lowercased())
            }
            precondition(k.barItems.first?.label == typed)
            try await Task.sleep(for:.milliseconds(260))
            precondition(k.barItems.first?.label == typed && k.barItems.filter { $0.label == typed }.count == 1)
            if typed.lowercased() == "md" {
                precondition(k.barItems.allSatisfy { !$0.isAI })
            }
            k.selectBarItem(k.barItems[0])
            precondition(d.beforeCursor == "Add to "+typed+" ")
        }
        k.close()
        d.beforeCursor = "Add to md"
        k.refresh()
        k.selectBarItem(k.barItems.first { $0.label == "MD" }!)
        precondition(d.beforeCursor == "Add to MD ")
        k.close()
        d.beforeCursor = "thursday"
        k.refresh()
        let exact = k.barItems[0]
        precondition(exact.label == "thursday")
        d.beforeCursor = "changed"
        k.selectBarItem(exact)
        precondition(d.beforeCursor == "changed")
        print("Literal tap choices, casing, AI refresh, duplicates, unknown words and stale field passed")
    }
    @MainActor static func testSpelling(_ engine:Recognizer,_ file:URL) async throws {
        let field = Mock()
        let k = KeyboardSession(document:field,store:LocalStore(file:file),model:engine)
        for leading in ["","Done. ","Why? ","Yes! ","First line\n","   "] {
            k.close()
            field.beforeCursor = leading
            k.refresh()
            for key in ["the","it","can","you","how"] {
                precondition(k.suggestion(key) == key.capitalized)
            }
            let first = k.choices.first!
            let label = k.suggestion(first)
            k.choose(first)
            precondition(field.beforeCursor == leading+label+" ")
        }
        k.close()
        field.beforeCursor = "Done. "
        k.previewSwipe(Recognizer.path("hello"))
        try await Task.sleep(for:.milliseconds(100))
        precondition(k.suggestion("hello",live:true) == "Hello")
        k.swipe(Recognizer.path("hello"))
        precondition(field.beforeCursor == "Done. Hello " && k.suggestion("hello") == "Hello")
        k.close()
        field.beforeCursor = "say "
        k.refresh()
        precondition(k.suggestion("hello") == "hello")
        k.shift = true
        k.type("h")
        precondition(k.suggestion("hello") == "Hello")
        print("Suggestion bar matches insertion at sentence starts, after punctuation, during swipes and for shifted prefixes")
        for spelling in ["Thursday","Thursdays","Thursday's","Vancouver","Canada","English","John","iPhone","YouTube","March","May"] {
            let key = spelling.lowercased()
            k.close()
            field.beforeCursor = "in "
            for c in key+" " { k.type(String(c)) }
            precondition(field.beforeCursor == "in "+spelling+" ", "Unexpected spelling "+field.beforeCursor)
        }
        for phrase in ["we march ","we may ","please mark ","we will ","an apple ","a cookie ","a tHursday ","@thursday ","example.thursday "] {
            k.close()
            field.beforeCursor = ""
            for c in phrase { k.type(String(c)) }
            precondition(field.beforeCursor == phrase,"Changed "+phrase)
        }
        k.close()
        field.beforeCursor = "on thursday"
        k.refresh()
        k.type(" ")
        precondition(field.beforeCursor == "on thursday ")
        k.close()
        field.beforeCursor = "on "
        let trace = Recognizer.path("thursday")
        k.previewSwipe(trace)
        try await Task.sleep(for:.milliseconds(110))
        precondition(k.liveGuesses.contains("thursday") && k.suggestion("thursday",live:true) == "Thursday")
        let priorThursday = k.history.counts["thursday"] ?? 0
        k.swipe(trace)
        precondition(field.beforeCursor == "on Thursday " && k.choices.first == "thursday")
        k.choose("thursday")
        precondition(k.history.counts["thursday"] == priorThursday + 1 && k.history.counts["Thursday"] == nil)
        k.close()
        k.tapRunner = { _,_,_,_ in ("OpenAI, ocean","") }
        field.beforeCursor = "ask "
        for c in "open" { k.type(String(c)) }
        try await Task.sleep(for:.milliseconds(280))
        precondition(k.suggestion("openai") == "OpenAI")
        k.choose("openai")
        precondition(field.beforeCursor == "ask OpenAI ")
        k.close()
        field.beforeCursor = "call "
        k.modelRunner = { _,_,_,_,_ in ("Mark","") }
        let mark = Recognizer.path("mark")
        k.previewSwipe(mark)
        try await Task.sleep(for:.milliseconds(350))
        precondition(k.suggestion("mark",live:true) == "Mark")
        k.swipe(mark)
        precondition(field.beforeCursor == "call Mark ")
        k.close()
        field.beforeCursor = "please "
        k.swipe(mark)
        let unchanged = field.beforeCursor
        try await Task.sleep(for:.milliseconds(100))
        precondition(field.beforeCursor == unchanged && k.suggestion("mark") == "Mark")
        k.choose("mark")
        precondition(field.beforeCursor == "please Mark ")
        k.close()
        k.toggleLearning()
        k.spelling = "YouTUBE"
        k.addName()
        precondition(k.suggestion("youtube") == "YouTUBE")
        print("Usual case, contextual spelling, typed words, protected text, swipe preview, model casing and custom spelling passed")
    }

    @MainActor static func testPrefixRetry(_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:Recognizer("misspoke 2\nmisspelled 1\nmisspent 1"))
        let sentence = "We need to rename topbox it is too easy to"
        let prompt = TapPrompt.make(context:sentence,prefix:"missp",hints:TapHints(),count:6)
        precondition(prompt == """
        Complete the word beginning with “missp” in the following sentence.

        We need to rename topbox it is too easy to missp___

        Return up to 12 complete words beginning with “missp”, separated by commas.
        """)
        let retry = TapPrompt.make(context:"",prefix:"missp",hints:TapHints(),count:6)
        precondition(retry == "Return up to 12 complete English words beginning with “missp”, separated by commas.")
        var calls = [String]()
        k.setRecording(UUID())
        k.tapRunner = { text,prefix,hints,n in
            precondition(prefix == "missp" && hints.scored.isEmpty && hints.shown.isEmpty && n == 6)
            calls.append(text)
            return (text.isEmpty ? "misspell, misspelled" : "topbox, topbix","")
        }
        d.beforeCursor = sentence+" "
        for c in "missp" { k.type(String(c)) }
        try await Task.sleep(for:.milliseconds(120))
        precondition(calls == [sentence,""] && k.alternatives == ["misspell"])
        precondition(d.beforeCursor == sentence+" missp" && k.reports.count == 1)
        let report = k.reports[0]
        precondition(report.firstTap?.raw == "topbox, topbix" && report.firstTap?.prompt == prompt)
        precondition(report.prompt == retry && report.accepted == ["misspell"])
        let saved = try PropertyListDecoder().decode(SwipeReport.self,from:PropertyListEncoder().encode(report))
        precondition(saved.text.contains("Prefix-only retry") && saved.text.contains("topbix (prefix or typo mismatch)"))
        for scenario in ["noContext","match","guardrail","cancel","duplicate","noMatch"] {
            k.close()
            calls = []
            d.beforeCursor = scenario == "noContext" ? "missp" : sentence+" missp"
            k.tapRunner = { text,_,_,_ in
                calls.append(text)
                if scenario == "guardrail" { return ("","Model guardrail triggered") }
                if scenario == "match" { return ("misspell","") }
                if text.isEmpty && scenario == "cancel" {
                    try? await Task.sleep(for:.milliseconds(250))
                    return ("misspell","")
                }
                return (scenario == "duplicate" ? "misspoke" : "topbox","")
            }
            k.refresh()
            try await Task.sleep(for:.milliseconds(100))
            let repeatOnce = ["cancel","duplicate","noMatch"].contains(scenario)
            precondition(calls.count == (repeatOnce ? 2 : 1),scenario)
            if scenario == "cancel" {
                k.touchBegan()
                try await Task.sleep(for:.milliseconds(50))
                precondition(k.modelPick == nil)
            }
        }
        k.close()
        print("Tap prefix fallback, diagnostics, cancellation and no duplicate requests passed")
    }
    @MainActor static func testTapAI(_ engine:Recognizer,_ file:URL) async throws {
        let d = Mock()
        let k = KeyboardSession(document:d,store:LocalStore(file:file),model:engine)
        var calls = [(String,String,[String],Int)]()
        k.tapRunner = { context,prefix,hints,count in
            calls.append((context,prefix,hints.scored,count))
            return ("coffee, Coffee, tea, coffee beans, 123, coffin","")
        }
        k.setRecording(UUID())
        let visible = ["the","there","to","and","in","what"]
        let hints = TapHints(visible:visible,ranked:scored(visible + ["for","no","words","so"]),limit:10)
        let prompt = TapPrompt.make(context:"This be",prefix:"",hints:hints,count:6)
        precondition(prompt.contains("Already visible: the, there, to, and, in, what."))
        precondition(hints.scored.count == 4 && hints.scored.first?.hasPrefix("for ") == true)
        precondition(!prompt.contains("there ") && prompt.contains("Requested word count: 12"))
        let phrase = "i take milk in my "
        for c in phrase { k.type(String(c)) }
        precondition(!k.choices.isEmpty && calls.isEmpty && k.modelPick == nil)
        try await Task.sleep(for:.milliseconds(290))
        precondition(calls.count == 1 && calls[0].0 == "i take milk in my" && calls[0].1.isEmpty)
        precondition(k.modelPick == "coffee" && k.alternatives.prefix(2) == ["coffee","tea"] && d.beforeCursor == phrase)
        k.choose("coffee")
        precondition(d.beforeCursor == phrase+"coffee ")
        k.close()
        d.beforeCursor = phrase
        k.adjust(.context,by:-9)
        k.adjust(.candidates,by:-99)
        k.adjust(.words,by:-4)
        for c in "cof" { k.type(String(c)) }
        let local = k.choices
        precondition(!local.isEmpty && k.modelPick == nil)
        try await Task.sleep(for:.milliseconds(290))
        precondition(calls.count == 2 && calls[1].0 == "milk in my" && calls[1].1 == "cof")
        precondition(calls[1].2.isEmpty && calls[1].3 == 2)
        precondition(k.barItems.prefix(2).map(\.label) == ["cof","coffee"] && !k.barItems[1].isAI && k.modelPick == "coffin" && k.choices.contains("coffin") && Set(k.choices).count == k.choices.count)
        precondition(k.choices.allSatisfy { $0.hasPrefix("cof") } && d.beforeCursor == phrase+"cof")
        k.choose("coffee")
        precondition(d.beforeCursor == phrase+"coffee " && k.reports.count == 2)
        let tap = k.reports[0], next = k.reports[1]
        precondition(tap.kind == "Tap" && tap.tapPrefix == "cof" && tap.accepted == ["coffin"])
        precondition(tap.text.contains("already visible") && tap.text.contains("prefix or typo mismatch"))
        precondition(!tap.text.contains("swipe path") && tap.prompt.contains("beginning with “cof”"))
        precondition(next.kind == "Next word" && next.text.contains("duplicate") && next.text.contains("invalid single word"))
        precondition(next.prompt.contains("Requested word count: 12") && next.elapsed != nil)
        let archive = try PropertyListEncoder().encode(tap)
        let saved = try PropertyListDecoder().decode(SwipeReport.self,from:archive)
        precondition(saved.text == tap.text)
        k.setRecording(nil)
        precondition(k.reports.isEmpty)
        k.close()
        k.adjust(.context,by:-99)
        k.refresh()
        try await Task.sleep(for:.milliseconds(250))
        precondition(calls.count == 2)
        k.type("c")
        try await Task.sleep(for:.milliseconds(250))
        precondition(calls.last?.0 == "" && calls.last?.1 == "c")
        k.toggleModel()
        k.type("o")
        try await Task.sleep(for:.milliseconds(240))
        precondition(calls.count == 3 && k.modelPick == nil)
        precondition(!k.secondItems.isEmpty && k.secondItems.allSatisfy { !$0.isAI })
        k.toggleModel()
        k.toggleLearning()
        k.type("f")
        try await Task.sleep(for:.milliseconds(240))
        precondition(calls.count == 3 && k.modelPick == nil)
        k.toggleLearning()
        k.resetSwipeSettings()
        k.tapRunner = { _,_,_,_ in
            try? await Task.sleep(for:.milliseconds(190))
            return ("coffeecake","")
        }
        for reason in ["typing","field","touch","cursor","selection","swipe"] {
            k.close()
            d.selected = false
            d.beforeCursor = phrase
            k.type("c")
            try await Task.sleep(for:.milliseconds(60))
            switch reason {
            case "typing": k.type("a")
            case "field": d.documentID = UUID()
            case "touch": k.touchBegan()
            case "cursor": d.afterCursor = "suffix"
            case "selection": d.selected = true
            default: k.previewSwipe(Recognizer.path("hello"))
            }
            let text = d.beforeCursor
            try await Task.sleep(for:.milliseconds(190))
            precondition(k.modelPick == nil && d.beforeCursor == text && !k.choices.contains("coffeecake"))
            d.afterCursor = ""
        }
        k.close()
        print("Tap AI next word, completion, filtering, limits, no edits, cancellation, privacy and stale reply guards passed")
    }

    @MainActor static func main() async throws {
        let gate = ModelGate()
        var attempts = 0
        let result = await gate.run {
            attempts += 1
            if attempts == 1 { throw ModelIssue("Interrupted",retry:true) }
            return "left"
        }
        precondition(attempts == 2 && result.text == "left" && result.reason.contains("Interrupted"))
        let denied = await gate.run { attempts += 1; throw ModelIssue("Rate limited") }
        precondition(attempts == 3 && denied.reason == "Rate limited")
        let failed = await gate.run { attempts += 1; throw ModelIssue("Busy",retry:true) }
        precondition(attempts == 5 && failed.reason.contains("Retry failed"))
        var running = false
        let gatedFirst = Task { @MainActor in await gate.run {
            running = true
            try? await Task.sleep(for:.milliseconds(100))
            running = false
            return "old"
        } }
        while !running { await Task.yield() }
        let second = await gate.run { precondition(!running); return "new" }
        _ = await gatedFirst.value
        precondition(second.text == "new")
        let stale = Task { @MainActor in await gate.run { attempts += 1; return "stale" } }
        stale.cancel()
        let cancelled = await stale.value
        precondition(cancelled.text.isEmpty && attempts == 5)
        print("Serialized requests, cancellation, permanent failures and bounded retry passed")
        let down = Date(timeIntervalSince1970:100)
        var contact = SuggestionTouch(start:down)
        contact.track(CGSize(width:3,height:4))
        precondition(contact.release(.zero,at:down.addingTimeInterval(0.12)) == .tap)
        precondition(contact.release(.zero,at:down.addingTimeInterval(0.5)) == .forget)
        contact.track(CGSize(width:25,height:1))
        precondition(contact.release(.zero,at:down.addingTimeInterval(0.3)) == .cancel)
        precondition(contact.release(CGSize(width:-30,height:1),at:down) == .cancel)
        precondition(contact.release(CGSize(width:30,height:1),at:down) == .cancel)
        print("Suggestion taps, holds, cancelled drags and fixed rows passed")
        var stats = History()
        precondition(stats.frequencies(pairs:false,matching:"").isEmpty)
        stats.counts = ["milk":6,"coffee":6,"topbox":100,"tea":4]
        stats.names = ["topbox":"Topbox"]
        stats.pairs = ["my coffee":6,"milk tea":7,"coffee milk":4]
        let wordsByCount = stats.frequencies(pairs:false,matching:"")
        precondition(wordsByCount.map(\.label) == ["Topbox","coffee","milk","tea"])
        precondition(wordsByCount.first?.displayCount == "100+")
        precondition(stats.frequencies(pairs:true,matching:"MILK").map(\.label) == ["milk tea","coffee milk"])
        precondition(stats.frequencies(pairs:true,matching:"y co").first?.count == 6)
        precondition(stats.frequencies(pairs:false,matching:"my coffee").isEmpty)
        stats.forget("coffee")
        precondition(stats.frequencies(pairs:true,matching:"").map(\.label) == ["milk tea"])
        stats.eraseLearning()
        precondition(stats.frequencies(pairs:false,matching:"").isEmpty && stats.frequencies(pairs:true,matching:"").isEmpty)
        print("Word and pair frequency sorting, ties, caps, search, forgetting and reset passed")
        let keySize = CGSize(width:42,height:50)
        let picker = PunctuationPicker()
        precondition(picker.options == ["-","$","'","!","@","#",",",".","?"])
        precondition(Set(PunctuationPicker.palette).count == PunctuationPicker.palette.count)
        precondition(picker.index(CGPoint(x:-189,y:25),in:keySize).map { picker.options[$0] } == "'")
        precondition(picker.index(CGPoint(x:-231,y:25),in:keySize).map { picker.options[$0] } == "$")
        precondition(picker.index(CGPoint(x:43,y:25),in:keySize) == 8)
        precondition(picker.index(CGPoint(x:-21,y:25),in:keySize).map { picker.options[$0] } == ",")
        precondition(picker.index(CGPoint(x:-273,y:25),in:keySize) == 0)
        for layout in [picker,PunctuationPicker("-$'!@#,?.")] {
            precondition(CGFloat(layout.tap+1)*layout.keyWidthFraction <= 0.833)
        }
        let legacy = PunctuationPicker(":.?")
        precondition(legacy.index(CGPoint(x:63,y:25),in:keySize) == 2)
        let custom = "é🧑🏽‍💻→7ß∞Ω∆!".precomposedStringWithCanonicalMapping
        precondition(PunctuationPicker(custom).text == custom)
        for invalid in ["", "1234567890", "a a", "aa", "a\nb"] {
            precondition(PunctuationPicker.problem(invalid) != nil)
        }
        for size in 1...9 {
            let picker = PunctuationPicker(String(custom.prefix(size)))
            precondition(picker.options.count == size && picker.tap == max(0,size-2))
            precondition(picker.compactPanel.primary == picker.primary)
            precondition(PunctuationPicker(picker.text) == picker)
            for (index,mark) in picker.options.enumerated() {
                let point = CGPoint(x:(CGFloat(index-picker.tap)+0.5)*keySize.width,y:-26)
                precondition(picker.index(point,in:keySize).map { picker.options[$0] } == mark)
            }
            for x in [0,21,41] {
                precondition(picker.index(CGPoint(x:x,y:25),in:keySize) == picker.tap)
            }
            for point in [CGPoint(x:-CGFloat(picker.tap)*keySize.width-2,y:0),CGPoint(x:90,y:0),CGPoint(x:20,y:-130),CGPoint(x:20,y:82)] {
                precondition(picker.index(point,in:keySize) == nil)
            }
        }
        precondition(PunctuationPicker("abc.").primary == ".")
        print("Custom characters, emoji, tap targets and popup cancellation passed")
        let prefsFolder = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:prefsFolder) }
        let file = prefsFolder.appending(path:"Preferences/keyboard.plist")
        let absent = try KeyboardPreferences.load(from:file)
        precondition(absent == nil)
        for (marks,expected) in [(PunctuationPicker.previousStandard,PunctuationPicker.standard),(":.?",":.?"),("$!@#,'.?","$!@#,'.?")] {
            try KeyboardPreferences(punctuation:marks,popupVersion:4).save(to:file)
            var current = try KeyboardPreferences.load(from:file)!
            precondition(current.punctuation == expected)
            current.punctuation = PunctuationPicker.previousStandard
            try current.save(to:file)
            let reloaded = try KeyboardPreferences.load(from:file)
            precondition(reloaded?.punctuation == PunctuationPicker.previousStandard)
        }
        try KeyboardPreferences(punctuation:"@#$!?',.",popupVersion:3).save(to:file)
        let migrated = try KeyboardPreferences.load(from:file)
        precondition(migrated?.punctuation == PunctuationPicker.standard)
        for (old,expected) in [("!@#,'.?",PunctuationPicker.standard),("$!@#,'.?",PunctuationPicker.standard),(":.?","$:.?"),("$.?","$.?"),(custom,custom)] {
            try KeyboardPreferences(punctuation:old,popupVersion:nil).save(to:file)
            var upgraded = try KeyboardPreferences.load(from:file)!
            precondition(upgraded.punctuation == expected)
            upgraded.punctuation = old
            try upgraded.save(to:file)
            let saved = try KeyboardPreferences.load(from:file)
            precondition(saved?.punctuation == old)
        }
        print("Dollar key, old layouts, full popup and manual removal passed")
        var prefs = KeyboardPreferences(theme:3,paused:true,live:false,steady:true,delete:false,cycle:false)
        precondition(prefs.value(.words) == 6 && History().shortcutLabel == ",")
        for invalid in ["","ab"," ","\n"] { precondition(KeyboardPreferences.keyLabel(invalid) == ",") }
        for key in ["@", "é", "👨‍👦", "🇨🇦", "7", "’"] {
            precondition(KeyboardPreferences.keyLabel(key) == key)
        }
        precondition(prefs.showDigits)
        prefs.numberRow = false
        prefs.shortcut = "👨‍👦"
        prefs.punctuation = custom
        let groupedSettings = [SwipeSetting.words,.recall,.keyHeight,.landscapeHeight] + SwipeSetting.timing + SwipeSetting.aiOptions
        precondition(groupedSettings == SwipeSetting.allCases && Set(groupedSettings).count == groupedSettings.count)
        for setting in SwipeSetting.allCases { prefs.numbers[setting.rawValue] = setting.spec.range.upperBound }
        try prefs.save(to:file)
        let loaded = try KeyboardPreferences.load(from:file)!
        precondition(loaded == prefs)
        var prior = History()
        prior.accept("word",after:"my",trace:Recognizer.path("word"),rejected:"ward")
        func oldSave<T:Codable>(_ value:T) throws -> T {
            let data = try PropertyListEncoder().encode(value)
            var fields = try PropertyListSerialization.propertyList(from:data,format:nil) as! [String:Any]
            fields["strategy"] = "path"
            let legacy = try PropertyListSerialization.data(fromPropertyList:fields,format:.binary,options:0)
            return try PropertyListDecoder().decode(T.self,from:legacy)
        }
        let legacyPrefs = try oldSave(prefs)
        do {
            var source = legacyPrefs
            source.learningLimits = ["words":1000,"pairs":50000]
            source.editedAt = Date()
            let data = try PropertyListEncoder().encode(source)
            let restored = try PropertyListDecoder().decode(KeyboardPreferences.self,from:data)
            precondition(restored == source)
            precondition(KeyboardPreferences.syncAction(local:nil,remote:nil) == .keep)
            precondition(KeyboardPreferences.syncAction(local:nil,remote:restored) == .restore)
            precondition(KeyboardPreferences.syncAction(local:legacyPrefs,remote:restored) == .restore)
            precondition(KeyboardPreferences.syncAction(local:source,remote:legacyPrefs) == .publish)
            precondition(KeyboardPreferences.syncAction(local:source,remote:restored) == .keep)
            var recipient = History()
            recipient.counts = Dictionary(uniqueKeysWithValues:(0..<1005).map { ("key"+String($0),$0+1) })
            recipient.use(restored)
            precondition(recipient.counts.count == 1000 && recipient.counts["key0"] == nil && recipient.pairLimit == 50000)
            print("Settings sync, fresh phone, legacy upgrade, conflict resolution and automatic limit reduction passed")
        }
        precondition(legacyPrefs.strategy == .path && legacyPrefs.numbers == prefs.numbers)
        precondition(History().swipeStrategy == .path && KeyboardPreferences().effectiveStrategy == .path)
        var explicitList = KeyboardPreferences(strategy:.list)
        try explicitList.save(to:file)
        let savedList = try KeyboardPreferences.load(from:file)
        precondition(savedList?.effectiveStrategy == .list)
        explicitList.numbers = ["words":9,"context":42]
        explicitList.resetSwipes(includeAI:false)
        precondition(explicitList.effectiveStrategy == .list && explicitList.numbers == ["context":42])
        explicitList.resetSwipes()
        precondition(explicitList.effectiveStrategy == .path)
        let original = prior
        prior = try oldSave(prior)
        prior.use(loaded)
        precondition(prior.shortcutLabel == "👨‍👦")
        prior.use(KeyboardPreferences(shortcut:";",punctuationOnly:true))
        precondition(prior.shortcutLabel == ";" && prior.paused)
        precondition(prior.punctuation == custom)
        prior.use(KeyboardPreferences(punctuationOnly:true,punctuation:".!"))
        precondition(prior.punctuation == ".!" && prior.themeID == 3 && prior.paused)

        precondition(prior.counts == original.counts && prior.rejections == original.rejections && prior.shapes == original.shapes)
        precondition(prior.paused && prior.steadier && prior.useModel == false && !prior.swipeDeleteEnabled && prior.cycleEnabled == false && prior.themeID == 3)
        for setting in SwipeSetting.allCases { precondition(prior.value(setting) == setting.spec.range.upperBound) }
        let arcade = KeyboardPreferences(themeOnly:true,theme:16)
        try arcade.save(to:file)
        prior.use(try KeyboardPreferences.load(from:file)!)
        precondition(Palette.lookup(prior.themeID).name == "Arcade" && prior.paused && prior.useModel == false && prior.slots == 10)
        precondition(prior.counts == original.counts)
        prior.eraseLearning()
        precondition(prior.counts.isEmpty && prior.rejections.isEmpty && prior.shapes.isEmpty && prior.paused && prior.themeID == 16)
        prefs.resetSwipes()
        try prefs.save(to:file)
        let resetPrefs = try KeyboardPreferences.load(from:file)!
        precondition(resetPrefs.numbers == ["keyHeight":80,"landscapeHeight":80] && resetPrefs.delete && resetPrefs.cycle && resetPrefs.theme == 3 && !resetPrefs.live)
        print("Shared settings, private learning, erase and swipe defaults passed")
        let engine = Recognizer(try String(contentsOfFile:"words.txt",encoding:.utf8),casing:try String(contentsOfFile:"casing.txt",encoding:.utf8))
        precondition(SwipeTrial.suite.count == 40)
        for trial in SwipeTrial.suite {
            let previous = String(trial.text.split(separator:" ").last!).lowercased()
            let matches = engine.matches(trial.trace,history:History(),previous:previous)
            let ranked = matches.map(\.word)
            precondition(!ranked.isEmpty && trial.score(ranked).first == ranked.first)
            precondition(trial.score([trial.target]).rank == 1 && trial.score([]).rank == 0)
            precondition(trial.score(Array(repeating:"wrong",count:6)+[trial.target]).rank == 0)
            let noReply = SwipePicks.check("",candidates:ranked,trace:trial.trace,history:History())
            precondition(noReply.ranked == ranked && noReply.accepted.isEmpty)
            if ranked.first != trial.target { print("Trial miss",trial.target,ranked.prefix(4)) }
        }
        let words = "hello tomorrow please keyboard thanks lunch sorry tonight swipe typing you the good dinner world morning home work school friend coffee family favourite happy groceries colour today yesterday pickup phone late soon park book busy question weather call appointment ready".split(separator:" ").map(String.init)
        var first = 0, three = 0
        let timer = Date()
        for word in words {
            let path = Recognizer.path(word).enumerated().map { i,p in
                CGPoint(x:p.x+0.27*sin(Double(i)+1),y:p.y+0.24*cos(Double(i)*2))
            }
            let results = engine.rank(path,history:History(),previous:"")
            if results.first == word { first += 1 } else { print(word,results.prefix(3)) }
            if results.prefix(3).contains(word) { three += 1 }
        }
        print("Synthetic swipes: first \(first)/\(words.count), top three \(three)/\(words.count), \(Int(Date().timeIntervalSince(timer)*1000)) ms total")
        precondition(three >= 33)
        let path = Recognizer.path("good")
        var h = History()
        precondition(engine.rank(path,history:h,previous:"very").first == "good")
        precondition(engine.rank(path,history:h,previous:"my").first == "god")
        precondition(engine.rank([],history:h,previous:"").isEmpty)
        precondition(h.add("Zelvio") && !h.add("bad123"))
        let offset = Recognizer.path("zelvio").map { CGPoint(x:$0.x+0.6,y:$0.y+0.4) }
        h.accept("zelvio",after:"",trace:offset)
        precondition(h.offset.x > 0 && h.shapes["zelvio"]?.count == 24)
        precondition(engine.rank(offset,history:h,previous:"").first == "zelvio")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        do {
            let d = Mock()
            let k = KeyboardSession(document:d,store:.playground,model:engine)
            k.tapRunner = { _,_,_,_ in preconditionFailure("Unexpected prediction in landscape") }
            k.refresh()
            precondition(k.boardHeight(wide:false) == 7 * 44)
            k.adjust(.keyHeight,by:-100)
            precondition(k.boardHeight(wide:false) == 7 * 16)
            k.adjust(.keyHeight,by:100)
            precondition(k.boardHeight(wide:false) == 7 * 80)
            k.adjust(.keyHeight,by:-32)
            k.resetSwipeSettings()
            precondition(k.boardHeight(wide:false) == 7 * 48)
            var previewPrefs = KeyboardPreferences()
            precondition(!previewPrefs.previewRight)
            precondition(previewPrefs.tapBubbles)
            precondition(previewPrefs.portraitBubbles && previewPrefs.portraitDirection == .top)
            previewPrefs.portraitDirection = .bottom
            previewPrefs.portraitBubbles = false
            for side in PortraitPreview.allCases {
                let p = side.centre(at:CGPoint(x:150,y:150),in:CGSize(width:300,height:300),row:44)
                precondition((p.x < 150) == (side == .left) && (p.x > 150) == (side == .right))
                precondition((p.y < 150) == (side == .top) && (p.y > 150) == (side == .bottom))
                let edge = side.centre(at:CGPoint(x:8,y:8),in:CGSize(width:320,height:96),row:16)
                precondition(edge.x >= 26 && edge.y >= 26 && edge.y <= 70)
            }
            previewPrefs.tapBubbles = false
            previewPrefs.previewRight = true
            previewPrefs.resetSwipes()
            precondition(previewPrefs.previewRight && !previewPrefs.tapBubbles)
            precondition(!previewPrefs.portraitBubbles && previewPrefs.portraitDirection == .bottom)
            let size = CGSize(width:620,height:44)
            for i in 0..<31 {
                let p = CGPoint(x:10 + i*20,y:22)
                precondition(LandscapePreview.index(p,size:size,count:31) == i)
            }
            precondition(LandscapePreview.index(CGPoint(x:100,y:-1),size:size,count:31) == nil)
            precondition(LandscapePreview.index(CGPoint(x:620,y:22),size:size,count:31) == nil)
            for right in [false,true] {
                let mid = LandscapePreview.centre(key:300,width:620,bubble:66,right:right)
                precondition((mid > 300) == right)
                precondition(LandscapePreview.centre(key:10,width:620,bubble:66,right:right) > 43)
                precondition(LandscapePreview.centre(key:610,width:620,bubble:66,right:right) < 577)
            }
            for text in [PunctuationPicker.standard,".?",",.","€!#$%-'.?"] {
                let original = PunctuationPicker(text)
                let panel = original.compactPanel
                precondition(panel.tap <= 1 && panel.options[panel.tap] == ".")
                precondition(Set(panel.options) == Set(original.options))
                for i in panel.options.indices {
                    let point = CGPoint(x:(CGFloat(i-panel.tap)+0.5)*50,y:20)
                    precondition(panel.index(point,in:CGSize(width:50,height:44)) == i)
                }
            }
            precondition(PunctuationPicker().compactPanel.text.hasPrefix(",.?"))
            let marks = PunctuationPicker().landscapeOptions
            precondition(marks.count == 17 && Set(marks).count == 17)
            precondition([".", "?", "@", "#", "(", "/", ":"].allSatisfy(marks.contains))
            let customMarks = PunctuationPicker("€.?")
            precondition(customMarks.landscapeOptions.starts(with:customMarks.options))
            precondition(customMarks.landscapeOptions.contains("€"))
            k.setLandscape(true)
            precondition(k.boardHeight(wide:true) == 44 && k.barItems.isEmpty)
            k.adjust(.landscapeHeight,by:-100)
            precondition(k.boardHeight(wide:true) == 16)
            k.adjust(.landscapeHeight,by:100)
            k.resetSwipeSettings()
            precondition(k.boardHeight(wide:true) == 80)
            k.shift = true
            for c in "abc 123." { k.type(String(c)); k.refresh() }
            k.erase()
            k.type("\n")
            k.swipe(Recognizer.path("good"))
            precondition(d.beforeCursor == "Abc 123\n" && k.barItems.isEmpty && k.history.counts.isEmpty)
            k.tapRunner = { _,_,_,_ in ("","") }
            d.beforeCursor = ""
            k.setLandscape(false)
            precondition(k.boardHeight(wide:false) == 7 * 48)
            k.adjust(.keyHeight,by:-4)
            precondition(!k.topItems.isEmpty && k.boardHeight(wide:false) == 308)
        }
        for layout in LandscapeLayout.allCases {
            var prefs = KeyboardPreferences()
            precondition(prefs.landscapeLayout == .strip)
            prefs.landscapeLayout = layout
            prefs.resetSwipes()
            let saved = try PropertyListDecoder().decode(KeyboardPreferences.self,from:PropertyListEncoder().encode(prefs))
            precondition(saved.landscapeLayout == layout)
            for supported in [true,false] {
                let store = LocalStore(file:folder.appendingPathComponent(UUID().uuidString))
                var history = History()
                history.use(saved)
                try store.save(history)
                let d = Mock()
                let k = KeyboardSession(document:d,store:store,model:engine,modelSupported:supported)
                k.tapRunner = { _,_,_,_ in ("","") }
                k.setLandscape(true)
                precondition(k.landscape == layout)
                if layout == .compact {
                    k.tapRunner = { _,_,_,_ in preconditionFailure("AI in compact keyboard") }
                    precondition(!k.showsNumberRow && !k.showsSecondRow && k.typingRows == 4)
                    precondition(k.boardHeight(wide:true) == 4 * 44)
                    k.shortcutKey(held:false)
                    precondition(k.emojiQuery != nil && k.typingRows == 4)
                    k.endEmoji()
                    precondition(!k.topItems.isEmpty && k.secondItems.isEmpty)
                    k.type("h")
                    precondition(d.beforeCursor == "h")
                    k.toggleSymbols()
                    precondition(k.symbols && !k.showsNumberRow && k.typingRows == 4)
                    k.type("5")
                    precondition(d.beforeCursor == "h5")
                    k.toggleSymbols()
                    k.erase()
                    k.erase()
                    k.swipe(Recognizer.path("hello"))
                    precondition(d.beforeCursor.lowercased().contains("hello"))
                    precondition(k.secondItems.isEmpty && k.topItems.count <= k.history.slots)
                    k.tapRunner = { _,_,_,_ in ("","") }
                } else if layout == .full {
                    precondition(k.showsNumberRow && k.showsSecondRow && k.typingRows == 7)
                    precondition(k.boardHeight(wide:true,screenHeight:360) == floor(360 * CGFloat(0.7)))
                    k.numberRowEnabled = false
                    precondition(!k.showsNumberRow && k.typingRows == 6)
                } else { precondition(k.landscapeStrip) }
                k.setLandscape(false)
                precondition(k.showsSecondRow && k.showsNumberRow == (layout != .full))
            }
        }
        try await testRevisit(engine,folder.appendingPathComponent("revisit"))
        try await testSwipeBoundary(engine,folder.appendingPathComponent("boundary"))
        try await testNextWordMode(engine,folder.appendingPathComponent("next-mode"))
        try await testTypos(engine,folder.appendingPathComponent("typos"))
        try await testNumbers(engine,folder.appendingPathComponent("number-test"))
        try await testLongContext(engine,folder.appendingPathComponent("long-context"))
        try await testAIProgress(engine,folder.appendingPathComponent("progress"))
        try testCompactAndDelete(engine,folder.appendingPathComponent("compact"))
        for name in ["Sunshine","TOPBOX"] {
            let doc = Mock()
            let k = KeyboardSession(document:doc,store:.playground,model:Recognizer(name.lowercased()+" 100"),modelSupported:false)
            precondition(k.confettiWords == "Topbox")
            if name == "Sunshine" { k.confettiWords = "sunshine, Rainbow" }
            for c in "x"+name+" " { k.type(String(c)) }
            precondition(k.celebration == 0)
            for c in name { k.type(String(c)) }
            precondition(k.celebration == 1)
            k.type(" ")
            k.refresh()
            precondition(k.celebration == 1)
            k.swipe(Recognizer.path(name))
            precondition(k.celebration == 2 && doc.beforeCursor.lowercased().hasSuffix(name.lowercased()+" "))
            k.confettiWords = ""
            for c in name { k.type(String(c)) }
            precondition(k.celebration == 2)
        }
        print("Confetti triggers on taps and swipes, skips embedded names and refreshes")
        try testStarters(engine,folder.appendingPathComponent("starters"))
        testEmoji(engine,folder.appendingPathComponent("emoji"))
        let titles = ["First","Second","Third"]
        let bookmark = TipPosition.save(title:"Third",day:50)
        precondition(TipPosition.index(bookmark,day:50,titles:titles) == 2)
        precondition(TipPosition.index(bookmark,day:51,titles:titles) == 0)
        precondition(TipPosition.index(bookmark,day:55,titles:titles) == 1)
        precondition(TipPosition.index(bookmark,day:50,titles:titles.reversed()) == 0)
        precondition(TipPosition.index("",day:50,titles:titles) == 2)
        print("Tip position survives relaunch, wraparound, missed days and reordering")
        try await testSteering(engine,folder.appendingPathComponent("steering-test"))
        try await testLocalPhone(engine,folder.appendingPathComponent("local-phone"))
        try await testCancel(engine,folder.appendingPathComponent("cancel-test"))
        try await testSplit(engine,folder.appendingPathComponent("delay-test"))
        try testReportSections()
        try testCapacity(folder.appendingPathComponent("capacity"))
        try await testForget(engine,folder.appendingPathComponent("forget"))
        try await testHiddenWords(engine,folder.appendingPathComponent("hidden-words"))
        do {
            let testStore = LocalStore.playground
            let draft = Mock()
            let debug = KeyboardSession(document:draft,store:testStore,model:engine)
            debug.toggleModel()
            debug.setRecording(UUID())
            for c in "configurable " { debug.type(String(c)) }
            debug.swipe(Recognizer.path("coffee"))
            precondition(debug.history.counts["configurable"] == 1 && debug.reports.count == 1)
            debug.reloadSettings()
            precondition(debug.history.counts["configurable"] == 1)
            precondition(!FileManager.default.fileExists(atPath:testStore.file.path))
            precondition(!FileManager.default.fileExists(atPath:testStore.file.appendingPathExtension("reports").path))
            let fresh = KeyboardSession(document:draft,store:testStore,model:engine)
            precondition(fresh.history.counts.isEmpty && fresh.reports.isEmpty)
            print("Playground uses isolated test learning and reports with no files")
        }
        try testCorrections(folder)
        try testSwipeEndings(folder)
        try testRecentAdditions(engine,folder.appendingPathComponent("recent"))
        try await testWordLearning(engine,folder.appendingPathComponent("word-learning"))
        try await testLiteral(engine,folder.appendingPathComponent("literal-test"))
        try await testSpelling(engine,folder.appendingPathComponent("case-test"))
        try await testPrefixRetry(folder.appendingPathComponent("prefix-retry"))
        try await testTapAI(engine,folder.appendingPathComponent("tap-ai"))
        let field = Mock()
        let symbols = KeyboardSession(document:field,store:LocalStore(file:folder.appendingPathComponent("symbols")),model:engine)
        precondition(symbols.showsNumberRow)
        symbols.shift = true
        symbols.toggleSymbols()
        precondition(!symbols.shift && symbols.symbolPage == .punctuation)
        for page in KeyboardSession.SymbolPage.allCases {
            precondition(symbols.symbolPage == page && symbols.showsNumberRow)
            let rows = [KeyboardSession.SymbolPage.brackets,page.middle,KeyboardSession.SymbolPage.common]
            precondition(rows.map { $0.count } == [10,10,5])
            precondition(Set(rows.joined()).count == 25)
            for mark in rows.joined() {
                field.beforeCursor = ""
                symbols.type(String(mark))
                precondition(field.beforeCursor == String(mark))
            }
            symbols.switchSymbols()
        }
        precondition(symbols.symbolPage == .punctuation)
        symbols.switchSymbols()
        symbols.toggleSymbols()
        precondition(!symbols.symbols && symbols.showsNumberRow)
        symbols.toggleSymbols()
        precondition(symbols.symbolPage == .punctuation)
        symbols.close()
        field.beforeCursor = ""
        print("Both symbol pages, 50 symbol positions and return to letters passed")
        let mixed = KeyboardSession(document:field,store:LocalStore(file:folder.appendingPathComponent("mixed")),model:engine)
        for letter in "hello" { mixed.type(String(letter)) }
        mixed.swipe(Recognizer.path("world"))
        precondition(field.beforeCursor == "hello world ")
        mixed.eraseWord()
        precondition(field.beforeCursor == "hello")
        mixed.swipe(Recognizer.path("good"))
        mixed.choose("god")
        precondition(field.beforeCursor == "hello god ")
        mixed.type("!")
        precondition(field.beforeCursor == "hello god!")
        mixed.swipe(Recognizer.path("hello"))
        precondition(field.beforeCursor == "hello god! Hello ")
        mixed.eraseWord()
        for prefix in ["hello ","hello  ","hello\n","(","hello-","we'","@"] {
            mixed.close()
            field.beforeCursor = prefix
            mixed.swipe(Recognizer.path("world"))
            precondition(field.beforeCursor.lowercased() == prefix+"world ")
            mixed.eraseWord()
            precondition(field.beforeCursor == prefix)
        }
        field.beforeCursor = "mail"
        field.allowsWordSpacing = false
        mixed.swipe(Recognizer.path("world"))
        precondition(field.beforeCursor == "mailworld ")
        mixed.close()
        field.allowsWordSpacing = true
        field.beforeCursor = ""
        print("Tap to swipe spacing, correction, punctuation, no duplicate space and undo passed")
        let logged = KeyboardSession(document:field,store:LocalStore(file:folder.appendingPathComponent("report-test")),model:engine)
        logged.nextWordMode = false
        logged.modelRunner = { _,_,_,_,_ in ("god, good, god, x, 45","") }
        field.beforeCursor = "test very "
        logged.swipe(path)
        logged.eraseWord()
        precondition(logged.reports.isEmpty && !logged.recording)
        let reportSession = UUID()
        let archiveStore = LocalStore(file:folder.appendingPathComponent("report-test"))
        let archiveURL = archiveStore.file.appendingPathExtension("reports")
        func reopened(_ end:UUID?) -> KeyboardSession {
            let session = KeyboardSession(document:field,store:archiveStore,model:engine)
            session.setRecording(end)
            return session
        }
        logged.setRecording(reportSession)
        logged.swipe(path)
        try await Task.sleep(for:.milliseconds(70))
        let firstReport = logged.reports[0]
        precondition(firstReport.swipePath == Recognizer.route(path) && firstReport.text.contains("Path included in AI prompt: Condensed"))
        precondition(firstReport.context == "test very" && firstReport.prompt.contains("test very ___") && firstReport.prompt.contains("Condensed swipe path: "+Recognizer.condensedRoute(path)) && !firstReport.prompt.contains(Recognizer.route(path)))
        precondition(firstReport.raw.hasPrefix("god") && firstReport.accepted == ["god","good"] && firstReport.rejected.count == 3)
        precondition(firstReport.local.first == "good" && firstReport.order.prefix(2) == ["good","god"])
        precondition(firstReport.sent?.first == "good 100" && firstReport.prompt.contains("good 100"))
        precondition(firstReport.elapsed != nil && firstReport.text.contains(SwipePrompt.instructions))
        logged.choose("god")
        precondition(logged.reports[0].selection == "Tapped · god")
        let restored = reopened(reportSession)
        precondition(restored.reports.first?.text == logged.reports[0].text && !restored.reportStorageError)
        precondition(restored.reports.first?.condensedPath == Recognizer.condensedRoute(path))
        precondition(restored.reports.first?.id == firstReport.id && restored.reports.first?.swipePath == firstReport.swipePath)
        logged.mode = .reports
        let initialField = field.documentID
        field.documentID = UUID()
        precondition(!logged.insertReport(firstReport.id,into:initialField))
        field.selected = true
        precondition(!logged.insertReport(firstReport.id,into:field.documentID))
        field.selected = false
        field.beforeCursor = ""
        precondition(logged.insertReport(firstReport.id,into:field.documentID))
        precondition(field.beforeCursor == logged.reports[0].text)
        field.beforeCursor = "very "
        logged.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(820))
        logged.swipe(path)
        precondition(logged.reports.first?.selection.hasPrefix("Held") == true && logged.reports[0].raw.hasPrefix("god"))
        logged.eraseWord()
        precondition(logged.reports[0].selection == "Undone")
        logged.swipe(path)
        try await Task.sleep(for:.milliseconds(100))
        precondition(logged.reports[0].raw.hasPrefix("god") && logged.reports[0].status == "AI matched")
        logged.touchBegan()
        precondition(logged.reports[0].status == "AI matched" && logged.modelPick == nil)
        logged.eraseWord()
        logged.modelRunner = { _,_,_,_,_ in
            try? await Task.sleep(for:.milliseconds(400))
            return ("coffee","")
        }
        logged.swipe(path)
        try await Task.sleep(for:.milliseconds(180))
        precondition(logged.reports[0].status == "Waiting")
        logged.eraseWord()
        logged.swipe(path)
        logged.touchBegan()
        precondition(logged.reports[0].status.contains("Cancelled"))
        logged.eraseWord()
        logged.setStrategy(.list)
        logged.swipe(path)
        precondition(logged.reports[0].swipePath == Recognizer.route(path) && !logged.reports[0].prompt.contains("swipe path:") && logged.reports[0].condensedPath == Recognizer.condensedRoute(path))
        logged.eraseWord()
        logged.toggleModel()
        for n in 0...51 {
            field.beforeCursor = "test \(n) "
            logged.swipe(path)
            logged.eraseWord()
        }
        precondition(logged.reports[0].condensedPath == Recognizer.condensedRoute(path) && logged.reports[0].prompt.isEmpty)
        precondition(logged.reports.count == 50 && logged.reports.last?.context == "test 2")
        precondition(reopened(reportSession).reports.count == 50)
        logged.clearReports()
        precondition(reopened(reportSession).reports.isEmpty && !FileManager.default.fileExists(atPath:archiveURL.path))
        precondition(logged.reports.isEmpty && logged.recording)
        logged.swipe(path)
        precondition(logged.reports.count == 1 && reopened(reportSession).reports.count == 1)
        logged.setRecording(nil)
        precondition(logged.reports.isEmpty && !logged.recording)
        precondition(!FileManager.default.fileExists(atPath:archiveURL.path))
        logged.setRecording(reportSession)
        logged.swipe(path)
        precondition(reopened(UUID()).reports.isEmpty)
        precondition(!FileManager.default.fileExists(atPath:archiveURL.path))
        let legacyDiagnostics = try PropertyListEncoder().encode(["end":Date()])
        let old = try PropertyListDecoder().decode(DiagnosticSettings.self,from:legacyDiagnostics)
        precondition(old.recordingID == nil)
        print("Private archive, restart, selection, 50 cap, clear, disable, new recording and old settings passed")
        print("Swipe diagnostics, response and rejection detail, held and tapped choices, undo, cancellation, pending requests and consent passed")
        let store = LocalStore(file:folder.appendingPathComponent("history"))
        let d = Mock()
        let s = KeyboardSession(document:d,store:store,model:engine)
        s.nextWordMode = false
        let left = CGSize(width:-95,height:4)
        for (input,expected) in [
            ("hello world   ","hello "),("hello world!","hello "),("I can’t","I "),
            ("my mother-in-law","my "),("café",""),("a 👩‍💻 ","a "),("a,b","a,"),
            ("one\ntwo","one\n"),("one\n   ","one\n"),("one\n","one"),("","")
        ] {
            d.beforeCursor = input
            s.releaseDelete(left,moved:true)
            precondition(d.beforeCursor == expected)
        }
        d.beforeCursor = "one two"
        s.releaseDelete(.zero,moved:true)
        s.releaseDelete(CGSize(width:-34,height:50),moved:true)
        s.releaseDelete(CGSize(width:40,height:2),moved:true)
        precondition(d.beforeCursor == "one two")
        s.setSwipeDelete(false)
        let disabled = try store.load()
        precondition(!disabled.swipeDeleteEnabled)
        s.releaseDelete(left,moved:true)
        precondition(d.beforeCursor == "one two")
        s.releaseDelete(.zero,moved:false)
        precondition(d.beforeCursor == "one tw")
        s.resetSwipeSettings()
        s.releaseDelete(left,moved:true)
        precondition(d.beforeCursor == "one ")
        s.swipe(path)
        s.releaseDelete(left,moved:true)
        precondition(d.beforeCursor == "one " && s.history.counts.isEmpty)
        s.close()
        d.beforeCursor = ""
        print("Delete gesture, cancellation, word boundaries, toggle, tap and swipe undo passed")
        let livePath = Recognizer.path("hello")
        let partial = Array(livePath.prefix(2))
        let clock = ContinuousClock()
        let begin = clock.now
        s.previewSwipe(partial)
        for _ in 0..<100 where s.liveGuesses.isEmpty { try await Task.sleep(for:.milliseconds(5)) }
        let firstTime = begin.duration(to:clock.now)
        let initial = s.liveGuesses
        precondition(!initial.isEmpty && initial.count == 6 && initial.first != "hello")
        for n in 3...livePath.count { s.previewSwipe(Array(livePath.prefix(n))) }
        for _ in 0..<100 where s.liveGuesses.first != "hello" { try await Task.sleep(for:.milliseconds(5)) }
        precondition(s.liveGuesses.first == "hello" && s.choices.isEmpty)
        print("Preview", initial.first!, "→", s.liveGuesses.first!, "first visible to test",firstTime,"total",begin.duration(to:clock.now))
        precondition(d.beforeCursor.isEmpty && s.history.counts.isEmpty)
        s.previewSwipe(path)
        s.endPreview()
        try await Task.sleep(for:.milliseconds(100))
        precondition(s.liveGuesses.isEmpty && d.beforeCursor.isEmpty)
        s.previewSwipe(livePath)
        s.swipe(path)
        let committed = s.choices
        try await Task.sleep(for:.milliseconds(100))
        precondition(s.liveGuesses.isEmpty && s.choices == committed && d.beforeCursor == "Good ")
        s.previewSwipe(livePath)
        try await Task.sleep(for:.milliseconds(100))
        precondition(s.liveGuesses.first == "hello" && s.choices == committed && s.history.counts.isEmpty)
        s.endPreview()
        s.eraseWord()
        precondition(d.beforeCursor.isEmpty)
        let localOrder = ["proceeded","processed","private","primate","processes","prelate","prized","porridge","pfizer","protege"]
        let shortReply = ["porridge","primate","protege"]
        let merged = SwipePicks.merge(accepted:shortReply,local:localOrder)
        precondition(merged.prefix(6) == shortReply + ["proceeded","processed","private"])
        precondition(merged.count == localOrder.count && Set(merged) == Set(localOrder))
        let prompt = SwipePrompt.make("Can you make a",scored(localOrder),6)
        precondition(prompt.contains("Can you make a ___") && prompt.hasSuffix(scored(localOrder).map(\.label).joined(separator:", ")))
        print("Unfinished phrase prompt and short AI reply preserve private in slot six")
        let added = SwipePicks.check("coffee, planet, coffee, 121, hello",candidates:["code","cope"],trace:Recognizer.path("coffee"),history:History())
        precondition(added.accepted == ["coffee"] && added.ranked == ["coffee","code","cope"])
        let checked = SwipePicks.check("god,good,home,cheese,hat",candidates:["good","god"],trace:path,history:History())
        precondition(checked.accepted == ["god","good"])
        var corrected = History()
        corrected.accept("good",after:"very",trace:path,rejected:"god")
        precondition(corrected.penalty("god",Recognizer.sample(Recognizer.smooth(path))) > 0.32)
        precondition(SwipePicks.check("god,good",candidates:["good","god"],trace:path,history:corrected).accepted == ["god","good"])
        let milkTrace = [(241,1059),(282,1026),(351,990),(440,942),(421,942),(353,966),(296,983),(239,981),(186,963),(165,933),(132,917)].map {
            CGPoint(x:Double($0.0)/58.8,y:(Double($0.1)-865)/73)
        }
        let milkWords = engine.rank(milkTrace,history:History(),previous:"my")
        let milkScores = engine.matches(milkTrace,history:History(),previous:"my")
        precondition(milkScores.first?.score == 100 && milkScores.map(\.word) == milkWords)
        precondition(milkScores.map(\.score) == milkScores.map(\.score).sorted(by:>))
        var boosted = History()
        boosted.counts["coffee"] = 90
        boosted.pairs["my coffee"] = 20
        let personal = engine.matches(milkTrace,history:boosted,previous:"my")
        precondition(personal.first?.word == "coffee" && personal.first?.score == 100 && personal != milkScores)
        precondition(SwipeMatch(word:"tie",cost:-1,best:-1).score == 100)
        precondition(SwipeMatch(word:"near",cost:-0.98,best:-1).score == 98)
        precondition(SwipeMatch(word:"far",cost:30,best:-1).score == 0)
        precondition(engine.matches([],history:History(),previous:"").isEmpty)
        print("Combined match scores, personal boosts, ties and distance gaps passed",milkScores.map(\.label))
        var limited = History(strategy:.list)
        limited.tuning = [SwipeSetting.swipeCandidates.rawValue:1]
        let outside = SwipePicks.check("coffee",candidates:["code","coffee"],trace:Recognizer.path("coffee"),history:limited)
        precondition(outside.accepted.isEmpty && outside.rejected == ["coffee (outside supplied list)"])
        var withPath = limited
        withPath.strategy = .path
        let extra = SwipePicks.check("coffee",candidates:["code"],trace:Recognizer.path("coffee"),history:withPath)
        precondition(extra.accepted == ["coffee"])
        withPath.setHidden("coffee",true)
        precondition(SwipePicks.check("coffee",candidates:["code"],trace:Recognizer.path("coffee"),history:withPath).rejected == ["coffee (hidden)"])
        precondition(TapPrompt.matches("cold, coffee, tea",prefix:"co",count:6) == ["cold","coffee"])
        let strictDoc = Mock()
        let strict = KeyboardSession(document:strictDoc,store:LocalStore(file:folder.appendingPathComponent("strict")),model:engine)
        strict.nextWordMode = false
        strict.adjust(.candidates,by:-99)
        strict.tapRunner = { _,_,hints,_ in
            precondition(hints.scored.isEmpty && hints.shown.isEmpty)
            return ("tea, coexample, co","")
        }
        strict.setStrategy(.list)
        strictDoc.beforeCursor = "co"
        strict.refresh()
        try await Task.sleep(for:.milliseconds(300))
        precondition(strict.barItems.first?.label == "co" && strict.modelPick == "coexample")
        precondition(strict.choices.contains("coexample") && !strict.choices.contains("tea"))
        strict.close()
        strict.modelRunner = { _,matches,_,_,_ in
            precondition(matches.contains { $0.word == "coffee" })
            return ("coffee","")
        }
        strict.testModel()
        try await Task.sleep(for:.milliseconds(90))
        precondition(strict.sampleResult?.accepted == ["coffee"] && strict.sampleResult?.route == nil)
        print("Independent tap completions and strict swipe list, prefix filtering, sample passed")
        let milkPicks = SwipePicks.check("coffee,code",candidates:milkWords,trace:milkTrace,history:History())
        precondition(milkPicks.accepted.first == "coffee")
        print("Candidate limits, duplicate removal and correction without a veto passed")
        var ten = History()
        ten.tuning = ["words":10]
        let tenth = "x,x,x,x,x,x,x,x,x,good"
        precondition(SwipePicks.check(tenth,candidates:["good"],trace:path,history:ten).accepted == ["good"])
        precondition(SwipePicks.check(tenth,candidates:["good"],trace:path,history:History()).accepted == ["good"])
        let sampleDoc = Mock()
        sampleDoc.beforeCursor = "unrelated personal text"
        let sampleSession = KeyboardSession(document:sampleDoc,store:LocalStore(file:folder.appendingPathComponent("sample")),model:engine)
        sampleSession.setRecording(UUID())
        sampleSession.adjust(.context,by:-10)
        let settingsFile = folder.appendingPathComponent("shared/keyboard.plist")
        let selection = KeyboardPreferences(theme:16)
        try selection.immediateSettings(includeTheme:false).save(to:settingsFile)
        var beforeSetup = History()
        beforeSetup.paused = true
        beforeSetup.themeID = 3
        beforeSetup.use(try KeyboardPreferences.load(from:settingsFile)!)
        precondition(beforeSetup.paused && beforeSetup.themeID == 3)
        try selection.immediateSettings(includeTheme:true).save(to:settingsFile)
        beforeSetup.use(try KeyboardPreferences.load(from:settingsFile)!)
        precondition(beforeSetup.paused && beforeSetup.themeID == 16)
        sampleSession.adjust(.swipeCandidates,by:-98)
        sampleSession.modelRunner = { _,_,_,_,_ in ("Coffee, coffee, 42, planet","") }
        sampleSession.testModel()
        try await Task.sleep(for:.milliseconds(80))
        let detail = sampleSession.sampleResult!
        precondition(detail.route == Recognizer.condensedRoute(Recognizer.path("coffee")))
        precondition(detail.raw == "Coffee, coffee, 42, planet" && detail.accepted == ["coffee"])
        precondition(detail.rejected == ["coffee (duplicate)","42 (invalid word)","planet (poor swipe match)"])
        precondition(detail.context == "in my" && detail.candidates.count == 2 && detail.candidates.first?.hasSuffix(" 100") == true && detail.candidates.contains(where: { $0.hasPrefix("coffee ") }) && detail.requested == 12)
        precondition(detail.summary.contains("coffee") && detail.elapsed >= 0)
        sampleSession.readStrategy = { .list }
        sampleSession.modelRunner = { _,matches,_,_,_ in
            precondition(matches.contains { $0.word == "coffee" })
            return ("planet","")
        }
        sampleSession.testModel()
        precondition(sampleSession.sampleResult == nil)
        try await Task.sleep(for:.milliseconds(80))
        precondition(sampleSession.sampleResult?.summary.contains("No accepted words") == true && sampleSession.sampleResult?.route == nil)
        sampleSession.modelRunner = { _,_,_,_,_ in ("","Model unavailable") }
        sampleSession.testModel()
        try await Task.sleep(for:.milliseconds(80))
        precondition(sampleSession.sampleResult?.reason == "Model unavailable" && sampleSession.sampleResult?.raw == "")
        precondition(sampleSession.reports.isEmpty && sampleDoc.beforeCursor == "unrelated personal text")
        sampleSession.close()
        precondition(sampleSession.sampleResult == nil)
        print("AI sample raw reply, filtering, input limits, rerun, failure and isolation passed")

        // Both paths end on D, so the second preview keeps the first request alive.
        let delayedDoc = Mock()
        let delayed = KeyboardSession(document:delayedDoc,store:LocalStore(file:folder.appendingPathComponent("late-rank")),model:engine)
        delayed.nextWordMode = false
        delayed.setRecording(UUID())
        delayed.modelRunner = { _,words,_,_,_ in
            try? await Task.sleep(for:.milliseconds(250))
            return (words[0].word,"")
        }
        delayed.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(220))
        let firstLocal = delayed.liveGuesses
        let changedPath = Recognizer.path("food")
        delayed.previewSwipe(changedPath)
        try await Task.sleep(for:.milliseconds(100))
        let latestLocal = delayed.liveGuesses.prefix(6)
        precondition(firstLocal.first == "good" && latestLocal.first == "food")
        try await Task.sleep(for:.milliseconds(200))
        precondition(delayed.liveGuesses.prefix(6) == latestLocal && delayed.liveModelPick == (latestLocal.contains("good") ? nil : "good"))
        delayed.swipe(changedPath)
        precondition(delayed.reports.first?.local.first == "food" && delayed.choices.prefix(6) == latestLocal)
        precondition(delayed.reports.first?.sent?.first == "good 100")
        print("Held AI reply uses latest preview for local alternatives")
        var calls = [(String,[SwipeMatch],Int)]()
        let mock = Mock()
        let ai = KeyboardSession(document:mock,store:store,model:engine)
        ai.nextWordMode = false
        ai.modelRunner = { context,words,count,_,_ in
            calls.append((context,words,count))
            return ("god, good, gore, shoes, nonsense","")
        }
        mock.beforeCursor = "one two three four five six seven eight nine ten eleven twelve thirteen very "
        ai.toggleCycle()
        ai.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(300))
        precondition(calls.count == 1 && calls[0].0.split(separator:" ").count == 12 && calls[0].1.count == 100 && calls[0].2 == 6)
        ai.swipe(path)
        try await Task.sleep(for:.milliseconds(60))
        precondition(calls.count == 1 && ai.modelPick == "gore" && mock.beforeCursor.hasSuffix("good ") && ai.choices.prefix(2) == ["good","god"])
        ai.eraseWord()
        ai.toggleCycle()
        ai.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(300))
        precondition(ai.scanUsesModel && ai.scanIndex == nil && ai.liveGuesses.first == "good" && ai.liveGuesses[6] == "gore")
        ai.swipe(path)
        precondition(mock.beforeCursor.hasSuffix("good "))
        ai.eraseWord()
        ai.adjust(.words,by:-99)
        ai.adjust(.context,by:-99)
        ai.adjust(.swipeCandidates,by:99)
        let stored = try store.load()
        precondition(stored.value(.context) == 0 && stored.value(.swipeCandidates) == 100)
        ai.swipe(path)
        try await Task.sleep(for:.milliseconds(70))
        precondition(calls.last?.0 == "" && calls.last?.1.count == 100 && calls.last?.2 == 2)
        ai.eraseWord()
        ai.adjust(.words,by:99)
        ai.adjust(.context,by:99)
        ai.setStrategy(.list)
        ai.adjust(.swipeCandidates,by:-99)
        ai.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(850))
        precondition(ai.liveGuesses.first == "good" && calls.last?.1.count == 1 && calls.last?.2 == 10 && ai.liveGuesses.count == 10)
        ai.swipe(path)
        precondition(ai.modelPick == nil)
        ai.testModel()
        try await Task.sleep(for:.milliseconds(80))
        precondition(calls.last?.2 == 10 && calls.last?.1.count == 1 && calls.last?.1.first?.score == 100 && calls.last?.1.first?.word == "coffee")
        ai.resetSwipeSettings()
        precondition(ai.history.swipeStrategy == .path && ai.history.value(.swipeCandidates) == 100 && ai.history.value(.context) == 12)
        ai.eraseWord()
        ai.modelRunner = { _,_,_,_,_ in
            try? await Task.sleep(for:.milliseconds(2150))
            return ("god,good,gore","")
        }
        ai.swipe(path)
        let originalText = mock.beforeCursor
        let originalLocal = ai.localItems.prefix(ai.history.slots)
        try await Task.sleep(for:.milliseconds(2450))
        precondition(ai.modelPick == "gore" && mock.beforeCursor == originalText && ai.localItems.prefix(ai.history.slots) == originalLocal)
        print("Accepted delayed AI correction after two seconds without moving visible local words or changing text")
        ai.eraseWord()
        ai.modelRunner = { _,_,_,_,_ in
            try? await Task.sleep(for:.milliseconds(500))
            return ("god,good,gore","")
        }
        ai.adjust(.pause,by:-3)
        ai.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(420))
        precondition(ai.scanIndex == 0 && !ai.scanUsesModel && ai.liveGuesses.first == "good")
        ai.swipe(path)
        try await Task.sleep(for:.milliseconds(450))
        precondition(mock.beforeCursor.hasSuffix("good ") && ai.modelPick == "gore" && ai.heldChoice == "good")
        ai.eraseWord()
        ai.swipe(path)
        ai.choose("good")
        try await Task.sleep(for:.milliseconds(550))
        precondition(mock.beforeCursor.hasSuffix("good ") && ai.modelPick == nil)
        mock.beforeCursor = "very "
        ai.close()
        print("Late AI cannot overwrite a frozen preview or tapped choice")
        ai.modelRunner = { _,_,_,_,_ in
            try? await Task.sleep(for:.milliseconds(1740))
            return ("god,good,gore","")
        }
        ai.setRecording(UUID())
        ai.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(450))
        precondition(ai.scanIndex == 0 && !ai.scanUsesModel)
        try await Task.sleep(for:.milliseconds(1170))
        precondition(ai.scanIndex == 1 && !ai.scanUsesModel && ai.liveModelPick == nil)
        let locked = ai.liveGuesses
        let moved = Recognizer.path("hello")
        precondition(ai.swipeLocked)
        ai.previewSwipe(moved)
        precondition(ai.liveGuesses == locked && ai.scanIndex == 1)
        try await Task.sleep(for:.milliseconds(450))
        precondition(ai.scanIndex == 1 && ai.liveModelPick == "gore" && ai.liveGuesses.first == "good")
        precondition(ai.swipeLocked)
        ai.previewSwipe(moved)
        precondition(ai.liveGuesses[1] == "god" && ai.liveGuesses[6] == "gore" && mock.beforeCursor == "very ")
        ai.swipe(moved)
        precondition(mock.beforeCursor == "very god " && ai.reports.first?.accepted.first == "god")
        precondition(ai.liveModelPick == nil && !ai.swipeLocked && ai.choices.first == "good" && ai.heldChoice == "god" && ai.barItems[1].candidate == "god")
        precondition(ai.aiItems.first?.candidate == "gore")
        print("The AI row stays in place through cycling and selecting another word")
        ai.eraseWord()
        ai.modelRunner = { _,_,_,_,_ in
            try? await Task.sleep(for:.milliseconds(400))
            return ("unrelated","")
        }
        ai.previewSwipe(path)
        try await Task.sleep(for:.milliseconds(710))
        precondition(ai.scanIndex == 0 && !ai.scanUsesModel && ai.liveGuesses.first == "good")
        ai.endPreview()
        ai.clear()
        print("Immediate early AI, local countdown, 1740 ms AI handoff, locked movement before and after AI, rejection and lift passed")
        print("Early request reuse, context limits, candidate limits, persistence, hold and reset passed")
        precondition(s.history.value(.lockDelay) == SwipeSetting.lockDelay.spec.initial)
        precondition(s.history.slots == 6 && s.history.interval == 1)
        let scanStart = clock.now
        s.previewSwipe(livePath)
        try await Task.sleep(for:.milliseconds(850))
        let order = s.liveGuesses
        precondition(order.count == 6 && s.scanIndex == 0)
        var wobble = livePath
        wobble.append(CGPoint(x:livePath.last!.x+0.2,y:livePath.last!.y))
        s.previewSwipe(wobble)
        for index in [1,2,3,4,5,0,1,2] {
            let deadline = clock.now.advanced(by:.seconds(4))
            while s.scanIndex != index && clock.now < deadline { try await Task.sleep(for:.milliseconds(20)) }
            precondition(s.scanIndex == index && s.liveGuesses == order && d.beforeCursor.isEmpty)
            print("Highlight",index,"at",scanStart.duration(to:clock.now))
        }
        let labels = order.map { s.suggestion($0,live:true) }
        s.swipe(wobble)
        precondition(s.heldChoice == order[2] && s.scanIndex == nil && s.liveGuesses.isEmpty)
        precondition(d.beforeCursor == labels[2]+" ")
        s.refresh()
        s.applyModelPick(order[0],elapsed:100)
        precondition(d.beforeCursor == labels[2]+" " && s.heldChoice == order[2])
        precondition(Array(s.choices.prefix(6)) == order && s.barItems.prefix(6).map(\.label) == labels)
        s.eraseWord()
        precondition(s.heldChoice == nil && d.beforeCursor.isEmpty)
        print("Held slot three stays selected and in place through refresh and late AI until undo")
        s.previewSwipe(partial)
        let waitUntil = clock.now.advanced(by:.seconds(2))
        while s.scanIndex == nil && clock.now < waitUntil { try await Task.sleep(for:.milliseconds(10)) }
        precondition(s.scanIndex == 0 && !s.swipeLocked)
        s.previewSwipe(livePath)
        precondition(s.scanIndex == nil)
        s.endPreview()
        s.previewSwipe(partial)
        try await Task.sleep(for:.milliseconds(850))
        precondition(s.scanIndex == 0 && s.swipeLocked)
        let partialOrder = s.liveGuesses
        s.previewSwipe(livePath)
        try await Task.sleep(for:.milliseconds(100))
        precondition(s.scanIndex == 0 && s.liveGuesses == partialOrder)
        s.endPreview()
        s.previewSwipe(livePath)
        try await Task.sleep(for:.milliseconds(100))
        precondition(s.scanIndex == nil && s.liveGuesses.first == "hello")
        s.endPreview()
        try await Task.sleep(for:.milliseconds(700))
        precondition(s.scanIndex == nil && s.liveGuesses.isEmpty && d.beforeCursor.isEmpty)
        s.adjust(.seconds,by:-999)
        s.adjust(.words,by:999)
        s.adjust(.pause,by:-999)
        precondition(SwipeSetting.lockDelay.label(s.history.value(.lockDelay)) == "150 ms")
        s.adjust(.lockDelay,by:-999)
        let changed = try store.load()
        precondition(changed.value(.lockDelay) == 0)
        precondition(changed.interval == 0.5 && changed.slots == 10 && changed.value(.pause) == 3)
        s.previewSwipe(livePath)
        let immediateDeadline = clock.now.advanced(by:.seconds(2))
        while s.scanIndex == nil && clock.now < immediateDeadline { try await Task.sleep(for:.milliseconds(10)) }
        precondition(s.scanIndex == 0 && s.swipeLocked)
        try await Task.sleep(for:.milliseconds(600))
        precondition(s.scanIndex == 1 && s.liveGuesses.count == 10)
        s.endPreview()
        s.adjust(.lockDelay,by:999)
        precondition(SwipeSetting.lockDelay.label(s.history.value(.lockDelay)) == "500 ms")
        s.previewSwipe(livePath)
        try await Task.sleep(for:.milliseconds(600))
        precondition(s.scanIndex == 0 && !s.swipeLocked)
        try await Task.sleep(for:.milliseconds(300))
        precondition(s.swipeLocked)
        s.endPreview()
        s.toggleCycle()
        s.previewSwipe(livePath)
        try await Task.sleep(for:.milliseconds(550))
        precondition(s.scanIndex == nil && !s.liveGuesses.isEmpty)
        s.endPreview()
        s.resetSwipeSettings()
        precondition(s.history.value(.lockDelay) == SwipeSetting.lockDelay.spec.initial)
        precondition(s.history.slots == 6 && s.history.interval == 1)
        print("Settings range, persistence, ten suggestions, faster cycle, disable and reset passed")
        print("Preview updates, cancellation, untouched document and release races passed")
        s.swipe(path)
        precondition(d.beforeCursor=="Good ")
        s.eraseWord()
        precondition(d.beforeCursor.isEmpty && s.history.counts.isEmpty)
        s.swipe(path)
        s.choose("god")
        precondition(d.beforeCursor=="God " && s.history.counts["god"]==1)
        let fresh = KeyboardSession(document:d,store:store,model:engine)
        fresh.nextWordMode = false
        precondition(engine.rank(path,history:fresh.history,previous:"").first=="god")
        fresh.swipe(Recognizer.path("morning"))
        fresh.type(",")
        precondition(fresh.history.pairs["god morning"] == 1 && d.beforeCursor=="God morning,")
        fresh.swipe(path)
        d.documentID = UUID()
        let snapshot = d.beforeCursor
        fresh.choose("good")
        precondition(d.beforeCursor == snapshot)
        fresh.practice()
        fresh.swipe(path)
        fresh.review(false)
        precondition(fresh.attempts == 0)
        fresh.swipe(Recognizer.path("hello"))
        fresh.review(true)
        precondition(fresh.attempts == 1 && fresh.hits == 1 && snapshot == d.beforeCursor)
        fresh.toggleLearning()
        fresh.close()
        let counts = fresh.history.counts
        fresh.swipe(path)
        fresh.type(" ")
        precondition(counts == fresh.history.counts)
        fresh.clear()
        let cleared = try store.load()
        precondition(cleared.shapes.isEmpty && cleared.counts.isEmpty && cleared.pairs.isEmpty)
        precondition(Set(Palette.all.map { $0.id }).count == 20)
        d.beforeCursor = Palette.all[7].invitation
        fresh.refresh()
        precondition(fresh.pendingTheme?.id == 7)
        fresh.apply(Palette.all[7])
        let saved = try store.load()
        precondition(saved.themeID == 7)
        d.beforeCursor = ""
        fresh.close()
        for c in "hel" { fresh.type(String(c)) }
        precondition(fresh.choices.prefix(5).contains("hello"))
        fresh.choose("hello")
        precondition(d.beforeCursor == "Hello " && fresh.history.counts["hello"] == 1)
        fresh.type("!")
        precondition(d.beforeCursor == "Hello!")
        d.beforeCursor = ""
        fresh.close()
        fresh.swipe(Recognizer.path("hello"))
        fresh.type("'")
        precondition(d.beforeCursor == "Hello'")
        d.beforeCursor = "good "
        fresh.refresh()
        precondition(fresh.choices.first == "morning")
        fresh.choose("morning")
        precondition(d.beforeCursor == "good morning ")
        fresh.type("w")
        fresh.type("o")
        fresh.erase()
        precondition(d.beforeCursor == "good morning w" && fresh.choices.allSatisfy { $0.hasPrefix("w") })
        fresh.close()
        d.beforeCursor = ""
        fresh.swipe(path)
        fresh.eraseWord()
        for c in "god " { fresh.type(String(c)) }
        precondition(fresh.history.shapes["god"] != nil && fresh.history.rejections["good"] != nil)
        fresh.toggleModel()
        precondition(fresh.history.useModel == false)
        fresh.toggleModel()
        precondition(fresh.history.useModel == true)
        fresh.clear()
        for trial in ["apply","late","touch","moved","chosen","typed"] {
            fresh.clear()
            d.beforeCursor = "very "
            fresh.swipe(path)
            precondition(d.beforeCursor == "very good ")
            if trial == "touch" { fresh.touchBegan() }
            if trial == "moved" { d.documentID = UUID() }
            if trial == "chosen" { fresh.choose("good") }
            if trial == "typed" { fresh.type("x") }
            fresh.applyModelPick("gore",elapsed:trial == "late" ? 60000 : 450)
            if trial == "apply" || trial == "late" {
                precondition(d.beforeCursor == "very good " && fresh.modelPick == "gore")
                precondition(fresh.choices.prefix(2) == ["good","god"])
                fresh.choose("god")
                precondition(d.beforeCursor == "very god " && fresh.history.rejections["good"] != nil)
            } else {
                precondition(d.beforeCursor == (trial == "typed" ? "very good x" : "very good "))
            }
        }
        print("Model application, late reply, touch, document change, choice and typing guards passed")
        print("Palette transfer, tap completions, next word, punctuation, retyping and model switch passed")
        print("Context, custom words, undo, correction, persistence, training, pause and reset passed")
    }
}

struct SwipeTrial {
    let text:String
    let target:String
    let trace:[CGPoint]
    static let suite:[Self] = {
        let lines = [
            "I take milk with my coffee", "Can you make a private", "A couple of gift ideas",
            "Can you come up with clearer names", "Oh the change affects tap typing",
            "Put other punctuation to the left", "I take milk in my coffee", "Good morning",
            "Are you coming home", "Turn off the light", "I will see you tomorrow",
            "I am running late", "It's going to rain", "Meet you after school",
            "Let's grab lunch", "Give me a call", "I'm on my way to work",
            "Please send me a message", "What time is dinner", "Have a nice weekend",
            "Can you pick up groceries", "He is my best friend", "Happy birthday",
            "The weather is good", "I'll be there", "They took their", "Turn right",
            "Send me the photos", "I have a meeting", "I need to see a doctor",
            "Can you bring milk", "Don't miss the train", "Leave me a voicemail",
            "I forgot my headphones", "Take a quick selfie", "Open iPhone mirroring",
            "Make the delay configurable", "Three dots are called ellipses",
            "The layout is customizable", "Automate repetitive workflows"
        ]
        return lines.enumerated().map { i,line in
            let word = String(line.split(separator:" ").last!)
            let context = String(line.dropLast(word.count+1))
            var trace = [CGPoint]()
            if i == 0 {
                // Approximate centreline from the supplied coffee screenshot.
                for (x,y) in [(241,1059),(282,1026),(351,990),(440,942),(421,942),(353,966),(296,983),(239,981),(186,963),(165,933),(132,917)] {
                    trace.append(CGPoint(x:Double(x)/58.8,y:(Double(y)-865)/73))
                }
            } else {
                let jitter = [0.16,0.34,0.55,0.70][i%4]
                for (j,point) in Recognizer.path(word).enumerated() {
                    let seed = Double(i*13+j)
                    trace.append(CGPoint(x:point.x+jitter*sin(seed*1.73),y:point.y+jitter*cos(seed*2.21)))
                }
            }
            return Self(text:context,target:word,trace:trace)
        }
    }()
    struct Score {
        let first:String
        let rank:Int
        let ms:Int
        let fallback:Bool
        let issue:String
    }
    func score(_ words:[String],ms:Int = 0,fallback:Bool = false,issue:String = "") -> Score {
        let rank = words.prefix(6).firstIndex(of:target).map { $0+1 } ?? 0
        return Score(first:words.first ?? "—",rank:rank,ms:ms,fallback:fallback,issue:issue)
    }
}
