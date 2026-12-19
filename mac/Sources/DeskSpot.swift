import AppKit

/// Two frozen copies of one student's classroom, an 84×96 design painted at 2×. Every round shuffles the room
/// (theme, view, laptop, prop variants) and hides five small changes anywhere in the finished picture: a speck gone
/// from one side or a patch in a near colour, smaller and closer in colour at higher steps (user, 2026-12-16;
/// the same rules as Sources/DeskSpot.cs).
final class DeskSpot {
    static let help = "양쪽 그림에서 다른 곳 5개를 찾아요. 오답은 3초 차감!"
    static let differences = 5
    /// One change in design pixels: the centre, the radius that counts as a hit, and the painted pixels it touched.
    struct Change { let x: Double, y: Double, r: Double, pixels: Int, erased: Bool }
    let changes: [Change]
    /// Both sides as 0xRRGGBB, 168 × 192, for the self-test.
    let sides: [[UInt32]]
    private let seconds:Int
    private var hits:[Bool]
    private var lastMiss = -1.0, missX = 0.0, missY = 0.0, elapsed = 0.0
    private var penalty = 0
    private var panelW=284.0/600,panelH=338.0/400
    private let panels:[NSImage]
    private(set) var found = 0
    var count:Int { changes.count }
    var left:Double { max(0,Double(seconds)-elapsed) }
    var success:Bool { found==count }
    var failed:Bool { !success && left<=0 }

    init(wins:Int,seed:Int,look:Look) {
        let level=min(9,max(0,wins))
        seconds=60-level*2
        var state=UInt32(truncatingIfNeeded:seed)
        func roll(_ n:Int) -> Int {
            state = state &* 1664525 &+ 1013904223
            return Int((state>>8)%UInt32(n))
        }
        let flip=roll(1<<18)
        let custom=(look.customization ?? Customization.legacy(look)).copy()
        let themes=Customization.categories.first { $0.key == "theme" }!.values
        custom.slots["theme"]=Customization.Choice(enabled:true,value:themes[roll(themes.count)])
        if let defaults=custom.worn("theme")?["defaults"] as? [String:Int] {
            for (key,value) in defaults {
                if let item=custom.slots[key], !item.locked, !item.enabled || item.value==0 {
                    custom.slots[key]=Customization.Choice(enabled:true,value:value)
                }
            }
        }
        let scene=roll(Sprites.windowScenes)
        let laptop=roll(2)==1
        let base=Self.paint(look.withCustomization(custom),custom,scene,laptop,flip)
        let hidden=Self.hide(base,level,roll)
        changes=hidden.changes; sides=hidden.sides
        panels=hidden.sides.map(Self.image)
        hits=Array(repeating:false,count:changes.count)
    }

    /// How different two colours look ("redmean" weighting, 0 to about 765; Windows: DeskSpot.Distance).
    static func distance(_ a:UInt32,_ b:UInt32) -> Double {
        let r1=Double(a>>16&255),g1=Double(a>>8&255),b1=Double(a&255),r2=Double(b>>16&255),g2=Double(b>>8&255),b2=Double(b&255)
        let m=(r1+r2)/2,dr=r1-r2,dg=g1-g2,db=b1-b2
        return ((2+m/256)*dr*dr+4*dg*dg+(2+(255-m)/256)*db*db).squareRoot()
    }
    private final class Blob {
        let color:UInt32; var area=0,minX=Int.max,minY=Int.max,maxX=0,maxY=0,around=0,main:UInt32=0
        var at=[Int](), next=[UInt32:Int]()
        init(_ color:UInt32) { self.color=color }
        var cx:Double { Double(minX+maxX+1)/4 }
        var cy:Double { Double(minY+maxY+1)/4 }
        /// The hit radius in design pixels: the blob's half-extent and a margin, never under four.
        var reach:Double { max(4,Double(max(maxX-minX+1,maxY-minY+1))/4+2) }
    }
    /// Finds the same-coloured blobs of the finished picture and changes five of them, apart from each other.
    private static func hide(_ px:[UInt32],_ level:Int,_ roll:(Int)->Int) -> (sides:[[UInt32]],changes:[Change]) {
        let w=168,h=192
        var owner=[Int](repeating:-1,count:px.count), blobs=[Blob](), stack=[Int]()
        for i in 0..<px.count where owner[i] < 0 {
            let b=Blob(px[i]); owner[i]=blobs.count; stack.append(i)
            while let at=stack.popLast() {
                let x=at%w,y=at/w; b.at.append(at)
                b.minX=min(b.minX,x);b.maxX=max(b.maxX,x);b.minY=min(b.minY,y);b.maxY=max(b.maxY,y)
                for (nx,ny) in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)] where nx>=0 && ny>=0 && nx<w && ny<h {
                    let n=ny*w+nx
                    if px[n]==b.color { if owner[n]<0 { owner[n]=blobs.count; stack.append(n) } }
                    else { b.next[px[n],default:0]+=1; b.around+=1 }
                }
            }
            b.area=b.at.count
            b.main=b.next.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }?.key ?? b.color
            blobs.append(b)
        }
        let palette=Array(Set(px)).sorted()
        let f=Double(level)/9, least=16-8*f // a patch is four dots of the design or more at step 1, two at step 10; a speck three and two (user, 2026-12-19: 조금만 더 쉽게)
        var picks=[(b:Blob,to:UInt32,side:Int)]()
        var order=Array(0..<blobs.count)
        for i in stride(from:order.count-1,to:0,by:-1) { let j=roll(i+1); order.swapAt(i,j) }
        // Relax the limits a little at a time if a plain room hides too few.
        var ease=1.0
        while picks.count<differences && ease<=4 {
            for index in order {
                if picks.count==differences { break }
                let b=blobs[index]
                if b.minX<6 || b.minY<6 || b.maxX>=w-6 || b.maxY>=h-6 || picks.contains(where:{ $0.b===b }) { continue }
                // Not a window frame, whose ring would cover half the room, nor one beside another change.
                if b.reach>10 || picks.contains(where:{ hypot(b.cx-$0.b.cx,b.cy-$0.b.cy) < b.reach+$0.b.reach+3 }) { continue }
                // A speck gone: small, mostly ringed by one colour, and clearly not that colour.
                let area=Double(b.area), small=area>=12-4*f && area<=(64-44*f)*ease
                let speck=small && Double(b.next[b.main] ?? 0)>=0.6*Double(b.around) && distance(b.color,b.main)>=(150-55*f)/ease
                // A patch in a near colour: one that is in the picture already, and not a neighbour's.
                let lo=(130-55*f)/ease, hi=(280-160*f)*min(ease,1.5) // no blue lamp turning red, even at step 1
                let tones=area>=least && area<=(160-112*f)*ease
                    ? palette.filter { b.next[$0]==nil && (lo...hi).contains(distance($0,b.color)) } : []
                if !speck && tones.isEmpty { continue }
                let erase=speck && (tones.isEmpty || roll(2)==0)
                let to=erase ? b.main : tones[roll(tones.count)]
                picks.append((b:b,to:to,side:roll(2)))
            }
            ease*=1.4
        }
        var sides=[px,px]
        for p in picks { for at in p.b.at { sides[p.side][at]=p.to } }
        return (sides,picks.map { Change(x:$0.b.cx,y:$0.b.cy,r:$0.b.reach,pixels:$0.b.area,erased:$0.to==$0.b.main) })
    }
    private static func image(_ px:[UInt32]) -> NSImage {
        var bytes=[UInt8](repeating:255,count:px.count*4)
        for (i,c) in px.enumerated() { bytes[i*4]=UInt8(c>>16&255); bytes[i*4+1]=UInt8(c>>8&255); bytes[i*4+2]=UInt8(c&255) }
        let size=NSSize(width:168,height:192)
        let made:CGImage? = bytes.withUnsafeMutableBytes { raw in
            CGContext(data:raw.baseAddress,width:168,height:192,bitsPerComponent:8,bytesPerRow:168*4,
                      space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
        guard let made else { return NSImage(size:size) }
        return NSImage(cgImage:made,size:size)
    }

    func tick(_ now:Double) {
        if !success && !failed { elapsed=max(elapsed,now+Double(penalty)) }
    }
    func target(_ i:Int) -> CGPoint {
        let p=changes[i]
        let x = 0.25+(p.x/84-0.5)*panelW
        let y = 0.55+(p.y/96-0.5)*panelH
        return CGPoint(x:x,y:y)
    }
    func input(_ x:Double,_ y:Double,_ now:Double) {
        tick(now)
        if success || failed { return }
        let u=((x-(x<0.5 ? 0.25 : 0.75))/panelW+0.5)*84
        let v=((y-0.55)/panelH+0.5)*96
        guard u>=0,u<84,v>=0,v<96 else { return }
        var nearest:Int?,best=Double.infinity
        for (i,p) in changes.enumerated() {
            let d=(u-p.x)*(u-p.x)+(v-p.y)*(v-p.y)
            if d>(p.r+1.5)*(p.r+1.5) { continue }
            if d<best { nearest=i;best=d }
        }
        if let nearest {
            if !hits[nearest] { hits[nearest]=true;found+=1 }
            return
        }
        if now-lastMiss<0.28 { return }
        lastMiss=now;missX=x;missY=y;penalty+=3;tick(now)
    }

    /// The room as 0xRRGGBB pixels, 168 × 192, top row first.
    private static func paint(_ look:Look,_ c:Customization,_ scene:Int,_ laptop:Bool,_ flip:Int) -> [UInt32] {
        guard let g=CGContext(data:nil,width:168,height:192,bitsPerComponent:8,bytesPerRow:0,
                              space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return [UInt32](repeating:0,count:168*192) }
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
        func Alt(_ i:Int) -> Bool { (flip & (1<<i)) != 0 } // which of two variants each prop shows this round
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
            let decor=Sprites.Decor(drink:.mug,laptop:laptop,seed:7,lit:true,clock:Sprites.sheetClock,studying:false,still:true)
            Sprites.draw(.writeA,look,left:24,top:86,scale:2,decor:decor)
        }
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
        var px=[UInt32](repeating:0,count:168*192)
        guard let data=g.data?.assumingMemoryBound(to:UInt8.self) else { return px }
        for y in 0..<192 { for x in 0..<168 {
            let o=y*g.bytesPerRow+x*4
            px[y*168+x]=UInt32(data[o])<<16 | UInt32(data[o+1])<<8 | UInt32(data[o+2])
        } }
        return px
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
            for (i,p) in changes.enumerated() where hits[i] || failed {
                let cx=ox+CGFloat(p.x)*pixel,cy=oy+CGFloat(p.y)*pixel
                let rx=CGFloat(p.r)*pixel,ry=CGFloat(p.r)*pixel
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
