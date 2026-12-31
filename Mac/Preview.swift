import SwiftUI
import AppKit

@MainActor final class Scratch:ObservableObject, Document {
    @Published var beforeCursor = ""
    var afterCursor = ""
    var documentID = UUID()
    var selected = false
    func insert(_ text:String) { beforeCursor += text }
    func delete() { if !beforeCursor.isEmpty { beforeCursor.removeLast() } }
    func nextKeyboard() { session.gear() }
    lazy var session = KeyboardSession(document:self,store:LocalStore(
        file:URL.applicationSupportDirectory.appending(path:"Glide Practice/learning.plist")))
}

struct Preview:View {
    @StateObject private var draft = Scratch()
    var body: some View {
        VStack(spacing:18) {
            HStack {
                Label("Flourish",systemImage:"hand.draw.fill").font(.largeTitle.bold())
                Spacer()
                Label("Offline practice",systemImage:"lock.fill").foregroundStyle(.teal)
            }
            VStack(alignment:.leading,spacing:14) {
                Text("Drag across the letters to type").font(.title2.bold())
                Text("Try “good morning”. Pick a suggestion or swipe the next word to accept. Use the gear to train on a name.")
                    .font(.body).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                HStack(alignment:.bottom) {
                    Text(draft.beforeCursor.isEmpty ? "Your words appear here" : String(draft.beforeCursor.suffix(100)))
                        .font(.title2).foregroundStyle(draft.beforeCursor.isEmpty ? .secondary : .primary)
                        .frame(maxWidth:.infinity,minHeight:64,alignment:.topLeading)
                    Button("Clear") { draft.session.close(); draft.beforeCursor = "" }
                }.padding(14).background(.background,in:RoundedRectangle(cornerRadius:14))
            }.padding(20).background(Color.teal.opacity(0.12),in:RoundedRectangle(cornerRadius:22))
            Board(controller:draft.session).frame(height:330)
                .padding(6).background(.background,in:RoundedRectangle(cornerRadius:18))
            Text("Practice history stays on this Mac. It does not sync to your iPhone.")
                .font(.callout).foregroundStyle(.secondary)
        }.padding(24).frame(width:560)
            .onAppear { NSApp.setActivationPolicy(.regular); NSApp.activate(ignoringOtherApps:true) }
    }
}
@main struct PracticeApp: App {
    var body:some Scene {
        Window("Flourish Practice",id:"main") { Preview() }.windowResizability(.contentSize)
    }
}
