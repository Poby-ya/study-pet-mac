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
    static func star(at c: NSPoint, radius r: CGFloat, alpha: CGFloat = 1) {
        guard r > 0.5, alpha > 0 else { return }
        let path = NSBezierPath()
        for i in 0..<10 {
            let a = .pi / 5 * Double(i) - .pi / 2
            let d = i % 2 == 0 ? Double(r) : Double(r) * 0.48
            let p = NSPoint(x: c.x + CGFloat(d * cos(a)), y: c.y + CGFloat(d * sin(a)))
            if i == 0 { path.move(to: p) } else { path.line(to: p) }
        }
        path.close()
        gold.withAlphaComponent(alpha).setFill(); path.fill()
        path.lineWidth = max(1, r * 0.16); path.lineJoinStyle = .round
        Sprites.color(0x4B3530).withAlphaComponent(alpha).setStroke(); path.stroke()
    }
}

/// Interactive up-close pet stage: sunlit cozy room, dynamic shadow, 2.5D pointer tracking,
/// poke/combo-trick/stroke play, and 12 signature treat reactions with particles & dialogues (Windows: AnimalStage).
final class AnimalStage: NSView {
    var animal: Animal?
    var caption = "", corner = ""
    var fullness = true, bowlOut = true
    var mini = false
    var nameTag = false
    /// While the name is typed in: the tag is drawn empty and wide enough for the longest name, the field sits in it.
    var editingName = false
    var quickActions = true
    var nameClicked: (() -> Void)?
    var bowlClicked: (() -> Void)?
    var hint = ""
    private(set) var nameRect = NSRect.zero

    private enum FxKind { case heart, star, note, steam, petal, sparkle }
    private var timer: Timer?
    private let started = Date()
    private var happyAt = -99.0, trickAt = -99.0, quickPatUntil = -99.0, treatAt = -99.0
    private var treatId = 0, treatReaction = "bounce"
    private var pokeRun = 0, lastPokeAt = -99.0, lineTurn = 0
    override var isFlipped: Bool { true }
    private var elapsed: Double { Date().timeIntervalSince(started) + 1.5 }
    private var pointer: NSPoint?, look = CGPoint.zero
    private var pressed = false, touched = false, last = NSPoint.zero, travel: CGFloat = 0
    private var strokeAt = -99.0, strokeFrom = -99.0, particleAt = -99.0
    private var particles: [(at: NSPoint, born: Double, size: CGFloat, drift: CGFloat, kind: FxKind)] = []
    private var said = "", saidAt = -99.0
    private var petRect = NSRect.zero, bowlRect = NSRect.zero, headAt = NSPoint.zero
    private var patBtnRect = NSRect.zero, trickBtnRect = NSRect.zero
    private var hoverZone = 0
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
        if !mini && quickActions && fullness && animal != nil {
            addCursorRect(patBtnRect, cursor: .pointingHand)
            addCursorRect(trickBtnRect, cursor: .pointingHand)
        }
    }

    private func spawnBurst(_ origin: NSPoint, _ kind: FxKind, count: Int = 5) {
        let now = elapsed
        for i in 0..<count {
            let spread = (CGFloat(i) - CGFloat(count - 1) / 2) / max(1, CGFloat(count) / 2)
            let pos = NSPoint(x: origin.x + spread * 28, y: origin.y + abs(spread) * 10)
            particles.append((pos, now + Double(i) * 0.055, i == count / 2 ? 21 : CGFloat(14 + i % 2 * 3), spread * 0.85, kind))
        }
    }

    func happy(from: NSPoint? = nil) {
        happyAt = elapsed
        let origin = from.map { NSPoint(x: $0.x, y: $0.y - 22) } ?? NSPoint(x: headAt.x, y: headAt.y - 26)
        spawnBurst(origin, .heart, count: 5)
        needsDisplay = true
    }

    func doTrick() {
        guard let a = animal else { return }
        touched = true; trickAt = elapsed
        let origin = NSPoint(x: headAt.x, y: headAt.y - 28)
        spawnBurst(origin, .star, count: 4)
        spawnBurst(NSPoint(x: origin.x, y: origin.y + 8), .note, count: 3)
        say(a.trickLine(lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    func quickPat() {
        guard let a = animal else { return }
        touched = true; quickPatUntil = elapsed + 2.2
        spawnBurst(NSPoint(x: headAt.x, y: headAt.y - 22), .heart, count: 4)
        say(a.patLine(lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    func celebrateMeal() {
        guard let a = animal else { return }
        touched = true
        spawnBurst(NSPoint(x: headAt.x, y: headAt.y - 20), .heart, count: 4)
        say(a.mealLine(lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    func celebrateTreat(_ treat: AnimalArt.Treat) {
        guard let a = animal else { return }
        touched = true
        treatId = treat.id; treatReaction = treat.reaction; treatAt = elapsed
        let fx: FxKind = treat.fx == "star" ? .star : treat.fx == "note" ? .note : treat.fx == "steam" ? .steam : treat.fx == "petal" ? .petal : treat.fx == "sparkle" ? .sparkle : .heart
        let origin = NSPoint(x: headAt.x, y: headAt.y - 24)
        spawnBurst(origin, fx, count: treat.isFavorite(a.kind) ? 7 : 5)
        if treat.isFavorite(a.kind) || treat.fx == "star" { spawnBurst(NSPoint(x: origin.x, y: origin.y - 6), .heart, count: 4) }
        say(treat.line(for: a, turn: lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    private func say(_ text: String) { said = text; saidAt = elapsed }
    private var stroking: Bool { travel >= 14 }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        // A click anywhere else on the stage finishes the name being typed.
        if editingName { window?.makeFirstResponder(nil); return }
        if let rename = nameClicked, nameTag, nameRect.contains(p) { rename(); return }
        if !mini && quickActions && fullness && patBtnRect.contains(p) { quickPat(); return }
        if !mini && quickActions && fullness && trickBtnRect.contains(p) { doTrick(); return }
        if let feed = bowlClicked, bowlRect.contains(p) { feed(); return }
        pressed = true; touched = true; last = p; travel = 0; strokeFrom = -99
    }
    override func mouseDragged(with event: NSEvent) { moved(convert(event.locationInWindow, from: nil)) }
    override func mouseMoved(with event: NSEvent) { moved(convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) { pointer = nil; pressed = false; if hoverZone != 0 { hoverZone = 0; needsDisplay = true } }

    private func moved(_ p: NSPoint) {
        pointer = p
        let zone = (nameClicked != nil && nameTag && nameRect.contains(p)) ? 2
            : (!mini && quickActions && fullness && patBtnRect.contains(p)) ? 4
            : (!mini && quickActions && fullness && trickBtnRect.contains(p)) ? 5
            : (bowlClicked != nil && bowlRect.contains(p)) ? 3
            : petRect.contains(p) ? 1 : 0
        if zone != hoverZone { hoverZone = zone; needsDisplay = true }
        guard pressed else { return }
        travel += hypot(p.x - last.x, p.y - last.y); last = p
        guard stroking, petRect.contains(p), let a = animal else { return }
        let now = elapsed
        if strokeFrom < 0 { strokeFrom = now }
        strokeAt = now
        if now - particleAt > 0.22 {
            particleAt = now
            let kind: FxKind = now - strokeFrom > 2.0 && Int(now * 5) % 3 == 0 ? .note : .heart
            particles.append((NSPoint(x: p.x, y: p.y - 14), now, 14, CGFloat(sin(now * 7)) * 0.5, kind))
        }
        if now - strokeFrom > 0.65 && now - saidAt > 2.8 { say(a.patLine(lineTurn)); lineTurn += 1 }
    }

    override func mouseUp(with event: NSEvent) {
        guard pressed else { return }
        pressed = false
        if stroking { return }
        let p = convert(event.locationInWindow, from: nil)
        let unix = Int64(Date().timeIntervalSince1970)
        let now = elapsed
        pokeRun = now - lastPokeAt < 1.8 ? pokeRun + 1 : 1
        lastPokeAt = now
        if pokeRun >= 3 && !mini { pokeRun = 0; doTrick(); return }
        happy(from: petRect.contains(p) ? NSPoint(x: headAt.x, y: headAt.y - 24) : nil)
        if let a = animal { say(a.pokeLine(unix, lineTurn)); lineTurn += 1 }
    }

    func poke(_ at: NSPoint, age: Double) {
        happy(from: NSPoint(x: headAt.x > 0 ? headAt.x : bounds.midX, y: (headAt.y > 0 ? headAt.y : bounds.height * 0.35) - 22))
        if let a = animal { say(a.pokeLine(Int64(Date().timeIntervalSince1970), 0)) }
        self.age(age)
    }
    func stroke(_ at: NSPoint, age: Double) {
        let now = elapsed; strokeAt = now + age; strokeFrom = now - 1; particleAt = now
        for i in 0..<4 { particles.append((NSPoint(x: at.x - CGFloat(i) * 14, y: at.y + CGFloat(i) * 4), now - Double(i) * 0.22, 13, (CGFloat(i % 2) - 0.5) * 0.5, .heart)) }
        pointer = at; look = CGPoint(x: 0.6, y: 0)
        if let a = animal { say(a.patLine(0)) }
        self.age(age)
    }
    private func age(_ age: Double) {
        happyAt -= age; saidAt -= age; treatAt -= age; trickAt -= age
        particles = particles.map { ($0.at, $0.born - age, $0.size, $0.drift, $0.kind) }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height, floorY = h * 0.74, trimH: CGFloat = 8
        NSGradient(starting: Sprites.color(0xFEF7EB), ending: Sprites.color(0xFAECD8))?.draw(in: NSRect(x: 0, y: 0, width: w, height: floorY), angle: 90)
        Sprites.color(0xF0DCC2).withAlphaComponent(0.55).setFill()
        var y: CGFloat = 16
        while y < floorY - trimH - 6 {
            var x = CGFloat(Int(y / 28) % 2) * 14 + 12
            while x < w { NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 4, height: 4)).fill(); x += 28 }
            y += 28
        }
        Sprites.color(0xFFFDF6).withAlphaComponent(0.22).setFill()
        NSBezierPath(ovalIn: NSRect(x: w * 0.24, y: h * 0.08, width: w * 0.52, height: floorY * 0.9)).fill()
        Sprites.color(0xF5E3CA).setFill(); NSRect(x: 0, y: floorY - trimH, width: w, height: trimH).fill()
        Sprites.color(0xE2C8A6).setStroke()
        let trimLine = NSBezierPath(); trimLine.lineWidth = 1; trimLine.move(to: NSPoint(x: 0, y: floorY - trimH)); trimLine.line(to: NSPoint(x: w, y: floorY - trimH)); trimLine.stroke()
        NSGradient(starting: Sprites.color(0xEBCBA0), ending: Sprites.color(0xDFBA8A))?.draw(in: NSRect(x: 0, y: floorY, width: w, height: h - floorY), angle: 90)
        let seam = NSBezierPath(); seam.lineWidth = 2; Sprites.color(0xCFA676).setStroke()
        seam.move(to: NSPoint(x: 0, y: floorY)); seam.line(to: NSPoint(x: w, y: floorY))
        var sx: CGFloat = 34
        while sx < w { seam.move(to: NSPoint(x: sx, y: floorY + (h - floorY) * 0.52)); seam.line(to: NSPoint(x: sx + 34, y: floorY + (h - floorY) * 0.52)); sx += 92 }
        seam.stroke()

        let size = min(h * 0.88, w * 0.60)
        let lift: CGFloat = h > size * 1.22 ? 1.13 : 1.03
        let box = NSRect(x: (w - size) / 2, y: h - size * lift, width: size, height: size)
        let t = elapsed
        let pet = NSRect(x: box.minX + size * 0.2, y: box.minY + size * 0.14, width: size * 0.6, height: size * 0.82)
        let bowl = bowlOut && !mini ? NSRect(x: box.minX + size * 0.72, y: box.minY + size * 0.83, width: size * 0.26, height: size * 0.16) : .zero
        headAt = NSPoint(x: box.minX + size * 0.5, y: box.minY + size * 0.34)
        var target = CGPoint.zero
        if let p = pointer, !mini { target = CGPoint(x: max(-1, min(1, (p.x - headAt.x) / (size * 0.45))), y: max(-1, min(1, (p.y - headAt.y - size * 0.1) / (size * 0.45)))) }
        look = CGPoint(x: look.x + (target.x - look.x) * 0.18, y: look.y + (target.y - look.y) * 0.18)

        if let a = animal {
            let now = Int64(Date().timeIntervalSince1970)
            var mood = "idle"
            var since = 99.0
            if t - treatAt >= 0 && t - treatAt < 4.0 { mood = "treat:" + treatReaction; since = t - treatAt }
            else if now - a.fedAt >= 0 && now - a.fedAt < 4 { mood = "eat" }
            else if t - strokeAt < 0.45 || t < quickPatUntil { mood = "pat" }
            else if t - trickAt >= 0 && t - trickAt < 2.0 { mood = "trick"; since = t - trickAt }
            else if t - happyAt >= 0 && t - happyAt < 1.6 { mood = "happy"; since = t - happyAt }
            else if a.hunger(now) == 2 { mood = "sad" }

            if !mini && a.bed == 0 && a.house == 0 {
                let rugRect = NSRect(x: box.minX + size * 0.10, y: box.maxY - size * 0.125, width: size * 0.80, height: size * 0.135)
                let rug = NSBezierPath(ovalIn: rugRect)
                Sprites.color(0xF6DCC2).setFill(); rug.fill()
                rug.lineWidth = 2; Sprites.color(0xD9B38C).setStroke(); rug.stroke()
                let stitch = NSBezierPath(ovalIn: rugRect.insetBy(dx: 6, dy: 3))
                stitch.setLineDash([3, 3], count: 2, phase: 0); stitch.lineWidth = 1
                Sprites.color(0xBA8E68).withAlphaComponent(0.55).setStroke(); stitch.stroke()
            }
            let shadowScale = mini ? 1 : AnimalPortrait.shadowScale(mood, since)
            let sw = size * 0.50 * shadowScale, sh = size * 0.065 * shadowScale
            Sprites.color(0x5A3A22).withAlphaComponent(0.23 * shadowScale).setFill()
            NSBezierPath(ovalIn: NSRect(x: box.minX + (size - sw) / 2, y: box.maxY - size * 0.085 + (size * 0.065 - sh) / 2, width: sw, height: sh)).fill()

            if hoverZone == 3 && bowlClicked != nil && !mini && mood != "eat" && !mood.hasPrefix("treat:") {
                Sprites.color(0xFFF3B0).withAlphaComponent(0.42).setFill()
                NSBezierPath(ovalIn: bowl.insetBy(dx: -4, dy: -3)).fill()
            }

            if mini { drawMini(a.atDesk, now: now, t: t, box: box) }
            else { AnimalPortrait.draw(a, mood: mood, t: t, since: since, box: box, bowlOut: bowlOut, look: look, treatId: mood.hasPrefix("treat:") ? treatId : 0) }
            if fullness { drawFullnessBadge(a, now: now) }
        }
        if nameTag, let named = animal { drawNameTag(named.name, box: box) }
        if !mini && quickActions && fullness && animal != nil { drawQuickButtons(h: h) }
        if pet != petRect || bowl != bowlRect { petRect = pet; bowlRect = bowl; window?.invalidateCursorRects(for: self) }
        drawParticles(t)
        drawSaid(t, box: box)

        if !hint.isEmpty && !touched && !mini {
            let hintY: CGFloat = fullness ? 67 : 38
            let hintW: CGFloat = box.minY < 80 ? max(120, box.minX - 18) : w - 28
            (hint as NSString).draw(in: NSRect(x: 14, y: hintY, width: hintW, height: 46),
                                    withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: Sprites.color(0x8C735D)])
        }
        let ink = PetWindow.ink
        if mini {
            let pill = NSRect(x: 12, y: h - 30, width: 102, height: 22)
            let p = NSBezierPath(roundedRect: pill, xRadius: 10, yRadius: 10)
            Sprites.color(0xFFFBF2).withAlphaComponent(0.86).setFill(); p.fill()
            drawLine("🖥 책상 위 미니", font: .boldSystemFont(ofSize: 11), color: ink, in: pill)
        }
        // The caption stops short of the corner badge instead of running under it.
        let right = corner.isEmpty ? w - 14 : drawCornerBadge(corner, width: w) - 8
        let cut = NSMutableParagraphStyle(); cut.lineBreakMode = .byTruncatingTail
        (caption as NSString).draw(in: NSRect(x: 14, y: 10, width: max(40, right - 14), height: 22), withAttributes: [.font: NSFont.boldSystemFont(ofSize: 15), .foregroundColor: ink, .paragraphStyle: cut])
    }

    private func drawFullnessBadge(_ a: Animal, now: Int64) {
        let full = a.fullness(now), hunger = a.hunger(now), stateText = a.hungerLabel(now)
        let font = NSFont.boldSystemFont(ofSize: 11)
        let labelW = textWidth(stateText, font)
        let card = NSRect(x: 12, y: 38, width: 156 + labelW, height: 24)
        let path = NSBezierPath(roundedRect: card, xRadius: 12, yRadius: 12)
        NSColor.white.withAlphaComponent(0.86).setFill(); path.fill()
        Sprites.color(0xE2CFB6).setStroke(); path.lineWidth = 1; path.stroke()
        ("배부름" as NSString).draw(at: NSPoint(x: card.minX + 9, y: card.minY + 4), withAttributes: [.font: font, .foregroundColor: PetWindow.ink])
        let bar = NSRect(x: card.minX + 52, y: card.minY + 7, width: 86, height: 10)
        Sprites.color(0xF0E6D8).setFill(); NSBezierPath(roundedRect: bar, xRadius: 5, yRadius: 5).fill()
        let fillCol = hunger == 0 ? Sprites.color(0x5BBE76) : hunger == 1 ? Sprites.color(0xF4B236) : Sprites.color(0xE85462)
        fillCol.setFill()
        NSBezierPath(roundedRect: NSRect(x: bar.minX, y: bar.minY, width: max(8, bar.width * CGFloat(full)), height: bar.height), xRadius: 5, yRadius: 5).fill()
        let stateCol = hunger == 2 ? Sprites.color(0xC83E4B) : Sprites.color(0x6E5846)
        (stateText as NSString).draw(at: NSPoint(x: bar.maxX + 7, y: card.minY + 4), withAttributes: [.font: font, .foregroundColor: stateCol])
    }

    /// Returns the badge's left edge.
    @discardableResult private func drawCornerBadge(_ text: String, width: CGFloat) -> CGFloat {
        let font = NSFont.boldSystemFont(ofSize: 13)
        let attr = PetText.starred(text, font: font, color: PetWindow.ink)
        let tw = attr.size().width
        let pill = NSRect(x: width - tw - 30, y: 9, width: tw + 18, height: 26)
        let path = NSBezierPath(roundedRect: pill, xRadius: 13, yRadius: 13)
        let starred = text.contains(AnimalShop.star)
        (starred ? Sprites.color(0xFFF7DC).withAlphaComponent(0.92) : NSColor.white.withAlphaComponent(0.85)).setFill(); path.fill()
        (starred ? Sprites.color(0xE6C46E) : Sprites.color(0xE2CFB6)).setStroke(); path.lineWidth = 1.2; path.stroke()
        attr.draw(at: NSPoint(x: pill.minX + 9, y: pill.minY + 4))
        return pill.minX
    }

    private func drawQuickButtons(h: CGFloat) {
        let font = NSFont.boldSystemFont(ofSize: 11)
        let b1W = textWidth("쓰다듬기", font) + 20, b2W = textWidth("재주 보기", font) + 20, bh: CGFloat = 25
        let y = h - bh - 7
        patBtnRect = NSRect(x: 12, y: y, width: b1W, height: bh)
        trickBtnRect = NSRect(x: patBtnRect.maxX + 6, y: y, width: b2W, height: bh)
        for (rect, title, zone) in [(patBtnRect, "쓰다듬기", 4), (trickBtnRect, "재주 보기", 5)] {
            let hov = hoverZone == zone
            let path = NSBezierPath(roundedRect: rect, xRadius: bh / 2, yRadius: bh / 2)
            (hov ? Sprites.color(0xFFF4D8).withAlphaComponent(0.96) : Sprites.color(0xFFFDF9).withAlphaComponent(0.88)).setFill(); path.fill()
            (hov ? PetText.board : Sprites.color(0xD4B896)).setStroke(); path.lineWidth = hov ? 1.5 : 1.1; path.stroke()
            drawLine(title, font: font, color: PetWindow.ink, in: rect)
        }
    }

    private static func pop(_ v: Double) -> CGFloat { let x = min(1, max(0, v)) - 1; return CGFloat(1 + 2.70158 * x * x * x + 1.70158 * x * x) }

    private func drawParticles(_ t: Double) {
        particles.removeAll { t - $0.born > 1.45 }
        for p in particles {
            let age = t - p.born
            if age < 0 { continue }
            let x = p.at.x + p.drift * 42 * CGFloat(min(1, age * 2.2)) + CGFloat(sin(age * 6 + Double(p.drift) * 5)) * 5
            let y = p.at.y - 62 * CGFloat(age)
            let s = p.size * Self.pop(age / 0.22)
            let alpha: CGFloat = age > 0.9 ? CGFloat(max(0, 1 - (age - 0.9) / 0.55)) : 1
            guard s > 0.5, alpha > 0 else { continue }
            switch p.kind {
            case .star:
                PetText.star(at: NSPoint(x: x, y: y), radius: s * 0.52, alpha: alpha)
            case .note:
                ("♪" as NSString).draw(at: NSPoint(x: x - s * 0.4, y: y - s * 0.5),
                                       withAttributes: [.font: NSFont.boldSystemFont(ofSize: max(10, s * 0.78)), .foregroundColor: Sprites.color(0x4A3530).withAlphaComponent(alpha)])
            case .steam:
                NSColor.white.withAlphaComponent(alpha * 0.75).setFill()
                NSBezierPath(ovalIn: NSRect(x: x - s * 0.45, y: y - s * 0.35, width: s * 0.9, height: s * 0.7)).fill()
            case .petal:
                Sprites.color(0xFFA8C2).withAlphaComponent(alpha).setFill()
                NSBezierPath(ovalIn: NSRect(x: x - s * 0.38, y: y - s * 0.24, width: s * 0.76, height: s * 0.48)).fill()
            case .sparkle:
                let r = s * 0.5, path = NSBezierPath()
                let pts = [NSPoint(x: x, y: y - r), NSPoint(x: x + r * 0.28, y: y - r * 0.28), NSPoint(x: x + r, y: y), NSPoint(x: x + r * 0.28, y: y + r * 0.28),
                           NSPoint(x: x, y: y + r), NSPoint(x: x - r * 0.28, y: y + r * 0.28), NSPoint(x: x - r, y: y), NSPoint(x: x - r * 0.28, y: y - r * 0.28)]
                path.move(to: pts[0]); for pt in pts.dropFirst() { path.line(to: pt) }; path.close()
                Sprites.color(0xFFE680).withAlphaComponent(alpha).setFill(); path.fill()
                path.lineWidth = max(1, s * 0.08); Sprites.color(0x4B3530).withAlphaComponent(alpha).setStroke(); path.stroke()
            case .heart:
                Self.heart(at: NSPoint(x: x, y: y), size: s, alpha: alpha)
            }
        }
    }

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

    private func drawSaid(_ t: Double, box: NSRect) {
        let age = t - saidAt
        guard !said.isEmpty, age >= 0, age <= 2.6 else { return }
        let alpha: CGFloat = age > 2.1 ? CGFloat(max(0, 1 - (age - 2.1) / 0.5)) : 1
        let w = bounds.width
        let tip = NSPoint(x: box.minX + box.width * 0.66, y: box.minY + box.height * 0.33)
        let wrapW = min(210, max(130, w - tip.x - 34))
        let words = NSAttributedString(string: said, attributes: [.font: NSFont.boldSystemFont(ofSize: 12.5), .foregroundColor: PetWindow.ink.withAlphaComponent(alpha)])
        let measured = words.boundingRect(with: NSSize(width: wrapW, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil).size
        let bw = min(w - 28, ceil(measured.width) + 22), bh = ceil(measured.height) + 14
        var r = NSRect(x: tip.x + 2, y: tip.y - bh - 14, width: bw, height: bh)
        if r.maxX > w - 18 { r.origin.x = w - 18 - r.width }
        if r.minX < 12 { r.origin.x = 12 }
        if r.minY < 38 { r.origin.y = 38 }
        let tailX = max(r.minX + 14, min(r.maxX - 18, tip.x + 6))
        NSGraphicsContext.saveGraphicsState()
        let pop = Self.pop(age / 0.16), move = NSAffineTransform()
        move.translateX(by: tip.x, yBy: tip.y); move.scale(by: pop); move.translateX(by: -tip.x, yBy: -tip.y); move.concat()
        let edge = Sprites.color(0x4B3530).withAlphaComponent(alpha)
        let bubble = NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8); bubble.lineWidth = 2
        Sprites.color(0xFFFEFB).withAlphaComponent(alpha).setFill(); bubble.fill(); edge.setStroke(); bubble.stroke()
        let tail = NSBezierPath(); tail.move(to: NSPoint(x: tailX - 2, y: r.maxY - 1.5)); tail.line(to: tip); tail.line(to: NSPoint(x: tailX + 8, y: r.maxY - 1.5)); tail.close()
        tail.fill()
        let sides = NSBezierPath(); sides.lineWidth = 2; sides.lineJoinStyle = .round
        sides.move(to: NSPoint(x: tailX - 2, y: r.maxY)); sides.line(to: tip); sides.line(to: NSPoint(x: tailX + 8, y: r.maxY)); sides.stroke()
        words.draw(in: NSRect(x: r.minX + 11, y: r.minY + 6, width: r.width - 20, height: r.height - 10))
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawNameTag(_ name: String, box: NSRect) {
        let text = (name.isEmpty ? "이름 짓기" : name) + (nameClicked != nil ? "  ✎" : "")
        let words = NSAttributedString(string: text, attributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: name.isEmpty ? Sprites.color(0x9A7050) : PetWindow.ink])
        let size = editingName ? NSAttributedString(string: String(repeating: "가", count: Animal.nameLength) + " ", attributes: [.font: NSFont.boldSystemFont(ofSize: 13)]).size() : words.size()
        var tag = NSRect(x: box.minX + box.width * 0.2 - size.width - 18, y: box.minY + box.height * 0.62, width: size.width + 18, height: size.height + 9)
        if tag.minX < 10 { tag.origin.x = 10 }
        nameRect = tag
        let hov = hoverZone == 2 && nameClicked != nil
        let stand = NSBezierPath(); stand.lineWidth = 3; Sprites.color(0x9E663C).setStroke()
        stand.move(to: NSPoint(x: tag.midX, y: tag.maxY)); stand.line(to: NSPoint(x: tag.midX, y: tag.maxY + 10)); stand.stroke()
        let plate = NSBezierPath(roundedRect: tag, xRadius: 7, yRadius: 7)
        (editingName ? NSColor.white : hov ? Sprites.color(0xFFEBBE) : Sprites.color(0xF6DCAD)).setFill(); plate.fill()
        plate.lineWidth = 2; (hov ? PetText.board : Sprites.color(0x7A4E36)).setStroke(); plate.stroke()
        if !editingName { words.draw(at: NSPoint(x: tag.minX + 9, y: tag.minY + 4)) }
    }

    private func drawMini(_ a: Animal, now: Int64, t: Double, box: NSRect) {
        let scale = max(1, (min(box.height * 0.5 / CGFloat(AnimalArt.height), box.width * 0.7 / CGFloat(AnimalArt.width))).rounded(.down))
        let frame = Animal.frame(t, seed: 0, mode: 0, sinceFed: Double(now - a.fedAt), sincePat: t - happyAt, hungry: a.hunger(now) == 2, focus: false)
        let eating = frame.hasPrefix("eat")
        let layers = AnimalArt.layers(a, frame, bowl: eating || frame == "lie" || a.bowl != 0, food: eating, twinkle: a.sparkles ? Animal.twinkle(t, seed: 0) : 0)
        Sprites.drawPlain(layers, left: (box.minX + (box.width - CGFloat(AnimalArt.width) * scale) / 2).rounded(.down),
                          top: (box.maxY - box.height * 0.06 - CGFloat(AnimalArt.height) * scale).rounded(.down), scale: scale)
    }
}

/// Rounded, hover-responsive card for wardrobe items, treats, and pet breeds.
final class AnimalCell: NSView {
    var slot = "", id = 0
    var pet: Animal?
    var caption = "", note = ""
    var selected = false, dim = false, trying = false, tick = false, sparkle = false, favorite = false
    var clicked: () -> Void = {}
    var doubleClicked: (() -> Void)?
    private var hovered = false
    private var tracking: NSTrackingArea?
    override var isFlipped: Bool { true }
    init() { super.init(frame: NSRect(x: 0, y: 0, width: 90, height: 106)) }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; needsDisplay = true }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount >= 2, let dbl = doubleClicked { dbl() } else { clicked() }
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 1.5, dy: 1.5), pink = Sprites.color(0xE86A8A)
        let card = NSBezierPath(roundedRect: r, xRadius: 9, yRadius: 9)
        (trying ? Sprites.color(0xFFEEF3) : selected ? Sprites.color(0xFFF5DB) : hovered ? Sprites.color(0xFFFAEE) : NSColor.white).setFill(); card.fill()
        let thick = trying || selected
        card.lineWidth = thick ? 2 : hovered ? 1.5 : 1
        if trying { card.setLineDash([3, 2], count: 2, phase: 0) }
        (trying ? pink : selected ? PetText.board : hovered ? Sprites.color(0xC8AE8A) : PetText.edge).setStroke(); card.stroke()

        if favorite {
            let tag = NSRect(x: 5, y: 5, width: 34, height: 16)
            Sprites.color(0xFFE4EC).setFill(); NSBezierPath(roundedRect: tag, xRadius: 8, yRadius: 8).fill()
            drawLine("♥최애", font: .boldSystemFont(ofSize: 9.5), color: Sprites.color(0xD9486F), in: tag)
        } else if sparkle {
            PetText.star(at: NSPoint(x: 12, y: 12), radius: 5)
        }
        if tick {
            let d: CGFloat = 18, dot = NSRect(x: bounds.width - d - 5, y: 5, width: d, height: d)
            PetText.board.setFill(); NSBezierPath(ovalIn: dot).fill()
            let mark = NSBezierPath(); mark.lineWidth = 2; mark.lineCapStyle = .round; mark.lineJoinStyle = .round
            mark.move(to: NSPoint(x: dot.minX + d * 0.27, y: dot.minY + d * 0.52))
            mark.line(to: NSPoint(x: dot.minX + d * 0.44, y: dot.minY + d * 0.7))
            mark.line(to: NSPoint(x: dot.minX + d * 0.74, y: dot.minY + d * 0.34))
            NSColor.white.setStroke(); mark.stroke()
        }
        let icon = NSRect(x: 8, y: 8, width: bounds.width - 16, height: bounds.height - 46)
        if let pet {
            AnimalPortrait.draw(pet, mood: "idle", t: 1.5, since: 99, box: NSRect(x: icon.minX + (icon.width - icon.height) / 2, y: icon.minY, width: icon.height, height: icon.height), bowlOut: false, twinkle: false)
        } else if id == 0 && slot != "bowl" {
            let none = NSAttributedString(string: "없음", attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: Sprites.color(0xA89C90)])
            none.draw(at: NSPoint(x: icon.midX - none.size().width / 2, y: icon.midY - none.size().height / 2))
        } else { AnimalPortrait.drawIcon(slot, id, box: icon) }
        let middle = NSMutableParagraphStyle(); middle.alignment = .center; middle.lineBreakMode = .byTruncatingTail
        (caption as NSString).draw(in: NSRect(x: 2, y: bounds.height - 38, width: bounds.width - 4, height: 18),
                                   withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: dim ? Sprites.color(0x9E9286) : PetWindow.ink, .paragraphStyle: middle])
        let noteFont = thick ? NSFont.boldSystemFont(ofSize: 10) : NSFont.systemFont(ofSize: 10)
        let line = PetText.starred(note, font: noteFont, color: trying ? pink : selected ? PetText.board : dim ? Sprites.color(0xB8745C) : Sprites.color(0x8E681E))
        line.draw(at: NSPoint(x: (bounds.width - line.size().width) / 2, y: bounds.height - 19))
    }
}

/// 펫 바꾸기's ② box: the chosen kind's coats, tinted and framed so they read as belonging to it.
final class TrayView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0xFFF5DC).setFill(); bounds.fill()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1)); edge.lineWidth = 2; PetText.board.setStroke(); edge.stroke()
    }
}

final class BannerCardView: NSView {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        let p = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        Sprites.color(0xFAF2E2).setFill(); p.fill()
        PetText.edge.setStroke(); p.lineWidth = 1; p.stroke()
    }
}

/// Cozy avatar-style Pet Room: unified wardrobe + shop, interactive care & 12 treats with favorite badges,
/// and two-step breed/coat adoption (Windows: AnimalRoomWindow).
final class AnimalRoomWindow: NSWindow, NSWindowDelegate, NSTextFieldDelegate {
    let stage = AnimalStage()
    private static let pages = ["dress", "food", "pets"]
    private let tabs = NSSegmentedControl(labels: ["✨ 꾸미기", "🍚 밥·간식", "🐾 펫 바꾸기"], trackingMode: .selectOne, target: nil, action: nil)
    private let body = FlippedView()
    private let scroll = NSScrollView()
    private let status = NSTextField(labelWithString: "")
    private let buy = NSButton(title: "", target: nil, action: nil), other = NSButton(title: "", target: nil, action: nil)
    private let minutes: () -> Int
    private var page: String
    private var slot = "hat"
    private var pickKind = -1
    private var nameField: NSTextField?
    private var scrollTarget: NSRect?
    func pick(_ kind: Int) { pickKind = kind; build() }
    func show(_ kind: String) { slot = kind; trying = nil; build() }
    var trying: (slot: String, id: Int)? { didSet { if let t = trying, t.slot != "treat" { slot = t.slot }; rebuild() } }
    var deskOutfit = false { didSet { rebuild() } }
    var changed: () -> Void = {}

    private static var current: Animal? { Animal.parse(Settings.get("animal")) }
    private static var now: Int64 { Int64(Date().timeIntervalSince1970) }
    private static let slotTitles = ["hat": "모자", "neck": "목·망토", "bed": "방석", "bowl": "밥그릇", "house": "집"]
    private static let quiet = Sprites.color(0x827060)

    init(minutes: @escaping () -> Int, start: String = "dress") {
        self.minutes = minutes
        page = Self.current == nil ? "pets" : start
        let height = min(700, (NSScreen.main?.visibleFrame.height ?? 760) - 40)
        super.init(contentRect: NSRect(x: 0, y: 0, width: 656, height: height), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        title = "펫 방 · 공부 친구"; isReleasedWhenClosed = false; delegate = self; backgroundColor = Planner.paper
        level = .floating
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: 656, height: height)); contentView = root
        stage.frame = NSRect(x: 0, y: 0, width: 656, height: 260); root.addSubview(stage)
        stage.nameClicked = { [weak self] in self?.editName() }
        stage.bowlClicked = { [weak self] in self?.feed() }
        tabs.target = self; tabs.action = #selector(tabChanged(_:)); tabs.frame = NSRect(x: 16, y: 268, width: 340, height: 28); root.addSubview(tabs)
        scroll.frame = NSRect(x: 0, y: 304, width: 656, height: height - 304 - 52); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.documentView = body; root.addSubview(scroll)
        status.frame = NSRect(x: 16, y: height - 40, width: 368, height: 22); status.textColor = PetWindow.ink; status.lineBreakMode = .byTruncatingTail; root.addSubview(status)
        buy.frame = NSRect(x: 388, y: height - 44, width: 158, height: 30); buy.bezelStyle = .rounded; buy.target = self; buy.action = #selector(buyNow); buy.keyEquivalent = "\r"; root.addSubview(buy)
        other.frame = NSRect(x: 550, y: height - 44, width: 92, height: 30); other.bezelStyle = .rounded; other.target = self; other.action = #selector(otherNow); root.addSubview(other)
        build(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private var balance: Int { AnimalShop.balance(minutes()) }
    private func save(_ a: Animal) { store { try Settings.set("animal", a.code) } }
    private func store(_ write: () throws -> Void) {
        do { try write(); changed() }
        catch { let alert = NSAlert(); alert.messageText = "펫 저장 실패"; alert.informativeText = error.localizedDescription; alert.runModal() }
    }
    func reload() { rebuild() }
    func playTreat(_ id: Int) {
        guard let t = AnimalArt.treat(id) else { return }
        stage.animal = Self.current
        stage.celebrateTreat(t)
        rebuild()
    }
    private func feed() {
        guard var fed = Self.current else { return }
        fed.fedAt = Self.now; save(fed)
        stage.animal = fed; stage.celebrateMeal()
        rebuild()
    }

    private var queued = false
    private func rebuild() {
        if queued { return }
        queued = true
        DispatchQueue.main.async { [weak self] in guard let self else { return }; self.queued = false; self.build() }
    }
    @objc private func tabChanged(_ sender: NSSegmentedControl) { page = Self.pages[sender.selectedSegment]; trying = nil }
    @objc private func outfitChanged(_ sender: NSSegmentedControl) { trying = nil; deskOutfit = sender.selectedSegment == 1 }
    @objc private func slotChanged(_ sender: NSSegmentedControl) { slot = (deskOutfit ? Animal.slots : Animal.roomSlots)[sender.selectedSegment]; trying = nil }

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
    private func heading(_ text: String) { newRow(12); place(label(text, bold: true)); newRow(4) }

    func build() {
        let a = Self.current
        if a == nil { page = "pets" }
        tabs.isHidden = a == nil
        tabs.selectedSegment = Self.pages.firstIndex(of: page) ?? 0
        var shown = a ?? Animal(kind: max(0, pickKind), fedAt: Self.now - 3600)
        let previewingKind = page == "pets" && pickKind >= 0 && a != nil && pickKind != a!.kind
        if previewingKind, let cur = a {
            shown = Animal(kind: pickKind, fedAt: Self.now - 3600, hat: cur.hat, neck: cur.neck, bed: cur.bed, bowl: cur.bowl, house: cur.house)
        }
        if page == "dress", let t = trying { shown = shown.with(t.slot, t.id, desk: deskOutfit) }
        stage.animal = shown
        stage.mini = page == "dress" && deskOutfit && a != nil
        stage.nameTag = a != nil && !previewingKind
        stage.fullness = a != nil && !previewingKind
        stage.bowlOut = a != nil && !previewingKind
        stage.hint = a == nil ? "클릭하면 반갑게 점프해요\n아래에서 첫 단짝을 골라 보세요" : "클릭: 점프 · 드래그: 쓰다듬기\n그릇 클릭: 무료 밥 주기"
        stage.caption = a == nil ? "첫 공부 단짝을 맞이해 보세요!"
            : previewingKind ? "\(shown.fullTitle) · 미리 보기"
            : (!a!.name.isEmpty ? "\(a!.name) · \(a!.fullTitle)" : a!.fullTitle)
        stage.corner = "\(AnimalShop.star) \(PetText.grouped(balance))"
        stage.needsDisplay = true
        body.subviews.forEach { $0.removeFromSuperview() }
        cursor = NSPoint(x: 16, y: 10); rowHeight = 0; margin = 16; scrollTarget = nil
        buy.isHidden = true; other.isHidden = true; status.stringValue = ""
        if let a, page == "dress" { dress(a) } else if let a, page == "food" { food(a) } else { pets(a) }
        newRow()
        body.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: max(cursor.y + 16, scroll.contentSize.height))
        if let target = scrollTarget { body.scrollToVisible(target) }
    }

    private func editName() {
        guard let a = Self.current, nameField == nil else { return }
        // Typed right on the tag: it widens to fit the longest name and a borderless field sits inside it (2026-12-06).
        stage.editingName = true; stage.display()
        let r = stage.nameRect
        let field = NSTextField(string: a.name)
        field.isBordered = false; field.drawsBackground = true; field.backgroundColor = .white; field.focusRingType = .none
        field.font = .boldSystemFont(ofSize: 13); field.frame = NSRect(x: r.minX + 9, y: r.midY - 9, width: r.width - 16, height: 18)
        field.delegate = self; field.target = self; field.action = #selector(nameEntered(_:))
        stage.addSubview(field); nameField = field
        makeFirstResponder(field); field.selectText(nil)
    }
    @objc private func nameEntered(_ sender: NSTextField) { finishName(keep: true) }
    func windowWillClose(_ notification: Notification) { finishName(keep: true) }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard control === nameField, selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        finishName(keep: false); return true
    }
    func controlTextDidEndEditing(_ note: Notification) { if (note.object as? NSTextField) === nameField { finishName(keep: true) } }
    private func finishName(keep: Bool) {
        guard let field = nameField else { return }
        nameField = nil; stage.editingName = false
        if keep, var now = Self.current {
            let name = Room.cleanName(field.stringValue, max: Animal.nameLength)
            if name != now.name { now.name = name; save(now) }
        }
        DispatchQueue.main.async { [weak self] in field.removeFromSuperview(); self?.stage.needsDisplay = true; self?.rebuild() }
    }

    private func dress(_ a: Animal) {
        let owned = AnimalShop.owned(), balance = self.balance
        let slots = deskOutfit ? Animal.slots : Animal.roomSlots
        if !slots.contains(slot) { slot = slots[0] }
        let locks = Settings.get("animalLocks").split(separator: ",").map(String.init)
        let prefix = deskOutfit ? "desk" : ""
        let which = NSSegmentedControl(labels: ["🔍 크게 볼 때 옷", "🖥 책상 위 미니 옷"], trackingMode: .selectOne, target: self, action: #selector(outfitChanged(_:)))
        which.selectedSegment = deskOutfit ? 1 : 0; which.sizeToFit(); place(which)
        cursor.x += 8
        place(ClosureButton("🎲 랜덤 코디") { [unowned self] in
            guard var next = Self.current else { return }
            for s in slots where !locks.contains(prefix + s) {
                let choices = AnimalArt.items.filter { $0.slot == s && owned.contains(s + String($0.id)) }.map(\.id) + [0]
                next = next.with(s, choices.randomElement() ?? 0, desk: self.deskOutfit)
            }
            self.save(next); self.stage.happy(); self.trying = nil
        })
        let copy = ClosureButton(deskOutfit ? "↔ 크게 볼 때와 똑같이" : "↔ 책상 위와 똑같이") { [unowned self] in
            guard var next = Self.current else { return }
            for s in Animal.slots { next = next.with(s, next.wear(s, desk: !self.deskOutfit), desk: self.deskOutfit) }
            self.save(next); self.trying = nil
        }
        copy.isEnabled = !a.sameOutfits; place(copy)
        newRow(10)
        let kinds = NSSegmentedControl(labels: slots.map { s in
            let all = AnimalArt.items.filter { $0.slot == s }
            return "\(Self.slotTitles[s] ?? s) \(all.filter { owned.contains(s + String($0.id)) }.count)/\(all.count)"
        }, trackingMode: .selectOne, target: self, action: #selector(slotChanged(_:)))
        kinds.selectedSegment = slots.firstIndex(of: slot) ?? 0; kinds.sizeToFit(); place(kinds)
        newRow(8)
        place(label(slot == "house" ? "집은 크게 볼 때 펫 뒤에 놓이고, 책상 위에는 방석만 둬요." : "보유한 아이템은 바로 입히고, 없는 아이템은 눌러서 미리 입어 볼 수 있어요.", color: Self.quiet))
        let key = prefix + slot
        place(ClosureButton("🔒 랜덤 코디에서 고정", checkbox: true, on: locks.contains(key)) { [unowned self] in
            let saved = Settings.get("animalLocks").split(separator: ",").map(String.init).filter { !$0.isEmpty }
            let next = saved.contains(key) ? saved.filter { $0 != key } : saved + [key]
            self.store { try Settings.set("animalLocks", next.joined(separator: ",")) }
        })
        newRow(6)
        let worn = a.wear(slot, desk: deskOutfit), s = slot
        let none = AnimalCell(); none.slot = s; none.id = 0
        none.caption = s == "bowl" ? "기본 그릇" : s == "house" ? "집 없음" : "벗기"; none.selected = worn == 0; none.tick = worn == 0; none.note = worn == 0 ? "착용 중" : ""
        none.clicked = { [unowned self] in self.wear(s, 0) }
        place(none)
        let rank = { (i: AnimalArt.Item) -> Int in owned.contains(s + String(i.id)) ? 0 : i.price }
        let items = AnimalArt.items.filter { $0.slot == s }.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
        for item in items {
            let have = owned.contains(s + String(item.id)), on = trying?.slot == s && trying?.id == item.id
            let cell = AnimalCell(); cell.slot = s; cell.id = item.id; cell.caption = item.title
            cell.selected = worn == item.id; cell.tick = worn == item.id; cell.trying = on; cell.sparkle = item.sparkle
            cell.dim = !have && item.price > balance
            cell.note = worn == item.id ? "착용 중" : on ? "입어 보는 중" : have ? "보유함" : "\(AnimalShop.star) \(PetText.grouped(item.price))"
            cell.clicked = { [unowned self] in if have { self.wear(s, item.id) } else { self.trying = on ? nil : (s, item.id) } }
            place(cell)
        }
        guard let t = trying, let tried = AnimalArt.item(t.slot, t.id) else {
            status.stringValue = "공부 1분마다 \(AnimalShop.star) 1개가 모여요  ·  ★1,200 아이템은 반짝임 효과가 있어요"
            return
        }
        buy.isHidden = false; other.isHidden = false; other.title = "원래대로"; other.isEnabled = true
        buy.title = "사기 · \(AnimalShop.star) \(PetText.grouped(tried.price))"; buy.isEnabled = tried.price <= balance
        status.stringValue = tried.price <= balance
            ? "\(tried.title) 입어 보는 중 — 바로 사서 입힐 수 있어요!"
            : "\(tried.title) · \(Self.wait(tried.price - balance)) 더 공부하면 살 수 있어요"
    }

    private func wear(_ s: String, _ id: Int) {
        if let a = Self.current, a.wear(s, desk: deskOutfit) != id { save(a.with(s, id, desk: deskOutfit)); stage.happy() }
        trying = nil
    }
    private static func wait(_ stars: Int) -> String { stars < 60 ? "\(stars)분" : "\(Int((Double(stars) / 60).rounded(.up)))시간" }

    private func giveTreat(_ id: Int) {
        guard var fed = Self.current, AnimalShop.treatsLeft(id) > 0, let treat = AnimalArt.treat(id) else { return }
        fed.fedAt = Self.now
        store { try AnimalShop.eatTreat(id); try Settings.set("animal", fed.code) }
        stage.animal = fed
        stage.celebrateTreat(treat)
        rebuild()
    }

    private func food(_ a: Animal) {
        let balance = self.balance, now = Self.now
        let pct = Int((a.fullness(now) * 100).rounded())
        let banner = BannerCardView(frame: NSRect(x: 16, y: cursor.y, width: limit - 16, height: 42))
        let feedBtn = ClosureButton("🍚 무료 밥 주기") { [unowned self] in self.feed() }
        feedBtn.setFrameOrigin(NSPoint(x: 10, y: (42 - feedBtn.frame.height) / 2)); banner.addSubview(feedBtn)
        let info = label("현재 배부름 \(pct)% (\(a.hungerLabel(now)))  ·  밥은 언제든 무료이고, 위 밥그릇을 눌러도 줘요.")
        info.setFrameOrigin(NSPoint(x: feedBtn.frame.maxX + 10, y: (42 - info.frame.height) / 2)); banner.addSubview(info)
        place(banner); newRow(6)

        heading("🍪 특별 간식 (\(a.art.title)의 ♥최애 간식을 찾아보세요!)")
        place(label("간식마다 전용 리액션과 대사가 달라요! 보유한 간식은 더블클릭하면 바로 먹여요.", color: Self.quiet)); newRow(6)
        for treat in AnimalArt.treats {
            let left = AnimalShop.treatsLeft(treat.id)
            let cell = AnimalCell(); cell.slot = "treat"; cell.id = treat.id; cell.caption = treat.title
            cell.favorite = treat.isFavorite(a.kind)
            cell.note = left > 0 ? "보유 \(left)개" : "\(AnimalShop.star) \(treat.price)"
            cell.tick = left > 0
            cell.dim = left == 0 && treat.price > balance
            cell.selected = trying?.slot == "treat" && trying?.id == treat.id
            cell.clicked = { [unowned self] in self.trying = ("treat", treat.id) }
            cell.doubleClicked = { [unowned self] in self.trying = ("treat", treat.id); self.giveTreat(treat.id) }
            place(cell)
        }
        guard let t = trying, t.slot == "treat", let picked = AnimalArt.treat(t.id) else {
            status.stringValue = "간식을 고르면 사거나 먹일 수 있어요 (책상에서 먹는 모습을 친구들도 봐요)"
            return
        }
        let left = AnimalShop.treatsLeft(t.id)
        let favNote = picked.isFavorite(a.kind) ? " · ♥ \(a.art.title) 최애!" : ""
        buy.isHidden = false; other.isHidden = false
        buy.title = "사기 · \(AnimalShop.star) \(picked.price)"; buy.isEnabled = picked.price <= balance
        other.title = "먹이기 (\(left))"; other.isEnabled = left > 0
        status.stringValue = "\(picked.title) — \(picked.desc)\(favNote)"
            + (picked.price > balance && left == 0 ? " (\(Self.wait(picked.price - balance)) 더 공부하면 구매 가능)" : "")
    }

    private func price(_ t: (slot: String, id: Int)) -> Int {
        t.slot == "treat" ? AnimalArt.treat(t.id)?.price ?? 0 : AnimalArt.item(t.slot, t.id)?.price ?? 0
    }
    @objc private func buyNow() {
        guard let t = trying, let a = Self.current, price(t) <= balance else { return }
        if t.slot == "treat" { store { try AnimalShop.buyTreat(t.id) }; stage.happy(); rebuild() }
        else {
            var next = a.with(t.slot, t.id, desk: deskOutfit)
            if a.sameOutfits { next = next.with(t.slot, t.id, desk: !deskOutfit) }
            store { try AnimalShop.buy(t.slot, t.id); try Settings.set("animal", next.code) }
            trying = nil; stage.happy(); rebuild()
        }
    }
    @objc private func otherNow() {
        guard let t = trying else { return }
        if t.slot != "treat" { trying = nil; return }
        giveTreat(t.id)
    }

    private func pets(_ a: Animal?) {
        if a != nil {
            place(ClosureButton("책상 앞에 내 펫 표시하기", checkbox: true, on: Settings.get("animalOff") != "1") { [unowned self] in
                self.store { try Settings.set("animalOff", Settings.get("animalOff") == "1" ? "" : "1") }
            })
        }
        heading(a == nil ? "함께 공부할 첫 단짝을 골라 주세요 (언제든 무료로 바꿀 수 있어요)" : "펫 바꾸기 (무료 · 구매한 옷과 간식은 그대로 유지돼요)")
        place(label("① 동물 종류 고르기", bold: true, color: PetText.board)); newRow(4)
        let kind = pickKind >= 0 ? pickKind : a?.kind ?? 0
        for k in 0..<AnimalArt.kinds.count {
            let cell = AnimalCell(); cell.pet = Animal(kind: k, fedAt: 0); cell.caption = AnimalArt.kinds[k].title
            cell.note = "\(AnimalArt.kinds[k].designs.count)가지 모습"
            cell.selected = k == kind; cell.tick = a?.kind == k
            cell.clicked = { [unowned self] in self.pickKind = k; self.stage.happy(); self.rebuild() }
            place(cell)
        }
        newRow(6)
        let tray = TrayView(); body.addSubview(tray)
        let top = cursor.y
        margin = 28; cursor = NSPoint(x: margin, y: top + 8); rightmost = 0
        place(label("② \(AnimalArt.kinds[kind].title) 모습 골라 \(a == nil ? "데려오기" : "바꾸기")", bold: true)); newRow(4)
        for d in 0..<AnimalArt.kinds[kind].designs.count {
            let isMine = a?.kind == kind && a?.design == d
            let cell = AnimalCell(); cell.pet = Animal(kind: kind, design: d, fedAt: 0); cell.caption = AnimalArt.kinds[kind].designs[d].title
            cell.note = isMine ? "함께하는 중" : a == nil ? "데려오기" : "바꾸기"
            cell.selected = isMine; cell.tick = isMine
            cell.clicked = { [unowned self] in
                var next = Self.current ?? Animal(fedAt: Self.now - 60)
                next.kind = kind; next.design = d
                self.save(next); self.stage.happy(); self.pickKind = -1; self.rebuild()
            }
            place(cell)
        }
        newRow()
        tray.frame = NSRect(x: 16, y: top, width: rightmost + 12 - 16, height: cursor.y - top + 4)
        margin = 16; cursor = NSPoint(x: margin, y: tray.frame.maxY + 8)
        status.stringValue = a == nil ? "종류를 누르면 위에서 모습을 미리 볼 수 있어요!" : "펫 왼쪽 나무 팻말(✎)을 누르면 이름을 지어 줄 수 있어요."
        if pickKind >= 0 { scrollTarget = tray.frame }
    }
}

final class OutfitBarView: NSView {
    var worn: [String] = []
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0xF8F1E3).setFill(); bounds.fill()
        PetText.edge.setStroke()
        let line = NSBezierPath(); line.lineWidth = 1; line.move(to: .zero); line.line(to: NSPoint(x: bounds.width, y: 0)); line.stroke()
        if worn.isEmpty {
            drawLine("아무것도 입지 않은 자연 그대로의 모습이에요", font: .systemFont(ofSize: 12), color: Sprites.color(0x8A786A), in: bounds)
            return
        }
        let font = NSFont.boldSystemFont(ofSize: 11.5)
        let widths = worn.map { textWidth($0, font) + 16 }
        let total = widths.reduce(0, +) + CGFloat(max(0, worn.count - 1)) * 6
        var x = max(8, (bounds.width - total) / 2)
        let y = (bounds.height - 24) / 2
        for (i, w) in widths.enumerated() {
            if x + w > bounds.width - 6 { break }
            let pill = NSRect(x: x, y: y, width: w, height: 24)
            let p = NSBezierPath(roundedRect: pill, xRadius: 12, yRadius: 12)
            NSColor.white.setFill(); p.fill()
            PetText.edge.setStroke(); p.lineWidth = 1; p.stroke()
            drawLine(worn[i], font: font, color: PetWindow.ink, in: pill)
            x += w + 6
        }
    }
}

/// A friend's pet up close (their desk's menu ▸ 펫 크게 보기): interactive stage + worn outfit pills.
final class AnimalViewWindow: NSWindow {
    let stage = AnimalStage()
    init(owner: String, _ a: Animal) {
        let name = a.name.isEmpty ? a.fullTitle : a.name
        super.init(contentRect: NSRect(x: 0, y: 0, width: 440, height: 420), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(owner)네 \(name) · 공부 친구"; isReleasedWhenClosed = false; backgroundColor = Planner.paper; level = .floating
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: 440, height: 420)); contentView = root
        stage.frame = NSRect(x: 0, y: 0, width: 440, height: 380)
        stage.hint = "클릭하면 점프 · 드래그하면 쓰다듬어 줄 수 있어요"
        stage.animal = a; stage.caption = "\(owner)네 \(name)"; stage.corner = a.name.isEmpty ? "" : a.fullTitle; stage.bowlOut = a.bowl != 0
        root.addSubview(stage)
        let bar = OutfitBarView(frame: NSRect(x: 0, y: 380, width: 440, height: 40))
        bar.worn = Animal.roomSlots.filter { a.wear($0) != 0 }.compactMap { AnimalArt.item($0, a.wear($0))?.title }
        root.addSubview(bar)
        center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
}
