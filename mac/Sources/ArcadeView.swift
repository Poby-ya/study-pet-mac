import AppKit

extension ArcadeRound {
    /// What is in my own classroom now.
    static var mine: Customization? { NSApp.windows.compactMap { $0 as? PetWindow }.first?.look.customization }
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
            for i in 0..<25 {
                let box = tile(i,size), s = box.width, c = box.midX, y = box.midY, d = max(2,floor(s/7))
                let on = trail.contains(i)
                PixelTheme.frame(box.insetBy(dx:1,dy:1),fill:on ? Sprites.color(0xb4debc) : PixelTheme.cream)
                (on ? PetText.board : AnimalGame.tileOff).setFill()
                if cells[i]&1 != 0 { NSRect(x:c-d,y:box.minY,width:2*d,height:y-box.minY+d).fill() }
                if cells[i]&2 != 0 { NSRect(x:c-d,y:y-d,width:box.maxX-c+d,height:2*d).fill() }
                if cells[i]&4 != 0 { NSRect(x:c-d,y:y-d,width:2*d,height:box.maxY-y+d).fill() }
                if cells[i]&8 != 0 { NSRect(x:box.minX,y:y-d,width:c-box.minX+d,height:2*d).fill() }
                if i == 0 {
                    AnimalPortrait.draw(animal,mood:"happy",t:0,since:99,box:box.insetBy(dx:s/10,dy:s/10),bowlOut:false,twinkle:false)
                } else if i == 24 { AnimalPortrait.drawIcon("house",1,box:box.insetBy(dx:s/9,dy:s/9)) }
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
            return "\(moves)회 회전" + (count > 0 ? "  ·  경유지 \(stops.intersection(trail).count)/\(count)" : "") + (region >= 0 ? "  ·  \(wins+1)/12" : "")
        }
        if kind == "spot" {
            // My own wall colour, with the things of the room on three shelves.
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
                    let art = SpotShelf.grid(i,(left ? before : after)[i]), columns = CGFloat(art[0].count), rows = CGFloat(art.count)
                    let u = max(1,floor(min((b.width-2*d)/columns,(b.height-4*d)/rows)))
                    Sprites.drawSwatch(art,left:floor(b.minX+(b.width-columns*u)/2),top:floor(b.maxY-2*d-rows*u),scale:u)
                }
            }
            return error.isEmpty ? "\(time)초  ·  발견 \(found.count)/\(count)" : error
        }
        let group = wins >= 2 ? 3 : 2
        let side = min((size.height-46)/3,size.width/CGFloat(group+2))
        let first = served == order.count ? served-group : served/group*group
        for j in 0..<group {
            let x = (size.width-side*CGFloat(group))/2 + side*CGFloat(j)
            let box = NSRect(x:x,y:46+(size.height-46)/4-side/2,width:side,height:side)
            PixelTheme.frame(box,fill:first+j < served ? Sprites.color(0xb4debc) : first+j == served ? PixelTheme.yellow : .white)
            AnimalPortrait.drawIcon("treat",order[first+j],box:box.insetBy(dx:side/8,dy:side/8))
        }
        for i in 0..<8 {
            let b = tile(i,size)
            PixelTheme.frame(b.insetBy(dx:2,dy:2),fill:PixelTheme.cream)
            AnimalPortrait.drawIcon("treat",menu[i],box:b.insetBy(dx:b.width/8,dy:b.width/8))
        }
        return error.isEmpty ? "\(time)초  ·  주문 \(served/group)/\(count)" : error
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
        for i in 0..<min(14,8+2*n) {
            let shape: Int
            if i < 2 { shape = 0 }
            else if i%4 == 2 { shape = 1 }
            else if n >= 1 && i%4 == 3 { shape = 2 }
            else { shape = Int.random(in:0..<(n >= 2 ? 3 : 1),using:&random) }
            result.append(JumpObstacle(at:at,shape:shape,travel:travel))
            let gap = n >= 2 && i%4 == 2 ? 0.13 : 0.28 + Double.random(in:0..<(n >= 2 ? 0.55 : 0.32),using:&random)
            at += 0.60*travel+gap
        }
        return result
    }
    static func draw(_ obstacles: [JumpObstacle],_ skin: Int,_ animal: Animal,_ size: NSSize,_ time: Double,_ lift: Double,_ landed: Double) {
        let w = size.width, h = size.height, floor = h*0.83, side = min(w*0.16,h*0.31), u = max(2,(w/165).rounded(.down))
        let colors = [[0xffefce,0xd89558,0x9f5838,0xfffbed,0xe89c43],
                      [0xffe4e9,0xd9828c,0x99ba80,0xfdf2ec,0xe88d99],
                      [0x253254,0x3b4a86,0x879bdd,0xffee96,0x9e8adc],
                      [0xd4f2ef,0x59beba,0x437c91,0xffffff,0x46adb7]][skin].map { Sprites.color($0) }
        func paint(_ n: Int,_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) {
            colors[n].setFill(); NSRect(x:x,y:y,width:w,height:h).fill()
        }
        paint(0,0,0,w,h)
        paint(1,0,floor,w,h-floor); paint(2,0,floor,w,u); paint(2,0,floor+u*5,w,u)
        let travel = obstacles.first?.travel ?? 1
        for j in 0..<16 {
            let base = w*2 + CGFloat(j)*w/14
            let x = (base-CGFloat((time*0.07).truncatingRemainder(dividingBy:1))*w).truncatingRemainder(dividingBy:w)
            let y = h*(0.18+CGFloat(j*7%11)*0.041)
            paint(3,x-u,y,3*u,u)
            if skin != 0 { paint(3,x,y-u,u,3*u) }
            let tick = (base-CGFloat((time*0.8/travel).truncatingRemainder(dividingBy:1))*w).truncatingRemainder(dividingBy:w)
            paint(3,tick,floor+2*u,u,u*(j%4 == 0 ? 3 : 2))
        }
        PixelTheme.ink.withAlphaComponent(0.21).setFill()
        NSBezierPath(ovalIn:NSRect(x:w*0.16,y:floor,width:w*0.12,height:7)).fill()
        let dust = landed/0.19
        if dust >= 0 && dust < 1 {
            for sign in [-1.0,1.0] {
                let x = w*CGFloat(0.22+sign*(0.05+0.05*dust)), y = floor-u*CGFloat(1+sin(dust*Double.pi)*3)
                paint(3,x,y,u*2,u)
            }
        }
        let petBox = NSRect(x:w*0.22-side/2,y:floor-side-CGFloat(lift)*h,width:side,height:side)
        AnimalPortrait.draw(animal,mood:lift > 0 ? "happy" : "idle",t:time,since:99,box:petBox,bowlOut:false,twinkle:false)
        for o in obstacles {
            let center = w*CGFloat(0.22+(o.at-time)*0.8/travel)
            if center < -w*0.08 || center > w*1.08 { continue }
            let bw = w*CGFloat(o.width), bh = h*CGFloat(o.height), x = center-bw/2, y = floor-bh
            let b = NSRect(x:x,y:y,width:bw,height:bh)
            if o.shape == 1 {
                for j in 0..<4 {
                    let top = y+CGFloat(j)*bh/4
                    PixelTheme.frame(NSRect(x:x,y:top,width:bw,height:bh/4),fill:colors[j%2 == 0 ? 4 : 2])
                    paint(3,x+u*CGFloat(1+j%2),top+bh/12,bw-3*u,max(1,bh/12))
                }
            } else {
                PixelTheme.frame(b,fill:colors[4])
                if o.shape == 2 {
                    paint(2,x+u,y+bh/3,bw-2*u,u); paint(3,b.maxX-4*u,y+bh/3,2*u,2*u)
                } else {
                    paint(3,x+bw/3,y+u,bw/3,bh/3); paint(2,x+u,b.maxY-3*u,2*u,u)
                }
                if skin != 0 { AnimalPortrait.drawIcon("treat",[1,5,12,6][skin],box:b.insetBy(dx:u*2,dy:u*2)) }
            }
        }
    }
}
