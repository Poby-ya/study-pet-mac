import AppKit

/// 급식실 균형 잡기: keep the tray level with ← and →, and serve with a click or space while the bar is in the green.
/// It took 이상한 교실 찾기's place in 2.2 (user, 2026-12-15). Windows: LunchRound.cs. Keys match the cafe: 0 left, 3 right, 4 serve.
/// The steps were set by simulated players (2026-12-15): the old rules let anyone clear the first three, and nobody the last three.
final class LunchRound {
    static let nudge = 12.0, spill = 45.0
    static let help = "←/→로 수평을 맞추고 초록 칸에서 배식해요."
    let level: Int, goal: Int, seconds: Int
    let period: Double, window: Double, tolerance: Double
    private(set) var done = 0
    var angle = 0.0
    private(set) var gate = 0.0, drift = 0.0, penalty = 0.0, last = -10.0, changed = -10.0
    private(set) var feedback = ""
    var success: Bool { done >= goal }
    var inside: Bool { gate >= 0.8 - window/2 && gate <= 0.8 + window/2 }
    var balanced: Bool { abs(angle) <= tolerance }
    var served: Bool { servedAt == cycle }
    private var state: UInt32, elapsed = 0.0, flipAt = -1.0, cycle = 0, servedAt = -1
    private func roll(_ max: Int) -> Int { state = state &* 1664525 &+ 1013904223; return Int((state >> 8) % UInt32(max)) }

    init(wins: Int, seed: Int) {
        level = min(9, wins); state = UInt32(truncatingIfNeeded: seed)
        goal = 5 + level/3; period = 3.0 - 0.06*Double(level); seconds = Int(ceil(Double(goal)*period*1.6))
        window = 0.30 - 0.01*Double(level); tolerance = 14 - 0.4*Double(level)
        newDrift()
    }
    /// Every serving the tray leans a new way; from the seventh step it swings back once partway through.
    private func newDrift() {
        let sign = roll(2) == 0 ? -1.0 : 1.0
        drift = sign * (12 + 1.4*Double(level) + Double(roll(5)))
        flipAt = level >= 6 ? (Double(cycle) + 0.25 + Double(roll(50))/100.0) * period : -1
    }
    private func miss(_ now: Double,_ reason: String) { last = now; feedback = reason + "  −1초"; penalty += 1 }
    func left(_ now: Double) -> Double { max(0, Double(seconds) - now - penalty) }
    func tick(_ time: Double) {
        if success { return }
        let now = min(time, Double(seconds))
        // Integrate exactly to each boundary, even when a frame is late.
        while elapsed < now {
            if elapsed >= Double(cycle+1)*period { cycle += 1; newDrift() }
            var end = min(now, Double(cycle+1)*period)
            if flipAt > elapsed && flipAt < end { end = flipAt }
            angle += (end - elapsed) * drift; elapsed = end
            if flipAt >= 0 && elapsed >= flipAt { drift = -0.6*drift; flipAt = -1 }
            if abs(angle) > Self.spill { angle = 0; miss(now,"쏟았어요") }
        }
        gate = (now - Double(cycle)*period) / period
    }
    func input(_ key: Int,_ now: Double) {
        if success || left(now) <= 0 { return }
        if key == 0 || key == 3 { angle += key == 0 ? -Self.nudge : Self.nudge; return }
        if key != 4 || servedAt == cycle { return }
        if !inside || !balanced { miss(now, inside ? "수평을 맞춰요" : "초록 칸에서 전달"); return }
        servedAt = cycle; done += 1; changed = now; last = -10
    }
    func hud(_ t: Double) -> String {
        success ? "완료!  \(done)/\(goal)" : left(t) <= 0 ? "시간이 다 됐어요" :
            "\(Int(ceil(left(t))))초  ·  배식 \(done)/\(goal)" + (t-last < 0.65 ? "  ·  " + feedback : "")
    }
    /// The top of the board serves; the bottom row is ←, serve, →. Touchpads need no keys.
    static func at(_ x: Double,_ y: Double) -> Int { y < 0.74 ? 4 : x < 1.0/3 ? 0 : x < 2.0/3 ? 4 : 3 }

    /// Drawn on a 600×400 grid stretched to the board, in a flipped view.
    func draw(_ size: NSSize,_ pet: Animal,_ now: Double) -> String {
        let ink = 0x392F38, ivory = 0xFFF8E0, gold = 0xFFD465, red = 0xCF4F4A, green = 0x307363
        let sx = size.width / 600, sy = size.height / 400
        func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> NSRect {
            let l = round(x*sx), top = round(y*sy)
            return NSRect(x:l,y:top,width:round((x+w)*sx)-l,height:round((y+h)*sy)-top)
        }
        func r(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Int) { Sprites.color(color).setFill(); box(x,y,w,h).fill() }
        func card(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Int) { r(x,y,w,h+3,ink); r(x+2,y+2,w-4,h-4,color) }
        func text(_ label: String,_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Int,_ font: CGFloat = 1) {
            let b = box(x,y,w,h)
            let str = PetText.starred(label,font:PixelTheme.font(font*14),color:Sprites.color(color))
            str.draw(at:NSPoint(x:b.midX-str.size().width/2,y:b.midY-str.size().height/2))
        }
        let ready = inside && balanced && !served
        r(0,0,600,400,0xFFE7BF)
        for i in 0..<15 { r(CGFloat(40*i),44,38,80,i%2==0 ? 0x9ACFC5 : 0xB2DFD3) }
        AnimalPortrait.draw(pet,mood:now-changed<0.32 ? "happy" : "idle",t:now,since:99,box:box(38,52,85,85),twinkle:false)
        card(142,55,413,62,ivory)
        text(served ? "배식 완료!" : ready ? "지금 전달!" : drift>0 ? "오른쪽으로 기울어요" : "왼쪽으로 기울어요",146,56,405,60,ready ? green : ink,1.3)
        r(0,218,600,182,0xBA7953); r(0,218,600,10,0x734335)
        for j in 0..<32 {
            let y = 185+CGFloat(angle)*(CGFloat(j)-15.5)/22, x = CGFloat(140+10*j)
            r(x,y,11,17,ink); r(x,y+2,11,9,0x9CB4C3)
        }
        for i in -1...1 {
            AnimalPortrait.drawIcon("treat",i<0 ? 6 : i==0 ? 9 : 5,box:box(CGFloat(268+i*98),128+CGFloat(angle)*CGFloat(i)*0.45,64,64))
        }
        r(61,238,478,19,ink); r(64,241,472,13,0xE1BFA0)
        r(64+472*(0.8-CGFloat(window)/2),241,472*CGFloat(window),13,0x5CDA93)
        r(60+472*CGFloat(min(1,gate)),234,8,27,ivory)
        text(balanced ? "수평 OK" : "수평을 맞춰요",0,263,600,29,balanced ? 0xE2FFD9 : gold)
        let accent = now-last<0.5 ? red : gold
        for i in 0..<3 {
            let x = CGFloat(i*200+8)
            card(x,302,184,82,i==1 && ready ? accent : ivory)
            text(i==0 ? "←" : i==2 ? "→" : "배식",x,310,184,36,ink,1.4)
            text(i==1 ? "클릭 / 스페이스" : i==0 ? "왼쪽" : "오른쪽",x,348,184,27,ink)
        }
        return hud(now)
    }
}
