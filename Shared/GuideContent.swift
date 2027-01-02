#if os(iOS)
import SwiftUI

enum TransferSteps {
    enum Location: String { case app = "Topbox app", keyboard = "Topbox keyboard", files = "Files" }
    typealias Step = (Location, String)
    static let exporting: [Step] = [
        (.app, "Under Export, tap Open keyboard."),
        (.keyboard, "On the Topbox keyboard, tap ••• → Import / Export."),
        (.keyboard, "Tap Export, then Confirm export."),
        (.app, "Check the counts and tap Export to Files."),
        (.files, "Choose a folder and tap Save.")
    ]
    static let importing: [Step] = [
        (.app, "Tap Import from Files. Selecting the .json.gz file restores settings immediately."),
        (.app, "Under Import, tap Open keyboard."),
        (.keyboard, "On the Topbox keyboard, tap ••• → Import / Export."),
        (.keyboard, "Tap Import to replace word lists and swipe learning."),
        (.app, "After Import done, tap Delete temporary import copy in the app. If you no longer need the file in Files, tap Delete export too.")
    ]

    struct ListView: View {
        let steps: [Step]
        @ScaledMetric(relativeTo: .callout) private var size: CGFloat = 19
        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(steps.indices, id: \.self) { i in
                    let (location, instruction) = steps[i]
                    HStack(alignment: .top, spacing: 7) {
                        Text("\(i + 1).").monospacedDigit()
                        Group {
                            if location == .app {
                                Image("TopboxMark", bundle: .main).renderingMode(.original)
                                    .resizable().clipShape(RoundedRectangle(cornerRadius: size * 0.22))
                            } else {
                                Image(systemName: location == .keyboard ? "keyboard" : "folder")
                                    .resizable().scaledToFit()
                            }
                        }.frame(width: size, height: size)
                        Text(instruction).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(i + 1). \(location.rawValue). \(instruction)")
                }
            }
        }
    }
}


/// Simulator captures use fictional examples and never read personal typing history.
struct GuideContent: View {
    let item: Guide

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            diagram
                .font(.subheadline.weight(.medium))
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(.foreground.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            Text(item.detail).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var diagram: some View {
        switch item.picture {
        case .capture(let name):
            capture(name)
        case .layouts:
            VStack(alignment:.leading,spacing:6) {
                Text("Single row").font(.caption.bold())
                capture("LandscapeStrip")
                Text("Full").font(.caption.bold())
                capture("LandscapeFull")
                Text("Compact").font(.caption.bold())
                capture("LandscapeCompact")
            }
        case .landscape:
            Image("topbox-landscape.jpg").resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius:8))
        case .privacy:
            HStack {
                Label("Allow Full Access",systemImage:"hand.raised")
                Spacer()
                Toggle("",isOn:.constant(false)).labelsHidden()
            }
        case .transfer:
            HStack(spacing:12) {
                Image(systemName:"iphone")
                Image(systemName:"arrow.right")
                Label("Files",systemImage:"folder").keyShape()
                Image(systemName:"arrow.right")
                Image(systemName:"iphone")
            }
        case .defaults:
            Label("Restore swipe defaults",systemImage:"arrow.counterclockwise").keyShape()
        case .reset:
            Label("Erase learning",systemImage:"trash").foregroundStyle(.red).keyShape()
        case .revisit:
            HStack {
                Text("the pat|").bold()
                Image(systemName:"arrow.right")
                Text("path").padding(.horizontal,8).keyShape(selected:true)
                Image(systemName:"arrow.right")
                Text("the path|").bold()
            }
        case .confetti:
            Label("Topbox",systemImage:"party.popper.fill").symbolRenderingMode(.multicolor).font(.title2)
        case .browse:
            Label("One tip each day",systemImage:"calendar")
        case .bubble:
            HStack(spacing:5) {
                Text("g").font(.title.bold()).padding(.horizontal,12).keyShape(selected:true)
                ForEach(["e","f","g","h","i"],id:\.self) { key in
                    Text(key).frame(width:25).keyShape(selected:key == "g")
                }
            }
        case .height:
            HStack(alignment:.bottom,spacing:18) {
                ForEach([36,44,56],id:\.self) { height in
                    VStack {
                        Text("a").font(.title2).frame(width:42,height:CGFloat(height)-14)
                            .keyShape(selected:height == 44)
                        Text("\(height) pt").font(.caption)
                    }
                }
            }
        case .prefix:
            HStack {
                Text("missp").bold()
                Image(systemName:"arrow.right")
                Text("misspell").padding(.horizontal,8).keyShape(selected:true)
            }
        case .rows:
            capture("Rows")
        case .cycle:
            VStack(spacing:6) {
                capture("Cycle")
                Text("Lift on a word to choose it or on × to cancel").font(.caption)
            }
        case .picks:
            capture("Picks")
        case .delete:
            VStack(spacing: 7) {
                HStack {
                    Text("Good").bold()
                    Text("morning").strikethrough()
                    Spacer()
                    Image(systemName: "arrow.left").font(.title3)
                    Image(systemName: "delete.left").padding(.horizontal, 9).keyShape()
                }
                Text("Slide left, then lift to delete “morning”").font(.caption)
            }
        case .punctuation:
            VStack(spacing:6) {
                capture("Punctuation")
                Text("Slide left for a comma or right for a question mark").font(.caption)
            }
        case .shortcut:
            VStack(spacing:6) {
                capture("Shortcut")
                Text("Default · Tap the smiley for emoji or hold for a comma").font(.caption)
            }
        case .path:
            VStack(spacing: 6) {
                Text("coffee").bold()
                HStack(spacing: 6) {
                    ForEach(["C", "O", "F", "E"], id: \.self) { key in
                        if key != "C" { Image(systemName: "arrow.right").font(.caption) }
                        Text(key).frame(maxWidth: .infinity).keyShape()
                    }
                }
                Text("One stop can cover a double letter").font(.caption)
            }
        case .timing:
            HStack(spacing: 6) {
                Text("Pause").frame(maxWidth: .infinity).keyShape()
                Image(systemName: "arrow.right")
                Text("Cycle").frame(maxWidth: .infinity).keyShape(selected: true)
                Image(systemName: "arrow.right")
                Text("Lift").frame(maxWidth: .infinity).keyShape()
            }
        case .next:
            VStack(alignment: .leading, spacing: 6) {
                Text("After swiping “Hello”").font(.caption)
                ForEach([false, true], id: \.self) { enabled in
                    HStack {
                        Text(enabled ? "On" : "Off").frame(width: 36, alignment: .leading)
                        Image(systemName: "sparkles")
                        Text(enabled ? "world" : "help").frame(maxWidth: .infinity).keyShape()
                        Text(enabled ? "Next word" : "Correction").frame(maxWidth: .infinity)
                    }
                }
            }
        case .tolerance:
            VStack(spacing:6) {
                HStack(spacing:22) {
                    toleranceKey("Standard", distance:62)
                    toleranceKey("Higher", distance:86)
                }
                Text("How far a tap can drift").font(.caption)
            }
        case .tapUndo:
            VStack(alignment:.leading,spacing:5) {
                Text("One tap on ⌫ after a swipe").font(.caption)
                HStack {
                    Text("Off").frame(width:36,alignment:.leading)
                    Text("hello␣").monospaced()
                    Image(systemName:"arrow.right")
                    Text("hello").bold()
                }
                HStack {
                    Text("On").frame(width:36,alignment:.leading)
                    Text("hello␣").monospaced()
                    Image(systemName:"arrow.right")
                    Text("Word removed")
                }
            }
        case .digits:
            capture("Digits")
        case .palette:
            HStack(spacing:6) {
                ForEach(["Sorbet","Arcade"],id:\.self) { name in
                    VStack(spacing:4) {
                        capture(name)
                        Text(name).font(.caption.bold())
                    }
                }
            }
        case .add:
            VStack(spacing:5) {
                capture("Tools")
                HStack {
                    Text("Nathan")
                    Image(systemName:"plus")
                    Text("'").font(.title3.bold()).frame(width:30).keyShape()
                    Image(systemName:"plus")
                    Text("s")
                    Image(systemName:"arrow.right")
                    Text("Nathan's").bold()
                }
                Text("Slide from the period to the apostrophe").font(.caption)
            }
        case .learning:
            VStack(spacing:5) {
                HStack {
                    Label("Saved words",systemImage:"checkmark.circle")
                    Image(systemName:"arrow.right")
                    Text("Kept").bold()
                }
                HStack {
                    Label("New learning",systemImage:"pause.circle")
                    Image(systemName:"arrow.right")
                    Text("Paused").bold()
                }
            }
        case .context:
            VStack(spacing:6) {
                HStack(spacing:5) {
                    Text("I take").opacity(0.6)
                    Text(" milk in my ").keyShape(selected:true)
                    Text("___")
                }
                Text("Previous words set to 3").font(.caption)
            }
        case .scores:
            VStack(spacing:5) {
                scoreLine("coffee",100)
                scoreLine("code",70)
                scoreLine("come",55)
                Text("Example match scores out of 100").font(.caption)
            }
        case .drift:
            HStack(spacing:14) {
                ZStack {
                    Circle().strokeBorder(style:StrokeStyle(lineWidth:1.5,dash:[4,3])).frame(width:54,height:54)
                    Image(systemName:"arrow.right").offset(x:6)
                    Circle().frame(width:6,height:6).offset(x:-6)
                }
                VStack(alignment:.leading,spacing:4) {
                    Text("Inside · Keep waiting")
                    Text("Outside · Restart pause")
                }.font(.caption)
            }
        case .reports:
            HStack(spacing:8) {
                Text("REC").font(.caption.bold()).foregroundStyle(.white).padding(6)
                    .background(Color(red:0.7,green:0.02,blue:0.15),in:Capsule())
                Image(systemName:"arrow.right")
                Text("•••").frame(width:42).keyShape()
                Image(systemName:"arrow.right")
                Text("Swipe logs").bold()
            }
        case nil:
            EmptyView()
        }
    }

    private func toleranceKey(_ title:String, distance:CGFloat) -> some View {
        VStack(spacing:4) {
            HStack(spacing:0) {
                Capsule().frame(width:distance,height:5)
                Spacer(minLength:0)
            }.frame(width:100).keyShape()
            Text(title).font(.caption)
        }
    }

    private func scoreLine(_ word:String,_ value:Int) -> some View {
        HStack {
            Text(word).frame(width:58,alignment:.leading)
            GeometryReader { g in
                Capsule().fill(.foreground.opacity(0.15))
                    .overlay(alignment:.leading) {
                        Capsule().frame(width:g.size.width * CGFloat(value) / 100)
                    }
            }.frame(height:6)
            Text(String(value)).monospacedDigit().frame(width:40,alignment:.trailing)
        }
    }

    @ViewBuilder private func capture(_ name:String) -> some View {
        if let path = Bundle.main.path(forResource:"Guide"+name,ofType:"png",inDirectory:"GuideShots"),
           let image = UIImage(contentsOfFile:path) {
            Image(uiImage:image).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius:8))
        }
    }
}

private extension View {
    func keyShape(selected: Bool = false) -> some View {
        let key = RoundedRectangle(cornerRadius: 8)
        return padding(.vertical, 7)
            .background(.foreground.opacity(0.1), in: key)
            .overlay { if selected { key.strokeBorder(lineWidth: 2) } }
    }
}
#endif
