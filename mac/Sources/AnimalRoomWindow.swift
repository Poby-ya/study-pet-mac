import AppKit

/// A button or checkbox that runs a closure: the pet room builds its rows anew on every change.
final class ClosureButton: NSButton {
    private var run: () -> Void = {}
    convenience init(_ title: String, checkbox: Bool = false, on: Bool = false, _ run: @escaping () -> Void) {
        if checkbox { self.init(checkboxWithTitle: title, target: nil, action: nil); state = on ? .on : .off }
        else { self.init(title: title, target: nil, action: nil); bezelStyle = .rounded }
        self.run = run; target = self; action = #selector(clicked)
        sizeToFit()
    }
    @objc private func clicked() { run() }
}

enum PetText {
    static let gold = Sprites.color(0xFFC83D), board = Sprites.color(0x2F5D50), edge = Sprites.color(0xEADFCB)
    /// Text whose ★ is gold, as Windows draws its little star.
    static func starred(_ text: String, font: NSFont, color: NSColor) -> NSAttributedString {
        let out = NSMutableAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        var at = text.startIndex
        while let range = text.range(of: AnimalShop.star, range: at..<text.endIndex) { out.addAttribute(.foregroundColor, value: gold, range: NSRange(range, in: text)); at = range.upperBound }
        return out
    }
    static func grouped(_ n: Int) -> String { let f = NumberFormatter(); f.numberStyle = .decimal; return f.string(from: NSNumber(value: n)) ?? String(n) }
}

/// A pet up close, always moving: a little room with the pet on its rug, its name, and what the
/// window puts in the corners. Ticks only while it is in a window (Windows: AnimalStage).
/// It answers the pointer (2026-12-06: more to do with a pet up close): it looks toward it; a click makes it hop
/// with hearts and its voice; stroking it (press and drag over it) shuts its eyes and leans it into the hand.
final class AnimalStage: NSView {
    var animal: Animal?
    var caption = "", corner = ""
    var fullness = true, bowlOut = true
    var mini = false // the desk's pixel pet, in its desk outfit, instead of the picture up close
    /// The pet's name on a little plate beside it (user, 2026-12-06: the name by the pet, not in the tab below);
    /// clicking it renames when nameClicked is set.
    var nameTag = false
    var nameClicked: (() -> Void)?
    /// Its bowl clicked: a meal (the pet room). Nil where the bowl is only to look at (a friend's pet).
    var bowlClicked: (() -> Void)?
    /// A line under the title saying what it answers to, until it has been touched.
    var hint = ""
    private(set) var nameRect = NSRect.zero
    private var timer: Timer?
    private let started = Date()
    private var happyAt = -99.0
    override var isFlipped: Bool { true }
    private var elapsed: Double { Date().timeIntervalSince(started) + 1.5 } // not opening on a blink
    private var pointer: NSPoint?, look = CGPoint.zero
    private var pressed = false, touched = false, last = NSPoint.zero, travel: CGFloat = 0
    private var strokeAt = -99.0, strokeFrom = -99.0, heartAt = -99.0
    private var hearts: [(at: NSPoint, born: Double, size: CGFloat, drift: CGFloat)] = []
    private var said = "", saidAt = -99.0
    private var petRect = NSRect.zero, bowlRect = NSRect.zero, headAt = NSPoint.zero
    private var tracking: NSTrackingArea?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate(); timer = nil
        guard window != nil else { return }
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in if self?.window?.isVisible == true { self?.needsDisplay = true } }
        RunLoop.main.add(t, forMode: .common); timer = t
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    override func resetCursorRects() {
        addCursorRect(petRect, cursor: .pointingHand)
        if bowlClicked != nil { addCursorRect(bowlRect, cursor: .pointingHand) }
        if nameClicked != nil && nameTag { addCursorRect(nameRect, cursor: .pointingHand) }
    }
    /// A hop and a burst of hearts (from `from`, else over its head).
    func happy(from: NSPoint? = nil) {
        let now = elapsed; happyAt = now
        let at = from.map { NSPoint(x: $0.x, y: $0.y - 18) } ?? NSPoint(x: headAt.x, y: headAt.y - 36)
        for i in 0..<5 { hearts.append((at, now + Double(i) * 0.05, i == 2 ? 22 : CGFloat(13 + i % 2 * 3), CGFloat(i - 2) / 2)) }
        needsDisplay = true
    }
    private func say(_ text: String) { said = text; saidAt = elapsed }
    private var stroking: Bool { travel >= 14 }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if let rename = nameClicked, nameTag, nameRect.contains(p) { rename(); return }
        if let feed = bowlClicked, bowlRect.contains(p) { feed(); return }
        pressed = true; touched = true; last = p; travel = 0; strokeFrom = -99
    }
    override func mouseDragged(with event: NSEvent) { moved(convert(event.locationInWindow, from: nil)) }
    override func mouseMoved(with event: NSEvent) { moved(convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) { pointer = nil }
    private func moved(_ p: NSPoint) {
        pointer = p
        guard pressed else { return }
        travel += hypot(p.x - last.x, p.y - last.y); last = p
        guard stroking, petRect.contains(p), let a = animal else { return }
        let now = elapsed
        if strokeFrom < 0 { strokeFrom = now }
        strokeAt = now
        if now - heartAt > 0.22 { heartAt = now; hearts.append((NSPoint(x: p.x, y: p.y - 12), now, 14, CGFloat(sin(now * 7)) * 0.5)) }
        if now - strokeFrom > 0.8 && now - saidAt > 3 { say(a.sound + "~ ♡") }
    }
    override func mouseUp(with event: NSEvent) {
        guard pressed else { return }
        pressed = false
        if stroking { return }
        let p = convert(event.locationInWindow, from: nil)
        happy(from: petRect.contains(p) ? p : nil)
        if let a = animal { say(a.sound + " !") }
    }
    /// Pictures of a click and a stroke for the self-test: what they leave on the stage `age` seconds on.
    func poke(_ at: NSPoint, age: Double) { happy(from: at); if let a = animal { say(a.sound + " !") }; self.age(age) }
    func stroke(_ at: NSPoint, age: Double) {
        let now = elapsed; strokeAt = now + age; strokeFrom = now - 1; heartAt = now
        for i in 0..<4 { hearts.append((NSPoint(x: at.x - CGFloat(i) * 14, y: at.y + CGFloat(i) * 4), now - Double(i) * 0.22, 12, (CGFloat(i % 2) - 0.5) * 0.5)) }
        pointer = at; look = CGPoint(x: 0.6, y: 0)
        if let a = animal { say(a.sound + "~ ♡") }
        self.age(age)
    }
    private func age(_ age: Double) { happyAt -= age; saidAt -= age; hearts = hearts.map { (at: $0.at, born: $0.born - age, size: $0.size, drift: $0.drift) }; needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height, floorY = h * 0.74
        Sprites.color(0xFCF1E2).setFill(); NSRect(x: 0, y: 0, width: w, height: floorY).fill()
        Sprites.color(0xF6E2CB).setFill()
        var y: CGFloat = 14
        while y < floorY - 6 {
            var x = CGFloat(Int(y / 28) % 2) * 14 + 10
            while x < w { NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 5, height: 5)).fill(); x += 28 }
            y += 28
        }
        Sprites.color(0xE9C89C).setFill(); NSRect(x: 0, y: floorY, width: w, height: h - floorY).fill()
        let seam = NSBezierPath(); seam.lineWidth = 2; Sprites.color(0xD8B080).setStroke()
        seam.move(to: NSPoint(x: 0, y: floorY)); seam.line(to: NSPoint(x: w, y: floorY))
        var x: CGFloat = 40
        while x < w { seam.move(to: NSPoint(x: x, y: floorY + (h - floorY) / 2)); seam.line(to: NSPoint(x: x + 30, y: floorY + (h - floorY) / 2)); x += 90 }
        seam.stroke()
        let size = min(h * 0.88, w * 0.62)
        let box = NSRect(x: (w - size) / 2, y: h - size * 1.04, width: size, height: size) // its bowl and cushion stay in the room
        NSColor(srgbRed: 0xD9 / 255.0, green: 0x8F / 255.0, blue: 0x6A / 255.0, alpha: 70 / 255.0).setFill()
        NSBezierPath(ovalIn: NSRect(x: box.minX + size * 0.12, y: box.maxY - size * 0.09, width: size * 0.76, height: size * 0.1)).fill()
        let t = elapsed
        let pet = NSRect(x: box.minX + size * 0.2, y: box.minY + size * 0.12, width: size * 0.6, height: size * 0.84)
        let bowl = bowlOut && !mini ? NSRect(x: box.minX + size * 0.72, y: box.minY + size * 0.84, width: size * 0.26, height: size * 0.15) : .zero
        if pet != petRect || bowl != bowlRect { petRect = pet; bowlRect = bowl; window?.invalidateCursorRects(for: self) }
        headAt = NSPoint(x: box.minX + size * 0.5, y: box.minY + size * 0.3)
        // Its eyes follow the pointer, easing there.
        var target = CGPoint.zero
        if let p = pointer, !mini { target = CGPoint(x: max(-1, min(1, (p.x - headAt.x) / (size * 0.45))), y: max(-1, min(1, (p.y - headAt.y - size * 0.1) / (size * 0.45)))) }
        look = CGPoint(x: look.x + (target.x - look.x) * 0.18, y: look.y + (target.y - look.y) * 0.18)
        let ink = PetWindow.ink
        if let a = animal {
            let now = Int64(Date().timeIntervalSince1970)
            let mood = now - a.fedAt >= 0 && now - a.fedAt < 4 ? "eat" : t - strokeAt < 0.4 ? "pat" : t - happyAt < 1.6 ? "happy" : a.hunger(now) == 2 ? "sad" : "idle"
            if mini { drawMini(a.atDesk, now: now, t: t, box: box) }
            else { AnimalPortrait.draw(a, mood: mood, t: t, since: t - happyAt, box: box, bowlOut: bowlOut, look: look) }
            if fullness {
                let full = a.fullness(now)
                let bar = NSRect(x: 62, y: 46, width: 100, height: 10)
                ("배부름" as NSString).draw(at: NSPoint(x: 12, y: bar.minY - 4), withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: ink])
                NSColor(white: 1, alpha: 160 / 255.0).setFill(); bar.fill()
                (full > 0.66 ? Sprites.color(0x6CC47E) : full > 0 ? Sprites.color(0xF5B82E) : Sprites.color(0xE8505B)).setFill()
                NSRect(x: bar.minX, y: bar.minY, width: bar.width * CGFloat(max(0.04, full)), height: bar.height).fill()
                ink.setStroke(); NSBezierPath(rect: bar).stroke()
            }
        }
        if nameTag, let named = animal { drawNameTag(named.name, box: box) }
        drawHearts(t)
        drawSaid(t, box: box)
        if !hint.isEmpty && !touched && !mini {
            (hint as NSString).draw(at: NSPoint(x: 12, y: fullness ? 64 : 36), withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: Sprites.color(0x9A806A)])
        }
        let title = NSFont.boldSystemFont(ofSize: 15)
        (caption as NSString).draw(at: NSPoint(x: 12, y: 10), withAttributes: [.font: title, .foregroundColor: ink])
        let right = PetText.starred(corner, font: title, color: ink)
        right.draw(at: NSPoint(x: w - right.size().width - 12, y: 10))
        if mini { ("책상 위 모습" as NSString).draw(at: NSPoint(x: 12, y: h - 22), withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: ink]) }
    }

    private static func pop(_ v: Double) -> CGFloat { let x = min(1, max(0, v)) - 1; return CGFloat(1 + 2.70158 * x * x * x + 1.70158 * x * x) } // overshoots a little
    /// Hearts that pop, sway up and fade, over 1.3 s.
    private func drawHearts(_ t: Double) {
        hearts.removeAll { t - $0.born > 1.3 }
        for heart in hearts {
            let age = t - heart.born
            if age < 0 { continue }
            let x = heart.at.x + heart.drift * 40 * CGFloat(min(1, age * 2.4)) + CGFloat(sin(age * 6 + Double(heart.drift) * 5)) * 5
            Self.heart(at: NSPoint(x: x, y: heart.at.y - 64 * CGFloat(age)), size: heart.size * Self.pop(age / 0.22), alpha: age > 0.8 ? CGFloat(1 - (age - 0.8) / 0.5) : 1)
        }
    }
    /// A plump pink heart, outlined like the pet and with a glint, `size` wide, centred at c (Windows: AnimalStage.Heart).
    static func heart(at c: NSPoint, size: CGFloat, alpha: CGFloat) {
        guard size > 0.5, alpha > 0 else { return }
        let s = size / 2, path = NSBezierPath()
        path.move(to: NSPoint(x: c.x, y: c.y + s * 0.9))
        path.curve(to: NSPoint(x: c.x - s, y: c.y - s * 0.25), controlPoint1: NSPoint(x: c.x - s * 0.4, y: c.y + s * 0.55), controlPoint2: NSPoint(x: c.x - s, y: c.y + s * 0.2))
        path.curve(to: NSPoint(x: c.x, y: c.y - s * 0.45), controlPoint1: NSPoint(x: c.x - s, y: c.y - s * 0.85), controlPoint2: NSPoint(x: c.x - s * 0.2, y: c.y - s * 0.95))
        path.curve(to: NSPoint(x: c.x + s, y: c.y - s * 0.25), controlPoint1: NSPoint(x: c.x + s * 0.2, y: c.y - s * 0.95), controlPoint2: NSPoint(x: c.x + s, y: c.y - s * 0.85))
        path.curve(to: NSPoint(x: c.x, y: c.y + s * 0.9), controlPoint1: NSPoint(x: c.x + s, y: c.y + s * 0.2), controlPoint2: NSPoint(x: c.x + s * 0.4, y: c.y + s * 0.55))
        path.close()
        Sprites.color(0xFF6F91).withAlphaComponent(alpha).setFill(); path.fill()
        path.lineWidth = max(1.2, size * 0.08); path.lineJoinStyle = .round
        Sprites.color(0x4B3530).withAlphaComponent(alpha).setStroke(); path.stroke()
        NSColor(white: 1, alpha: alpha * 0.9).setFill()
        NSBezierPath(ovalIn: NSRect(x: c.x - s * 0.66, y: c.y - s * 0.62, width: s * 0.42, height: s * 0.3)).fill()
    }
    /// What it says, in a bubble by its cheek, up and right, for 1.8 s.
    private func drawSaid(_ t: Double, box: NSRect) {
        let age = t - saidAt
        guard !said.isEmpty, age >= 0, age <= 1.8 else { return }
        let alpha: CGFloat = age > 1.4 ? CGFloat(1 - (age - 1.4) / 0.4) : 1
        let words = NSAttributedString(string: said, attributes: [.font: NSFont.boldSystemFont(ofSize: 14), .foregroundColor: PetWindow.ink.withAlphaComponent(alpha)])
        let size = words.size()
        let tip = NSPoint(x: box.minX + box.width * 0.68, y: box.minY + box.height * 0.3)
        var r = NSRect(x: tip.x + 4, y: tip.y - size.height - 18, width: size.width + 18, height: size.height + 8)
        if r.maxX > bounds.width - 6 { r.origin.x = bounds.width - 6 - r.width }
        if r.minY < 30 { r.origin.y = 30 }
        NSGraphicsContext.saveGraphicsState()
        let pop = Self.pop(age / 0.15), move = NSAffineTransform()
        move.translateX(by: tip.x, yBy: tip.y); move.scale(by: pop); move.translateX(by: -tip.x, yBy: -tip.y); move.concat()
        let edge = Sprites.color(0x4B3530).withAlphaComponent(alpha)
        let bubble = NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5); bubble.lineWidth = 2
        NSColor(white: 1, alpha: alpha).setFill(); bubble.fill(); edge.setStroke(); bubble.stroke()
        let tail = NSBezierPath(); tail.move(to: NSPoint(x: r.minX + 12, y: r.maxY - 1.5)); tail.line(to: tip); tail.line(to: NSPoint(x: r.minX + 22, y: r.maxY - 1.5)); tail.close()
        tail.fill() // over the bubble's edge where the tail leaves it
        let sides = NSBezierPath(); sides.lineWidth = 2; sides.lineJoinStyle = .round
        sides.move(to: NSPoint(x: r.minX + 12, y: r.maxY)); sides.line(to: tip); sides.line(to: NSPoint(x: r.minX + 22, y: r.maxY)); sides.stroke()
        words.draw(at: NSPoint(x: r.minX + 9, y: r.minY + 4))
        NSGraphicsContext.restoreGraphicsState()
    }

    /// A wooden plate on the floor left of the pet, like the desk's name plate; "이름 짓기" before it has one.
    private func drawNameTag(_ name: String, box: NSRect) {
        let text = (name.isEmpty ? "이름 짓기" : name) + (nameClicked != nil ? "  ✎" : "")
        let words = NSAttributedString(string: text, attributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: name.isEmpty ? Sprites.color(0x9A7050) : PetWindow.ink])
        let size = words.size()
        var tag = NSRect(x: box.minX + box.width * 0.2 - size.width - 18, y: box.minY + box.height * 0.62, width: size.width + 16, height: size.height + 8)
        if tag.minX < 8 { tag.origin.x = 8 }
        nameRect = tag
        let stand = NSBezierPath(); stand.lineWidth = 3; Sprites.color(0xA86E42).setStroke()
        stand.move(to: NSPoint(x: tag.midX, y: tag.maxY)); stand.line(to: NSPoint(x: tag.midX, y: tag.maxY + 10)); stand.stroke()
        let plate = NSBezierPath(roundedRect: tag, xRadius: 6, yRadius: 6)
        Sprites.color(0xF4D6A4).setFill(); plate.fill()
        plate.lineWidth = 2; Sprites.color(0x7A4E36).setStroke(); plate.stroke()
        words.draw(at: NSPoint(x: tag.minX + 8, y: tag.minY + 4))
    }

    /// As at the desk, sitting where it is (no strolls), whole pixels: its bowl out if it has one of its own.
    private func drawMini(_ a: Animal, now: Int64, t: Double, box: NSRect) {
        let scale = max(1, (min(box.height * 0.5 / CGFloat(AnimalArt.height), box.width * 0.7 / CGFloat(AnimalArt.width))).rounded(.down))
        let frame = Animal.frame(t, seed: 0, mode: 0, sinceFed: Double(now - a.fedAt), sincePat: t - happyAt, hungry: a.hunger(now) == 2, focus: false)
        let eating = frame.hasPrefix("eat")
        let layers = AnimalArt.layers(a, frame, bowl: eating || frame == "lie" || a.bowl != 0, food: eating, twinkle: a.sparkles ? Animal.twinkle(t, seed: 0) : 0)
        Sprites.drawPlain(layers, left: (box.minX + (box.width - CGFloat(AnimalArt.width) * scale) / 2).rounded(.down),
                          top: (box.maxY - box.height * 0.06 - CGFloat(AnimalArt.height) * scale).rounded(.down), scale: scale)
    }
}

/// One choice in the pet room: a thing to wear, a treat, or a pet itself, with a line or two under it.
final class AnimalCell: NSView {
    var slot = "", id = 0
    var pet: Animal?
    var caption = "", note = ""
    var selected = false, dim = false
    /// On the pet for a look (not mine yet): pink. Tick: what it has on, or the pet I have.
    var trying = false, tick = false
    var clicked: () -> Void = {}
    override var isFlipped: Bool { true }
    init() { super.init(frame: NSRect(x: 0, y: 0, width: 84, height: 100)) }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func mouseDown(with event: NSEvent) { clicked() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 1, dy: 1), pink = Sprites.color(0xE86A8A)
        (trying ? Sprites.color(0xFFEEF2) : selected ? Sprites.color(0xFFF4D6) : NSColor.white).setFill(); r.fill()
        let thick = trying || selected
        let edge = NSBezierPath(rect: r.insetBy(dx: thick ? 1 : 0.5, dy: thick ? 1 : 0.5)); edge.lineWidth = thick ? 2 : 1
        if trying { edge.setLineDash([3, 2], count: 2, phase: 0) }
        (trying ? pink : selected ? PetText.board : PetText.edge).setStroke(); edge.stroke()
        if tick {
            // A tick in a green dot, top right.
            let d: CGFloat = 18, dot = NSRect(x: bounds.width - d - 5, y: 5, width: d, height: d)
            PetText.board.setFill(); NSBezierPath(ovalIn: dot).fill()
            let mark = NSBezierPath(); mark.lineWidth = 2; mark.lineCapStyle = .round; mark.lineJoinStyle = .round
            mark.move(to: NSPoint(x: dot.minX + d * 0.27, y: dot.minY + d * 0.52)); mark.line(to: NSPoint(x: dot.minX + d * 0.44, y: dot.minY + d * 0.7)); mark.line(to: NSPoint(x: dot.minX + d * 0.74, y: dot.minY + d * 0.34))
            NSColor.white.setStroke(); mark.stroke()
        }
        let icon = NSRect(x: 8, y: 6, width: bounds.width - 16, height: bounds.height - 44)
        if let pet {
            AnimalPortrait.draw(pet, mood: "idle", t: 1.5, since: 99, box: NSRect(x: icon.minX + (icon.width - icon.height) / 2, y: icon.minY, width: icon.height, height: icon.height), bowlOut: false, twinkle: false)
        } else if id == 0 && slot != "bowl" {
            let none = NSAttributedString(string: "없음", attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: Sprites.color(0xA89C90)])
            none.draw(at: NSPoint(x: icon.midX - none.size().width / 2, y: icon.midY - none.size().height / 2))
        } else { AnimalPortrait.drawIcon(slot, id, box: icon) }
        let middle = NSMutableParagraphStyle(); middle.alignment = .center; middle.lineBreakMode = .byTruncatingTail
        (caption as NSString).draw(in: NSRect(x: 2, y: bounds.height - 38, width: bounds.width - 4, height: 18),
                                   withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: dim ? Sprites.color(0xA89C90) : PetWindow.ink, .paragraphStyle: middle])
        let line = PetText.starred(note, font: NSFont.systemFont(ofSize: 10), color: trying ? pink : selected ? PetText.board : dim ? Sprites.color(0xC06A50) : Sprites.color(0x9A701A))
        line.draw(at: NSPoint(x: (bounds.width - line.size().width) / 2, y: bounds.height - 19))
    }
}

/// 펫 바꾸기's ② box: the chosen kind's coats, tinted and framed so they read as belonging to it.
final class TrayView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0xFFF4D6).setFill(); bounds.fill()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1)); edge.lineWidth = 2; PetText.board.setStroke(); edge.stroke()
    }
}

/// The pet room (2026-12-05, like an old avatar room): my pet big, with 꾸미기, 밥·간식 and 펫 바꾸기. Changes apply
/// at once. 꾸미기 shows everything there is to wear, one kind at a time (2026-12-06: the wardrobe and the shop were two
/// tabs, so what I didn't own was out of sight): what I own goes on with a click, the rest is tried on there and
/// bought from the bar at the bottom (Windows: AnimalRoomWindow).
final class AnimalRoomWindow: NSWindow, NSWindowDelegate, NSTextFieldDelegate {
    let stage = AnimalStage()
    private static let pages = ["dress", "food", "pets"]
    private let tabs = NSSegmentedControl(labels: ["꾸미기", "밥·간식", "펫 바꾸기"], trackingMode: .selectOne, target: nil, action: nil)
    private let body = FlippedView()
    private let scroll = NSScrollView()
    private let status = NSTextField(labelWithString: "")
    private let buy = NSButton(title: "", target: nil, action: nil), other = NSButton(title: "", target: nil, action: nil)
    private let minutes: () -> Int
    private var page: String
    private var slot = "hat"  // 꾸미기: the kind of thing shown
    private var pickKind = -1 // 펫 바꾸기: whose designs are shown
    private var nameField: NSTextField? // renaming on the plate
    private var scrollTarget: NSRect?   // a kind just picked: its coats, to bring into view
    /// 펫 바꾸기 showing a kind's coats (the self-test's picture of the picker).
    func pick(_ kind: Int) { pickKind = kind; build() }
    /// 꾸미기 showing one kind of thing (the self-test's picture of the houses).
    func show(_ kind: String) { slot = kind; trying = nil; build() }
    /// 꾸미기: on for a look, not bought or saved; 밥·간식: the treat picked.
    var trying: (slot: String, id: Int)? { didSet { if let t = trying, t.slot != "treat" { slot = t.slot }; rebuild() } }
    /// 꾸미기: dressing it for the desk (the pixel mini) rather than up close.
    var deskOutfit = false { didSet { rebuild() } }
    /// The pet, what it wears or owns changed (already saved): the desk, linked devices and the room follow.
    var changed: () -> Void = {}

    private static var current: Animal? { Animal.parse(Settings.get("animal")) }
    private static var now: Int64 { Int64(Date().timeIntervalSince1970) }
    private static let slotTitles = ["hat": "모자", "neck": "목", "bed": "방석", "bowl": "밥그릇", "house": "집"]
    private static let quiet = Sprites.color(0x8A786A)

    /// `start`: dress, food or pets.
    init(minutes: @escaping () -> Int, start: String = "dress") {
        self.minutes = minutes
        page = Self.current == nil ? "pets" : start
        let height = min(680, (NSScreen.main?.visibleFrame.height ?? 760) - 40)
        super.init(contentRect: NSRect(x: 0, y: 0, width: 640, height: height), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        title = "펫 방"; isReleasedWhenClosed = false; delegate = self; backgroundColor = Planner.paper
        level = .floating // beside the desk, which floats
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: 640, height: height)); contentView = root
        stage.frame = NSRect(x: 0, y: 0, width: 640, height: 250); root.addSubview(stage)
        stage.hint = "눌러 보거나, 누른 채로 쓰다듬어 보세요"
        stage.nameClicked = { [weak self] in self?.editName() }
        stage.bowlClicked = { [weak self] in self?.feed() }
        tabs.target = self; tabs.action = #selector(tabChanged(_:)); tabs.frame = NSRect(x: 16, y: 260, width: 300, height: 28); root.addSubview(tabs)
        scroll.frame = NSRect(x: 0, y: 296, width: 640, height: height - 296 - 52); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.documentView = body; root.addSubview(scroll)
        status.frame = NSRect(x: 16, y: height - 40, width: 350, height: 22); status.textColor = PetWindow.ink; status.lineBreakMode = .byTruncatingTail; root.addSubview(status)
        buy.frame = NSRect(x: 372, y: height - 44, width: 158, height: 30); buy.bezelStyle = .rounded; buy.target = self; buy.action = #selector(buyNow); buy.keyEquivalent = "\r"; root.addSubview(buy)
        other.frame = NSRect(x: 534, y: height - 44, width: 90, height: 30); other.bezelStyle = .rounded; other.target = self; other.action = #selector(otherNow); root.addSubview(other)
        build(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private var balance: Int { AnimalShop.balance(minutes()) }
    private func save(_ a: Animal) { store { try Settings.set("animal", a.code) } }
    /// Writes settings, then tells the app; a settings file that can't be written says so here.
    private func store(_ write: () throws -> Void) {
        do { try write(); changed() }
        catch { let alert = NSAlert(); alert.messageText = "펫 저장 실패"; alert.informativeText = error.localizedDescription; alert.runModal() }
    }
    /// Something changed outside (the desk's menu, a linked device): show it.
    func reload() { rebuild() }
    /// A meal, free whenever (the button, or its bowl clicked).
    private func feed() { guard var fed = Self.current else { return }; fed.fedAt = Self.now; save(fed); rebuild() }

    /// Builds the tab again once the click that changed things has finished (its button goes with the old tab).
    private var queued = false
    private func rebuild() {
        if queued { return }
        queued = true
        DispatchQueue.main.async { [weak self] in guard let self else { return }; self.queued = false; self.build() }
    }
    @objc private func tabChanged(_ sender: NSSegmentedControl) { page = Self.pages[sender.selectedSegment]; trying = nil }
    @objc private func outfitChanged(_ sender: NSSegmentedControl) { trying = nil; deskOutfit = sender.selectedSegment == 1 }
    @objc private func slotChanged(_ sender: NSSegmentedControl) { slot = (deskOutfit ? Animal.slots : Animal.roomSlots)[sender.selectedSegment]; trying = nil }

    // A flowing layout: cells and buttons left to right, wrapping at the width.
    private var cursor = NSPoint(x: 16, y: 10), rowHeight: CGFloat = 0, margin: CGFloat = 16, rightmost: CGFloat = 0
    private var limit: CGFloat { scroll.contentSize.width - margin }
    private func place(_ v: NSView) {
        if cursor.x > margin && cursor.x + v.frame.width > limit { newRow() }
        v.setFrameOrigin(cursor); body.addSubview(v)
        rightmost = max(rightmost, cursor.x + v.frame.width)
        cursor.x += v.frame.width + 8; rowHeight = max(rowHeight, v.frame.height)
    }
    private func newRow(_ gap: CGFloat = 8) { if rowHeight > 0 { cursor.y += rowHeight + gap }; cursor.x = margin; rowHeight = 0 }
    private func label(_ text: String, bold: Bool = false, color: NSColor = PetWindow.ink) -> NSTextField {
        let l = NSTextField(labelWithString: text); l.font = bold ? .boldSystemFont(ofSize: 13) : .systemFont(ofSize: 13); l.textColor = color; l.sizeToFit(); return l
    }
    private func heading(_ text: String) { newRow(14); place(label(text, bold: true)); newRow(4) }

    /// The tab as things are now (the self-test calls it to draw a tab at once).
    func build() {
        let a = Self.current
        if a == nil { page = "pets" }
        tabs.selectedSegment = Self.pages.firstIndex(of: page) ?? 0
        var shown = a ?? Animal(kind: max(0, pickKind), fedAt: Self.now)
        if page == "dress", let t = trying { shown = shown.with(t.slot, t.id, desk: deskOutfit) }
        stage.animal = shown
        stage.mini = page == "dress" && deskOutfit && a != nil
        stage.nameTag = a != nil
        stage.caption = a.map { "\($0.title) \($0.art.title)" } ?? "어떤 친구를 데려올까요?"
        stage.corner = "\(AnimalShop.star) \(PetText.grouped(balance))"
        stage.needsDisplay = true
        body.subviews.forEach { $0.removeFromSuperview() }
        cursor = NSPoint(x: 16, y: 10); rowHeight = 0; margin = 16; scrollTarget = nil
        buy.isHidden = true; other.isHidden = true; status.stringValue = ""
        if let a, page == "dress" { dress(a) } else if page == "food" { food() } else { pets(a) }
        newRow()
        body.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: max(cursor.y + 16, scroll.contentSize.height))
        if let target = scrollTarget { body.scrollToVisible(target) }
    }

    /// Renaming on the plate itself: a box over it, Return or leaving it keeps the name, Esc doesn't.
    private func editName() {
        guard let a = Self.current, nameField == nil else { return }
        let r = stage.nameRect
        let field = NSTextField(string: a.name)
        field.font = .boldSystemFont(ofSize: 13); field.frame = NSRect(x: r.minX, y: r.minY, width: max(r.width, 130), height: r.height)
        field.delegate = self; field.target = self; field.action = #selector(nameEntered(_:))
        stage.addSubview(field); nameField = field
        makeFirstResponder(field); field.selectText(nil)
    }
    @objc private func nameEntered(_ sender: NSTextField) { finishName(keep: true) }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard control === nameField, selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        finishName(keep: false); return true
    }
    func controlTextDidEndEditing(_ note: Notification) { if (note.object as? NSTextField) === nameField { finishName(keep: true) } }
    private func finishName(keep: Bool) {
        guard let field = nameField else { return }
        nameField = nil
        if keep, var now = Self.current {
            let name = Room.cleanName(field.stringValue, max: Animal.nameLength)
            if name != now.name { now.name = name; save(now) }
        }
        DispatchQueue.main.async { [weak self] in field.removeFromSuperview(); self?.stage.needsDisplay = true; self?.rebuild() }
    }

    /// Two outfits (user, 2026-12-05: some like the mini bare): up close, and at the desk. Random and the locks
    /// work on the one being dressed; a lock is kept per outfit ("hat", or "deskhat").
    private func dress(_ a: Animal) {
        let owned = AnimalShop.owned(), balance = self.balance
        let slots = deskOutfit ? Animal.slots : Animal.roomSlots // the desk has no house
        if !slots.contains(slot) { slot = slots[0] }
        let locks = Settings.get("animalLocks").split(separator: ",").map(String.init)
        let prefix = deskOutfit ? "desk" : ""
        let which = NSSegmentedControl(labels: ["크게 볼 때", "책상 위"], trackingMode: .selectOne, target: self, action: #selector(outfitChanged(_:)))
        which.selectedSegment = deskOutfit ? 1 : 0; which.sizeToFit(); place(which)
        cursor.x += 8
        place(ClosureButton("🎲 랜덤") { [unowned self] in
            guard var next = Self.current else { return }
            for s in slots where !locks.contains(prefix + s) {
                let choices = AnimalArt.items.filter { $0.slot == s && owned.contains(s + String($0.id)) }.map(\.id) + [0]
                next = next.with(s, choices.randomElement() ?? 0, desk: self.deskOutfit)
            }
            self.save(next); self.stage.happy(); self.trying = nil
        })
        let copy = ClosureButton(deskOutfit ? "크게 볼 때와 똑같이" : "책상 위와 똑같이") { [unowned self] in
            guard var next = Self.current else { return }
            for s in Animal.slots { next = next.with(s, next.wear(s, desk: !self.deskOutfit), desk: self.deskOutfit) }
            self.save(next); self.trying = nil
        }
        copy.isEnabled = !a.sameOutfits; place(copy)
        newRow(10)
        // One kind of thing at a time, with how many of it I have.
        let kinds = NSSegmentedControl(labels: slots.map { s in
            let all = AnimalArt.items.filter { $0.slot == s }
            return "\(Self.slotTitles[s] ?? s) \(all.filter { owned.contains(s + String($0.id)) }.count)/\(all.count)"
        }, trackingMode: .selectOne, target: self, action: #selector(slotChanged(_:)))
        kinds.selectedSegment = slots.firstIndex(of: slot) ?? 0; kinds.sizeToFit(); place(kinds)
        newRow(8)
        place(label(slot == "house" ? "집은 크게 볼 때만, 펫 뒤에 놓여요." : "가진 것은 누르면 바로 입고, 없는 것은 눌러서 입어 봐요.", color: Self.quiet))
        let key = prefix + slot
        place(ClosureButton("🔒 랜덤에서 빼기", checkbox: true, on: locks.contains(key)) { [unowned self] in
            let saved = Settings.get("animalLocks").split(separator: ",").map(String.init).filter { !$0.isEmpty }
            let next = saved.contains(key) ? saved.filter { $0 != key } : saved + [key]
            self.store { try Settings.set("animalLocks", next.joined(separator: ",")) }
        })
        newRow(6)
        // What I have first, then the rest by price.
        let worn = a.wear(slot, desk: deskOutfit), s = slot
        let none = AnimalCell(); none.slot = s; none.id = 0
        none.caption = s == "bowl" ? "기본 그릇" : s == "house" ? "집 없음" : "벗기"; none.selected = worn == 0; none.tick = worn == 0; none.note = worn == 0 ? "입는 중" : ""
        none.clicked = { [unowned self] in self.wear(s, 0) }
        place(none)
        let rank = { (i: AnimalArt.Item) -> Int in owned.contains(s + String(i.id)) ? 0 : i.price }
        let items = AnimalArt.items.filter { $0.slot == s }.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
        for item in items {
            let have = owned.contains(s + String(item.id)), on = trying?.slot == s && trying?.id == item.id
            let cell = AnimalCell(); cell.slot = s; cell.id = item.id; cell.caption = item.title
            cell.selected = worn == item.id; cell.tick = worn == item.id; cell.trying = on; cell.dim = !have && item.price > balance
            cell.note = worn == item.id ? "입는 중" : on ? "입어 보는 중" : have ? "가진 것" : "\(AnimalShop.star) \(PetText.grouped(item.price))"
            cell.clicked = { [unowned self] in if have { self.wear(s, item.id) } else { self.trying = on ? nil : (s, item.id) } }
            place(cell)
        }
        guard let t = trying, let tried = AnimalArt.item(t.slot, t.id) else { status.stringValue = "공부 1분에 \(AnimalShop.star) 1개"; return }
        buy.isHidden = false; other.isHidden = false; other.title = "원래대로"; other.isEnabled = true
        buy.title = "사기 · \(AnimalShop.star) \(PetText.grouped(tried.price))"; buy.isEnabled = tried.price <= balance
        status.stringValue = tried.price <= balance ? "\(tried.title) 입어 보는 중" : "\(tried.title) · \(Self.wait(tried.price - balance)) 더 공부하면 살 수 있어요"
    }
    /// Something I own, on now (in the outfit being dressed).
    private func wear(_ s: String, _ id: Int) {
        if let a = Self.current, a.wear(s, desk: deskOutfit) != id { save(a.with(s, id, desk: deskOutfit)); stage.happy() }
        trying = nil
    }
    private static func wait(_ stars: Int) -> String { stars < 60 ? "\(stars)분" : "\(Int((Double(stars) / 60).rounded(.up)))시간" }

    private func food() {
        let balance = self.balance
        place(ClosureButton("🍚 밥 주기") { [unowned self] in self.feed() })
        place(label("밥은 늘 공짜예요. 펫 옆 밥그릇을 눌러도 돼요.", color: Self.quiet))
        heading("간식")
        place(label("별로 사 두었다가 하나씩 줘요. 책상에서 먹는 모습을 친구들도 봐요.", color: Self.quiet)); newRow(6)
        for treat in AnimalArt.treats {
            let left = AnimalShop.treatsLeft(treat.id)
            let cell = AnimalCell(); cell.slot = "treat"; cell.id = treat.id; cell.caption = treat.title
            cell.note = "\(left)개 · \(AnimalShop.star) \(treat.price)"; cell.dim = left == 0 && treat.price > balance
            cell.selected = trying?.slot == "treat" && trying?.id == treat.id
            cell.clicked = { [unowned self] in self.trying = ("treat", treat.id) }
            place(cell)
        }
        guard let t = trying, t.slot == "treat", let treat = AnimalArt.treats.first(where: { $0.id == t.id }) else { status.stringValue = "간식을 누르면 사거나 줄 수 있어요"; return }
        let left = AnimalShop.treatsLeft(t.id)
        buy.isHidden = false; other.isHidden = false
        buy.title = "사기 · \(AnimalShop.star) \(treat.price)"; buy.isEnabled = treat.price <= balance
        other.title = "주기"; other.isEnabled = left > 0
        status.stringValue = "\(treat.title) \(left)개" + (treat.price > balance ? " · \(Self.wait(treat.price - balance)) 더 공부하면 살 수 있어요" : "")
    }

    private func price(_ t: (slot: String, id: Int)) -> Int {
        t.slot == "treat" ? AnimalArt.treats.first { $0.id == t.id }?.price ?? 0 : AnimalArt.item(t.slot, t.id)?.price ?? 0
    }
    @objc private func buyNow() {
        guard let t = trying, let a = Self.current, price(t) <= balance else { return }
        if t.slot == "treat" { store { try AnimalShop.buyTreat(t.id) }; rebuild() }
        else {
            // Worn in the outfit being dressed; in the other too unless that one is its own (kept bare, or dressed differently).
            var next = a.with(t.slot, t.id, desk: deskOutfit)
            if a.sameOutfits { next = next.with(t.slot, t.id, desk: !deskOutfit) }
            store { try AnimalShop.buy(t.slot, t.id); try Settings.set("animal", next.code) }
            trying = nil
        }
        stage.happy()
    }
    /// The bar's other button: take off what is on for a look, or give the treat picked.
    @objc private func otherNow() {
        guard let t = trying else { return }
        if t.slot != "treat" { trying = nil; return }
        guard var fed = Self.current, AnimalShop.treatsLeft(t.id) > 0 else { return }
        fed.fedAt = Self.now // a treat is food too: the pet eats it at the desk, for friends to see
        store { try AnimalShop.eatTreat(t.id); try Settings.set("animal", fed.code) }
        rebuild()
    }

    private func pets(_ a: Animal?) {
        if a != nil {
            place(ClosureButton("책상에 펫 두기", checkbox: true, on: Settings.get("animalOff") != "1") { [unowned self] in
                self.store { try Settings.set("animalOff", Settings.get("animalOff") == "1" ? "" : "1") }
            })
        }
        // Two steps, one inside the other (user, 2026-12-06: the coats didn't read as belonging to a kind):
        // ① the kinds, ② the chosen kind's coats in a tinted box that hangs from it.
        heading(a == nil ? "데려올 친구를 골라요 (나중에 언제든 바꿀 수 있어요)" : "펫 바꾸기 (무료, 산 것은 그대로)")
        place(label("① 종류")); newRow(4)
        let kind = pickKind >= 0 ? pickKind : a?.kind ?? 0
        for k in 0..<AnimalArt.kinds.count {
            let cell = AnimalCell(); cell.pet = Animal(kind: k, fedAt: Self.now); cell.caption = AnimalArt.kinds[k].title; cell.selected = k == kind; cell.tick = a?.kind == k
            cell.clicked = { [unowned self] in self.pickKind = k; self.rebuild() }
            place(cell)
        }
        newRow(6)
        let tray = TrayView(); body.addSubview(tray)
        let top = cursor.y
        margin = 28; cursor = NSPoint(x: margin, y: top + 8); rightmost = 0
        place(label("② \(AnimalArt.kinds[kind].title) 모습 고르기", bold: true)); newRow(4)
        for d in 0..<AnimalArt.kinds[kind].designs.count {
            let cell = AnimalCell(); cell.pet = Animal(kind: kind, design: d, fedAt: Self.now); cell.caption = AnimalArt.kinds[kind].designs[d].title
            cell.note = a == nil ? "데려오기" : ""; cell.selected = a?.kind == kind && a?.design == d; cell.tick = cell.selected
            cell.clicked = { [unowned self] in
                var next = Self.current ?? Animal(fedAt: Self.now)
                next.kind = kind; next.design = d
                self.save(next); self.stage.happy(); self.pickKind = -1; self.rebuild()
            }
            place(cell)
        }
        newRow()
        tray.frame = NSRect(x: 16, y: top, width: rightmost + 12 - 16, height: cursor.y - top + 4)
        margin = 16; cursor = NSPoint(x: margin, y: tray.frame.maxY + 8)
        if pickKind >= 0 { scrollTarget = tray.frame }
    }
}

/// A friend's pet up close (their desk's menu ▸ 펫 크게 보기): only to look at, and to admire what it wears.
final class AnimalViewWindow: NSWindow {
    let stage = AnimalStage()
    init(owner: String, _ a: Animal) {
        let name = a.name.isEmpty ? a.title + " " + a.art.title : a.name
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 400), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(owner)네 \(name)"; isReleasedWhenClosed = false; backgroundColor = Planner.paper; level = .floating
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: 420, height: 400)); contentView = root
        stage.frame = NSRect(x: 0, y: 0, width: 420, height: 366); stage.hint = "눌러 보거나, 누른 채로 쓰다듬어 보세요"
        stage.animal = a; stage.caption = "\(owner)네 \(name)"; stage.corner = a.name.isEmpty ? "" : a.title + " " + a.art.title; stage.bowlOut = a.bowl != 0
        root.addSubview(stage)
        let worn = Animal.roomSlots.filter { a.wear($0) != 0 }.compactMap { AnimalArt.item($0, a.wear($0))?.title }
        let line = NSTextField(labelWithString: worn.isEmpty ? "아무것도 입지 않았어요" : worn.joined(separator: " · "))
        line.alignment = .center; line.textColor = PetWindow.ink; line.frame = NSRect(x: 0, y: 372, width: 420, height: 20); root.addSubview(line)
        center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
}
