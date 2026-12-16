import AppKit

/// Geometry and deterministic generator match NoteRain.cs. All coordinates use a
/// 1.4 by 1 tabletop. Input and the witness path use fractions of the full view.
/// The pet is the desk's pixel pet, and a note on any of its pixels ends the round (user, 2026-12-16).
final class NoteRain {
    private static let w = 1.4, speed = 0.72, warning = 0.6, duration = 20.0, freeze = 0.42
    /// One pet pixel on the 1.4 × 1 board: the 17 × 12 box is a little wider than a note.
    static let cell = 0.0055
    private struct V {
        let x: Double, y: Double
        init(_ x: Double,_ y: Double) { self.x = x; self.y = y }
        static func + (a: V,b: V) -> V { V(a.x+b.x,a.y+b.y) }
        static func - (a: V,b: V) -> V { V(a.x-b.x,a.y-b.y) }
        static func * (v: V,k: Double) -> V { V(v.x*k,v.y*k) }
        func dot(_ v: V) -> Double { x*v.x+y*v.y }
        var length: Double { sqrt(dot(self)) }
        var unit: V { self * (1/max(1e-12,length)) }
        var bounded: V { V(min(NoteRain.w-0.068,max(0.068,x)),min(0.932,max(0.068,y))) }
    }
    private final class Shot {
        let origin: V, velocity: V, start: Double, end: Double
        let eraser: Bool, aimed: Bool
        var close = false, counted = false
        init(_ origin: V,_ velocity: V,_ start: Double,_ end: Double,_ eraser: Bool,_ aimed: Bool) {
            self.origin = origin; self.velocity = velocity; self.start = start
            self.end = end; self.eraser = eraser; self.aimed = aimed
        }
        var size: Double { eraser ? 0.041 : 0.034 }
        func at(_ t: Double) -> V { origin+velocity*(t-start) }
    }

    private var shots = [Shot](), route = [V]()
    private let wins: Int, difficulty: Double
    private let pet: Animal
    private var body = 0.0 // the farthest pet pixel from the pet's centre
    private var masks = [String: [(y: Int, from: Int, to: Int)]]()
    private var firstSide = 0, state: UInt32
    private var wave = 0, previous = 0.0, warnAt = 0.0, hitAt = -1.0, movedAt = -9.0
    private var pos = V(0.7,0.5), target = V(0.7,0.5), keys = V(0,0), contact = V(0,0)
    private var keyboard = false, faceLeft = false
    private var x0 = 0.04, y0 = 0.2, xSpan = 0.92, ySpan = 0.74
    private(set) var nearMisses = 0
    var launched: Int { shots.count }

    private func roll() -> Double {
        state = state &* 1664525 &+ 1013904223
        return Double(state >> 8)/16777216
    }

    init(_ seed: UInt64,_ wins: Int,_ pet: Animal = Animal()) {
        // The desk outfit without its cushion, as it walks in a friend's classroom.
        self.pet = pet.atDesk.with("bed",0)
        state = UInt32(truncatingIfNeeded:seed)
        self.wins = min(99,max(0,wins))
        // Steep early, gentle late: most players stop within 30 wins, where a straight line barely moved.
        difficulty = (Double(self.wins)/99).squareRoot()
        let cx = Double(AnimalArt.width)/2, cy = Double(AnimalArt.height)/2
        body = ["sit","walkA","walkB"].flatMap { mask($0,false) }.map { r in
            let dx = max(abs(Double(r.from)-cx),abs(Double(r.to)-cx)), dy = max(abs(Double(r.y)-cy),abs(Double(r.y+1)-cy))
            return (dx*dx+dy*dy).squareRoot()
        }.max()! * Self.cell
        let horizontal = roll() < 0.5
        let sx = roll() < 0.5 ? -1.0 : 1, sy = roll() < 0.5 ? -1.0 : 1
        firstSide = horizontal ? (sx > 0 ? 2 : 0) : (sy > 0 ? 3 : 1)
        for i in 0...80 {
            let t = Double(i)*0.25
            route.append(V(Self.w/2+sx*0.34*sin(1.07*t),0.5+sy*0.26*sin(1.41*t)))
        }
        emit(0,pos)
    }
    private func waypoint(_ t: Double) -> V {
        let f = min(80,max(0,t*4)), i = min(79,Int(f))
        return route[i]+(route[i+1]-route[i])*(f-Double(i))
    }
    func safe(_ t: Double) -> (x:Double,y:Double) {
        let p = waypoint(t)
        return (x0+xSpan*p.x/Self.w,y0+ySpan*p.y)
    }
    func aim(_ x01: Double,_ y01: Double) {
        keyboard = false; target = V((x01-x0)*Self.w/xSpan,(y01-y0)/ySpan).bounded
    }
    func move(_ dx: Int,_ dy: Int) {
        keyboard = true; keys = V(Double(dx),Double(dy)).unit
    }
    private func closest(_ d: V,_ v: V,_ span: Double) -> Double {
        min(span,max(0,-d.dot(v)/max(1e-12,v.dot(v))))
    }
    private func clear(_ shot: Shot) -> Bool {
        let room = body+shot.size+0.043-0.017*difficulty
        var i = Int(shot.start*4)
        while i < 80 && Double(i)*0.25 < shot.end {
            let a = max(Double(i)*0.25,shot.start), b = min(Double(i+1)*0.25,shot.end)
            let d = shot.at(a)-waypoint(a)
            let v = shot.velocity-(route[i+1]-route[i])*4
            if (d+v*closest(d,v,b-a)).length < room { return false }
            i += 1
        }
        return true
    }
    private func exitTime(_ p: Double,_ v: Double,_ limit: Double) -> Double {
        abs(v) < 1e-10 ? .infinity : ((v > 0 ? limit : 0)-p)/v
    }
    @discardableResult private func tryShot(_ side: Int,_ lane: Double,_ aim: V?,_ eraser: Bool,_ skew: Double,_ speed: Double) -> Bool {
        let horizontal = side%2 == 0
        let origin = horizontal ? V(side == 0 ? 0 : Self.w,lane) : V(lane*Self.w,side == 1 ? 0 : 1)
        let direction = aim.map { $0-origin } ?? (horizontal ? V(side == 0 ? 1 : -1,skew) : V(skew,side == 1 ? 1 : -1))
        let v = direction.unit*speed, start = warnAt+Self.warning
        let span = min(exitTime(origin.x,v.x,Self.w),exitTime(origin.y,v.y,1))
        if span < 0.42 { return false }
        let shot = Shot(origin,v,start,start+span,eraser,aim != nil)
        guard clear(shot) else { return false }
        shots.append(shot); return true
    }
    private func emit(_ now: Double,_ location: V) {
        while warnAt <= now && warnAt < Self.duration-Self.warning-0.16 {
            var side = (firstSide+(wins < 2 ? wave/2 : wave))%4
            let speed = 0.66+0.34*difficulty+0.19*warnAt/Self.duration
            if warnAt >= 14.4 {
                side = firstSide%2 == 0 ? 1 : 3
                let x = waypoint(warnAt+Self.warning+0.5/speed).x
                let gap = 0.235-0.074*difficulty-0.012*(warnAt-14.4)
                for i in 0..<13 {
                    let lane = (Double(i)+0.5)/13
                    if abs(lane*Self.w-x) >= gap { tryShot(side,lane,nil,i%3 == 1,0,speed) }
                }
                warnAt += 1.35-0.29*difficulty
            } else {
                let lane = wave == 0 ? 0.5 : 0.12+roll()*0.76
                tryShot(side,lane,nil,false,0,speed)
                if wave%3 == 1 {
                    tryShot(side,0.068,nil,true,0,speed*0.91)
                    tryShot(side,0.932,nil,true,0,speed*0.91)
                }
                if wins >= 2 && warnAt >= 3.5 {
                    tryShot((side+1)%4,0.15+roll()*0.70,nil,true,(roll()-0.5)*0.62,speed*0.9)
                }
                if wins >= 5 && wave%3 == 2 {
                    for j in 0..<8 {
                        if tryShot((side+j)%4,0.08+0.84*roll(),location,false,0,speed*1.06) { break }
                    }
                }
                if difficulty > 0.32 && warnAt > 5 {
                    tryShot((side+2)%4,0.1+0.8*roll(),nil,false,(roll()-0.5)*0.94,speed)
                }
                warnAt += 0.94-0.37*difficulty-0.011*warnAt
            }
            wave += 1
        }
    }

    /// The pet's opaque pixels as runs of a row, in its 17 × 12 box (a hat may reach above it).
    private func mask(_ frame: String,_ facingLeft: Bool) -> [(y: Int, from: Int, to: Int)] {
        let key = frame+(facingLeft ? "<" : ">")
        if let done = masks[key] { return done }
        var rows = [Int: Set<Int>]()
        for layer in AnimalArt.layers(pet,frame,left:facingLeft) {
            for (r,line) in layer.grid.enumerated() {
                for (c,ch) in line.enumerated() where ch != "." { rows[layer.y+r,default:[]].insert(layer.x+c) }
            }
        }
        var runs = [(y: Int, from: Int, to: Int)]()
        for y in rows.keys.sorted() {
            let xs = rows[y]!.sorted(); var i = 0
            while i < xs.count {
                var j = i; while j+1 < xs.count && xs[j+1] == xs[j]+1 { j += 1 }
                runs.append((y: y, from: xs[i], to: xs[j]+1)); i = j+1
            }
        }
        masks[key] = runs
        return runs
    }
    /// Walking (and a moment after) or sitting: the frame drawn is the frame that can be hit.
    private func frame(_ t: Double,_ walking: Bool) -> String {
        walking || t-movedAt < 0.1 ? (Int(floor(t*8)) % 2 == 0 ? "walkA" : "walkB") : "sit"
    }
    /// How far the note is from the nearest pet pixel, in board units; zero or less is a touch.
    private func gap(_ note: V,_ size: Double,_ t: Double,_ p: V,_ walking: Bool) -> Double {
        let d = note-p
        if d.length-size > body+0.05 { return d.length-size-body }
        let f = frame(t,walking)
        let lx = d.x/Self.cell+Double(AnimalArt.width)/2, ly = d.y/Self.cell+Double(AnimalArt.height)/2
        var best = Double.infinity
        for r in mask(f,faceLeft && f != "sit") {
            let dx = max(max(Double(r.from)-lx,0),lx-Double(r.to)), dy = max(max(Double(r.y)-ly,0),ly-Double(r.y+1))
            best = min(best,dx*dx+dy*dy)
        }
        return best.squareRoot()*Self.cell-size
    }
    /// For the self-test: does a note of this size, this far from the sitting pet's centre, touch it?
    func touches(_ dx: Double,_ dy: Double,_ size: Double) -> Bool { gap(pos+V(dx,dy),size,0,pos,false) <= 0 }
    // Sampled every 1/240 s (under a pet pixel and a half of relative motion), then the first touch is bisected.
    private func advance(_ end: Double,_ velocity: V) {
        let walking = velocity.dot(velocity) > 1e-18
        if velocity.x < -1e-9 { faceLeft = true } else if velocity.x > 1e-9 { faceLeft = false }
        let from = previous, start = pos
        func at(_ t: Double) -> V { start+velocity*(t-from) }
        var clear = from, stop = end
        let n = max(1,Int(ceil((end-from)*240)))
        var k = 1
        while k <= n && hitAt < 0 {
            let t = from+(end-from)*Double(k)/Double(n)
            for s in shots where t >= s.start && t <= s.end {
                let g = gap(s.at(t),s.size,t,at(t),walking)
                if g <= 0 {
                    var lo = clear, hi = t
                    for _ in 0..<14 { let mid = (lo+hi)/2; if mid >= s.start && gap(s.at(mid),s.size,mid,at(mid),walking) <= 0 { hi = mid } else { lo = mid } }
                    if hitAt < 0 || hi < hitAt { hitAt = hi; contact = s.at(hi) }
                } else if g < 0.027 { s.close = true }
                else if s.close && !s.counted { s.counted = true; nearMisses += 1 }
            }
            clear = t; k += 1
        }
        if hitAt >= 0 { stop = hitAt }
        if walking { movedAt = stop }
        pos = at(stop).bounded
        previous = stop
    }
    @discardableResult func step(_ t: Double) -> Int {
        let until = min(t,Self.duration)
        while previous < until && hitAt < 0 {
            let end = min(until,previous+1.0/60)
            let to = keyboard ? (pos+keys*((end-previous)*Self.speed)).bounded : target
            let delta = to-pos, travel = min(end-previous,delta.length/Self.speed)
            if travel > 1e-9 { advance(min(end,previous+travel),delta.unit*Self.speed) }
            if hitAt < 0 && previous < end { advance(end,V(0,0)) }
            if hitAt < 0 && warnAt <= previous { emit(previous,pos) }
        }
        return hitAt >= 0 ? (t-hitAt >= Self.freeze ? -1 : 0) : t >= Self.duration ? 1 : 0
    }

    private static let note = ArcadeArt.image([
        "..kkkkkkkk...",".kwwwwwwwwk..","kwwwwwwwwwwk.","kiwwwwwwwwiwk","kwiwwwwwiiwwk","kwwiiwiiwwwik",
        "kiwwwBBwwwiik","kiwwwttwwiiik","kiiiwwwwiiiik","kiiiiiiiiiSSk","kSSSSSSSSSSSk",".kkkkkkkkkkk."])
    private static let rubber = ArcadeArt.image([
        "..kkkkkkkk...",".kcccccccck..","kcrrrrrrrrmk.","kcrrrrrrrrmk.","kbbbbbbbbbxk.","ki66666666Ik.",
        "ki6wwww666Ik.","ki66666666Ik.","kbbbbbbbbbxk.","krrrrrrrrrmk.","kmmmmmmmmmmk.",".kkkkkkkkkk.."])

    func draw(_ size: NSSize,_ t: Double) -> String {
        let now = hitAt >= 0 ? hitAt : min(Self.duration,t)
        guard size.width >= 2 && size.height >= 2 else { return "" }
        let header = min(size.height*0.3,50)
        let scale = min(size.width*0.925/CGFloat(Self.w),(size.height-header)*0.895)
        let w = scale*CGFloat(Self.w), h = scale
        let left = (size.width-w)/2, top = header+(size.height-header-h)*0.62
        x0 = Double(left/size.width); y0 = Double(top/size.height)
        xSpan = Double(w/size.width); ySpan = Double(h/size.height)
        func at(_ p: V) -> NSPoint { NSPoint(x:left+w*CGFloat(p.x/Self.w),y:top+h*CGFloat(p.y)) }
        func rect(_ color: Int,_ x: CGFloat,_ y: CGFloat,_ width: CGFloat,_ height: CGFloat) {
            Sprites.color(color).setFill()
            NSRect(x:x,y:y,width:width,height:height).fill()
        }
        func disc(_ color: NSColor,_ center: NSPoint,_ r: CGFloat,_ line: CGFloat = 0) {
            let circle = NSBezierPath(ovalIn:NSRect(x:center.x-r,y:center.y-r,width:r*2,height:r*2))
            if line > 0 { color.setStroke(); circle.lineWidth = line; circle.stroke() }
            else { color.setFill(); circle.fill() }
        }
        rect(0xD99B64,0,0,size.width,size.height)
        for j in 0..<9 { rect(0xB8774F,0,CGFloat(j)*size.height/9,size.width,max(1,scale*0.006)) }
        for i in 0..<30 {
            let x = CGFloat(i*83).truncatingRemainder(dividingBy:size.width)
            let y = CGFloat(i*137).truncatingRemainder(dividingBy:size.height)
            rect(0xF0B87D,x,y,size.width*0.055,max(1,scale*0.004))
        }
        let u = max(1,scale*0.007)
        let px = left+w+max(u*4,left*0.42), py = top+h*0.27
        rect(0x543D3C,px-2*u,py,4*u,34*u)
        rect(0xFFDB63,px-u,py+4*u,2*u,29*u)
        rect(0xFA9C98,px-u,py+u,2*u,3*u)
        rect(0x543D3C,px-u,py+34*u,2*u,3*u)
        rect(0xDEB887,left+2*u,top+2*u,w,h)
        PixelTheme.frame(NSRect(x:left,y:top,width:w,height:h),fill:Sprites.color(0xFFFAE7))
        for j in 1..<15 { rect(0xDDE8D8,left+4,top+CGFloat(j)*h/15,w-8,max(1,scale*0.003)) }
        rect(0xF6C8BA,left+w*0.095,top+4,2,h-8)
        for j in 1..<8 {
            let y = top+h*CGFloat(j)/8
            disc(Sprites.color(0xF0B87D),NSPoint(x:left+4.5*u,y:y),1.5*u)
            rect(0x708090,left-1.7*u,y-u,6*u,u)
        }
        let track = max(3,floor(scale*0.016))
        rect(0x533F3B,left,top-2*track,w,track)
        rect(0x21816B,left,top-2*track,w*CGFloat(now/Self.duration),track)
        let p = at(pos), cell = scale*CGFloat(Self.cell)
        NSColor.black.withAlphaComponent(0.24).setFill()
        NSBezierPath(ovalIn:NSRect(x:p.x-6.5*cell,y:p.y+4.7*cell,width:13*cell,height:2.6*cell)).fill()
        let shown = hitAt < 0 && now >= Self.duration ? "happy" : frame(now,false)
        AnimalArt.drawDesk(pet,shown,left:(p.x-CGFloat(AnimalArt.width)*cell/2).rounded(),top:(p.y-CGFloat(AnimalArt.height)*cell/2).rounded(),
                           scale:cell,facingLeft:faceLeft && shown.hasPrefix("walk"),backdrop:false)
        if let cg = NSGraphicsContext.current?.cgContext {
            for s in shots {
                if now < s.start-Self.warning || now > s.end { continue }
                let a = at(s.at(max(s.start,now))), q = CGFloat(s.size)*scale
                let b = at(s.origin+s.velocity), origin = at(s.origin)
                cg.saveGState()
                cg.translateBy(x:a.x,y:a.y)
                cg.rotate(by:atan2(b.y-origin.y,b.x-origin.x))
                if now < s.start {
                    let pulse = q*CGFloat(0.68+0.28*abs(sin((s.start-now)*12)))
                    if s.aimed {
                        for j in 2...6 { rect(0xAB436C,q*CGFloat(j)*0.75,-q*0.06,q*0.25,max(1,q*0.12)) }
                    }
                    cg.scaleBy(x:pulse,y:pulse)
                    cg.setFillColor(Sprites.color(s.aimed ? 0x922C63 : 0xD64D30).cgColor)
                    cg.move(to:CGPoint(x:-0.8,y:-0.85)); cg.addLine(to:CGPoint(x:1.15,y:0))
                    cg.addLine(to:CGPoint(x:-0.8,y:0.85)); cg.closePath(); cg.fillPath()
                    disc(.white,NSPoint(x:-0.23,y:0),0.2)
                } else {
                    rect(s.eraser ? 0xDE9A9E : 0xAABFC9,-q*1.8,-q*0.08,q*1.1,max(1,q*0.16))
                    if s.eraser { cg.rotate(by:CGFloat((now-s.start)*300*Double.pi/180)) }
                    ArcadeArt.paint(s.eraser ? Self.rubber : Self.note,NSRect(x:-q,y:-q,width:q*2,height:q*2))
                }
                cg.restoreGState()
            }
        }
        if hitAt >= 0 {
            disc(Sprites.color(0xDD382A),at(contact),scale*0.063,max(2,scale*0.008))
            return String(format:"닿았어요 · %.1f초",hitAt)
        }
        return now >= Self.duration ? "20초 성공!" : String(format:"남은 시간 %.1f초  ·  아슬아슬 %d회",Self.duration-now,nearMisses)
    }
}
