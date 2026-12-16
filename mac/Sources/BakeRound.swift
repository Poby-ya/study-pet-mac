import AppKit

final class BakeRound {
    static let fish = ArcadeArt.image([".......kkkkkk......",".....kkYYYYYYkk..kk","....kYYYYYYYYYYkkYk","...kYYwwYYYYYYYYYYk","..kYYkkYYkYYkYYYYk.","..kYYkkYYYkkYYkkk..","..kYYYYYYkYYkYYYYk.","...kkkYYYYkkYYYkkYk","....kkkkYYYYYkk..kk","........kkkkk......"])
    private(set) var lanes = [Int](), hits = [Int](), ready = [Double]()
    let window: Double
    private(set) var index = 0, misses = 0
    private var combo = 0, partialHits = 0, flashLane = -1, flashAt = -2.0, flash = ""
    var failed: Bool { misses >= 3 }
    var success: Bool { !failed && index == ready.count }

    init(_ wins: Int,_ seed: UInt64) {
        let d = sqrt(Double(min(99,wins))/99.0)
        window = 0.86-0.53*d
        var state = UInt32(truncatingIfNeeded:seed)
        func roll() -> Double {
            state = state &* 1664525 &+ 1013904223
            return Double(state >> 8)/16777216
        }
        var due = 1.6
        for i in 0..<(12+Int(20*d)) {
            var lane = Int(roll()*3)
            if i > 0 && lane == lanes[i-1] { lane = (lane+1+Int(roll()*2))%3 }
            lanes.append(lane); ready.append(due)
            hits.append(wins >= 4 && (i == 3 || roll() < 0.12+0.23*d) ? 2 : 1)
            due += window+0.06+roll()*0.32
        }
    }
    private func feedback(_ lane: Int,_ caption: String,_ now: Double,_ miss: Bool) {
        flashLane = lane; flash = caption; flashAt = now
        if miss { misses += 1; combo = 0 }
    }
    func tick(_ now: Double) {
        while !failed && !success && now >= ready[index]+window {
            feedback(lanes[index],"탔어요",now,true)
            index += 1; partialHits = 0
        }
    }
    func press(_ lane: Int,_ now: Double) {
        tick(now)
        guard !failed, !success, (0...2).contains(lane) else { return }
        if now < ready[index] || lanes[index] != lane {
            feedback(lane,now < ready[index] ? "아직!" : "옆 칸!",now,true); return
        }
        partialHits += 1
        if partialHits < hits[index] { feedback(lane,"한 번 더",now,false); return }
        index += 1; combo += 1; partialHits = 0
        feedback(lane,"성공!",now,false)
    }
    func draw(_ size: NSSize,_ t: Double) -> String {
        let sx = size.width/600, sy = size.height/400
        func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> NSRect {
            NSRect(x:x*sx,y:y*sy,width:w*sx,height:h*sy)
        }
        func fill(_ color: Int,_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) {
            Sprites.color(color).setFill(); box(x,y,w,h).fill()
        }
        func text(_ label: String,_ x: CGFloat,_ y: CGFloat) {
            let line = PetText.starred(label,font:PixelTheme.font(16),color:PixelTheme.ink)
            let rect = box(x,y,164,34)
            line.draw(at:CGPoint(x:rect.midX-line.size().width/2,y:rect.midY-line.size().height/2))
        }
        fill(0xFFDFA4,0,0,600,400)
        for k in 0..<12 { fill(k%2 == 0 ? 0xC94E44 : 0xFFF5DE,CGFloat(k*50),0,50,48) }
        fill(0x8C4938,0,96,600,304)
        for i in 0..<3 {
            let x = CGFloat(22+i*192)
            var j = index
            while j < lanes.count && lanes[j] != i { j += 1 }
            let hot = j == index && j < ready.count && t >= ready[j] && !failed
            let lit = flashLane == i && t-flashAt < 0.23
            let progress = j == ready.count ? 0.0 : max(0,min(1,1+(t-ready[j])/1.25))
            let label = hot ? (hits[j]-partialHits == 2 ? "두 번!" : "꺼내!") : j == ready.count ? "완료" : "굽는 중"
            text(lit && !hot ? flash : label,x,56)
            fill(0x4A2A2B,x-4,108,180,180)
            fill(hot ? 0x77E8A0 : 0x726064,x,112,172,162)
            fill(hot ? 0xFFF3B1 : 0x352A36,x+7,120,158,116)
            let rise = lit && flash == "성공!" ? 24*sin((t-flashAt)*13) : 0
            if j < ready.count || rise > 0 { ArcadeArt.paint(Self.fish,box(x+17,143-CGFloat(rise),138,74)) }
            if !hot && rise == 0 {
                Sprites.color(0x231619).withAlphaComponent(CGFloat(0.647*(1-progress))).setFill()
                box(x+7,120,158,116).fill(using:.sourceOver)
            }
            fill(0x332330,x+8,244,156,20)
            let fraction = hot ? max(0,1-(t-ready[j])/window) : progress
            fill(hot ? 0x5CF199 : 0xF8B355,x+10,246,CGFloat(152*fraction),16)
            let y: CGFloat = lit ? 311 : 303
            fill(0x412635,x,306,172,67)
            fill(i == 0 ? 0xFC8272 : i == 1 ? 0xFAD869 : 0x80BFFF,x+3,y,166,56)
            fill(0xFFF4CD,x+8,y+4,156,4)
            text(["A","S","D"][i],x+4,y+12)
        }
        return success ? "완판!" : failed ? "실수 3번 · 다시 도전" : "주문 \(index)/\(ready.count)  ·  실수 \(misses)/3  ·  \(combo)연속"
    }
}
