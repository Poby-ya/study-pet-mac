import AppKit

/// One student and one desk, frozen at the beginning of the round. Identical
/// design coordinates, clue order, hit boxes and timing to Sources/DeskSpot.cs.
final class DeskSpot {
    static let help = "양쪽 중 다른 곳을 눌러요. 오답은 3초 차감!"
    private static let positions: [(x:Int,y:Int,rx:Int,ry:Int)] = [
        (11,12,6,6), (29,12,5,5), (51,12,5,5), (73,18,5,4), (10,34,6,6), (27,33,5,5), (57,33,5,5), (74,35,6,5), (7,59,5,6), (77,57,5,5), (59,68,5,5), (42,76,5,4), (66,77,4,4), (11,84,6,5), (76,86,5,5), (38,21,4,2), (24,76,4,3), (54,89,4,3)
    ]
    private let places:[Int],seconds:Int
    private var hits:[Bool]
    private var lastMiss = -1.0, missX = 0.0, missY = 0.0, elapsed = 0.0
    private var penalty = 0
    private var panelW=284.0/600,panelH=338.0/400
    private let panels:[NSImage]
    private(set) var found = 0
    var count:Int { places.count }
    var left:Double { max(0,Double(seconds)-elapsed) }
    var success:Bool { found==count }
    var failed:Bool { !success && left<=0 }

    init(wins:Int,seed:Int,look:Look) {
        let level=min(9,max(0,wins))
        seconds=38-level*2
        var state=UInt32(truncatingIfNeeded:seed)
        func roll(_ n:Int) -> Int {
            state = state &* 1664525 &+ 1013904223
            return Int((state>>8)%UInt32(n))
        }
        var pool=Array(0..<(level<2 ? 15 : Self.positions.count))
        var selected=[Int]()
        for i in 0..<(4+level/2) {
            let j = i==0 ? 10+roll(3) : i==1 ? roll(8) : roll(pool.count)
            selected.append(pool.remove(at:j))
        }
        places=selected
        hits=Array(repeating:false,count:selected.count)
        let flip=roll(1<<18)
        let custom=(look.customization ?? Customization.legacy(look)).copy()
        if let defaults=custom.worn("theme")?["defaults"] as? [String:Int] {
            for (key,value) in defaults {
                if let item=custom.slots[key], !item.locked, !item.enabled || item.value==0 {
                    custom.slots[key]=Customization.Choice(enabled:true,value:value)
                }
            }
        }
        let view=Int(Settings.get("windowScene")) ?? 0
        let scene=(0..<Sprites.windowScenes).contains(view) ? view : 0
        let laptop=Settings.get("laptop")=="1"
        let frozen=look.withCustomization(custom)
        panels=[false,true].map { Self.paint(frozen,custom,scene,laptop,flip,selected,$0) }
    }

    func tick(_ now:Double) {
        if !success && !failed { elapsed=max(elapsed,now+Double(penalty)) }
    }
    func target(_ i:Int) -> CGPoint {
        let p=Self.positions[places[i]]
        let x = 0.25+(Double(p.x)/84-0.5)*panelW
        let y = 0.55+(Double(p.y)/96-0.5)*panelH
        return CGPoint(x:x,y:y)
    }
    func input(_ x:Double,_ y:Double,_ now:Double) {
        tick(now)
        if success || failed { return }
        let u=((x-(x<0.5 ? 0.25 : 0.75))/panelW+0.5)*84
        let v=((y-0.55)/panelH+0.5)*96
        guard u>=0,u<84,v>=0,v<96 else { return }
        var nearest:Int?,best=Double.infinity
        for (i,index) in places.enumerated() {
            let p=Self.positions[index]
            let dx=abs(u-Double(p.x)),dy=abs(v-Double(p.y))
            if dx>Double(p.rx)+1.5 || dy>Double(p.ry)+1.5 { continue }
            let d=dx*dx+dy*dy
            if d<best { nearest=i;best=d }
        }
        if let nearest {
            if !hits[nearest] { hits[nearest]=true;found+=1 }
            return
        }
        if now-lastMiss<0.28 { return }
        lastMiss=now;missX=x;missY=y;penalty+=3;tick(now)
    }

    private static func paint(_ look:Look,_ c:Customization,_ scene:Int,_ laptop:Bool,_ flip:Int,_ places:[Int],_ second:Bool) -> NSImage {
        let size=NSSize(width:168,height:192)
        guard let g=CGContext(data:nil,width:168,height:192,bitsPerComponent:8,bytesPerRow:0,
                              space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return NSImage(size:size) }
        g.translateBy(x:0,y:192);g.scaleBy(x:1,y:-1)
        g.setShouldAntialias(false)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current=NSGraphicsContext(cgContext:g,flipped:true)
        let ink=0x443341,cream=0xFFF5D6,blue=0x4B80AE,leaf=0x498765,red=0xDF5B5E,gold=0xF8C553,rose=0xF2A6AC
        func rgb(_ color:NSColor?,_ fallback:Int) -> Int {
            guard let a=color?.usingColorSpace(.sRGB) else { return fallback }
            let r=Int((a.redComponent*255).rounded()),b=Int((a.blueComponent*255).rounded())
            return (r<<16) | (Int((a.greenComponent*255).rounded())<<8) | b
        }
        let wall=rgb(c.themeColor("wall"),0xF6E9CB),wood=rgb(c.boardColor("wood"),0xBC8056)
        let rail=rgb(c.themeColor("rail"),0x916042),slate=rgb(c.boardColor("slate"),0x38695E)
        func R(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ color:Int) {
            Sprites.color(color).setFill()
            NSRect(x:x*2,y:y*2,width:w*2,height:h*2).fill()
        }
        func Stamp(_ x:Int,_ y:Int,_ art:String) {
            Sprites.drawSwatch(art.components(separatedBy:"/"),left:CGFloat(x*2),top:CGFloat(y*2),scale:2)
        }
        func Alt(_ i:Int) -> Bool { ((flip & (1<<i)) != 0) != (second && places.contains(i)) }
        func Art(_ key:String,_ x:Int,_ y:Int,_ w:Int,_ h:Int) {
            guard c.on(key),c.value(key)>0,let grid=c.layers(key,clock:Sprites.sheetClock).first?.grid,!grid.isEmpty else { return }
            let resized=Customization.resize(grid,w*2,h*2)
            Sprites.draw(layers:[Sprites.Layer(resized,0,0)],look,left:CGFloat(x*2),top:CGFloat(y*2),scale:1)
        }
        func Paneling(){ for x in stride(from:1,to:84,by:8){ R(x,56,1,16,rail) } }
        func Floor(){
            Customization.drawFloor(NSRect(x:0,y:144,width:168,height:48),2,c.on("floor"),fill:c.themeColor("floor"),seam:c.themeColor("seam"),tile:c.on("floor") ? c.floorTile : nil)
        }
        func View(){
            let frame=c.worn("theme")?["frame"] as? Int ?? (scene % Sprites.windowFrames)
            Sprites.drawWindow(84,54,sky:2,season:1,left:42,top:50,scale:1,scene:scene,drift:0,frame:frame)
        }
        func Seat(){
            var worn=look
            if second && places.contains(10) {
                let copy=c.copy()
                copy.slots["cup"]=Customization.Choice(enabled:true,value:c.on("cup") && c.value("cup")==19 ? 6 : 19)
                worn=look.withCustomization(copy)
            }
            let decor=Sprites.Decor(drink:.mug,laptop:laptop,seed:7,lit:true,clock:Sprites.sheetClock,studying:false,still:true)
            Sprites.draw(.writeA,worn,left:24,top:86,scale:2,decor:decor)
        }
        // Only the objects with an Alt call are clues. Decorative layers sit behind
        // them, so even the tallest hat and the widest curtain cannot hide one.
        R(0,0,84,96,wall)
        R(0,0,84,2,rail);R(0,2,84,1,cream)
        R(0,55,84,18,wood);R(0,54,84,1,ink);R(0,55,84,1,cream)
        Paneling()
        Floor()
        R(19,76,48,13,0xBD6461);R(17,78,52,9,0xBD6461)
        R(20,78,46,9,0xFFE2A3);R(22,79,42,7,0xE19769)
        R(20,24,44,29,ink);R(21,25,42,27,wood)
        View()
        Art("window",21,25,42,27)
        R(19,52,46,1,rail);R(19,51,46,1,cream)
        Art("lights",18,22,48,7)
        R(20,4,44,18,ink);R(21,5,42,16,wood)
        R(22,6,40,14,slate);R(19,21,46,1,rail)
        Art("corner",18,3,8,6)
        Art("clock",2,3,18,19)
        R(6,5,10,14,ink);R(4,7,14,10,ink);R(5,6,12,12,ink)
        R(6,7,10,10,cream);R(5,8,12,8,cream);R(7,6,8,12,cream)
        R(10,7,2,1,rail);R(10,16,2,1,rail);R(6,11,1,2,rail);R(15,11,1,2,rail)
        R(10,8,1,5,ink);R(Alt(0) ? 7 : 11,12,4,1,ink);R(10,11,2,2,red)
        Stamp(25,9,Alt(1) ? ".ww..ww./wwwwwwww/wwwwwwww/.wwwwww./..wwww../...ww..." : "...YY.../...YY.../YYYYYYYY/.YYYYYY./..YYYY../.YY..YY.")
        Stamp(35,10,"wwww....w......../...w....w....www./.www..wwwww....../.w......w....www./.www....w........")
        Stamp(51,9,Alt(2) ? "YYYYY/Y..../Y..../YYYYY/....Y/....Y/YYYYY" : "YYYYY/....Y/....Y/.YYYY/....Y/....Y/YYYYY")
        R(24,19,5,1,cream);R(30,19,2,1,rose)
        R(35,19,7,2,ink);R(36,19,5,1,Alt(15) ? gold : blue)
        // Trailing potted plant, shelves, and a framed print.
        R(72,2,1,11,rail)
        Stamp(67,7,"..gg......gg./.g55g....g5gg/..G5gg..g5GG./...GGggggG.../......G....../.ggg..G.gggg./.g55ggGgg55g./..GGGGGGGGG..")
        Art("hangingPlant",65,2,16,17)
        R(68,15,10,2,ink);R(69,17,8,4,ink);R(70,16,6,4,Alt(3) ? blue : red);R(70,17,6,1,cream)
        R(2,27,16,16,rail);R(3,28,14,13,wood)
        Art("wallLeft",3,28,14,13)
        R(2,40,16,2,ink);R(2,40,16,1,cream)
        R(4,31,3,9,blue);R(5,32,1,5,cream);R(7,29,3,11,red);R(7,31,3,1,cream)
        R(10,32,3,8,leaf);R(10,37,3,1,gold)
        if Alt(4) {R(13,30,3,10,gold);R(13,32,3,1,ink);} else {R(13,35,3,5,blue);R(13,36,3,1,cream);}
        R(66,27,16,16,ink);R(67,28,14,14,wood);R(68,29,12,12,cream)
        Art("wall",68,29,12,12)
        Stamp(69,31,Alt(7) ? "....kk..../...kppk.../..kpYYpk../.kppppppk./.kKkkkkKk./.kKkwwkKk./.kKkwwkKk./.kkkkkkkk." : "...kkkk.../..kggggk../.kg55gggk./kgggggGGGk/kGggggGGGk/.kkkDDkkk./...kDDk.../...kkkk...")
        Stamp(24,29,Alt(5) ? "..kk.../.krrk../krFrrk./kFrrrk./.krrk../..kk.../...k.../..k...." : "..kk.../.k55k../kg55gk./kggggk./.kggk../..kk.../...k.../..k....")
        Stamp(53,30,Alt(6) ? "..ww..ww./.wwwwwww./wwwwwwwww/iiiiiiiii" : "...kkk.../..kYYYk../..kYppk../..kpppk../...kkk...")
        // A small plant stand and aquarium flank the single student's desk.
        R(0,65,12,9,ink);R(1,66,10,7,wood);R(4,68,4,1,ink)
        R(6,56,1,7,leaf);R(4,59,2,1,leaf);R(7,60,3,1,leaf)
        R(3,62,7,3,ink);R(4,62,5,2,cream)
        Stamp(3,53,Alt(8) ? "..rrr../.rFrrr./rrrYrrr/.rrrrr./..rrr.." : "p..p..p/ppppppp/ppppppp/.ppppp./..ppp..")
        R(72,64,12,10,ink);R(73,65,10,8,wood);R(76,67,4,1,ink)
        R(71,51,12,13,ink);R(72,52,10,11,0x89CDD6);R(72,52,10,2,cream)
        R(73,58,1,5,leaf);R(74,61,2,1,leaf);R(78,62,3,1,gold)
        Stamp(73,55,Alt(9) ? "....yy../y..yYYy./yyyyYyky/y..yyyy./....yy.." : "..yy..../.yYYy..y/ykyYyyyy/.yyyy..y/..yy....")
        Seat()
        // An enamel badge, drawer pull and bag charm are all below the writing hand.
        Stamp(39,74,Alt(11) ? ".kk.kk./krrkrrk/krrrrrk/.krrrk./..krk../...k..." : "..kkk../.kYYYk./kYYYYYk/kYYkYYk/.kYYYk./..kkk..")
        Stamp(63,75,Alt(12) ? "..kk../.kppk./kppppk/.kppk./..kk.." : ".kkkk./kSSSSk/kSzzSk/kSSSSk/.kkkk.")
        R(20,74,8,4,ink);R(21,75,6,2,wood);R(22,75,4,1,Alt(16) ? cream : ink)
        // Scattered floor props.
        R(4,80,14,9,ink);R(5,81,12,7,Alt(13) ? blue : red);R(6,81,2,7,cream)
        R(10,83,5,2,cream);R(10,86,3,1,ink)
        Stamp(71,82,Alt(14) ? "....kk..../...kwwk.../..kwiwwk../.kwiiwwwk./kwwwwwwwwk/.kkkkkkkk./..kSSSSk../...kkkk..." : "....kk..../...kYYk.../..kYppYk../.kYppppYk./kYYYYYYYYk/.kkkkkkkk./..kBBBBk../...kkkk...")
        R(49,88,10,3,ink);R(50,88,8,2,Alt(17) ? gold : leaf);R(49,88,2,2,rose);R(57,88,1,2,cream);
        guard let result=g.makeImage() else { return NSImage(size:size) }
        return NSImage(cgImage:result,size:size)
    }

    func draw(_ size:NSSize,_ now:Double) -> String {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current?.imageInterpolation = .none
        let sx=max(1,size.width)/600,sy=max(1,size.height)/400
        let pixel=min(284*sx/84,338*sy/96)
        let w=pixel*84,h=pixel*96
        panelW=Double(w/max(1,size.width));panelH=Double(h/max(1,size.height))
        Sprites.color(0xF8EBD7).setFill();NSRect(origin:.zero,size:size).fill()
        Sprites.color(0xCC966C).setFill();NSRect(x:0,y:41*sy,width:size.width,height:4*sy).fill()
        Sprites.color(left<=8 ? 0xD34D4C : 0x39977C).setFill()
        NSRect(x:0,y:41*sy,width:size.width*CGFloat(left)/CGFloat(seconds),height:4*sy).fill()
        for (side,image) in panels.enumerated() {
            let ox=CGFloat(150+300*side)*sx-w/2,oy=220*sy-h/2
            Sprites.color(0x533C3A).setFill()
            NSRect(x:ox-3*sx,y:oy-3*sy,width:w+6*sx,height:h+8*sy).fill()
            Sprites.color(0xCC966C).setFill()
            NSRect(x:ox-2*sx,y:oy-2*sy,width:w+4*sx,height:h+4*sy).fill()
            let dest=NSRect(x:ox,y:oy,width:w,height:h)
            image.draw(in:dest,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.none.rawValue])
            for (i,index) in places.enumerated() where hits[i] || failed {
                let p=Self.positions[index]
                let cx=ox+CGFloat(p.x)*pixel,cy=oy+CGFloat(p.y)*pixel
                let rx=CGFloat(p.rx+1)*pixel,ry=CGFloat(p.ry+1)*pixel
                let mark=NSBezierPath(ovalIn:NSRect(x:cx-rx,y:cy-ry,width:2*rx,height:2*ry))
                NSColor.white.setStroke();mark.lineWidth=max(2,5*sx);mark.stroke()
                Sprites.color(hits[i] ? 0x087565 : 0xE04940).setStroke()
                mark.lineWidth=max(1,3*sx);mark.stroke()
            }
        }
        if now-lastMiss<0.45 && !success {
            let x=CGFloat(missX)*size.width,y=CGFloat(missY)*size.height
            let cross=NSBezierPath()
            cross.move(to:NSPoint(x:x-7*sx,y:y-7*sy));cross.line(to:NSPoint(x:x+7*sx,y:y+7*sy))
            cross.move(to:NSPoint(x:x+7*sx,y:y-7*sy));cross.line(to:NSPoint(x:x-7*sx,y:y+7*sy))
            Sprites.color(0xDD474B).setStroke();cross.lineWidth=max(2,4*sx);cross.stroke()
        }
        if success { return "모두 찾았어요!" }
        if failed { return "시간 끝 · \(found)/\(count)" }
        return "다른 곳 \(found)/\(count)  ·  \(Int(ceil(left)))초" + (now-lastMiss<0.6 ? "  −3초" : "")
    }
}
