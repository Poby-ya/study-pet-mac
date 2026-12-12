import AppKit

/// Someone in the close-up: how they look and feel, and their pets (none, one or two).
struct CloseUpPerson {
    var name: String, look: Look, feeling = 0
    var pets: [Animal] = []
}

/// 캐릭터 크게 보기 (user, 2026-12-12): me on my feet in my classroom, with the friend whose desk was clicked if any,
/// and everyone's small pixel pets playing in front. Only drawn here; nothing is sent. Windows: CloseUpWindow.
final class CloseUpWindow: NSWindow {
    let stage: CloseUpStage
    init(_ people: [CloseUpPerson], scene: Int, frame windowFrame: Int) {
        stage = CloseUpStage(people)
        let size = NSSize(width: CloseUp.width * 5, height: CloseUp.height * 5)
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        title = people.map(\.name).joined(separator: ", ") + " 크게 보기 · 공부 친구"
        isReleasedWhenClosed = false; dressPixel(); contentMinSize = NSSize(width: 360, height: 330)
        let page = PixelPage(frame: NSRect(origin: .zero, size: size)); contentView = page
        let room = CloseUpRoom(people, scene, windowFrame)
        for view in [room, stage] { view.frame = page.bounds; view.autoresizingMask = [.width, .height]; page.addSubview(view) }
        center()
    }
}

/// Who is where, `t` seconds after the window opened; x is a part of the room's width (Windows matches).
enum CloseUp {
    /// The room in drawing pixels at its smallest; a bigger window shows more of it.
    static let width = 112, height = 90, floor = 30, wainscot = 15
    private static func along(_ u: Double, _ path: [(t: Double, x: Double)]) -> (x: Double, way: Int) {
        for i in 1..<path.count where u < path[i].t {
            let a = path[i - 1], b = path[i]
            return (a.x + (b.x - a.x) * (u - a.t) / (b.t - a.t), b.x > a.x ? 1 : b.x < a.x ? -1 : 0)
        }
        return (path[path.count - 1].x, 0)
    }
    static func home(_ who: Int, _ people: Int) -> Double { people == 1 ? 0.36 : who == 0 ? 0.27 : 0.73 }
    /// Every 24 s: stand, walk over (to the friend, or across the room alone), greet, walk back, stand, cheer the pets on.
    static func person(_ t: Double, _ who: Int, _ people: Int) -> (x: Double, pose: Sprites.Visiting, alt: Bool, hop: Int) {
        let start = home(who, people), there = people == 1 ? 0.64 : who == 0 ? 0.38 : 0.62
        let u = t.truncatingRemainder(dividingBy: 24), alt = Int((t * 4).rounded(.down)) % 2 == 0
        let (x, way) = along(u, [(0, start), (5, start), (8, there), (12, there), (15, start), (24, start)])
        let pose: Sprites.Visiting = way != 0 ? .walk : u >= 8 && u < 12 ? (Int((t / 24).rounded(.down)) % 2 == 0 ? .wave : .cheer) : u >= 18 && u < 22 ? .cheer : .stand
        return (x, pose, alt, pose == .cheer ? hop(t) : 0)
    }
    /// Pet i of `pets`, resting at `rest`. Every 16 s by turns: all meet in the middle and hop, or chase each other round the room.
    static func pet(_ t: Double, _ i: Int, _ pets: Int, _ rest: Double) -> (x: Double, frame: String, left: Bool, hop: Int) {
        let u = t.truncatingRemainder(dividingBy: 16), slot = 0.5 + (Double(i) - Double(pets - 1) / 2) * 0.17, late = Double(i) * 0.4
        let step = Int((t * 8).rounded(.down)) % 2 == 0, meet = Int((t / 16).rounded(.down)) % 2 == 0
        let (x, way) = meet ? along(u, [(0, rest), (4, rest), (6, slot), (10, slot), (12, rest), (16, rest)])
            : along(u, [(0, rest), (3 + late, rest), (5.5 + late, 0.92), (9 + late, 0.08), (11.5 + late, rest), (16, rest)])
        if way != 0 { return (x, step ? "walkA" : "walkB", way < 0, 0) }
        if meet && u >= 6 && u < 10 { return (x, "happy", false, hop(t + Double(i) * 0.15)) }
        return (x, (t + Double(i) * 1.7).truncatingRemainder(dividingBy: 4.5) < 0.25 ? "blink" : "sit", false, 0)
    }
    static func hop(_ t: Double) -> Int { Int((abs(sin(.pi * t * 2)) * 4).rounded(.down)) }
    /// How many screen points a drawing pixel takes, the room in those pixels, and the odd points left over at the top of the wall.
    static func fit(_ size: NSSize) -> (scale: CGFloat, w: Int, h: Int, low: CGFloat) {
        let scale = max(1, min(size.width / CGFloat(width), size.height / CGFloat(height)).rounded(.down)), h = Int(size.height / scale)
        return (scale, Int((size.width / scale).rounded(.up)), h, size.height - CGFloat(h) * scale)
    }
}

/// My classroom without its desks: chalkboard, window, clock, what hangs on the walls, and more floor to play on.
/// Its own layer: only the view outside moves, every six seconds.
private final class CloseUpRoom: NSView {
    private let people: [CloseUpPerson], scene: Int, frames: Int
    private var timer: Timer?
    override var isFlipped: Bool { true }
    init(_ people: [CloseUpPerson], _ scene: Int, _ frames: Int) {
        self.people = people; self.scene = scene; self.frames = frames
        super.init(frame: .zero); wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    deinit { timer?.invalidate() }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate(); timer = nil
        guard window != nil else { return }
        let tick = Timer(timeInterval: 6, repeats: true) { [weak self] _ in if self?.window?.isVisible == true { self?.needsDisplay = true } }
        RunLoop.main.add(tick, forMode: .common); timer = tick
    }
    override func draw(_ dirtyRect: NSRect) {
        let (scale, w, h, low) = CloseUp.fit(bounds.size)
        if w < 20 || h < 60 { return }
        let now = Date(), look = people[0].look, c = look.customization
        let floor = low + CGFloat(h - CloseUp.floor) * scale, rail = floor - CGFloat(CloseUp.wainscot) * scale
        func fill(_ color: NSColor, _ r: NSRect) { color.setFill(); r.fill() }
        let shade = c?.themeColor("shade") ?? PetWindow.wainscotShade
        fill(c?.themeColor("wall") ?? PetWindow.wall, bounds)
        fill(c?.themeColor("wainscot") ?? PetWindow.wainscot, NSRect(x: 0, y: rail, width: bounds.width, height: bounds.height - rail))
        fill(c?.themeColor("rail") ?? PetWindow.wainscotRail, NSRect(x: 0, y: rail, width: bounds.width, height: scale))
        fill(shade, NSRect(x: 0, y: rail + scale, width: bounds.width, height: scale))
        for x in stride(from: 6 * scale, to: bounds.width, by: 12 * scale) { fill(shade, NSRect(x: x, y: rail + 2 * scale, width: max(1, (scale / 2).rounded(.down)), height: CGFloat(CloseUp.wainscot - 4) * scale)) }
        Customization.drawFloor(NSRect(x: 0, y: floor, width: bounds.width, height: bounds.height - floor), scale, c?.on("floor") == true, fill: c?.themeColor("floor"), seam: c?.themeColor("seam"), tile: c?.floorTile)
        let sky = PetWindow.skyAt(now), season = PetWindow.seasonNow(now)
        let wide = w * 56 / 100, high = h - CloseUp.floor - CloseUp.wainscot - 3 - 17, left = CGFloat((w - wide) / 2) * scale, top = low + 17 * scale
        Sprites.drawWindow(wide, high, sky: sky, season: season, left: left, top: top, scale: scale, scene: scene, drift: Int(now.timeIntervalSince1970 / 6) % 100_000, frame: frames)
        Sprites.drawMonthDecor(wide, sky: sky, season: season, month: Calendar.current.component(.month, from: now), left: left, top: top, scale: scale)
        let hanging = c?.drawWindowDecor(look, NSRect(x: left, y: top, width: CGFloat(wide) * scale, height: CGFloat(high) * scale), pixel: scale) ?? 0
        if let c { c.drawClock(look, 4 * scale, max(top, hanging), scale / 2, now) } else {
            let time = Calendar.current.dateComponents([.hour, .minute], from: now)
            Sprites.drawClock(time.hour ?? 0, time.minute ?? 0, left: 4 * scale, top: top, scale: scale / 2)
        }
        let side = w * 22 / 100, board = NSRect(x: CGFloat(side) * scale, y: low + 2 * scale, width: CGFloat(w - side * 2) * scale, height: 12 * scale), slate = board.insetBy(dx: scale, dy: scale)
        fill(PetWindow.ink, board.insetBy(dx: -1, dy: -1)); fill(c?.boardColor("wood") ?? PetWindow.wood, board); fill(c?.boardColor("slate") ?? PetWindow.slate, slate)
        // The chalkboard keeps its own letters, like the one behind the desks.
        drawLine(people.map(\.name).joined(separator: " · ") + "의 교실", font: .boldSystemFont(ofSize: 5.5 * scale), color: PetWindow.chalk, in: slate)
    }
}

final class CloseUpStage: NSView {
    private static let hellos = ["안녕 !", "오늘도 화이팅 !", "헤헤", "같이 있으니까 좋다 !"]
    private let people: [CloseUpPerson], pets: [(pet: Animal, home: Double)]
    private let started = Date()
    private var skipped = 0.0, timer: Timer?, tracking: NSTrackingArea?
    private var t: Double { Date().timeIntervalSince(started) + skipped }
    // The last one clicked: people first, then pets; what they say and since when.
    private var clicked = -1, turn = 0, clickedAt = -9.0, words = ""
    private var hits: [(at: NSRect, who: Int)] = []
    var said: String { t - clickedAt < 2.5 ? words : "" }
    override var isFlipped: Bool { true }

    init(_ people: [CloseUpPerson]) {
        self.people = people
        // Beside their owner: the first on the outer side, the second on the inner.
        var all: [(pet: Animal, home: Double)] = []
        for (who, p) in people.enumerated() { for (i, pet) in p.pets.enumerated() { all.append((pet.atDesk, CloseUp.home(who, people.count) + ((who == 0) == (i == 0) ? -0.16 : 0.16))) } }
        pets = all
        super.init(frame: .zero); wantsLayer = true
        setAccessibilityElement(true); setAccessibilityRole(.image); setAccessibilityLabel(people.map(\.name).joined(separator: ", ") + " 크게 보기")
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    deinit { timer?.invalidate() }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate(); timer = nil
        guard window != nil else { return }
        let tick = Timer(timeInterval: 0.06, repeats: true) { [weak self] _ in if self?.window?.isVisible == true { self?.needsDisplay = true } }
        tick.tolerance = 0.02
        RunLoop.main.add(tick, forMode: .common); timer = tick
    }
    /// The self-check's clock and hand.
    var seconds: Double { t }
    func skip(_ seconds: Double) { skipped += seconds; needsDisplay = true }
    func find(_ who: Int) -> NSPoint? { hits.first { $0.who == who }.map { NSPoint(x: $0.at.midX, y: $0.at.midY) } }
    private func under(_ at: NSPoint) -> Int? { hits.last { $0.at.contains(at) }?.who }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    override func mouseMoved(with event: NSEvent) { (under(convert(event.locationInWindow, from: nil)) != nil ? NSCursor.pointingHand : .arrow).set() }
    override func mouseDown(with event: NSEvent) { press(convert(event.locationInWindow, from: nil)) }
    func press(_ at: NSPoint) {
        guard let who = under(at) else { return }
        clicked = who; clickedAt = t; turn += 1
        if who >= people.count {
            let pet = pets[who - people.count].pet
            words = (pet.name.isEmpty ? pet.art.title : pet.name) + " : " + pet.patLine(turn)
        } else { // only I know why I feel like this: a friend just says hello
            let lines = who == 0 ? Feelings.find(people[0].feeling)?.lines ?? Self.hellos : Self.hellos
            words = people[who].name + " : " + lines[turn % lines.count]
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let now = t, (scale, w, h, low) = CloseUp.fit(bounds.size)
        if w < 20 || h < 60 { return }
        hits = []
        let feet = h - 11, ground = h - 2
        var speaker: NSRect?
        func shown(_ who: Int, _ x: Int, _ y: Int, _ wide: Int, _ high: Int) {
            let at = NSRect(x: CGFloat(x) * scale, y: low + CGFloat(y) * scale, width: CGFloat(wide) * scale, height: CGFloat(high) * scale)
            hits.append((at, who)); if who == clicked && !said.isEmpty { speaker = at }
        }
        func shadow(_ x: Int, _ y: Int, _ wide: CGFloat) {
            NSColor(srgbRed: 0x24 / 255.0, green: 0x15 / 255.0, blue: 0x0E / 255.0, alpha: 46.0 / 255).setFill()
            NSBezierPath(ovalIn: NSRect(x: (CGFloat(x) - wide / 2) * scale, y: low + CGFloat(y - 2) * scale, width: wide * scale, height: 4 * scale)).fill()
        }
        for (i, p) in people.enumerated() {
            var (at, pose, alt, hop) = CloseUp.person(now, i, people.count); let x = Int((at * Double(w) + 0.5).rounded(.down))
            if i == clicked && now - clickedAt < 1.6 { pose = .cheer; hop = CloseUp.hop(now - clickedAt) }
            // Now and then the feeling shows: its face, and its picture floating up beside the head.
            let since = (now + Double(i) * 5).truncatingRemainder(dividingBy: 12), felt = since < 5 ? Feelings.find(p.feeling) : nil
            let face = felt.map { $0.faces[Int(now / 12) % $0.faces.count] }, blink = (now + Double(i) * 1.7).truncatingRemainder(dividingBy: 4.5) < 0.2
            let layers = Sprites.visitor(p.look, pose, alt: alt, leftHand: i == 1, eyes: blink ? "Closed" : face?.eyes ?? "Open", mouth: face?.mouth)
            let size = Sprites.extent(layers), left = x - 16 - Sprites.dx, top = feet - 35 - hop
            shadow(x, feet, 20)
            Sprites.draw(layers: layers, p.look, left: CGFloat(left) * scale, top: low + CGFloat(top) * scale, scale: scale)
            shown(i, x - 11, top + size.y, 22, 35 - size.y)
            if let felt, since >= 0.5 && since < 4.5 {
                Sprites.drawPlain([Sprites.Layer(felt.icon, 0, 0)], left: CGFloat(x + (i == 0 ? -13 - felt.icon[0].count : 13)) * scale, top: low + CGFloat(feet - 30 - Int(since * 2)) * scale, scale: scale)
            }
        }
        for (i, (pet, home)) in pets.enumerated() {
            var (at, frame, back, hop) = CloseUp.pet(now, i, pets.count, home); let x = Int((at * Double(w) + 0.5).rounded(.down)) - AnimalArt.width / 2
            let patted = people.count + i == clicked ? now - clickedAt : 99
            if patted < 1.5 { frame = "happy"; back = false; hop = CloseUp.hop(patted) }
            // The cushion stays home: they are here to play.
            let top = ground - AnimalArt.height - hop
            shadow(x + AnimalArt.width / 2, ground, 14)
            AnimalArt.drawDesk(pet.with("bed", 0), frame, left: CGFloat(x) * scale, top: low + CGFloat(top) * scale, scale: scale, facingLeft: back, backdrop: false)
            shown(people.count + i, x, top, AnimalArt.width, AnimalArt.height)
            let head = pet.art.head[frame] ?? (x: 8, y: 0)
            for heart in Animal.patHearts(patted) {
                let ox = CGFloat(x + head.x + heart.x) * scale, oy = low + CGFloat(top + head.y - 6 + heart.y) * scale
                if heart.big { Sprites.drawHeart(left: ox - 3 * scale, top: oy - 3 * scale, scale: scale) } else { Sprites.drawArt("HeartSmall", left: ox - 2 * scale, top: oy - 2 * scale, scale: scale) }
            }
        }
        guard let speaker else { return }
        let font = PixelTheme.font(), line = ceil(textWidth(said, font)) + 20
        let bubble = NSRect(x: max(4, min(bounds.width - line - 4, speaker.midX - line / 2)).rounded(), y: max(4, speaker.minY - 30 - (clicked >= people.count ? 9 * scale : scale)).rounded(), width: line, height: 28)
        PixelTheme.frame(bubble, fill: .white); drawLine(said, font: font, color: PetWindow.ink, in: bubble)
    }
}
