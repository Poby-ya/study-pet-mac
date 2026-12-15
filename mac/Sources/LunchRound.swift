import AppKit

/// 급식실 균형 잡기: the tray shakes and leans, and ← / → keep it level until the time is up. Past 45° it spills and the round is lost.
/// 2.2.1 (user, 2026-12-16): serving in a green gate was hard to read, so it is now "hold on for N seconds", shaking harder every step.
/// Windows: LunchRound.cs, the same arithmetic in the same order (the self-checks pin the angles).
/// The steps were set by simulated players (2026-12-16): a careful player always clears step 1, about half of step 6, none of step 10.
final class LunchRound {
    static let nudge = 8.0, spill = 45.0, rate = 60
    static let help = "←/→로 식판이 쏟아지지 않게 끝까지 버텨요."
    let level: Int, seconds: Int
    /// How fast a lean grows on its own (1/s), how hard (°/s) and how often (s) the tray is shoved.
    let fall: Double, shove: Double, period: Double
    var angle = 0.0
    private(set) var push = 0.0, last = -10.0, spilled = false
    var success: Bool { !spilled && step >= seconds * Self.rate }
    private var state: UInt32, step = 0, next = 0.0
    private func roll(_ max: Int) -> Int { state = state &* 1664525 &+ 1013904223; return Int((state >> 8) % UInt32(max)) }

    init(wins: Int, seed: Int) {
        level = min(9, wins); state = UInt32(truncatingIfNeeded: seed)
        seconds = 15 + level; fall = 0.5 + 0.035 * Double(level); shove = Double(21 + 2 * level); period = 0.98 - 0.025 * Double(level)
        newPush()
    }
    private func newPush() { let sign = roll(2) == 0 ? -1.0 : 1.0; push = sign * shove * Double(50 + roll(51)) / 100.0 }
    var held: Double { Double(step) / Double(Self.rate) }
    var left: Double { max(0, Double(seconds) - held) }
    /// Fixed 1/60 s steps up to now, so a late frame changes nothing.
    func tick(_ time: Double) {
        let now = min(time, Double(seconds))
        while !spilled && Double(step + 1) / Double(Self.rate) <= now + 1e-9 {
            step += 1
            if Double(step) / Double(Self.rate) >= next + period - 1e-9 { next += period; newPush() }
            angle += (push + fall * angle) / Double(Self.rate)
            if abs(angle) > Self.spill { spilled = true }
        }
    }
    /// 0 is ←, 3 is → (the cafe's keys).
    func input(_ key: Int,_ now: Double) {
        if spilled || success || (key != 0 && key != 3) { return }
        angle += key == 0 ? -Self.nudge : Self.nudge; last = now
    }
    func hud(_ t: Double) -> String { success ? "다 버텼어요!" : spilled ? "쏟았어요…" : "\(Int(ceil(left)))초 버티기" }
    /// The left half of the board is ←, the right half →.
    static func at(_ x: Double,_ y: Double) -> Int { x < 0.5 ? 0 : 3 }
    /// The shaking you see grows with the step; it is only drawn, the spill counts the real angle.
    func shown(_ now: Double) -> Double { spilled || success ? angle : angle + (0.8 + 0.35 * Double(level)) * sin(now * 31) * sin(now * 7.3) }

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
        let a = CGFloat(shown(now)), lean = abs(angle), danger = !spilled && !success && lean > 30
        r(0,0,600,400,0xFFE7BF)
        for i in 0..<15 { r(CGFloat(40*i),44,38,80,i%2==0 ? 0x9ACFC5 : 0xB2DFD3) }
        AnimalPortrait.draw(pet,mood:success ? "happy" : spilled ? "sleep" : "idle",t:now,since:99,box:box(38,52,85,85),twinkle:false)
        card(142,55,413,62,danger ? gold : ivory)
        text(success ? "다 버텼어요!" : spilled ? "쏟았어요…" : danger ? "쏟아지기 직전!" : lean > 12 ? (angle > 0 ? "오른쪽으로 기울어요" : "왼쪽으로 기울어요") : "잘 버티고 있어요",
             146,56,405,60,danger ? red : success ? green : ink,1.3)
        r(0,218,600,182,0xBA7953); r(0,218,600,10,0x734335)
        for j in 0..<32 {
            let y = 185+a*(CGFloat(j)-15.5)/22, x = CGFloat(140+10*j)
            r(x,y,11,17,ink); r(x,y+2,11,9,0x9CB4C3)
        }
        for i in -1...1 {
            // Spilled food lands on the counter past the low end of the tray, above the gauges.
            let spot = spilled ? box(CGFloat((angle > 0 ? 470 : 74)+i*44),CGFloat(166-abs(i)*4),48,48) : box(CGFloat(268+i*98),128+a*CGFloat(i)*0.45,64,64)
            AnimalPortrait.drawIcon("treat",i<0 ? 6 : i==0 ? 9 : 5,box:spot)
        }
        // How far it leans: green in the middle, red at the ends where it spills.
        let s = CGFloat(Self.spill)
        r(61,238,478,19,ink); r(64,241,472,13,0xE07C68)
        r(64+236*(1-30/s),241,472*30/s,13,0xF2C46B); r(64+236*(1-12/s),241,472*12/s,13,0x5CDA93)
        r(296+236*CGFloat(max(-1,min(1,angle/Self.spill))),234,8,27,ivory)
        // How long it has held.
        r(61,266,478,15,ink); r(64,269,472,9,0xE1BFA0); r(64,269,472*CGFloat(min(1,held/Double(seconds))),9,0xFFF0A0)
        for i in 0..<2 {
            let x = CGFloat(i*300+8)
            card(x,296,284,88,danger && (i == 0) == (angle > 0) ? gold : ivory)
            text(i == 0 ? "←  왼쪽" : "오른쪽  →",x,304,284,42,ink,1.4)
            text(i == 0 ? "← 키 · 왼쪽 클릭" : "→ 키 · 오른쪽 클릭",x,346,284,30,ink)
        }
        return hud(now)
    }
}
