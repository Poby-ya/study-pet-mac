import AppKit

/// Someone in the close-up: how they look and feel, and their pets (none, one or two).
struct CloseUpPerson {
    var name: String, look: Look, feeling = 0
    var pets: [Animal] = []
    var scene = 0, frame = 0
    static func background(_ look: Look, _ scene: Int, _ frame: Int) -> [String:Int] {
        let c = look.customization ?? Customization.legacy(look)
        var data = ["scene":scene, "frame":frame]
        for slot in Customization.categories where slot.group == "classroom" && c.on(slot.key) { data[slot.key] = c.value(slot.key) }
        return data
    }
    static func host(_ mate: Member) -> CloseUpPerson {
        let look = mate.look, c = look.customization ?? Customization.legacy(look)
        func read(_ key: String) -> Int { mate.backdrop?[key] as? Int ?? -1 }
        for slot in Customization.categories where slot.group == "classroom" && slot.values.contains(read(slot.key)) {
            c.slots[slot.key] = Customization.Choice(enabled:true, value:read(slot.key))
        }
        func index(_ key: String, _ count: Int) -> Int { (0..<count).contains(read(key)) ? read(key) : 0 }
        return CloseUpPerson(name: mate.name, look: look.withCustomization(c), feeling: mate.feeling,
            pets: [mate.animal, mate.secondAnimal].compactMap { $0 }, scene: index("scene", Sprites.windowScenes), frame: index("frame", Sprites.windowFrames))
    }
}

final class CloseUpWindow: NSWindow {
    let stage: CloseUpStage
    private let room: CloseUpRoom
    private var booth: PhotoBooth?
    var owner: Int { room.owner }
    func switchRoom() { room.owner = 1 - room.owner }
    init(_ visitor: CloseUpPerson, _ host: CloseUpPerson, gifts: @escaping () -> Void) {
        let people = [visitor, host]
        stage = CloseUpStage(people); room = CloseUpRoom(people)
        let size = NSSize(width: CloseUp.width * 5, height: CloseUp.height * 5 + 48)
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        title = host.name + "의 교실 놀러가기 · 공부 친구"
        isReleasedWhenClosed = false; dressPixel(); contentMinSize = NSSize(width: 390, height: 378)
        let page = PixelPage(frame: NSRect(origin: .zero, size: size)); contentView = page
        for view in [room, stage] as [NSView] {
            view.frame = NSRect(x:0,y:0,width:size.width,height:size.height-48)
            view.autoresizingMask = [.width, .height]; page.addSubview(view)
        }
        let swap = ClosureButton("교실 바꾸기") { [weak self] in self?.switchRoom() }
        let photo = ClosureButton("인생네컷", kind:.primary) { [weak self] in
            guard let self else { return }
            self.booth?.close()
            self.booth = PhotoBooth(people); self.booth?.makeKeyAndOrderFront(nil)
        }
        let give = ClosureButton("선물하기", gifts)
        let buttons = [swap, photo, give]
        var x = (size.width - buttons.reduce(CGFloat(0)) { $0 + $1.frame.width } - 16) / 2
        for button in buttons {
            button.setFrameOrigin(NSPoint(x:x, y:size.height-40)); button.autoresizingMask = [.minXMargin,.maxXMargin,.minYMargin]
            page.addSubview(button); x += button.frame.width + 8
        }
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
    static func home(_ who: Int) -> Double { who == 0 ? 0.27 : 0.73 }
    static func person(_ t: Double, _ who: Int, _ pets: Int) -> (x: Double, pose: Sprites.Visiting, alt: Bool, hop: Int) {
        let u = t.truncatingRemainder(dividingBy: 40), alt = Int(t * 4) % 2 == 0
        let (x, way) = along(u, [(0,0.27),(3,0.27),(5,0.39),(10,0.39),(12,0.27),(24,0.27),(27,0.38),(31,0.38),(34,0.27),(40,0.27)])
        let turn = u - Double(who) * 1.1
        let pose: Sprites.Visiting
        if way != 0 { pose = .walk }
        else if (0.4..<1.5).contains(turn) || (5..<6.5).contains(u) || (17..<18.1).contains(turn) || (pets > 0 && (20..<22).contains(u)) { pose = .wave }
        else if (7..<8).contains(turn) || (28..<29).contains(u) || (pets > 0 && (22..<23).contains(turn)) { pose = .cheer }
        else { pose = .stand }
        return (who == 0 ? x : 1 - x, pose, alt, pose == .cheer ? hop(turn) : 0)
    }
    static func pet(_ t: Double, _ i: Int, _ pets: Int, _ rest: Double) -> (x: Double, frame: String, left: Bool, hop: Int) {
        let u = t.truncatingRemainder(dividingBy: 40), slot = 0.5 + (Double(i) - Double(pets - 1) / 2) * 0.17
        let late = Double(i) * 0.4, side = rest < 0.5 ? 1.0 : -1.0
        let near = rest + side * 0.04, follow = rest + side * 0.15
        let (x, way) = along(u, [(0,rest),(2,rest),(4,slot),(9,slot),(11,rest),(12+late,rest),(14+late,0.91),
            (17+late,0.09),(19+late,rest),(21,rest),(22,near),(24,near),(27.4,follow),(31.4,follow),(34.4,rest),(40,rest)])
        if way != 0 { return (x, Int(t * 8) % 2 == 0 ? "walkA" : "walkB", way < 0, 0) }
        if (4..<5.5).contains(u) { return (x, (Int(u * 4) + i) % 2 == 0 ? "actA" : "actB", x > 0.5, 0) }
        let answer = u - (rest < 0.5 ? 22.5 : 23.1)
        if (6..<7).contains(u-late) || (0..<0.85).contains(answer) || (28..<29).contains(u) { return (x, "happy", x > 0.5, hop(u-late)) }
        if (35..<39).contains(u) { return (x, Int(u) % 2 == 0 ? "sleepA" : "sleepB", x > 0.5, 0) }
        return (x, (t + Double(i) * 1.7).truncatingRemainder(dividingBy: 4.5) < 0.25 ? "blink" : "sit", x > 0.5, 0)
    }
    static func hop(_ t: Double) -> Int { Int((abs(sin(.pi * t * 2)) * 4).rounded(.down)) }
    /// How many screen points a drawing pixel takes, the room in those pixels, and the odd points left over at the top of the wall.
    static func fit(_ size: NSSize) -> (scale: CGFloat, w: Int, h: Int, low: CGFloat) {
        let scale = max(1, min(size.width / CGFloat(width), size.height / CGFloat(height)).rounded(.down)), h = Int(size.height / scale)
        return (scale, Int((size.width / scale).rounded(.up)), h, size.height - CGFloat(h) * scale)
    }
}

/// The selected classroom without its desks: chalkboard, window, clock, what hangs on the walls, and more floor to play on.
/// Its own layer: only the view outside moves, every six seconds.
final class CloseUpRoom: NSView {
    private let people: [CloseUpPerson]
    var owner = 1 { didSet { needsDisplay = true } }
    private var timer: Timer?
    override var isFlipped: Bool { true }
    init(_ people: [CloseUpPerson]) {
        self.people = people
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
        let now = Date(), look = people[owner].look, c = look.customization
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
        Sprites.drawWindow(wide, high, sky: sky, season: season, left: left, top: top, scale: scale, scene: people[owner].scene, drift: Int(now.timeIntervalSince1970 / 6) % 100_000, frame: people[owner].frame)
        Sprites.drawMonthDecor(wide, sky: sky, season: season, month: Calendar.current.component(.month, from: now), left: left, top: top, scale: scale)
        let hanging = c?.drawWindowDecor(look, NSRect(x: left, y: top, width: CGFloat(wide) * scale, height: CGFloat(high) * scale), pixel: scale) ?? 0
        if let c { c.drawClock(look, 4 * scale, max(top, hanging), scale / 2, now) } else {
            let time = Calendar.current.dateComponents([.hour, .minute], from: now)
            Sprites.drawClock(time.hour ?? 0, time.minute ?? 0, left: 4 * scale, top: top, scale: scale / 2)
        }
        let side = w * 22 / 100, board = NSRect(x: CGFloat(side) * scale, y: low + 2 * scale, width: CGFloat(w - side * 2) * scale, height: 12 * scale), slate = board.insetBy(dx: scale, dy: scale)
        fill(PetWindow.ink, board.insetBy(dx: -1, dy: -1)); fill(c?.boardColor("wood") ?? PetWindow.wood, board); fill(c?.boardColor("slate") ?? PetWindow.slate, slate)
        // The chalkboard keeps its own letters, like the one behind the desks.
        drawLine(owner == 0 ? "내 교실" : people[owner].name + "의 교실", font: .boldSystemFont(ofSize: 5.5 * scale), color: PetWindow.chalk, in: slate)
    }
}

final class CloseUpStage: NSView {
    private static let lines = [["잠깐 놀러 왔어", "뭐 공부해?", "나도 좀 쉬어야지", "이따 같이 하자"],
                                ["왔어?", "여기 앉아", "잠깐 쉬는 중이야", "한 장만 더 보고"]]
    private let people: [CloseUpPerson], pets: [(pet: Animal, home: Double)]
    private let started = Date()
    private var skipped = 0.0, timer: Timer?, tracking: NSTrackingArea?
    private var t: Double { Date().timeIntervalSince(started) + skipped }
    // The last one clicked: people first, then pets; what they say and since when.
    private var clicked = -1, turns = Array(repeating: 0, count: 6), clickedAt = -9.0, words = ""
    private var hits: [(at: NSRect, who: Int)] = []
    var said: String { t - clickedAt < 2.5 ? words : "" }
    override var isFlipped: Bool { true }

    init(_ people: [CloseUpPerson]) {
        self.people = people
        // Beside their owner: the first on the outer side, the second on the inner.
        var all: [(pet: Animal, home: Double)] = []
        for (who, p) in people.enumerated() { for (i, pet) in p.pets.enumerated() { all.append((pet.atDesk, CloseUp.home(who) + ((who == 0) == (i == 0) ? -0.16 : 0.16))) } }
        pets = all
        super.init(frame: .zero); wantsLayer = true
        setAccessibilityElement(true); setAccessibilityRole(.image); setAccessibilityLabel(people.map(\.name).joined(separator: ", ") + " 교실 놀러가기")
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
        clicked = who; clickedAt = t; let turn = turns[who]; turns[who] += 1
        if who >= people.count {
            let pet = pets[who - people.count].pet
            words = (pet.name.isEmpty ? pet.art.title : pet.name) + " : " + [pet.sound, "한 번 더?", "졸려…"][turn % 3]
        } else {
            words = people[who].name + " : " + Self.lines[who][turn % Self.lines[who].count]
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
            var (at, pose, alt, hop) = CloseUp.person(now, i, pets.count)
            var x = Int((at * Double(w) + 0.5).rounded(.down))
            let u = now.truncatingRemainder(dividingBy:40)
            let approach = max(0, min(1, min((u - 3) / 2, (12 - u) / 2)))
            x += (i == 0 ? 1 : -1) * Int(((Double(w) * 0.11 - 12) * approach).rounded())
            let elapsed = now - clickedAt
            if clicked < 2 && (0..<0.9).contains(elapsed - (i == clicked ? 0 : 0.55)) { pose = .wave; hop = 0 }
            else if clicked >= 2 && elapsed < 1.5 && (pets[clicked - 2].home < 0.5) == (i == 0) { pose = .cheer; hop = 0 }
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
        if (5.2..<6.4).contains(now.truncatingRemainder(dividingBy: 40)) {
            Sprites.drawHeart(left: CGFloat(w/2 - 3) * scale, top: low + CGFloat(feet-40) * scale, scale: scale)
        }
        for (i, (pet, home)) in pets.enumerated() {
            var (at, frame, back, hop) = CloseUp.pet(now, i, pets.count, home); let x = Int((at * Double(w) + 0.5).rounded(.down)) - AnimalArt.width / 2
            let patted = people.count + i == clicked ? now - clickedAt : 99
            if clicked >= 0 && patted == 99 && (0.55..<1.45).contains(now - clickedAt) &&
                (clicked < 2 ? (home < 0.5) == (clicked == 0) : (clicked - 1) % pets.count == i) {
                frame = "happy"; hop = CloseUp.hop(now - clickedAt)
            }
            if patted < 1.5 { frame = "happy"; back = false; hop = CloseUp.hop(patted) }
            // The cushion stays home: they are here to play.
            let top = ground - AnimalArt.height - hop
            shadow(x + AnimalArt.width / 2, ground, 14)
            AnimalArt.drawDesk(pet.with("bed", 0), frame, left: CGFloat(x) * scale, top: low + CGFloat(top) * scale, scale: scale, facingLeft: back, backdrop: false)
            shown(people.count + i, x, top, AnimalArt.width, AnimalArt.height)
            let head = pet.art.head[frame] ?? (x: 8, y: 0)
            for heart in Animal.patHearts(patted) {
                let ox = CGFloat(x + (back ? AnimalArt.width - 1 - head.x : head.x) + heart.x) * scale, oy = low + CGFloat(top + head.y - 6 + heart.y) * scale
                if heart.big { Sprites.drawHeart(left: ox - 3 * scale, top: oy - 3 * scale, scale: scale) } else { Sprites.drawArt("HeartSmall", left: ox - 2 * scale, top: oy - 2 * scale, scale: scale) }
            }
        }
        let relay = (now.truncatingRemainder(dividingBy:40) - 6) / 0.4
        if pets.count > 1 && relay >= 0 && relay < Double(pets.count-1) {
            let cx = (0.5 + (relay - Double(pets.count-1)/2) * 0.17) * Double(w)
            let cy = Double(ground-AnimalArt.height-6) - 6 * abs(sin(relay * .pi))
            Sprites.drawArt("HeartSmall",left:CGFloat(cx.rounded()-2)*scale,top:low+CGFloat(cy.rounded())*scale,scale:scale)
        }
        guard let speaker else { return }
        let font = PixelTheme.font(), line = min(bounds.width-8,ceil(textWidth(said, font)) + 20)
        let bubble = NSRect(x: max(4, min(bounds.width - line - 4, speaker.midX - line / 2)).rounded(), y: max(4, speaker.minY - 30 - (clicked >= people.count ? 9 * scale : scale)).rounded(), width: line, height: 28)
        PixelTheme.frame(bubble, fill: .white); drawLine(said, font: font, color: PetWindow.ink, in: bubble)
    }
}
