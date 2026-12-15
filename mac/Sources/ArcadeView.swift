import AppKit

extension ArcadeRound {
    /// What is in my own classroom now.
    static var mine: Customization? { NSApp.windows.compactMap { $0 as? PetWindow }.first?.look.customization }
    // 이상한 교실 찾기: my own classroom twice with the clock stopped. A change is wherever the two pictures differ, so none is hidden (Windows: PrepareSpot).
    static var spotSource: PetWindow?
    private func spotPanel(_ size: NSSize,_ left: Bool) -> NSRect {
        NSRect(x: left ? 2 : floor(size.width/2)+2, y: 48, width: floor(size.width/2)-4, height: max(1,size.height-52))
    }
    func spotFit(_ size: NSSize,_ left: Bool) -> (box: NSRect, scale: CGFloat) {
        let p = spotPanel(size,left), picture = spotLeft?.size ?? p.size, s = min(p.width/picture.width,p.height/picture.height)
        let w = floor(picture.width*s), h = floor(picture.height*s)
        return (NSRect(x:floor(p.minX+(p.width-w)/2),y:floor(p.minY+(p.height-h)/2),width:w,height:h),s)
    }
    private static func pixels(_ w: Int,_ h: Int,_ paint: @escaping (NSRect) -> Void) -> [UInt32] {
        let image = NSImage(size:NSSize(width:w,height:h),flipped:true) { rect in paint(rect); return true }
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:w*4,bitsPerPixel:32)!
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
        image.draw(in:NSRect(x:0,y:0,width:w,height:h)); NSGraphicsContext.restoreGraphicsState()
        let d = rep.bitmapData!
        return (0..<w*h).map { UInt32(d[4*$0])<<16 | UInt32(d[4*$0+1])<<8 | UInt32(d[4*$0+2]) }
    }
    private static func picture(_ p: [UInt32],_ w: Int,_ h: Int) -> NSImage {
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:w*4,bitsPerPixel:32)!
        let d = rep.bitmapData!
        for (i,c) in p.enumerated() { d[4*i] = UInt8(c>>16&255); d[4*i+1] = UInt8(c>>8&255); d[4*i+2] = UInt8(c&255); d[4*i+3] = 255 }
        let image = NSImage(size:NSSize(width:w,height:h)); image.addRepresentation(rep); return image
    }
    private static func differ(_ a: UInt32,_ b: UInt32) -> Bool {
        abs(Int(a>>16&255)-Int(b>>16&255))+abs(Int(a>>8&255)-Int(b>>8&255))+abs(Int(a&255)-Int(b&255)) > 60
    }
    @discardableResult func prepareSpot(_ size: NSSize) -> Bool {
        if spotLeft != nil { return true }
        let box = spotPanel(size,true)
        guard let pet = Self.spotSource ?? NSApp.windows.compactMap({ $0 as? PetWindow }).first, box.width >= 80, box.height >= 60 else { return false }
        let look = pet.look, mine = look.customization ?? Customization.legacy(look)
        let w = Int(box.width), h = Int(box.height), dx = max(3,w/40), least = max(30,w*h/1500)
        let keep = pet.clock, now = keep(); pet.clock = { now }
        defer { pet.clock = keep }
        func render(_ c: Customization) -> [UInt32] {
            Self.pixels(w,h) { rect in PixelTheme.paper.setFill(); rect.fill(); pet.drawClassroomPreview(look.withCustomization(c),in:rect,seated:true) }
        }
        func with(_ place: Int,_ on: Bool,_ design: Int) -> [UInt32] {
            let c = mine.copy(); c.slots[SpotRoom.slot(place)] = Customization.Choice(enabled:on,value:on ? SpotRoom.id(place,design) : 0,locked:true); return render(c)
        }
        let left = render(mine); var right = left, taken = [NSRect]()
        // A change counts only if enough of it shows and it stays clear of the others.
        func take(_ place: Int,_ changed: [UInt32]) -> Bool {
            var x0 = w, y0 = h, x1 = -1, y1 = -1, n = 0
            for i in left.indices where Self.differ(left[i],changed[i]) { n += 1; x0 = min(x0,i%w); x1 = max(x1,i%w); y0 = min(y0,i/w); y1 = max(y1,i/w) }
            let mark = NSRect(x:x0-dx,y:y0-dx,width:x1-x0+1+2*dx,height:y1-y0+1+2*dx)
            if n < least || taken.contains(where: { $0.intersects(mark) }) { return false }
            for i in left.indices where Self.differ(left[i],changed[i]) { right[i] = changed[i] }
            taken.append(mark); spotMarks[place] = mark; return true
        }
        // The same thing in another colour (100 all of it, 200 one small part) or a little to the side (300).
        func altered(_ place: Int,_ code: Int) -> [UInt32]? {
            let gone = with(place,false,0), mask = left.indices.filter { Self.differ(left[$0],gone[$0]) }
            if mask.count < least { return nil }
            if code >= 300 {
                var moved = gone; let shift = Double(mask.reduce(0) { $0 + $1%w })/Double(mask.count) < Double(w)/2 ? dx : -dx
                for i in mask { let x = i%w+shift; if x >= 0 && x < w { moved[i-i%w+x] = left[i] } }
                return moved
            }
            func inked(_ c: UInt32) -> Bool { let a = Int(c>>16&255), b = Int(c>>8&255), v = Int(c&255); return max(a,b,v)-min(a,b,v) > 40 }
            var tally = [UInt32:Int](); for i in mask where inked(left[i]) { tally[left[i], default:0] += 1 }
            let inks = tally.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
            guard let main = inks.first else { return nil }
            let ink = code < 200 || inks.count < 2 ? main : inks[min(inks.count-1,2)]
            var dyed = left
            for i in mask where left[i] == ink { dyed[i] = (ink&255)<<16 | (ink>>16&255)<<8 | (ink>>8&255) }
            return dyed
        }
        func realise(_ place: Int,_ code: Int) -> Bool {
            if code == -1 ? take(place,with(place,false,0)) : code < 100 ? take(place,with(place,true,code)) : altered(place,code).map({ take(place,$0) }) ?? false { return true }
            for k in 1..<max(1,min(5,SpotRoom.size(place))) {
                let other = (before[place]+k)%SpotRoom.size(place)
                if take(place,with(place,true,other)) { after[place] = other; return true }
            }
            guard take(place,with(place,false,0)) else { return false }
            after[place] = -1; return true
        }
        let wanted = count
        for i in 0..<9 where before[i] != after[i] && !realise(i,after[i]) { after[i] = before[i] }
        for i in 0..<9 where taken.count < wanted && before[i] == after[i] && SpotRoom.size(i) > 1 {
            after[i] = (before[i]+1)%SpotRoom.size(i); if !realise(i,after[i]) { after[i] = before[i] }
        }
        count = taken.count
        spotLeft = Self.picture(left,w,h); spotRight = Self.picture(right,w,h)
        return true
    }
    /// A click on either picture: the change it falls on, or somewhere unchanged (a miss); nil off the pictures.
    func spotPlace(_ at: NSPoint,_ size: NSSize) -> Int? {
        for left in [true,false] {
            let (box,s) = spotFit(size,left)
            guard box.contains(at) else { continue }
            let p = NSPoint(x:(at.x-box.minX)/s,y:(at.y-box.minY)/s)
            return spotMarks.firstIndex { $0.contains(p) } ?? (0..<9).first { before[$0] == after[$0] }
        }
        return nil
    }
    func tile(_ i: Int,_ size: NSSize,_ left: Bool = false) -> NSRect {
        let top: CGFloat = 46, h = size.height - top, w = size.width
        func grid(_ columns: Int,_ unit: CGFloat,_ x: CGFloat,_ y: CGFloat) -> NSRect {
            NSRect(x:x + CGFloat(i%columns)*unit, y:y + CGFloat(i/columns)*unit, width:unit, height:unit)
        }
        if kind == "spot" {
            let s = floor(max(1,min((w/2-18)/3,(h-12)/3)))
            return grid(3,s,(left ? 0 : w/2)+(w/2-3*s)/2,top+(h-3*s)/2)
        }
        if kind == "cafe" {
            let s = floor(max(1,min((w-20)/4,(h-4)/4)))
            return grid(4,s,(w-4*s)/2,top+h/2)
        }
        let u = floor(max(1,min((w-12)/5,(h-8)/5)))
        return grid(5,u,(w-5*u)/2,top+(h-5*u)/2)
    }
    func draw(_ size: NSSize,_ animal: Animal,_ t: Double,_ wins: Int,_ region: Int) -> String {
        let time = max(0,seconds-Int(t))
        if kind == "delivery" {
            // Each special region paves its own road and ends at its own mailbox; a finished road is walked, parcel and all.
            let theme = region+1, walked = deliveryAt >= 0 ? min(1,(t-deliveryAt)/walk) : -1
            for i in 0..<25 {
                let box = tile(i,size), s = box.width, c = box.midX, y = box.midY, d = max(2,floor(s/7))
                let on = trail.contains(i)
                PixelTheme.frame(box.insetBy(dx:1,dy:1),fill:on ? Sprites.color(ArcadeArt.paving[theme]) : PixelTheme.cream)
                (on ? PetText.board : AnimalGame.tileOff).setFill()
                if cells[i]&1 != 0 { NSRect(x:c-d,y:box.minY,width:2*d,height:y-box.minY+d).fill() }
                if cells[i]&2 != 0 { NSRect(x:c-d,y:y-d,width:box.maxX-c+d,height:2*d).fill() }
                if cells[i]&4 != 0 { NSRect(x:c-d,y:y-d,width:2*d,height:box.maxY-y+d).fill() }
                if cells[i]&8 != 0 { NSRect(x:box.minX,y:y-d,width:c-box.minX+d,height:2*d).fill() }
                if i == 0 && walked < 0 {
                    AnimalPortrait.draw(animal,mood:"happy",t:0,since:99,box:box.insetBy(dx:s/10,dy:s/10),bowlOut:false,twinkle:false)
                } else if i == 24 { ArcadeArt.paint("mail\(theme)",box.insetBy(dx:s/9,dy:s/9)) }
                else if stops.contains(i) {
                    PixelTheme.yellow.setFill(); NSBezierPath(ovalIn:NSRect(x:c-d,y:y-d,width:2*d,height:2*d)).fill()
                } else if oneWay[i] > 0 {
                    let dx: CGFloat = oneWay[i] == 2 ? 1 : oneWay[i] == 8 ? -1 : 0
                    let dy: CGFloat = oneWay[i] == 4 ? 1 : oneWay[i] == 1 ? -1 : 0
                    let arrow = NSBezierPath()
                    arrow.move(to:NSPoint(x:c+dx*d,y:y+dy*d))
                    arrow.line(to:NSPoint(x:c-(dx+dy)*d,y:y+(dx-dy)*d))
                    arrow.line(to:NSPoint(x:c+(dy-dx)*d,y:y-(dx+dy)*d))
                    arrow.close(); NSColor.white.setFill(); arrow.fill()
                }
            }
            if walked >= 0 && route.count > 1 {
                let along = walked*Double(route.count-1), k = min(route.count-2,Int(along)), f = CGFloat(along-Double(k))
                let a = tile(route[k],size), z = tile(route[k+1],size), s = a.width*0.8
                let x = a.midX+(z.minX-a.minX)*f, y = a.midY+(z.minY-a.minY)*f-s*0.08*CGFloat(abs(sin(along*Double.pi)))
                AnimalPortrait.draw(animal,mood:"happy",t:t,since:99,box:NSRect(x:x-s/2,y:y-s/2,width:s,height:s),bowlOut:false,twinkle:false)
                ArcadeArt.paint("parcel",NSRect(x:x+s*0.12,y:y-s*0.1,width:s*0.36,height:s*0.36))
            }
            return "\(moves)회 회전" + (count > 0 ? "  ·  경유지 \(stops.intersection(trail).count)/\(count)" : "") + (region >= 0 ? "  ·  \(wins+1)/12" : "")
        }
        if kind == "spot", prepareSpot(size), let leftImage = spotLeft, let rightImage = spotRight {
            for left in [true,false] {
                let (box,s) = spotFit(size,left)
                PixelTheme.frame(box.insetBy(dx:-2,dy:-2),fill:PixelTheme.cream)
                (left ? leftImage : rightImage).draw(in:box,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.none])
                let ring = Sprites.color(0x2EA85C); ring.setStroke()
                for i in found {
                    let m = spotMarks[i], path = NSBezierPath(ovalIn:NSRect(x:box.minX+m.minX*s,y:box.minY+m.minY*s,width:m.width*s,height:m.height*s))
                    path.lineWidth = 3; path.stroke()
                }
            }
            return error.isEmpty ? "\(time)초  ·  발견 \(found.count)/\(count)" : error
        }
        if kind == "spot" {
            // Without a desk to copy (never in the app): the things of the room on three shelves.
            let wall = Self.mine?.themeColor("wall") ?? PixelTheme.paper
            for left in [true,false] {
                let box = NSRect(x:left ? 2 : floor(size.width/2)+2,y:46,width:floor(size.width/2)-4,height:max(1,size.height-50))
                PixelTheme.frame(box,fill:wall)
                for i in 0..<9 {
                    let b = tile(i,size,left), d = max(2,floor(b.height/24))
                    if i%3 == 0 {
                        let plank = NSRect(x:box.minX+3*d,y:b.maxY-2*d,width:box.width-6*d,height:d)
                        Sprites.color(0xC9985F).setFill(); plank.fill(); Sprites.color(0x7A4E36).setFill(); plank.offsetBy(dx:0,dy:d).fill()
                    }
                    if found.contains(i) { Sprites.color(0xb4debc).setFill(); NSRect(x:b.minX+d,y:b.minY+d,width:b.width-2*d,height:b.height-3*d).fill() }
                    if (left ? before : after)[i] < 0 { continue }
                    let art = SpotRoom.grid(i,(left ? before : after)[i]), columns = CGFloat(art[0].count), rows = CGFloat(art.count)
                    let u = max(1,floor(min((b.width-2*d)/columns,(b.height-4*d)/rows)))
                    Sprites.drawSwatch(art,left:floor(b.minX+(b.width-columns*u)/2),top:floor(b.maxY-2*d-rows*u),scale:u)
                }
            }
            return error.isEmpty ? "\(time)초  ·  발견 \(found.count)/\(count)" : error
        }
        // 펫 카페: a pet orders at the counter, what I pick stacks on the tray, and the finished order goes to it as the next one comes (Windows: the same).
        let done = served/group, customer = min(done,count-1), w = size.width
        if served > shown { if served%group == 0 { servedAt = t }; shown = served }
        let H = (size.height-46)/2, s = H*0.56, icon = H*0.25, counter = 46+H*0.82, at = w*0.2
        let since = t-servedAt, leave = CGFloat(max(0,(since-Self.serveTime)/Self.transit))
        let handing = done > 0 && since < Self.serveTime+Self.transit, carrying = handing && since < Self.serveTime
        func guest(_ n: Int) -> Animal { let k = (n*5+2)%AnimalArt.kinds.count; var a = Animal(); a.kind = k; a.design = n%max(1,AnimalArt.kinds[k].designs.count-1); return a }
        func pet(_ n: Int,_ x: CGFloat,_ mood: String) { AnimalPortrait.draw(guest(n),mood:mood,t:t,since:99,box:NSRect(x:x-s/2,y:counter-s*0.92,width:s,height:s),bowlOut:false,twinkle:false) }
        if handing && leave < 0.5 { pet(done-1,at-leave*2*w*0.4,"happy") }
        else if done < count { pet(customer,at-(handing ? 1-(leave-0.5)*2 : 0)*w*0.4,"idle") }
        Sprites.color(0xC9985F).setFill(); NSRect(x:0,y:counter,width:w,height:H*0.1).fill()
        Sprites.color(0x7A4E36).setFill(); NSRect(x:0,y:counter+H*0.1,width:w,height:max(2,H*0.03)).fill()
        if done < count && !(handing && leave < 1) { // the order bubble: the whole drink and dessert, ticked as they go on the tray
            let bubble = NSRect(x:at+s*0.5,y:46+H*0.08,width:CGFloat(group)*icon+icon*0.5,height:icon*1.35)
            PixelTheme.frame(bubble,fill:.white)
            for j in 0..<group {
                let spot = NSRect(x:bubble.minX+icon*0.25+CGFloat(j)*icon,y:bubble.minY+icon*0.17,width:icon,height:icon)
                AnimalPortrait.drawIcon("treat",order[customer*group+j],box:spot.insetBy(dx:icon*0.08,dy:icon*0.08))
                if customer*group+j < served {
                    let tick = NSBezierPath(); tick.move(to:NSPoint(x:spot.minX+icon*0.2,y:spot.maxY-icon*0.45)); tick.line(to:NSPoint(x:spot.minX+icon*0.42,y:spot.maxY-icon*0.22)); tick.line(to:NSPoint(x:spot.maxX-icon*0.12,y:spot.minY+icon*0.2))
                    Sprites.color(0x2EA85C).setStroke(); tick.lineWidth = max(2,icon/9); tick.stroke()
                }
            }
        }
        // The tray: the cup first, then each thing piled on; a finished one slides over to the pet.
        let from = carrying ? (done-1)*group : done*group, upto = carrying ? done*group : served
        let tray = w*0.68-(carrying ? CGFloat(since/Self.serveTime)*(w*0.68-at-s*0.4) : 0)
        Sprites.color(0xF4E9D8).setFill(); NSBezierPath(ovalIn:NSRect(x:tray-icon*1.2,y:counter-icon*0.22,width:icon*2.4,height:icon*0.5)).fill()
        for k in from..<max(from,upto) {
            let n = k-from, x = tray-icon*(n == 0 ? 1 : 0.1)+(n > 1 ? CGFloat(n%2)*icon*0.2 : 0), y = counter-icon*(n <= 1 ? 1 : 0.55+0.55*CGFloat(n))
            AnimalPortrait.drawIcon("treat",order[k],box:NSRect(x:x,y:y,width:icon*1.1,height:icon*1.1))
        }
        for i in 0..<8 {
            let b = tile(i,size)
            PixelTheme.frame(b.insetBy(dx:2,dy:2),fill:PixelTheme.cream)
            AnimalPortrait.drawIcon("treat",menu[i],box:b.insetBy(dx:b.width/8,dy:b.width/8))
        }
        return error.isEmpty ? "\(time)초  ·  주문 \(done)/\(count)" : error
    }
}

struct JumpObstacle {
    let at: Double, shape: Int, travel: Double
    var width: Double { shape == 2 ? 0.138 : 0.064 }
    var height: Double { shape == 1 ? 0.245 : 0.18 }
    var overlap: Double { travel * (0.088 + width) / 1.6 }
    static func travelAt(_ n: Int) -> Double { [1.2,1.05,0.9,0.8][min(3,n)] }
    static func course<R: RandomNumberGenerator>(_ n: Int,_ random: inout R) -> [JumpObstacle] {
        let travel = travelAt(n)
        var at = 2.0, result = [JumpObstacle]()
        let pattern = n < 4 ? 0 : Int.random(in:1...3,using:&random)
        for i in 0..<min(14,8+2*n) {
            let shape: Int
            if i < 2 { shape = 0 }
            else if i%4 == 2 { shape = 1 }
            else if n >= 1 && i%4 == 3 { shape = 2 }
            else { shape = Int.random(in:0..<(n >= 2 ? 3 : 1),using:&random) }
            result.append(JumpObstacle(at:at,shape:shape,travel:travel))
            var gap = n >= 2 && i%4 == 2 ? 0.13 : 0.28 + Double.random(in:0..<(n >= 2 ? 0.55 : 0.32),using:&random)
            if pattern > 0 {
                let quick = pattern == 1 ? [0,1].contains(i%5) : pattern == 2 ? [0,3,4].contains(i%6) : [1,2,5].contains(i%7)
                gap = quick ? Double.random(in:0.115..<0.160,using:&random) : Double.random(in:0.32..<0.77,using:&random)
            }
            at += 0.60*travel+gap
        }
        return result
    }
    static func draw(_ obstacles: [JumpObstacle],_ skin: Int,_ animal: Animal,_ size: NSSize,_ time: Double,_ lift: Double,_ landed: Double,_ bump: Bool) {
        let w = size.width, h = size.height, floor = h*0.83, side = min(w*0.16,h*0.31), u = max(2,(w/165).rounded(.down))
        ArcadeArt.paint("run\(skin)",NSRect(origin:.zero,size:size))
        let travel = obstacles.first?.travel ?? 1
        for j in 0..<14 {
            let x = w*(2+CGFloat(j)/14-CGFloat((time*0.8/travel).truncatingRemainder(dividingBy:1)))
            (skin == 2 ? Sprites.color(0xC4E4F3) : .white).setFill()
            NSRect(x:x.truncatingRemainder(dividingBy:w),y:floor+2*u,width:2*u,height:u).fill()
        }
        PixelTheme.ink.withAlphaComponent(0.21).setFill()
        NSBezierPath(ovalIn:NSRect(x:w*0.16,y:floor,width:w*0.12,height:7)).fill()
        let phase = landed/(travel*0.6)+1, dust = landed/0.16, landing = dust >= 0 && dust < 1
        if landing || bump {
            for sign in [-1.0,1.0] {
                let x = w*CGFloat(0.22+sign*(bump ? 0.065 : 0.05+0.05*dust))
                let y = floor-(bump ? side*0.66 : u*CGFloat(1+sin(dust*Double.pi)*3))
                (bump ? NSColor.systemRed : .white).setFill()
                NSRect(x:x-u,y:y,width:3*u,height:u).fill()
                if bump { NSRect(x:x,y:y-u,width:u,height:3*u).fill() }
            }
        }
        let stretch: CGFloat
        if bump { stretch = 0.8 }
        else if landing { stretch = 0.84+0.16*CGFloat(dust) }
        else { stretch = phase < 0.35 ? 1.1 : phase < 0.65 ? 0.96 : phase < 1 ? 1.06 : 1 }
        let wide = side*(2-stretch), tall = side*stretch
        let petBox = NSRect(x:w*0.22-wide/2,y:floor-tall-CGFloat(lift)*h,width:wide,height:tall)
        AnimalPortrait.draw(animal,mood:bump ? "sad" : phase < 1 || landing ? "happy" : "idle",t:time,since:99,box:petBox,bowlOut:false,twinkle:false)
        var small = 0
        for o in obstacles {
            var key = ["short","tall","wide"][o.shape]+String(skin)
            if o.shape == 0 && skin == 0 { key = ["short0","glue","holder"][small%3]; small += 1 }
            let center = w*CGFloat(0.22+(o.at-time)*0.8/travel)
            if center < -w*0.08 || center > w*1.08 { continue }
            let bw = w*CGFloat(o.width), bh = h*CGFloat(o.height)
            ArcadeArt.paint(key,NSRect(x:center-bw/2,y:floor-bh,width:bw,height:bh))
        }
    }
}
