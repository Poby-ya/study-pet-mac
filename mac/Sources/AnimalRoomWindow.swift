import AppKit

enum PetText {
    static let gold = Sprites.color(0xFFC83D), board = Sprites.color(0x2F5D50), edge = Sprites.color(0xEADFCB)
    /// Text whose ★ is gold, as Windows draws its little star.
    /// align: a label ignores its own alignment once its words carry attributes, so they carry that too.
    static func starred(_ text: String, font: NSFont, color: NSColor, align: NSTextAlignment? = nil, star: NSColor = gold) -> NSAttributedString {
        let out = NSMutableAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        if let align {
            let style = NSMutableParagraphStyle(); style.alignment = align
            out.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: out.length))
        }
        var at = text.startIndex
        while let range = text.range(of: AnimalShop.star, range: at..<text.endIndex) { out.addAttributes([.kern:2,.foregroundColor:star,.strokeColor:Sprites.color(0x4b3530),.strokeWidth:-3.5],range:NSRange(range,in:text)); at = range.upperBound }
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
    var companion: Animal?
    var secondSelected = false
    var selectCompanion: (() -> Void)?
    private var companionBox = NSRect.zero
    var terrace = false
    var caption = "", corner = ""
    var fullness = true, bowlOut = true
    var outfitPreview = false
    var nameTag = false
    /// While the name is typed in: the tag is drawn empty and wide enough for the longest name, the field sits in it.
    var editingName = false
    var quickActions = true
    var nameClicked: (() -> Void)?
    var bowlClicked: (() -> Void)?
    var editingRoom = false
    var surfaceClicked: ((String) -> Void)?
    private var bedRect = NSRect.zero, windowRect = NSRect.zero
    private var litSurface = "", litUntil = 0.0
    func highlight(_ slot: String) { litSurface = slot; litUntil = elapsed + 1.1; needsDisplay = true }
    private func surface(at point: NSPoint) -> String? {
        guard editingRoom, !outfitPreview || point.x < floor(bounds.width * 0.6) else { return nil }
        if bedRect.contains(point) { return "bed" }
        if let animal, animal.room[2] > 0, windowRect.contains(point) { return "win" }
        if petRect.contains(point) { return nil }
        return point.y >= bounds.height * 0.74 ? "floor" : "wall"
    }
    override var acceptsFirstResponder: Bool { bowlClicked != nil && bowlOut }
    /// Reached with Tab, so the bowl says what Return does; merely being the window's first view says nothing.
    private var tabbed = false
    override func becomeFirstResponder() -> Bool { tabbed = NSApp.currentEvent?.type == .keyDown; needsDisplay = true; return super.becomeFirstResponder() }
    override func resignFirstResponder() -> Bool { tabbed = false; needsDisplay = true; return super.resignFirstResponder() }
    override func keyDown(with event: NSEvent) {
        if acceptsFirstResponder && [36, 49, 76].contains(Int(event.keyCode)) { bowlClicked?(); return }
        super.keyDown(with: event)
    }
    private(set) var nameRect = NSRect.zero

    private enum FxKind { case heart, star, note, steam, petal, sparkle, seed }
    private var timer: Timer?
    private let started = Date()
    private var happyAt = -99.0, trickAt = -99.0, quickPatUntil = -99.0, treatAt = -99.0
    private var treatId = 0, treatReaction = "bounce"
    private var trickTurn = -1
    private var pokeRun = 0, lastPokeAt = -99.0, lineTurn = 0
    override var isFlipped: Bool { true }
    private var elapsed: Double { Date().timeIntervalSince(started) + 1.5 }
    private var pointer: NSPoint?, look = CGPoint.zero
    private var pressed = false, last = NSPoint.zero, travel: CGFloat = 0
    private var strokeAt = -99.0, strokeFrom = -99.0, particleAt = -99.0
    private var particles: [(at: NSPoint, born: Double, size: CGFloat, drift: CGFloat, kind: FxKind)] = []
    private var said = "", saidAt = -99.0
    private var petRect = NSRect.zero, bowlRect = NSRect.zero, headAt = NSPoint.zero
    private var patBtnRect = NSRect.zero, trickBtnRect = NSRect.zero
    private var hoverZone = 0
    private var tracking: NSTrackingArea?

    private var visibilityObservers = [NSObjectProtocol]()
    private func stopFrames() { timer?.invalidate(); timer = nil }
    private func refreshFrames() {
        guard let window, window.occlusionState.contains(.visible), !window.isMiniaturized, !isHiddenOrHasHiddenAncestor else {
            stopFrames(); return
        }
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.needsDisplay = true }
        RunLoop.main.add(t,forMode:.common); timer = t
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopFrames()
        let center = NotificationCenter.default
        visibilityObservers.forEach { center.removeObserver($0) }; visibilityObservers.removeAll()
        guard let window else { return }
        visibilityObservers.append(center.addObserver(forName:NSWindow.didChangeOcclusionStateNotification,object:window,queue:.main) { [weak self] _ in self?.refreshFrames() })
        visibilityObservers.append(center.addObserver(forName:NSWindow.willCloseNotification,object:window,queue:.main) { [weak self] _ in self?.stopFrames() })
        refreshFrames()
    }
    override func viewDidHide() { super.viewDidHide(); stopFrames() }
    override func viewDidUnhide() { super.viewDidUnhide(); refreshFrames() }
    deinit { timer?.invalidate(); visibilityObservers.forEach { NotificationCenter.default.removeObserver($0) } }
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
        if quickActions && fullness && animal != nil {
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
        trickAt = elapsed; trickTurn = (trickTurn+1)%3
        let origin = NSPoint(x: headAt.x, y: headAt.y - 28)
        spawnBurst(origin, .star, count: 4)
        spawnBurst(NSPoint(x: origin.x, y: origin.y + 8), .note, count: 3)
        say(a.trickLine(lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    func quickPat() {
        guard let a = animal else { return }
        quickPatUntil = elapsed + 2.2
        spawnBurst(NSPoint(x: headAt.x, y: headAt.y - 22), .heart, count: 4)
        say(a.patLine(lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    func celebrateMeal() {
        guard let a = animal else { return }
        spawnBurst(NSPoint(x: headAt.x, y: headAt.y - 20), .heart, count: 4)
        say(a.mealLine(lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    func celebrateTreat(_ treat: AnimalArt.Treat) {
        guard let a = animal else { return }
        treatId = treat.id; treatReaction = treat.reaction; treatAt = elapsed
        let fx: FxKind = treat.fx == "star" ? .star : treat.fx == "note" ? .note : treat.fx == "steam" ? .steam : treat.fx == "petal" ? .petal : treat.fx == "sparkle" ? .sparkle : treat.fx == "seed" ? .seed : .heart
        let origin = NSPoint(x: headAt.x, y: headAt.y - 24)
        spawnBurst(origin, fx, count: treat.isFavorite(a.kind) ? 7 : 5)
        if treat.isFavorite(a.kind) || treat.fx == "star" { spawnBurst(NSPoint(x: origin.x, y: origin.y - 6), .heart, count: 4) }
        say(treat.line(for: a, turn: lineTurn)); lineTurn += 1
        needsDisplay = true
    }

    private func say(_ text: String) { said = text; saidAt = elapsed }
    /// What the pet says after a game or a bet.
    func speak(_ text: String) { say(text); needsDisplay = true }
    private var stroking: Bool { travel >= 14 }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        // A click anywhere else on the stage finishes the name being typed.
        if editingName { window?.makeFirstResponder(nil); return }
        if companion != nil && companionBox.contains(p) { selectCompanion?(); return }
        if let rename = nameClicked, nameTag, nameRect.contains(p) { rename(); return }
        if quickActions && fullness && patBtnRect.contains(p) { quickPat(); return }
        if quickActions && fullness && trickBtnRect.contains(p) { doTrick(); return }
        if let feed = bowlClicked, bowlRect.contains(p) { feed(); return }
        if let slot = surface(at: p) { surfaceClicked?(slot); return }
        pressed = true; last = p; travel = 0; strokeFrom = -99
    }
    override func mouseDragged(with event: NSEvent) { moved(convert(event.locationInWindow, from: nil)) }
    override func mouseMoved(with event: NSEvent) { moved(convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) { pointer = nil; pressed = false; if hoverZone != 0 { hoverZone = 0; needsDisplay = true } }

    private func moved(_ p: NSPoint) {
        pointer = p
        let zone = (nameClicked != nil && nameTag && nameRect.contains(p)) ? 2
            : (quickActions && fullness && patBtnRect.contains(p)) ? 4
            : (quickActions && fullness && trickBtnRect.contains(p)) ? 5
            : (bowlClicked != nil && bowlRect.contains(p)) ? 3
            : (petRect.contains(p) || surface(at: p) != nil) ? 1 : 0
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
        if pokeRun >= 3 { pokeRun = 0; doTrick(); return }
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
        let h = bounds.height, floorY = h * 0.74
        let w = outfitPreview ? floor(bounds.width * 0.6) : bounds.width
        guard w >= 2, h >= 2 else { return }
        let t = elapsed
        if outfitPreview, let preview = animal {
            let right = bounds.width - w
            NSGraphicsContext.saveGraphicsState()
            let translated = NSAffineTransform(); translated.translateX(by:w,yBy:0); translated.concat()
            Self.paintRoom(w:right,h:h,floorY:floorY,wall:AnimalArt.item("wall",preview.room[0]),ground:AnimalArt.item("floor",preview.room[1]))
            drawMini(preview.atDesk,now:Int64(Date().timeIntervalSince1970),t:t,box:NSRect(x:0,y:24,width:right,height:h-56))
            NSGraphicsContext.restoreGraphicsState()
            drawLine("책상 모습",font:PixelTheme.smallFont(12),color:PetWindow.ink,in:NSRect(x:w,y:h-26,width:right,height:24))
            PetText.edge.setFill(); NSRect(x:w,y:0,width:2,height:h).fill()
        }
        NSGraphicsContext.saveGraphicsState()
        NSRect(x:0,y:0,width:w,height:h).clip()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let decor = animal?.room ?? Array(repeating: 0, count: Animal.decorSlots.count)
        let wallpaper = AnimalArt.item("wall", decor[0])
        let night = terrace ? PetTrips.garden(w,h,floorY,t,animal,companion) : Self.dark(wallpaper)
        if !terrace { Self.paintRoom(w: w, h: h, floorY: floorY, wall: wallpaper, ground: AnimalArt.item("floor", decor[1])) }

        let size = min(h * 0.88, w * (companion == nil ? 0.74 : 0.46))
        let lift: CGFloat = h > size * 1.22 ? 1.13 : 1.03
        var box = NSRect(x: (companion == nil ? w / 2 : w * (secondSelected ? 0.72 : 0.28)) - size / 2, y: h - size * lift, width: size, height: size)
        let stationary = box
        // The room's window hangs right of the pet, under the corner badge.
        windowRect = NSRect(x: min(w - size * 0.38 - 12, box.maxX + size * 0.10), y: floorY * 0.22, width: size * 0.38, height: size * 0.38)
        // Outdoor things stand along the fence, clear of one pet in the middle or two at the sides.
        if terrace { for item in AnimalArt.items where item.slot == "terrace" && decor[7] >> item.id & 1 != 0 {
            let side = size * 0.46
            AnimalPortrait.drawIcon("terrace", item.id, box: NSRect(x: w * PetTrips.spots[companion == nil ? 0 : 1][(item.id - 1) % 5] - side / 2, y: floorY + size * 0.05 - side, width: side, height: side), stand: true)
        } }
        if !terrace && decor[6] != 0 { AnimalPortrait.drawIcon("rug",decor[6],box:NSRect(x:w*0.05,y:stationary.maxY-size*0.21,width:w*0.9,height:size*0.29)) }
        if !terrace && decor[2] != 0 { AnimalPortrait.drawIcon("win", decor[2], box: windowRect) }
        // Furniture stands on the floor behind the pet, left of it (Windows: the same spot; the name tag stays in front).
        if !terrace && decor[5] != 0 { AnimalPortrait.drawIcon("furn", decor[5], box: NSRect(x: max(12, box.minX - size * 0.55), y: floorY + size * 0.06 - size * 0.55, width: size * 0.5, height: size * 0.55), stand: true) }
        companionBox = NSRect(x: w * (secondSelected ? 0.28 : 0.72) - size / 2, y: box.minY, width: size, height: size)
        let siblingFurniture = companionBox
        var playing = false
        if let companion {
            let sec = Int64(Date().timeIntervalSince1970), play = Animal.meet(t+138,pair:0)
            let eating = (0..<4).contains(sec-companion.fedAt)
            if let mine = animal {
                playing = !play.frame.isEmpty && !eating && sec-mine.fedAt>=4 && mine.hunger(sec)<2 && companion.hunger(sec)<2 &&
                    t-max(strokeAt,max(trickAt,treatAt))>4 && t>=quickPatUntil && Settings.get("focusMode") != "1"
            }
            if playing {
                let dir: CGFloat = secondSelected ? -1 : 1, sway = CGFloat(sin(t*4))
                box.origin.x += dir*CGFloat(play.leftDx)*size/84; companionBox.origin.x += dir*CGFloat(play.rightDx)*size/50
                if play.kind == 3 { box.origin.x += sway*size*0.08; companionBox.origin.x += sway*size*0.08 }
                if play.kind == 5 && decor[5] != 0 { companionBox.origin.y += max(0,sway)*size*0.14 }
                if play.kind == 1 { box.origin.y -= abs(sway)*size*0.06; companionBox.origin.y -= abs(sway)*size*0.06 }
                let toyX = (box.midX+companionBox.midX)/2+sway*size*0.13
                if play.kind == 2 { Sprites.color(0xFF7F50).setFill(); NSBezierPath(ovalIn:NSRect(x:toyX,y:floorY,width:size*0.07,height:size*0.07)).fill() }
                if play.kind == 4 {
                    let ribbon = NSBezierPath(); ribbon.move(to:NSPoint(x:toyX-size*0.1,y:floorY))
                    ribbon.curve(to:NSPoint(x:toyX+size*0.1,y:floorY),controlPoint1:NSPoint(x:toyX,y:floorY+size*0.09),controlPoint2:NSPoint(x:toyX,y:floorY-size*0.09))
                    NSColor.systemPink.setStroke(); ribbon.lineWidth = max(2,size*0.018); ribbon.stroke()
                }
            }
            AnimalPortrait.draw(companion, mood: eating ? "eat" : playing ? "happy" : "idle", t: t + 1.2, since: 99, box:siblingFurniture,bowlOut:eating,
                petOffset:CGPoint(x:companionBox.minX-siblingFurniture.minX,y:companionBox.minY-siblingFurniture.minY))
            drawLine(companion.name.isEmpty ? companion.fullTitle : companion.name, font: PixelTheme.font(), color: PetWindow.ink,
                     in: NSRect(x: siblingFurniture.minX, y: siblingFurniture.maxY - 16, width: size, height: 24))
        }
        bedRect = NSRect(x: stationary.minX + size * 0.17, y: stationary.minY + size * 0.81, width: size * 0.55, height: size * 0.16)
        let pet = NSRect(x: box.minX + size * 0.2, y: box.minY + size * 0.14, width: size * 0.6, height: size * 0.82)
        let bowl = bowlOut ? NSRect(x: stationary.minX + size * 0.72, y: stationary.minY + size * 0.83, width: size * 0.26, height: size * 0.16) : .zero
        headAt = NSPoint(x: box.minX + size * 0.5, y: box.minY + size * 0.34)
        var target = CGPoint.zero
        if let p = pointer { target = CGPoint(x: max(-1, min(1, (p.x - headAt.x) / (size * 0.45))), y: max(-1, min(1, (p.y - headAt.y - size * 0.1) / (size * 0.45)))) }
        look = CGPoint(x: look.x + (target.x - look.x) * 0.18, y: look.y + (target.y - look.y) * 0.18)

        if let a = animal {
            let now = Int64(Date().timeIntervalSince1970)
            var mood = playing ? "happy" : "idle"
            var since = 99.0
            if t - treatAt >= 0 && t - treatAt < 4.0 { mood = "treat:" + treatReaction; since = t - treatAt }
            else if now - a.fedAt >= 0 && now - a.fedAt < 4 { mood = "eat" }
            else if t - strokeAt < 0.45 || t < quickPatUntil { mood = "pat" }
            else if t - trickAt >= 0 && t - trickAt < 2.0 { mood = trickTurn == 0 ? "wave" : trickTurn == 2 ? "pawsUp" : "trick"; since = t - trickAt }
            else if t - happyAt >= 0 && t - happyAt < 1.6 { mood = "happy"; since = t - happyAt }
            else if a.hunger(now) == 2 { mood = "sad" }

            if a.bed == 0 && a.house == 0 {
                let rugRect = NSRect(x: stationary.minX + size * 0.10, y: stationary.maxY - size * 0.125, width: size * 0.80, height: size * 0.135)
                let rug = NSBezierPath(ovalIn: rugRect)
                Sprites.color(0xF6DCC2).setFill(); rug.fill()
                rug.lineWidth = 2; Sprites.color(0xD9B38C).setStroke(); rug.stroke()
                let stitch = NSBezierPath(ovalIn: rugRect.insetBy(dx: 6, dy: 3))
                stitch.setLineDash([3, 3], count: 2, phase: 0); stitch.lineWidth = 1
                Sprites.color(0xBA8E68).withAlphaComponent(0.55).setStroke(); stitch.stroke()
            }
            let shadowScale = AnimalPortrait.shadowScale(mood, since)
            let sw = size * 0.50 * shadowScale, sh = size * 0.065 * shadowScale
            Sprites.color(0x5A3A22).withAlphaComponent(0.23 * shadowScale).setFill()
            NSBezierPath(ovalIn: NSRect(x: box.minX + (size - sw) / 2, y: box.maxY - size * 0.085 + (size * 0.065 - sh) / 2, width: sw, height: sh)).fill()

            if hoverZone == 3 && bowlClicked != nil && mood != "eat" && !mood.hasPrefix("treat:") {
                Sprites.color(0xFFF3B0).withAlphaComponent(0.42).setFill()
                NSBezierPath(ovalIn: bowl.insetBy(dx: -4, dy: -3)).fill()
            }

            AnimalPortrait.draw(a,mood:mood,t:t,since:since,box:stationary,bowlOut:bowlOut,look:look,
                treatId:mood.hasPrefix("treat:") ? treatId : 0,petOffset:CGPoint(x:box.minX-stationary.minX,y:box.minY-stationary.minY))
            // Its toy on the floor, right of the bowl.
            if !terrace && a.room[3] != 0 { AnimalPortrait.drawIcon("toy", a.room[3], box: NSRect(x: stationary.maxX + size * 0.05, y: stationary.minY + size * 0.72, width: size * 0.25, height: size * 0.25)) }
            if companion != nil { PetTrips.paw(box) }
            if fullness { drawFullnessBadge(a, now: now) }
        }
        // The buttons first: the name sign stands clear of them, both on the floor left of the bed (2026-12-19).
        let quick = quickActions && fullness && animal != nil
        if quick { drawQuickButtons(h: h, box: stationary) }
        if nameTag, let named = animal { drawNameTag(named.name, box: stationary, above: quick ? patBtnRect.minY : h) }
        if pet != petRect || bowl != bowlRect { petRect = pet; bowlRect = bowl; window?.invalidateCursorRects(for: self) }
        drawParticles(t)
        drawSaid(t, box: box)
        if editingRoom && t < litUntil {
            let areas = ["win": windowRect, "bed": bedRect, "wall": NSRect(x: 0, y: 0, width: w, height: floorY), "floor": NSRect(x: 0, y: floorY, width: w, height: h - floorY)]
            if let rect = areas[litSurface] {
                let edge = NSBezierPath(rect: rect.insetBy(dx: 2, dy: 2))
                edge.lineWidth = 2; edge.setLineDash([5, 4], count: 2, phase: 0)
                PetText.board.withAlphaComponent(0.72 * CGFloat(min(1, litUntil - t))).setStroke(); edge.stroke()
            }
        }
        if acceptsFirstResponder && (hoverZone == 3 || tabbed) && !bowl.isEmpty {
            let width = ceil(textWidth("무료 밥 주기", PixelTheme.font())) + 20, height: CGFloat = 26
            let tip = NSRect(x: max(0, min(bounds.width - width, bowl.midX - width / 2)).rounded(), y: (bowl.minY - height).rounded(), width: width, height: height)
            PixelTheme.frame(tip, fill: PixelTheme.picked)
            drawLine("무료 밥 주기", font: PixelTheme.font(), color: PixelTheme.ink, in: tip)
        }

        let ink = PetWindow.ink

        // The caption stops short of the corner badge instead of running under it.
        let right = corner.isEmpty ? w - 14 : drawCornerBadge(corner, width: w) - 8
        let cut = NSMutableParagraphStyle(); cut.lineBreakMode = .byTruncatingTail
        (caption as NSString).draw(in: NSRect(x: 14, y: 10, width: max(40, right - 14), height: 24), withAttributes: [.font: PixelTheme.font(18), .foregroundColor: night ? NSColor.white : ink, .paragraphStyle: cut])
    }

    private static func hexValue(_ item: AnimalArt.Item?, _ key: String, _ fallback: Int) -> Int {
        guard let text = item?.style[key], text.count == 7, let value = Int(text.dropFirst(), radix: 16) else { return fallback }
        return value
    }
    private static func hex(_ item: AnimalArt.Item?, _ key: String, _ fallback: Int) -> NSColor { Sprites.color(hexValue(item, key, fallback)) }
    /// A night wallpaper: what is written on the wall turns light. Lightness as Windows' GetBrightness: (max + min) / 2.
    static func dark(_ wall: AnimalArt.Item?) -> Bool {
        guard wall != nil else { return false }
        let v = hexValue(wall, "a", 0xFFFFFF)
        let parts = [(v >> 16) & 255, (v >> 8) & 255, v & 255]
        return Double(parts.max()! + parts.min()!) / 510 < 0.45
    }
    private static func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) { NSBezierPath(ovalIn: NSRect(x: x, y: y, width: w, height: h)).fill() }
    private static func block(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) { NSBezierPath(rect: NSRect(x: x, y: y, width: w, height: h)).fill() }

    /// The room behind the pet (2026-12-07): the wall down to floorY, the boards below it. With no wallpaper or floor of its
    /// own (0 in "animalRoom") it is the cream dots and oak boards it always was. A cell's swatch is the same paint, wall
    /// only or floor only (Windows: PaintRoom).
    static func paintRoom(w: CGFloat, h: CGFloat, floorY: CGFloat, wall: AnimalArt.Item?, ground: AnimalArt.Item?) {
        let trimH: CGFloat = 8
        if floorY > 1 {
            NSGradient(starting: hex(wall, "a", 0xFEF7EB), ending: hex(wall, "b", 0xFAECD8))?.draw(in: NSRect(x: 0, y: 0, width: w, height: floorY), angle: 90)
            let pattern = wall?.style["pattern"] ?? "dot"
            let bottom = floorY - trimH - 6, band: CGFloat = 16, gap: CGFloat = 36
            hex(wall, "mark", 0xF0DCC2).withAlphaComponent(wall == nil ? 0.55 : 0.78).setFill()
            if pattern == "stripe" || pattern == "check" {
                var x: CGFloat = 10
                while x < w { block(x, 0, band, floorY - trimH); x += gap }
            }
            if pattern == "check" {
                var y: CGFloat = 10
                while y + band < bottom { block(0, y, w, band); y += gap }
            }
            if pattern == "dot" || pattern == "star" || pattern == "cloud" {
                let step: CGFloat = pattern == "dot" ? 28 : pattern == "star" ? 46 : 132
                let rows: CGFloat = pattern == "cloud" ? 50 : step
                var y: CGFloat = 16, row = 0
                while y < bottom {
                    var x = CGFloat(row % 2) * (step / 2) + 12, n = 0
                    while x < w {
                        if pattern == "dot" { oval(x, y, 4, 4) }
                        else if pattern == "cloud" { oval(x, y + 6, 26, 12); oval(x + 9, y, 24, 17); oval(x + 24, y + 7, 22, 11) }
                        else if (n + row) % 2 == 1 { oval(x, y, 3, 3) }
                        else {
                            let r: CGFloat = 6, q = r * 0.28, star = NSBezierPath()
                            let points = [NSPoint(x: x, y: y - r), NSPoint(x: x + q, y: y - q), NSPoint(x: x + r, y: y), NSPoint(x: x + q, y: y + q),
                                          NSPoint(x: x, y: y + r), NSPoint(x: x - q, y: y + q), NSPoint(x: x - r, y: y), NSPoint(x: x - q, y: y - q)]
                            star.move(to: points[0]); for p in points.dropFirst() { star.line(to: p) }; star.close(); star.fill()
                        }
                        x += step; n += 1
                    }
                    y += rows; row += 1
                }
            }
            // The sunlit patch: not on a night wall, and not in a cell's swatch (wall only).
            if !dark(wall) && h - floorY >= 1 {
                Sprites.color(0xFFFDF6).withAlphaComponent(0.22).setFill()
                oval(w * 0.24, h * 0.08, w * 0.52, floorY * 0.9)
            }
            hex(wall, "trim", 0xF5E3CA).setFill(); block(0, floorY - trimH, w, trimH)
            hex(wall, "line", 0xE2C8A6).setStroke()
            let trimLine = NSBezierPath(); trimLine.lineWidth = 1; trimLine.move(to: NSPoint(x: 0, y: floorY - trimH)); trimLine.line(to: NSPoint(x: w, y: floorY - trimH)); trimLine.stroke()
        }
        if h - floorY < 1 { return }
        NSGradient(starting: hex(ground, "a", 0xEBCBA0), ending: hex(ground, "b", 0xDFBA8A))?.draw(in: NSRect(x: 0, y: floorY, width: w, height: h - floorY), angle: 90)
        let seamColor = hex(ground, "seam", 0xCFA676), boards = ground?.style["pattern"] ?? "plank"
        let seam = NSBezierPath(); seam.lineWidth = 2; seamColor.setStroke()
        if boards == "plank" {
            let midY = floorY + (h - floorY) * 0.52
            var x: CGFloat = 34
            while x < w { seam.move(to: NSPoint(x: x, y: midY)); seam.line(to: NSPoint(x: x + 34, y: midY)); x += 92 }
        } else if boards == "tile" {
            seamColor.withAlphaComponent(0.43).setFill()
            let side: CGFloat = 34
            var top = floorY, row = 0
            while top < h {
                var x = CGFloat(row % 2) * side
                while x < w { block(x, top, side, min(side, h - top)); x += side * 2 }
                top += side; row += 1
            }
        } else if boards == "grass" {
            var x: CGFloat = 14, n = 0
            while x < w {
                let y = floorY + (h - floorY) * (0.34 + CGFloat(n % 3) * 0.22)
                seam.move(to: NSPoint(x: x, y: y)); seam.line(to: NSPoint(x: x - 3, y: y - 6))
                seam.move(to: NSPoint(x: x, y: y)); seam.line(to: NSPoint(x: x + 3, y: y - 7))
                x += 38; n += 1
            }
        }
        seam.move(to: NSPoint(x: 0, y: floorY)); seam.line(to: NSPoint(x: w, y: floorY))
        seam.stroke()
    }

    /// The name tag in its style (the room's "tag"; none: the wooden one it always was). The pet room's cells draw it too.
    static func drawTag(_ tag: NSRect, style: AnimalArt.Item?, hovered: Bool, editing: Bool) {
        let stand = NSBezierPath(); stand.lineWidth = 3; hex(style, "stand", 0x9E663C).setStroke()
        stand.move(to: NSPoint(x: tag.midX, y: tag.maxY)); stand.line(to: NSPoint(x: tag.midX, y: tag.maxY + 10)); stand.stroke()
        let fill = hex(style, "fill", 0xF6DCAD)
        let plate = NSBezierPath(roundedRect: tag, xRadius: 7, yRadius: 7)
        (editing ? NSColor.white : hovered ? (fill.blended(withFraction: 0.5, of: .white) ?? fill) : fill).setFill(); plate.fill()
        plate.lineWidth = 2; (hovered ? PetText.board : hex(style, "edge", 0x7A4E36)).setStroke(); plate.stroke()
    }
    static func tagInk(_ style: AnimalArt.Item?) -> NSColor { hex(style, "ink", 0x3A2E39) }
    static func tagMark(_ style: AnimalArt.Item?) -> String {
        guard let mark = style?.style["mark"], !mark.isEmpty else { return "" }
        return mark + " "
    }

    private func drawFullnessBadge(_ a: Animal, now: Int64) {
        // A pixel gauge: ten cells, like a game's HP bar (Windows: DrawFullnessBadge).
        let full = a.fullness(now), hunger = a.hunger(now), stateText = a.hungerLabel(now)
        let font = PixelTheme.font(), cells = 10, cell: CGFloat = 9
        let head = ceil(textWidth("배부름", font)), labelW = ceil(textWidth(stateText, font))
        let card = NSRect(x: 12, y: 42, width: head + labelW + CGFloat(cells) * cell + 44, height: 30)
        PixelTheme.frame(card)
        drawLine("배부름", font: font, color: PixelTheme.ink, in: NSRect(x: card.minX + 10, y: card.minY, width: head + 2, height: card.height), align: .left)
        let lit = max(1, Int((full * Double(cells)).rounded(.up)))
        let bar = NSRect(x: card.minX + 18 + head, y: card.minY + 8, width: CGFloat(cells) * cell, height: 14)
        PixelTheme.ink.setFill(); NSRect(x: bar.minX - 1, y: bar.minY - 1, width: bar.width + 1, height: bar.height + 2).fill()
        for i in 0..<cells {
            let c = NSRect(x: bar.minX + CGFloat(i) * cell, y: bar.minY, width: cell - 1, height: bar.height)
            Sprites.color(i >= lit ? 0xF0E6D8 : hunger == 0 ? 0x5BBE76 : hunger == 1 ? 0xF4B236 : 0xE85462).setFill(); c.fill()
            if i < lit { NSColor.white.withAlphaComponent(0.35).setFill(); NSRect(x: c.minX, y: c.minY, width: c.width, height: 2).fill(using: .sourceOver) }
        }
        drawLine(stateText, font: font, color: Sprites.color(hunger == 2 ? 0xC83E4B : 0x6E5846), in: NSRect(x: bar.maxX + 8, y: card.minY, width: labelW + 2, height: card.height), align: .left)
    }

    /// Returns the badge's left edge.
    @discardableResult private func drawCornerBadge(_ text: String, width: CGFloat) -> CGFloat {
        let font = PixelTheme.font()
        let attr = PetText.starred(text, font: font, color: PetWindow.ink)
        let size = attr.size()
        let badge = NSRect(x:floor(width-size.width-32),y:9,width:ceil(size.width)+20,height:30)
        PixelTheme.frame(badge,fill:text.contains(AnimalShop.star) ? PixelTheme.picked : PixelTheme.cream)
        attr.draw(at:NSPoint(x:badge.minX+10,y:floor(badge.midY-size.height/2)))
        return badge.minX
    }

    private func drawQuickButtons(h: CGFloat, box: NSRect) {
        let font = PixelTheme.font(), bh: CGFloat = 34, y = h - bh - 7
        let b1 = ceil(textWidth("쓰다듬기", font)) + 28, b2 = ceil(textWidth("재주 보기", font)) + 28
        let room = Self.bedLeft(box) - 12 // side by side they ran over the bed's rim (Windows at 150 % mostly)
        if b1 + 6 + b2 > room && max(b1, b2) <= room {
            patBtnRect = NSRect(x: 12, y: y - bh - 6, width: max(b1, b2), height: bh); trickBtnRect = NSRect(x: 12, y: y, width: max(b1, b2), height: bh)
        } else {
            patBtnRect = NSRect(x: 12, y: y, width: b1, height: bh)
            trickBtnRect = NSRect(x: patBtnRect.maxX + 6, y: y, width: b2, height: bh)
        }
        for (rect, title, zone) in [(patBtnRect, "쓰다듬기", 4), (trickBtnRect, "재주 보기", 5)] {
            PixelTheme.raised(rect, face: 0xFFF6E2, light: 0xFFFFFF, shade: 0xE6D2AC, lip: 4, flipped: true, lit: hoverZone == zone)
            drawLine(title, font: font, color: PixelTheme.ink, in: NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - 4))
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
            case .seed: // a watermelon seed spat out: a dark drop with a light glint (Windows: the same)
                Sprites.color(0x2E221E).withAlphaComponent(alpha).setFill()
                NSBezierPath(ovalIn: NSRect(x: x - s * 0.18, y: y - s * 0.28, width: s * 0.36, height: s * 0.56)).fill()
                NSColor.white.withAlphaComponent(alpha * 0.6).setFill()
                NSBezierPath(ovalIn: NSRect(x: x - s * 0.08, y: y - s * 0.18, width: s * 0.1, height: s * 0.16)).fill()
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
        let words = NSAttributedString(string: said, attributes: [.font: PixelTheme.font(), .foregroundColor: PetWindow.ink.withAlphaComponent(alpha)])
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

    /// Where the bed or rug begins, less a little air: the sign and the buttons stand left of it.
    private static func bedLeft(_ box: NSRect) -> CGFloat { box.minX + box.width * 0.07 - 6 }
    private func drawNameTag(_ name: String, box: NSRect, above: CGFloat) {
        let style = AnimalArt.item("tag", animal?.room[4] ?? 0)
        let text = Self.tagMark(style) + (name.isEmpty ? "이름 짓기" : name) + (nameClicked != nil ? "  ✎" : "")
        let inkColor = !name.isEmpty ? Self.tagInk(style) : style != nil ? Self.tagInk(style).withAlphaComponent(0.67) : Sprites.color(0x9A7050)
        let words = NSAttributedString(string: text, attributes: [.font: PixelTheme.font(), .foregroundColor: inkColor])
        let size = editingName ? NSAttributedString(string: String(repeating: "가", count: Animal.nameLength) + " ", attributes: [.font: PixelTheme.font()]).size() : words.size()
        var tag = NSRect(x: Self.bedLeft(box) - size.width - 18, y: box.minY + box.height * 0.62, width: size.width + 18, height: size.height + 9)
        if tag.minX < 10 { tag.origin.x = 10 }
        tag.origin.y = min(max(tag.minY, bounds.height * 0.74 + 4 - tag.height / 2), above - 6 - tag.height)
        nameRect = tag
        Self.drawTag(tag, style: style, hovered: hoverZone == 2 && nameClicked != nil, editing: editingName)
        if !editingName { words.draw(at: NSPoint(x: (tag.minX + 9).rounded(), y: (tag.minY + 4).rounded())) }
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
    private var titleFont: NSFont { PixelTheme.font() }
    private var detailFont: NSFont { PixelTheme.smallFont(12) }
    private var boldFits = true, shown = ""
    /// The name in bold where every name of the grid fits; else all of them small, a long one without its last word.
    func fit(_ width: CGFloat) {
        setFrameSize(NSSize(width: width, height: frame.height))
        boldFits = textWidth(caption, titleFont) <= width - 8
        shown = PixelTheme.shorten(caption, detailFont, width - 8) // the tooltip keeps all of it
    }
    override var isFlipped: Bool { true }
    init() { super.init(frame: NSRect(x: 0, y: 0, width: 90, height: 116)) }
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
    /// One thing of the pet's: its drawing, or a swatch of what is painted in code (the wall, the floor, the name tag). Gifts show the same.
    static func drawThing(_ slot: String, _ id: Int, _ icon: NSRect) {
        let item = AnimalArt.item(slot, id)
        if slot == "wall" || slot == "floor" {
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: icon, xRadius: 6, yRadius: 6).addClip()
            let move = NSAffineTransform(); move.translateX(by: icon.minX, yBy: icon.minY); move.concat()
            AnimalStage.paintRoom(w: icon.width, h: icon.height, floorY: slot == "wall" ? icon.height : 0, wall: slot == "wall" ? item : nil, ground: slot == "floor" ? item : nil)
            NSGraphicsContext.restoreGraphicsState()
        } else if slot == "tag" {
            let tag = NSRect(x: icon.minX + icon.width * 0.14, y: icon.minY + icon.height * 0.22, width: icon.width * 0.72, height: icon.height * 0.42)
            AnimalStage.drawTag(tag, style: item, hovered: false, editing: false)
            drawLine(AnimalStage.tagMark(item) + "이름", font: PixelTheme.font(), color: AnimalStage.tagInk(item), in: tag)
        } else { AnimalPortrait.drawIcon(slot, id, box: icon) }
    }
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.petCard(bounds,picked:selected,trying:trying,hovered:hovered)
        if sparkle { PetText.star(at: NSPoint(x: 12, y: 12), radius: 5) }
        let icon = NSRect(x: 8, y: 8, width: bounds.width - 16, height: bounds.height - 56)
        if let pet, slot=="album" { PetTrips.draw(icon,pet,id,shadow:dim) }
        else if let pet {
            AnimalPortrait.draw(pet, mood: "idle", t: 1.5, since: 99, box: NSRect(x: icon.minX + (icon.width - icon.height) / 2, y: icon.minY, width: icon.height, height: icon.height), bowlOut: false, twinkle: false)
        } else if id == 0 && !["bowl", "wall", "floor", "tag"].contains(slot) {
            drawLine("없음", font: PixelTheme.font(), color: Sprites.color(0xA89C90), in: icon)
        } else { Self.drawThing(slot, id, icon) }
        // The marks go over the picture: a wallpaper's swatch fills its corner.
        if favorite {
            let tag = NSRect(x: 5, y: 5, width: 20, height: 18)
            PixelTheme.frame(tag, fill: Sprites.color(0xFFE4EC), edge: Sprites.color(0xD9486F))
            drawLine("♥", font: PixelTheme.smallFont(), color: Sprites.color(0xD9486F), in: tag)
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
        let muted = Sprites.color(0x756859)
        let captionBox = NSRect(x: 4, y: bounds.height - 44, width: bounds.width - 8, height: 19)
        let noteBox = NSRect(x: 6, y: bounds.height - 24, width: bounds.width - 12, height: 16)
        let bold = superview?.subviews.allSatisfy { ($0 as? AnimalCell)?.boldFits ?? true } ?? boldFits
        drawLine(bold || shown.isEmpty ? caption : shown, font: bold ? titleFont : detailFont, color: dim ? muted : PetWindow.ink, in: captionBox)
        let price = note.hasPrefix(AnimalShop.star)
        let detailInk = trying ? Sprites.color(0x9C3354) : selected ? PetText.board : price ? Sprites.color(0x825518) : muted
        if price {
            let line = PetText.starred(note, font: detailFont, color: detailInk)
            line.draw(at: NSPoint(x: (noteBox.midX - line.size().width / 2).rounded(), y: (noteBox.midY - line.size().height / 2).rounded()))
        } else { drawLine(note, font: detailFont, color: detailInk, in: noteBox) }
    }
}

/// 펫 바꾸기's ② box: the chosen kind's coats, tinted and framed so they read as belonging to it.
final class TrayView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0xFFF5DC).setFill(); bounds.fill()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1)); edge.lineWidth = 2; PetText.board.setStroke(); edge.stroke()
    }
}

/// Cozy avatar-style Pet Room: unified wardrobe + shop, interactive care & 12 treats with favorite badges,
/// and two-step breed/coat adoption (Windows: AnimalRoomWindow).
final class AnimalRoomWindow: NSWindow, NSWindowDelegate, NSTextFieldDelegate {
    let stage = AnimalStage()
    private static func shelfHeight(_ page: String) -> CGFloat { page == "play" ? 554 : page == "home" ? 490 : 700 }
    private static let pages = ["home", "dress", "food", "pets", "album", "terrace"]
    private static let titles = ["펫 방 홈", "꾸미기", "밥·간식", "펫 바꾸기", "소풍·도감", "테라스"]
    private let tabs = NSStackView()
    private let tabWood = PixelWoodBar()
    private let pinned = FlippedView()
    private var placingInHeader = false
    private let body = FlippedView()
    private let scroll = NSScrollView()
    private let actionBar = NSView()
    private let status = NSTextField(labelWithString: "")
    private let buy = PixelButton(title: "", target: nil, action: nil), other = PixelButton(title: "", target: nil, action: nil)
    private let minutes: () -> Int, today: () -> Int // stars' minutes since they began; minutes studied today for the draw and homework
    private var news = ""        // said once in the footer by the next build: what a box, a game or a bet gave
    private var adopting = false // the coat picked next is a second pet's, and mine goes to rest
    private var page: String
    private var dressPreview: (slot: String, id: Int)?
    private var offsets: [String: CGFloat] = [:]
    private var renderedShelf: String?
    private let gameHeader = FlippedView()
    private var collection = 0
    private var slot = "hat"
    private var pickKind = -1
    private var nameField: NSTextField?
    private var savingName = false
    private var scrollTarget: NSRect?
    func pick(_ kind: Int) { pickKind = kind; build() }
    func show(_ kind: String) { slot = kind; trying = nil; build() }
    var trying: (slot: String, id: Int)? { didSet { if let t = trying, !["meal","treat","coat","terrace"].contains(t.slot) { slot = t.slot }; rebuild() } }
    var changed: () -> Void = {}

    private var secondSelected = false
    private var petKey: String { secondSelected ? "animal2" : "animal" }
    private var current: Animal? { AnimalShop.mine(petKey) }
    func selectPet(_ second: Bool) { if secondSelected != second { selectCompanion() } }
    private func selectCompanion() {
        guard AnimalShop.mine("animal2") != nil else { return }
        secondSelected.toggle(); pickKind = -1; dressPreview = nil; trying = nil; adopting = false; rebuild()
    }
    private static var now: Int64 { Int64(Date().timeIntervalSince1970) }
    private static let slotTitles = ["hat": "모자", "neck": "목·망토", "bed": "방석", "bowl": "밥그릇", "house": "집",
                                     "wall": "벽지", "floor": "바닥", "win": "창문", "toy": "장난감", "tag": "팻말", "furn": "가구", "rug":"러그", "terrace":"야외"]
    private static let quiet = Sprites.color(0x827060)

    init(minutes: @escaping () -> Int, start: String = "home", today: @escaping () -> Int = { 0 }) {
        self.minutes = minutes; self.today = today
        page = AnimalShop.mine() == nil && start != "play" ? "pets" : start
        if page != start && start != "home" { wanted = start }
        let height = min(Self.shelfHeight(page), (NSScreen.main?.visibleFrame.height ?? 760) - 40)
        super.init(contentRect: NSRect(x: 0, y: 0, width: 656, height: height), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        title = "펫 방 · 공부 친구"; isReleasedWhenClosed = false; delegate = self; dressPixel()
        level = .floating; contentMinSize = NSSize(width:540,height:400)
        let root = PixelPage(frame: NSRect(x: 0, y: 0, width: 656, height: height)); contentView = root
        root.addSubview(stage)
        stage.selectCompanion = { [weak self] in self?.selectCompanion() }
        stage.nameClicked = { [weak self] in self?.editName() }
        stage.bowlClicked = { [weak self] in self?.feed() }
        stage.surfaceClicked = { [weak self] slot in
            guard let self else { return }
            self.slot = slot; self.trying = nil; self.stage.highlight(slot)
        }
        stage.setAccessibilityLabel("무료 밥 주기")
        tabs.orientation = .horizontal; tabs.distribution = .fillEqually; tabs.spacing = 6
        for (index, key) in Self.pages.enumerated() {
            let button = ClosureButton(Self.titles[index], kind: .tab) { [weak self] in
                self?.openPage(key)
            }
            button.heightAnchor.constraint(equalToConstant: 32).isActive = true
            tabs.addArrangedSubview(button)
        }
        root.addSubview(tabWood); root.addSubview(tabs); root.addSubview(gameHeader); root.addSubview(pinned)
        scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.documentView = body; root.addSubview(scroll)
        actionBar.wantsLayer = true
        actionBar.layer?.backgroundColor = Sprites.color(0xF8F1E3).cgColor
        root.addSubview(actionBar)
        status.textColor = PetWindow.ink; status.maximumNumberOfLines = 2; status.lineBreakMode = .byWordWrapping; root.addSubview(status)
        status.font = PixelTheme.font()
        buy.target = self; buy.action = #selector(buyNow); root.addSubview(buy)
        other.target = self; other.action = #selector(otherNow); root.addSubview(other)
        build(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private var balance: Int { AnimalShop.balance(minutes()) }
    var stars: Int { balance }
    private func save(_ a: Animal) { store { try AnimalShop.write(a, key: self.petKey) } }
    private func store(_ write: () throws -> Void) {
        do { try write(); changed() }
        catch { let alert = PixelAlert(); alert.messageText = "펫 저장 실패"; alert.informativeText = error.localizedDescription; alert.runModal() }
    }
    func reload() {
        // A minute of study updates the shelf, but must not detach a live game from the window.
        if savingName || (page == "play" && game != nil) { return }
        // A linked account reloads every 10 s (user, 2026-12-16: 놀이 화면이 깜빡거려; Windows: Reload).
        if page == "play" && playShown == builtPlay { status.attributedStringValue = playStatus; return }
        rebuild()
    }
    private(set) var builds = 0
    private var builtPlay = ""
    private var playStatus: NSAttributedString {
        PetText.starred("내 별  \(AnimalShop.star) \(PetText.grouped(balance))       오늘 놀이로 받은 별  \(AnimalShop.play().earned)   ·   내기 제외", font: PixelTheme.font(), color: status.textColor ?? PixelTheme.ink)
    }
    /// What the play shelf shows besides the status line: a reload rebuilds it only when one of these moved.
    private var playShown: String {
        let studied = today(), balance = self.balance
        let numbers = section == "draw" ? "\(min(studied, AnimalShop.drawAfter)):\(max(0, AnimalShop.boxPrice - balance))"
            : section == "homework" ? "\(min(studied, AnimalShop.homeworkStudy))"
            : "\(studied >= AnimalShop.drawAfter):\(studied >= AnimalShop.homeworkStudy)"
        let saved = ["animal", "animalOwn", "animalTreats", "animalExtra", "animalPlay", "animalRoom", "animal2", "animalLocks", "animalOff", "passes", "tour", "album", "arcadeStats", "jumpSkin"].map { Settings.get($0) }
        return ([section, numbers] + saved).joined(separator: "|")
    }
    func playTreat(_ id: Int) {
        guard let t = AnimalArt.treat(id) else { return }
        stage.animal = self.current
        stage.celebrateTreat(t)
        rebuild()
    }
    private func feed() {
        guard var fed = self.current else { return }
        fed.fedAt = Self.now
        let otherKey = secondSelected ? "animal" : "animal2"
        if var other = AnimalShop.mine(otherKey) {
            other.fedAt = fed.fedAt
            store { try Settings.setMany((self.petKey, fed.code), (otherKey, other.code)) }
        } else { save(fed) }
        stage.animal = fed; stage.celebrateMeal()
        if page == "food" { openPage("home") } else { rebuild() }
    }

    private var queued = false
    private func rebuild() {
        if queued { return }
        queued = true
        DispatchQueue.main.async { [weak self] in guard let self else { return }; self.queued = false; self.build() }
    }
    /// Where I was going when there was no pet yet: it opens once one has been brought home.
    private var wanted = ""
    /// 펫 이름 바꾸기 in the whole menu: the tag on the home page, ready to type on.
    func askName() { openPage("home"); if current != nil { DispatchQueue.main.async { [weak self] in self?.editName() } } }
    func openPage(_ destination: String) {
        finishName(keep: true)
        if current == nil && destination != "play" { wanted = destination == "home" || destination == "pets" ? "" : destination }
        let next = self.current == nil && destination != "play" ? "pets" : destination
        if page != next {
            if page == "play" { game?.pause() }
            if page == "dress" { dressPreview = trying }
            trying = next == "dress" ? dressPreview : nil
            if let t = trying, AnimalShop.owned().contains(t.slot + String(t.id)) { trying = nil }
            let roomModeChanged = Self.shelfHeight(page) != Self.shelfHeight(next)
            adopting = false; page = next
            if roomModeChanged {
                let work = screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? frame
                let height = min(work.height - 32, Self.shelfHeight(page))
                setContentSize(NSSize(width:contentView?.bounds.width ?? 656,height:height))
                let y = max(work.minY,min(frame.minY,work.maxY-frame.height))
                if frame.minY != y { setFrameOrigin(NSPoint(x:frame.minX,y:y)) }
            }
        }
        rebuild()
    }
    private var decorating: Bool { Animal.decorSlots.contains(slot) }
    private var dressSlots: [String] { decorating ? Animal.decorSlots.filter { $0 != "terrace" } : Animal.roomSlots } // the terrace has a tab of its own

    private var cursor = NSPoint(x: 16, y: 10), rowHeight: CGFloat = 0, margin: CGFloat = 16, rightmost: CGFloat = 0
    private var limit: CGFloat { scroll.contentSize.width - margin }
    private func place(_ v: NSView) {
        var rightEdge = limit
        if let cell = v as? AnimalCell {
            let scrollbar = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
            rightEdge = min(scroll.contentSize.width, scroll.frame.width - scrollbar) - margin
            let usableWidth = max(84, rightEdge - margin)
            let columns = max(1, Int((usableWidth + 8) / (84 + 8)))
            let width = floor((usableWidth - CGFloat(columns - 1) * 8) / CGFloat(columns))
            cell.fit(width)
            cell.toolTip = cell.caption
            cell.setAccessibilityLabel(cell.caption)
            cell.setAccessibilityHelp(cell.note)
        }
        if cursor.x > margin && cursor.x + v.frame.width > rightEdge { newRow() }
        v.setFrameOrigin(cursor); (placingInHeader ? pinned : body).addSubview(v)
        rightmost = max(rightmost, cursor.x + v.frame.width)
        cursor.x += v.frame.width + 8; rowHeight = max(rowHeight, v.frame.height)
    }
    private func newRow(_ gap: CGFloat = 8) { if rowHeight > 0 { cursor.y += rowHeight + gap }; cursor.x = margin; rowHeight = 0 }
    private func label(_ text: String, color: NSColor = PetWindow.ink) -> NSTextField { PixelTheme.label(text, color: color) }
    private func heading(_ text: String) { newRow(12); place(label(text)); newRow(4) }

    private func updateStage(_ a: Animal?) {
        var shown = a ?? Animal(kind: max(0, pickKind), fedAt: Self.now - 3600)
        var previewingKind = page == "pets" && pickKind >= 0 && a != nil && pickKind != a!.kind
        if previewingKind, let cur = a {
            shown = Animal(kind: pickKind, fedAt: Self.now - 3600, hat: cur.hat, neck: cur.neck, bed: cur.bed, bowl: cur.bowl, house: cur.house, room: cur.room)
        }
        // A rare coat being looked at before it is bought.
        if page == "pets", let cur = a, let t = trying, t.slot == "coat", t.id >= 1, t.id <= AnimalArt.kinds.count {
            shown = cur; shown.kind = t.id - 1; shown.design = AnimalArt.kinds[t.id - 1].designs.count - 1; previewingKind = true
        }
        if page == "dress" || page == "terrace", let t = trying { shown = shown.with(t.slot,t.id); shown.matchDeskOutfit() }
        stage.terrace = page=="terrace"
        if stage.terrace { shown.house=0 }
        stage.animal = shown
        stage.companion = !previewingKind && page != "dress" ? AnimalShop.mine(secondSelected ? "animal" : "animal2") : nil
        stage.secondSelected = secondSelected
        stage.outfitPreview = page == "dress" && a != nil
        stage.nameTag = a != nil && !previewingKind
        stage.fullness = a != nil && !previewingKind && page != "dress"
        stage.bowlOut = a != nil && !previewingKind
        stage.editingRoom = page == "dress"; stage.quickActions = page == "home"
        stage.caption = a == nil ? "첫 공부 단짝을 맞이해 보세요!"
            : previewingKind ? "\(shown.fullTitle) · 미리 보기"
            : (AnimalShop.mine("animal2") == nil ? "" : secondSelected ? "둘째 · " : "첫째 · ") + (!a!.name.isEmpty ? "\(a!.name) · \(a!.fullTitle)" : a!.fullTitle)
        stage.corner = "\(AnimalShop.star) \(PetText.grouped(balance))"
        stage.needsDisplay = true
    }

    func build() {
        builds += 1; builtPlay = page == "play" ? playShown : ""
        let a = self.current
        if a == nil && page != "play" { endGame(); page = "pets" }
        title = page == "play" ? "혼자 놀기 · 공부 친구" : "펫 방 · 공부 친구"
        let playing = page == "play" && game != nil
        if playing, let board = game, board.superview != nil { return }
        if let renderedShelf { offsets[renderedShelf] = scroll.contentView.bounds.minY }
        renderedShelf = nil
        guard let root = contentView else { return }
        let home = page == "home"
        let w = root.bounds.width, h = root.bounds.height, tabH: CGFloat = a == nil || page == "play" ? 0 : 46
        let stageH = page == "play" ? 0 : home ? h - tabH : min(260, h * 0.4)
        stage.frame = NSRect(x: 0, y: 0, width: w, height: stageH); stage.isHidden = page == "play"
        tabs.frame = NSRect(x: 12, y: stageH + 6, width: w - 24, height: 34); tabs.isHidden = tabH == 0
        tabWood.frame = NSRect(x:0,y:stageH,width:w,height:tabH); tabWood.isHidden = tabs.isHidden
        for (i, view) in tabs.arrangedSubviews.enumerated() {
            guard let button = view as? NSButton else { continue }
            let active = page == Self.pages[i]
            button.title = Self.titles[i]
            button.state = active ? .on : .off
            button.needsDisplay = true
        }
        updateStage(a)
        scroll.isHidden = home || playing
        gameHeader.isHidden = !playing
        buy.isHidden = true; other.isHidden = true; status.isHidden = true; actionBar.isHidden = true
        buy.isEnabled = true; other.isEnabled = true; status.stringValue = ""
        body.subviews.forEach { $0.removeFromSuperview() }
        pinned.subviews.forEach { $0.removeFromSuperview() }
        pinned.isHidden = page != "dress" || playing
        if playing, let board = game { showGameBoard(board, in: root); return }
        if home { return }
        let shelfTop = stageH + tabH
        scroll.frame = NSRect(x: 0, y: shelfTop, width: w, height: max(1, h - shelfTop))
        cursor = NSPoint(x: 16, y: 10); rowHeight = 0; margin = 16; scrollTarget = nil
        if let a, page=="album" { album(a) }
        else if page=="terrace" {
            if let a, Extras.owns("terrace") { shelf(a, "terrace") }
            else {
                place(label("햇살 테라스 · 미리보기"))
                newRow();note("시간에 따라 빛이 바뀌는 작은 마당에 동물 친구들이 놀러 와요.");newRow()
                place(ClosureButton("★5,000에 영구 개방",kind:.primary) { [weak self] in
                    if let self, self.unlock("terrace","햇살 테라스",5000) { self.rebuild() }
                })
            }
        }
        else if let a, page == "dress" { dress(a) } else if let a, page == "food" { food(a) } else if page == "play" { play(a) } else { pets(a) }
        if !news.isEmpty {
            if page == "play" { newRow(12); place(label(news, color: PetText.board)) }
            else { status.stringValue = news }
            news = ""
        }
        let hasActions = !buy.isHidden || !other.isHidden
        status.isHidden = status.stringValue.isEmpty
        // Where something can be tried on the bar keeps its height: the cards stay under the mouse.
        let steady = page == "dress" || page == "food" || page == "terrace" && Extras.owns("terrace")
        let barH: CGFloat = hasActions || steady ? 50 : status.isHidden ? 0 : 32
        let controlsTop = shelfTop
        actionBar.frame = NSRect(x:0,y:controlsTop,width:w,height:barH)
        actionBar.isHidden = barH == 0
        pinned.frame.origin = NSPoint(x:0,y:shelfTop+barH)
        buy.state = buy.isEnabled ? .on : .off
        var right = w - 12
        for button in [other,buy] where !button.isHidden {
            let width = button.intrinsicContentSize.width
            right -= width
            button.frame = NSRect(x:right,y:controlsTop+8,width:width,height:32)
            right -= 6
        }
        let room = NSSize(width: max(0, right - 20), height: max(0, barH - 6)), said = min(room.height, ceil(status.cell?.cellSize(forBounds: NSRect(origin: .zero, size: room)).height ?? 0))
        status.frame = NSRect(x: 16, y: controlsTop + ((barH - said) / 2).rounded(), width: room.width, height: said)
        let cardsTop = controlsTop + barH + (pinned.isHidden ? 0 : pinned.frame.height)
        scroll.frame = NSRect(x: 0, y: cardsTop, width: w, height: max(1, h - cardsTop))
        newRow()
        body.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: max(cursor.y + 16, scroll.contentSize.height))
        let key = page == "dress" ? "dress/\(slot)" : page == "play" ? "play/\(section)" : page
        renderedShelf = key
        if let target = scrollTarget { body.scrollToVisible(target) }
        else { scroll.contentView.scroll(to: NSPoint(x: 0, y: min(offsets[key] ?? 0, max(0, body.frame.height - scroll.contentSize.height)))); scroll.reflectScrolledClipView(scroll.contentView) }
    }

    func windowDidResize(_ notification: Notification) {
        if let game, page == "play", let root = contentView, game.superview != nil {
            showGameBoard(game,in:root)
        } else { rebuild() }
    }

    override func sendEvent(_ event: NSEvent) {
        if stage.editingName, let field = nameField, event.type == .leftMouseDown || event.type == .rightMouseDown {
            let inStage = stage.convert(event.locationInWindow, from: nil)
            if !field.frame.contains(inStage) {
                let onStage = stage.bounds.contains(inStage)
                finishName(keep: true)
                if onStage { return }
            }
        }
        super.sendEvent(event)
    }

    private func editName() {
        guard let a = self.current, nameField == nil, stage.nameTag else { return }
        // Typed right on the tag: it widens to fit the longest name and a borderless field sits inside it (2026-12-06).
        stage.editingName = true; stage.needsDisplay = true; stage.displayIfNeeded()
        let r = stage.nameRect
        let bw = max(60, r.width - 16)
        let field = NSTextField(string: a.name)
        field.isBordered = false; field.drawsBackground = true; field.backgroundColor = .white; field.focusRingType = .none
        field.font = PixelTheme.font(); field.frame = NSRect(x: r.minX + 8, y: r.midY - 8, width: bw, height: 16)
        field.delegate = self; field.target = self; field.action = #selector(nameEntered(_:))
        stage.addSubview(field); nameField = field
        makeFirstResponder(field); field.currentEditor()?.selectAll(nil)
    }
    @objc private func nameEntered(_ sender: NSTextField) { finishName(keep: true) }
    func windowWillClose(_ notification: Notification) { finishName(keep: true); betWindow?.close(); endGame() }
    // Also lets go of 쪽지 소나기's held arrows: their key-up goes to whichever window is in front.
    func windowDidResignKey(_ notification: Notification) { finishName(keep: true); game?.releaseArrows() }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard control === nameField, selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        finishName(keep: false); return true
    }
    func controlTextDidEndEditing(_ note: Notification) { if (note.object as? NSTextField) === nameField { finishName(keep: true) } }
    private func finishName(keep: Bool) {
        guard let field = nameField else { return }
        let typed = field.stringValue
        nameField = nil; stage.editingName = false
        if firstResponder === field.currentEditor() || firstResponder === field { makeFirstResponder(nil) }
        field.removeFromSuperview()
        if keep, var now = self.current {
            let name = Room.cleanName(typed, max: Animal.nameLength)
            if name != now.name {
                now.name = name
                savingName = true
                save(now)
                savingName = false
            }
        }
        updateStage(self.current)
    }

    private func dress(_ a: Animal) {
        let owned = AnimalShop.owned()
        if !dressSlots.contains(slot) { slot = Animal.roomSlots[0] }
        let decor = decorating, slots = dressSlots
        placingInHeader = true
        for (title,isRoom) in [("펫 코디",false),("방 꾸미기",true)] {
            let button = ClosureButton(title) { [weak self] in
                guard let self, self.decorating != isRoom else { return }
                self.slot = isRoom ? "wall" : "hat"; self.trying = nil
            }
            button.state = decor == isRoom ? .on : .off
            place(button)
        }
        if !decor { place(outfitTools(slots,owned)) }
        // 펫 코디 keeps the themes in 코디 도구 until one is chosen: few buttons at first (user, 2026-12-07).
        if decor || collection != 0 {
            let button = ClosureButton((collection == 0 ? "전체 테마" : Extras.themes[collection-1]) + " ▾") {}
            button.state = collection != 0 ? .on : .off
            button.runFromButton { [weak self] sender in if let self { PixelTheme.showMenu(self.themeMenu(),below:sender) } }
            place(button)
        }
        if let sibling = AnimalShop.mine(secondSelected ? "animal" : "animal2") {
            let button = ClosureButton(secondSelected ? "첫째 펫으로" : "둘째 펫으로") { [weak self] in self?.selectCompanion() }
            button.toolTip = (sibling.name.isEmpty ? sibling.fullTitle : sibling.name) + " 꾸미기"
            place(button)
        }
        newRow(7)
        for kind in slots {
            let button = ClosureButton(Self.slotTitles[kind] ?? kind, kind: .chip) { [weak self] in
                guard let self else { return }
                self.slot = kind; self.stage.highlight(kind); self.trying = nil
            }
            button.state = slot == kind ? .on : .off
            let all = AnimalArt.items.filter { $0.slot == kind }
            button.toolTip = "보유 \(all.filter { owned.contains(kind + String($0.id)) }.count)/\(all.count)"
            place(button)
        }
        newRow(4)
        pinned.setFrameSize(NSSize(width:scroll.frame.width,height:cursor.y))
        placingInHeader = false
        cursor = NSPoint(x:margin,y:10)

        if collection != 0 && !AnimalArt.items.contains(where: { $0.slot==slot && $0.collection==collection }) {
            note("이 부위에는 해당 테마 상품이 없어요.");newRow()
        }
        shelf(a, slot)
    }
    /// One part's cards, and the bar that buys what is being tried on.
    private func shelf(_ a: Animal, _ s: String) {
        let owned = AnimalShop.owned(), balance = self.balance, decor = Animal.decorSlots.contains(s)
        let collection = s == "terrace" ? 0 : self.collection
        let worn = a.wear(s)
        let none = AnimalCell(); none.slot = s; none.id = 0
        none.caption = s == "bowl" ? "기본 그릇" : s == "house" ? "집 없음" : ["wall", "floor", "tag"].contains(s) ? "기본" : decor ? "없음" : "벗기"
        none.selected = worn == 0; none.tick = worn == 0; none.note = worn == 0 ? (decor ? "쓰는 중" : "착용 중") : ""
        none.clicked = { [unowned self] in self.wear(s, 0) }
        place(none)
        let rank = { (i: AnimalArt.Item) -> Int in owned.contains(s + String(i.id)) ? 0 : i.price }
        let items = AnimalArt.items.filter { $0.slot == s && (collection==0 || $0.collection==collection) }.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
        for item in items {
            let have = owned.contains(s + String(item.id)), on = trying?.slot == s && trying?.id == item.id
            let cell = AnimalCell(); cell.slot = s; cell.id = item.id; cell.caption = item.title
            cell.selected = a.wears(s, item.id); cell.tick = cell.selected; cell.trying = on; cell.sparkle = item.sparkle
            cell.note = cell.selected ? (decor ? "쓰는 중" : "착용 중") : on ? "미리보기" : have ? "보유" : "\(AnimalShop.star) \(PetText.grouped(item.price))"
            cell.clicked = { [unowned self] in if have { self.wear(s, item.id) } else { self.trying = on ? nil : (s, item.id) } }
            place(cell)
        }
        guard let t = trying, let tried = AnimalArt.item(t.slot, t.id) else {
            let seen = decor ? "방 꾸미기는 내 펫 방에서 보여요.\n" : s == "house" ? "집은 큰 펫 방에서 보여요.\n" : ""
            status.stringValue = s == "terrace" ? "시간에 따라 빛이 바뀌고 동물 친구들이 놀러 와요.\n여러 개를 함께 놓을 수 있어요. 다시 누르면 치워요." : "\(seen)아직 없는 것도 누르면 먼저 볼 수 있어요."
            return
        }
        buy.isHidden = false; other.isHidden = false; other.title = "원래대로"; other.isEnabled = true
        let placing = decor || s == "house"
        buy.title = "\(AnimalShop.star)\(PetText.grouped(tried.price))에 " + (placing ? "사서 놓기" : "사서 입히기")
        buy.isEnabled = tried.price <= balance
        status.stringValue = tried.title + (placing ? " · 놓아 보는 중\n" : " · 입어 보는 중\n")
            + (buy.isEnabled ? "구매 후 ★ \(PetText.grouped(balance - tried.price))" : "★ \(PetText.grouped(tried.price - balance)) 더 필요해요")
    }

    /// 랜덤 코디와 부위 고정 share one menu for both previews.
    private func outfitTools(_ worn: [String], _ owned: Set<String>) -> ClosureButton {
        let key = slot
        let locks = Settings.get("animalLocks").split(separator: ",").map(String.init)
        let menu = NSMenu(); menu.autoenablesItems = false
        menu.addItem(ClosureMenuItem("🎲 랜덤 코디") { [unowned self] in
            guard var next = self.current else { return }
            for s in worn where !locks.contains(s) {
                let choices = AnimalArt.items.filter { $0.slot == s && owned.contains(s + String($0.id)) }.map(\.id) + [0]
                next = next.with(s, choices.randomElement() ?? 0)
            }
            self.save(next); self.stage.happy(); self.trying = nil
        })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem("🔒 랜덤 코디에서 \(Self.slotTitles[slot] ?? slot) 고정", on: locks.contains(key)) { [unowned self] in
            let next = locks.contains(key) ? locks.filter { $0 != key } : locks + [key]
            self.store { try Settings.set("animalLocks", next.joined(separator: ",")) }
            self.rebuild()
        })
        let themes = NSMenuItem(title:"테마로 고르기",action:nil,keyEquivalent:""); themes.submenu = themeMenu(); menu.addItem(themes)
        let button = ClosureButton("코디 도구 ▾") {}
        button.runFromButton { sender in PixelTheme.showMenu(menu,below:sender) }
        return button
    }

    private func wear(_ s: String, _ id: Int) {
        if let a = self.current, (s == "terrace" ? a.wear(s) != 0 || id != 0 : a.wear(s) != id) { save(a.with(s, id)); stage.happy() }
        trying = nil
    }
    private static func wait(_ stars: Int) -> String { stars < 60 ? "\(stars)분" : "\(Int((Double(stars) / 60).rounded(.up)))시간" }

    private func giveTreat(_ id: Int) {
        guard var fed = self.current, AnimalShop.treatsLeft(id) > 0, let treat = AnimalArt.treat(id) else { return }
        fed.fedAt = Self.now
        store { try AnimalShop.eatTreat(id); try Settings.set(self.petKey, fed.code) }
        stage.animal = fed
        stage.celebrateTreat(treat)
        openPage("home")
    }

    private func food(_ a: Animal) {
        let balance = self.balance
        let meal = AnimalCell()
        meal.slot = "bowl"; meal.id = a.bowl; meal.caption = "밥"; meal.note = "무료"
        meal.selected = trying?.slot == "meal"
        meal.clicked = { [unowned self] in self.trying = ("meal", 0) }
        meal.doubleClicked = { [unowned self] in self.feed() }
        place(meal)
        for treat in AnimalArt.treats {
            let left = AnimalShop.treatsLeft(treat.id)
            let cell = AnimalCell(); cell.slot = "treat"; cell.id = treat.id; cell.caption = treat.title
            cell.favorite = treat.isFavorite(a.kind)
            cell.note = left > 0 ? "보유 \(left)개" : "\(AnimalShop.star) \(treat.price)"
            cell.selected = trying?.slot == "treat" && trying?.id == treat.id
            cell.clicked = { [unowned self] in self.trying = ("treat", treat.id) }
            cell.doubleClicked = { [unowned self] in self.trying = ("treat", treat.id); self.giveTreat(treat.id) }
            place(cell)
        }
        if meal.selected {
            buy.isHidden = false; buy.title = "밥 주기 · 무료"
            status.stringValue = stage.companion == nil ? "밥을 먹어요" : "두 친구가 함께 먹어요"
            return
        }
        guard let t = trying, t.slot == "treat", let picked = AnimalArt.treat(t.id) else {
            status.stringValue = "칸을 고르면 여기서 먹일 수 있어요 (두 번 누르면 바로)\n♥ 표시는 \(a.art.title) 최애 간식"
            return
        }
        let left = AnimalShop.treatsLeft(t.id)
        let favNote = picked.isFavorite(a.kind) ? " · ♥ \(a.art.title) 최애!" : ""
        buy.isHidden = false
        if left > 0 {
            buy.title = "먹이기 · \(left)개 남음"
            other.isHidden = false; other.title = "하나 더 사기 · \(AnimalShop.star)\(picked.price)"
            other.isEnabled = picked.price <= balance
        } else {
            buy.title = "\(AnimalShop.star)\(picked.price)에 사서 먹이기"; buy.isEnabled = picked.price <= balance
        }
        status.stringValue = picked.title + favNote + (left == 0 && picked.price > balance ? " · ★ \(picked.price - balance) 부족" : "")
    }

    private func price(_ t: (slot: String, id: Int)) -> Int {
        t.slot == "treat" ? AnimalArt.treat(t.id)?.price ?? 0 : AnimalArt.item(t.slot, t.id)?.price ?? 0
    }
    private func themeMenu() -> NSMenu {
        let menu = NSMenu(); menu.autoenablesItems = false
        for (i,title) in (["전체 테마"] + Extras.themes).enumerated() {
            menu.addItem(ClosureMenuItem(title,on:i == collection) { [weak self] in self?.collection = i; self?.trying = nil })
        }
        return menu
    }
    @objc private func buyNow() {
        if trying?.slot=="terrace" && !Extras.owns("terrace") { return }
        if trying?.slot == "meal" { feed(); return }
        guard let t = trying, let a = self.current else { return }
        if t.slot == "treat" {
            if AnimalShop.treatsLeft(t.id) == 0 {
                guard price(t) <= balance else { return }
                store { try AnimalShop.buyTreat(t.id) }
            }
            giveTreat(t.id)
        }
        else {
            guard price(t) <= balance else { return }
            var next = a.with(t.slot, t.id)
            // A rare coat: bought, and worn at once (the pet becomes that kind, keeping its name and outfit).
            if t.slot == "coat" {
                guard t.id >= 1, t.id <= AnimalArt.kinds.count else { return }
                next = a; next.kind = t.id - 1; next.design = AnimalArt.kinds[next.kind].designs.count - 1; pickKind = -1
            }
            store { try AnimalShop.buy(t.slot, t.id); try AnimalShop.write(next, key: self.petKey) }
            trying = nil; stage.happy(); rebuild()
        }
    }
    @objc private func otherNow() {
        guard let t = trying else { return }
        if t.slot != "treat" { trying = nil; return }
        guard price(t) <= balance else { return }
        store { try AnimalShop.buyTreat(t.id) }
        stage.happy(); rebuild()
    }

    private func pets(_ a: Animal?) {
        if a != nil {
            place(ClosureButton("책상 앞에 내 펫 표시하기", checkbox: true, on: Settings.get("animalOff") != "1") { [unowned self] in
                self.store { try Settings.set("animalOff", Settings.get("animalOff") == "1" ? "" : "1") }
            })
        }
        let owned = AnimalShop.owned(), balance = self.balance
        heading(a == nil ? "먼저 펫을 데려오세요 (언제든 무료로 바꿀 수 있어요)"
            : adopting ? "둘째로 데려올 친구를 골라 주세요" : "펫 바꾸기 (무료 · 구매한 옷과 간식은 그대로 유지돼요)")
        place(label("① 동물 종류 고르기", color: PetText.board)); newRow(4)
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
        let going = a == nil && !wanted.isEmpty ? " → " + (Self.pages.firstIndex(of: wanted).map { Self.titles[$0] } ?? "") : ""
        place(label("② \(AnimalArt.kinds[kind].title) 모습 골라 \(a == nil ? "펫 데려오기" : "바꾸기")" + going)); newRow(4)
        for d in 0..<AnimalArt.kinds[kind].designs.count {
            let design = AnimalArt.kinds[kind].designs[d]
            let isMine = a?.kind == kind && a?.design == d
            // Each kind's rare coat is bought once for stars (2026-12-07); until then it can only be looked at.
            let coat = AnimalArt.item("coat", kind + 1)
            let locked = design.rare && coat != nil && !owned.contains("coat" + String(kind + 1))
            let looking = locked && trying?.slot == "coat" && trying?.id == kind + 1
            let cost = coat?.price ?? 0
            let cell = AnimalCell(); cell.pet = Animal(kind: kind, design: d, fedAt: 0); cell.caption = design.title
            cell.note = isMine ? "함께하는 중" : looking ? "보는 중" : locked ? "\(AnimalShop.star) \(PetText.grouped(cost))" : a == nil || adopting ? "데려오기" : "바꾸기"
            cell.selected = isMine; cell.tick = isMine; cell.trying = looking; cell.sparkle = design.rare; cell.dim = locked && cost > balance
            cell.clicked = { [unowned self] in
                if locked {
                    if a == nil { self.news = "특별 털 무늬는 첫 단짝을 데려온 뒤에 별로 살 수 있어요"; self.rebuild(); return }
                    self.trying = looking ? nil : ("coat", kind + 1); return
                }
                var next = self.current ?? Animal(fedAt: Self.now - 60)
                // A second pet: mine goes to rest as it is, and a new one comes out bare.
                let rest = self.adopting ? self.current?.code : nil
                if rest != nil { next = Animal(fedAt: Self.now - 60, room: next.room) }
                next.kind = kind; next.design = d
                if rest != nil { self.store { try Settings.set("animal2", next.code) }; self.secondSelected = true } else { self.save(next) }
                self.adopting = false; self.stage.happy(); self.pickKind = -1; self.trying = nil
                if a == nil { self.openPage(self.wanted.isEmpty ? "home" : self.wanted) }
            }
            place(cell)
        }
        newRow()
        tray.frame = NSRect(x: 16, y: top, width: rightmost + 12 - 16, height: cursor.y - top + 4)
        margin = 16; cursor = NSPoint(x: margin, y: tray.frame.maxY + 8)
        if let a { second(a, owned, balance) } // below the choosing it is about (user, 2026-12-07: like with like)
        status.stringValue = a == nil ? "종류를 누르면 위에서 모습을 미리 볼 수 있어요!" : "펫 왼쪽 나무 팻말(✎)을 누르면 이름을 지어 줄 수 있어요."
        if a != nil, let t = trying, t.slot == "coat", let rare = AnimalArt.item("coat", t.id) {
            buy.isHidden = false; other.isHidden = false; other.title = "원래대로"; other.isEnabled = true
            buy.title = "사기 · \(AnimalShop.star) \(PetText.grouped(rare.price))"; buy.isEnabled = rare.price <= balance
            status.stringValue = rare.price <= balance ? "\(rare.title) — 사면 바로 이 모습이 돼요 (이름과 옷은 그대로)"
                : "\(rare.title) · \(Self.wait(rare.price - balance)) 더 공부하면 살 수 있어요"
        }
        if pickKind >= 0 { scrollTarget = tray.frame }
    }

    /// 둘째 펫 자리 (2026-12-07): a place bought once where a second pet rests. One is out at a time, at the desk and here;
    /// swapping is free, and each keeps its own name, coat and outfit ("animal2" is a pet's code like "animal"). Windows: Second.
    private func second(_ a: Animal, _ owned: Set<String>, _ balance: Int) {
        guard let spot = AnimalArt.item("spot", 1) else { return }
        heading("🏡 둘째 펫 자리")
        if !owned.contains("spot1") {
            let open = ClosureButton("자리 열기 · \(AnimalShop.star) \(PetText.grouped(spot.price))") { [unowned self] in
                guard self.balance >= spot.price else { return }
                self.store { try AnimalShop.buy("spot", 1) }
                self.news = "둘째 펫 자리가 생겼어요 ! 새 친구를 데려와 보세요"; self.stage.happy(); self.rebuild()
            }
            open.isEnabled = balance >= spot.price; place(open)
            note(balance >= spot.price ? "펫을 한 마리 더 키울 수 있어요. 책상 앞에 두 마리가 함께 나와요."
                : "펫을 한 마리 더 키울 수 있어요 (\(Self.wait(spot.price - balance)) 더 공부하면 열 수 있어요).", beside: true)
        } else if let resting = AnimalShop.mine(secondSelected ? "animal" : "animal2") {
            let cell = AnimalCell(); cell.pet = resting; cell.caption = resting.name.isEmpty ? resting.fullTitle : resting.name; cell.note = "눌러서 돌보기"
            cell.clicked = { [unowned self] in
                self.selectCompanion()
            }
            place(cell)
            note("이 친구를 눌러 옷을 입히거나 간식을 줄 수 있어요.")
        } else {
            place(ClosureButton(adopting ? "✓ 위에서 새 친구를 골라 주세요" : "새 친구 데려오기") { [unowned self] in self.adopting.toggle(); self.trying = nil })
            note("두 마리가 함께 지내요. 옷과 간식은 함께 써요.", beside: true)
        }
    }

    /// A quiet line; beside a button it sits on the button's text line.
    private func note(_ text: String, beside: Bool = false) {
        let line = label(text, color: Self.quiet)
        place(line)
        if beside { line.setFrameOrigin(NSPoint(x: line.frame.minX, y: line.frame.minY + 7)) }
    }

    // 놀이 shares the pet room's controller and wallet. A guest pet can join without being adopted.
    // What they pay and how often is AnimalShop's (the same on Windows); this is only the screen (Windows: AnimalPlay.cs).
    private var game: AnimalGame?
    private var betWindow: AnimalBetWindow?
    private static let sections = ["games", "themes", "draw", "homework"]
    private var section = "games" // one part of the tab at a time
    func show(section part: String) { section = part; build() }
    var playing: AnimalGame? { game }

    private func endGame() { game?.removeFromSuperview(); game = nil }
    private static func gave(_ what: String, _ stars: Int) -> String { "\(what)에서 \(AnimalShop.star) \(stars)개를 받았어요!" }
    /// How a round is summed up: each win makes the game harder until tomorrow (user, 2026-12-12; Windows: Ending).
    static func ending(_ what: String, _ stars: Int, _ wins: Int) -> String {
        stars > 0 ? gave(what, stars) + (wins >= 99 ? " 최고 단계 완주! 같은 단계에 다시 도전할 수 있어요." : " 다음 단계로 넘어가요. 내일이면 다시 쉬워져요.")
            : wins > 0 ? "오늘은 난이도 \(wins + 1)까지 왔어요. 여기까지 온 것도 대단해요! 내일이면 다시 쉬워져요." : "다음 판에 다시 도전해 보세요!"
    }

    private func unlock(_ key: String,_ name: String,_ price: Int) -> Bool {
        if Extras.owns(key) { return true }
        let alert = PixelAlert()
        alert.messageText = name
        if balance < price {
            alert.informativeText = "별이 \(price-balance)개 더 필요해요."
            alert.runModal(); return false
        }
        alert.informativeText = "\(name)을(를) ★\(price)에 영구 소장할까요?"
        alert.addButton(withTitle:"구매"); alert.addButton(withTitle:"취소")
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        store { try Extras.buy(key,price,self.minutes()) }
        return Extras.owns(key)
    }
    private func postcard(_ region: Int) {
        let pet = current ?? Animal(), alert = PixelAlert()
        alert.messageText = ArcadeStats.regions[region] + "  ·  12 / 12"
        alert.informativeText = "모든 집에 마음을 전했어요!"
        let size = NSSize(width:352,height:128)
        let view = NSImageView(frame:NSRect(origin:.zero,size:size))
        view.image = NSImage(size:size,flipped:true) { _ in
            Sprites.drawWindow(176,64,sky:region%2,season:region%4,left:0,top:0,scale:2,scene:[7,1,2,3,10,5,0,4][region])
            AnimalPortrait.draw(pet,mood:"happy",t:0,since:99,box:NSRect(x:16,y:16,width:112,height:112),bowlOut:false,twinkle:false)
            ArcadeArt.paint("stamp",NSRect(x:352-48,y:8,width:40,height:40)) // the region's stamp and mailbox
            ArcadeArt.paint("mail\(region+1)",NSRect(x:352-92,y:128-44,width:36,height:40))
            return true
        }
        alert.accessoryView = view
        alert.runModal()
    }
    private func arcadeShelf(_ maps: Bool) {
        heading(maps ? "펫 택배 · 특별 배달" : "장애물 점프 · 스킨")
        note(maps ? "문제당 60초 · 12곳에 모두 배달하면 기념 엽서를 받아요." : "배경과 장애물 모양만 달라져요. 판정은 같아요."); newRow(4)
        let titles = maps ? ArcadeStats.regions : ArcadeStats.skins
        for (i,name) in titles.enumerated() {
            let key = maps ? "map\(i+1)" : "run\(i)", owned = (!maps && i == 0) || Extras.owns(key)
            let stats = ArcadeStats(), complete = stats.cleared(i) == 4095
            let state = maps ? (complete ? "엽서 보기" : "\(stats.next(i))/12") : (i == ArcadeStats.skin ? "사용 중" : "적용")
            let button = ClosureButton(name + "  ·  " + (owned ? state : maps ? "★60" : "★300")) { [weak self] in
                guard let self, owned || self.unlock(key,name,maps ? 60 : 300) else { return }
                if !maps { self.store { try Settings.set("jumpSkin",String(i)) }; self.rebuild() }
                else if complete { self.postcard(i) }
                else { self.startGame("delivery",region:i,level:ArcadeStats().next(i)) }
            }
            button.state = !maps && i == ArcadeStats.skin ? .on : .off
            button.setFrameSize(NSSize(width:184,height:44)); place(button)
        }
        newRow(8)
    }
    var testRound: ArcadeRound? { game?.testRound }
    var testGame: AnimalGame? { game }
    func startGame(_ kind: String, seed: UInt64 = 0, region: Int = -1, level: Int = 0) {
        guard game == nil else { return }
        let wins = region >= 0 ? level : AnimalShop.wins(kind)
        let board = AnimalGame(kind, self.current ?? Animal(), seed: seed, wins: wins, region: region)
        let title = board.title
        board.done = { [weak self, weak board] stars in
            guard let self, let board, self.game === board else { return }
            if region >= 0 && board.delivered {
                self.store { try ArcadeStats().complete(region,level) }
                let all = ArcadeStats().cleared(region) == 4095
                let more = ClosureButton(all ? "엽서 보기" : "다음 배달",kind:.primary) { [weak self] in
                    guard let self else { return }
                    self.endGame()
                    if all { self.postcard(region); self.openPage("play") }
                    else { self.startGame(kind,region:region,level:ArcadeStats().next(region)) }
                }
                more.frame = NSRect(x:board.bounds.midX-72,y:board.bounds.midY-21,width:144,height:42)
                more.autoresizingMask = [.minXMargin,.maxXMargin,.minYMargin,.maxYMargin]
                board.addSubview(more); return
            }
            if stars > 0 { self.store { try AnimalShop.bonus(stars, game: kind) } }
            self.news = Self.ending(title, stars, wins)
            let caption = stars == 0 ? "다시 도전" : (AnimalShop.wins(kind) > wins ? "다음 단계" : "한 판 더")
            let next = ClosureButton(caption, kind: .primary) { [weak self, weak board] in
                guard let self, let board, self.game === board else { return }
                self.endGame()
                self.startGame(kind,region:region,level:level)
            }
            next.frame = NSRect(x: board.bounds.midX - 78, y: board.bounds.midY - 24, width: 156, height: 48)
            next.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin, .maxYMargin]
            board.addSubview(next)
        }
        game = board; page = "play"; rebuild()
        board.startClock() // building the page can take a second on a busy Mac: the first obstacle must not pass unseen
    }

    private func showGameBoard(_ board: AnimalGame, in root: NSView) {
        let w = root.bounds.width, h = root.bounds.height
        gameHeader.subviews.forEach { $0.removeFromSuperview() }
        gameHeader.frame = NSRect(x: 0, y: 0, width: w, height: 60)
        let title = label(board.title), help = label(board.help, color: Self.quiet)
        title.setFrameOrigin(NSPoint(x: 16, y: 7)); help.setFrameOrigin(NSPoint(x: 16, y: 32))
        gameHeader.addSubview(title); gameHeader.addSubview(help)
        let leave = ClosureButton("게임 종료 후 목록으로") { [weak self] in self?.endGame(); self?.openPage("play") }
        leave.setFrameOrigin(NSPoint(x: w - leave.frame.width - 16, y: 12)); gameHeader.addSubview(leave)
        board.frame = NSRect(x: 0, y: 60, width: w, height: max(1, h - 60)); root.addSubview(board)
        board.resumeGame()
        if board.acceptsFirstResponder { makeFirstResponder(board) }
    }

    private func play(_ a: Animal?) {
        let studied = today(), state = AnimalShop.play(), balance = self.balance
        let who = a.map { $0.name.isEmpty ? $0.art.title : $0.name } ?? "펫"
        let drew = (state.flags & AnimalShop.drew) != 0, canDraw = !drew && studied >= AnimalShop.drawAfter
        let midnight = Int64(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970)
        let homework: [(title: String, done: Bool, paid: Int)] = [
            ("오늘 2시간 공부하기 (\(min(studied, AnimalShop.homeworkStudy))/\(AnimalShop.homeworkStudy)분)", studied >= AnimalShop.homeworkStudy, AnimalShop.paidStudy),
            ("친구에게 한마디 건네기 (응원·쪽지·부르기)", (state.flags & AnimalShop.said) != 0, AnimalShop.paidSaid),
            ("\(who) 밥 챙겨 주기", (a?.fedAt ?? 0) >= midnight, AnimalShop.paidFed),
        ]
        let width = limit - margin
        let claimable = homework.contains { $0.done && (state.flags & $0.paid) == 0 }
        let titles = ["게임", "게임 테마", "뽑기" + (canDraw ? " · 받기" : ""), "숙제" + (claimable ? " · 받기" : "")]
        for (key, title) in zip(Self.sections, titles) {
            let item = ClosureButton(title, kind: .tab) { [weak self] in self?.show(section: key) }
            item.picture = Self.playIcon(key == "themes" ? "lucky" : key)
            item.state = section == key ? .on : .off
            item.setFrameSize(NSSize(width: floor((width - 24) / 4), height: 60))
            place(item)
        }
        newRow(14)
        status.attributedStringValue = playStatus
        if section == "games" {
            let games = [("catch", "간식 받아먹기", "9개부터 \(AnimalShop.star)3~12"),
                         ("shell", "박스 야바위", "찾으면 \(AnimalShop.star)\(AnimalShop.shellStars)"),
                         ("pairs", "짝 맞추기", "모두 찾으면 \(AnimalShop.star)5~10"),
                         ("memory", "순서 기억하기", "성공하면 \(AnimalShop.star)8"),
                         ("jump", "장애물 점프", "완주하면 \(AnimalShop.star)8"),
                         ("delivery", "펫 택배", "★5"), ("lunch", "급식실 균형 잡기", "★5"),
                         ("cafe", "펫 카페", "★5"), ("bet", "가위바위보 내기", "지면 별을 잃어요"),
                         ("rain", "쪽지 소나기", "★5"), ("spot", "틀린 그림 찾기", "★5"), ("bake", "붕어빵 러시", "★5")]
            for (kind, name, reward) in games {
                let best = max(ArcadeStats().best(kind),AnimalShop.wins(kind))
                // A long name moves its step to the second line (Windows: the same rule, user 2026-12-16).
                let long = name.count > 7, step = "\(AnimalShop.wins(kind) + 1)단계"
                let pays = kind == "bet" ? reward : (long ? step + " · " : "") + "최고 \(best) · " + String(reward.drop(while: { $0 != "★" }))
                let title = kind == "bet" || long ? name : "\(name) · " + step
                let start = ClosureButton(title + "\n" + pays, kind: kind == "bet" ? .danger : .normal) { [unowned self] in
                    if kind == "bet" { self.openBet() } else { self.startGame(kind) }
                }
                start.picture = Self.gamePicture(kind)
                start.setAccessibilityLabel(title + " · " + pays.replacingOccurrences(of: "\n", with: " "))
                start.setFrameSize(NSSize(width: floor((width-16)/3), height: 93)); place(start)
            }
            newRow(12)
            if news.isEmpty { note("별을 받으면 그 게임의 단계가 올라가요. 내일은 다시 1단계예요.") }
        } else if section == "themes" { arcadeShelf(true); arcadeShelf(false)
        } else if section == "draw" {
            heading("오늘의 뽑기 (하루 한 번, 무료)")
            if drew { note("오늘은 이미 열었어요. 내일 또 만나요 !") }
            else if !canDraw { note("오늘 \(AnimalShop.drawAfter)분 공부하면 상자를 하나 열 수 있어요 (\(studied)/\(AnimalShop.drawAfter)분).") }
            else {
                for i in 1...3 {
                    let box = ClosureButton("") { [unowned self] in self.openDraw() }
                    box.picture = Self.playIcon("draw", scale: 3); box.setAccessibilityLabel("선물 상자 \(i)")
                    box.setFrameSize(NSSize(width: 60, height: 50)); place(box)
                }
                note("상자 하나를 골라 보세요 (\(AnimalShop.star) 5~30 또는 간식 1개)", beside: true)
            }
            // 뽑기 상자: one of the 300s and 600s I don't have yet, for less.
            heading("펫 아이템 뽑기")
            guard a != nil else { note("펫을 데려오면 열 수 있어요."); return }
            let pool = AnimalShop.boxPool().count
            let lucky = ClosureButton("상자 열기 · \(AnimalShop.star) \(AnimalShop.boxPrice)", kind: .primary) { [unowned self] in self.openBox() }
            lucky.isEnabled = balance >= AnimalShop.boxPrice && pool > 0; place(lucky)
            note(pool == 0 ? "상자에서 나올 아이템을 모두 모았어요 !"
                : balance < AnimalShop.boxPrice ? "\(Self.wait(AnimalShop.boxPrice - balance)) 더 공부하면 열 수 있어요."
                : "아직 없는 \(AnimalShop.star) 300·600 옷이나 방 꾸미기 중 하나가 나와요.", beside: true)
        } else {
            note("하나를 마칠 때마다 \(AnimalShop.star) \(AnimalShop.homeworkStars)개를 받아요. 날마다 새로 생겨요."); newRow(6)
            for task in homework {
                let got = (state.flags & task.paid) != 0
                if task.done && !got {
                    let claim = ClosureButton("\(AnimalShop.star) \(AnimalShop.homeworkStars) 받기", kind: .primary) { [unowned self] in
                        self.store { try AnimalShop.bonus(AnimalShop.homeworkStars, flags: task.paid) }
                        self.news = Self.gave("숙제", AnimalShop.homeworkStars); self.stage.happy(); self.rebuild()
                    }
                    claim.setFrameSize(NSSize(width: 104, height: claim.frame.height)); place(claim)
                    note(task.title, beside: true)
                } else {
                    let mark = label(got ? "✓ 받았어요" : "아직이에요", color: got ? PetText.board : Self.quiet)
                    mark.setFrameSize(NSSize(width: 104, height: mark.frame.height)); place(mark)
                    note(task.title)
                }
                newRow(8)
            }
        }
    }

    /// 뽑기 상자: bought for less than what comes out of it, and used at once.
    private func openBox() {
        guard let won = AnimalShop.boxPool().randomElement(), balance >= AnimalShop.boxPrice, let now = self.current else { return }
        store { try AnimalShop.openBox(won); try AnimalShop.write(now.with(won.slot, won.id), key: self.petKey) }
        news = "\(won.title) 당첨 ! 바로 써 봤어요 (\(AnimalShop.star) \(PetText.grouped(won.price))짜리)"
        stage.happy()
        slot = won.slot; trying = nil // the 꾸미기 tab opens on it next
    }

    /// 오늘의 뽑기: a box a day, once I've studied half an hour.
    private func openDraw() {
        guard today() >= AnimalShop.drawAfter, (AnimalShop.play().flags & AnimalShop.drew) == 0 else { return }
        let prize = AnimalShop.drawPrize(Int.random(in: 0..<100))
        if prize == 0, let treat = AnimalArt.treats.randomElement() {
            // Bought at its price and the price given back: a treat for nothing.
            store { try AnimalShop.buyTreat(treat.id); try AnimalShop.earn(treat.price); try AnimalShop.mark(AnimalShop.drew) }
            news = "\(treat.title) 1개가 나왔어요 ! 펫을 우클릭해 먹여 보세요"
        } else {
            store { try AnimalShop.bonus(prize, flags: AnimalShop.drew) }
            news = Self.gave("오늘의 뽑기", prize)
        }
        stage.happy(); rebuild()
    }

    /// 가위바위보 (user, 2026-12-07): the pet's word on each throw, said on the stage too.
    func cheer(_ result: Int) {
        guard let a = self.current else { return }
        stage.speak(result == 1 ? "졌다… 한 판 더 !" : result == 2 ? "\(a.sound) ! 내가 이겼다 !" : "어 ? 비겼네 !")
        if result == 2 { stage.happy() }
    }
    func betChange(_ credit: Int, _ debit: Int, start: Bool = false, fee: Int = 0) -> Bool {
        guard debit <= stars else { return false }
        var saved = false
        store { try AnimalShop.betChange(credit, debit, start: start, fee: fee); saved = true }
        rebuild()
        return saved
    }
    static func playIcon(_ key: String, scale: CGFloat = 2) -> NSImage {
        let art = AnimalArt.playIcons[key]!
        return NSImage(size: NSSize(width: CGFloat(art[0].count) * scale, height: CGFloat(art.count) * scale), flipped: true) { _ in
            Sprites.drawPlain([Sprites.Layer(art, 0, 0)], left: 0, top: 0, scale: scale)
            return true
        }
    }
    private static func gamePicture(_ kind: String) -> NSImage {
        let image = NSImage(size: NSSize(width: kind == "pairs" ? 60 : 42, height: 42), flipped: true) { r in
            if kind == "bake" {
                ArcadeArt.paint(BakeRound.fish,NSRect(x:0,y:9,width:42,height:23))
                return true
            }
            if kind == "rain" || kind == "spot" {
                let rows = kind == "rain" ? ["............",".........###","......###aw#","...###wwwa#.","###wwww#aa#.","#wwww##aba#.",".###aabba#..","...#bb#wa#..","...#b#aaw#..","...##..#w#..","........#...","............"]
                : ["...####.....","..#aaaa#....",".#awwaaa#...",".#awaaaa#...",".#aaaaaa#...",".#aaaabb#...","..#aabb##...","...#####g#..",".......#gg#.","........#gg#",".........##.","............"]
                let ink: [Character:NSColor] = ["a":Sprites.color(0x7BC1EC),"b":Sprites.color(0x4172A4),"w":.white,"g":Sprites.color(0xDAA520),"#":PixelTheme.ink]
                for (y,row) in rows.enumerated() {
                    for (x,c) in row.enumerated() {
                        guard let tone = ink[c] else { continue }
                        tone.setFill()
                        NSRect(x:CGFloat(3+x*3),y:CGFloat(3+y*3),width:3,height:3).fill()
                    }
                }
                return true
            }
            if ["delivery","lunch","cafe"].contains(kind) {
                AnimalPortrait.drawIcon(kind == "delivery" ? "house" : "treat",kind == "cafe" ? 9 : kind == "lunch" ? 6 : 2,box:r)
                return true
            }
            if kind == "bet" {
                let hand = AnimalArt.hand(2)
                let scale = floor(r.height / CGFloat(hand.count))
                let x = (r.width - CGFloat(hand[0].count) * scale) / 2
                let y = (r.height - CGFloat(hand.count) * scale) / 2
                Sprites.drawPlain([Sprites.Layer(hand, 0, 0)], left: x, top: y, scale: scale)
                return true
            }
            if kind == "memory" {
                for i in 0..<4 {
                    let rect = NSRect(x: CGFloat(i % 2) * 21, y: CGFloat(i / 2) * 21, width: 20, height: 20)
                    PixelTheme.frame(rect, fill: i == 1 ? PixelTheme.yellow : AnimalGame.tileOff)
                }
                return true
            }
            if kind == "jump" {
                AnimalPortrait.drawIcon("toy", 1, box: NSRect(x: 0, y: 0, width: 32, height: 32))
                PixelTheme.frame(NSRect(x: 21, y: 28, width: 21, height: 14), fill: Sprites.color(0xFF7F50))
                return true
            }
            if kind != "pairs" { AnimalPortrait.drawIcon(kind == "catch" ? "treat" : "house", 1, box: r); return true }
            let back = NSRect(x: 2, y: 4, width: 26, height: 35), front = NSRect(x: 30, y: 3, width: 26, height: 35)
            AnimalGame.paw(back); PixelTheme.frame(front, fill: .white)
            AnimalPortrait.drawIcon("hat", 1, box: front.insetBy(dx: 5, dy: 8))
            return true
        }
        return image
    }
    private func openBet() {
        let a = self.current ?? Animal()
        if let open = betWindow, open.isVisible { open.makeKeyAndOrderFront(nil); return }
        let window = AnimalBetWindow(room: self, pet: a)
        betWindow = window
        window.makeKeyAndOrderFront(nil)
    }
}

/// A menu item that runs a closure (꾸미기's 코디 도구).
final class ClosureMenuItem: NSMenuItem {
    private var run: () -> Void = {}
    convenience init(_ title: String, on: Bool = false, enabled: Bool = true, _ run: @escaping () -> Void) {
        self.init(title: title, action: #selector(clicked), keyEquivalent: "")
        self.run = run; target = self; state = on ? .on : .off; isEnabled = enabled
    }
    @objc private func clicked() { run() }
}

/// The games' dice: seeded for the self-check, which plays a fixed game (SplitMix64).
struct Dice: RandomNumberGenerator {
    private var state: UInt64
    init(_ seed: UInt64 = 0) { state = seed == 0 ? UInt64.random(in: 1 ... UInt64.max) : seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Reserve the stake before showing the first hand. Windows: AnimalBetWindow.
final class AnimalBetWindow: NSWindow {
    private weak var room: AnimalRoomWindow?
    private let list = FlippedView(), items = FlippedView()
    private(set) var stake = 0, pot = 0, wins = 0, deciding = false
    private var thrown = 0, against = 0, fees = 0
    private(set) var item = -1, bonus = false
    private var fixedHand: Int?, rescue = false, combo = 0
    private var betting: Bool { !board.rolling && pot == 0 }
    private var price: Int { AnimalShop.itemPrice(pot > 0 ? pot : stake) }
    private var canUse: Bool { !board.busy && !deciding && !bonus && fixedHand == nil && stake > 0 && (pot > 0 ? 0 : stake) + price <= stars }
    private func confirmCard(_ i: Int) {
        guard canUse else { return }
        if item == i { toggle(i); return }
        let current = stars, debit = pot == 0 ? stake : 0
        let info = ["지면 50% 확률로 무승부로 바꿔요.", "비기면 50% 확률로 이겨요.", "당첨되면 상대가 낼 패를 보여 줘요.", "지면 판돈 절반인 ★ \(PetText.grouped((pot == 0 ? stake : pot)/2))을 회수해요.", "비기면 판돈의 1.5배를 받고 끝나요.", "지면 펫이 대신 도전해요."]
        let when = i == 2 ? "바로 결제하고 쪽지를 뽑아요. 꽝도 있어요." : "손을 낼 때 결제해요. 비겨도 카드를 써요."
        let payment = debit > 0 ? "판돈 ★ \(PetText.grouped(debit))" : "이미 건 판돈 ★ \(PetText.grouped(pot))"
        let after = AnimalShop.unlimited ? current : current - debit - price
        let a = PixelAlert()
        a.messageText = AnimalShop.betItemNames[i] + " 구매"
        a.informativeText = "\(info[i])\n\(when)\n\n현재 잔액 ★ \(PetText.grouped(current))\n\(payment)  ·  카드값 ★ \(PetText.grouped(price))\n결제 후 잔액 ★ \(PetText.grouped(after))"
        a.addButton(withTitle:i == 2 ? "쪽지 뽑기" : "구매 예약"); a.addButton(withTitle:"취소")
        if a.runModal() == .alertFirstButtonReturn && current == stars { toggle(i) }
    }
    func toggle(_ index: Int) {
        guard canUse, AnimalShop.betItemNames.indices.contains(index) else { return }
        if pot == 0 { board.prepare() }
        if index == 2 {
            guard reserve(price) else { return }
            fixedHand = Int.random(in:0..<3)
            board.spin(Int.random(in:0..<5), fixedHand!)
        }
        item = item == index ? -1 : index
        rebuild()
    }
    let board: BetBoard
    private static let width: CGFloat = 902, tableWidth: CGFloat = 564, boardHeight: CGFloat = 290, height: CGFloat = 436

    init(room: AnimalRoomWindow, pet: Animal) {
        self.room = room
        board = BetBoard(pet)
        super.init(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: Self.height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "가위바위보 · 공부 친구"; isReleasedWhenClosed = false; dressPixel(); level = .floating
        let root = PixelPage(frame: NSRect(x: 0, y: 0, width: Self.width, height: Self.height)); contentView = root
        board.frame = NSRect(x: 0, y: 0, width: Self.tableWidth, height: Self.boardHeight); root.addSubview(board)
        list.frame = NSRect(x: 0, y: Self.boardHeight, width: Self.tableWidth, height: Self.height - Self.boardHeight); root.addSubview(list)
        items.frame = NSRect(x: Self.tableWidth, y: 0, width: Self.width - Self.tableWidth - 14, height: Self.height); root.addSubview(items)
        board.spun = { [weak self] in self?.rebuild() }
        board.landed = { [weak self] in self?.land() }
        build(); center()
    }

    private var stars: Int { room?.stars ?? 0 }
    private var limit: Int { stars }
    func add(_ amount: Int) {
        if betting && amount > 0 && amount <= limit - stake { put(stake + amount) }
    }
    private func put(_ amount: Int) { guard betting else { return }; item = -1; stake = amount; board.prepare(); rebuild() }
    private func enterStake() {
        let (alert, field) = AppController.askAlert("보유한 별 \(PetText.grouped(limit))개 중 몇 개를 걸까요?", title: "판돈 입력", value: stake > 0 ? String(stake) : "")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return }
        if let n = Int(text.replacingOccurrences(of: ",", with: "")), n > 0 && n <= limit { put(n) }
        else { let note = PixelAlert(); note.messageText = "보유한 별 안에서 1개 이상 입력해 주세요."; note.runModal() }
    }
    private func reserve(_ cost: Int) -> Bool {
        if pot == 0 || cost > 0 {
            guard room?.betChange(0, (pot == 0 ? stake : 0) + cost, start: pot == 0, fee: cost) == true else { return false }
        }
        fees += cost
        if pot == 0 { pot = stake }
        return true
    }
    func throwHand(_ mine: Int, _ theirs: Int) {
        guard !board.busy, !deciding, stake > 0 else { return }
        guard fixedHand != nil || reserve(item < 0 || bonus ? 0 : price) else { return }
        thrown = mine; against = fixedHand ?? theirs; fixedHand = nil; board.hint = ""
        board.petTurn = rescue; board.roll(mine, against, wins:wins); rebuild()
    }
    func go(roll: Int = Int.random(in: 0..<AnimalShop.bonusOdds)) {
        guard deciding, wins < AnimalShop.betJackpot else { return }
        deciding = false; bonus = AnimalShop.bonusRound(roll)
        board.prepare(wins); rebuild()
    }
    func stop() {
        guard deciding, !board.rolling, pot > 0, room?.betChange(pot, 0) == true else { return }
        board.banked(pot - stake - fees, jackpot: wins >= AnimalShop.betJackpot, fees:fees)
        end()
    }
    private func end() {
        pot = 0; wins = 0; fees = 0; deciding = false; item = -1; bonus = false
        if stake > limit { stake = 0 }
        rebuild()
    }
    private func land() {
        let raw = AnimalShop.rps(thrown, against)
        let before = pot
        board.used = item
        let (result,next) = AnimalShop.resolve(raw, item, Int.random(in:0..<2), pot, pet:rescue)
        item = -1; bonus = false
        if result == 4 || (rescue && result == 0) {
            rescue = true; board.petTurn = true
            throwHand(Int.random(in:0..<3),Int.random(in:0..<3)); return
        }
        rescue = false
        combo = result == 0 ? combo + 1 : 0; board.combo = combo
        pot = next
        room?.cheer(result == 3 ? raw : result)
        if result == 3 {
            board.tell(raw,before:before,pot:pot,wins:wins,stake:stake+fees,saved:false,gloved:false,lucky:false)
            if pot == 0 { board.banked(-stake-fees,jackpot:false,fees:fees); end(); return }
            deciding = true; stop(); return
        }
        if result == 1 {
            wins += 1
            if wins > (Int(Settings.get("betBest")) ?? 0) { try? Settings.set("betBest", String(wins)) }
        }
        board.tell(result, before: before, pot: pot, wins: wins, stake: stake + fees, saved: raw == 2 && result == 0, gloved: raw == 0 && result == 1, lucky: false)
        item = -1; bonus = false
        if pot == 0 { end() }
        else if result == 0 { deciding = false; rebuild() }
        else { deciding = true; if wins >= AnimalShop.betJackpot { stop() } else { rebuild() } }
    }
    /// Resolve a committed hand and any mandatory replays. Only a decision can be cashed out.
    override func close() {
        while board.busy || (pot > 0 && !deciding) {
            if !board.busy { item = -1; throwHand(Int.random(in: 0..<3), Int.random(in: 0..<3)) }
            board.skip(60)
        }
        stop()
        super.close()
    }

    /// Built anew a moment later: the button that was pressed is one of those replaced.
    private var queued = false
    private func rebuild() {
        if queued { return }
        queued = true
        DispatchQueue.main.async { [weak self] in guard let self else { return }; self.queued = false; self.build() }
    }
    private static let rules = "별을 걸고 손을 고르세요. 상대 손은 각각 1/3이에요.\n승리 2배 · 무승부 다시 내기 · 패배 몰수\n이기면 GO 또는 STOP, 5승이면 자동으로 받아요.\nGO를 누르면 20% 확률로 다음 손에 카드를 쓸 수 없어요.\n\n카드는 한 손에 한 장, 판돈의 20%를 올림해요. 비겨도 소모돼요.\n방패는 지면 50% 확률로 막아요. 성공하면 무승부, 실패하면 판돈을 잃어요.\n투시 안경은 구매 즉시 쪽지를 뽑아요. 꽝이어도 카드값이 들어요.\n펫 찬스는 지면 펫이 승패가 날 때까지 자동으로 겨뤄요.\n펫이 이기면 판돈을 돌려받고 끝나요. 카드값은 돌려주지 않아요.\n진행 중 닫으면 승패를 정해 자동으로 정산해요."
    func build() {
        list.subviews.forEach { $0.removeFromSuperview() }; items.subviews.forEach { $0.removeFromSuperview() }
        let stars = self.stars, busy = board.busy, star = AnimalShop.star
        if !busy && fixedHand == nil && !canUse { item = -1 }
        board.worn = item < 0 ? [] : [["guard","glove","peek","refund","lucky","piggy"][item]]
        board.bonus = bonus; board.prepared = pot > 0; board.needsDisplay = true
        @discardableResult func put(_ into: NSView, _ title: String, _ r: NSRect, _ kind: PixelKind, size: CGFloat = 14, enabled: Bool = true, _ press: @escaping (AnimalBetWindow) -> Void) -> ClosureButton {
            let b = ClosureButton(title, kind: kind) { [weak self] in if let self { press(self) } }
            b.face = PixelTheme.font(size); b.isEnabled = enabled; b.frame = r; into.addSubview(b); return b
        }
        func words(_ into: NSView, _ text: String, _ r: NSRect, font: NSFont, align: NSTextAlignment = .left) {
            let label = NSTextField(labelWithAttributedString: PetText.starred(text, font: font, color: PetWindow.ink)); label.sizeToFit()
            let x = align == .right ? r.maxX - label.frame.width : align == .center ? r.midX - label.frame.width / 2 : r.minX
            label.setFrameOrigin(NSPoint(x: x.rounded(), y: (r.midY - label.frame.height / 2).rounded())); into.addSubview(label)
        }
        let left: CGFloat = 14, wide = Self.tableWidth - 28, gap: CGFloat = 6, half = (wide - gap) / 2, top: CGFloat = 40
        words(list, pot > 0 ? "판돈 \(star) \(PetText.grouped(pot))" : "건 별 \(star) \(PetText.grouped(stake))", NSRect(x: left, y: 4, width: half, height: 30), font: PixelTheme.font(18))
        words(list, "내 별 \(star) \(PetText.grouped(stars))", NSRect(x: left + half, y: 4, width: half - 64, height: 30), font: PixelTheme.font(), align: .right)
        put(list, "규칙", NSRect(x: left + wide - 54, y: 5, width: 54, height: 28), .chip) { _ in
            let alert = PixelAlert(); alert.messageText = "가위바위보 규칙"; alert.informativeText = Self.rules; alert.runModal()
        }
        if deciding {
            put(list, "GO · 이기면 ★ \(PetText.grouped(AnimalShop.betPot(pot, 1)))\n지면 전부 몰수", NSRect(x: left, y: top, width: half, height: 92), .danger, size: 18) { $0.go() }
            put(list, "STOP · 지금 받기\n\(star) \(PetText.grouped(pot))", NSRect(x: left + half + gap, y: top, width: half, height: 92), .good, size: 18) { $0.stop() }
        } else {
            if pot == 0 {
                let one = ((wide - 6 * gap) / 7).rounded(.down)
                func chip(_ i: Int, _ title: String, _ enabled: Bool, _ press: @escaping (AnimalBetWindow) -> Void) {
                    put(list, title, NSRect(x: left + CGFloat(i) * (one + gap), y: top, width: one, height: 32), .chip, enabled: betting && enabled, press)
                }
                for (i, amount) in [10, 50, 100, 500].enumerated() { chip(i, "+" + PetText.grouped(amount), amount <= limit - stake) { $0.add(amount) } }
                chip(4, "최대", limit > 0 && stake != limit) { $0.put($0.limit) }
                chip(5, "입력", limit > 0) { $0.enterStake() }
                chip(6, "지우기", stake > 0) { $0.put(0) }
            } else { words(list, rescue ? "펫 승리 시 판돈 ★ \(pot) 회수" : "이기면 \(star) \(PetText.grouped(AnimalShop.betPot(pot, 1)))", NSRect(x: left, y: top, width: wide, height: 32), font: PixelTheme.font(), align: .center) }
            let third = ((wide - 2 * gap) / 3).rounded(.down)
            for (i, (hand, title)) in [(2, "✌\u{FE0F} 가위"), (0, "✊ 바위"), (1, "✋ 보")].enumerated() { // FE0F: without it ✌ is a small text glyph beside the other two
                put(list, title, NSRect(x: left + CGFloat(i) * (third + gap), y: top + 40, width: third, height: 52), .primary, size: 18, enabled: !busy && (pot > 0 || stake > 0)) { $0.throwHand(hand, Int.random(in: 0..<3)) }
            }
        }

        let shelf = items.frame.width
        func line(_ text: String, _ y: CGFloat, _ size: CGFloat = 14) {
            words(items, text, NSRect(x: 0, y: y, width: shelf, height: 26), font: PixelTheme.font(size), align: .center)
        }
        let base = pot > 0 ? pot : stake
        if deciding {
            line("지금 받으면", 30); line("★ " + PetText.grouped(pot), 65, 24)
            line("다음에 이기면", 140); line("★ " + PetText.grouped(AnimalShop.betPot(pot, 1)), 177, 24)
            line("현재 순이익  ★ \(pot - stake - fees)",235)
            line("GO 후 20% 확률로 아이템 금지", 289)
            line("지면 판돈을 모두 잃어요", 326)
            line("닫으면 자동으로 손을 내요", 364, 12)
        } else if bonus || rescue {
            line(rescue ? "펫 찬스!" : "아이템 사용 불가!", 107, 18)
            line(rescue ? "펫이 대신 도전 중이에요" : "이번 손은 카드 없이!", 159)
            line(rescue ? "이기면 판돈 회수" : "이기면 ★ \(PetText.grouped(AnimalShop.betPot(base, 1)))", 227, 17)
            line("비기면 다시 내기", 269)
        } else {
            line("카드 한 장 고르기", 8, 17)
            line(base > 0 ? "한 장 ★ \(price)  ·  판돈의 20%" : "선택 사항  ·  판돈의 20%", 38)
            let effects = ["지면 50%로 무승부","비기면 50%로 승리","상대가 낼 패 보기","지면 판돈 절반 회수","비기면 1.5배 회수","지면 펫이 대신 도전"]
            let col = (shelf - 6) / 2
            for i in 0..<6 {
                let title = AnimalShop.betItemNames[i] + "\n" + effects[i]
                let rect = NSRect(x: CGFloat(i%2)*(col+6),y:72+CGFloat(i/2)*98,width:col,height:92)
                let b = put(items,title,rect,item == i ? .good : .normal,size:12,enabled:canUse) { $0.confirmCard(i) }
                b.picture = AnimalRoomWindow.playIcon(["guard","glove","peek","refund","lucky","piggy"][i],scale:2)
                b.state = item == i ? .on : .off
            }
            line(!board.hint.isEmpty ? board.hint : base == 0 ? "먼저 별을 걸어 주세요" : "승리 시 ★ \(PetText.grouped(AnimalShop.betPot(base, 1)))", 382, 16)
        }
    }
}

/// The bet's table: the ×2 … ×32 ladder over my hand and the pet's, as the chunky pixel hands of old games (AnimalArt.hand),
/// and on each result the arcade's bang: the times slam down, the table shakes, stars fly and the pot counts up (Windows: BetBoard).
final class BetBoard: NSView {
    /// The pet's hand has stopped.
    var landed: () -> Void = {}
    static let rollSeconds = 1.4
    private static let heat = [0xFFC22E, 0xFF8A1F, 0xEF3E3E, 0x9B4DFF]
    private let who: String
    private var timer: Timer?
    private let started = Date()
    private var skipped = 0.0, rollAt = -1.0, toldAt = -9.0, bankedAt = -9.0
    private var mine = 0, theirs = 0, result = -1, before = 0, pot = 0, wins = 0, stake = 0, gain = 0, stopped = false, jackpot = false, saved = false, gloved = false, lucky = false
    var worn: [String] = [], bonus = false, prepared = false
    func prepare(_ keptWins:Int = 0) { rollAt = -1; stopped = false; result = -1; hint = ""; used = -1; petTurn = false; wins = keptWins; needsDisplay = true }
    private var t: Double { Date().timeIntervalSince(started) + skipped }
    private let helper: Animal
    var used = -1, petTurn = false, combo = 0, hint = "", spun: () -> Void = {}
    private var spinning = false, spinAt = 0.0, sector = 0, hiddenHand = 0
    var busy: Bool { rolling || spinning }
    func spin(_ slot: Int, _ hand: Int) {
        prepare(wins); petTurn = false; spinning = true; spinAt = t; sector = slot; hiddenHand = hand; hint = "쪽지 뽑는 중…"
    }
    var rolling: Bool { rollAt >= 0 && !stopped }
    override var isFlipped: Bool { true }

    init(_ pet: Animal) {
        helper = pet
        who = pet.name.isEmpty ? pet.art.title : pet.name
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    deinit { timer?.invalidate() } // a closed window keeps its board: without this each bet window would leave a timer running
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate(); timer = nil
        guard window != nil else { return }
        let tick = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.step(); if self?.window?.isVisible == true { self?.needsDisplay = true } }
        tick.tolerance = 0.01
        RunLoop.main.add(tick, forMode: .common); timer = tick
    }

    /// wins: the ladder so far, lit while the hands go.
    func roll(_ mine: Int, _ theirs: Int, wins: Int) { self.mine = mine; self.theirs = theirs; self.wins = wins; rollAt = t; stopped = false; result = -1; bankedAt = -9; needsDisplay = true }
    /// How the throw ended: the pot before and after it, the wins so far, what was at stake, what the items did and which one it gave.
    func tell(_ result: Int, before: Int, pot: Int, wins: Int, stake: Int, saved: Bool, gloved: Bool, lucky: Bool) {
        self.saved = saved; self.gloved = gloved; self.lucky = lucky
        self.result = result; self.before = before; self.pot = pot; self.wins = wins; self.stake = stake; toldAt = t; needsDisplay = true
    }
    /// The pot taken: what it gave beyond the stake.
    private var cardFees = 0
    func banked(_ gain: Int, jackpot: Bool, fees: Int = 0) { cardFees = fees; self.gain = gain; self.jackpot = jackpot; bankedAt = t; needsDisplay = true }
    /// The self-check's clock; a window closing on a thrown hand runs it out too.
    func skip(_ seconds: Double) { skipped += seconds; step(); needsDisplay = true }
    private func step() {
        if spinning && t - spinAt >= 1.6 {
            spinning = false
            hint = sector == 0 ?  "상대가 낼 패 · " + ["바위","보","가위"][hiddenHand] : "꽝! 손을 골라 주세요"
            spun()
        }
        if rolling && t - rollAt >= Self.rollSeconds { stopped = true; landed() } }
    /// The hands while they go: both fists through 가위 ! 바위 !, both open together on 보 ! (Windows: Shown).
    static func shown(_ hand: Int, _ p: Double) -> Int { p < 2.0 / 3 ? 0 : hand }
    private static func hue(_ deg: Double) -> NSColor { NSColor(hue: CGFloat((deg.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 360), saturation: 0.85, brightness: 1, alpha: 1) }
    private func heatOf(_ wins: Int, _ now: Double) -> NSColor { wins >= AnimalShop.betJackpot ? Self.hue(now * 240) : Sprites.color(Self.heat[max(0, min(Self.heat.count - 1, wins - 1))]) }
    /// Big outlined letters around (cx, cy).
    private func slam(_ text: String, _ cx: CGFloat, _ cy: CGFloat, _ size: CGFloat, _ fill: NSColor) {
        // The outline under the letters, not through them: a pixel font's strokes are one pixel thin.
        let font = PixelTheme.font(size), plain = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: fill])
        let edge = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: Sprites.color(0x3A2A2A), .strokeColor: Sprites.color(0x3A2A2A), .strokeWidth: -13])
        let s = plain.size(), at = NSPoint(x: cx - s.width / 2, y: cy - s.height / 2)
        edge.draw(at: at); plain.draw(at: at)
    }
    private func say(_ text: String, _ size: CGFloat, _ color: NSColor, _ y: CGFloat) {
        let words = PetText.starred(text, font: PixelTheme.font(size), color: color)
        words.draw(at: NSPoint(x: ((bounds.width - words.size().width) / 2).rounded(), y: y.rounded()))
    }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height, now = t
        let since = stopped ? now - toldAt : 99
        if stopped && (result == 1 || result == 2) && since < 0.3, let cg = NSGraphicsContext.current?.cgContext {
            cg.translateBy(x: CGFloat(sin(since * 90) * 5 * (1 - since / 0.3)), y: 0)
        }
        let card = NSRect(x: 12, y: 12, width: w - 24, height: h - 16)
        PixelTheme.frame(card)

        // The ladder: the times won lit in their heat, the next one blinking, the jackpot's rimmed in a running rainbow.
        if spinning || (rollAt < 0 && !hint.isEmpty) {
            let p = spinning ? min(1,(now-spinAt)/1.35) : 1
            let paperHeight = 26 + 102 * CGFloat(1 - pow(1-p,3))
            let paper = NSRect(x:w/2-155,y:h/2-paperHeight/2+54*CGFloat(1-p),width:310,height:paperHeight)
            PixelTheme.frame(paper,fill:Sprites.color(0xFFF6D2))
            Sprites.color(0xa97635).withAlphaComponent(CGFloat(0.43*(1-p))).setFill()
            NSRect(x:paper.minX+4,y:paper.midY,width:302,height:paper.height/2-4).fill()
            Sprites.color(0xa67e4f).withAlphaComponent(0.35).setFill()
            NSRect(x:paper.minX+7,y:paper.midY,width:296,height:1).fill()
            if p < 0.19 { return }
            drawLine("투시 안경  ·  비밀 쪽지",font:PixelTheme.font(),color:PetText.board,in:NSRect(x:paper.minX,y:paper.minY+8,width:310,height:35))
            if p < 0.46 { return }
            drawLine(spinning ? "?" : hint,font:PixelTheme.font(20),color:PetWindow.ink,in:NSRect(x:paper.minX,y:paper.minY+62,width:310,height:42))
            return
        }
        let lit = stopped && result == 2 ? 0 : wins
        let pad: CGFloat = 12, gap: CGFloat = 6, cw = (card.width - pad * 2 - gap * 4) / 5
        for i in 0..<AnimalShop.betJackpot {
            let cell = NSRect(x: card.minX + pad + CGFloat(i) * (cw + gap), y: card.minY + 10, width: cw, height: 26)
            let on = i < lit, next = i == lit && rollAt >= 0 && bankedAt < rollAt
            let fill = on ? (i == 4 ? Self.hue(now * 240) : Sprites.color(Self.heat[min(i, Self.heat.count - 1)]))
                : next && Int(now * 4) % 2 == 0 ? Sprites.color(0xFFE8A8) : Sprites.color(0xF3E6D0)
            PixelTheme.frame(cell, fill: fill, edge: i == 4 && !on ? Self.hue(now * 240 + 120) : PixelTheme.ink)
            drawLine(AnimalShop.betTimes(i + 1), font: PixelTheme.font(), color: on ? .white : Sprites.color(0x9A866E), in: cell)
        }

        let art = AnimalArt.hand(0)
        let rows = CGFloat(art.count), cols = CGFloat(art[0].count)
        let scale = max(2, min(card.height * 0.40 / rows, w * 0.26 / cols).rounded(.down))
        let size = rows * scale, wide = cols * scale
        var left = mine, right = theirs
        var bobL: CGFloat = 0, bobR: CGFloat = 0, p = 0.0
        if rollAt < 0 { // waiting: both sides turn slowly
            let idle = Int(now / 0.55)
            left = idle % 3; right = (idle + 2) % 3
        } else if !stopped {
            p = min(1, (now - rollAt) / Self.rollSeconds)
            left = Self.shown(mine, p); right = Self.shown(theirs, p)
            bobL = p < 2.0 / 3 ? -CGFloat(abs(sin(.pi * 4.5 * p))) * scale * 3 : 0; bobR = bobL // 가위 ! 바위 ! and shaking fists
        } else {
            let hop: CGFloat = since < 0.45 ? -CGFloat(sin(.pi * since / 0.45)) * scale * 3 : 0 // the winner's hand hops
            if result == 1 { bobL = hop } else if result == 2 { bobR = hop } else { bobL = hop / 2; bobR = hop / 2 }
        }
        let top = (card.minY + 44 + (card.height - 44 - 70 - size) / 2).rounded(.down)
        let lx = (w * 0.25 - wide / 2).rounded(.down), rx = (w * 0.75 - wide / 2).rounded(.down)
        // My fist is forged harder with every win, and falls back to bare skin when the pot is gone.
        Sprites.drawPlain([Sprites.Layer(AnimalArt.hand(left).map { $0.replacingOccurrences(of: "s", with: AnimalShop.fistColors[lit]) }, 0, 0)], left: lx, top: top + bobL.rounded(.towardZero), scale: scale)
        let icons = stopped && bankedAt < toldAt ? (saved ? ["guard"] : []) + (gloved ? ["glove"] : []) : []
        for (i, icon) in (icons + worn.filter { !icons.contains($0) }).enumerated() {
            Sprites.drawPlain([Sprites.Layer(AnimalArt.playIcons[icon]!, 0, 0)], left: lx + CGFloat(i * 14 - 4) * scale, top: top + size - 10 * scale, scale: scale)
        }
        Sprites.drawPlain([Sprites.Layer(AnimalArt.hand(right, flipped: true), 0, 0)], left: rx, top: top + bobR.rounded(.towardZero), scale: scale)

        let bold = PixelTheme.font(), ink = PetWindow.ink
        let below = top + size + 2, half = card.width / 2
        if combo > 0 {
            for i in 0..<min(24,combo*5) {
                let phase = (now * 1.6 + Double(i) * 0.39).truncatingRemainder(dividingBy:1)
                let x = i % 2 == 0 ? 48 + CGFloat(i%7)*5 : w-48-CGFloat(i%7)*5
                Sprites.color(i%2 == 0 ? 0xFF8A1F : 0xFFC22E).setFill()
                NSRect(x:x,y:175-CGFloat(phase)*90,width:5,height:5).fill()
            }
        }
        if petTurn || combo > 0 {
            let count = petTurn ? 1 : min(combo,5)
            for j in 0..<count {
                let left = petTurn ? CGFloat(14) : w/2 + CGFloat(j*32-count*16)
                let jump = CGFloat(abs(sin(now*6 + Double(j))))*7
                Sprites.drawPlain(AnimalArt.layers(helper,"sit"),left:left,top:(petTurn ? 98 : 45)-jump,scale:petTurn ? 3 : 1)
            }
        }
        drawLine(petTurn ? "펫 찬스!" : "나 · " + AnimalShop.fists[lit], font: bold, color: ink, in: NSRect(x: card.minX, y: below, width: half, height: 20))
        drawLine(who, font: bold, color: ink, in: NSRect(x: card.minX + half, y: below, width: half, height: 20))
        drawLine("VS", font: PixelTheme.font(18), color: Sprites.color(0xC2AE96), in: NSRect(x: card.minX, y: top, width: card.width, height: size))

        let midY = top + size / 2, potY = card.maxY - 62
        let red = Sprites.color(0xE03E3E), green = PetText.board
        if rollAt < 0 {
            say(bonus ? "이번 손은 아이템 사용 불가!" : "승리 2배  /  무승부 다시 내기  /  패배 몰수", 14, bonus ? red : green, potY + 1)
            say(prepared ? "손을 골라 주세요" : "별을 걸고 손을 골라 주세요", 14, ink, potY + 27)
        }
        else if !stopped { slam(p < 1.0 / 3 ? "가위 !" : p < 2.0 / 3 ? "가위 ! 바위 !" : "보 !", w / 2, potY + 22, 28, Sprites.color(Self.heat[0])) } // under the hands, not over them
        else if bankedAt >= toldAt {
            // Taken: what it gave, and confetti for the jackpot.
            let b = now - bankedAt
            if jackpot && b < 2.5 {
                for i in 0..<40 {
                    Self.hue(Double(i * 47) + now * 200).setFill()
                    let x = card.minX + CGFloat((i * 73 + 11) % max(1, Int(card.width)))
                    let y = card.minY + CGFloat((b * 240 + Double(i * 37)).truncatingRemainder(dividingBy: Double(card.height)))
                    NSRect(x: x, y: y, width: 5, height: 8).fill()
                }
            }
            let s: CGFloat = b < 0.25 ? 2.2 - 1.2 * CGFloat(b / 0.25) : 1
            slam(used == 3 && result == 2 ? "판돈 절반 회수!" : used == 4 && result == 0 ? "협상 성공!" : petTurn ? "펫 승리!" : jackpot ? "잭팟 !" : "STOP !", w / 2, midY, 30 * s, jackpot ? Self.hue(now * 240) : green)
            if used == 3 && result == 2 { say("회수액 ★ \(PetText.grouped(pot))  ·  카드값 합계 ★ \(PetText.grouped(cardFees))",14,ink,potY) }
            else if used == 4 && result == 0 { say("받은 별 ★ \(PetText.grouped(pot))",14,ink,potY) }
            say("이번 판 합계 \(AnimalShop.star) \(gain > 0 ? "+" : "")\(PetText.grouped(gain))", 17, green, potY + 23)
        } else if result >= 0 {
            if used == 0 && (saved || result == 2) {
                let bounce = saved ? abs(sin(min(1,since/0.52)*2*Double.pi)) * max(0,1-since/0.52) : 0
                let y = 95 - CGFloat(18*bounce)
                func path(_ points:[(Int,Int)]) -> NSBezierPath {
                    let p = NSBezierPath()
                    for (x,row) in points {
                        let at = NSPoint(x:40+CGFloat(x*3),y:y+CGFloat(row*3))
                        if p.isEmpty { p.move(to:at) } else { p.line(to:at) }
                    }
                    p.lineWidth = 3
                    return p
                }
                let outline = path([(0,2),(7,0),(14,2),(14,9),(11,14),(7,17),(3,14),(0,9)])
                outline.close(); Sprites.color(0x2d84e0).setFill(); outline.fill()
                Sprites.color(0x183f7b).setStroke(); outline.stroke()
                if saved { Sprites.color(0xcceeff).setStroke(); path([(3,7),(6,11),(11,5)]).stroke() }
                else { path([(8,0),(5,6),(9,7),(6,11),(8,12),(7,17)]).stroke() }
            }
            // The bang: times slam down from big, a flash, stars burst out of the pot, and the pot counts up to its new size.
            if result == 1 {
                if since < 0.12 { NSColor.white.withAlphaComponent(CGFloat(0.67 * (1 - since / 0.12))).setFill(); card.fill(using: .sourceOver) }
                if since < 0.8 {
                    for i in 0..<12 {
                        let a = Double(i) * .pi / 6 + 0.3, d = CGFloat(since) * 240
                        PetText.starred(AnimalShop.star, font: PixelTheme.font(18), color: ink).draw(at: NSPoint(x: w / 2 + CGFloat(cos(a)) * d, y: midY + CGFloat(sin(a)) * d))
                    }
                }
                let s: CGFloat = since < 0.25 ? 2.6 - 1.6 * CGFloat(since / 0.25) : 1
                slam(lucky ? "대박 3배 !" : gloved ? "역전 성공!" : AnimalShop.betTimes(wins) + " !", w / 2, midY, (lucky || gloved ? 30 : 40) * s, lucky ? Self.hue(now * 240) : heatOf(wins, now))
            } else if result == 0 {
                slam(saved ? "막기 성공!" : used == 1 ? "역전 실패!" : "무승부 !", w / 2, midY - (since < 0.3 ? CGFloat(sin(.pi * since / 0.3)) * 10 : 0), 30, Sprites.color(saved ? 0x6AB8F0 : Self.heat[0]))
            } else { slam(used == 0 ? "막기 실패!" : "몰수…", w / 2, midY, 34, red) }
            if result == 2 {
                let fall: CGFloat = since < 1 ? CGFloat(since * since) * 60 : 60
                if used == 0 { say("패배 · 판돈 ★ \(PetText.grouped(before)) 몰수",14,ink,potY) }
                else { say("판돈 \(AnimalShop.star) \(PetText.grouped(before))", 17, Sprites.color(0x9A9088).withAlphaComponent(max(0, 1 - CGFloat(since) * 0.8)), potY + fall) }
                if used == 3 && result == 2 { say("회수액 ★ \(PetText.grouped(pot))  ·  카드값 합계 ★ \(PetText.grouped(cardFees))",14,ink,potY) }
            else if used == 4 && result == 0 { say("받은 별 ★ \(PetText.grouped(pot))",14,ink,potY) }
            say("이번 판 합계 \(AnimalShop.star) −\(PetText.grouped(stake))", 14, red, potY + 30)
            } else {
                let shown = pot
                say("판돈 \(AnimalShop.star) \(PetText.grouped(shown))", 17, ink, potY)
                say(saved ? "패배 → 무승부 · 판돈 유지 · 다시 내세요" : result == 0 ? "🔥 \(combo)연속 무승부 · 다시 내세요" : "STOP으로 받거나 GO로 계속해요", 14, green, potY + 30)
            }
        }
    }
}

/// All free games share one board.
/// (Windows: AnimalGame).
final class AnimalGame: NSView {
    /// The stars it earned, a moment after it ends.
    var done: (Int) -> Void = { _ in }
    private var wasMoving = false
    private var region = -1, previousBest = 0, skin = 0, tickSecond = -1
    private var round: ArcadeRound?
    var testRound: ArcadeRound? { round }
    /// 급식실 균형 잡기 (LunchRound.swift), in 이상한 교실 찾기's place since 2.2.
    private(set) var bake: BakeRound?
    private(set) var spot: DeskSpot?
    private(set) var rain: NoteRain?
    private var rainKeys = Set<UInt16>()
    private var lunch: LunchRound?
    var testLunch: LunchRound? { lunch }
    var title: String {
        if kind == "delivery", region >= 0 { return "펫 택배 · " + ArcadeStats.regions[region] } // Windows: Title, by kind first
        return ["bake":"붕어빵 러시","rain":"쪽지 소나기","spot":"틀린 그림 찾기","delivery":"펫 택배","lunch":"급식실 균형 잡기","cafe":"펫 카페","catch":"간식 받아먹기", "shell":"박스 야바위", "memory":"순서 기억하기", "jump":"장애물 점프"][kind] ?? "짝 맞추기" }
    var help: String {
        let level = wins > 0 ? "\(wins+1)단계 · " : ""
        if kind == "bake" { return level + "초록불에 A·S·D 또는 클릭! 두 번 표시는 연타해요." }
        if kind == "rain" { return level + "방향키나 마우스로 20초 동안 피해요. 몸에 닿으면 끝!" }
        if kind == "spot" { return level + DeskSpot.help }
        if kind == "jump" && wins >= 2 { return level + "클릭·스페이스로 점프! ↓ 감속  ↑ 가속" }
        if kind == "delivery" { return level + "60초 안에 노란 점과 화살표를 지나 우체통까지 이어요." }
        if kind == "lunch" { return level + LunchRound.help }
        if kind == "cafe" { return level + (wins >= 2 ? "검은 화살표는 반대로! 틀리면 그 주문을 처음부터 해요." : "방향키로 만들고 클릭이나 스페이스로 전달해요. 틀리면 처음부터!") }
        return level + (kind == "catch" ? "간식 가운데를 초록 막대로 받아요. 20초에 9개부터 성공!"
            : kind == "memory" ? "불이 켜진 순서대로 칸을 눌러요."
            : kind == "jump" ? "클릭이나 스페이스로 점프해 장애물을 넘어요."
            : kind == "shell" ? wins > 0 ? "상자 \(shell.boxes)개를 더 빨리 섞어요. 펫이 숨은 상자를 찾아 주세요." : "상자가 멈추면 펫이 숨은 상자를 눌러 주세요."
            : pairs.seconds > 0 ? "\(Int(pairs.seconds.rounded()))초 안에 \(cards.count / 2)쌍을 모두 찾아야 해요." : "카드를 두 장씩 뒤집어 같은 그림을 찾으세요.")
    }
    private let wins: Int
    private let pace: (fall: Double, size: Double, speed: Double), shell: (boxes: Int, swaps: Int, seconds: Double), pairs: (columns: Int, rows: Int, seconds: Double)

    private let kind: String
    private let animal: Animal
    private var dice: Dice
    private var timer: Timer?
    private var tracking: NSTrackingArea?
    private var started = Date(), pausedAt: Date?
    private var skipped = 0.0, overAt = -1.0
    private var stars = 0, told = false
    private var t: Double { (pausedAt ?? Date()).timeIntervalSince(started) + skipped }
    func pause() { if pausedAt == nil { pausedAt = Date() }; removeFromSuperview() }
    func startClock() { started = Date(); pausedAt = nil }
    func resumeGame() {
        if let pausedAt { started = started.addingTimeInterval(Date().timeIntervalSince(pausedAt)); self.pausedAt = nil }
    }
    override var isFlipped: Bool { true }

    // 받아먹기
    // 순서 기억하기 · 장애물 점프 (Windows AnimalArcade.cs).
    static let tileOff = Sprites.color(0x859AB4)
    private(set) var sequence: [Int] = [], crossings: [Double] = []
    private var entered = 0, passed = 0, tapped = -1
    private var tappedAt = -9.0, jumpedAt = -9.0
    var airTime: Double { travel * 0.60 }
    var elapsed: Double { t }
    private(set) var obstacles = [JumpObstacle]()
    private var failure = ""
    private var beat: Double { max(0.29, 0.76 - 0.055 * Double(wins)) }
    var recallAt: Double { 0.8 + Double(sequence.count) * beat }
    private var travel: Double { JumpObstacle.travelAt(wins) }
    private func planArcade() {
        if kind == "memory" {
            for _ in 0..<min(14, 4 + wins) { sequence.append(Int.random(in: 0..<4, using: &dice)) }
        } else {
            skin = ArcadeStats.skin
            obstacles = JumpObstacle.course(wins,&dice)
            crossings = obstacles.map { $0.at }
        }
    }
    func tile(_ i: Int) -> NSRect {
        let side = max(1, min((bounds.width - 30) / 2, (bounds.height - 80) / 2)).rounded(.down)
        let x = (bounds.width - 10) / 2 - side + CGFloat(i % 2) * (side + 10)
        let y = (bounds.height + 30) / 2 - side + CGFloat(i / 2) * (side + 10)
        return NSRect(x: x, y: y, width: side, height: side)
    }
    private func pickTile(_ point: NSPoint) {
        guard t >= recallAt, let i = (0..<4).first(where: { tile($0).contains(point) }) else { return }
        tapped = i; tappedAt = t
        if sequence[entered] != i { finish(0); return }
        entered += 1
        if entered == sequence.count { finish(8) }
    }
    private static let memoryOff = [0xD49598, 0xD8BF84, 0x8DBDA5, 0x8FA9CE].map { Sprites.color($0) }
    private static let memoryLit = [0xFF7A8A, 0xFFD954, 0x5CE09B, 0x6CC2FF].map { Sprites.color($0) }
    private static func drawPadSymbol(_ index: Int, in box: NSRect, lit: Bool) {
        let cx = box.midX, cy = box.midY, r = max(6, min(box.width, box.height) / 5)
        let fill = NSColor.white.withAlphaComponent(lit ? 1 : 0.57)
        let stroke = PixelTheme.ink.withAlphaComponent(lit ? 0.75 : 0.35), lw = max(1.5, r / 8)
        if index == 2 {
            let d = r * 0.45, s = r * 0.68
            for (dx, dy) in [(CGFloat(0), -d), (d, 0), (0, d), (-d, 0)] {
                let p = NSBezierPath(ovalIn: NSRect(x: cx + dx - s / 2, y: cy + dy - s / 2, width: s, height: s))
                fill.setFill(); p.fill(); stroke.setStroke(); p.lineWidth = lw; p.stroke()
            }
            fill.setFill(); NSBezierPath(ovalIn: NSRect(x: cx - s * 0.4, y: cy - s * 0.4, width: s * 0.8, height: s * 0.8)).fill()
            return
        }
        let path = NSBezierPath()
        let pts: [NSPoint]
        if index == 0 {
            pts = (0..<20).map { (k: Int) -> NSPoint in
                let a = Double(k) * Double.pi * 2.0 / 20.0
                let s = sin(a)
                let hx: Double = 16.0 * s * s * s
                let hy: Double = 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
                return NSPoint(x: cx + r * 0.068 * CGFloat(hx), y: cy - r * 0.068 * CGFloat(hy))
            }
        } else if index == 1 {
            let r1 = r * 1.1, r2 = r * 0.34
            pts = [NSPoint(x:cx,y:cy-r1),NSPoint(x:cx+r2,y:cy-r2),NSPoint(x:cx+r1,y:cy),NSPoint(x:cx+r2,y:cy+r2),NSPoint(x:cx,y:cy+r1),NSPoint(x:cx-r2,y:cy+r2),NSPoint(x:cx-r1,y:cy),NSPoint(x:cx-r2,y:cy-r2)]
        } else {
            let rx = r * 0.9
            pts = [NSPoint(x:cx,y:cy-r),NSPoint(x:cx+rx,y:cy),NSPoint(x:cx,y:cy+r),NSPoint(x:cx-rx,y:cy)]
        }
        for (k, pt) in pts.enumerated() { if k == 0 { path.move(to: pt) } else { path.line(to: pt) } }
        path.close(); fill.setFill(); path.fill(); stroke.setStroke(); path.lineWidth = lw; path.lineJoinStyle = .round; path.stroke()
    }
    private func drawMemory(_ now: Double) -> String {
        let phase = (now - 0.8) / beat, showing = now < recallAt
        let light = phase >= 0 && Int(phase) < sequence.count && phase.truncatingRemainder(dividingBy: 1) < 0.65 ? sequence[Int(phase)] : -1
        let board = tile(0).union(tile(3)).insetBy(dx: -10, dy: -10)
        PixelTheme.frame(board, fill: Sprites.color(0xEFDFC1))
        for i in 0..<4 {
            let box = tile(i)
            let lit = i == light || i == tapped && (over || now - tappedAt < 0.16)
            let fill = lit ? (over && stars == 0 ? Sprites.color(0xF26868) : Self.memoryLit[i]) : Self.memoryOff[i]
            PixelTheme.frame(box, fill: fill)
            NSColor.white.withAlphaComponent(lit ? 0.58 : 0.30).setFill()
            NSRect(x: box.minX + 4, y: box.minY + 4, width: box.width - 8, height: 6).fill(using: .sourceOver)
            PixelTheme.ink.withAlphaComponent(lit ? 0.16 : 0.25).setFill()
            NSRect(x: box.minX + 4, y: box.maxY - 9, width: box.width - 8, height: 5).fill(using: .sourceOver)
            if lit { NSColor.white.withAlphaComponent(0.86).setStroke(); let rim = NSBezierPath(rect: box.insetBy(dx: 5, dy: 5)); rim.lineWidth = 3; rim.stroke() }
            Self.drawPadSymbol(i, in: box, lit: lit)
        }
        if over { return stars > 0 ? "모두 기억했어요 !" : "여기까지 \(entered)개 성공" }
        return showing ? "순서를 기억해요  \(max(0, Int(phase.rounded(.down)) + 1))/\(sequence.count)" : "순서대로 눌러요  \(entered)/\(sequence.count)"
    }
    func releaseArrows() {
        rainKeys.removeAll()
        rain?.move(0,0)
    }
    private func handleRainArrow(_ code: UInt16, _ down: Bool) -> Bool {
        guard let rain, !over, (123...126).contains(code) else { return false }
        step()
        if down { rainKeys.insert(code) } else { rainKeys.remove(code) }
        func held(_ c: UInt16) -> Int { rainKeys.contains(c) ? 1 : 0 }
        rain.move(held(124)-held(123),held(125)-held(126))
        return true
    }
    override func keyUp(with event: NSEvent) {
        if !handleRainArrow(event.keyCode,false) { super.keyUp(with:event) }
    }
    private func rainAim(_ p:NSPoint) {
        guard let rain, !over, rainKeys.isEmpty, window?.isKeyWindow == true else { return }
        step()
        rain.aim(Double(p.x/max(1,bounds.width)),Double(p.y/max(1,bounds.height)))
    }
    override var acceptsFirstResponder: Bool { kind == "bake" || kind == "rain" || kind == "jump" || kind == "cafe" || kind == "lunch" }
    override func keyDown(with event: NSEvent) {
        if let bake, !over, event.keyCode <= 2, event.modifierFlags.intersection([.command,.control,.option]).isEmpty {
            if !event.isARepeat { bake.press(Int(event.keyCode),t); step(); needsDisplay = true }
            return
        }
        if event.modifierFlags.intersection([.command,.control,.option]).isEmpty && handleRainArrow(event.keyCode,true) { return }
        if (kind == "cafe" || kind == "lunch") && !over && event.modifierFlags.intersection([.command,.control,.option]).isEmpty {
            let directions: [UInt16:Int] = [123:0,126:1,125:2,124:3,49:4,36:4,76:4]
            if let d = directions[event.keyCode] {
                if !event.isARepeat { if kind == "lunch" { lunchInput(d) } else { cafeInput(d) } }
                return
            }
        }
        if kind == "jump" && event.keyCode == 49 { if !event.isARepeat { jump() }; return }
        super.keyDown(with: event)
    }
    private func lift(_ now: Double) -> Double {
        let p = (now - jumpedAt) / airTime
        return max(0, 4 * p * (1 - p)) * 0.39
    }
    func jump() {
        if kind != "jump" || over { return }
        let now = t; stepJump(now)
        if !over && now - jumpedAt >= airTime { jumpedAt = now }
    }
    private var impactAt = 0.0
    private func stepJump(_ now: Double) {
        while passed < crossings.count {
            let box = obstacles[passed], overlap = box.overlap
            let start = max(previous, crossings[passed] - overlap)
            let end = min(now, crossings[passed] + overlap)
            if start <= end && min(lift(start), lift(end)) < box.contactHeight {
                let landing = jumpedAt + airTime * 0.5 * (1 + sqrt(1 - box.contactHeight/0.39))
                impactAt = lift(start) < box.contactHeight ? start : min(end,max(start,landing))
                if jumpedAt < 0 || start-jumpedAt > airTime+0.12 { failure = "점프를 놓쳤어요" }
                else if start-jumpedAt < airTime/2 && lift(start) < box.contactHeight { failure = "조금 늦었어요" }
                else { failure = "너무 일찍 뛰었어요" }
                finish(0); return
            }
            if now < crossings[passed] + overlap { break }
            passed += 1
        }
        previous = now
        if passed == crossings.count { finish(8) }
    }
    private func drawJump(_ now: Double) -> String {
        let time = over ? (stars == 0 ? impactAt : overAt) : now
        JumpObstacle.draw(obstacles,skin,animal,bounds.size,time,lift(time),time-jumpedAt-airTime,over && stars == 0 ? passed : nil)
        if !crossings.isEmpty {
            let bar = NSRect(x: 8, y: 38, width: 148, height: 10)
            PixelTheme.ink.setFill(); bar.fill()
            Sprites.color(0xF4ECDC).setFill(); bar.insetBy(dx: 2, dy: 2).fill()
            let fillW = (bar.width - 4) * CGFloat(min(crossings.count, passed)) / CGFloat(crossings.count)
            if fillW > 0 { Sprites.color(0x5DB070).setFill(); NSRect(x: bar.minX + 2, y: bar.minY + 2, width: fillW, height: bar.height - 4).fill() }
        }
        let cue = obstacles.first { !$0.cue(time).isEmpty }?.cue(time) ?? ""
        return over ? (stars > 0 ? "완주했어요 !" : "\(failure) · \(passed)개") : "넘은 장애물  \(passed)/\(crossings.count)" + (cue.isEmpty ? "" : "  ·  " + cue)
    }

    private static let catchSeconds = 20.0
    // Fractional lanes and spaced arrival times, as on Windows (AnimalGame.PlanDrops).
    private(set) var drops: [(start: CGFloat, target: CGFloat, arrival: Double, duration: Double, treat: Int)] = []
    private var caughtAt = -9.0, previous = 0.0
    private(set) var caught = 0
    private var petX: CGFloat = 0.5, mouseX: CGFloat = 0.5
    private func planDrops() {
        var lane = 3
        var arrival = 1.8
        for i in 0..<36 {
            let late = Double(i) / 35.0
            var next = Int.random(in: 0..<8, using: &dice)
            while !(2...4).contains(abs(next - lane)) { next = Int.random(in: 0..<8, using: &dice) }
            lane = next
            let target = 0.115 + CGFloat(lane) * 0.11
            let drift = CGFloat.random(in: -1..<1, using: &dice) * CGFloat(0.04 + 0.13 * late)
            let start = max(0.05, min(0.95, target - drift))
            let treat = AnimalArt.treats[Int.random(in: 0..<AnimalArt.treats.count, using: &dice)].id
            drops.append((start, target, arrival, (1.5 - 0.65 * late) * pace.fall, treat))
            arrival += 0.60 - 0.20 * late
        }
    }
    // 야바위: box b starts in place b, the pet hides under `home`, and the swaps are of places
    private static let hideSeconds = 1.4
    private var swaps: [(a: Int, b: Int)] = []
    private var home = 0, picked = -1
    // 짝 맞추기
    private var cards: [(slot: String, id: Int)] = []
    private var matched: [Bool] = []
    private var first = -1, second = -1, tries = 0, secondAt = 0.0

    init(_ kind: String, _ animal: Animal, seed: UInt64 = 0, wins: Int = 0, region: Int = -1) {
        self.wins = wins; pace = AnimalShop.catchAt(wins); shell = AnimalShop.shellAt(wins); pairs = AnimalShop.pairsAt(wins)
        self.kind = kind
        var bare = animal; bare.bed = 0; bare.house = 0 // on the board it plays without its cushion and house
        self.animal = bare
        dice = Dice(seed)
        super.init(frame: NSRect(x: 0, y: 0, width: 600, height: 236))
        clipsToBounds = true // 박스 야바위's awning hangs from above the board; a view has not clipped itself since macOS 14
        let n = shell.boxes
        home = Int.random(in: 0..<n, using: &dice)
        var at = home
        for _ in 0..<shell.swaps {
            let a = wins > 0 && Int.random(in: 0..<2, using: &dice) == 0 ? at : Int.random(in: 0..<n, using: &dice) // among many boxes the pet's would hardly move by chance
            let b = (a + 1 + Int.random(in: 0..<(n - 1), using: &dice)) % n
            at = at == a ? b : at == b ? a : at
            swaps.append((a, b))
        }
        let faces = AnimalArt.items.filter { ["hat", "neck", "bowl", "toy"].contains($0.slot) }.shuffled(using: &dice).prefix(pairs.columns * pairs.rows / 2).map { (slot: $0.slot, id: $0.id) }
        cards = (faces + faces).shuffled(using: &dice); matched = [Bool](repeating: false, count: cards.count)
        self.region = region
        previousBest = max(wins,ArcadeStats().best(kind))
        if ["delivery","cafe"].contains(kind) { round = ArcadeRound(kind,dice.next(),wins,region) }
        if kind == "bake" { bake = BakeRound(wins,dice.next()) }
        if kind == "rain" { rain = NoteRain(dice.next(),wins,animal) }
        if kind == "spot" {
            let actor = Look.parse(Settings.get("style"),girl:Settings.get("look") == "girl").withExtras(Settings.get("lookExtras"))
            let dressed = actor.withCustomization(Customization.parse(Settings.get("customization"),actor))
            spot = DeskSpot(wins:wins,seed:Int(truncatingIfNeeded:dice.next() & 0x7fffffff),look:dressed)
        }
        if kind == "lunch" { lunch = LunchRound(wins: wins, seed: Int(truncatingIfNeeded: dice.next())) }
        if kind == "catch" { planDrops() }
        if kind == "memory" || kind == "jump" { planArcade() }
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    deinit { timer?.invalidate() }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate(); timer = nil
        guard window != nil, !told else { return }
        let tick = Timer(timeInterval: 1.0 / 60, repeats:true) { [weak self] _ in
            guard let self else { return }
            self.step()
            guard !self.told else { return }
            let now = self.t
            let moving = self.over || (self.spot == nil && (self.round == nil || self.round?.moving(now) == true))
            let tickNumber = Int(now * (self.spot == nil ? 1 : 10))
            if moving || self.wasMoving || self.tickSecond != tickNumber {
                self.tickSecond = tickNumber; self.needsDisplay = true
            }
            self.wasMoving = moving
        }
        RunLoop.main.add(tick, forMode: .common); timer = tick
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    /// The self-check's clock and hands.
    func skip(_ seconds: Double) { skipped += seconds; step(); needsDisplay = true }
    func aim(_ x: CGFloat) { mouseX = x / bounds.width; petX = mouseX }
    var over: Bool { overAt >= 0 }

    var delivered: Bool { over && (round?.deliveryAt ?? -1) >= 0 }
    private func cafeInput(_ d:Int) {
        guard !over, let round else { return }
        step()
        if over { return }
        if round.cafePress(d,t) { finish(5) } else { step() }
        needsDisplay = true
    }
    func lunchInput(_ key: Int) {
        guard !over, let lunch else { return }
        lunch.input(key,t); step()
        needsDisplay = true
    }
    private func finish(_ earned: Int) { stars = earned; overAt = t }
    private func step() {
        let now = t
        if overAt >= 0 { if now - overAt > 0.65 && !told { told = true; timer?.invalidate(); done(stars) }; return }
        if let bake {
            bake.tick(now)
            if bake.failed || bake.success { finish(bake.success ? 5 : 0) }
            return
        }
        if let rain {
            let result = rain.step(now)
            if result != 0 { finish(result > 0 ? 5 : 0) }
            return
        }
        if let spot {
            spot.tick(now)
            if spot.success || spot.failed { finish(spot.success ? 5 : 0) }
            return
        }
        if let lunch { lunch.tick(now); if lunch.spilled { finish(0) } else if lunch.success { finish(5) }; return }
        if let round {
            if round.deliveryAt < 0 && now + Double(round.penalty) >= Double(round.seconds) { round.error = "시간이 다 됐어요"; finish(0); return }
            if round.deliveryAt >= 0 && now - round.deliveryAt >= round.walk { finish(region < 0 ? 5 : 0) }
            return
        }
        if kind == "jump" { stepJump(now); return }
        if kind == "pairs" {
            if second >= 0 && now - secondAt > 0.8 { first = -1; second = -1 }
            if pairs.seconds > 0 && now >= pairs.seconds { finish(0) }
            return
        }
        guard kind == "catch", bounds.width > 0 else { return }
        func position(_ time: Double) -> CGFloat {
            petX + (mouseX - petX) * CGFloat(1 - exp(-pace.speed * max(0, time - previous)))
        }
        for i in drops.indices.reversed() {
            let drop = drops[i], age = now - drop.arrival
            if age < 0 { continue }
            if previous < drop.arrival && abs(drop.target - position(drop.arrival)) * bounds.width <= catchHalf {
                drops.remove(at: i)
                caught += 1
                caughtAt = now
            } else if age > 0.45 { drops.remove(at: i) }
        }
        petX = position(now); previous = now
        if now >= Self.catchSeconds { finish(AnimalShop.catchStars(caught)) }
    }

    /// Where each box is after `count` swaps.
    private func places(_ count: Int) -> [Int] {
        var at = Array(0..<shell.boxes)
        for i in 0..<count { for b in at.indices { at[b] = at[b] == swaps[i].a ? swaps[i].b : at[b] == swaps[i].b ? swaps[i].a : at[b] } }
        return at
    }
    private var spread: CGFloat { min(0.28, 0.94 / CGFloat(shell.boxes)) }
    private func boxX(_ place: Int) -> CGFloat { bounds.width * (0.5 + (CGFloat(place) - CGFloat(shell.boxes - 1) / 2) * spread) }
    private var catchSize: CGFloat { min(bounds.height * 0.44, bounds.width * 0.22) * CGFloat(pace.size) }
    var catchHalf: CGFloat { max(13, catchSize * 0.205) }
    private var catchLine: CGFloat { bounds.height - catchSize - 8 }
    private var boxSize: CGFloat { min(bounds.height * 0.48, bounds.width * spread * 0.96) }
    func card(_ i: Int) -> NSRect {
        let columns = CGFloat(pairs.columns), rows = CGFloat(pairs.rows), pad: CGFloat = pairs.rows > 4 ? 5 : 8
        var top: CGFloat = 38
        let ch = min((bounds.height - top - pad * rows) / rows, (bounds.width - pad * (columns + 1)) / columns / 1.15), cw = ch * 1.15
        top += (bounds.height - top - pad * rows - ch * rows) / 2
        let left = (bounds.width - cw * columns - pad * (columns - 1)) / 2
        return NSRect(x: (left + CGFloat(i % pairs.columns) * (cw + pad)).rounded(), y: (top + CGFloat(i / pairs.columns) * (ch + pad)).rounded(), width: cw.rounded(.down), height: ch.rounded(.down))
    }

    override func mouseMoved(with event: NSEvent) {
        rainAim(convert(event.locationInWindow, from: nil))
        mouseX = max(0.1, min(0.9, convert(event.locationInWindow, from: nil).x / max(1, bounds.width)))
    }
    override func mouseDragged(with event: NSEvent) { mouseMoved(with:event) }
    override func mouseDown(with event: NSEvent) { press(convert(event.locationInWindow,from:nil)) }
    func press(_ at: NSPoint) {
        let now = t
        if overAt >= 0 { return }
        if let bake {
            if at.y > bounds.height*0.12 { bake.press(Int(3*at.x/max(1,bounds.width)),now); step(); needsDisplay = true }
            return
        }
        if rain != nil { rainAim(at); return }
        if let spot {
            step()
            if !over {
                spot.input(Double(at.x/max(1,bounds.width)),Double(at.y/max(1,bounds.height)),now)
                step(); needsDisplay = true
            }
            return
        }
        if lunch != nil { lunchInput(LunchRound.at(Double(at.x/max(1,bounds.width)),Double(at.y/max(1,bounds.height)))); return }
        if let round {
            step()
            guard !over, round.deliveryAt < 0 else { return }
            defer { needsDisplay = true }
            if kind == "cafe" {
                if round.ready { cafeInput(4) }
                else if let d = (0..<4).first(where: { round.tile($0,bounds.size).contains(at) }) { cafeInput(d) }
                return
            }
            for i in 0..<25 where round.tile(i,bounds.size).contains(at) {
                let result = round.press(i)
                if result == 1 && kind == "delivery" { round.deliveryAt = now } // the pet walks the road first
                else if result != 0 { finish(result == 1 && region < 0 ? 5 : 0) }
                break
            }
        } else if kind == "jump" { jump() }
        else if kind == "memory" { pickTile(at) }
        else if kind == "shell" && now >= Self.hideSeconds + Double(swaps.count) * shell.seconds {
            let after = places(swaps.count)
            for b in after.indices where overAt < 0 && abs(at.x - boxX(after[b])) < boxSize / 2 { picked = b; finish(b == home ? AnimalShop.shellStars : 0) }
        } else if kind == "pairs" && second < 0 {
            guard let i = cards.indices.first(where: { card($0).contains(at) }), !matched[i], i != first else { return }
            if first < 0 { first = i; needsDisplay = true; return }
            tries += 1
            if cards[first] == cards[i] {
                matched[first] = true; matched[i] = true; first = -1
                if matched.allSatisfy({ $0 }) { finish(AnimalShop.pairStars(tries, pairs: cards.count / 2)) }
            } else { second = i; secondAt = now }
        }
        needsDisplay = true
    }

    /// A card's back: a paw print in a lighter green on the chalkboard green.
    static func paw(_ r: NSRect, framed: Bool = true) {
        if framed { PixelTheme.frame(r, fill: PetText.board) }
        let u = max(2, (min(r.width, r.height) / 14).rounded(.down)), cx = r.midX, cy = r.midY + u
        Sprites.color(0x7FB596).setFill()
        NSRect(x: cx - 2 * u, y: cy - u, width: 4 * u, height: 3 * u).fill(); NSRect(x: cx - 3 * u, y: cy, width: 6 * u, height: u).fill()
        for (dx, dy) in [(-3.5, -3.0), (-1.2, -4.5), (1.2, -4.5), (3.5, -3.0)] { NSRect(x: cx + CGFloat(dx) * u - u, y: cy + CGFloat(dy) * u - u, width: 2 * u, height: 2 * u).fill() }
    }

    private static func ease(_ v: Double) -> CGFloat { let p = max(0, min(1, v)); return CGFloat(p * p * (3 - 2 * p)) }
    private func ground(_ y: CGFloat) {
        let line = NSBezierPath(); line.lineWidth = 2; Sprites.color(0xE2C8A6).setStroke()
        line.move(to: NSPoint(x: 10, y: y)); line.line(to: NSPoint(x: bounds.width - 10, y: y)); line.stroke()
    }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height, now = t
        if lunch == nil && bake == nil && rain == nil && spot == nil && kind != "jump" { AnimalStage.paintRoom(w: w, h: h, floorY: h * 0.74, wall: AnimalArt.item("wall", animal.room[0]), ground: AnimalArt.item("floor", animal.room[1])) }
        var hud = ""
        if let bake { hud = bake.draw(bounds.size,over ? overAt : now) }
        else if let rain { hud = rain.draw(bounds.size,over ? overAt : now) }
        else if let spot { hud = spot.draw(bounds.size,over ? overAt : now) }
        else if let lunch { hud = lunch.draw(bounds.size,animal,over ? overAt : now) }
        else if let round { hud = round.draw(bounds.size,animal,now,wins,region) }
        else if kind == "catch" {
            let size = catchSize, x = w * petX, px: CGFloat = 2
            // Festive pastel bunting + fluffy pixel clouds + grass + grounding shadow
            let flags = [0xF69CA8, 0xFFDC7A, 0x95D8A8, 0x98C8F2].map { Sprites.color($0) }
            let span: CGFloat = 34
            var fi = 0
            while CGFloat(fi) * span < w {
                let fx0 = CGFloat(fi) * span
                let tri = NSBezierPath()
                tri.move(to: NSPoint(x: fx0, y: 0)); tri.line(to: NSPoint(x: fx0 + span, y: 0)); tri.line(to: NSPoint(x: fx0 + span * 0.5, y: 14)); tri.close()
                flags[fi % flags.count].setFill(); tri.fill()
                fi += 1
            }
            for (cx, cy) in [(0.16, 0.2), (0.62, 0.14), (0.84, 0.32)] {
                let x0 = (w * CGFloat(cx) + CGFloat(sin(now * 0.3 + cx * 9)) * 6).rounded(), y0 = (h * CGFloat(cy)).rounded()
                Sprites.color(0xD8E8F4).withAlphaComponent(0.55).setFill()
                NSRect(x: x0 + px, y: y0 + 2 * px, width: 16 * px, height: 3 * px).fill(using: .sourceOver)
                NSColor.white.withAlphaComponent(0.86).setFill()
                NSRect(x: x0, y: y0, width: 16 * px, height: 4 * px).fill(using: .sourceOver); NSRect(x: x0 + 3 * px, y: y0 - 3 * px, width: 9 * px, height: 3 * px).fill(using: .sourceOver)
            }
            ground(h - 12)
            Sprites.color(0x7CB86A).setFill()
            for gx in stride(from: CGFloat(18), to: w - 18, by: 46) {
                NSRect(x: gx, y: h - 12 - 3 * px, width: px, height: 3 * px).fill()
                NSRect(x: gx + px, y: h - 12 - 2 * px, width: px, height: 2 * px).fill(); NSRect(x: gx - px, y: h - 12 - 2 * px, width: px, height: 2 * px).fill()
            }
            PixelTheme.ink.withAlphaComponent(0.18).setFill()
            NSBezierPath(ovalIn: NSRect(x: x - size * 0.36, y: h - 14, width: size * 0.72, height: 9)).fill()
            AnimalPortrait.draw(animal, mood: now - caughtAt < 0.6 ? "happy" : "idle", t: now, since: now - caughtAt,
                                box: NSRect(x: x - size / 2, y: h - size - 2, width: size, height: size), bowlOut: false, twinkle: false)
            let line = catchLine
            let padRect = NSRect(x: x - catchHalf, y: line - 5, width: 2 * catchHalf, height: 10)
            PixelTheme.frame(padRect, fill: now - caughtAt < 0.2 ? PixelTheme.yellow : Sprites.color(0x46CA84))
            NSColor.white.withAlphaComponent(0.56).setFill()
            NSRect(x: padRect.minX + 3, y: padRect.minY + 2, width: max(2, padRect.width - 6), height: 2).fill(using: .sourceOver)
            let sweet = NSBezierPath()
            sweet.move(to: NSPoint(x: x, y: line - 4)); sweet.line(to: NSPoint(x: x + 4, y: line)); sweet.line(to: NSPoint(x: x, y: line + 4)); sweet.line(to: NSPoint(x: x - 4, y: line)); sweet.close()
            PixelTheme.yellow.setFill(); sweet.fill()
            let r: CGFloat = 15
            for drop in drops {
                let p = 1 + CGFloat((now - drop.arrival) / drop.duration)
                if p < 0 { break }
                let fx = w * (drop.start + (drop.target - drop.start) * min(1, p))
                let y = 54 + (line - 54) * p * (0.65 + 0.35 * p)
                AnimalPortrait.drawIcon("treat", drop.treat, box: NSRect(x: fx - r, y: y - r, width: r * 2, height: r * 2))
            }
            if now - caughtAt < 0.6 { // +1 rises from the pet's head
                let lift = CGFloat((now - caughtAt) / 0.6)
                ("+1" as NSString).draw(at: NSPoint(x: (x - 12).rounded(), y: (line - 30 - lift * 26).rounded()),
                                        withAttributes: [.font: PixelTheme.font(18), .foregroundColor: Sprites.color(0xB8661C).withAlphaComponent(1 - lift * 0.7)])
            }
            // The time left as a row of pixel cells under the score.
            let seconds = Int(Self.catchSeconds), leftCells = max(0, Int((Self.catchSeconds - now).rounded(.up)))
            let bar = NSRect(x: 8, y: 38, width: CGFloat(seconds) * 9 + 1, height: 12)
            PixelTheme.ink.setFill(); bar.fill()
            for i in 0..<seconds {
                (i < leftCells ? PixelTheme.yellow : Sprites.color(0xF0E6D8)).setFill()
                NSRect(x: bar.minX + 1 + CGFloat(i) * 9, y: bar.minY + 1, width: 8, height: bar.height - 2).fill()
            }
            hud = (caught < AnimalShop.catchGoal ? "간식 \(caught)/\(AnimalShop.catchGoal)개" : "성공 ! \(caught)개 · \(AnimalShop.star) \(AnimalShop.catchStars(caught))") + "  ·  \(leftCells)초"
        } else if kind == "memory" { hud = drawMemory(now)
        } else if kind == "jump" { hud = drawJump(now)
        } else if kind == "shell" {
            let s = boxSize, floorY = h * 0.9
            let count = max(0, min(swaps.count, Int(((now - Self.hideSeconds) / shell.seconds).rounded(.down))))
            let at = places(count)
            let moving = now >= Self.hideSeconds && count < swaps.count
            let p = moving ? (now - Self.hideSeconds) / shell.seconds - Double(count) : 0
            let shown: CGFloat = overAt >= 0 ? Self.ease((now - overAt) / 0.35) : 0
            // Stage bunting along the top & floor spots/shadows under the boxes
            let drape: CGFloat = 44
            var di = 0
            while CGFloat(di) * drape < w {
                let dx = CGFloat(di) * drape
                let oval = NSBezierPath(ovalIn: NSRect(x: dx - 2, y: -12, width: drape + 4, height: 34))
                Sprites.color(di % 2 == 0 ? 0xD85B5B : 0xF6CB64).setFill(); oval.fill()
                PixelTheme.ink.setStroke(); oval.lineWidth = 2; oval.stroke()
                di += 1
            }
            ground(floorY)
            PixelTheme.ink.withAlphaComponent(0.12).setFill()
            for k in at.indices { NSBezierPath(ovalIn: NSRect(x: boxX(k) - s * 0.42, y: floorY - 5, width: s * 0.84, height: 12)).fill() }
            for b in at.indices {
                var x = boxX(at[b]), up: CGFloat = 0
                if moving && (at[b] == swaps[count].a || at[b] == swaps[count].b) {
                    let to = at[b] == swaps[count].a ? swaps[count].b : swaps[count].a
                    x += (boxX(to) - x) * Self.ease(p)
                    up = (at[b] == swaps[count].a ? 1 : -1) * CGFloat(sin(.pi * p)) * s * 0.14
                }
                if b == home && now < Self.hideSeconds { up = s * 0.9 * (1 - Self.ease(now / (Self.hideSeconds - 0.3))) } // the box comes down over the pet
                if shown > 0 { up = s * 0.72 * shown }
                let shScale = max(0.55, 1.0 - abs(up) / (s * 1.4))
                PixelTheme.ink.withAlphaComponent(0.20 * shScale).setFill()
                NSBezierPath(ovalIn: NSRect(x: x - s * 0.38 * shScale, y: floorY - 5, width: s * 0.76 * shScale, height: 11)).fill()
                if b == home && (now < Self.hideSeconds || shown > 0) {
                    AnimalPortrait.draw(animal, mood: shown > 0 && picked == home ? "happy" : "idle", t: now, since: shown > 0 ? now - overAt : 99,
                                        box: NSRect(x: x - s * 0.36, y: floorY - s * 0.70, width: s * 0.72, height: s * 0.72), bowlOut: false, twinkle: false)
                }
                AnimalPortrait.drawIcon("house", 1, box: NSRect(x: x - s / 2, y: floorY - s - up + 2, width: s, height: s))
                if b == picked {
                    let ring = NSBezierPath(ovalIn: NSRect(x: x - 7, y: floorY + 3, width: 14, height: 8)); ring.lineWidth = 3
                    (b == home ? PetText.board : Sprites.color(0xE85462)).setStroke(); ring.stroke()
                }
            }
            hud = now < Self.hideSeconds ? "잘 봐 ! 상자에 숨는다" : moving ? "섞는 중…" : overAt < 0 ? "어느 상자일까요 ? 눌러 보세요" : picked == home ? "찾았다 !" : "아쉬워요, 여기 있었어요"
        } else {
            for i in cards.indices {
                let r = card(i), open = matched[i] || i == first || i == second
                let sh = NSBezierPath(roundedRect: NSRect(x: r.minX, y: r.minY + 3, width: r.width, height: r.height), xRadius: 7, yRadius: 7)
                PixelTheme.ink.withAlphaComponent(0.22).setFill(); sh.fill()
                let face = NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7)
                (matched[i] ? Sprites.color(0xE4F5E8) : open ? Sprites.color(0xFFFDF5) : PetText.board).setFill(); face.fill()
                if !open {
                    let inner = NSBezierPath(roundedRect: r.insetBy(dx: 5, dy: 5), xRadius: 4, yRadius: 4)
                    Sprites.color(0xE6F4EA).withAlphaComponent(0.47).setStroke(); inner.lineWidth = 1.5; inner.stroke()
                }
                (matched[i] ? Sprites.color(0x4BA870) : PixelTheme.ink).setStroke(); face.lineWidth = matched[i] ? 2.4 : 2; face.stroke()
                if open {
                    AnimalPortrait.drawIcon(cards[i].slot, cards[i].id, box: r.insetBy(dx: 6, dy: 5))
                    if matched[i] { PixelTheme.yellow.setFill(); NSBezierPath(ovalIn: NSRect(x: r.maxX - 13, y: r.minY + 5, width: 8, height: 8)).fill() }
                } else { Self.paw(r, framed: false) }
            }
            hud = "뒤집은 횟수 \(tries)번 (\(AnimalShop.star) \(AnimalShop.pairStars(tries, pairs: cards.count / 2)))" + (pairs.seconds > 0 ? "  ·  \(Int(max(0, pairs.seconds - now).rounded(.up)))초" : "")
        }
        func plate(_ text: String, _ font: NSFont, right: Bool, height: CGFloat, fill: NSColor) {
            let words = PetText.starred(text, font: font, color: PixelTheme.ink), size = words.size(), width = ceil(size.width) + (right ? 24 : 20)
            let r = NSRect(x: right ? (w - width - 12).rounded(.down) : 7, y: 4, width: width, height: height)
            PixelTheme.frame(r, fill: fill)
            words.draw(at: NSPoint(x: r.minX + (right ? 12 : 10), y: (r.midY - size.height / 2).rounded()))
        }
        plate(hud, PixelTheme.font(), right: false, height: 30, fill: PixelTheme.cream)
        // How it ended, top right where no game draws.
        if overAt >= 0 { plate(region >= 0 ? (delivered ? "배달 완료!" : "시간 초과") : stars > 0 ? (wins+1 > previousBest ? "신기록! " : "") + "\(AnimalShop.star) \(stars) !" : wins > 0 ? "내일 다시 쉬워져요 !" : "아쉬워요 !", PixelTheme.font(18), right: true, height: 36, fill: PixelTheme.picked) }
    }
}

private extension AnimalRoomWindow {
    func album(_ a:Animal) {
        do {
            let award=try PetTrips.collect(a,minutes(),today())
            if !award.isEmpty { news=award }
        } catch { status.stringValue=error.localizedDescription }
        let album=Extras.map(Extras.get("album")), tour=PetTrips.pending()
        let collected=(0..<48).filter { album[PetTrips.key(a.kind,$0)] != nil }.count
        place(label("\(AnimalArt.kinds[a.kind].title) 사진 도감  \(collected)/48"))
        if AnimalShop.mine(secondSelected ? "animal" : "animal2") != nil {
            place(ClosureButton(secondSelected ? "첫째 펫으로" : "둘째 펫으로") { [weak self] in self?.selectCompanion() })
        }
        newRow()
        if let p=tour {
            place(TripCard(width:max(300,limit-margin),kind:p.kind,photo:p.photo,left:max(0,p.due-minutes())))
        } else { note("★50으로 소풍을 떠나고 60분 공부하면 새 사진을 받아요. 펫은 책상에 남아요.") }
        newRow()
        for (d,name) in PetTrips.places.enumerated() {
            let missing=PetTrips.missing(album,a.kind,d)
            let count=missing.map { $0%4 } ?? 4
            let button=ClosureButton("\(name) \(count)/4") { [weak self] in
                guard let self else { return }
                let ask=PixelAlert()
                ask.messageText="\(a.fullTitle)와 \(name) 소풍을 시작할까요?"
                ask.informativeText="공부 60분 후 기념사진을 받아요."
                ask.addButton(withTitle:"★50에 출발");ask.addButton(withTitle:"취소")
                guard ask.runModal() == .alertFirstButtonReturn else { return }
                self.store {
                    if try !PetTrips.start(a,d,self.minutes()) { self.news="별 잔액과 진행 중인 소풍을 확인해 주세요." }
                }
                self.rebuild()
            }
            button.isEnabled=tour==nil && missing != nil
            if let tour,tour.photo/4==d { button.state = .on }
            place(button)
        }
        newRow()
        note("받은 사진은 눌러서 크게 보고 PNG로 저장해요.");newRow()
        note("못 받은 사진을 누르면 찾는 방법이 나와요.")
        for special in [false,true] {
            newRow()
            place(label(special ? "특별 사진" : "소풍 사진"))
            newRow()
            for i in (special ? 32..<48 : 0..<32) {
                let design=album[PetTrips.key(a.kind,i)] ?? 0
                let cell=AnimalCell()
                let animal=Animal(kind:a.kind,design:AnimalArt.kinds[a.kind].designs.indices.contains(design-1) ? design-1 : 0)
                cell.id=i;cell.pet=animal
                cell.slot="album";cell.caption=PetTrips.title(i);cell.note=PetTrips.detail(i)
                if design>0 {
                    cell.tick=true
                    cell.clicked={ PetTrips.zoom(animal,i) }
                } else { cell.dim=true; cell.clicked={ PixelAlert.tell(PetTrips.hint(i)) } }
                place(cell)
                cell.toolTip=design>0 ? cell.caption+" · "+cell.note+" · 크게 보기" : PetTrips.hint(i)
            }
        }
    }
}
