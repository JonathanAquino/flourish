import SwiftUI
import StoreKit
import UniformTypeIdentifiers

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
        } catch { issue = "Couldn’t sync settings with iCloud. Reopen Topbox to retry." }
    }
    func receive(_ notification:Notification) {
        if notification.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int == NSUbiquitousKeyValueStoreQuotaViolationChange {
            issue = "iCloud settings storage is full. Changes stay on this device."
            return
        }
        reconcile()
    }
}

@main struct TopboxApp: App {
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Setup()
                .task { await CoffeeTips.listen() }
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

private enum TopboxLinks {
    // ROT13 discourages simple address harvesters. Anyone can reverse it.
    static let supportAddress: String = {
        let encoded = "gbcobk" + "@" + "wbangunandhvab.pbz"
        let decoded = encoded.utf8.map { byte -> UInt8 in
            guard (97...122).contains(byte) else { return byte }
            return 97 + (byte - 97 + 13) % 26
        }
        return String(decoding: decoded, as: UTF8.self)
    }()
    static let support = URL(string:"mailto:\(supportAddress)?subject=Topbox%20support")!
    static let source = URL(string:"https://github.com/JonathanAquino/Topbox")!
    static let website = URL(string:"https://jonathanaquino.com/topbox/")!
    static let privacy = website.appendingPathComponent("privacy", isDirectory:true)
}

private struct SupportActions: View {
    private var email: some View {
        Link(destination:TopboxLinks.support) {
            Label("Email support",systemImage:"envelope.fill").frame(minHeight:44)
        }
    }
    private var github: some View {
        Link(destination:TopboxLinks.source) {
            Label("GitHub",systemImage:"chevron.left.forwardslash.chevron.right").frame(minHeight:44)
        }.accessibilityLabel("Topbox on GitHub")
    }
    var body: some View {
        ViewThatFits(in:.horizontal) {
            HStack(spacing:20) { email.fixedSize(); Spacer(minLength:0); github.fixedSize() }
            VStack(alignment:.leading,spacing:0) { email; github }
        }.font(.headline)
    }
}

struct Setup: View {
    @State private var sample = ""
    @FocusState private var typing: Bool
    @State private var guide = false
    @Environment(\.colorScheme) var scheme
    private var masthead: some View {
        VStack(alignment:.leading, spacing:6) {
            HStack {
                Image(decorative:"TopboxMark")
                    .resizable().scaledToFit()
                    .frame(width:44,height:44)
                    .clipShape(RoundedRectangle(cornerRadius:10,style:.continuous))
                Text("Topbox")
                    .font(.system(.largeTitle,design:.rounded,weight:.bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength:4)
                Text("Build \(Bundle.main.topboxBuild)").font(.caption).foregroundStyle(.secondary)
            }
            NavigationLink {
                AboutTopbox()
            } label: {
                HStack(spacing:8) {
                    AuthorPortrait(size:34)
                    Text("By Jonathan Aquino").font(.subheadline.weight(.medium))
                    Image(systemName:"chevron.right").font(.caption2.bold())
                }.frame(minHeight:44)
            }.accessibilityHint("About Topbox")
        }
    }

    private var setupLinks: some View {
        VStack(spacing:0) {
            DisclosureGroup(isExpanded:$guide) {
                VStack(alignment:.leading,spacing:10) {
                    Text("1. Open Settings → General → Keyboard → Keyboards.")
                    Text("2. Tap Add New Keyboard and choose Topbox. Leave Full Access off.")
                    Text("3. Come back here and tap Swipe here. Hold the globe and choose Topbox.")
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
                    Text("20 themes + custom").font(.caption)
                    Image(systemName:"chevron.right").font(.caption.bold())
                }.frame(minHeight:48).contentShape(Rectangle())
            }
        }.padding(.horizontal,16).padding(.vertical,3)
            .background(.purple.opacity(scheme == .dark ? 0.18 : 0.08),in:RoundedRectangle(cornerRadius:20))
    }

    private var playground: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label("Try a swipe",systemImage:"hand.draw").font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Clear") { sample = "" }
                    .frame(minWidth:44,minHeight:44)
                    .disabled(sample.isEmpty)
            }
            TextField("Swipe here",text:$sample,axis:.vertical)
                .focused($typing).lineLimit(2...6).padding(14)
                .background(.background,in:RoundedRectangle(cornerRadius:14))
                .autocorrectionDisabled()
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
            Text("What makes Topbox different").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            if KeyboardSession.supportsAI {
                feature("Two rows of suggestions","sparkles",
                        "Topbox suggests words in the top row. Apple’s on-device AI adds more in the second.",
                        "Choose 2 to 10 suggestions per row in Typing. That’s up to 20 choices at once. Turn off AI to use both rows for local suggestions. In an empty field, both rows show sentence starters ranked by your usage.\n\nTry swiping “coffee” after “I take milk in my”. Topbox gives the model nearby words, scored candidates and, by default, the start, turns, slow spots and end of your swipe. List mode leaves out the path.\n\nFor a swipe, Topbox asks for twice as many alternatives as there are slots. It keeps words that fit your swipe and skips duplicates and hidden words. If the AI replies after you lift, your word stays put.\n\nAfter lifting, tap either row to correct the word. Space or punctuation switches to next-word suggestions. Turn on Predict after swiping to use the AI row for the next word as soon as you lift. Tap ••• → Run AI sample to see an example.", picture:.rows)
            } else {
                feature("Two rows of suggestions","text.alignleft",
                        "Topbox fills both rows from its dictionary and the words you use.",
                        "Choose 2 to 10 suggestions per row under Keyboard settings → Typing. Pause at the end of a swipe, slide to the word you want and lift. Tap space for next-word suggestions.", picture:.capture("Local"))
            }
            Divider()
            feature("Landscape mode","iphone.landscape",
                    "Choose a single row of letters, the full keyboard or a compact swipe keyboard.",
                    "Choose Landscape keyboard under Theme and keys.\n\nSingle row is the default. Tap a letter or slide to it and lift. Tap 123 for numbers and punctuation and ABC to return to letters.\n\nFull keeps your usual keyboard. Compact keeps swipe typing with one row of suggestions. Tap 123 to see digits in place of suggestions.", picture:.layouts)
            Divider()
            feature("No Full Access needed","hand.raised",
                    "Topbox learns on your phone. You don’t need an account.",
                    "Word prediction runs on your device. Your vocabulary, word pairs and swipe patterns stay in the keyboard unless you export them. You can pause learning or erase it at any time.", picture:.privacy)
            Divider()
            feature("Learns your vocabulary","text.book.closed",
                    "Names, favourite phrases and corrections shape your suggestions.",
                    "Topbox compares your swipe with the routes through the keys for words in its dictionary. It also considers how often you use each word, which words you use together and how you’ve corrected similar swipes.\n\nTap ••• → Word lists to see what it’s learned." + (KeyboardSession.supportsAI ? " In Picks, local means Topbox’s own suggestions. AI means a suggestion from Apple’s on-device model. Both rows of sentence starters count as local." : " Picks counts the words you chose from either row."), picture:KeyboardSession.supportsAI ? .picks : .capture("Words"))
            Divider()
            feature("Your punctuation, one slide away","ellipsis.rectangle",
                    "Put the symbols you reach for most beside the period.",
                    "Tap the period to type it. With the default layout, slide left for a comma or right for a question mark. Lift on the symbol to insert it.\n\nOpen Theme and keys → Punctuation popup to arrange 2 to 9 symbols. The period stays in place. You can also choose a shortcut character for the smiley key and decide whether to tap or hold for emoji search.", picture:.punctuation)
            Divider()
            feature("Fine-tune taps and swipes","slider.horizontal.3",
                    "Adjust how far your finger can drift, when the countdown starts and how long each choice stays highlighted.",
                    "Pause at the end of a swipe to cycle through suggestions. The outline moves through the suggestions one row at a time. Lift on the word you want, or lift on the red × to cancel.\n\nIn Keyboard settings → Swipe settings → Timing and movement, change how soon cycling starts and how long each word stays highlighted. Swipe lock delay sets how long you can resume drawing. Once locked, slide up to a suggestion and lift to choose it. The countdown pauses while you choose. Slide back to the letters to resume.\n\nIf a tap often turns into a swipe, try Higher tap tolerance under Typing. If a small wobble interrupts your pause, increase Movement tolerance. You can also choose from 20 themes or make your own, hide the number row or change how ⌫ works. Tap the question mark beside a setting for an example or explanation.", picture:.cycle)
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
                    VStack(alignment:.leading,spacing:0) {
                        SupportActions()
                        Text("Bug reports, feature requests and pull requests welcome.").font(.subheadline)
                    }
                    playground
                    DailyTip()
                    features
                    VStack(spacing:0) {
                        Divider()
                        pageLink("About Topbox","info.circle") { AboutTopbox() }
                        Divider()
                        pageLink("Privacy","hand.raised") { TopboxPrivacy() }
                        Divider()
                        pageLink("Import / Export","arrow.left.arrow.right") { BackupTransfer() }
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

private struct BackupDocument:FileDocument {
    static let type = UTType(filenameExtension:"gz") ?? .data
    static var readableContentTypes:[UTType] { [type] }
    let bytes:Data
    init(_ bytes:Data) { self.bytes = bytes }
    init(configuration:ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw TopboxBackup.Problem.invalid }
        bytes = data
    }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:bytes)
    }
}

// Receive the keyboard's one insertText call without laying out the JSON in
// the editor. Some input methods deliver the change only after insertion.
private struct BackupReceiver:UIViewRepresentable {
    var receive:(String)->Void
    final class Coordinator:NSObject,UITextViewDelegate {
        var receive:(String)->Void
        init(_ receive:@escaping (String)->Void) { self.receive = receive }
        func textView(_ view:UITextView,shouldChangeTextIn range:NSRange,replacementText text:String) -> Bool {
            if text.utf8.count > 32 { accept(text,from:view) }
            return false
        }
        func textViewDidChange(_ view:UITextView) {
            guard let text = view.text, !text.isEmpty else { return }
            view.text = ""
            if text.utf8.count > 32 { accept(text,from:view) }
        }
        private func accept(_ text:String,from view:UITextView) {
            DispatchQueue.main.async { [weak view,receive] in
                view?.resignFirstResponder()
                receive(text)
            }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(receive) }
    func makeUIView(context:Context) -> UITextView {
        let field = UITextView()
        field.delegate = context.coordinator
        field.font = .preferredFont(forTextStyle:.body)
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.smartInsertDeleteType = .no
        field.backgroundColor = .clear
        field.accessibilityLabel = "Receive backup from Topbox keyboard"
        return field
    }
    func updateUIView(_ view:UITextView,context:Context) { context.coordinator.receive = receive }
}

private struct BackupTransfer:View {
    @State private var field = ""
    @State private var prepared:TopboxBackup.Preview?
    @State private var message = ""
    @State private var pendingFile = false
    @State private var output:BackupDocument?
    @State private var saving = false
    @State private var choosing = false
    @State private var exportPreview = ""
    @State private var exportLabel = ""
    @State private var exportName = ""
    @State private var exportStatus = ""
    @State private var pickingForDeletion = false
    @State private var exportHash = ""
    @State private var savedExport: (url:URL, hash:String)?
    @State private var deletionStatus = ""

    private func deleteExport(_ file:(url:URL,hash:String)) {
        let access = file.url.startAccessingSecurityScopedResource()
        defer { if access { file.url.stopAccessingSecurityScopedResource() } }
        do {
            var coordinationError:NSError?
            var removalError:Error?
            NSFileCoordinator().coordinate(writingItemAt:file.url,options:.forDeleting,error:&coordinationError) { url in
                do { try TopboxBackup.deleteExport(url,expected:file.hash) }
                catch { removalError = error }
            }
            if let error = coordinationError ?? (removalError as NSError?) { throw error }
            if exportHash == file.hash { clearExportField() }
            deletionStatus = "Deleted " + file.url.lastPathComponent
        } catch {
            deletionStatus = "Couldn’t delete the export. Check the file in Files. " + error.localizedDescription
        }
        savedExport = nil
    }

    private func clearExportField() {
        output = nil
        exportPreview = ""
        exportLabel = ""
        exportName = ""
        exportHash = ""
        exportStatus = ""
    }
    private func receive(_ json:String) {
        clearExportField()
        do {
            let item = try TopboxBackup.preview(json)
            let compressed = try BackupFile.compress(json)
            output = BackupDocument(compressed)
            exportPreview = String(json.prefix(160)).replacingOccurrences(of:"\n",with:" ")
            exportHash = item.hash
            exportName = "Topbox-\(item.hash.prefix(10)).json.gz"
            exportLabel = item.label + "\n" + ByteCountFormatter.string(fromByteCount:Int64(compressed.count),countStyle:.file) + " compressed"
        } catch { exportStatus = error.localizedDescription }
    }
    private func open(_ url:URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            if pickingForDeletion {
                let item = try TopboxBackup.preview(BackupFile.read(url))
                deleteExport((url,item.hash))
                return
            }
            prepared = try TopboxBackup.importFile(url,pending:TopboxBackup.file(),preferences:KeyboardPreferences.file())
            pendingFile = true
            if let prepared { savedExport = (url,prepared.hash) }
            deletionStatus = ""
            PreferenceSync.shared.reconcile()
            message = "Settings imported. Open the keyboard to import your word lists."
        } catch {
            if pickingForDeletion { deletionStatus = error.localizedDescription; return }
            message = error.localizedDescription
            load()
        }
    }
    private var exportSection:some View {
        Section {
            TransferSteps.ListView(steps: TransferSteps.exporting).font(.callout)
            HStack(spacing:0) {
                if output != nil {
                    Color.clear.frame(maxWidth:.infinity).frame(height:48)
                        .overlay(alignment:.leading) {
                            Text(verbatim:exportPreview)
                                .font(.system(.body,design:.monospaced))
                                .fixedSize(horizontal:true,vertical:false)
                                .padding(.leading,12)
                                .accessibilityLabel("Backup JSON preview")
                        }
                        .clipped()
                } else {
                    BackupReceiver(receive:receive)
                        .frame(height:48)
                        .overlay(alignment:.leading) {
                            Text("Open keyboard").foregroundStyle(.secondary)
                                .padding(.leading,12).allowsHitTesting(false)
                        }
                }
                if output != nil || !exportStatus.isEmpty {
                    Button(action:clearExportField) {
                        Image(systemName:"xmark.circle.fill")
                            .foregroundStyle(.secondary).frame(width:44,height:44)
                    }.buttonStyle(.plain).fixedSize().accessibilityLabel("Clear export field")
                }
            }
            .background(Color(uiColor:.tertiarySystemFill),in:RoundedRectangle(cornerRadius:10))
            if output != nil { Text(exportLabel) }
            Button("Export to Files") { saving = true }
                .disabled(output == nil)
            if !exportStatus.isEmpty { Text(exportStatus) }
        } header: { Text("Export") } footer: {
            Text("The compressed file contains your settings and learning. Anyone with the file can read it. Swipe logs are excluded.")
        }
    }

    private func load() {
        do {
            prepared = try TopboxBackup.read(TopboxBackup.file())
            pendingFile = true
        } catch CocoaError.fileReadNoSuchFile { pendingFile = false }
        catch { pendingFile = true; message = error.localizedDescription }
    }
    var body:some View {
        Form {
            exportSection
            Section("Import") {
                TransferSteps.ListView(steps: TransferSteps.importing).font(.callout)
                Text("Selecting a backup replaces settings. They can sync through iCloud. Lower limits can remove older words and pairs.").font(.footnote)
                Button("Import from Files") {
                    message = ""
                    pickingForDeletion = false
                    choosing = true
                }.disabled(pendingFile)
                if !message.isEmpty { Text(message).bold() }
                if let item = prepared {
                    Text(item.label)
                    Text("On the Topbox keyboard, tap ••• → Import / Export → Import to replace word lists and swipe learning.")
                }
                TextField("Open keyboard",text:$field)
                    .disabled(prepared == nil)
            }
            Section("After import") {
                Button("Delete temporary import copy",role:.destructive) {
                    do {
                        try TopboxBackup.clear(TopboxBackup.file())
                        prepared = nil
                        pendingFile = false
                        message = "Temporary import copy deleted."
                    } catch { message = error.localizedDescription }
                }.disabled(!pendingFile)
                Button(role:.destructive) {
                    deletionStatus = ""
                    if let savedExport { deleteExport(savedExport) }
                    else { pickingForDeletion = true; choosing = true }
                } label: {
                    VStack(alignment:.leading,spacing:4) {
                        Text("Delete export")
                        Text(savedExport?.url.lastPathComponent ?? "Choose a backup in Files to delete it.")
                            .font(.footnote)
                    }
                }
                if !deletionStatus.isEmpty { Text(deletionStatus) }
                Text("Delete temporary import copy removes the copy Topbox made for the keyboard. Delete export removes the saved file from Files.").font(.footnote)
            }

        }.fileExporter(isPresented:$saving,document:output,contentType:BackupDocument.type,
                       defaultFilename:exportName) { result in
            switch result {
            case .success(let url):
                savedExport = (url,exportHash)
                deletionStatus = ""
                exportStatus = "Saved " + url.lastPathComponent
            case .failure(let error): exportStatus = error.localizedDescription
            }
        }.fileImporter(isPresented:$choosing,allowedContentTypes:[BackupDocument.type,.json,.plainText]) { result in
            switch result {
            case .success(let url): open(url)
            case .failure(let error): message = error.localizedDescription
            }
        }.navigationTitle("Import / Export").navigationBarTitleDisplayMode(.inline)
            .onAppear { load() }.scrollDismissesKeyboard(.interactively)
    }
}

// Only the containing app offers tips. No keyboard feature depends on a purchase.
private struct CoffeeTips: View {
    private static let ids = ["small","medium","large"].map { "ca.jona.GlideOffline.tip." + $0 }
    @State private var products: [Product] = []
    @State private var buying = false
    @State private var message = ""

    private static func finish(_ result: VerificationResult<StoreKit.Transaction>) async -> Bool {
        guard case .verified(let transaction) = result,
              ids.contains(transaction.productID), transaction.productType == .consumable,
              transaction.revocationDate == nil else { return false }
        await transaction.finish()
        return true
    }

    static func listen() async {
        // Pick up interrupted purchases and approvals that arrive after the sheet closes.
        async let pending: Void = finishPending()
        for await update in StoreKit.Transaction.updates {
            _ = await finish(update)
        }
        await pending
    }

    private static func finishPending() async {
        for await pending in StoreKit.Transaction.unfinished {
            _ = await finish(pending)
        }
    }

    private func load() async {
        products = []
        guard AppStore.canMakePayments,
              let available = try? await Product.products(for:Self.ids), !Task.isCancelled else { return }
        products = Self.ids.compactMap { id in
            available.first { $0.id == id && $0.type == .consumable }
        }
    }

    private func buy(_ product: Product) async {
        guard !buying else { return }
        buying = true
        defer { buying = false }
        message = ""
        do {
            switch try await product.purchase() {
            case .success(let result):
                message = await Self.finish(result) ? "Thanks for the coffee!" : "Apple couldn’t verify this tip."
            case .pending: message = "Waiting for approval."
            case .userCancelled: break
            @unknown default: message = "Couldn’t complete the tip."
            }
        } catch { message = "Couldn’t complete the tip. Try again later." }
    }

    private var buttons: some View {
        ForEach(products) { product in
            Button(product.displayPrice) { Task { await buy(product) } }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .fixedSize()
                .accessibilityLabel("Tip \(product.displayPrice)")
        }
    }

    var body: some View {
        VStack(alignment:.leading, spacing:10) {
            if !products.isEmpty {
                Text("Enjoying Topbox? Buy me a coffee.").font(.headline)
                ViewThatFits(in:.horizontal) {
                    HStack { buttons }
                    VStack(alignment:.leading) { buttons }
                }.disabled(buying)
                Text("Optional one-time tip. All features stay the same.").font(.footnote)
                if !message.isEmpty { Text(message).font(.callout) }
                Divider()
            }
        }
        .task {
            await load()
            for await _ in Storefront.updates { await load() }
        }
    }
}

private struct AboutTopbox:View {
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                AuthorPortrait(size:104).frame(maxWidth:.infinity)
                Text("I built Topbox because I wanted a keyboard that adapts to me. One that learns how I type, gives me control over its behaviour, and keeps my conversations private.")
                Text("I use it every day, and I’m constantly making it better.")
                Text("Jonathan Aquino").font(.system(.title3,design:.serif).italic())
                Divider()
                CoffeeTips()
                Text("Get in touch").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Text("I’d love to hear your feature requests and bug reports. What were you trying to type? What did Topbox do instead?")
                Text("If a suggestion looks wrong, it helps if you send me the swipe log. Turn on Swipe logs in Keyboard settings → Troubleshooting, reopen the keyboard and try again.")
                Text("In your email, tap ••• → Swipe logs on the keyboard. Find the relevant log and tap Insert log. Check it before sending because it can include nearby text. You can turn Swipe logs off when you’re done.")
                Link(destination:TopboxLinks.support) {
                    Label("Email support",systemImage:"envelope.fill").frame(maxWidth:.infinity,minHeight:32)
                }.buttonStyle(.borderedProminent)
                Text(verbatim:TopboxLinks.supportAddress).textSelection(.enabled).font(.callout)
                Text("Topbox is open source. I welcome pull requests on GitHub, even for tiny fixes.")
                Link("View Topbox on GitHub",destination:TopboxLinks.source).font(.headline)
                Link("Topbox website",destination:TopboxLinks.website).font(.headline)
                    .accessibilityHint("Watch a short video of the keyboard in use.")
                Link("Privacy policy",destination:TopboxLinks.privacy).font(.headline)
                NavigationLink("Acknowledgements") { TopboxAcknowledgements() }.font(.headline)
                Divider()
                Text("Topbox · Build \(Bundle.main.topboxBuild)").font(.callout)
            }.padding(24).frame(maxWidth:600,alignment:.leading)
        }.navigationTitle("About Topbox").navigationBarTitleDisplayMode(.inline)
    }
}

private struct TopboxAcknowledgements:View {
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                Text("Thanks to the people behind these projects.")
                VStack(alignment:.leading,spacing:6) {
                    Link("Tatoeba",destination:URL(string:"https://tatoeba.org/en/downloads")!).font(.headline)
                    Text("I used Tatoeba’s English sentences released under CC0 to count how often words appear on their own and in pairs. Topbox uses those counts to rank suggestions.")
                }
                VStack(alignment:.leading,spacing:6) {
                    Link("Unicode",destination:URL(string:"https://home.unicode.org/")!).font(.headline)
                    Text("Emoji search uses names and keywords from Unicode Emoji and the Unicode Common Locale Data Repository (CLDR).")
                    DisclosureGroup("Unicode licence") {
                        Text(verbatim:EmojiIndex.shared.licence)
                            .font(.callout).textSelection(.enabled).padding(.top,8)
                    }
                }
                VStack(alignment:.leading,spacing:6) {
                    Link("zlib",destination:URL(string:"https://zlib.net/")!).font(.headline)
                    Text("Topbox uses zlib to compress backups when you export them and unpack them when you import them.")
                }
            }.padding(24).frame(maxWidth:600,alignment:.leading)
        }.navigationTitle("Acknowledgements").navigationBarTitleDisplayMode(.inline)
    }
}

private struct TopboxPrivacy:View {
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                Link("Read the full privacy policy",destination:TopboxLinks.privacy).font(.headline)
                Label("Your typing stays on your device",systemImage:"hand.raised").font(.headline)
                Text("Topbox works without Full Access. It uses its dictionary and your typing history to suggest words. If you turn on AI, Apple’s model uses nearby text in the field you’re typing in. The keyboard doesn’t send your words to a server.")
                Text("What the keyboard remembers").font(.headline)
                Text("Your learned words stay in the keyboard’s private storage on your iPhone. I can’t see them. Topbox also remembers word pairs, corrections and swipe patterns. To stop automatic learning, AI suggestions and recording, turn on Pause learning in Keyboard settings. Tap ••• → Word lists to review words or ••• → Erase learning to clear your history.")
                Text("What syncs with iCloud").font(.headline)
                Text("If you use iCloud, Topbox syncs preferences such as your theme, custom keys and learning limits. Topbox doesn’t sync your learning or swipe logs.")
                Text("Manual backups").font(.headline)
                Text("Export sends your settings and learning to the active field. Use the field in Topbox to save a compressed file in Files. The file is unencrypted. Preparing an import saves a protected copy on this device until you delete it. Logs are excluded.")
                Text("Optional logs").font(.headline)
                Text("Swipe logs are off by default. If you turn them on, Topbox saves up to 50 logs. These can include letters you typed, nearby text and AI replies. Recording continues until you turn it off. Turning it off clears the logs when the keyboard next opens.")
                Text("Tap ••• → Swipe logs to review or clear logs. Inserting a log shares its contents with the app you’re typing in. Check for private details before copying or sharing it.")
            }.padding(22).frame(maxWidth:600,alignment:.leading)
        }.navigationTitle("Privacy").navigationBarTitleDisplayMode(.inline)
    }
}

private struct DailyTip:View {
    private static let landscapeTitle = "Landscape mode"
    private static let allTips:[(String,String,Guide.Picture)?] = [
        ("Slide to pick a word","Pause until the swipe locks. Without lifting, slide up to a suggestion. Lift when it’s outlined to insert it.", .cycle),
        ("Changed your mind?","While sliding across the suggestions, move back down to the letters. The countdown starts again on the choice you left.", .cycle),
        ("Cancel without waiting","Once the swipe locks, slide to the red × and lift. Topbox won’t type or learn that swipe.", .cycle),
        ("Take your time choosing","Slide up to the suggestions after the swipe locks. The countdown pauses while you choose.", .timing),
        ("Slide up sooner","If sliding up adds letters to your swipe, wait a little longer after the countdown starts. Or set Swipe lock delay to 0 ms to lock immediately.", .timing),
        ("Finish a tricky turn","Do pauses halfway through a word lock your swipe too soon? Increase Pause to start under Swipe settings → Timing and movement.", .path),
        ("Allow a little wobble","If the countdown keeps restarting while you hold still, increase Movement tolerance. Try one step at a time.", .drift),
        ("Skip the countdown","Turn off Cycle on pause if you prefer to lift and tap a correction. You’ll still see guesses as you swipe.", .timing),
        ("Correct “pat” to “path”","If you lift on “pat” but meant “path”, tap “path” in the suggestions before you continue. Topbox replaces the word in your text.", .revisit),
        ("Add an ending","With one-character backspace, tap ⌫ once after swiping “ellipse” to remove the space. Type “s” and press space to get “ellipses”.", .capture("Tap")),
        ("Keep a word where you found it","Lift on the third word in a countdown and it stays in the third slot. You can still tap another choice to correct it.", .cycle),
        KeyboardSession.supportsAI ? ("Make the next row predictable","Turn on Predict after swiping to see possible next words in the sparkle row as soon as you lift. The top row still corrects your swipe.", .next) : nil,
        KeyboardSession.supportsAI ? ("Give yourself two rows of corrections","Leave Predict after swiping off to keep both rows focused on the word you just swiped. Type a colon or press space to move on.", .rows) : nil,
        KeyboardSession.supportsAI ? ("Find a missing completion","Try tapping the first few letters of a word. The sparkle row can complete that prefix even when the word is missing from Topbox’s dictionary.", .capture("Tap")) : nil,
        KeyboardSession.supportsAI ? ("Try “missp”","Type “too easy to missp”. If the first AI reply gives no new matches, Topbox can try again using just the letters you typed.", .prefix) : nil,
        ("Back up a few letters","Backspace into a word and watch the suggestions change. Both rows can help finish the letters that are left.", .capture("Tap")),
        ("Type numbers uninterrupted","Typing a number pauses word suggestions. You can enter a price or a decimal without Topbox trying to finish it as a word.", .digits),
        ("Get more room for text","Turn off Number row under Theme and keys. The keyboard gets shorter and you can still reach the digits with 123.", .digits),
        ("Find more symbols","Tap 123, then #+= for symbols like €, £ and ¥. Tap 123 again to return to the first symbol page.", .capture("Symbols")),
        ("Slide left for a comma","On the default layout, touch the period key, slide one position left and lift. A quick tap still types a period.", .punctuation),
        ("Cancel a punctuation choice","Opened the symbol popup by accident? Move your finger outside the picker and lift to leave your text alone.", .punctuation),
        ("Put an apostrophe closer","In Punctuation popup, select a spot next to the period and choose the apostrophe. The two symbols swap places.", .punctuation),
        ("Make room for a dollar sign","The period popup holds up to nine symbols. Tap Add to create a spot on the left, or replace a symbol you rarely use.", .punctuation),
        ("Put the comma back on tap","Open Theme and keys → Key beside space and turn off Emoji search on tap. Tap for your shortcut and hold for emoji search.", .capture("Shortcut")),
        ("Give a favourite emoji its own key","Under Key beside space, paste a single emoji as your shortcut and tap Use. With emoji search on tap, hold the smiley to insert it.", .capture("Shortcut")),
        ("Swipe to find an emoji","Open emoji search and swipe “tiger” instead of tapping each letter. Tap the checkmark to insert the first result.", .capture("Tiger")),
        ("Fix a name’s capitalization","In ••• → Word lists → Custom, swipe left and tap Edit. Change “mira” to “Mira” and save. You’ll have one entry with the original counts.", .capture("Custom")),
        ("Keep a special spelling","Open Custom, swipe left on a learned word and tap Edit. Save it as written to make it a manually added word.", .capture("Custom")),
        ("Save punctuation with a name","Try adding “Nathan’s” or “Jean-Luc” in ••• → Add a word. Hold the period key and slide to the punctuation you need.", .capture("Name")),
        ("Catch a typo before it sticks","Edit a word you just finished, then press space. A typo learned only once drops out when you replace it. Manually saved words stay.", .capture("Recent")),
        ("Bring back a hidden word","Add it again with ••• → Add a word. With learning on, you can also type the whole word and finish it with a space.", .capture("Hidden")),
        ("Search your vocabulary","In Word lists, tap the magnifying glass, enter part of a word and tap Show. Your search stays out of the message you’re writing.", .capture("Words")),
        KeyboardSession.supportsAI ? ("Read the counts","In Picks, “3 local, 4 AI” means you chose the word three times from Topbox’s suggestions and four times from Apple’s AI suggestions.", .capture("Words")) : nil,
        ("See what follows “good”","Open Word lists → Pairs and search for “good”. Look for combinations like “good morning” and “good luck” and compare their counts.", .capture("Pairs")),
        KeyboardSession.supportsAI ? ("Understand the first two rows","In an empty field, both rows show sentence starters ranked on your device. The sparkle icon appears when the second row switches to AI.", .capture("Starters")) : nil,
        KeyboardSession.supportsAI ? ("Why only one AI word?","Topbox skips duplicates and words already visible above. If AI offers “there” and “more” and “there” is already on top, only “more” appears below.", .rows) : nil,
        KeyboardSession.supportsAI ? ("Give AI more context","Under Swipe settings → AI candidates and context, raise Previous words from 12 to as many as 100. How much text is available depends on the app.", .context) : nil,
        KeyboardSession.supportsAI ? ("Try a shorter candidate list","If swipe suggestions from AI take a while, reduce Swipe candidates. This shortens the list sent to the on-device model without changing the number of buttons.", .scores) : nil,
        KeyboardSession.supportsAI ? ("Let AI look beyond the list","Choose List + swipe path to give AI the start, turns, slow spots and end of your swipe. It can propose a word the initial list missed.", .path) : nil,
        KeyboardSession.supportsAI ? ("Keep AI on the list","Choose List under Swipe strategy to restrict AI to Topbox’s swipe candidates. Tap typing can still suggest new completions.", .scores) : nil,
        KeyboardSession.supportsAI ? ("Use Topbox without AI","Turn off AI under Typing to use both rows for suggestions from the dictionary and your typing history.", .capture("Local")) : nil,
        KeyboardSession.supportsAI ? ("See why a word was skipped","With Swipe logs on, open ••• → Swipe logs. Find AI predictions discarded to see why a word didn’t make the row.", .reports) : nil,
        ("Read your swipe path","In a swipe log, compare the full path with the condensed one. A key you crossed on the way to another letter can disappear from the shorter path.", .path),
        ("Know when you’re recording","The red REC badge means swipe logging is on. Logs can include nearby text. Turn off Swipe logs in Troubleshooting when you’re done.", .capture("Record")),
        ("Check which build is running","Tap ••• and look beside the Topbox icon. That’s the build of the keyboard you’re typing with.", .capture("Record")),
        ("Try a fresh starting point","Restore swipe defaults resets timing, suggestion count and swipe options. It keeps your theme and learned words.", .defaults),
        ("Make space for more words","In Learning limits, you can increase the limits to 25,000 words and 50,000 word pairs. Lowering a limit will remove less frequently used entries.", .capture("Words")),
        ("Keep your typing on your device","You can leave Full Access off. Topbox learns your words and swipes without it.", .privacy),
        ("Pick up where you left off","Browse with Previous and Next. Topbox remembers your place and moves forward one tip each day.", .browse),
        ("Get help where you are","Tap the ? beside a keyboard setting to see what it changes. Try Swipe lock delay for help with the timing of a slide.", .capture("Menu")),
        ("Delete a word","Swipe left from ⌫. When the key expands, lift to delete the word. Slide back before lifting to cancel.", .delete),
        ("Wait for the right word","Pause at the end of a swipe. Lift on the word you want. If none fit, lift when the red × at the end of the second row lights up.", .cycle),
        ("Make room to read","Tap ••• → Minimize keyboard. Tap the Maximize keyboard bar when you’re ready to type again.", .capture("Menu")),
        ("Teach Topbox a name","Tap ••• → Add a word. Use Shift for capitals and the period key’s popup for an apostrophe.", .capture("Name")),
        ("Find a question mark","Touch the period key and slide right to ? on the default layout. Lift to type it.", .punctuation),
        ("Keep your spelling","When tapping letters, choose the first suggestion to keep your exact spelling and capitalization.", .capture("Tap")),
        ("See what you’ve taught it","Open ••• → Word lists → Recent to see the last ten words Topbox learned or you added.", .capture("Recent")),
        ("Give yourself more time","In Swipe settings → Timing and movement, increase Time per word to slow the countdown.", .timing),
        ("Switch from taps to swipes","Type a word, then swipe the next one. Topbox adds the space between them in ordinary text fields.", .tolerance),
        ("Find an emoji","Tap the smiley beside space and type a search like “heart”. Tap a result to insert it. Your search stays in the keyboard.", .capture("Emoji")),
        ("Undo a swipe with one tap","Prefer to undo a whole swipe? Enable Tap ⌫ to undo a swipe in Swipe settings. Otherwise a tap removes just one character.", .tapUndo),
        ("Hide a typo","Hold a suggestion and choose Forget. You can bring it back later from ••• → Word lists → Hidden.", .capture("Hidden")),
        KeyboardSession.supportsAI ? ("Explore the sparkle row","Hold the sparkles to learn where the extra choices come from. Apple’s on-device AI can add alternatives while you type.", .rows) : nil,
        ("Adjust the number of choices","Open Keyboard settings → Typing → Suggestions. Fewer choices leave more room for long words.", .capture("Local")),
        ("Change your colours","Open Theme and keys → Theme to try one of 20 palettes. Reopen the keyboard to see the change.", .palette),
        ("Keep digits within reach","With the number row hidden, tap 123 to get the digits. Tap abc to return to letters.", .digits),
        KeyboardSession.supportsAI ? ("Check your picks","In ••• → Word lists → Picks, see how often you chose each word from Topbox or from on-device AI.", .picks) : nil,
        ("Pause learning","Turn on Pause learning in Keyboard settings to stop learning new words while keeping the ones you’ve already taught Topbox.", .learning),
        ("Make tapping easier","If your finger slips and a tap becomes a swipe, try Higher tap tolerance under Typing.", .tolerance),
        ("Get the next word","After a swipe, tap space to move on to next-word suggestions. Topbox keeps just one space.", .next),
        ("Choose your shortcut","By default, holding the smiley types a comma. Change that character under Theme and keys.", .shortcut),
        KeyboardSession.supportsAI ? ("Try the AI sample","Tap ••• → Run AI sample to see how Apple’s model handles a sample swipe for “coffee”. It uses a sample sentence instead of your text.", .path) : nil,
        ("Forget a word pair","Swipe left on a pair in Word lists → Pairs and tap Delete. Both words stay available on their own.", .capture("Pairs")),
        ("Moving to a new device?","Open Import / Export in Topbox. On the keyboard, tap ••• → Import / Export → Export and confirm, then tap Export to Files. On your new phone, select the file in Import from Files to restore settings. On the keyboard, tap ••• → Import / Export → Import to restore learning.", .transfer),
        ("Make your own theme","In Theme and keys → Theme, tap Custom. Start from a theme you like, pick your colours and tap Save. Reopen the keyboard to try it.", .palette),
        ("Go back a few words","Accepted the wrong word? Backspace until the cursor is right after its last letter. Tap one of the original suggestions to replace it.", .revisit),
        ("How far back can I go?","Topbox remembers the choices for your last 10 words in this field. Change Words to revisit under Typing, or set it to zero to turn it off.", .revisit),
        ("Celebrate a name","Add a name to Confetti words under Typing. Type or swipe it for a burst of colour.", .confetti),
        ("Adjust key height","In Theme and keys, set portrait and landscape key heights separately. Try 48 points for taller keys or 40 to see more of your text.", .height),
        ("Move the tap bubble","In Theme and keys, choose Top, Left, Bottom or Right for the portrait preview. Turn off Portrait tap bubbles if you prefer to type without them.", .bubble),
        ("Slide to a key in landscape","In Single row, keep your finger down and slide until the bubble shows the key you want. Lift to type it. Choose Left or Right under Theme and keys → Landscape preview. Turn off Landscape tap bubbles to see them only as you slide.", .bubble),
        (landscapeTitle,"In Theme and keys → Landscape keyboard, choose Single row, Full or Compact. Compact gives you swipe typing and one suggestion row. Tap 123 for numbers.", .landscape),
        ("Set your own punctuation","Open Theme and keys → Punctuation popup. Select a position, then choose the symbol you’d like there.", .punctuation)
    ]
    private static let tips = allTips.compactMap { $0 }

    @Environment(\.scenePhase) private var phase
    @AppStorage("dailyTip.position") private var position = ""
    @State private var day = TipPosition.day(Date())
    @State private var browsing = false
    private var count:Int { Self.tips.count }
    private var index:Int {
        TipPosition.index(position, day:day, titles:Self.tips.map { $0.0 })
    }
    private func refreshDay() {
        let today = TipPosition.day(Date())
        if day != today { browsing = false; day = today }
    }
    private func step(_ direction:Int) {
        refreshDay()
        let next = (index + direction + count) % count
        position = TipPosition.save(title:Self.tips[next].0, day:day)
        browsing = true
    }

    var body:some View {
        let tip = Self.tips[index]
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Label(!browsing ? "Tip of the day" : "Typing tips",systemImage:"lightbulb.fill")
                    .font(.subheadline.bold()).foregroundStyle(.tint)
                Spacer()
                Text("\(index + 1) of \(count)").font(.caption.monospacedDigit())
            }
            Text(tip.0).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            GuideContent(item:Guide(tip.0,tip.1,picture:tip.2))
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
                Toggle("Swipe logs",isOn:Binding(get:{ recordingID != nil },set:{ on in
                    do {
                        recordingID = try DiagnosticSettings.set(on)
                        diagnosticError = false
                    } catch { diagnosticError = true }
                }))
                info(KeyboardSession.supportsAI ? .diagnostics : Guide("Swipe logs","Recording stays on until you turn it off. Open ••• → Swipe logs to review your swipe paths and suggestions. Check for private text before sharing a log.", picture:.reports))
            }
            if diagnosticError { Text("Couldn’t change Swipe logs. Try again.").foregroundStyle(.red) }
        } header: {
            Text("Troubleshooting")
        } footer: {
            Text(KeyboardSession.supportsAI
                ? "Keeps the last 50 swipes and completed AI predictions, including nearby private text across apps. Turn this off to clear logs the next time the keyboard opens."
                : "Keeps the last 50 swipes, including nearby private text across apps. Turn this off to clear logs the next time the keyboard opens.")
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
            if !KeyboardSession.supportsAI && setting == .words {
                info(Guide("Suggestions","Choose how many words fit in each row. Six gives you up to twelve choices. Fewer choices leave more room for long words.", picture:.capture("Local")))
            } else {
                info(.setting(setting))
            }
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
            if KeyboardSession.supportsAI {
                option(.live,$prefs.live)
                if prefs.live {
                    option(.nextWord,Binding(get:{ prefs.predictAfterSwipe },set:{ prefs.nextWordMode = $0 }))
                }
            } else {
                Text("AI features are unavailable on this phone. Topbox still works well without AI and uses both rows for local suggestions.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            number(.words)
            number(.recall)
            option(.steady,$prefs.steady,"Higher tap tolerance")
            VStack(alignment:.leading,spacing:6) {
                HStack {
                    Text("Confetti words")
                    Spacer()
                    Button("Reset") { prefs.confettiWords = nil }
                        .buttonStyle(.borderless).disabled(prefs.confettiWords == nil)
                        .accessibilityLabel("Reset confetti words to Topbox")
                }
                TextField("Off",text:Binding(get:{ prefs.confettiList },set:{
                    prefs.confettiWords = String($0.prefix(1024))
                }),axis:.vertical)
                    .lineLimit(1...4).textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .accessibilityLabel("Confetti words")
                Text("Type or swipe any of these words for a burst of confetti. Separate words with commas or spaces. Capitalization doesn’t matter. Clear the list to turn it off.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        } header: {
            Text("Typing")
        } footer: {
            if saved == nil {
                Text("Tap Apply to keyboard to start using these settings. Theme, key beside space, punctuation and Swipe logs save immediately.")
            } else {
                Text("Changes save automatically. Reopen the keyboard to use them.")
            }
        }
    }

    private var appearance:some View {
        Section("Theme and keys") {
            HStack(spacing:4) {
                NavigationLink { ThemeGallery(selection:prefs.theme,custom:prefs.customColours,choose:chooseTheme) { colours in
                    prefs.customColours = colours
                    chooseTheme(Palette.customID)
                } } label: {
                    let theme = prefs.palette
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
            number(.keyHeight)
            option(.portraitPreview,$prefs.portraitBubbles)
            if prefs.portraitBubbles {
                Picker("Portrait preview",selection:$prefs.portraitDirection) {
                    ForEach(PortraitPreview.allCases,id:\.self) { Text($0.title).tag($0) }
                }
            }
            HStack {
                Picker("Landscape keyboard",selection:$prefs.landscapeLayout) {
                    ForEach(LandscapeLayout.allCases,id:\.self) { Text($0.title).tag($0) }
                }
                info(.landscapeLayout)
            }
            number(.landscapeHeight)
            HStack {
                Picker("Landscape preview",selection:$prefs.previewRight) {
                    Text("Left").tag(false)
                    Text("Right").tag(true)
                }
                info(.preview)
            }
            option(.tapPreview,$prefs.tapBubbles,"Landscape tap bubbles")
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
                PopupEditor(picker:PunctuationPicker(prefs.punctuation),theme:prefs.palette,save:choosePopup)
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
            if KeyboardSession.supportsAI {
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
            }
            HStack {
                Button("Restore swipe defaults") {
                    prefs.resetSwipes(includeAI:KeyboardSession.supportsAI)
                    saveImmediate(theme:false)
                }.buttonStyle(.borderless)
                Spacer()
                info(KeyboardSession.supportsAI ? .defaults : Guide("Restore swipe defaults","Reset timing and movement, show six suggestions per row and turn cycling and swipe deletion back on. Tapping backspace deletes one character.", picture:.defaults))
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
                    Text(sync.issue ?? "Open Topbox on each device to sync settings with iCloud. Learned words, word pairs and swipe logs stay on each device.")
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
                            Text(prefs.palette.name+" saved · Reopen the keyboard").font(.callout)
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

private struct CustomThemeEditor:View {
    @State var colours:KeyboardColours
    let save:(KeyboardColours)->Void
    @Environment(\.dismiss) private var dismiss

    private var preview:Palette { Palette.lookup(Palette.customID,colours) }

    private func picker(_ label:String, _ key:WritableKeyPath<KeyboardColours,Int>, _ colour:Color) -> some View {
        ColorPicker(label,selection:Binding(get:{ colour },set:{ value in
            let rgb = value.resolve(in:EnvironmentValues())
            func channel(_ v:Float) -> Int { Int((min(1,max(0,v))*255).rounded()) }
            colours[keyPath:key] = channel(rgb.red)<<16 | channel(rgb.green)<<8 | channel(rgb.blue)
        }),supportsOpacity:false)
    }

    var body:some View {
        NavigationStack {
            Form {
                Section {
                    PalettePreview(palette:preview).frame(height:154)
                        .overlay {
                            Path { path in
                                path.move(to:CGPoint(x:42,y:26))
                                path.addCurve(to:CGPoint(x:200,y:88),
                                    control1:CGPoint(x:240,y:20),control2:CGPoint(x:60,y:78))
                            }.stroke(preview.trail,style:StrokeStyle(lineWidth:4,lineCap:.round))
                        }
                    Menu("Start from a theme") {
                        ForEach(Palette.all) { theme in
                            Button(theme.name) { colours = theme.colours }
                        }
                    }
                }
                Section {
                    picker("Background",\.base,preview.base)
                    picker("Letter keys",\.letters,preview.letters)
                    picker("Other keys",\.accents,preview.accents)
                    picker("Text",\.ink,preview.ink)
                    picker("Swipe trail",\.trail,preview.trail)
                }
            }
            .navigationTitle("Custom theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("Save") { save(colours); dismiss() } }
            }
        }
    }
}

private struct ThemeGallery:View {
    let selection:Int
    let custom:KeyboardColours?
    let choose:(Int)->Void
    let saveCustom:(KeyboardColours)->Void
    @State private var editing = false
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        ScrollView {
            Button { editing = true } label: {
                HStack {
                    Label("Custom",systemImage:"paintpalette")
                    Spacer()
                    if selection == Palette.customID { Image(systemName:"checkmark.circle.fill") }
                    Text(custom == nil ? "Choose colours" : "Edit colours")
                }.padding()
            }
            .sheet(isPresented:$editing) {
                CustomThemeEditor(colours:custom ?? Palette.lookup(selection).colours,save:saveCustom)
            }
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
                Text("Enable Swipe logs under Keyboard settings → Troubleshooting. Reproduce the issue here or in Try a swipe. Tap the editor below and switch to Topbox.")
                Text("Tap ••• → Swipe logs → Insert log and confirm. Review the text and remove private details before sharing.").font(.callout)
                TextEditor(text:$report).focused($editing).frame(minHeight:165)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .font(.system(.callout,design:.monospaced))
                    .padding(6).overlay(RoundedRectangle(cornerRadius:12).stroke(.secondary))
                    .accessibilityLabel("Swipe log editor")
                HStack {
                    Button {
                        editing = false
                        UIPasteboard.general.setItems([["public.utf8-plain-text":report]],options:[
                            .localOnly:true,.expirationDate:Date().addingTimeInterval(600)])
                        copied = true
                    } label: { Label(copied ? "Copied" : "Copy log",systemImage:copied ? "checkmark" : "doc.on.doc") }
                    .buttonStyle(.borderedProminent)
                    ShareLink(item:report,subject:Text("Topbox swipe log")) { Label("Share",systemImage:"square.and.arrow.up") }
                }.disabled(report.isEmpty)
                Text("Copy stays on this device for up to 10 minutes. Leaving this screen clears the editor.").font(.footnote).foregroundStyle(.secondary)
                Button("Clear editor",role:.destructive) { report = "" }.disabled(report.isEmpty)
            }.padding()
        }.navigationTitle("Swipe logs").navigationBarTitleDisplayMode(.inline)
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
            Text("Choosing an existing symbol swaps positions. Reopen Topbox’s keyboard to see changes.").font(.footnote).foregroundStyle(.secondary)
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
                            if keyboard.modelSupported { Text(keyboard.history.swipeStrategy.title).fontWeight(.semibold) }
                            Spacer()
                            Text("\(keyboard.history.counts.count) learned")
                        }
                        if keyboard.modelSupported {
                            HStack {
                                Label(pick,systemImage:"sparkles").fontWeight(.semibold)
                                Spacer()
                                Text(aiState).multilineTextAlignment(.trailing)
                            }
                        }
                    }.font(.subheadline).padding(12)
                        .background(.teal.opacity(0.11),in:RoundedRectangle(cornerRadius:14))
                    HStack {
                        Button("Coffee swipe") {
                            doc.start("I take milk in my ")
                            keyboard.swipe(Recognizer.path("coffee"))
                        }
                        if keyboard.modelSupported {
                            Button("AI sample") {
                                keyboard.close()
                                keyboard.mode = .model
                                keyboard.testModel()
                            }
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
                        Label("Swipe log editor",systemImage:"doc.text.magnifyingglass")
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
