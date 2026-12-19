import AppKit

extension ArcadeRound {
    func tile(_ i: Int,_ size: NSSize) -> NSRect {
        let top: CGFloat = 46, h = size.height - top, w = size.width
        func grid(_ columns: Int,_ unit: CGFloat,_ x: CGFloat,_ y: CGFloat) -> NSRect {
            NSRect(x:x + CGFloat(i%columns)*unit, y:y + CGFloat(i/columns)*unit, width:unit, height:unit)
        }
        if kind == "cafe" {
            let s = floor(max(1,min((w-20)/4,h/4)))
            return grid(4,s,(w-4*s)/2,size.height-s-9)
        }
        let u = floor(max(1,min((w-12)/5,(h-20)/5))) // the wooden frame is 6 wider on each side
        return grid(5,u,(w-5*u)/2,top+(h-5*u)/2)
    }
    func draw(_ size: NSSize,_ animal: Animal,_ t: Double,_ wins: Int,_ region: Int) -> String {
        let time = max(0,seconds-Int(t))
        if kind == "delivery" {
            // Each special region paves its own road and ends at its own mailbox; a finished road is walked, parcel and all.
            let theme = region+1, walked = deliveryAt >= 0 ? min(1,(t-deliveryAt)/walk) : -1
            let board = tile(0,size).union(tile(24,size)).insetBy(dx:-6,dy:-6)
            PixelTheme.frame(board,fill:Sprites.color(0xDFC195))
            for i in 0..<25 {
                let box = tile(i,size), s = box.width, c = box.midX, y = box.midY, d = max(2,floor(s/7)), curb = max(1,floor(d/4))
                let on = trail.contains(i)
                PixelTheme.frame(box.insetBy(dx:1,dy:1),fill:on ? Sprites.color(ArcadeArt.paving[theme]) : PixelTheme.cream)
                let dc = d + curb, dd = max(1,floor(d/3))
                let edgeCol = on ? Sprites.color(0x224839) : Sprites.color(0x5A697E)
                let roadCol = on ? Sprites.color(0x3A8564) : Sprites.color(0x889FB8)
                let dashCol = on ? Sprites.color(0xFFEE99) : NSColor.white.withAlphaComponent(0.55)
                edgeCol.setFill()
                if cells[i]&1 != 0 { NSRect(x:c-dc,y:box.minY,width:2*dc,height:y-box.minY+dc).fill() }
                if cells[i]&2 != 0 { NSRect(x:c-dc,y:y-dc,width:box.maxX-c+dc,height:2*dc).fill() }
                if cells[i]&4 != 0 { NSRect(x:c-dc,y:y-dc,width:2*dc,height:box.maxY-y+dc).fill() }
                if cells[i]&8 != 0 { NSRect(x:box.minX,y:y-dc,width:c-box.minX+dc,height:2*dc).fill() }
                roadCol.setFill()
                if cells[i]&1 != 0 { NSRect(x:c-d,y:box.minY,width:2*d,height:y-box.minY+d).fill() }
                if cells[i]&2 != 0 { NSRect(x:c-d,y:y-d,width:box.maxX-c+d,height:2*d).fill() }
                if cells[i]&4 != 0 { NSRect(x:c-d,y:y-d,width:2*d,height:box.maxY-y+d).fill() }
                if cells[i]&8 != 0 { NSRect(x:box.minX,y:y-d,width:c-box.minX+d,height:2*d).fill() }
                dashCol.setFill()
                if cells[i]&1 != 0 { NSRect(x:c-dd,y:box.minY+2,width:2*dd,height:max(2,y-box.minY-2)).fill(using:.sourceOver) }
                if cells[i]&2 != 0 { NSRect(x:c,y:y-dd,width:max(2,box.maxX-c-2),height:2*dd).fill(using:.sourceOver) }
                if cells[i]&4 != 0 { NSRect(x:c-dd,y:y,width:2*dd,height:max(2,box.maxY-y-2)).fill(using:.sourceOver) }
                if cells[i]&8 != 0 { NSRect(x:box.minX+2,y:y-dd,width:max(2,c-box.minX-2),height:2*dd).fill(using:.sourceOver) }
                if i == 0 && walked < 0 {
                    AnimalPortrait.draw(animal,mood:"happy",t:0,since:99,box:box.insetBy(dx:s/10,dy:s/10),bowlOut:false,twinkle:false)
                } else if i == 24 { ArcadeArt.paint("mail\(theme)",box.insetBy(dx:s/9,dy:s/9)) }
                else if stops.contains(i) {
                    let dot = NSBezierPath(ovalIn:NSRect(x:c-d-1,y:y-d-1,width:2*d+2,height:2*d+2))
                    Sprites.color(0xFFD14A).setFill(); dot.fill()
                    PixelTheme.ink.setStroke(); dot.lineWidth = 2; dot.stroke()
                    NSColor.white.setFill(); NSBezierPath(ovalIn:NSRect(x:c-d/2,y:y-d/2,width:max(2,d/2),height:max(2,d/2))).fill()
                } else if oneWay[i] > 0 {
                    let dx: CGFloat = oneWay[i] == 2 ? 1 : oneWay[i] == 8 ? -1 : 0
                    let dy: CGFloat = oneWay[i] == 4 ? 1 : oneWay[i] == 1 ? -1 : 0
                    let arrow = NSBezierPath()
                    arrow.move(to:NSPoint(x:c+dx*d,y:y+dy*d))
                    arrow.line(to:NSPoint(x:c-(dx+dy)*d,y:y+(dx-dy)*d))
                    arrow.line(to:NSPoint(x:c+(dy-dx)*d,y:y-(dx+dy)*d))
                    arrow.close(); NSColor.white.setFill(); arrow.fill()
                    PixelTheme.ink.setStroke(); arrow.lineWidth = 2; arrow.lineJoinStyle = .round; arrow.stroke()
                }
            }
            if walked >= 0 && route.count > 1 {
                let along = walked*Double(route.count-1), k = min(route.count-2,Int(along)), f = CGFloat(along-Double(k))
                let a = tile(route[k],size), z = tile(route[k+1],size), s = a.width*0.8
                let x = a.midX+(z.minX-a.minX)*f, y = a.midY+(z.minY-a.minY)*f-s*0.08*CGFloat(abs(sin(along*Double.pi)))
                AnimalPortrait.draw(animal,mood:"happy",t:t,since:99,box:NSRect(x:x-s/2,y:y-s/2,width:s,height:s),bowlOut:false,twinkle:false)
                ArcadeArt.paint("parcel",NSRect(x:x+s*0.12,y:y-s*0.1,width:s*0.36,height:s*0.36))
            }
            if !error.isEmpty { return error }
            let clock = deliveryAt >= 0 ? "배달 중" : (time <= 10 ? "서둘러요! " : "") + "\(time)초"
            return clock + " · \(moves)회 회전" + (count > 0 ? "  ·  경유지 \(stops.intersection(trail).count)/\(count)" : "") + (region >= 0 ? "  ·  \(wins+1)/12" : "")
        }
        return drawCafe(size,t)
    }

    private func arrow(_ direction:Int,_ box:NSRect,_ color:NSColor) {
        let path = NSBezierPath(), unit = max(1,floor(box.width/15))
        let points = [(-5,-2),(0,-2),(0,-5),(5,0),(0,5),(0,2),(-5,2)]
        for (i,p) in points.enumerated() {
            let (x,y) = p
            let d = [(-x,y),(y,-x),(y,x),(x,y)][direction]
            let point = NSPoint(x:box.midX+CGFloat(d.0)*unit,y:box.midY+CGFloat(d.1)*unit)
            if i == 0 { path.move(to:point) } else { path.line(to:point) }
        }
        path.close(); color.setFill(); path.fill()
    }
    private func drawCafe(_ size:NSSize,_ t:Double) -> String {
        let w = size.width, h = size.height-46, y = 46+h*0.37
        let tones = [0xC35545,0x268470,0x4474AB,0x8557A0].map { Sprites.color($0) }
        let client = min(orders,count-1), slide = CGFloat(max(0,1-(t-servedAt)/0.20))
        func guest(_ n:Int,_ x:CGFloat,_ mood:String) {
            let k = (n*5+2)%AnimalArt.kinds.count
            var a = Animal(); a.kind = k; a.design = n%max(1,AnimalArt.kinds[k].designs.count-1)
            let side = min(w*0.23,h*0.35)
            let b = NSRect(x:x-side/2,y:y-side*0.94,width:side,height:side)
            AnimalPortrait.draw(a,mood:mood,t:t,since:99,box:b,bowlOut:false,twinkle:false)
        }
        // Scalloped striped cafe awning + cozy menu board on back wall
        let stripe = w/14, awH: CGFloat = 18
        PixelTheme.ink.withAlphaComponent(0.16).setFill()
        NSRect(x:0,y:46+awH+2,width:w,height:5).fill(using:.sourceOver)
        for i in 0..<15 {
            let sx = CGFloat(i)*stripe
            Sprites.color(i%2 == 0 ? 0xD96C52 : 0xFFF7E8).setFill()
            NSRect(x:sx,y:46,width:stripe+1,height:awH-4).fill()
            let cap = NSBezierPath(ovalIn:NSRect(x:sx,y:46+awH-10,width:stripe,height:12))
            cap.fill()
            PixelTheme.ink.setStroke(); cap.lineWidth = 1.5; cap.stroke()
        }
        let menu = NSRect(x:w*0.55,y:46+awH+10,width:w*0.32,height:max(34,y-46-awH-24))
        PixelTheme.frame(menu,fill:Sprites.color(0x3B5C4F))
        let title = PetText.starred("PET CAFE",font:PixelTheme.smallFont(),color:Sprites.color(0xFFE8A8))
        title.draw(at:NSPoint(x:menu.midX-title.size().width/2,y:menu.minY+4))
        NSColor.white.withAlphaComponent(0.55).setFill()
        for k in 0..<2 { NSRect(x:menu.minX+10,y:menu.minY+CGFloat(22+k*7),width:menu.width-CGFloat(20+k*14),height:2).fill(using:.sourceOver) }
        if slide>0 && orders>0 { guest(orders-1,w*(0.48*slide-0.24),"happy") }
        if orders<count { guest(client,w*(0.24+0.32*slide),ready ? "happy":"idle") }
        // Detailed wooden cafe counter with highlight lip & dark rim
        PixelTheme.ink.setFill(); NSRect(x:0,y:y-2,width:w,height:18).fill()
        Sprites.color(0xCF9163).setFill(); NSRect(x:0,y:y,width:w,height:4).fill()
        Sprites.color(0xA76940).setFill(); NSRect(x:0,y:y+4,width:w,height:10).fill()
        let icon = min(h/8,w/11)
        func tray(_ n:Int,_ pieces:Int,_ x:CGFloat) {
            PixelTheme.ink.withAlphaComponent(0.18).setFill()
            NSBezierPath(ovalIn:NSRect(x:x-1.7*icon,y:y-icon*0.24,width:3.4*icon,height:0.52*icon)).fill()
            let outer = NSBezierPath(ovalIn:NSRect(x:x-1.65*icon,y:y-icon*0.38,width:3.3*icon,height:0.56*icon))
            Sprites.color(0xFFFDF5).setFill(); outer.fill()
            Sprites.color(0xEADCC6).setFill()
            NSBezierPath(ovalIn:NSRect(x:x-1.25*icon,y:y-icon*0.28,width:2.5*icon,height:0.36*icon)).fill()
            PixelTheme.ink.setStroke(); outer.lineWidth = 2; outer.stroke()
            for i in 0..<pieces {
                let food = i == 0 ? (n%2 == 0 ? 6:12) : [1,5,8,9,10,11][(i+n)%6]
                let xx = x+(CGFloat(i%3)-1.5)*icon, yy = y-icon*(1.05+0.78*CGFloat(i/3))
                AnimalPortrait.drawIcon("treat",food,box:NSRect(x:xx,y:yy,width:icon,height:icon))
            }
        }
        if slide>0 { tray(orders-1,group,w*(0.23+0.46*slide)) }
        if orders<count { tray(client,progress,w*0.69) }
        let slot = min(h*0.17,(w-60)/CGFloat(group)), gap = group>3 ? slot/4 : 0
        let left = (w-CGFloat(group)*slot-gap)/2, miss = t-missAt<0.4
        for j in 0..<group {
            let x = left + CGFloat(j)*slot + (j>=3 ? gap:0)
            let b = NSRect(x:x,y:46+h*0.46,width:slot,height:slot).insetBy(dx:2,dy:2)
            let ok = j<progress || orders == count, next = j == progress && !ok, flip = !ok && reversed.contains(client*group+j)
            let d = order[client*group+j]
            let active = miss ? Sprites.color(0xEE6A55) : PixelTheme.yellow
            // A black arrow is pressed the other way (purple is already the → key); the next one still shows by its yellow (or red) rim.
            PixelTheme.frame(b,fill:ok ? Sprites.color(0x5DB070) : flip ? Sprites.color(0x332B36) : next ? active : PixelTheme.cream)
            NSColor.white.withAlphaComponent(next ? 0.45 : 0.25).setFill()
            NSRect(x:b.minX+3,y:b.minY+3,width:b.width-6,height:4).fill(using:.sourceOver)
            if flip && next { active.setStroke(); let rim = NSBezierPath(rect:b.insetBy(dx:4,dy:4)); rim.lineWidth = 4; rim.stroke() }
            arrow(d,b,ok || flip ? .white : next ? PixelTheme.ink : tones[d])
        }
        if ready || orders == count {
            let area = tile(0,size).union(tile(3,size))
            PixelTheme.frame(area,fill:PixelTheme.yellow)
            NSColor.white.withAlphaComponent(0.45).setFill()
            NSRect(x:area.minX+4,y:area.minY+4,width:area.width-8,height:5).fill(using:.sourceOver)
            let line = PetText.starred(ready ? "클릭 / 스페이스로 전달!" : "모두 전달했어요!",font:PixelTheme.font(16),color:PixelTheme.ink)
            line.draw(at:NSPoint(x:area.midX-line.size().width/2,y:area.midY-line.size().height/2))
        } else {
            for i in 0..<4 {
                var b = tile(i,size).insetBy(dx:4,dy:4)
                let tapped = i == lastTap && t-tapAt < 0.14
                if tapped { b.origin.y += 3 }
                PixelTheme.frame(b,fill:tapped ? PixelTheme.yellow:tones[i])
                NSColor.white.withAlphaComponent(tapped ? 0.5 : 0.3).setFill()
                NSRect(x:b.minX+4,y:b.minY+4,width:b.width-8,height:5).fill(using:.sourceOver)
                PixelTheme.ink.withAlphaComponent(0.24).setFill()
                NSRect(x:b.minX+4,y:b.maxY-9,width:b.width-8,height:5).fill(using:.sourceOver)
                arrow(i,b,tapped ? PixelTheme.ink:.white)
            }
        }
        let sec = max(0,seconds-penalty-Int(t))
        return error.isEmpty ? "\(sec)초  ·  주문 \(orders)/\(count)  ·  " + (miss ? "실수 −1초 · 처음부터" : "연속 \(streak)회") : error
    }
}

struct JumpObstacle {
    let at: Double, shape: Int, travel: Double, switchX: Double
    var slow: Bool { shape == 4 }
    var switchAt: Double { at-(switchX-0.22)*travel/0.8 }
    func x(_ t: Double) -> Double {
        if switchX > 0 && t < switchAt { return switchX+(switchAt-t)*(slow ? 1 : 0.8/1.4) }
        return 0.22+(at-t)*0.8/travel
    }
    func cue(_ t: Double) -> String {
        guard switchX > 0, t >= switchAt-1, t < at-0.16 else { return "" }
        return slow ? (t < switchAt ? "감속 예고" : "느리게") : (t < switchAt ? "가속 예고" : "빠르게")
    }
    var width: Double { shape == 3 ? 0.19 : slow ? 0.085 : shape == 2 ? 0.138 : 0.064 }
    var height: Double { shape == 1 ? 0.245 : 0.18 }
    var contactHeight: Double { height - 0.014 }
    var overlap: Double { travel * (0.064 + width - 0.010) / 1.6 }
    static func travelAt(_ n: Int) -> Double { [1.0,0.88,0.8,0.8][min(3,n)] }
    static func course<R: RandomNumberGenerator>(_ n: Int,_ random: inout R) -> [JumpObstacle] {
        let travel = travelAt(n)
        var at = 2.0, result = [JumpObstacle]()
        let count = min(14,10+2*n) + [20,30,55,70].filter { n >= $0 }.count
        let stage = min(n,99)
        var burst = 0
        let changes = n < 2 ? 0 : n < 4 ? 1 : n < 8 ? 2 : n < 15 ? 3 : 4+(stage-15)/22+(stage == 99 ? 1 : 0)
        var brakes = Set<Int>()
        for k in 0..<changes {
            let start = 1+(count-3)*k/changes, end = 1+(count-3)*(k+1)/changes
            brakes.insert(Int.random(in:(start+1)..<max(start+2,end),using:&random))
        }
        for i in 0..<count {
            var shape: Int
            if i < 2 { shape = 0 }
            else if i%4 == 2 { shape = 1 }
            else if n >= 1 && i%4 == 3 { shape = 2 }
            else { shape = Int.random(in:0..<(n >= 2 ? 3 : 1),using:&random) }
            let slow = brakes.contains(i), fast = n >= 3 && brakes.contains(i-1)
            if n >= 4 && i < 2 { shape = Int.random(in:0..<3,using:&random) }
            if n >= 1 && (i == 0 || Double.random(in:0..<1,using:&random) < 0.12+0.004*Double(stage)) { shape = 3 }
            if slow { shape = 4 }
            let turn = slow || fast ? Double.random(in:0.71..<0.84,using:&random) : 0
            result.append(JumpObstacle(at:at,shape:shape,travel:slow ? 1.4 : travel,switchX:turn))
            var gap: Double
            if n == 0 {
                gap = i%4 == 2 ? 0.15 : Double.random(in:0.23..<0.58,using:&random)
            } else {
                if i == 0 { burst = Int.random(in:1..<4,using:&random) }
                if burst > 0 {
                    gap = 0.115+Double.random(in:0..<(0.17-0.0013*Double(stage)),using:&random)
                    burst -= 1
                } else {
                    gap = 0.32+Double.random(in:0..<(0.48-0.002*Double(stage)),using:&random)
                    burst = Int.random(in:1..<(4+stage/33),using:&random)
                }
                if brakes.contains(i+1) { gap = max(gap,0.30) }
            }
            at += 0.60*travel+gap
        }
        return result
    }
    static func draw(_ obstacles: [JumpObstacle],_ skin: Int,_ animal: Animal,_ size: NSSize,_ time: Double,_ lift: Double,_ landed: Double,_ impact: Int?) {
        let bump = impact != nil
        let w = size.width, h = size.height, floor = h*0.83, side = min(w*0.16,h*0.31), u = max(2,(w/165).rounded(.down))
        ArcadeArt.paint("run\(skin)",NSRect(origin:.zero,size:size))
        let travel = obstacles.first?.travel ?? 1
        for j in 0..<14 {
            let x = w*(2+CGFloat(j)/14-CGFloat((time*0.8/travel).truncatingRemainder(dividingBy:1)))
            (skin == 2 ? Sprites.color(0xC4E4F3) : .white).setFill()
            NSRect(x:x.truncatingRemainder(dividingBy:w),y:floor+2*u,width:2*u,height:u).fill()
        }
        let shScale = max(0.45, 1.0 - CGFloat(lift) * 1.4)
        PixelTheme.ink.withAlphaComponent(0.24 * shScale).setFill()
        NSBezierPath(ovalIn:NSRect(x:w*0.22-w*0.06*shScale,y:floor,width:w*0.12*shScale,height:7)).fill()
        let phase = landed/(travel*0.6)+1, dust = landed/0.16, landing = dust >= 0 && dust < 1
        if landing && !bump {
            for sign in [-1.0,1.0] {
                let x = w*CGFloat(0.22+sign*(0.05+0.05*dust))
                let y = floor-u*CGFloat(1+sin(dust*Double.pi)*3)
                NSColor.white.setFill()
                NSRect(x:x-u,y:y,width:3*u,height:u).fill()
            }
        }
        let stretch: CGFloat
        if landing { stretch = 1 - 0.16 * CGFloat(sin(dust * Double.pi)) }
        else { stretch = phase < 1 ? 1 + 0.09 * CGFloat(sin(phase * 3 * Double.pi)) : 1 }
        let wide = side*(2-stretch), tall = side*stretch
        let petBox = NSRect(x:w*0.22-wide/2,y:floor-tall-CGFloat(lift)*h,width:wide,height:tall)
        AnimalPortrait.draw(animal,mood:bump ? "sad" : phase < 1 || landing ? "happy" : "idle",t:time,since:99,box:petBox,bowlOut:false,twinkle:false)
        var small = 0
        for (index,o) in obstacles.enumerated() {
            var key = ["short","tall","wide","wide","short"][o.shape]+String(skin)
            if o.shape == 0 && skin == 0 { key = ["short0","glue","holder"][small%3]; small += 1 }
            let center = w*CGFloat(o.x(time))
            if center < -w*0.10 || center > w*1.10 { continue }
            let bw = w*CGFloat(o.width), bh = h*CGFloat(o.height)
            let box = NSRect(x:center-bw/2,y:floor-bh,width:bw,height:bh)
            ArcadeArt.paint(key,box)
            if o.switchX > 0 && time < o.at-0.16 {
                let badge = NSRect(x:center-12,y:box.minY-24-u,width:24,height:24)
                PixelTheme.frame(badge,fill:Sprites.color(o.slow ? 0x87CEFA : 0xF4A460))
                let label = PetText.starred(o.slow ? "↓" : "↑",font:PixelTheme.font(14),color:PixelTheme.ink)
                label.draw(at:CGPoint(x:center-label.size().width/2,y:badge.midY-label.size().height/2))
            }
            if index == impact {
                let x = min(box.maxX-w*0.005,max(box.minX+w*0.005,w*0.22))
                let y = floor-CGFloat(lift)*h
                let outline = NSBezierPath(rect:box)
                outline.appendOval(in:NSRect(x:x-2*u,y:y-2*u,width:4*u,height:4*u))
                outline.lineWidth = max(2,u*0.65); Sprites.color(0xB22222).setStroke(); outline.stroke()
                let mark = NSBezierPath(ovalIn:NSRect(x:x-1.45*u,y:y-1.45*u,width:2.9*u,height:2.9*u))
                mark.lineWidth = max(2,u*0.55); PixelTheme.yellow.setStroke(); mark.stroke()
            }
        }
    }
}
