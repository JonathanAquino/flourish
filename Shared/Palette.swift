import SwiftUI

struct KeyboardColours:Codable,Equatable {
    var base, letters, accents, ink, trail:Int
}

struct Palette: Identifiable {
    static let customID = 20
    let colours:KeyboardColours
    let id: Int
    let name: String
    let base, letters, accents, ink, trail: Color

    init(_ id:Int,_ name:String,_ b:Int,_ l:Int,_ a:Int,_ i:Int,_ t:Int) {
        func rgb(_ value:Int) -> Color {
            Color(red:Double(value>>16 & 255)/255,green:Double(value>>8 & 255)/255,blue:Double(value & 255)/255)
        }
        colours = KeyboardColours(base:b,letters:l,accents:a,ink:i,trail:t)
        self.id = id
        self.name = name
        base = rgb(b)
        letters = rgb(l)
        accents = rgb(a)
        ink = rgb(i)
        trail = rgb(t)
    }
    var invitation:String { "Topbox theme · " + name }
    static func lookup(_ id:Int?, _ custom:KeyboardColours? = nil) -> Palette {
        if id == customID, let c = custom {
            return Palette(customID,"Custom",c.base,c.letters,c.accents,c.ink,c.trail)
        }
        return all.first { $0.id == id } ?? all[0]
    }
    static let all = [
        Palette(0,"Apricot Moon",0xFFF9F1,0xE1D7FF,0xFFCA81,0x332249,0x8C38CA),
        Palette(1,"Lime Fizz",0xF3FFF6,0xAFF3CC,0xE4FA81,0x123D32,0x007760),
        Palette(2,"Papaya",0xFFF7ED,0xFFD49F,0xFFAAA1,0x532132,0xB62949),
        Palette(3,"Bluebell",0xF4F4FF,0xBECFFF,0xF5BEFA,0x1D2250,0x653CCD),
        Palette(4,"Pistachio",0xFAF9E8,0xD0E6AF,0xFFD58F,0x2C3814,0x427417),
        Palette(5,"Lagoon",0xEDFFFF,0x91E6DD,0xA5C3FF,0x123354,0x1854B8),
        Palette(6,"Rosewater",0xFFF6FA,0xF9C2D8,0xFFE9AD,0x552049,0xBC2271),
        Palette(7,"Milk Tea",0xFCF1E1,0xECD1BE,0xD5C0E8,0x462C32,0x944226),
        Palette(8,"Lemon Drop",0xFFFDE9,0xFFED88,0xB3EBDC,0x343221,0x03705F),
        Palette(9,"Sorbet",0xFFFAF1,0xFFBC9A,0xC5EDFF,0x412534,0xB02D66),
        Palette(10,"Deep Space",0x111324,0x303863,0x643F86,0xFCF8FF,0x78F7FC),
        Palette(11,"Aurora",0x081E26,0x144953,0x4F397E,0xF0FFFA,0x76FFB5),
        Palette(12,"Ember",0x291716,0x582F29,0x823C25,0xFFF2D8,0xFFC95D),
        Palette(13,"Night Swim",0x071A37,0x143C70,0x125A61,0xEAFAFF,0x80F9E1),
        Palette(14,"Black Cherry",0x240D25,0x542549,0x843252,0xFFF0F6,0xFFB698),
        Palette(15,"Evergreen",0x0D201B,0x234B38,0x545333,0xF8FFDC,0xCAFA74),
        Palette(16,"Arcade",0x180E30,0x432571,0x872369,0xFFF5FD,0x39FFDE),
        Palette(17,"Eclipse",0x090909,0x292929,0x464646,0xFFFFFF,0xFFE452),
        Palette(18,"Storm",0x171E2B,0x344356,0x524971,0xF5FBFF,0x9FCFFF),
        Palette(19,"Espresso",0x241C18,0x4C392F,0x725139,0xFFF7D9,0xFFD27C)
    ]
}

struct PalettePreview:View {
    let palette:Palette
    var body:some View {
        VStack(spacing:3) {
            ForEach(["qwertyuiop","asdfghjkl","zxcvbnm"],id:\.self) { row in
                HStack(spacing:2) {
                    ForEach(Array(row),id:\.self) { c in
                        Text(String(c)).font(.system(size:13,weight:.semibold,design:.rounded))
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(palette.letters,in:RoundedRectangle(cornerRadius:4))
                    }
                }.padding(.horizontal,CGFloat(10-row.count)*7)
            }
            HStack(spacing:3) {
                ForEach(["123","space","↵"],id:\.self) { key in
                    Text(key).font(.caption2.bold()).frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(palette.accents,in:RoundedRectangle(cornerRadius:4))
                }
            }
        }.foregroundStyle(palette.ink).padding(6)
        .background(palette.base,in:RoundedRectangle(cornerRadius:11))
        .accessibilityHidden(true)
    }
}
