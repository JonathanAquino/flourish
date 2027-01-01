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
                suggestionLine(["cove", "cope", "core"], ai: true)
                if item.picture == .cycle {
                    Text("Lift to choose the outlined word").font(.caption)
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
        case nil:
            EmptyView()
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
