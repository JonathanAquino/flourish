import SwiftUI

@MainActor
private func suggestionRows<Item,Cell:View>(_ words:[Item], @ViewBuilder cell:@escaping (Int,Item)->Cell) -> some View {
    HStack(spacing:0) {
        ForEach(words.indices,id:\.self) { index in
            cell(index,words[index])
        }
    }
}

private struct SuggestionLabel:View {
    let word:String
    var body:some View {
        Text(verbatim:word)
            .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.55)
            .frame(minWidth:0,maxWidth:.infinity,maxHeight:.infinity)
    }
}

private struct AIHelpButton:View {
    let empty:Bool
    let height:CGFloat
    let base:Color
    let show:()->Void

    var body:some View {
        Button(action:show) {
            ZStack(alignment:.topTrailing) {
                Image(systemName:"sparkles").font(.system(size:16,weight:.semibold))
                    .opacity(empty ? 0.45 : 1)
                    .frame(width:26,height:26).offset(x:-2,y:2)
                Image(systemName:"questionmark.circle.fill").font(.system(size:11,weight:.bold))
                    .background(base,in:Circle())
            }
            .scaleEffect(min(1,height/28)).frame(width:28).frame(maxHeight:.infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(LongPressGesture(minimumDuration:0.4).onEnded { _ in show() })
        .accessibilityLabel("About AI suggestions")
    }
}

private struct SwipeFrames: PreferenceKey {
    static let defaultValue = [SwipeRegion:CGRect]()
    static func reduce(value:inout [SwipeRegion:CGRect],nextValue:()->[SwipeRegion:CGRect]) {
        value.merge(nextValue(),uniquingKeysWith:{ _,new in new })
    }
}
private extension View {
    func swipeFrame(_ region:SwipeRegion) -> some View {
        background(GeometryReader { geometry in
            Color.clear.preference(key:SwipeFrames.self,value:[region:geometry.frame(in:.named("swipeBoard"))])
        })
    }
}

@MainActor
struct Board: View {
    @ObservedObject var controller: KeyboardSession
    @State private var points = [CGPoint]()
    @State private var times = [TimeInterval]()
    @GestureState private var dragging = false
    @State private var tracing = false
    private struct TapBubble {
        let id = UUID()
        let text:String
        let point:CGPoint
    }
    @State private var bubble:TapBubble?
    private func preview(_ text:String, at point:CGPoint) {
        let key = controller.landscape == nil ? PortraitPreview.tapKey : LandscapePreview.tapKey
        guard controller.mode == .typing, controller.history.tuning?[key] != 0 else { return }
        bubble = TapBubble(text:text,point:point)
    }
    private func tapPreview(_ text:String) -> some Gesture {
        SpatialTapGesture(coordinateSpace:.named("swipeBoard")).onEnded { tap in
            preview(text,at:tap.location)
        }
    }
    @ViewBuilder private var portraitBubble:some View {
        if let bubble, controller.mode == .typing, !tracing {
            GeometryReader { g in
                let direction:PortraitPreview = controller.landscape == nil
                    ? (PortraitPreview(rawValue:controller.history.tuning?[PortraitPreview.directionKey] ?? 0) ?? .top)
                    : (controller.history.tuning?[LandscapePreview.sideKey] == 1 ? .right : .left)
                let centre = direction.centre(at:bubble.point,in:g.size,row:g.size.height/CGFloat(controller.typingRows))
                Text(verbatim:bubble.text)
                    .font(.system(size:34,weight:.semibold,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .foregroundStyle(controller.palette.base)
                    .frame(width:50,height:50)
                    .background(ink,in:RoundedRectangle(cornerRadius:12))
                    .position(centre)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    @State private var swipeFrames = SwipeFrames.defaultValue
    private func steer(_ location:CGPoint) {
        controller.steerSwipe(SwipeRegion.hit(location,frames:swipeFrames))
    }
    @State private var confirm = false
    @State private var help:Guide?
    private func question(_ item:Guide) -> some View {
        Button { confirm = false; help = item } label: {
            Image(systemName:"questionmark.circle").font(.system(size:18,weight:.medium))
                .frame(width:34,height:40).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Help for "+item.title)
    }
    private var ink: Color { controller.palette.ink }
    private var letters: Color { controller.palette.letters }
    private var accents: Color { controller.palette.accents }
    private var compactFont:CGFloat {
        controller.mode == .typing ? min(22,CGFloat(controller.rowPoints-4)*0.8) : 22
    }
    private func tile(_ label:String,_ special:Bool = false) -> some View {
        Text(label).font(.system(size:label.count > 2 ? min(15,compactFont) : compactFont,weight:.medium,design:.rounded))
            .minimumScaleFactor(0.6).lineLimit(1).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(special ? accents : letters,in:RoundedRectangle(cornerRadius:9))
            .padding(2).contentShape(Rectangle())
    }
    private func key(_ label:String,_ special:Bool = true,_ action:@escaping ()->Void) -> some View {
        Button(action:action) { tile(label,special) }.buttonStyle(.plain)
    }
    private func typingKey(_ label:String,_ special:Bool = false,_ action:@escaping ()->Void) -> some View {
        key(label,special,action).simultaneousGesture(tapPreview(label == "space" ? "␣" : label))
    }
    private func symbolGrid(_ page:KeyboardSession.SymbolPage, size:CGSize) -> some View {
        let height = size.height/3
        return VStack(spacing:0) {
            ForEach([KeyboardSession.SymbolPage.brackets,page.middle],id:\.self) { row in
                HStack(spacing:0) {
                    ForEach(Array(row),id:\.self) { mark in
                        typingKey(String(mark),false) { controller.type(String(mark)) }
                            .frame(width:size.width/10)
                    }
                }.frame(height:height)
            }
            HStack(spacing:0) {
                key(page.switchLabel) { controller.switchSymbols() }
                    .accessibilityLabel(page == .punctuation ? "More symbols" : "Punctuation")
                ForEach(Array(KeyboardSession.SymbolPage.common),id:\.self) { mark in
                    typingKey(String(mark),false) { controller.type(String(mark)) }
                }
                DeleteKey(controller:controller,rowWidth:size.width).simultaneousGesture(tapPreview("⌫")).zIndex(2)
            }.frame(height:height)
        }.frame(width:size.width,height:size.height)
    }
    private func grid(_ size:CGSize) -> some View {
        let w = size.width/10, h = size.height/3
        let rows = Recognizer.rows
        return ZStack(alignment:.topLeading) {
            ForEach(0..<3,id:\.self) { y in
                let row = Array(rows[y])
                ForEach(row.indices,id:\.self) { x in
                    let letter = String(row[x])
                    tile(controller.shift ? letter.uppercased() : letter)
                        .frame(width:w,height:h)
                        .position(x:(CGFloat(x)+[0.5,1,2][y])*w,y:(CGFloat(y)+0.5)*h)
                        .accessibilityAddTraits(.isButton).accessibilityAction { controller.type(letter) }
                }
            }
            if controller.mode == .practice {
                let path = Recognizer.path(controller.target).map { CGPoint(x:$0.x*w,y:$0.y*h) }
                Path { p in p.addLines(path) }
                    .stroke(controller.palette.trail.opacity(0.65),style:StrokeStyle(lineWidth:3,dash:[5,4]))
                    .allowsHitTesting(false)
                if let first = path.first {
                    Circle().stroke(Color.teal,lineWidth:3).frame(width:31,height:31).position(first)
                }
            }
            Path { p in p.addLines(points) }.stroke(controller.palette.trail.opacity(0.78),style:StrokeStyle(lineWidth:6,lineCap:.round,lineJoin:.round))
                .allowsHitTesting(false)
        }
        .frame(width:size.width,height:size.height).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0)
        .updating($dragging) { _, active, _ in active = true }
        .onChanged { value in
            if controller.swipeLocked { steer(value.location); return }
            if points.isEmpty || points.first != value.startLocation { points = [value.startLocation]; times = [value.time.timeIntervalSinceReferenceDate] }
            guard w > 0, h > 0, Recognizer.distance(points.last!,value.location) > 2 else { return }
            if points.count >= 1000 {
                let indices = stride(from:0,to:points.count,by:2)
                times = indices.map { times[$0] }
                points = indices.map { points[$0] }
            }
            times.append(value.time.timeIntervalSinceReferenceDate)
            points.append(value.location)
            if !tracing {
                tracing = Recognizer.distance(value.startLocation,value.location) > w*(controller.history.steadier ? 0.86 : 0.62)
            }
            if tracing && controller.mode != .add {
                if bubble != nil { bubble = nil }
                controller.previewSwipe(points.map { CGPoint(x:$0.x/w,y:$0.y/h) },times:times)
            }
        }.onEnded { value in
            defer { points = []; times = []; tracing = false; controller.endPreview() }
            let start = value.startLocation
            let y = max(0,min(2,Int(start.y/h)))
            let x = max(0,min(rows[y].count-1,Int(start.x/w-[0,0.5,1.5][y])))
            if controller.mode == .add || !points.contains(where:{ Recognizer.distance($0,start) > w*(controller.history.steadier ? 0.86 : 0.62) }) {
                let letter = String(Array(rows[y])[x])
                if let frame = swipeFrames[.grid] {
                    let point = CGPoint(x:frame.minX+(CGFloat(x)+[0.5,1,2][y])*w,y:frame.minY+(CGFloat(y)+0.5)*h)
                    preview(controller.shift ? letter.uppercased() : letter,at:point)
                }
                controller.type(letter)
            } else {
                if controller.swipeLocked { steer(value.location) }
                let path = controller.swipeLocked ? points : points+[value.location]
                controller.swipe(path.map { CGPoint(x:$0.x/w,y:$0.y/h) },
                    times:controller.swipeLocked ? times : times+[value.time.timeIntervalSinceReferenceDate])
            }
        })
        .onChange(of:dragging) { _,active in
            if !active { points = []; times = []; tracing = false; controller.endPreview() }
        }
        .onDisappear { controller.endPreview() }
        .overlay(alignment:.bottomLeading) {
            key(controller.shift ? "⬆" : "⇧") { controller.shift.toggle() }.frame(width:w*1.45,height:h).accessibilityLabel("Shift")
        }
        .overlay(alignment:.bottomTrailing) {
            DeleteKey(controller:controller,rowWidth:size.width).simultaneousGesture(tapPreview("⌫")).frame(width:w*1.45,height:h)
        }
    }
    private func guesses(second:Bool = false) -> some View {
        let start = second ? controller.liveTopCount : 0
        let words = second ? controller.liveSecondWords : Array(controller.liveGuesses.prefix(controller.liveTopCount))
        return suggestionRows(words) { position,word in
                let index = start + position
                SuggestionLabel(word:controller.suggestion(word,live:true))
                    .font(.system(size:index == (controller.scanIndex ?? 0) ? 17 : 15,weight:index == (controller.scanIndex ?? 0) ? .bold : .medium,design:.rounded))
                    .padding(.horizontal,3)
                    .frame(minWidth:0,maxWidth:.infinity,maxHeight:.infinity)
                    .background(index == (controller.scanIndex ?? 0) ? letters : accents,in:RoundedRectangle(cornerRadius:9))
                    .overlay(alignment:.bottom) {
                        if controller.scanIndex == index && !controller.steeringSwipe {
                            ScanProgress(color:controller.palette.trail,seconds:controller.history.interval).id(index)
                                .frame(height:3).padding(.horizontal,7).padding(.bottom,3)
                        }
                    }
                    .overlay {
                        if index == (controller.scanIndex ?? 0) {
                            RoundedRectangle(cornerRadius:9).strokeBorder(controller.palette.trail,lineWidth:controller.scanIndex == nil ? 2 : 3)
                        }
                    }
                .padding(1).swipeFrame(.word(index))
        }.padding(1).allowsHitTesting(false)
    }
    private func strip(_ items:[KeyboardSession.BarItem]) -> some View {
        SuggestionStrip(controller:controller,ink:ink,items:items,highlight:letters,alternative:accents)
            .id(items.map(\.label))
    }

    private var digits:some View {
        HStack(spacing:0) {
            ForEach(Array("1234567890"),id:\.self) { n in
                typingKey(String(n),false) { controller.type(String(n)) }
            }
        }
    }
    private var secondRow:some View {
        let live = !controller.liveGuesses.isEmpty
        let items = live ? [] : controller.secondItems
        let empty = controller.pendingForget != nil || (live ? controller.liveSecondWords.isEmpty : items.isEmpty)
        return HStack(spacing:0) {
            if controller.showsAIRow && (live || !controller.showingStarters) {
                AIHelpButton(empty:empty,height:CGFloat(controller.rowPoints),base:controller.palette.base) { help = .aiRow }
            }
            if empty {
                Text(verbatim:controller.aiProgress.label)
                    .font(.system(size:14,weight:.medium,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.72)
                    .foregroundStyle(ink.opacity(0.87))
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .padding(.trailing,14)
                    .allowsHitTesting(false)
            } else if live {
                guesses(second:true)
            } else {
                strip(items)
            }
            if live && controller.showsSwipeCancel {
                cancelSwipeKey
            }
        }
    }
    private var cancelSwipeKey:some View {
        SwipeCancelKey(active:controller.cancelHighlighted,seconds:controller.history.interval,paused:controller.steeringSwipe)
            .swipeFrame(.cancel)
    }
    private var header: some View {
        HStack(spacing:0) {
            if controller.mode != .typing {
                key("Done") {
                    controller.gear()
                    confirm = false
                }.frame(width:48)
            }
            if controller.recording {
                Text("REC").font(.system(size:10,weight:.heavy)).foregroundStyle(.white)
                    .padding(4).background(Color(red:0.73,green:0,blue:0.09),in:Capsule())
                    .accessibilityLabel("Recording swipe logs")
            }
            switch controller.mode {
            case .minimized: EmptyView()
            case .frequencies:
                Text("Word lists").bold().frame(maxWidth:.infinity)
                question(.frequencies)
            case .reports: Text("Swipe logs").bold().frame(maxWidth:.infinity)
            case .tuning: Text("Swipe settings").bold().frame(maxWidth:.infinity)
            case .themes: Text("Themes").frame(maxWidth:.infinity)
            case .model: Text("On-device language model").frame(maxWidth:.infinity)
            case .backup: Text("Import / Export").bold().frame(maxWidth:.infinity)
            case .settings:
                HStack(spacing:7) {
                    topboxIcon
                    Text("Topbox Build \(Bundle.main.topboxBuild)").lineLimit(1).minimumScaleFactor(0.7)
                }.frame(maxWidth:.infinity)
            case .practice, .review:
                Text("Swipe  \(controller.suggestion(controller.target))").bold()
                    .frame(maxWidth:.infinity)
                Text("\(controller.hits)/\(controller.attempts)").monospacedDigit().padding(.trailing,12)
            case .add:
                Text(controller.spelling.isEmpty ? "Tap letters or punctuation" : controller.spelling)
                    .frame(maxWidth:.infinity)
            case .typing:
                if !controller.liveGuesses.isEmpty {
                    guesses()
                    if controller.showsSwipeCancel && !controller.showsSecondRow { cancelSwipeKey }
                } else if let item = controller.pendingForget {
                    key("Cancel") { controller.cancelForget() }.frame(width:78)
                    key(controller.forgetFailed ? "Save failed · Retry" : "Forget “"+item.label+"”",false) {
                        controller.confirmForget()
                    }
                } else if let theme = controller.pendingTheme {
                    key("Apply "+theme.name,false) { controller.apply(theme) }
                } else if controller.localItems.isEmpty {
                    Text(controller.note.isEmpty ? "Topbox" : controller.note)
                        .font(.headline).frame(maxWidth:.infinity)
                    if controller.history.paused {
                        Image(systemName:"pause.circle").frame(width:54).accessibilityLabel("Learning paused")
                    }
                } else {
                    strip(controller.topItems)
                }
            }
        }.lineLimit(1).minimumScaleFactor(0.6)
    }
    #if os(iOS)
    private func sampleRow(_ title:String,_ text:String) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title).font(.caption.bold()).opacity(0.8)
            Text(verbatim:text).font(.callout).fixedSize(horizontal:false,vertical:true)
        }
        .frame(maxWidth:.infinity,alignment:.leading)
        .padding(.horizontal,10).padding(.vertical,7)
        .background(letters,in:RoundedRectangle(cornerRadius:10))
        .accessibilityElement(children:.combine)
    }
    private var sampleScreen:some View {
        VStack(spacing:4) {
            HStack(spacing:4) {
                Text(controller.sampleResult?.summary ?? controller.modelStatus)
                    .font(.callout.bold()).lineLimit(2).minimumScaleFactor(0.75)
                    .frame(maxWidth:.infinity,alignment:.leading)
                key("Run again") { controller.testModel() }.frame(width:94)
                question(.sample)
            }.frame(height:42)
            if let result = controller.sampleResult {
                ScrollView {
                    VStack(spacing:5) {
                        sampleRow("Swipe strategy",result.route == nil ? SwipeStrategy.list.title : SwipeStrategy.path.title)
                        if !result.reason.isEmpty { sampleRow("Model status",result.reason) }
                        sampleRow("Raw AI reply",result.raw.isEmpty ? "No reply" : result.raw)
                        sampleRow("Accepted",result.accepted.isEmpty ? "None" : result.accepted.joined(separator:", "))
                        sampleRow("Rejected",result.rejected.isEmpty ? "None" : result.rejected.joined(separator:"\n"))
                        sampleRow("Text sent",result.context.isEmpty ? "No preceding words" : result.context+" ___")
                        if let route = result.route { sampleRow("Condensed swipe path",route) }
                        sampleRow("Match scores · Requested "+String(result.requested)+" suggestions",result.candidates.joined(separator:", "))
                    }
                }
            } else {
                Text("Testing a simulated swipe for “coffee”").font(.callout)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }.padding(.horizontal,6).padding(.bottom,4)
    }
    private var settings: some View {
        ScrollView {
            VStack(spacing:4) {
                HStack(spacing:0) {
                    keyboardSizeButton(minimized:false)
                    question(.minimize)
                }.frame(height:44)
                HStack(spacing:0) {
                    key("Word lists",false) { confirm = false; controller.mode = .frequencies }
                    question(.frequencies)
                }.frame(height:44)
                HStack(spacing:0) {
                    key("Swipe logs · "+String(controller.reports.count),false) { controller.mode = .reports }
                    question(.diagnostics)
                }.frame(height:44)
                HStack(spacing:0) {
                    key("Add a word",false) { controller.mode = .add }
                    question(.add)
                }.frame(height:46)
                if controller.modelSupported {
                    HStack(spacing:0) {
                        key("Run AI sample",false) { controller.mode = .model; controller.testModel() }
                        question(.sample)
                    }.frame(height:44)
                }
                if Bundle.main.bundleURL.pathExtension == "appex" {
                    HStack(spacing:0) {
                        key("Import / Export",false) {
                            confirm = false
                            controller.mode = .backup
                        }
                        question(.backup)
                    }.frame(height:44)
                }
                HStack(spacing:0) {
                    key(confirm ? "Tap again to erase learning" : "Erase learning") {
                        if confirm { controller.eraseLearning() }
                        confirm.toggle()
                    }
                    question(.reset)
                }.frame(height:44)
                if controller.storageWarning {
                    Text("Storage unavailable").font(.caption)
                } else if let warning = controller.preferenceWarning {
                    Text(warning).font(.caption)
                }
                if controller.history.paused { Text("Learning paused").font(.caption) }
                Text("Edit preferences in the Topbox app.").font(.caption)
            }.padding(4)
        }
    }
    #else
    private var settings: some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                key("Word lists",false) { confirm = false; controller.mode = .frequencies }
                question(.frequencies)
            }
            HStack(spacing:0) {
                key("Themes",false) { controller.mode = .themes }
                question(.theme)
                key("Apple AI",false) { controller.mode = .model }
            }
            HStack(spacing:0) {
                key("Swipe settings",false) { controller.mode = .tuning }
                key(controller.history.paused ? "Resume learning" : "Pause learning",false) { controller.toggleLearning() }
                question(.learning)
            }
            HStack(spacing:0) {
                key("Practice",false) { controller.practice() }.disabled(controller.history.paused)
                    .opacity(controller.history.paused ? 0.45 : 1)
                question(.practice)
                key("Add a word",false) { controller.mode = .add }
                question(.add)
            }
            HStack(spacing:0) {
                key(controller.history.steadier ? "Tap tolerance  ·  Higher" : "Tap tolerance  ·  Standard",false) {
                    controller.toggleSteady()
                }
                question(.steady)
            }
            HStack(spacing:0) {
                key(confirm ? "Tap again to erase learning and settings" : "Reset Topbox") {
                    if confirm { controller.clear() }
                    confirm.toggle()
                }
                question(.reset)
            }
            Text(controller.storageWarning ? "Storage unavailable. Changes may be temporary." :
                    "\(controller.history.names.count) custom words  ·  Stored on this device")
                .font(.caption).frame(maxWidth:.infinity,maxHeight:.infinity)
        }
    }
    private var tuning: some View {
        ScrollView {
            VStack(spacing:0) {
                HStack(spacing:0) {
                    Toggle("Swipe left on ⌫ to delete a word",isOn:Binding(
                        get:{ controller.history.swipeDeleteEnabled },
                        set:{ controller.setSwipeDelete($0) }
                    )).toggleStyle(.switch).font(.system(size:15,weight:.semibold))
                        .padding(.horizontal,10).frame(minHeight:46)
                        .background(letters,in:RoundedRectangle(cornerRadius:9)).padding(2)
                        .accessibilityLabel("Swipe left on Delete to delete a word")
                    question(.delete)
                }
                HStack(spacing:0) {
                    key(controller.history.cycleEnabled == false ? "Cycle on pause · Off" : "Cycle on pause · On",false) {
                        controller.toggleCycle()
                    }.frame(height:44)
                    question(.cycle)
                }
                HStack(spacing:0) {
                    key("Swipe strategy · "+controller.history.swipeStrategy.title,false) {
                        controller.setStrategy(controller.history.swipeStrategy == .list ? .path : .list)
                    }.frame(height:44)
                    question(.strategy)
                }
                ForEach(SwipeSetting.allCases) { setting in adjustment(setting) }
                HStack(spacing:0) {
                    key("Restore swipe defaults") { controller.resetSwipeSettings() }.frame(height:44)
                    question(.defaults)
                }
                Text("Swipe lock delay begins with the first countdown. Restoring defaults keeps your words and theme.")
                    .font(.caption).multilineTextAlignment(.center).padding(8)
            }
        }
    }
    private var themes: some View {
        ScrollView {
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:5) {
                ForEach(Palette.all) { item in
                    Button { controller.apply(item) } label: {
                        HStack(spacing:5) {
                            Circle().fill(item.accents).frame(width:15,height:15)
                            Text(item.name).font(.system(size:14,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            if item.id == controller.palette.id { Image(systemName:"checkmark") }
                        }.foregroundStyle(item.ink).frame(maxWidth:.infinity,minHeight:44)
                        .background(item.letters,in:RoundedRectangle(cornerRadius:10))
                    }.buttonStyle(.plain)
                }
            }.padding(5)
        }
    }
    private func adjustment(_ setting:SwipeSetting) -> some View {
        let value = controller.history.value(setting)
        return HStack(spacing:4) {
            Text(setting.spec.title).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength:0)
            question(.setting(setting))
            key("−",false) { controller.adjust(setting,by:-1) }.frame(width:44)
                .disabled(value == setting.spec.range.lowerBound)
                .accessibilityLabel("Decrease "+setting.spec.title)
            Text(setting.label(value)).monospacedDigit().font(.callout)
                .lineLimit(1).minimumScaleFactor(0.65).frame(width:77)
            key("+",false) { controller.adjust(setting,by:1) }.frame(width:44)
                .disabled(value == setting.spec.range.upperBound)
                .accessibilityLabel("Increase "+setting.spec.title)
        }.padding(.leading,7).frame(height:44)
    }
    private var model: some View {
        ScrollView {
            VStack(spacing:3) {
                HStack(spacing:0) {
                    key("Run sample",false) { controller.testModel() }
                question(.sample)
                    key(controller.history.useModel != false ? "AI · On" : "AI · Off") { controller.toggleModel() }
                question(.live)
                }.frame(height:44)
                Text(controller.modelStatus).bold().lineLimit(1).minimumScaleFactor(0.65)
                Text("Topbox checks Apple’s suggestions against your swipe. A sparkle on the left marks the AI row. Adjust candidate words and previous words in Swipe settings.")
                    .font(.caption).multilineTextAlignment(.center).padding(.horizontal,6)
                Text("The sample uses a coffee swipe.")
                    .font(.caption).multilineTextAlignment(.center).padding(6)
            }
        }
    }
    #endif
    private var review: some View {
        VStack(spacing:6) {
            Text(controller.guess == controller.target ? "First choice matched" : "First choice")
                .font(.subheadline)
            Text(controller.guess.isEmpty ? "No match" : controller.suggestion(controller.guess))
                .font(.title.bold()).lineLimit(1).minimumScaleFactor(0.6)
            Text("Save this swipe as an example of “\(controller.suggestion(controller.target))”?")
                .lineLimit(1).minimumScaleFactor(0.6)
            HStack {
                key("Redo") { controller.review(false) }
                key("Save swipe",false) { controller.review(true) }
            }.frame(maxHeight:56)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    private var emojiKey:some View {
        let emoji = controller.history.opensEmoji
        let mark = controller.history.shortcutLabel
        return GeometryReader { g in
            let h = min(48,max(0,g.size.height - 4))
            VStack(spacing:0) {
                if emoji {
                    Text(verbatim:mark).font(.system(size:h*0.36,weight:.bold))
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .frame(height:h*0.36).offset(y:mark == "," || mark == "." ? -1 : 1)
                    Image(systemName:"face.smiling").font(.system(size:h*0.47))
                        .frame(height:h*0.58)
                } else {
                    Image(systemName:"face.smiling").font(.system(size:h*0.28))
                        .frame(height:h*0.36)
                    Text(verbatim:mark).font(.system(size:h*0.52,weight:.medium))
                        .lineLimit(1).minimumScaleFactor(0.6).frame(height:h*0.58)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(accents,in:RoundedRectangle(cornerRadius:9)).padding(2)
        }
        .contentShape(Rectangle())
        .gesture(LongPressGesture(minimumDuration:0.4).exclusively(before:TapGesture()).onEnded { action in
            switch action {
            case .first: controller.shortcutKey(held:true)
            case .second: controller.shortcutKey(held:false)
            }
        })
        .accessibilityElement(children:.ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel(emoji ? "Search emoji" : mark)
        .accessibilityAction { controller.shortcutKey(held:false) }
        .accessibilityAction(named:Text(emoji ? "Insert "+mark : "Search emoji")) { controller.shortcutKey(held:true) }
    }
    private func searchBar(_ query:String) -> some View {
        HStack(spacing:0) {
            Button { controller.endEmoji() } label: {
                Image(systemName:"chevron.left").frame(width:42).frame(maxHeight:.infinity).contentShape(Rectangle())
            }.accessibilityLabel("Cancel emoji search")
            HStack(spacing:8) {
                Image(systemName:"magnifyingglass").font(.callout)
                HStack(spacing:1) {
                    if !query.isEmpty {
                        Text(verbatim:query).lineLimit(1).truncationMode(.head)
                    }
                    EmojiSearchCaret(query:query)
                    if query.isEmpty { Text("Search emoji").lineLimit(1).opacity(0.7) }
                }.frame(maxWidth:.infinity,alignment:.leading)
                if !query.isEmpty {
                    Button { controller.clearEmoji() } label: {
                        Image(systemName:"xmark.circle.fill").frame(width:40).frame(maxHeight:.infinity).contentShape(Rectangle())
                    }.accessibilityLabel("Clear search")
                }
            }.padding(.leading,12).frame(maxHeight:.infinity)
                .background(letters,in:RoundedRectangle(cornerRadius:10)).padding(2)
        }.buttonStyle(.plain)
    }
    private var symbolsKey:some View {
        key(controller.symbols ? "abc" : "123") { controller.toggleSymbols() }
    }
    private var toolsKey:some View {
        Button {
            confirm = false
            controller.gear()
        } label: {
            Image(systemName:"ellipsis")
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(accents,in:RoundedRectangle(cornerRadius:9)).padding(2)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Keyboard tools")
    }
    @ViewBuilder private var globeKey:some View {
        if controller.needsGlobe {
            Button { controller.nextKeyboard() } label: {
                Image(systemName:"globe").frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(accents,in:RoundedRectangle(cornerRadius:9)).padding(2)
            }.buttonStyle(.plain).accessibilityLabel("Next keyboard")
        }
    }
    @ViewBuilder private var shortcutKey:some View {
        if controller.emojiQuery != nil {
            key("abc") { controller.endEmoji() }.accessibilityLabel("Close emoji search")
        } else { emojiKey }
    }
    private var spaceKey:some View {
        typingKey("space",false) { controller.type(" ") }
    }
    private func punctuationKey(_ picker:PunctuationPicker) -> some View {
        GeometryReader { g in
            PunctuationKey(palette:controller.palette,picker:picker) { symbol in
                let frame = g.frame(in:.named("swipeBoard"))
                preview(symbol,at:CGPoint(x:frame.midX,y:frame.midY))
                controller.type(symbol)
            }
        }
    }
    private var returnKey:some View {
        typingKey(controller.emojiQuery == nil ? "↵" : "✓",true) { controller.type("\n") }
            .accessibilityLabel(controller.emojiQuery == nil ? "Return" : "Insert first emoji")
    }
    private func bottom(_ width:CGFloat) -> some View {
        let picker = PunctuationPicker(controller.history.punctuation)
        return HStack(spacing:0) {
            symbolsKey
            toolsKey
            globeKey
            shortcutKey
            spaceKey.frame(width:width*(controller.needsGlobe ? 0.28 : 0.38))
            punctuationKey(picker).frame(width:width*picker.keyWidthFraction).zIndex(10)
            returnKey
        }
    }
    private func compactBoard(_ size:CGSize) -> some View {
        let h = size.height / 4
        let side = size.width * 0.15
        let main = size.width - side
        let picker = PunctuationPicker(controller.history.punctuation).compactPanel
        return HStack(spacing:0) {
            VStack(spacing:0) {
                HStack(spacing:0) {
                    symbolsKey.frame(width:side/2)
                    toolsKey.frame(width:side/2)
                }.frame(height:h)
                HStack(spacing:0) {
                    shortcutKey.frame(width:side/2)
                    punctuationKey(picker).frame(width:side/2)
                }.frame(height:h).zIndex(1)
                spaceKey.frame(width:side,height:h)
                HStack(spacing:0) {
                    globeKey
                    returnKey
                }.frame(width:side,height:h)
            }.frame(width:side).zIndex(1)
            VStack(spacing:0) {
                if let query = controller.emojiQuery {
                    HStack(spacing:0) {
                        searchBar(query).frame(width:main*0.46)
                        if controller.symbols { digits }
                        else { EmojiResults(query:query) { controller.endEmoji($0) } }
                    }.frame(height:h)
                } else if controller.symbols {
                    digits.frame(height:h)
                } else {
                    header.frame(height:h).swipeFrame(.localRow)
                }
                if let page = controller.symbolPage {
                    symbolGrid(page,size:CGSize(width:main,height:3*h))
                } else {
                    grid(CGSize(width:main,height:3*h)).swipeFrame(.grid)
                }
            }.frame(width:main)
        }
        .environment(\.layoutDirection,.leftToRight)
    }
    private var topboxIcon: some View {
        #if os(iOS)
        let mark = Image("TopboxMark", bundle: .main)
        #else
        let mark = Image("Topbox")
        #endif
        return mark.renderingMode(.original)
            .resizable().scaledToFit().frame(width:22,height:22)
            .clipShape(RoundedRectangle(cornerRadius:5,style:.continuous))
            .accessibilityHidden(true)
    }
    private func keyboardSizeButton(minimized:Bool) -> some View {
        Button {
            confirm = false
            if minimized { controller.maximize() } else { controller.minimize() }
        } label: {
            HStack(spacing:6) {
                if minimized { topboxIcon } else { Image(systemName:"chevron.down") }
                Text(minimized ? "Maximize keyboard" : "Minimize keyboard")
            }
                .font(.system(size:15,weight:.medium,design:.rounded))
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(minimized ? accents : letters,in:RoundedRectangle(cornerRadius:9))
                .padding(2).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    var body: some View {
        if controller.landscapeStrip {
            LandscapeStrip(controller:controller)
        } else if controller.mode == .minimized {
            HStack(spacing:0) {
                keyboardSizeButton(minimized:true)
                if controller.needsGlobe {
                    Button { controller.nextKeyboard() } label: {
                        Image(systemName:"globe").frame(width:48,height:44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Next keyboard")
                }
            }.foregroundStyle(ink).background(controller.palette.base)
        } else if #available(iOS 26, macOS 26, *) {
            expandedBoard.scrollEdgeEffectHidden(true, for: .all)
        } else {
            expandedBoard
        }
    }
    private var expandedBoard:some View {
        GeometryReader { g in
            let typing = controller.mode == .typing
            let bar = typing ? g.size.height/CGFloat(controller.typingRows) : min(40,g.size.height*0.16)
            let h = typing ? bar : (g.size.height-bar)/5
            if typing && controller.compactLandscape {
                compactBoard(g.size)
            } else {
                VStack(spacing:0) {
                    if let query = controller.emojiQuery {
                        EmojiResults(query:query) { controller.endEmoji($0) }.frame(height:bar)
                    } else { header.frame(height:bar).swipeFrame(.localRow) }
                    switch controller.mode {
                    #if os(iOS)
                    case .tuning, .themes: settings
                    case .model: sampleScreen
                    case .backup: BackupPanel(controller: controller)
                    #else
                    case .tuning: tuning
                    case .themes: themes
                    case .model: model
                    #endif
                    case .frequencies: FrequencyBrowser(controller:controller)
                    case .reports: ReportBrowser(controller:controller)
                    case .settings: settings
                    case .review: review
                    default:
                        if typing {
                            if let query = controller.emojiQuery {
                                searchBar(query).frame(height:h)
                            } else if controller.showsSecondRow { secondRow.frame(height:h).swipeFrame(.aiRow) }
                            if controller.showsNumberRow { digits.frame(height:h) }
                        } else if controller.mode == .practice && !controller.liveGuesses.isEmpty {
                            guesses().frame(height:h)
                        } else if controller.mode != .typing {
                            Text(controller.mode == .practice ? "Start at the ring and follow the line" :
                                    controller.note.isEmpty ? (controller.editingCustomKey == nil ? "2–24 characters · Shift for capitals" : "Save to keep this spelling") : controller.note)
                                .font(.callout).frame(height:h)
                        }
                        if let page = controller.symbolPage, controller.mode == .typing {
                            symbolGrid(page,size:CGSize(width:g.size.width,height:3*h))
                        } else {
                            grid(CGSize(width:g.size.width,height:3*h)).swipeFrame(.grid)
                        }
                        if controller.mode == .typing {
                            bottom(g.size.width).frame(height:h)
                        } else if controller.mode == .practice {
                            key("Skip word",false) { controller.skip() }.frame(height:h)
                        } else {
                            let picker = PunctuationPicker(controller.history.punctuation)
                            HStack(spacing:0) {
                                key("Cancel") { controller.closeWordEditor() }
                                PunctuationKey(palette:controller.palette,picker:picker,send:controller.type)
                                    .frame(width:g.size.width*picker.keyWidthFraction).zIndex(10)
                                key("Save",false) { controller.addName() }.frame(width:g.size.width*0.16)
                            }.frame(height:h)
                        }
                    }
                }
            }
        }.coordinateSpace(name:"swipeBoard")
        .onPreferenceChange(SwipeFrames.self) { swipeFrames = $0 }
        .foregroundStyle(ink)
        .background(controller.palette.base)
        .overlay { portraitBubble }
        .task(id:bubble?.id) {
            guard let id = bubble?.id else { return }
            try? await Task.sleep(for:.milliseconds(200))
            if !Task.isCancelled && bubble?.id == id { bubble = nil }
        }
        .onDisappear { bubble = nil }
        .overlay { ConfettiBurst(event:controller.celebration) }
        .allowsHitTesting(help == nil).accessibilityHidden(help != nil)
        .overlay {
            if let item = help {
                VStack(spacing:0) {
                    HStack {
                        Button("Back") { help = nil }.buttonStyle(.plain)
                            .padding(.horizontal,12).frame(height:40)
                            .background(accents,in:RoundedRectangle(cornerRadius:9))
                        Text(item.title).font(.headline).accessibilityAddTraits(.isHeader)
                        Spacer()
                    }.padding(5)
                    ScrollView {
                        GuideContent(item:item).font(.callout).fixedSize(horizontal:false,vertical:true)
                            .frame(maxWidth:.infinity,alignment:.leading).padding(12)
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    .foregroundStyle(ink).background(controller.palette.base)
            }
        }
    }
}

// Keep suggestions out of the scroll-edge blur applied to scrollable content
// near the system keyboard accessory bar.
@MainActor private struct SuggestionStrip: View {
    @ObservedObject var controller: KeyboardSession
    let ink: Color
    let items:[KeyboardSession.BarItem]
    let highlight: Color
    let alternative: Color
    @GestureState private var tracking = false
    @State private var touch:SuggestionTouch?
    @State private var pressing:KeyboardSession.BarItem?

    var body: some View {
        suggestionRows(items) { index,item in
                let held = controller.heldChoice
                let canHighlight = !item.isAI || !controller.nextWordMode
                let selected = held != nil ? canHighlight && item.candidate == held : !item.isAI && index == 0 && item == controller.localItems.first
                SuggestionLabel(word:item.label)
                        .font(.system(size:held != nil && selected ? 17 : 15,
                                      weight:held == nil ? .semibold : (selected ? .bold : .medium),design:.rounded))
                        .foregroundStyle(ink)
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .padding(.horizontal,held == nil ? 2 : 3)
                        .frame(minWidth:0,maxWidth:.infinity,maxHeight:.infinity)
                        .background(selected ? highlight : alternative,in:RoundedRectangle(cornerRadius:9))
                        .overlay {
                            if held != nil && selected {
                                RoundedRectangle(cornerRadius:9).strokeBorder(controller.palette.trail,lineWidth:3)
                            }
                        }
                        .overlay {
                            if pressing == item {
                                HoldFeedback(ink:ink, duration:SuggestionTouch.hold)
                                    .allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .padding(1).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:0)
                            .updating($tracking) { _,active,_ in active = true }
                            .onChanged { value in
                                if touch == nil {
                                    touch = SuggestionTouch(start:value.time)
                                    pressing = item
                                }
                                touch?.track(value.translation)
                                if touch?.moved == true { pressing = nil }
                            }
                            .onEnded { value in
                                defer { touch = nil; pressing = nil }
                                guard let touch else { return }
                                switch touch.release(value.translation,at:value.time) {
                                case .tap: controller.selectBarItem(item)
                                case .forget: controller.requestForget(item)
                                case .cancel: break
                                }
                            })
                        .accessibilityAddTraits(held != nil && selected ? [.isButton,.isSelected] : .isButton)
                        .accessibilityAction { controller.selectBarItem(item) }
                        .accessibilityAction(named:Text("Forget word")) { controller.requestForget(item) }
        }
        .padding(1)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .contentShape(Rectangle())
        .onChange(of:tracking) { _,active in
            if !active { touch = nil; pressing = nil }
        }
        .task(id:touch?.start) {
            guard let start = touch?.start, let item = pressing else { return }
            do { try await Task.sleep(for:.seconds(SuggestionTouch.hold)) } catch { return }
            guard !Task.isCancelled, tracking, touch?.start == start, pressing == item else { return }
            touch = nil
            pressing = nil
            controller.requestForget(item)
        }
        .accessibilityElement(children:.contain)
    }
}

private struct HoldFeedback:View {
    let ink:Color
    let duration:Double
    @State private var filling = false
    var body:some View {
        let tile = RoundedRectangle(cornerRadius:9)
        tile.fill(ink.opacity(0.14))
            .overlay(tile.strokeBorder(ink.opacity(0.7),lineWidth:1.5))
            .overlay(alignment:.bottom) {
                Capsule().fill(ink)
                    .scaleEffect(x:filling ? 1 : 0,y:1,anchor:.leading)
                    .frame(height:3).padding(.horizontal,6).padding(.bottom,3)
            }
            .onAppear { withAnimation(.linear(duration:duration)) { filling = true } }
    }
}

private struct PunctuationKey:View {
    let palette:Palette
    let picker:PunctuationPicker
    let send:(String)->Void
    #if os(macOS)
    @GestureState private var location:CGPoint?
    #endif
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            VStack(spacing:0) {
                if h >= 32 { Text(verbatim:picker.hint).font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.5) }
                Text(verbatim:picker.primary).font(.system(size:min(21,h*0.7),weight:.bold)).frame(height:min(15,h-4))
            }.frame(width:w-4,height:h-4)
            .background(palette.accents,in:RoundedRectangle(cornerRadius:9)).padding(2)
            .contentShape(Rectangle())
            #if os(iOS)
            .overlay { PunctuationTouch(picker:picker,palette:palette,send:send) }
            #else
            .overlay(alignment:.bottomLeading) {
                if let location {
                    HStack(spacing:0) {
                        ForEach(picker.options.indices,id:\.self) { i in
                            Text(verbatim:picker.options[i]).font(.system(size:23,weight:.medium))
                                .padding(.top,9).frame(width:w,height:2.35*h,alignment:.top)
                                .background(picker.index(location,in:g.size) == i ? palette.accents : Color.clear,in:RoundedRectangle(cornerRadius:10))
                        }
                    }.padding(3).background(palette.letters,in:RoundedRectangle(cornerRadius:14))
                        .offset(x:-CGFloat(picker.tap)*w-3,y:0).allowsHitTesting(false)
                }
            }
            .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
                .updating($location) { value,state,_ in state = value.location }
                .onEnded { value in
                    if let i = picker.index(value.location,in:g.size) { send(picker.options[i]) }
                })
            #endif
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(Text(verbatim:picker.primary)).accessibilityAddTraits(.isButton)
            .accessibilityAction { send(picker.primary) }
            .accessibilityActions {
                ForEach(picker.options,id:\.self) { option in Button(option) { send(option) } }
            }
        }
    }
}

#if os(iOS)
import UIKit

// Keep the labels laid out between presses. Touch down only reveals the panel.
private struct PunctuationTouch:UIViewRepresentable {
    let picker:PunctuationPicker
    let palette:Palette
    let send:(String)->Void
    func makeUIView(context:Context) -> Pad { Pad() }
    func updateUIView(_ pad:Pad,context:Context) {
        pad.send = send
        pad.configure(picker,palette)
    }
    static func dismantleUIView(_ pad:Pad,coordinator:()) { pad.detach() }

    final class Pad:UIView {
        private var picker = PunctuationPicker()
        private var theme:Int?
        private let popup = UIView()
        private let highlight = UIView()
        private var labels = [UILabel]()
        var send:((String)->Void)?
        func configure(_ next:PunctuationPicker,_ palette:Palette) {
            guard next != picker || theme != palette.id else { return }
            picker = next
            theme = palette.id
            popup.isHidden = true
            popup.isUserInteractionEnabled = false
            popup.accessibilityElementsHidden = true
            popup.backgroundColor = UIColor(palette.letters)
            popup.layer.cornerRadius = 14
            popup.layer.borderWidth = 1
            popup.layer.borderColor = UIColor(palette.ink).withAlphaComponent(0.25).cgColor
            highlight.layer.cornerRadius = 10
            highlight.backgroundColor = UIColor(palette.accents)
            popup.addSubview(highlight)
            labels.forEach { $0.removeFromSuperview() }
            labels = picker.options.map { mark in
                let label = UILabel()
                label.text = mark
                label.textAlignment = .center
                label.textColor = UIColor(palette.ink)
                label.font = .systemFont(ofSize:25,weight:.semibold)
                popup.addSubview(label)
                return label
            }
            setNeedsLayout()
        }
        func detach() { popup.isHidden = true; popup.removeFromSuperview() }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            detach()
            guard window != nil else { return }
            // Present inside the keyboard above the adjacent letter keys.
            var node:UIResponder? = next
            while let current = node, !(current is UIInputViewController) { node = current.next }
            let host = (node as? UIInputViewController)?.view ?? self
            host.addSubview(popup)
            setNeedsLayout()
        }
        private func positionPanel() {
            guard let host = popup.superview else { return }
            let w = bounds.width, h = bounds.height
            let origin = convert(CGPoint.zero,to:host)
            let rise = host === self ? 1.35*h : min(1.35*h,max(0,origin.y-3))
            popup.frame = CGRect(x:origin.x-CGFloat(picker.tap)*w-3,y:origin.y-rise-3,
                                 width:CGFloat(labels.count)*w+6,height:h+rise+6)
            for (i,label) in labels.enumerated() {
                label.frame = CGRect(x:3+CGFloat(i)*w,y:4,width:w,height:min(44,h))
            }
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            positionPanel()
        }
        private func track(_ point:CGPoint) {
            let index = picker.index(point,in:bounds.size)
            highlight.isHidden = index == nil
            if let index {
                highlight.frame = CGRect(x:3+CGFloat(index)*bounds.width,y:3,width:bounds.width,height:popup.bounds.height-6)
            }
        }
        override func touchesBegan(_ touches:Set<UITouch>,with event:UIEvent?) {
            guard let touch = touches.first else { return }
            UIView.performWithoutAnimation {
                positionPanel()
                track(touch.location(in:self))
                popup.superview?.bringSubviewToFront(popup)
                popup.isHidden = false
            }
        }
        override func touchesMoved(_ touches:Set<UITouch>,with event:UIEvent?) {
            if let touch = touches.first { track(touch.location(in:self)) }
        }
        override func touchesEnded(_ touches:Set<UITouch>,with event:UIEvent?) {
            guard !popup.isHidden else { return }
            popup.isHidden = true
            if let touch = touches.first, let i = picker.index(touch.location(in:self),in:bounds.size) {
                send?(picker.options[i])
            }
        }
        override func touchesCancelled(_ touches:Set<UITouch>,with event:UIEvent?) { popup.isHidden = true }
    }
}
#endif

private struct SwipeCancelKey:View {
    let active:Bool
    let seconds:Double
    let paused:Bool
    private let red = Color(red:0.76,green:0.05,blue:0.15)
    var body:some View {
        Image(systemName:"xmark")
            .font(.system(size:15,weight:.heavy))
            .foregroundStyle(active ? Color.white : red)
            .frame(width:33).frame(maxHeight:.infinity)
            .background(active ? red : Color(red:1,green:0.9,blue:0.91),in:RoundedRectangle(cornerRadius:9))
            .overlay {
                if active {
                    RoundedRectangle(cornerRadius:9).strokeBorder(.white,lineWidth:2)
                    if !paused {
                        ScanProgress(color:.white,seconds:seconds).frame(height:3)
                            .padding(.horizontal,5).padding(.bottom,5).frame(maxHeight:.infinity,alignment:.bottom)
                    }
                }
            }
            .padding(2).allowsHitTesting(false)
            .accessibilityLabel("Lift on the highlighted X to cancel this swipe")
            .accessibilityAddTraits(active ? .isSelected : [])
    }
}

private struct ScanProgress:View {
    let color:Color
    let seconds:Double
    @State private var running = false
    var body:some View {
        Capsule().fill(color)
            .scaleEffect(x:running ? 0 : 1,y:1,anchor:.leading)
            .onAppear { withAnimation(.linear(duration:seconds)) { running = true } }
    }
}

// Tap or slide to one key. Digits and punctuation share the 123 panel
// within the strip so the host app keeps the rest of the screen.
@MainActor private struct LandscapeStrip:View {
    @ObservedObject var controller:KeyboardSession
    private enum Panel { case letters, numbers }
    @State private var panel = Panel.letters
    private var palette:Palette { controller.palette }
    private var picker:PunctuationPicker { PunctuationPicker(controller.history.punctuation) }

    private func tile(_ text:String, special:Bool) -> some View {
        Text(verbatim:text).font(.system(size:min(text.count > 1 ? 13 : 18,CGFloat(controller.history.value(.landscapeHeight)-4)*0.8),weight:.medium,design:.rounded))
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(special ? palette.accents : palette.letters,in:RoundedRectangle(cornerRadius:5))
            .padding(.horizontal,0.8).padding(.vertical,2).contentShape(Rectangle())
    }

    private struct Touch {
        var location:CGPoint
        var sliding:Bool
    }
    private struct Tap {
        let id = UUID()
        let index:Int
        let text:String
    }
    @GestureState private var finger:Touch?
    @State private var lastTap:Tap?
    private var tapBubbles:Bool { controller.history.tuning?[LandscapePreview.tapKey] != 0 }

    private struct Key {
        let text:String
        let name:String
        var special = true
        let press:()->Void
    }

    private var keys:[Key] {
        var result:[Key] = []
        if controller.needsGlobe {
            result.append(Key(text:"🌐",name:"Next keyboard") { controller.nextKeyboard() })
        }
        let letters = panel == .letters
        result.append(Key(text:letters ? "123" : "ABC",name:letters ? "Numbers and punctuation" : "Letters") {
            panel = letters ? .numbers : .letters
            controller.shift = false
        })
        if letters {
            result.append(Key(text:controller.shift ? "⬆" : "⇧",name:"Shift") { controller.shift.toggle() })
        }
        let symbols = letters ? "abcdefghijklmnopqrstuvwxyz".map(String.init)
                              : "1234567890".map(String.init) + picker.landscapeOptions
        for symbol in symbols {
            let label = controller.shift ? symbol.uppercased() : symbol
            result.append(Key(text:label,name:label,special:false) { controller.type(symbol) })
        }
        result.append(Key(text:"␣",name:"Space") { controller.type(" ") })
        result.append(Key(text:"⌫",name:"Backspace") { controller.erase() })
        result.append(Key(text:"↵",name:"Return") { controller.type("\n") })
        return result
    }

    var body:some View {
        GeometryReader { g in
            let items = keys
            let unit = g.size.width / CGFloat(items.count)
            let active = finger.flatMap { LandscapePreview.index($0.location,size:g.size,count:items.count) }
            let bubble = finger == nil ? lastTap?.index : (tapBubbles || finger?.sliding == true ? active : nil)
            HStack(spacing:0) {
                ForEach(items.indices,id:\.self) { i in
                    let key = items[i]
                    Button(action:key.press) {
                        if key.text == "🌐" {
                            Image(systemName:"globe").frame(maxWidth:.infinity,maxHeight:.infinity)
                        } else {
                            tile(key.text,special:key.special)
                        }
                    }.frame(width:unit)
                        .accessibilityLabel(key.name)
                        .overlay {
                            if active == i {
                                RoundedRectangle(cornerRadius:5).strokeBorder(palette.ink,lineWidth:2)
                            }
                        }
                }
            }.buttonStyle(.plain).foregroundStyle(palette.ink)
            // A single touch surface permits sliding between keys. VoiceOver uses the buttons.
            .overlay {
                Color.clear.contentShape(Rectangle()).accessibilityHidden(true)
                    .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
                        .updating($finger) { event,state,_ in
                            let moved = state?.sliding == true || abs(event.translation.width) >= 3
                            state = Touch(location:event.location,sliding:moved)
                        }
                        .onEnded { event in
                            lastTap = nil
                            if let i = LandscapePreview.index(event.location,size:g.size,count:items.count) {
                                if tapBubbles && finger?.sliding != true && abs(event.translation.width) < 3 {
                                    lastTap = Tap(index:i,text:items[i].text)
                                }
                                items[i].press()
                            }
                        })
            }
            .overlay(alignment:.topLeading) {
                if let i = bubble, items.indices.contains(i) {
                    let width:CGFloat = 66
                    let x = LandscapePreview.centre(key:(CGFloat(i)+0.5)*unit,width:g.size.width,
                        bubble:width,right:controller.history.tuning?[LandscapePreview.sideKey] == 1)
                    Text(verbatim:finger == nil ? (lastTap?.text ?? items[i].text) : items[i].text)
                        .font(.system(size:min(42,g.size.height*0.78),weight:.bold,design:.rounded))
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .foregroundStyle(palette.base)
                        .frame(width:width,height:g.size.height)
                        .background(palette.ink,in:RoundedRectangle(cornerRadius:12))
                        .position(x:x,y:g.size.height/2)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .task(id:lastTap?.id) {
                guard let id = lastTap?.id else { return }
                try? await Task.sleep(for:.milliseconds(200))
                if !Task.isCancelled && lastTap?.id == id { lastTap = nil }
            }
            .environment(\.layoutDirection,.leftToRight)
        }.background(palette.base)
    }
}

@MainActor private struct DeleteKey:View {
    @ObservedObject var controller:KeyboardSession
    let rowWidth:CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var delta = CGSize.zero
    @GestureState private var tracking = false
    @State private var moved = false
    private var enabled:Bool { controller.mode == .typing && controller.history.swipeDeleteEnabled }
    var body:some View {
        let armed = controller.wordDrag(delta)
        HStack(spacing:2) {
            if enabled { Image(systemName:"arrow.left").font(.system(size:11,weight:.bold)) }
            Image(systemName:"delete.left").font(.system(size:min(19,CGFloat(controller.rowPoints-4)*0.8),weight:.medium))
        }.foregroundStyle(armed ? controller.palette.base : controller.palette.ink)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(armed ? controller.palette.ink : controller.palette.accents,in:RoundedRectangle(cornerRadius:9))
        .padding(2).contentShape(Rectangle())
        .overlay(alignment:.trailing) {
            if armed {
                Label("Release to delete word",systemImage:"delete.left.fill")
                    .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(controller.palette.base)
                    .frame(width:max(0,rowWidth-4)).frame(maxHeight:.infinity)
                    .background(controller.palette.ink,in:RoundedRectangle(cornerRadius:12))
                    .padding(2).allowsHitTesting(false).accessibilityHidden(true)
                    .transition(.scale(scale:0.15,anchor:.trailing).combined(with:.opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration:0.12),value:armed)
        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
            .updating($tracking) { _,state,_ in state = true }
            .updating($delta) { value,state,_ in state = value.translation }
            .onChanged { value in
                if hypot(value.translation.width,value.translation.height) >= 18 { moved = true }
            }
            .onEnded { value in
                controller.releaseDelete(value.translation,moved:moved)
                moved = false
            })
        .onChange(of:tracking) { _,active in if !active { moved = false } }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Delete").accessibilityAddTraits(.isButton)
        .accessibilityAction { controller.erase() }
        .accessibilityActions {
            if enabled { Button("Delete word") { controller.eraseWord() } }
        }
    }
}


#if os(iOS)
// Keep the action inside the row so it also works in the keyboard extension.
// Discrete horizontal swipes leave vertical pans to the enclosing List.
private struct WordRowSwipe:UIViewRepresentable {
    let changed:(Bool)->Void
    func makeUIView(context:Context) -> Surface { Surface() }
    func updateUIView(_ view:Surface,context:Context) { view.changed = changed }

    final class Surface:UIView, UIGestureRecognizerDelegate {
        var changed:((Bool)->Void)?
        override init(frame:CGRect) {
            super.init(frame:frame)
            for direction:UISwipeGestureRecognizer.Direction in [.left,.right] {
                let swipe = UISwipeGestureRecognizer(target:self,action:#selector(drag(_:)))
                swipe.direction = direction
                swipe.delegate = self
                addGestureRecognizer(swipe)
            }
        }
        required init?(coder:NSCoder) { nil }
        func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other:UIGestureRecognizer) -> Bool {
            true
        }
        @objc private func drag(_ swipe:UISwipeGestureRecognizer) {
            changed?(swipe.direction == .left)
        }
    }
}

private struct SwipeWordRow<Content:View>:View {
    let word:String
    @Binding var revealed:String?
    let remove:()->Void
    let edit:(()->Void)?
    @ViewBuilder let content:Content
    private var open:Bool { revealed == word }
    private let width:CGFloat = 90

    var body:some View {
        let offset = open ? width * (edit == nil ? 1 : 2) : 0
        content
            .contentShape(Rectangle())
            .overlay {
                WordRowSwipe { left in revealed = left ? word : nil }
            }
            .onTapGesture { revealed = nil }
            .offset(x:edit == nil ? -offset : 0)
            .padding(.trailing,edit == nil ? 0 : offset)
            .overlay(alignment:.trailing) {
                if offset > 0 {
                    HStack(spacing:4) {
                        if let edit {
                            Button(action:edit) {
                                Text("Edit").frame(width:width-4).frame(maxHeight:.infinity)
                                    .background(Color(red:0.04,green:0.33,blue:0.68),in:RoundedRectangle(cornerRadius:7))
                                    .contentShape(Rectangle())
                            }
                        }
                        Button(action:remove) {
                            Text("Delete").frame(width:width-4).frame(maxHeight:.infinity)
                                .background(Color(red:0.8,green:0.08,blue:0.14),in:RoundedRectangle(cornerRadius:7))
                                .contentShape(Rectangle())
                        }
                    }.font(.callout.bold()).foregroundStyle(.white).buttonStyle(.plain)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .animation(.easeOut(duration:0.14),value:open)
            .accessibilityActions {
                if let edit { Button("Edit",action:edit) }
                Button("Delete",action:remove)
            }
    }
}
#endif

private struct FrequencyBrowser:View {
    @ObservedObject var controller:KeyboardSession
    @State private var revealed:String?
    private var history:History { controller.history }
    private var palette:Palette { controller.palette }
    @State private var group:History.FrequencyGroup
    init(controller:KeyboardSession) {
        self.controller = controller
        _group = State(initialValue:controller.listGroup)
    }
    @State private var query = ""
    @State private var editing = false
    @State private var failed = false

    private func tab(_ kind:History.FrequencyGroup,count:Int) -> some View {
        let selected = group == kind
        return Button { group = kind } label: {
            VStack(spacing:0) {
                Text(kind.rawValue).font(.system(size:14,weight:.semibold))
                Text(String(count)).font(.caption).monospacedDigit()
            }
            .lineLimit(1).minimumScaleFactor(0.75)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(selected ? palette.letters : palette.base,in:RoundedRectangle(cornerRadius:9))
            .overlay(alignment:.bottom) {
                if selected { Capsule().fill(palette.ink).frame(width:26,height:2).padding(.bottom,2) }
            }
            .contentShape(Rectangle())
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }

    // A keyboard extension cannot rely on another keyboard to enter its search.
    // Keep every search key local to this view, away from the document proxy.
    private var searchKeys:some View {
        VStack(spacing:3) {
            ForEach(["qwertyuiop","asdfghjkl'","zxcvbnm ⌫"],id:\.self) { row in
                HStack(spacing:3) {
                    ForEach(Array(row),id:\.self) { c in
                        Button {
                            if c == "⌫" { if !query.isEmpty { query.removeLast() } }
                            else if query.count < 49 { query.append(c) }
                        } label: {
                            Text(verbatim:c == " " ? "␣" : String(c))
                                .font(.system(size:17,weight:.medium,design:.rounded))
                                .frame(maxWidth:.infinity,maxHeight:.infinity)
                                .background(c == "⌫" || c == " " ? palette.accents : palette.letters,
                                            in:RoundedRectangle(cornerRadius:7))
                        }.accessibilityLabel(c == " " ? "Space" : c == "⌫" ? "Delete" : String(c))
                    }
                }
            }
        }
    }

    private func update(_ row:History.Frequency,restore:Bool) {
        let saved = restore ? controller.changeWord(row.id,restore:true) : controller.deleteListEntry(row.id,from:group)
        failed = !saved
    }
    private var pickSummary:some View {
        let totals = history.pickTotals
        return VStack(spacing:4) {
            HStack {
                Text("Local · \(totals.local) (\(100-totals.aiPercent)%)")
                Spacer()
                Label("AI · \(totals.ai) (\(totals.aiPercent)%)",systemImage:"sparkles")
            }.font(.subheadline.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            GeometryReader { g in
                ZStack(alignment:.leading) {
                    Rectangle().fill(palette.accents)
                    Rectangle().fill(palette.trail)
                        .frame(width:g.size.width*CGFloat(totals.local)/CGFloat(max(1,totals.total)))
                }.clipShape(Capsule())
            }.frame(height:5)
        }.padding(.horizontal,6)
    }

    private func chartRow(_ row:History.Frequency,peak:Int) -> some View {
        HStack(spacing:8) {
            Text(verbatim:group == .recent ? controller.suggestion(row.id) : row.label).lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength:2)
            if group == .picks, let picks = history.picks?[row.id] {
                Text(verbatim:picks.sourceSummary)
                    .font(.caption.bold()).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1)
            } else if group == .hidden {
                Button("Unhide") { update(row,restore:true) }
                    .font(.subheadline.bold()).padding(.horizontal,10).frame(height:36)
                    .background(palette.accents,in:RoundedRectangle(cornerRadius:7))
                    .accessibilityLabel("Unhide "+row.label)
            } else {
                Text(row.displayCount).fontWeight(.bold).monospacedDigit()
            }
            #if os(macOS)
            if group != .hidden {
                Button("Delete",role:.destructive) { update(row,restore:false) }
                    .foregroundStyle(.white).padding(6).background(.red,in:RoundedRectangle(cornerRadius:6))
            }
            #endif
        }
        .font(.callout).padding(.horizontal,10).frame(minHeight:42)
        .background {
            GeometryReader { g in
                RoundedRectangle(cornerRadius:7).fill(palette.trail.opacity(0.32))
                    .frame(width:g.size.width*CGFloat(row.count)/CGFloat(max(1,peak)))
            }
        }
        .background(palette.letters,in:RoundedRectangle(cornerRadius:7))
        .accessibilityElement(children:.contain)
    }

    @ViewBuilder private func frequencyRow(_ row:History.Frequency,peak:Int) -> some View {
        #if os(iOS)
        if group != .hidden {
            SwipeWordRow(word:row.id,revealed:$revealed,remove:{
                revealed = nil
                update(row,restore:false)
            },edit:group == .custom ? {
                revealed = nil
                controller.editCustomWord(row.id)
            } : nil) { chartRow(row,peak:peak) }
        } else {
            chartRow(row,peak:peak)
        }
        #else
        chartRow(row,peak:peak)
        #endif
    }

    var body:some View {
        let custom = controller.customWords
        let rows = history.frequencies(group,matching:query,custom:custom)
        let peak = group == .recent ? (rows.map(\.count).max() ?? 1) : (rows.first?.count ?? 1)
        return VStack(spacing:4) {
            HStack(spacing:4) {
                tab(.words,count:history.counts.count)
                tab(.picks,count:history.picks?.count ?? 0)
                tab(.pairs,count:history.pairs.count)
                tab(.custom,count:custom.count)
                tab(.recent,count:history.recentAdditions?.count ?? 0)
                tab(.hidden,count:history.hidden?.count ?? 0)
                Button { editing.toggle() } label: {
                    Image(systemName:editing ? "keyboard.chevron.compact.down" : "magnifyingglass")
                        .frame(width:42,height:36).background(palette.accents,in:RoundedRectangle(cornerRadius:9))
                }.accessibilityLabel(editing ? "Hide search keys" : "Search frequencies")
            }.frame(height:36)
            if editing || !query.isEmpty {
                HStack(spacing:4) {
                    Button { editing = true } label: {
                        Text(verbatim:query.isEmpty ? "Search words or pairs" : query)
                            .lineLimit(1).truncationMode(.head)
                            .frame(maxWidth:.infinity,alignment:.leading).padding(.leading,8)
                            .contentShape(Rectangle())
                    }
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName:"xmark.circle.fill").frame(width:32,height:34)
                        }.accessibilityLabel("Clear search")
                    }
                    if editing {
                        Button("Show "+String(rows.count)) { editing = false }
                            .fontWeight(.semibold).padding(.horizontal,10).frame(height:34)
                            .background(palette.accents,in:RoundedRectangle(cornerRadius:8))
                    } else { Text(String(rows.count)+" found").padding(.trailing,8) }
                }.font(.subheadline).frame(height:34).background(palette.letters,in:RoundedRectangle(cornerRadius:8))
            }
            if group == .picks && !editing && history.picks?.isEmpty == false {
                pickSummary
            }
            if failed { Text("Couldn’t save. Try again.").font(.caption) }
            if editing {
                searchKeys
            } else if rows.isEmpty {
                Text(!query.isEmpty ? "No matches" : group == .hidden ? "No hidden words" :
                    group == .picks ? (history.paused ? "Learning is paused" : "Tap a suggested word or lift during the countdown to see your picks here.") :
                    group == .recent ? "Newly learned and added words will appear here." :
                    group == .custom ? "No custom words yet" : history.paused ? "Learning is paused" :
                    (group == .pairs ? "No word pairs learned yet" : "No words learned yet"))
                    .font(.callout).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                #if os(iOS)
                if group == .recent {
                    Text("Last 10 additions · Newest first · Swipe left to delete")
                        .font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                } else if group == .pairs {
                    Text("Swipe left to forget a pair and keep both words.")
                        .font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                } else if group == .custom {
                    Text("Swipe left to edit or delete a custom word.").font(.caption)
                } else if group != .hidden {
                    Text("Swipe left to delete learning and hide a word.")
                        .font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                }
                #endif
                List(rows) { row in
                    frequencyRow(row,peak:peak)
                        .listRowInsets(EdgeInsets(top:1,leading:0,bottom:2,trailing:0))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                .listStyle(.plain).scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight,42)
                .id(group.rawValue+":"+query)
            }
        }.buttonStyle(.plain).padding(.horizontal,6).padding(.bottom,4)
        .onChange(of:group) { _,_ in revealed = nil }
        .onChange(of:editing) { _,_ in revealed = nil }
    }
}

private struct ReportBrowser:View {
    @ObservedObject var controller:KeyboardSession
    @State private var index = 0
    @State private var destination:UUID?
    @State private var failed = false
    var body:some View {
        VStack(spacing:4) {
            if controller.reportStorageError {
                Text("Couldn’t access saved logs. Reopen the keyboard to retry.").font(.caption)
            }
            if controller.recording && controller.reports.indices.contains(index) {
                let entry = controller.reports[index]
                if let destination {
                    Text("Insert this log, including private text, into the current app? That app can read it immediately.")
                        .font(.callout.bold()).multilineTextAlignment(.center)
                    HStack {
                        Button("Cancel") { self.destination = nil }
                        Button("Confirm insert") {
                            failed = !controller.insertReport(entry.id,into:destination)
                            self.destination = nil
                        }
                    }.buttonStyle(.bordered).tint(controller.palette.ink)
                } else {
                    HStack {
                        Button("Newer") { index -= 1 }.disabled(index == 0)
                        Spacer()
                        Text("\(entry.kind) · \(index+1) of \(controller.reports.count)").monospacedDigit()
                        Spacer()
                        Button("Older") { index += 1 }.disabled(index+1 >= controller.reports.count)
                    }.frame(height:36)
                    ScrollView {
                        VStack(alignment:.leading,spacing:14) {
                            ForEach(entry.sections) { section in
                                VStack(alignment:.leading,spacing:9) {
                                    Text(verbatim:section.title).font(.headline)
                                        .accessibilityAddTraits(.isHeader)
                                    ForEach(section.fields.indices,id:\.self) { i in
                                        let field = section.fields[i]
                                        VStack(alignment:.leading,spacing:2) {
                                            Text(verbatim:field.label).font(.caption.bold()).opacity(0.82)
                                            Text(verbatim:field.value).font(.callout)
                                                .fixedSize(horizontal:false,vertical:true)
                                        }.accessibilityElement(children:.combine)
                                    }
                                }.frame(maxWidth:.infinity,alignment:.leading)
                            }
                        }.padding(10)
                    }.id(entry.id).background(controller.palette.letters,in:RoundedRectangle(cornerRadius:10))
                    if failed { Text("Select an insertion point and try again.").font(.caption) }
                    HStack {
                        Button("Clear all") { controller.clearReports() }
                        Spacer()
                        Button("Insert log…") {
                            destination = controller.reportField
                            failed = destination == nil
                        }
                    }.frame(height:40)
                }
            } else {
                Text(controller.recording ? (controller.modelSupported ? "Recording is on. Swipe a word or type and wait for an AI result." : "Recording is on. Swipe a word to see a log.") : "Enable Swipe logs in Topbox → Keyboard settings. Resume learning if paused.")
                    .multilineTextAlignment(.center)
            }
        }.padding(.horizontal,10).buttonStyle(.plain).frame(maxHeight:.infinity)
    }
}

// Search uses the keyboard's own input so the host field keeps focus.
private struct EmojiSearchCaret:View {
    let query:String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = true
    var body:some View {
        Capsule().frame(width:2,height:21).opacity(visible ? 1 : 0)
            .accessibilityHidden(true)
            .task(id:query) {
                visible = true
                while !Task.isCancelled && !reduceMotion {
                    do { try await Task.sleep(for:.milliseconds(530)) }
                    catch { return }
                    visible.toggle()
                }
                visible = true
            }
    }
}

private struct EmojiResults:View {
    let query:String
    let insert:(String)->Void
    var body:some View {
        let results = EmojiIndex.shared.results(query)
        if results.isEmpty {
            Text("No matching emoji").font(.subheadline).frame(maxWidth:.infinity)
        } else {
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:0) {
                    ForEach(results,id:\.self) { icon in
                        Button { insert(icon) } label: {
                            Text(verbatim:icon).font(.system(size:26)).frame(width:44)
                                .frame(maxHeight:.infinity).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }.id(query)
        }
    }
}

#if os(iOS)
private struct BackupPanel: View {
    let controller:KeyboardSession
    @State private var importedID:String?
    @State private var destination:UUID?
    @State private var preview:TopboxBackup.Preview?
    @State private var message = ""
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                if !message.isEmpty { Text(message).bold() }
                if let id = importedID {
                    Text("Import done · Backup \(id)")
                        .font(.headline)
                        .frame(maxWidth:.infinity)
                        .padding(.vertical,20)
                } else if let field = destination {
                    Text("Insert your settings and learning into the active field? The current app can read them. Use the Export field in Topbox to save a compressed file. Swipe logs are excluded.")
                    Button("Confirm export") {
                        do { try controller.exportBackup(into:field) }
                        catch { message = error.localizedDescription }
                        destination = nil
                    }.buttonStyle(.borderedProminent)
                    Button("Cancel") { destination = nil }
                } else {
                    if let item = preview {
                        Text(item.label)
                        Text("Import replaces your word lists and swipe learning on this device.")
                    }
                    HStack {
                        Button("Export") {
                            destination = controller.reportField
                            message = destination == nil ? "Open the Export field in Topbox first." : ""
                        }
                        Button("Import") {
                            guard let item = preview else {
                                message = "Use Import from Files in the Topbox app first."
                                return
                            }
                            do {
                                try controller.restoreBackup(from:TopboxBackup.file(),expected:item.hash)
                                message = ""
                                importedID = String(item.hash.prefix(10))
                                preview = nil
                            } catch { message = error.localizedDescription }
                        }
                    }
                    Text(Guide.backup.detail)
                }
            }.buttonStyle(.bordered).frame(maxWidth:.infinity,alignment:.leading).padding(12)
        }.font(.callout)
        .onAppear {
            do { preview = try TopboxBackup.read(TopboxBackup.file()) }
            catch CocoaError.fileReadNoSuchFile { preview = nil }
            catch { message = error.localizedDescription }
        }
    }
}
#endif


// A brief burst over the keyboard. No animation clock runs between matches.
private struct ConfettiBurst:View {
    let event:Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start:Date?
    private static let colours:[Color] = [.pink,.yellow,.mint,.cyan,.orange,.purple,.green]

    var body:some View {
        ZStack {
            Color.clear
            if let start {
                if reduceMotion {
                    HStack {
                        Image(systemName:"sparkles").foregroundStyle(.pink)
                        Spacer()
                        Image(systemName:"sparkles").foregroundStyle(.cyan)
                    }.font(.title).padding(12)
                } else {
                    TimelineView(.animation(minimumInterval:1.0/60)) { tick in
                        Canvas { context,size in
                            let elapsed = tick.date.timeIntervalSince(start)
                            for i in 0..<64 {
                                let t = elapsed - Double(i%5)*0.018
                                guard t >= 0 && t < 1 else { continue }
                                let side = i.isMultiple(of:2) ? 1.0 : -1.0
                                let speed = Double((i*37)%67)/67
                                let height = Double((i*17)%31)/31
                                let x = 0.5 + side * ((0.16 + 0.94*speed)*t - 0.36)
                                let y = 0.83 - (2.1 + 1.65*height)*t + 3.7*t*t
                                var piece = context
                                piece.opacity = min(1,(1-t)*3)
                                piece.translateBy(x:x*size.width,y:y*size.height)
                                piece.rotate(by:.radians(Double(i)+side*t*(5+speed*9)))
                                let width = 1+4*abs(cos(t*12+Double(i)))
                                let rect = CGRect(x:-width/2,y:-4,width:width,height:8)
                                let shape = i%4 == 0 ? Path(ellipseIn:rect) : Path(roundedRect:rect,cornerRadius:1)
                                piece.fill(shape,with:.color(Self.colours[i%Self.colours.count]))
                            }
                        }
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
        .onChange(of:event) { _,_ in start = Date() }
        .task(id:start) {
            guard start != nil else { return }
            try? await Task.sleep(for:.milliseconds(reduceMotion ? 450 : 1100))
            if !Task.isCancelled { start = nil }
        }
    }
}
