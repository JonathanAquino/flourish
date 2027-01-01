import SwiftUI

// Only the host app has the iCloud entitlement. Learning and diagnostics
// use other stores and never enter this preferences snapshot.
@MainActor private final class PreferenceSync:ObservableObject {
    static let shared = PreferenceSync()
    private let cloud = NSUbiquitousKeyValueStore.default
    private let key = "keyboardPreferences.v1"
    @Published private(set) var restored = 0
    @Published private(set) var issue:String?
    private init() {}

    func activate() {
        let available = cloud.synchronize()
        reconcile()
        if !available { issue = "iCloud is unavailable. Settings are saved locally." }
    }

    func reconcile() {
        do {
            let file = try KeyboardPreferences.file()
            let local = try KeyboardPreferences.load(from:file)
            let remote = try cloud.data(forKey:key).map {
                try PropertyListDecoder().decode(KeyboardPreferences.self,from:$0)
            }
            switch KeyboardPreferences.syncAction(local:local,remote:remote) {
            case .restore:
                guard let remote else { return }
                try remote.save(to:file)
                restored += 1
            case .publish:
                guard let local else { return }
                cloud.set(try PropertyListEncoder().encode(local),forKey:key)
            case .keep: break
            }
            issue = nil
        } catch { issue = "Couldn’t sync settings with iCloud. Reopen Flourish to retry." }
    }
    func receive(_ notification:Notification) {
        if notification.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int == NSUbiquitousKeyValueStoreQuotaViolationChange {
            issue = "iCloud settings storage is full. Changes stay on this device."
            return
        }
        reconcile()
    }
}

@main struct FlourishApp: App {
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Setup()
                .onReceive(NotificationCenter.default.publisher(for:NSUbiquitousKeyValueStore.didChangeExternallyNotification)) {
                    PreferenceSync.shared.receive($0)
                }
                .onChange(of:phase,initial:true) { _,phase in
                    if phase == .active { PreferenceSync.shared.activate() }
                }
        }
    }
}

private struct AuthorPortrait: View {
    let size:CGFloat
    var body:some View {
        Image("Jonathan").resizable().scaledToFill()
            .frame(width:size,height:size).clipShape(Circle())
            .overlay(Circle().strokeBorder(.primary.opacity(0.12),lineWidth:1))
            .accessibilityHidden(true)
    }
}

struct Setup: View {
    @State private var sample = ""
    @State private var began: Date?
    @State private var result = ""
    private let phrase = "Good morning please call me when you get home from work"
    private func measure() {
        guard let began else { return }
        let minutes = max(1, Date().timeIntervalSince(began))/60
        let words = sample.lowercased().split(whereSeparator: { $0.isWhitespace })
        let goal = phrase.lowercased().split(whereSeparator: { $0.isWhitespace })
        var costs = Array(0...goal.count)
        for (i,word) in words.enumerated() {
            var next = [i+1]
            for (j,target) in goal.enumerated() {
                next.append(min(costs[j+1]+1,next[j]+1,costs[j]+(word == target ? 0 : 1)))
            }
            costs = next
        }
        result = "\(Int(Double(words.count)/minutes)) words/min  ·  \(costs.last ?? 0) word edits needed out of \(goal.count)"
        self.began = nil
        typing = false
    }
    @FocusState private var typing: Bool
    @State private var guide = false
    @Environment(\.colorScheme) var scheme
    private var masthead: some View {
        VStack(alignment:.leading, spacing:6) {
            HStack {
                Image(decorative:"FlourishMark")
                    .resizable().scaledToFit()
                    .frame(width:44,height:44)
                    .clipShape(RoundedRectangle(cornerRadius:10,style:.continuous))
                Text("Flourish")
                    .font(.system(.largeTitle,design:.rounded,weight:.bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength:4)
                Text("Build \(Bundle.main.flourishBuild)").font(.caption).foregroundStyle(.secondary)
            }
            Text("A keyboard that gets to know you.").font(.headline)
            Text("Two rows of suggestions, with on-device AI on supported iPhones. No Full Access needed.").font(.callout)
            NavigationLink {
                AboutFlourish()
            } label: {
                HStack(spacing:8) {
                    AuthorPortrait(size:34)
                    Text("By Jonathan Aquino").font(.subheadline.weight(.medium))
                    Image(systemName:"chevron.right").font(.caption2.bold())
                }.frame(minHeight:44)
            }.accessibilityHint("About Flourish")
        }
    }

    private var setupLinks: some View {
        VStack(spacing:0) {
            DisclosureGroup(isExpanded:$guide) {
                VStack(alignment:.leading,spacing:10) {
                    Text("1. Open Settings → General → Keyboard → Keyboards.")
                    Text("2. Tap Add New Keyboard and choose Flourish. Leave Full Access off.")
                    Text("3. Come back here and tap Swipe here. Hold the globe and choose Flourish.")
                }.font(.body).padding(.vertical,12)
            } label: {
                Label("How to install",systemImage:"keyboard").font(.headline).frame(minHeight:48)
            }
            Divider()
            NavigationLink {
                SettingsView()
            } label: {
                HStack {
                    Label("Keyboard settings",systemImage:"slider.horizontal.3").font(.headline)
                    Spacer()
                    Text("20 themes").font(.caption)
                    Image(systemName:"chevron.right").font(.caption.bold())
                }.frame(minHeight:48).contentShape(Rectangle())
            }
        }.padding(.horizontal,16).padding(.vertical,3)
            .background(.purple.opacity(scheme == .dark ? 0.18 : 0.08),in:RoundedRectangle(cornerRadius:20))
    }

    private var playground: some View {
        VStack(alignment:.leading,spacing:12) {
            Label("Try a swipe",systemImage:"hand.draw").font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            Text("Try your own words or start a timed round and copy this line.").font(.callout)
            Text(phrase).font(.headline).textSelection(.enabled)
            TextField("Swipe here",text:$sample,axis:.vertical)
                .focused($typing).lineLimit(2...6).padding(14)
                .background(.background,in:RoundedRectangle(cornerRadius:14))
                .autocorrectionDisabled()
            HStack {
                Button(began == nil ? "Start round" : "Finish") {
                    if began == nil {
                        sample = ""
                        result = ""
                        typing = true
                        began = Date()
                    } else { measure() }
                }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).foregroundStyle(scheme == .dark ? Color.black : Color.white)
                Spacer()
                Button("Clear") { sample = ""; began = nil; result = "" }.frame(minHeight:44)
            }
            if !result.isEmpty { Text(result).font(.callout.bold()) }
        }.padding(18).background(Color.teal.opacity(scheme == .dark ? 0.20 : 0.13),in:RoundedRectangle(cornerRadius:22))
    }

    private func feature(_ title:String, _ symbol:String, _ summary:String, _ detail:String, picture:Guide.Picture? = nil) -> some View {
        DisclosureGroup {
            GuideContent(item:Guide(title,detail,picture:picture)).padding(.vertical,12)
        } label: {
            HStack(alignment:.top,spacing:12) {
                Image(systemName:symbol).frame(width:24).foregroundStyle(.tint)
                VStack(alignment:.leading,spacing:5) {
                    Text(title).font(.headline)
                    Text(summary).font(.callout)
                }.foregroundStyle(.primary)
            }.padding(.vertical,10)
        }
    }

    private var features:some View {
        VStack(alignment:.leading,spacing:4) {
            Text("What makes Flourish different").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            feature("Two rows of suggestions","sparkles",
                    "See instant matches in the top row and fresh alternatives from Apple’s on-device AI in the second.",
                    "Choose 2 to 10 suggestions per row in Typing. With AI on, that’s up to 20 choices at once. In an empty field, both rows show sentence starters ranked by your usage.\n\nTry swiping “coffee” after “I take milk in my”. Flourish gives the model nearby words, scored candidates and, by default, the start, turns, slow spots and end of your swipe. List mode leaves out the path.\n\nFor a swipe, Flourish asks for twice as many alternatives as there are slots. It checks the swipe fit and removes duplicates and hidden words. You may see fewer results. A late reply never rewrites your text.\n\nAfter lifting, tap either row to correct the word. Space or punctuation switches to next-word suggestions. Turn on Predict after swiping to use the AI row for the next word as soon as you lift. Tap ••• → Run AI sample to see an example.", picture:.rows)
            Divider()
            feature("No Full Access needed","hand.raised",
                    "Your keyboard learns on your device. No Flourish account required.",
                    "Word prediction runs on your device. Your vocabulary, word pairs and swipe patterns stay in the keyboard. You can pause learning or erase it at any time. The Privacy page below explains optional reports and iCloud settings.")
            Divider()
            feature("Learns your vocabulary","text.book.closed",
                    "Names, favourite phrases and corrections shape your suggestions.",
                    "Flourish compares your swipe with the routes through the keys for words in its dictionary. It also considers how often you use each word, which words you use together and how you’ve corrected similar swipes.\n\nTap ••• → Word lists to see what it’s learned. In Picks, local means Flourish’s own suggestions. AI means a suggestion from Apple’s on-device model. Both rows of sentence starters count as local.", picture:.picks)
            Divider()
            feature("Your punctuation, one slide away","ellipsis.rectangle",
                    "Put the symbols you reach for most beside the period.",
                    "Tap the period to type it. With the default layout, slide left for a comma or right for a question mark. Lift on the symbol to insert it.\n\nOpen Theme and keys → Punctuation popup to arrange 2 to 8 symbols. The period stays in place. You can also choose a shortcut character for the smiley key and decide whether to tap or hold for emoji search.", picture:.punctuation)
            Divider()
            feature("Fine-tune taps and swipes","slider.horizontal.3",
                    "Adjust how far your finger can drift, when the countdown starts and how long each choice stays highlighted.",
                    "Pause at the end of a swipe to cycle through suggestions. The outline moves along the top row, then the AI row if available. Lift on the word you want, or lift on the red × to cancel.\n\nIn Keyboard settings → Swipe settings → Timing and movement, change how soon cycling starts and how long each word stays highlighted. Swipe lock delay sets how long you can resume drawing. AI can still add alternatives after the gesture locks.\n\nIf a tap often turns into a swipe, try Higher tap tolerance under Typing. If a small wobble interrupts your pause, increase Movement tolerance. You can also choose from 20 themes, hide the number row or change how ⌫ works. Tap the question mark beside a setting for an example or explanation.", picture:.cycle)
        }
    }

    private func pageLink<Destination:View>(_ name:String,_ symbol:String,@ViewBuilder destination:()->Destination) -> some View {
        NavigationLink(destination:destination()) {
            HStack {
                Label(name,systemImage:symbol)
                Spacer()
                Image(systemName:"chevron.right").font(.caption.bold())
            }.font(.headline).frame(minHeight:48).contentShape(Rectangle())
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    masthead
                    setupLinks
                    playground
                    DailyTip()
                    features
                    VStack(spacing:0) {
                        Divider()
                        pageLink("About Flourish","info.circle") { AboutFlourish() }
                        Divider()
                        pageLink("Privacy","hand.raised") { FlourishPrivacy() }
                        Divider()
                        pageLink("Debug","ladybug") { DebugPlayground() }
                    }
                }.padding(20).frame(maxWidth:640).frame(maxWidth:.infinity)
            }.scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement:.keyboard) {
                    Spacer()
                    Button("Done") { typing = false }
                }
            }
        }.tint(scheme == .dark ? .mint : Color(red:0.01,green:0.4,blue:0.42))
    }
}

private struct AboutFlourish:View {
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                AuthorPortrait(size:104).frame(maxWidth:.infinity)
                Text("I built Flourish because I wanted a keyboard that adapts to me. I wanted it to learn how I type, let me decide how it behaves and keep my conversations private.")
                Text("I use it every day. When I find myself correcting the same word or wishing I had a little longer to choose a suggestion, I have something to work on for the next version.")
                Text("Jonathan Aquino").font(.system(.title3,design:.serif).italic())
                Divider()
                Text("Flourish · Build \(Bundle.main.flourishBuild)").font(.callout)
            }.padding(24).frame(maxWidth:600,alignment:.leading)
        }.navigationTitle("About Flourish").navigationBarTitleDisplayMode(.inline)
    }
}

private struct FlourishPrivacy:View {
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                Label("Your typing stays on your device",systemImage:"hand.raised").font(.headline)
                Text("Flourish works without Full Access. It uses its dictionary and your typing history to suggest words. When AI is enabled and available, Apple’s on-device model uses nearby text from the current field. The keyboard doesn’t send your words to a server.")
                Text("What the keyboard remembers").font(.headline)
                Text("Words, word pairs, corrections and swipe patterns can help you across apps. To stop automatic learning, AI suggestions and recording, turn on Pause learning in Keyboard settings. Tap ••• → Word lists to review words or ••• → Erase learning to clear your history.")
                Text("What syncs with iCloud").font(.headline)
                Text("If you use iCloud, Flourish syncs preferences such as your theme, custom keys and learning limits. Learned words, swipe patterns and reports stay on each device.")
                Text("Optional reports").font(.headline)
                Text("Swipe diagnostics are off by default. When enabled, the keyboard keeps up to 50 reports that can include typed letters, nearby text and AI replies. Recording continues until you turn it off. Turning it off clears the reports when the keyboard next opens.")
                Text("Tap ••• → Swipe reports to review or clear reports. Inserting a report shares its contents with the app you’re typing in. Check for private details before copying or sharing it.")
            }.padding(22).frame(maxWidth:600,alignment:.leading)
        }.navigationTitle("Privacy").navigationBarTitleDisplayMode(.inline)
    }
}

private struct DailyTip:View {
    private static let tips:[(String,String)] = [
        ("Delete a word","Swipe left from ⌫. When the key expands, lift to delete the word. Slide back before lifting to cancel."),
        ("Wait for the right word","Pause at the end of a swipe. Lift on the word you want. If none fit, lift when the red × at the end of the second row lights up."),
        ("Make room to read","Tap ••• → Minimize keyboard. Tap the Maximize keyboard bar when you’re ready to type again."),
        ("Teach Flourish a name","Tap ••• → Add a word. Use Shift for capitals and the period key’s popup for an apostrophe."),
        ("Find a question mark","Touch the period key and slide right to ? on the default layout. Lift to type it."),
        ("Keep your spelling","When tapping letters, choose the first suggestion to keep your exact spelling and capitalization."),
        ("See what you’ve taught it","Open ••• → Word lists → Recent to see the last ten words Flourish learned or you added."),
        ("Give yourself more time","In Swipe settings → Timing and movement, increase Time per word to slow the countdown."),
        ("Switch from taps to swipes","Type a word, then swipe the next one. Flourish adds the space between them in ordinary text fields."),
        ("Find an emoji","Tap the smiley beside space and type a search like “cat”. Tap a result to insert it. Your search stays in the keyboard."),
        ("Undo a swipe with one tap","Prefer to undo a whole swipe? Enable Tap ⌫ to undo a swipe in Swipe settings. Otherwise a tap removes just one character."),
        ("Hide a typo","Hold a suggestion and choose Forget. You can bring it back later from ••• → Word lists → Hidden."),
        ("Explore the sparkle row","Hold the sparkles to learn where the extra choices come from. Apple’s on-device AI can add alternatives while you type."),
        ("Adjust the number of choices","Open Keyboard settings → Typing → Suggestions. Fewer choices leave more room for long words."),
        ("Change your colours","Open Theme and keys → Theme to try one of 20 palettes. Reopen the keyboard to see the change."),
        ("Keep digits within reach","With the number row hidden, tap 123 to get the digits. Tap abc to return to letters."),
        ("Check your picks","In ••• → Word lists → Picks, see how often you chose each word from Flourish or from on-device AI."),
        ("Pause learning","Turn on Pause learning in Keyboard settings to stop learning new words while keeping the ones you’ve already taught Flourish."),
        ("Make tapping easier","If your finger slips and a tap becomes a swipe, try Higher tap tolerance under Typing."),
        ("Get the next word","After a swipe, tap space to move on to next-word suggestions. Flourish keeps just one space."),
        ("Choose your shortcut","By default, holding the smiley types a comma. Change that character under Theme and keys."),
        ("Try the AI sample","Tap ••• → Run AI sample to see how Apple’s model handles a sample swipe for “coffee”. It uses a sample sentence instead of your text."),
        ("Forget a word pair","Swipe left on a pair in Word lists → Pairs and tap Delete. Both words stay available on their own."),
        ("Set your own punctuation","Open Theme and keys → Punctuation popup. Select a position, then choose the symbol you’d like there.")
    ]

    @Environment(\.scenePhase) private var phase
    @State private var day = Calendar.current.startOfDay(for:Date())
    @State private var offset = 0
    private var count:Int { Self.tips.count }
    private var index:Int {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day],from:calendar.startOfDay(for:Date(timeIntervalSince1970:0)),to:day).day ?? 0
        return ((days + offset) % count + count) % count
    }
    private func refreshDay() {
        let today = Calendar.current.startOfDay(for:Date())
        if day != today { day = today; offset = 0 }
    }
    private func step(_ direction:Int) {
        offset = (offset + direction + count) % count
    }

    var body:some View {
        let tip = Self.tips[index]
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Label(offset == 0 ? "Tip of the day" : "Typing tips",systemImage:"lightbulb.fill")
                    .font(.subheadline.bold()).foregroundStyle(.tint)
                Spacer()
                Text("\(index + 1) of \(count)").font(.caption.monospacedDigit())
            }
            Text(tip.0).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Text(tip.1).fixedSize(horizontal:false,vertical:true)
            HStack {
                Button { step(-1) } label: { Label("Previous",systemImage:"chevron.left").frame(minHeight:44) }
                Spacer()
                Button { step(1) } label: {
                    HStack { Text("Next"); Image(systemName:"chevron.right") }.frame(minHeight:44)
                }.accessibilityLabel("Next tip")
            }.font(.subheadline.bold())
        }.padding(.horizontal,18).padding(.top,18).padding(.bottom,6)
            .background(.orange.opacity(0.12),in:RoundedRectangle(cornerRadius:22))
            .onChange(of:phase) { _,new in if new == .active { refreshDay() } }
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in refreshDay() }
    }
}

private struct SettingsView: View {
    @ObservedObject private var sync = PreferenceSync.shared
    @State private var prefs = KeyboardPreferences()
    @State private var saved: KeyboardPreferences?
    @State private var loaded = false
    @State private var error = ""
    @State private var help: Guide?
    @State private var applied = false
    @State private var editingPopup = false
    @State private var recordingID:UUID?
    @State private var diagnosticError = false
    private var diagnostics:some View {
        Section {
            HStack(spacing:4) {
                Toggle("Swipe diagnostics",isOn:Binding(get:{ recordingID != nil },set:{ on in
                    do {
                        recordingID = try DiagnosticSettings.set(on)
                        diagnosticError = false
                    } catch { diagnosticError = true }
                }))
                info(.diagnostics)
            }
            if diagnosticError { Text("Couldn’t change diagnostics. Try again.").foregroundStyle(.red) }
        } header: {
            Text("Troubleshooting")
        } footer: {
            Text("Stays on until you turn it off. Keeps the last 50 swipes and completed AI predictions, including typed prefixes and nearby private text across apps, in protected keyboard storage. Turning this off clears reports when the keyboard next opens. Reopen the keyboard and tap ••• → Swipe reports. Tap ? for details.")
        }
    }
    private func load() {
        guard !loaded else { return }
        do {
            saved = try KeyboardPreferences.load(from:KeyboardPreferences.file())
            prefs = saved ?? KeyboardPreferences()
            if prefs.punctuationOnly == true {
                prefs.punctuationOnly = nil
                saved = nil
            } else if prefs.themeOnly == true {
                prefs.themeOnly = nil
                saved = nil
                themeSaved = true
            }
            loaded = true
            error = ""
        } catch { self.error = "Couldn’t read shared preferences. Your settings are unchanged." }
    }
    @State private var themeSaved = false
    private func chooseTheme(_ id:Int) {
        prefs.theme = id
        saveImmediate(theme:true)
    }
    @State private var shortcutDraft = ""
    @FocusState private var editingShortcut:Bool
    private func setShortcut(_ value:String) {
        prefs.emojiKey = emojiOnTap
        prefs.shortcut = value
        shortcutDraft = ""
        editingShortcut = false
        saveImmediate(theme:false)
    }
    private var emojiOnTap:Bool { prefs.emojiKey ?? (KeyboardPreferences.keyLabel(prefs.shortcut) == ",") }
    private var shortcutEditor:some View {
        VStack(alignment:.leading,spacing:4) {
            Toggle("Emoji search on tap",isOn:Binding(get:{ emojiOnTap },set:{
                prefs.emojiKey = $0
                saveImmediate(theme:false)
            }))
            Text(emojiOnTap ? "Hold the smiley to type “"+KeyboardPreferences.keyLabel(prefs.shortcut)+"”." : "Hold the character to search emoji.")
                .font(.footnote).foregroundStyle(.secondary)
            HStack {
                TextField("Type or paste one character",text:$shortcutDraft)
                    .focused($editingShortcut).textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Use") { setShortcut(shortcutDraft) }
                    .buttonStyle(.borderless).disabled(KeyboardPreferences.keyLabel(shortcutDraft) != shortcutDraft)
                Button("Reset") { setShortcut(",") }.buttonStyle(.borderless)
            }
            if !shortcutDraft.isEmpty && KeyboardPreferences.keyLabel(shortcutDraft) != shortcutDraft {
                Text("Enter one visible character.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    private func choosePopup(_ marks:String) {
        prefs.punctuation = marks
        saveImmediate(theme:false)
    }
    private func saveImmediate(theme:Bool) {
        if saved != nil { save(); return }
        do {
            let file = try KeyboardPreferences.file()
            var choice = prefs.immediateSettings(includeTheme:theme || themeSaved)
            choice.editedAt = Date()
            try choice.save(to:file)
            guard try KeyboardPreferences.load(from:file) == choice else { throw CocoaError(.fileReadCorruptFile) }
            sync.reconcile()
            if theme { themeSaved = true }
            error = ""
        } catch {
            self.error = "Couldn’t save your change. Select it again to retry."
        }
    }
    private func save() {
        do {
            let file = try KeyboardPreferences.file()
            var update = prefs
            update.editedAt = Date()
            try update.save(to:file)
            guard try KeyboardPreferences.load(from:file) == update else { throw CocoaError(.fileReadCorruptFile) }
            saved = update
            prefs = update
            sync.reconcile()
            error = ""
            applied = true
        } catch { self.error = "Couldn’t save settings. Try again before leaving this screen." }
    }
    private func info(_ item:Guide) -> some View {
        Button { help = item } label: {
            Image(systemName:"questionmark.circle").font(.body).frame(width:36,height:40)
        }.buttonStyle(.borderless).accessibilityLabel("Help for "+item.title)
    }
    private func option(_ item:Guide,_ value:Binding<Bool>,_ title:String? = nil) -> some View {
        HStack(spacing:4) {
            Toggle(title ?? item.title,isOn:value)
            info(item)
        }
    }
    private func number(_ setting:SwipeSetting) -> some View {
        let spec = setting.spec
        let value = Binding(get:{ prefs.value(setting) },set:{ prefs.numbers[setting.rawValue] = $0 })
        return HStack(spacing:4) {
            Stepper(value:value,in:spec.range) {
                VStack(alignment:.leading,spacing:3) {
                    Text(spec.title)
                    Text(setting.label(value.wrappedValue)).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            info(.setting(setting))
        }
    }
    @State private var reduction:(limit:LearningLimit,value:Int)?
    private func setLimit(_ limit:LearningLimit,_ value:Int) {
        var limits = prefs.learningLimits ?? [:]
        limits[limit.rawValue] = value
        prefs.learningLimits = limits
    }
    private func limitPicker(_ limit:LearningLimit) -> some View {
        let guide = limit.guide
        let current = limit.value(in:prefs.learningLimits)
        let selection = Binding<Int>(get:{ limit.value(in:prefs.learningLimits) },set:{ value in
            if value < current { reduction = (limit,value) }
            else { setLimit(limit,value) }
        })
        return HStack(spacing:4) {
            Picker(guide.title,selection:selection) {
                ForEach(limit.options,id:\.self) { value in
                    Text(value.formatted() + (value == limit.initial ? " (default)" : "")).tag(value)
                }
            }.pickerStyle(.menu)
            info(guide)
        }
    }
    private var learning:some View {
        Section {
            option(.learning,$prefs.paused)
            ForEach(LearningLimit.allCases,id:\.self) { limitPicker($0) }
        } header: {
            Text("Learning limits")
        } footer: {
            Text("Limits sync with iCloud. Lower limits automatically remove excess entries on other devices, starting with the least frequent.")
        }
        .alert("Lower the learning limit?",isPresented:Binding(get:{ reduction != nil },set:{ if !$0 { reduction = nil } }),presenting:reduction) { change in
            Button("Lower limit",role:.destructive) { setLimit(change.limit,change.value) }
            Button("Cancel",role:.cancel) {}
        } message: { change in
            Text("The next time the keyboard opens, it will keep up to \(change.value.formatted()) \(change.limit.guide.title.lowercased()). Excess entries and their counts will be permanently removed, starting with the least frequent. Increasing the limit later won’t restore them.")
        }
    }

    private var typing:some View {
        Section {
            option(.live,$prefs.live)
            if prefs.live {
                option(.nextWord,Binding(get:{ prefs.predictAfterSwipe },set:{ prefs.nextWordMode = $0 }))
            }
            number(.words)
            option(.steady,$prefs.steady,"Higher tap tolerance")
        } header: {
            Text("Typing")
        } footer: {
            if saved == nil {
                Text("Tap Apply to keyboard to start using these settings. Theme, key beside space, punctuation, swipe strategy and diagnostics save immediately.")
            } else {
                Text("Changes save automatically. Reopen the keyboard to use them.")
            }
        }
    }

    private var appearance:some View {
        Section("Theme and keys") {
            HStack(spacing:4) {
                NavigationLink { ThemeGallery(selection:prefs.theme,choose:chooseTheme) } label: {
                    let theme = Palette.lookup(prefs.theme)
                    HStack {
                        Text("Theme")
                        Spacer()
                        HStack(spacing:3) {
                            Circle().fill(theme.letters)
                            Circle().fill(theme.accents)
                            Circle().fill(theme.trail)
                        }.frame(width:48,height:14).accessibilityHidden(true)
                        Text(theme.name).foregroundStyle(.secondary)
                    }
                }
                info(.theme)
            }
            option(.numberRow,Binding(get:{ prefs.showDigits },set:{ prefs.numberRow = $0 }))
            HStack(spacing:4) {
                DisclosureGroup {
                    shortcutEditor
                } label: {
                    HStack {
                        Text("Key beside space")
                        Spacer()
                        Text(verbatim:emojiOnTap ? "☺︎" : KeyboardPreferences.keyLabel(prefs.shortcut))
                            .font(.title2).foregroundStyle(.secondary)
                    }
                }
                info(.shortcut)
            }
            HStack {
                Button { editingPopup.toggle() } label: {
                    HStack {
                        Text("Punctuation popup")
                        Spacer()
                        Image(systemName:editingPopup ? "chevron.up" : "chevron.down").font(.caption.bold())
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityValue(editingPopup ? "Expanded" : "Collapsed")
                info(.punctuation)
            }
            if editingPopup {
                PopupEditor(picker:PunctuationPicker(prefs.punctuation),theme:Palette.lookup(prefs.theme),save:choosePopup)
            }
        }
    }

    private var swipes:some View {
        Section("Swipe settings") {
            option(.delete,$prefs.delete,"Swipe left on ⌫ to delete a word")
            option(.tapUndo,$prefs.tapUndoesSwipe)
            option(.cycle,$prefs.cycle)
            DisclosureGroup("Timing and movement") {
                ForEach(SwipeSetting.timing) { number($0) }
            }
            HStack(spacing:4) {
                Picker("Swipe strategy",selection:Binding(get:{ prefs.strategy ?? .path },set:{ prefs.strategy = $0; saveImmediate(theme:false) })) {
                    ForEach(SwipeStrategy.allCases,id:\.self) { strategy in
                        Text(strategy.title).tag(strategy)
                    }
                }.pickerStyle(.menu)
                info(.strategy)
            }
            DisclosureGroup("AI candidates and context") {
                ForEach(SwipeSetting.aiOptions) { number($0) }
            }
            HStack {
                Button("Restore swipe defaults") {
                    prefs.resetSwipes()
                    saveImmediate(theme:false)
                }.buttonStyle(.borderless)
                Spacer()
                info(.defaults)
            }
        }
    }

    var body:some View {
        Form {
            if loaded {
                typing
                learning
                appearance
                swipes
                Section("iCloud") {
                    Text(sync.issue ?? "Open Flourish on each device to sync settings with iCloud. Learned words, word pairs and swipe reports stay on each device.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                diagnostics
            }
        }
        .navigationTitle("Keyboard settings").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge:.bottom) {
            if saved == nil || !error.isEmpty || applied {
                VStack(spacing:8) {
                    if !error.isEmpty { Text(error).font(.callout).foregroundStyle(.red) }
                    if !loaded {
                        Button("Try again",action:load)
                    } else if saved == nil || !error.isEmpty {
                        if themeSaved && saved == nil {
                            Text(Palette.lookup(prefs.theme).name+" saved · Reopen the keyboard").font(.callout)
                        }
                        Button("Apply to keyboard",action:save).buttonStyle(.borderedProminent)
                    } else {
                        Label("Saved · Reopen the keyboard",systemImage:"checkmark.circle.fill").font(.callout)
                    }
                }.frame(maxWidth:.infinity).padding(12).background(.regularMaterial)
            }
        }
        .onAppear { load(); recordingID = DiagnosticSettings.read() }
        .onChange(of:sync.restored) { _,_ in
            reduction = nil
            loaded = false
            themeSaved = false
            load()
        }
        .onChange(of:prefs) { _,new in
            if loaded, let saved, new != saved { save() }
        }
        .sheet(isPresented:Binding(get:{help != nil},set:{if !$0 {help = nil}})) {
            if let item = help {
                NavigationStack {
                    ScrollView {
                        GuideContent(item:item).frame(maxWidth:.infinity,alignment:.leading).padding()
                    }.navigationTitle(item.title).navigationBarTitleDisplayMode(.inline)
                        .toolbar { Button("Done") { help = nil } }
                }.presentationDetents([.medium,.large])
            }
        }
    }
}

private struct ThemeGallery:View {
    let selection:Int
    let choose:(Int)->Void
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        ScrollView {
            LazyVGrid(columns:[GridItem(.adaptive(minimum:154),spacing:12)],spacing:18) {
                ForEach(Palette.all) { theme in
                    Button { choose(theme.id); dismiss() } label: {
                        VStack(alignment:.leading,spacing:6) {
                            PalettePreview(palette:theme).frame(height:118)
                            HStack(spacing:5) {
                                Circle().fill(theme.trail).frame(width:9,height:9)
                                Text(theme.name).font(.subheadline.bold())
                                if selection == theme.id { Image(systemName:"checkmark.circle.fill") }
                            }.padding(.leading,4)
                        }
                    }.buttonStyle(.plain).accessibilityAddTraits(selection == theme.id ? .isSelected : [])
                }
            }.padding()
        }.navigationTitle("Themes")
    }
}

private struct ReportEditor:View {
    @State private var report = ""
    @State private var copied = false
    @FocusState private var editing:Bool
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                Text("Enable Swipe diagnostics under Keyboard settings → Troubleshooting. Reproduce the issue here or in Try a swipe. Tap the editor below and switch to Flourish.")
                Text("Tap ••• → Swipe reports → Insert report and confirm. Review the text and remove private details before sharing.").font(.callout)
                TextEditor(text:$report).focused($editing).frame(minHeight:165)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .font(.system(.callout,design:.monospaced))
                    .padding(6).overlay(RoundedRectangle(cornerRadius:12).stroke(.secondary))
                    .accessibilityLabel("Swipe report editor")
                HStack {
                    Button {
                        editing = false
                        UIPasteboard.general.setItems([["public.utf8-plain-text":report]],options:[
                            .localOnly:true,.expirationDate:Date().addingTimeInterval(600)])
                        copied = true
                    } label: { Label(copied ? "Copied" : "Copy report",systemImage:copied ? "checkmark" : "doc.on.doc") }
                    .buttonStyle(.borderedProminent)
                    ShareLink(item:report,subject:Text("Flourish swipe report")) { Label("Share",systemImage:"square.and.arrow.up") }
                }.disabled(report.isEmpty)
                Text("Copy stays on this device for up to 10 minutes. Leaving this screen clears the editor.").font(.footnote).foregroundStyle(.secondary)
                Button("Clear editor",role:.destructive) { report = "" }.disabled(report.isEmpty)
            }.padding()
        }.navigationTitle("Swipe reports").navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .onChange(of:report) { _,_ in copied = false }
        .toolbar { ToolbarItem(placement:.topBarTrailing) { if editing { Button("Done") { editing = false } } } }
    }
}

private struct PopupEditor:View {
    let picker:PunctuationPicker
    let theme:Palette
    let save:(String)->Void
    @State private var selected = 0
    private var position:Int {
        if picker.options.indices.contains(selected), selected != picker.tap { return selected }
        return picker.tap == 0 ? 1 : 0
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Select a position, then choose a symbol below. Tap always types a period.").font(.callout)
            HStack(spacing:3) {
                ForEach(picker.options.indices,id:\.self) { i in
                    Button { selected = i } label: {
                        Text(verbatim:picker.options[i]).font(.title2.bold())
                            .frame(maxWidth:.infinity,minHeight:48)
                            .background(i == picker.tap ? theme.accents : theme.letters,in:RoundedRectangle(cornerRadius:8))
                            .overlay {
                                if position == i {
                                    RoundedRectangle(cornerRadius:8).strokeBorder(theme.ink,lineWidth:2.5)
                                }
                            }
                    }.disabled(i == picker.tap).accessibilityLabel(i == picker.tap ? "Period, fixed" : "Position "+String(i+1)+", "+picker.options[i])
                    .accessibilityAddTraits(i == position ? .isSelected : [])
                }
            }.foregroundStyle(theme.ink).padding(5).background(theme.base,in:RoundedRectangle(cornerRadius:12))
            HStack {
                Button("Add") {
                    var next = picker
                    next.add()
                    selected = 0
                    save(next.text)
                }.disabled(picker.options.count >= PunctuationPicker.range.upperBound)
                Spacer()
                Button("Remove") {
                    var next = picker
                    next.remove(position)
                    selected = 0
                    save(next.text)
                }.disabled(picker.options.count <= PunctuationPicker.range.lowerBound)
                Spacer()
                Button("Restore defaults") {
                    selected = 0
                    save(PunctuationPicker.standard)
                }.disabled(picker.text == PunctuationPicker.standard)
            }.font(.subheadline.weight(.medium)).frame(minHeight:36)
            LazyVGrid(columns:[GridItem(.adaptive(minimum:39),spacing:5)],spacing:6) {
                ForEach(PunctuationPicker.palette.filter { $0 != "." },id:\.self) { mark in
                    Button {
                        var next = picker
                        next.replace(position,with:mark)
                        save(next.text)
                    } label: {
                        Text(verbatim:mark).font(.title2.weight(.medium))
                            .frame(maxWidth:.infinity,minHeight:44)
                            .background(picker.options[position] == mark ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.10),in:RoundedRectangle(cornerRadius:8))
                    }.accessibilityAddTraits(picker.options[position] == mark ? .isSelected : [])
                }
            }
            Text("Choosing an existing symbol swaps positions. Reopen Flourish’s keyboard to see changes.").font(.footnote).foregroundStyle(.secondary)
        }.buttonStyle(.borderless).padding(.vertical,6)
    }
}

// This document never talks to UITextDocumentProxy or opens the extension's files.
@MainActor private final class DebugDocument:ObservableObject,Document {
    @Published var beforeCursor = ""
    let afterCursor = ""
    let selected = false
    var documentID = UUID()
    lazy var keyboard = KeyboardSession(document:self,store:.playground)
    func insert(_ text:String) { beforeCursor += text }
    func delete() { if !beforeCursor.isEmpty { beforeCursor.removeLast() } }
    func nextKeyboard() { keyboard.gear() }
    func start(_ text:String = "") {
        keyboard.close()
        documentID = UUID()
        beforeCursor = text
        keyboard.modelStatus = "Ready"
        keyboard.refresh()
    }
    func taps(_ text:String) {
        for c in text { keyboard.type(String(c)) }
    }
    func reset() {
        keyboard.clear()
        keyboard.reloadSettings()
        start()
    }
}

private struct DebugPlayground:View {
    @StateObject private var doc = DebugDocument()
    var body:some View {
        DebugPanel(doc:doc,keyboard:doc.keyboard)
            .navigationTitle("Debug").navigationBarTitleDisplayMode(.inline)
            .onAppear { doc.reset(); doc.keyboard.warmModel() }
            .onDisappear {
                doc.keyboard.close()
                doc.keyboard.clearReports()
                doc.keyboard.clear()
                doc.beforeCursor = ""
            }
    }
}

private struct DebugPanel:View {
    @ObservedObject var doc:DebugDocument
    @ObservedObject var keyboard:KeyboardSession
    private var pick:String {
        if keyboard.mode == .model { return keyboard.sampleResult?.accepted.first ?? "—" }
        return keyboard.liveModelPick ?? keyboard.modelPick ?? "—"
    }
    private var aiState:String {
        if keyboard.history.paused { return "Learning paused · AI off" }
        if keyboard.history.useModel == false { return "AI off" }
        return keyboard.modelStatus
    }
    var body:some View {
        VStack(spacing:0) {
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    HStack {
                        Label("Keyboard playground",systemImage:"keyboard").font(.headline)
                        Spacer()
                        Button("Reset") { doc.reset() }
                    }
                    Text("Uses app settings and separate test learning. Leaving Debug clears this session.")
                        .font(.footnote).foregroundStyle(.secondary)
                    VStack(alignment:.leading,spacing:8) {
                        HStack {
                            Text(keyboard.history.swipeStrategy.title).fontWeight(.semibold)
                            Spacer()
                            Text("\(keyboard.history.counts.count) learned")
                        }
                        HStack {
                            Label(pick,systemImage:"sparkles").fontWeight(.semibold)
                            Spacer()
                            Text(aiState).multilineTextAlignment(.trailing)
                        }
                    }.font(.subheadline).padding(12)
                        .background(.teal.opacity(0.11),in:RoundedRectangle(cornerRadius:14))
                    HStack {
                        Button("Coffee swipe") {
                            doc.start("I take milk in my ")
                            keyboard.swipe(Recognizer.path("coffee"))
                        }
                        Button("AI sample") {
                            keyboard.close()
                            keyboard.mode = .model
                            keyboard.testModel()
                        }
                    }.buttonStyle(.bordered)
                    HStack {
                        Button("Learn configurable") {
                            doc.start()
                            doc.taps("configurable ")
                            doc.start("Make it ")
                            doc.taps("configurab")
                        }
                        Button("Edit ellipse") {
                            doc.start("long words ")
                            keyboard.swipe(Recognizer.path("ellipse"))
                            if doc.beforeCursor.lowercased().hasSuffix("ellipse ") {
                                doc.taps(" ")
                                keyboard.erase()
                                doc.taps("s?")
                                doc.start("Try ")
                                doc.taps("ellipse")
                            }
                        }
                    }.buttonStyle(.bordered)
                    NavigationLink {
                        ReportEditor()
                    } label: {
                        Label("Swipe report editor",systemImage:"doc.text.magnifyingglass")
                    }
                    Text("The learning tests enter a word, then type its prefix in a new sentence. Clear keeps test learning. Reset starts over.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,16).padding(.vertical,10)
            }
            HStack {
                Text(doc.beforeCursor.isEmpty ? "Use the keys below" : String(doc.beforeCursor.suffix(110))+"▏")
                    .foregroundStyle(doc.beforeCursor.isEmpty ? .secondary : .primary)
                    .lineLimit(3).truncationMode(.head).frame(maxWidth:.infinity,alignment:.leading)
                Button("Clear") { doc.start() }
            }.padding(12).background(.quaternary,in:RoundedRectangle(cornerRadius:14))
                .padding(.horizontal,12).padding(.vertical,8)
            Board(controller:keyboard)
                .frame(height:keyboard.boardHeight(wide:false))
                .simultaneousGesture(DragGesture(minimumDistance:0).onChanged { value in
                    if value.translation == .zero { keyboard.touchBegan() }
                })
        }
    }
}
