#if os(iOS)
import SwiftUI

/// Static examples use the surrounding theme and never read the typing history.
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
        case .rows, .cycle:
            VStack(spacing: 5) {
                suggestionLine(["coffee", "code", "come"], ai: false)
                HStack(spacing:4) {
                    suggestionLine(["cove", "cope", "core"], ai: true)
                    if item.picture == .cycle {
                        Image(systemName:"xmark").font(.caption.bold()).foregroundStyle(.white)
                            .frame(width:26,height:28).background(Color(red:0.76,green:0.05,blue:0.15),in:RoundedRectangle(cornerRadius:7))
                    }
                }
                if item.picture == .cycle {
                    Text("Lift on a word to choose it or on × to cancel").font(.caption)
                }
            }
        case .picks:
            VStack(spacing: 7) {
                HStack {
                    Text("coffee").bold()
                    Spacer()
                    Text("3 local, 4 AI")
                }
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { n in
                        Image(systemName: n < 3 ? "keyboard" : "sparkles")
                            .frame(maxWidth: .infinity).keyShape()
                    }
                }
            }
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
            VStack(spacing: 6) {
                HStack(spacing: 5) {
                    ForEach([",", ".", "?"], id: \.self) { symbol in
                        Text(symbol).font(.title3.bold()).frame(maxWidth: .infinity)
                            .keyShape(selected: symbol == ".")
                    }
                }
                HStack {
                    Image(systemName: "arrow.left")
                    Text("Slide")
                    Image(systemName: "hand.point.up.left.fill").frame(maxWidth: .infinity)
                    Text("Slide")
                    Image(systemName: "arrow.right")
                }.font(.caption)
                Text("Default layout · Tap for a period").font(.caption)
            }
        case .shortcut:
            HStack(spacing: 10) {
                Label("Tap", systemImage: "face.smiling").frame(maxWidth: .infinity).keyShape()
                Text("Default").font(.caption)
                Text("Hold  ,").frame(maxWidth: .infinity).keyShape()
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
            VStack(spacing:4) {
                HStack(spacing:8) {
                    Image(systemName:"sparkles")
                    Text("AI suggestions").frame(maxWidth:.infinity)
                }
                HStack(spacing:3) {
                    ForEach(0..<10) { n in
                        Text(String((n+1)%10)).frame(maxWidth:.infinity).keyShape()
                    }
                }
                Text("q  w  e  r  t  y  u  i  o  p").monospaced()
            }
        case .palette:
            HStack(spacing:8) {
                ForEach([Palette.lookup(9),Palette.lookup(16)]) { palette in
                    VStack(spacing:6) {
                        HStack(spacing:4) {
                            ForEach(["A","B","⌫"],id:\.self) { key in
                                Text(key).frame(maxWidth:.infinity).padding(.vertical,6)
                                    .background(key == "⌫" ? palette.accents : palette.letters,in:RoundedRectangle(cornerRadius:6))
                            }
                        }
                        Text(palette.name).font(.caption.bold())
                    }.foregroundStyle(palette.ink).padding(8)
                        .background(palette.base,in:RoundedRectangle(cornerRadius:10))
                }
            }
        case .add:
            VStack(spacing:5) {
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
                Text("Swipe reports").bold()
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

    private func suggestionLine(_ words: [String], ai: Bool) -> some View {
        HStack(spacing: 4) {
            HStack(spacing: 3) {
                if ai { Image(systemName: "sparkles") }
                Text(ai ? "AI" : "Local")
            }.font(.caption.bold()).frame(width: 45, alignment: .leading)
            ForEach(words, id: \.self) { word in
                let selected = item.picture == .cycle && word == "code"
                Text(word).frame(maxWidth: .infinity).keyShape(selected: selected)
                    .overlay(alignment: .bottomLeading) {
                        if selected { Capsule().frame(width: 26, height: 3).padding(4) }
                    }
            }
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
