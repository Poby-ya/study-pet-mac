import AppKit
import CoreFoundation
final class Customization: Equatable {
    struct Choice: Equatable { var enabled: Bool; var value: Int; var locked = false }
    struct Category { var key: String; var title: String; var group: String; var optional: Bool; var legacy: Int; var art: [[String:Any]]; let values: [Int]; var count: Int { legacy + art.count + 1 } }
    /// Shared/customization.json: all the art, colours, poses and routines.
    static let root: [String:Any] = {
        guard let url=Bundle.main.url(forResource:"customization",withExtension:"json"),let data=try? Data(contentsOf:url),let obj=try? JSONSerialization.jsonObject(with:data) as? [String:Any] ,obj["slots"] is [[String:Any]] else { fatalError("Missing customization catalog") }
        return obj
    }()
    /// Rows as Swift's own strings: Foundation's would be converted again each time they are drawn.
    private static func native(_ rows: [String]) -> [String] { rows.map { var row = $0; row.makeContiguousUTF8(); return row } }
    private static let baseArt = (root["baseArt"] as! [String:[String]]).mapValues(native)
    private static let baseTitles = root["baseTitles"] as! [String:[String]]
    static func baseTitle(_ slot: String, _ value: Int, girl: Bool) -> String {
        let key = slot == "hair" ? (girl ? "girlHair" : "boyHair") : slot
        guard let titles = baseTitles[key], titles.indices.contains(value) else { return "기본" }
        return titles[value]
    }
    static func artwork(_ key: String) -> [String] { baseArt[key]! }
    static var baseArtNames: [String] { Array(baseArt.keys) }
    static let categories: [Category] = {
        let slots=root["slots"] as! [[String:Any]]
        return slots.map {
            let legacy = $0["legacy"] as! Int, art = ($0["variants"] as! [[String:Any]]).map { $0.mapValues { value -> Any in (value as? [String]).map(native) ?? value } }
            let values = Array(0...legacy) + art.compactMap { $0["id"] as? Int }
            return Category(key:$0["key"] as! String,title:$0["title"] as! String,group:$0["group"] as! String,optional:$0["optional"] as! Bool,legacy:legacy,art:art,values:values) }
    }()
    var slots: [String:Choice] = [:]
    static func legacy(_ look: Look) -> Customization {
        let c=Customization();for s in categories { c.slots[s.key]=Choice(enabled: !s.optional || s.key == "lamp",value:0) }
        c.slots["hair"]!.value=look.hair;c.slots["top"]!.value=look.top
        c.slots["hat"]=Choice(enabled:look.additions & 4 != 0 && look.hat>0,value:max(1,look.hat))
        c.slots["head"]=Choice(enabled:look.accessory == 2,value:1);c.slots["ear"]=Choice(enabled:look.accessory == 3,value:1)
        return c
    }
    static func parse(_ raw: Any?, _ look: Look) -> Customization {
        let c=legacy(look);var obj=raw
        if let text=raw as? String,let data=text.data(using:.utf8){obj=try? JSONSerialization.jsonObject(with:data)}
        guard let root=obj as? [String:Any],root["version"] as? Int == 1,let values=root["slots"] as? [String:Any] else { return c }
        for s in categories { if let v=values[s.key] as? [String:Any],let n=v["value"] as? NSNumber,CFGetTypeID(n) != CFBooleanGetTypeID(),Double(n.intValue)==n.doubleValue,s.values.contains(n.intValue),let enabled=v["enabled"] as? Bool {c.slots[s.key]=Choice(enabled: !s.optional || enabled,value:n.intValue,locked:v["locked"] as? Bool ?? false)} }
        return c
    }
    func copy() -> Customization {let c=Customization();c.slots=slots;return c}
    /// Slots newer than the first room rules go out only when used, so a plain look still passes older rules.
    private static let later: Set<String> = ["fabric","bottom","bottomDye","shoes","outer","charm"]
    func data(shared: Bool=false) -> [String:Any] { var result: [String:Any]=[:];for s in Self.categories where !shared || (s.group != "classroom" && (!Self.later.contains(s.key) || on(s.key))) {let v=slots[s.key]!;var entry: [String:Any]=["enabled":v.enabled,"value":v.value];if !shared{entry["locked"]=v.locked};result[s.key]=entry};return ["version":1,"slots":result] }
    var json: String {String(data:try! JSONSerialization.data(withJSONObject:data(),options:.sortedKeys),encoding:.utf8)!}
    static func ==(a: Customization,b: Customization) -> Bool {a === b || a.slots == b.slots}
    func on(_ key: String) -> Bool { slots[key]!.enabled }
    func value(_ key: String) -> Int { slots[key]!.value }
    func roll(_ group: String) { for s in Self.categories where s.group == group { if on(s.key) && !slots[s.key]!.locked { let minValue=s.optional && s.key != "lamp" ? 1 : 0;slots[s.key]!.value=s.values.dropFirst(minValue).randomElement()! } } }
    /// `minutes` turns the timer's hand, `growth` (0..2) and `books` (1..5) pick a plant's or a book stack's
    /// stage, and a vase stays in bud until `studying`. Left out (-1), a desk prop shows its usual stage.
    func layers(_ key: String,_ x: Int=0,_ y: Int=0,lit: Bool=true,clock: Date=Date(),minutes: Int = -1,growth: Int = -1,books: Int = -1,studying: Bool = true) -> [Sprites.Layer] {
        guard on(key),let s=Self.categories.first(where:{$0.key == key}),let art=s.art.first(where:{$0["id"] as? Int == value(key)}) else {return []}
        var grid = (key == "top" && on("fabric") ? art["dyedGrid"] as? [String] : nil) ?? Self.grid(art);if key == "clock" && value(key)==1 {grid=Self.swing(grid,clock)};if key == "lamp" && !lit {grid=grid.map{$0.replacingOccurrences(of:"Y",with:"w")}}
        if key == "prop" && value(key) == 7 {grid=Self.digital(grid,clock,compact:true)}
        if key == "prop", let stages = art["stages"] as? [[String]] {
            let stage = art["stageBy"] as? String == "growth" ? growth : books < 0 ? -1 : books - 1
            if stage >= 0 { grid = stages[min(stage, stages.count - 1)] }
        }
        if key == "prop" && !studying, let bud = art["bud"] as? [String] { grid = bud }
        if key == "prop" && minutes >= 0, let hand = art["hand"] as? [String: Any], let at = hand["at"] as? [Int], let ticks = hand["ticks"] as? [[[Int]]] {
            // The timer's hand: one of twelve 3-pixel lines from the face's centre, every five minutes.
            var rows = grid.map { Array($0) }
            for step in ticks[minutes / 5 % 12] where rows[at[1] + step[1]][at[0] + step[0]] == "w" { rows[at[1] + step[1]][at[0] + step[0]] = "t" }
            grid = rows.map { String($0) }
        }
        return [Sprites.Layer(grid,x+(art["x"] as! Int),y+(art["y"] as! Int))]
    }
    /// The first row of hair that shows under the hat; nil without a hat or under an open one, like a crown.
    /// The design worn in a slot (its json entry), or nil when the slot is off or unknown.
    func worn(_ key: String) -> [String:Any]? { guard let s = slots[key], s.enabled else { return nil }; return Self.categories.first{$0.key == key}?.art.first{$0["id"] as? Int == s.value} }
    static func grid(_ art: [String:Any], _ key: String = "grid") -> [String] { art[key] as? [String] ?? [] }
    /// A point dye: the hair's highlight takes this colour, as "#rrggbb".
    var dye: String? { on("dye") ? Self.categories.first{$0.key == "dye"}?.art.first{$0["id"] as? Int == value("dye")}?["color"] as? String : nil }
    /// A seasonal top's own colours (main, shade, accent), which the sleeves take too.
    var topTint: [String]? { worn(on("fabric") ? "fabric" : "top")?["tint"] as? [String] }
    /// The bottom's dye (main, shade, accent); nil keeps the look's own four colours.
    var bottomTint: [String]? { worn("bottomDye")?["tint"] as? [String] }
    var hatCut: Int? { on("hat") && (1...2).contains(value("hat")) ? 4 : on("hat") ? Self.categories.first{$0.key == "hat"}?.art.first{$0["id"] as? Int == value("hat")}?["cut"] as? Int : nil }
    /// The hat goes on over an earmuff's band, and hides a hairpin.
    func headLayers(_ x: Int,_ y: Int,chest: Int = 0) -> [Sprites.Layer] { let covered=hatCut != nil;return ["head","ear","glasses","hat","neck","badge"].filter{!(covered && $0 == "head")}.flatMap{layers($0,x,$0 == "badge" ? y+chest : y)} }
    func legacyLook(_ look: Look) -> Look {
        let selectedHair = value("hair")
        let hair = selectedHair < 8 ? selectedHair : (worn("hair")?["base"] as? Int ?? look.hair)
        let top = value("top") < 9 ? value("top") : 0
        var e=Array(look.extra.prefix(7));e[0]=on("head") && value("head")==1 ? "2" : on("ear") && value("ear")==1 ? "3" : "0";e[2]=on("hat") && value("hat")<=2 ? Character(String(value("hat"))) : "0";e[5]="0"
        let mask=(look.additions & 1) | (on("hat") ? 4 : 0)
        return Look(girl:look.girl,hair,look.hairColor,top,look.topColor,look.bottom,look.ribbon).withExtras(String(e)+String(mask)).withCustomization(self)
    }
    static func swing(_ source: [String],_ date: Date) -> [String] {
        var rows=source.map{Array($0)}
        let second=Calendar.current.component(.second,from:date)
        let fraction=date.timeIntervalSince1970-floor(date.timeIntervalSince1970)
        let dx=Int(floor(sin((Double(second)+fraction)*Double.pi)*2+0.5))
        for y in 29..<39 {for x in 11..<20 {rows[y][x]="k"}}
        for y in 29...35 {let x=15+Int(floor(Double(dx)*Double(y-29)/6.0+0.5));rows[y][x]="y"}
        for y in 34..<38 {for x in (13+dx)..<(18+dx) {rows[y][x]="p"}}
        rows[34][14+dx]="Y"
        return rows.map{String($0)}
    }
    static let digits="111/101/101/101/111 010/110/010/010/111 111/001/111/100/111 111/001/111/001/111 101/101/111/001/001 111/100/111/001/111 111/100/111/101/111 111/001/010/010/010 111/101/111/101/111 111/101/111/001/111".split(separator:" ").map{$0.split(separator:"/").map{Array($0)}}
    static func digital(_ source: [String],_ date: Date,compact: Bool=false) -> [String] { var rows=source.map{Array($0)};let parts=Calendar.current.dateComponents([.hour,.minute],from:date);let text=String(format:"%02d%02d",parts.hour ?? 0,parts.minute ?? 0).map{Int(String($0))!};for n in 0..<4 {for y in 0..<(compact ? 3 : 5) {for x in 0..<(compact ? 2 : 3) {let xx=(compact ? 2+(n%2)*3 : 7+n*4+(n>1 ? 2 : 0))+x,yy=(compact ? 1+(n/2)*4 : 6)+y;if yy<rows.count && xx<rows[yy].count {rows[yy][xx]=digits[text[n]][compact ? y*2 : y][compact ? x*2 : x] == "1" ? "Y" : compact ? "G" : "1"}}}};if !compact {rows[7][15]="Y";rows[9][15]="Y"};return rows.map{String($0)} }

    static func resize(_ grid: [String],_ w: Int,_ h: Int) -> [String] {
        let rows=grid.map{Array($0)}
        return (0..<h).map { y in String((0..<w).map{x in rows[y*rows.count/h][x*rows[0].count/w]}) }
    }
    /// A classroom theme's colour for `part` (wall, wainscot, rail, shade, floor, seam, wood, woodLit,
    /// woodDark, slate); nil in the usual classroom, which keeps the renderers' own colours.
    func themeColor(_ part: String) -> NSColor? {
        guard let theme = slots["theme"], theme.value > 0, let art = Self.categories.first(where: { $0.key == "theme" })?.art.first(where: { $0["id"] as? Int == theme.value }),
              let colors = art["colors"] as? [String: String], let hex = colors[part], let rgb = Int(hex.dropFirst(), radix: 16) else { return nil }
        return Sprites.color(rgb)
    }
    func boardColor(_ part: String) -> NSColor? {
        guard let colors = worn("board")?["colors"] as? [String:String], let hex = colors[part], let rgb = Int(hex.dropFirst(),radix:16) else { return themeColor(part) }
        return Sprites.color(rgb)
    }
    /// A theme brings its own floor (`fill`, `seam`); the light-wood floor is the usual classroom's.
    static func drawFloor(_ rect: NSRect,_ scale: CGFloat,_ light: Bool, fill: NSColor? = nil, seam: NSColor? = nil, tile: [String]? = nil) {
        (fill ?? Sprites.color(light ? 0xEFDCB9 : 0xDEC7A5)).setFill();rect.fill()
        let seams=NSBezierPath();seams.lineWidth=1
        var row=0
        while CGFloat(row)*8*scale<rect.height {
            let y=rect.minY+CGFloat(row)*8*scale
            seams.move(to:NSPoint(x:rect.minX,y:y));seams.line(to:NSPoint(x:rect.maxX,y:y))
            var x=rect.minX+CGFloat(row%2==0 ? 12 : 28)*scale
            while x<rect.maxX {seams.move(to:NSPoint(x:x,y:y));seams.line(to:NSPoint(x:x,y:min(rect.maxY,y+8*scale)));x+=40*scale}
            row+=1
        }
        (seam ?? Sprites.color(light ? 0xDCC6A2 : 0xC8AF8F)).setStroke();seams.stroke()
        if let tile, let first = tile.first {
            NSGraphicsContext.saveGraphicsState(); NSBezierPath(rect:rect).addClip()
            var y = rect.minY
            while y < rect.maxY {
                var x = rect.minX
                while x < rect.maxX { Sprites.drawPlain([Sprites.Layer(tile,0,0)],left:x,top:y,scale:scale); x += CGFloat(first.count)*scale }
                y += CGFloat(tile.count)*scale
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        Sprites.color(0x936F4F).setFill();NSRect(x:rect.minX,y:rect.minY-2*scale,width:rect.width,height:2*scale).fill()
        Sprites.color(0xC29D74).setFill();NSRect(x:rect.minX,y:rect.minY-2*scale,width:rect.width,height:scale).fill()
    }
    var floorTile: [String]? { value("floor")>1 ? layers("floor").first?.grid : nil }
    func drawClock(_ look: Look,_ x: CGFloat,_ y: CGFloat,_ scale: CGFloat,_ date: Date) {
        let parts=Calendar.current.dateComponents([.hour,.minute],from:date),art=layers("clock",clock:date)
        if art.isEmpty {Sprites.drawClock(parts.hour ?? 0,parts.minute ?? 0,left:x,top:y,scale:scale);return}
        let grid=value("clock")==2 ? Self.digital(art[0].grid,date) : art[0].grid
        Sprites.draw(layers:[Sprites.Layer(grid,0,0)],look,left:x,top:y,scale:scale)
        if value("clock") != 2 {let face=Self.resize(Sprites.clockGrid(parts.hour ?? 0,parts.minute ?? 0),19,19);Sprites.draw(layers:[Sprites.Layer(face,6,5)],look,left:x,top:y,scale:scale)}
    }
    func drawWindowDecor(_ look: Look, _ rect: NSRect, pixel: CGFloat) -> CGFloat {
        var leftBottom: CGFloat = 0, beside = CGFloat.infinity // where a piece hanging on the right wall starts
        let unit=max(1,min(rect.width/98,rect.height/32).rounded(.down))
        for key in ["window","wall","wallLeft","hangingPlant","lights"] {
            guard let layer=layers(key).first else {continue}
            var grid=layer.grid,x=rect.minX,y=rect.minY,size=unit
            if key == "window" || key == "lights" {
                grid=Self.resize(grid,Int(rect.width/unit)+14,key == "window" ? Int(rect.height/unit)+6 : 10)
                x-=7*unit;y-=3*unit
            }
            if key == "wall" || key == "wallLeft" {
                let gap: CGFloat
                if grid.count > 24 {
                    if pixel > 0 { size = pixel }
                    gap = CGFloat(max(Int(rect.width / size * 0.194) + 2 - grid[0].count, -20)) * size
                    y = rect.maxY + CGFloat(17-grid.count) * size
                } else {
                    size = max(1,min(unit,floor((rect.minX-unit*6) / CGFloat(grid[0].count))))
                    gap = max(3*unit,floor((rect.minX-CGFloat(grid[0].count)*size)/2))
                    y += 2*unit
                    if key == "wallLeft" { leftBottom = y + CGFloat(grid.count)*size + unit*3 }
                }
                x = key == "wallLeft" ? rect.minX-gap-CGFloat(grid[0].count)*size : rect.maxX+gap
                if key == "wall" && grid.count <= 24 { beside = x }
            }
            if key == "hangingPlant" {x=min(rect.maxX-4*unit,beside-CGFloat(grid[0].count+1)*unit);y+=2*unit}
            if key == "lights" {for row in grid.indices {let cells=Array(grid[row]);for col in cells.indices where cells[col] == "Y" && (col==0 || cells[col-1] != "Y") && (row==0 || Array(grid[row-1])[col] != "Y") {
                NSColor(calibratedRed:1,green:214.0/255,blue:100.0/255,alpha:26.0/255).setFill()
                NSRect(x:x+CGFloat(col-3)*unit,y:y+CGFloat(row-3)*unit,width:9*unit,height:9*unit).fill(using:.sourceOver)
                NSColor(calibratedRed:1,green:226.0/255,blue:142.0/255,alpha:62.0/255).setFill()
                NSRect(x:x+CGFloat(col-1)*unit,y:y+CGFloat(row-1)*unit,width:5*unit,height:5*unit).fill(using:.sourceOver)
            }}}
            Sprites.draw(layers:[Sprites.Layer(grid,0,0)],look,left:x,top:y,scale:size)
        }
        return leftBottom
    }
}
