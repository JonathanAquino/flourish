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
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:22) {
                    HStack {
                        VStack(alignment:.leading,spacing:2) {
                            Label("Flourish",systemImage:"point.topleft.down.to.point.bottomright.curvepath.fill")
                                .font(.title.bold())
                            Text("Build \(Bundle.main.flourishBuild)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Label("Offline typing",systemImage:"lock.fill")
                            .font(.subheadline.bold()).foregroundStyle(.teal)
                    }
                    NavigationLink {
                        SettingsView()
                    } label: {
                        HStack {
                            Image(systemName:"slider.horizontal.3")
                            Text("Keyboard settings").font(.headline)
                            Spacer()
                            Text("20 themes").font(.caption)
                            Image(systemName:"chevron.right")
                        }.padding(15).background(Color.purple.opacity(0.12),in:RoundedRectangle(cornerRadius:18))
                    }
                    VStack(alignment:.leading,spacing:12) {
                        Text("Try a swipe").font(.title2.bold())
                        Text("Hold the globe to choose a keyboard. Start a timed round and copy this line.")
                        Text(phrase).font(.headline).textSelection(.enabled)
                        TextField("Swipe here",text:$sample,axis:.vertical)
                            .focused($typing).lineLimit(2...6).padding()
                            .background(.background,in:RoundedRectangle(cornerRadius:15))
                            .autocorrectionDisabled()
                        HStack {
                            Button(began == nil ? "Start round" : "Finish") {
                                if began == nil {
                                    sample = ""
                                    result = ""
                                    typing = true
                                    began = Date()
                                } else { measure() }
                            }.buttonStyle(.borderedProminent)
                            Spacer()
                            Button("Clear") { sample = ""; began = nil; result = "" }
                        }
                        if !result.isEmpty { Text(result).font(.callout.bold()) }
                    }.padding(20).background(Color.teal.opacity(0.12),in:RoundedRectangle(cornerRadius:24))
                    NavigationLink {
                        ReportEditor()
                    } label: {
                        Label("Review and share swipe reports",systemImage:"doc.text.magnifyingglass")
                            .font(.headline)
                    }
                    NavigationLink {
                        DebugPlayground()
                    } label: {
                        Label("Debug",systemImage:"ladybug").font(.headline)
                    }
                    DisclosureGroup("Set up the keyboard",isExpanded:$guide) {
                        VStack(alignment:.leading,spacing:12) {
                            Text("1. Open Settings → General → Keyboard → Keyboards.")
                            Text("2. Tap Add New Keyboard and choose Flourish.")
                            Text("3. Return here and tap Start round. Hold the globe to switch keyboards.")
                        }.padding(.top,8)
                    }.font(.headline)
                    Divider()
                    Label("Make it yours",systemImage:"hand.draw").font(.headline)
                    Text("Watch the guesses as you swipe. Pause without lifting to cycle through suggestions. Swipe lock delay controls how long you can keep drawing once the countdown begins. AI may still update the list once. Lift on your choice. Delete immediately to undo the swipe.")
                    Text("Change the suggestion count in Typing. Open Swipe settings → Timing and movement to adjust the countdown and movement tolerance. With six slots you get up to six local words and six different AI suggestions. The countdown cycles through both rows. A sparkle on the left marks the AI row. The moving outline shows which word you’ll insert when you lift.")
                    Text("Swipe left from ⌫ to delete one word. Turn this off in Swipe settings. Tap letters for completions or space for next-word suggestions. Local guesses appear first. AI alternatives appear as soon as they’re ready. Tap a suggestion to insert it. Touch the period and slide one key left for a comma or right for a question mark by default. Edit the symbols under Punctuation popup. Release outside the picker to cancel.")
                    Label("Apple AI",systemImage:"sparkles").font(.headline)
                    Text("Flourish asks Apple’s on-device model for twice as many alternatives as there are slots, then shows the best ones that fit. Flourish checks each against your swipe. After you lift, tap either row to correct your swipe. Press space or type punctuation to predict the next word. Turn on Predict after swiping to use the sparkle row for the next word immediately after lifting. AI suggestions appear above the digits. You can hide the number row in Theme and keys. Tap 123 to reach digits and symbols. In Swipe settings, tap ? beside any control for help. Tap ••• on the keyboard to run an AI sample. Change AI in Keyboard settings.")
                    Label("Your typing stays local",systemImage:"lock").font(.headline)
                    Text("Flourish saves accepted words, word pairs and swipe patterns in the keyboard. Pause learning in Keyboard settings. Tap ••• on the keyboard to add a word or erase learning. No account or Full Access needed.")
                        .font(.callout).foregroundStyle(.secondary)
                }.padding(22)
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
                        Text(item.detail).frame(maxWidth:.infinity,alignment:.leading).padding()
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
