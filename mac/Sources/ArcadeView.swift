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
        let stripe = w/18
        for i in 0..<18 {
            Sprites.color(i%2 == 0 ? 0xD77759 : 0xFFFFF0).setFill()
            NSRect(x:CGFloat(i)*stripe,y:46,width:stripe,height:9).fill()
        }
        if slide>0 && orders>0 { guest(orders-1,w*(0.48*slide-0.24),"happy") }
        if orders<count { guest(client,w*(0.24+0.32*slide),ready ? "happy":"idle") }
        Sprites.color(0xA76940).setFill(); NSRect(x:0,y:y,width:w,height:13).fill()
        let icon = min(h/8,w/11)
        func tray(_ n:Int,_ pieces:Int,_ x:CGFloat) {
            Sprites.color(0xFFE4C4).setFill()
            NSBezierPath(ovalIn:NSRect(x:x-1.65*icon,y:y-icon*0.35,width:3.3*icon,height:0.54*icon)).fill()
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
            if flip && next { active.setStroke(); let rim = NSBezierPath(rect:b.insetBy(dx:4,dy:4)); rim.lineWidth = 4; rim.stroke() }
            arrow(d,b,ok || flip ? .white : next ? PixelTheme.ink : tones[d])
        }
        if ready || orders == count {
            let area = tile(0,size).union(tile(3,size))
            PixelTheme.frame(area,fill:PixelTheme.yellow)
            let line = PetText.starred(ready ? "클릭 / 스페이스로 전달!" : "모두 전달했어요!",font:PixelTheme.font(16),color:PixelTheme.ink)
            line.draw(at:NSPoint(x:area.midX-line.size().width/2,y:area.midY-line.size().height/2))
        } else {
            for i in 0..<4 {
                var b = tile(i,size).insetBy(dx:4,dy:4)
                let tapped = i == lastTap && t-tapAt < 0.14
                if tapped { b.origin.y += 3 }
                PixelTheme.frame(b,fill:tapped ? PixelTheme.yellow:tones[i])
                arrow(i,b,tapped ? PixelTheme.ink:.white)
            }
        }
        let sec = max(0,seconds-penalty-Int(t))
        return error.isEmpty ? "\(sec)초  ·  주문 \(orders)/\(count)  ·  " + (miss ? "실수 −1초 · 처음부터" : "연속 \(streak)회") : error
    }
}

struct JumpObstacle {
    let at: Double, shape: Int, travel: Double
    var width: Double { shape == 2 ? 0.138 : 0.064 }
    var height: Double { shape == 1 ? 0.245 : 0.18 }
    var contactHeight: Double { height - 0.014 }
    var overlap: Double { travel * (0.064 + width - 0.010) / 1.6 }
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
        PixelTheme.ink.withAlphaComponent(0.21).setFill()
        NSBezierPath(ovalIn:NSRect(x:w*0.16,y:floor,width:w*0.12,height:7)).fill()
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
            var key = ["short","tall","wide"][o.shape]+String(skin)
            if o.shape == 0 && skin == 0 { key = ["short0","glue","holder"][small%3]; small += 1 }
            let center = w*CGFloat(0.22+(o.at-time)*0.8/travel)
            if center < -w*0.08 || center > w*1.08 { continue }
            let bw = w*CGFloat(o.width), bh = h*CGFloat(o.height)
            let box = NSRect(x:center-bw/2,y:floor-bh,width:bw,height:bh)
            ArcadeArt.paint(key,box)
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
