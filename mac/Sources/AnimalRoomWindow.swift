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
final class AnimalStage: NSView {
    var animal: Animal?
    var caption = "", corner = ""
    var fullness = true, bowlOut = true
    var mini = false // the desk's pixel pet, in its desk outfit, instead of the picture up close
    /// The pet's name on a little plate beside it (user, 2026-12-06: the name by the pet, not in the tab below);
    /// clicking it renames when nameClicked is set.
    var nameTag = false
    var nameClicked: (() -> Void)?
    private(set) var nameRect = NSRect.zero
    private var timer: Timer?
    private let started = Date()
    private var happyAt = -99.0
    override var isFlipped: Bool { true }
    private var clock: Double { Date().timeIntervalSince(started) }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate(); timer = nil
        guard window != nil else { return }
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in if self?.window?.isVisible == true { self?.needsDisplay = true } }
        RunLoop.main.add(t, forMode: .common); timer = t
    }
    func happy() { happyAt = clock + 1.5; needsDisplay = true }
    override func mouseDown(with event: NSEvent) {
        if let rename = nameClicked, nameTag, nameRect.contains(convert(event.locationInWindow, from: nil)) { rename() } else { happy() }
    }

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
        let t = clock + 1.5 // not opening on a blink
        let ink = PetWindow.ink
        if let a = animal {
            let now = Int64(Date().timeIntervalSince1970)
            let mood = now - a.fedAt >= 0 && now - a.fedAt < 4 ? "eat" : t - happyAt < 1.6 ? "happy" : a.hunger(now) == 2 ? "sad" : "idle"
            if mini { drawMini(a.atDesk, now: now, t: t, box: box) }
            else { AnimalPortrait.draw(a, mood: mood, t: t, since: t - happyAt, box: box, bowlOut: bowlOut) }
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
        let title = NSFont.boldSystemFont(ofSize: 15)
        (caption as NSString).draw(at: NSPoint(x: 12, y: 10), withAttributes: [.font: title, .foregroundColor: ink])
        let right = PetText.starred(corner, font: title, color: ink)
        right.draw(at: NSPoint(x: w - right.size().width - 12, y: 10))
        if mini { ("책상 위 모습" as NSString).draw(at: NSPoint(x: 12, y: h - 22), withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: ink]) }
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
    var clicked: () -> Void = {}
    override var isFlipped: Bool { true }
    init() { super.init(frame: NSRect(x: 0, y: 0, width: 84, height: 100)) }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func mouseDown(with event: NSEvent) { clicked() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 1, dy: 1)
        (selected ? Sprites.color(0xFFF4D6) : NSColor.white).setFill(); r.fill()
        let edge = NSBezierPath(rect: r.insetBy(dx: selected ? 1 : 0.5, dy: selected ? 1 : 0.5)); edge.lineWidth = selected ? 2 : 1
        (selected ? PetText.board : PetText.edge).setStroke(); edge.stroke()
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
        let line = PetText.starred(note, font: NSFont.systemFont(ofSize: 10), color: dim ? Sprites.color(0xC06A50) : Sprites.color(0x9A701A))
        line.draw(at: NSPoint(x: (bounds.width - line.size().width) / 2, y: bounds.height - 19))
    }
}

/// 돌보기's ② box: the chosen kind's coats, tinted and framed so they read as belonging to it.
final class TrayView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0xFFF4D6).setFill(); bounds.fill()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1)); edge.lineWidth = 2; PetText.board.setStroke(); edge.stroke()
    }
}

/// The pet room (2026-12-05, like an old avatar room): my pet big, with 옷장 (wear what I own), 상점
/// (try on, buy with study points) and 돌보기 (feed, treats, name, choose a pet). Changes apply at once (Windows: AnimalRoomWindow).
final class AnimalRoomWindow: NSWindow, NSWindowDelegate, NSTextFieldDelegate {
    private let stage = AnimalStage()
    private let tabs = NSSegmentedControl(labels: ["옷장", "상점", "돌보기"], trackingMode: .selectOne, target: nil, action: nil)
    private let body = FlippedView()
    private let scroll = NSScrollView()
    private let status = NSTextField(labelWithString: "")
    private let buy = NSButton(title: "", target: nil, action: nil)
    private let minutes: () -> Int
    private var page: String
    private var pickKind = -1 // 돌보기: whose designs are shown
    private var nameField: NSTextField? // renaming on the plate
    private var scrollTarget: NSRect?   // a kind just picked: its coats, to bring into view
    /// 돌보기 showing a kind's coats (the self-test's picture of the picker).
    func pick(_ kind: Int) { pickKind = kind; build() }
    /// The shop's try-on: not bought, not saved.
    var trying: (slot: String, id: Int)? { didSet { rebuild() } }
    /// 옷장: dressing it for the desk (the pixel mini) rather than up close.
    var deskOutfit = false { didSet { rebuild() } }
    /// The pet, what it wears or owns changed (already saved): the desk, linked devices and the room follow.
    var changed: () -> Void = {}

    private static var current: Animal? { Animal.parse(Settings.get("animal")) }
    private static var now: Int64 { Int64(Date().timeIntervalSince1970) }
    private static let slotTitles = ["hat": "모자", "neck": "목", "bed": "방석", "bowl": "밥그릇", "house": "집 (크게 볼 때만)"]

    init(minutes: @escaping () -> Int, start: String = "wardrobe") {
        self.minutes = minutes
        page = Self.current == nil ? "care" : start
        let height = min(680, (NSScreen.main?.visibleFrame.height ?? 760) - 40)
        super.init(contentRect: NSRect(x: 0, y: 0, width: 640, height: height), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        title = "펫 방"; isReleasedWhenClosed = false; delegate = self; backgroundColor = Planner.paper
        level = .floating // beside the desk, which floats
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: 640, height: height)); contentView = root
        stage.frame = NSRect(x: 0, y: 0, width: 640, height: 250); root.addSubview(stage)
        stage.nameClicked = { [weak self] in self?.editName() }
        tabs.target = self; tabs.action = #selector(tabChanged(_:)); tabs.frame = NSRect(x: 16, y: 260, width: 300, height: 28); root.addSubview(tabs)
        scroll.frame = NSRect(x: 0, y: 296, width: 640, height: height - 296 - 52); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.documentView = body; root.addSubview(scroll)
        status.frame = NSRect(x: 16, y: height - 40, width: 440, height: 22); status.textColor = PetWindow.ink; status.lineBreakMode = .byTruncatingTail; root.addSubview(status)
        buy.frame = NSRect(x: 466, y: height - 44, width: 158, height: 30); buy.bezelStyle = .rounded; buy.target = self; buy.action = #selector(buyNow); buy.keyEquivalent = "\r"; root.addSubview(buy)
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

    /// Builds the tab again once the click that changed things has finished (its button goes with the old tab).
    private var queued = false
    private func rebuild() {
        if queued { return }
        queued = true
        DispatchQueue.main.async { [weak self] in guard let self else { return }; self.queued = false; self.build() }
    }
    @objc private func tabChanged(_ sender: NSSegmentedControl) { page = ["wardrobe", "shop", "care"][sender.selectedSegment]; trying = nil; rebuild() }
    @objc private func outfitChanged(_ sender: NSSegmentedControl) { deskOutfit = sender.selectedSegment == 1 }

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
    private func label(_ text: String, bold: Bool = false) -> NSTextField {
        let l = NSTextField(labelWithString: text); l.font = bold ? .boldSystemFont(ofSize: 13) : .systemFont(ofSize: 13); l.textColor = PetWindow.ink; l.sizeToFit(); return l
    }
    private func heading(_ text: String) { newRow(14); place(label(text, bold: true)); newRow(4) }

    /// The tab as things are now (the self-test calls it to draw a tab at once).
    func build() {
        tabs.selectedSegment = ["wardrobe", "shop", "care"].firstIndex(of: page) ?? 0
        let a = Self.current
        var shown = a ?? Animal(kind: max(0, pickKind), fedAt: Self.now)
        if let t = trying, t.slot != "treat" { shown = shown.with(t.slot, t.id) }
        stage.animal = shown
        stage.mini = page == "wardrobe" && deskOutfit && a != nil
        stage.nameTag = a != nil
        stage.caption = a.map { "\($0.title) \($0.art.title)" } ?? "어떤 친구를 데려올까요?"
        stage.corner = "\(AnimalShop.star) \(PetText.grouped(balance))"
        stage.needsDisplay = true
        body.subviews.forEach { $0.removeFromSuperview() }
        cursor = NSPoint(x: 16, y: 10); rowHeight = 0; margin = 16; scrollTarget = nil
        if a == nil && page != "care" { page = "care"; tabs.selectedSegment = 2 }
        buy.isHidden = true; status.stringValue = ""
        if let a, page == "wardrobe" { wardrobe(a) } else if let a, page == "shop" { shop(a) } else { care(a) }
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
    private func wardrobe(_ a: Animal) {
        let owned = AnimalShop.owned()
        let locks = Settings.get("animalLocks").split(separator: ",").map(String.init)
        let prefix = deskOutfit ? "desk" : ""
        let which = NSSegmentedControl(labels: ["크게 볼 때", "책상 위"], trackingMode: .selectOne, target: self, action: #selector(outfitChanged(_:)))
        which.selectedSegment = deskOutfit ? 1 : 0; which.sizeToFit(); place(which)
        let copy = ClosureButton(deskOutfit ? "크게 볼 때와 똑같이" : "책상 위와 똑같이") { [unowned self] in
            guard var next = Self.current else { return }
            for slot in Animal.slots { next = next.with(slot, next.wear(slot, desk: !self.deskOutfit), desk: self.deskOutfit) }
            self.save(next); self.rebuild()
        }
        copy.isEnabled = !a.sameOutfits; place(copy)
        newRow()
        place(ClosureButton("🎲 랜덤 (가진 것 중에서)") { [unowned self] in
            guard var next = Self.current else { return }
            for slot in (self.deskOutfit ? Animal.slots : Animal.roomSlots) where !locks.contains(prefix + slot) {
                let choices = AnimalArt.items.filter { $0.slot == slot && owned.contains(slot + String($0.id)) }.map(\.id) + [0]
                next = next.with(slot, choices.randomElement() ?? 0, desk: self.deskOutfit)
            }
            self.save(next); self.rebuild()
        })
        if owned.isEmpty { newRow(); place(label("아직 가진 것이 없어요. 상점에서 공부한 만큼 모은 별로 사 보세요.")) }
        for slot in deskOutfit ? Animal.slots : Animal.roomSlots { // the desk has no house
            let mine = AnimalArt.items.filter { $0.slot == slot && owned.contains(slot + String($0.id)) }
            if mine.isEmpty { continue }
            newRow(14)
            place(label(Self.slotTitles[slot] ?? slot, bold: true))
            let key = prefix + slot
            place(ClosureButton("🔒 고정", checkbox: true, on: locks.contains(key)) { [unowned self] in
                let saved = Settings.get("animalLocks").split(separator: ",").map(String.init).filter { !$0.isEmpty }
                let next = saved.contains(key) ? saved.filter { $0 != key } : saved + [key]
                self.store { try Settings.set("animalLocks", next.joined(separator: ",")) }
            })
            newRow(4)
            for id in [0] + mine.map(\.id) {
                let cell = AnimalCell(); cell.slot = slot; cell.id = id
                cell.caption = id == 0 ? (slot == "bowl" ? "기본 그릇" : slot == "house" ? "집 없음" : "벗기") : AnimalArt.item(slot, id)?.title ?? ""
                cell.selected = a.wear(slot, desk: deskOutfit) == id
                cell.clicked = { [unowned self] in if let current = Self.current { self.save(current.with(slot, id, desk: self.deskOutfit)); self.rebuild() } }
                place(cell)
            }
        }
    }

    private func price(_ t: (slot: String, id: Int)) -> (price: Int, name: String) {
        if t.slot == "treat" { let treat = AnimalArt.treats.first { $0.id == t.id }; return (treat?.price ?? 0, treat?.title ?? "") }
        let item = AnimalArt.item(t.slot, t.id); return (item?.price ?? 0, item?.title ?? "")
    }

    private func shop(_ a: Animal) {
        let owned = AnimalShop.owned(), balance = self.balance
        place(label("공부 1분에 별 1개. 눌러서 입어 보고, 마음에 들면 사세요."))
        for slot in Animal.roomSlots {
            heading(Self.slotTitles[slot] ?? slot)
            for item in AnimalArt.items where item.slot == slot {
                let have = owned.contains(slot + String(item.id))
                let cell = AnimalCell(); cell.slot = slot; cell.id = item.id; cell.caption = item.title
                cell.note = have ? "가진 것" : "\(AnimalShop.star) \(PetText.grouped(item.price))"; cell.dim = !have && item.price > balance
                cell.selected = trying?.slot == slot && trying?.id == item.id
                cell.clicked = { [unowned self] in self.trying = (slot, item.id) }
                place(cell)
            }
        }
        heading("간식 (먹으면 없어져요)")
        for treat in AnimalArt.treats {
            let cell = AnimalCell(); cell.slot = "treat"; cell.id = treat.id; cell.caption = treat.title
            cell.note = "\(AnimalShop.star) \(treat.price) · \(AnimalShop.treatsLeft(treat.id))개"; cell.dim = treat.price > balance
            cell.selected = trying?.slot == "treat" && trying?.id == treat.id
            cell.clicked = { [unowned self] in self.trying = ("treat", treat.id) }
            place(cell)
        }
        guard let t = trying else { status.stringValue = "칸을 누르면 입어 봐요"; return }
        let (cost, name) = price(t)
        if t.slot != "treat" && owned.contains(t.slot + String(t.id)) { status.stringValue = "\(name) · 이미 가진 것 (옷장에서 입혀요)"; return }
        buy.isHidden = false; buy.title = "사기 · \(AnimalShop.star) \(PetText.grouped(cost))"; buy.isEnabled = cost <= balance
        status.stringValue = cost <= balance ? name : "\(name) · \(Self.wait(cost - balance)) 더 공부하면 살 수 있어요"
    }
    private static func wait(_ stars: Int) -> String { stars < 60 ? "\(stars)분" : "\(Int((Double(stars) / 60).rounded(.up)))시간" }

    @objc private func buyNow() {
        guard let t = trying, let a = Self.current else { return }
        guard price(t).price <= balance else { return }
        if t.slot == "treat" { store { try AnimalShop.buyTreat(t.id) } }
        else {
            // Worn up close; at the desk too unless the desk outfit is its own (kept bare, or dressed differently).
            var next = a.with(t.slot, t.id)
            if a.sameOutfits { next = next.with(t.slot, t.id, desk: true) }
            store { try AnimalShop.buy(t.slot, t.id); try Settings.set("animal", next.code) }
            trying = nil
        }
        stage.happy()
        rebuild()
    }

    private func care(_ a: Animal?) {
        if let a {
            place(ClosureButton("밥 주기") { [unowned self] in
                guard var fed = Self.current else { return }
                fed.fedAt = Self.now; self.save(fed); self.rebuild()
            })
            for treat in AnimalArt.treats {
                let left = AnimalShop.treatsLeft(treat.id)
                if left == 0 { continue }
                // A treat is food too: the pet eats it at the desk, for friends to see.
                place(ClosureButton("\(treat.title) 주기 (\(left))") { [unowned self] in
                    guard var fed = Self.current else { return }
                    fed.fedAt = Self.now
                    self.store { try AnimalShop.eatTreat(treat.id); try Settings.set("animal", fed.code) }
                    self.rebuild()
                })
            }
            newRow(10)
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
            let cell = AnimalCell(); cell.pet = Animal(kind: k, fedAt: Self.now); cell.caption = AnimalArt.kinds[k].title; cell.selected = k == kind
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
            cell.note = a == nil ? "데려오기" : ""; cell.selected = a?.kind == kind && a?.design == d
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
    init(owner: String, _ a: Animal) {
        let name = a.name.isEmpty ? a.title + " " + a.art.title : a.name
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 400), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(owner)네 \(name)"; isReleasedWhenClosed = false; backgroundColor = Planner.paper; level = .floating
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: 420, height: 400)); contentView = root
        let stage = AnimalStage(); stage.frame = NSRect(x: 0, y: 0, width: 420, height: 366)
        stage.animal = a; stage.caption = "\(owner)네 \(name)"; stage.corner = a.name.isEmpty ? "" : a.title + " " + a.art.title; stage.bowlOut = a.bowl != 0
        root.addSubview(stage)
        let worn = Animal.roomSlots.filter { a.wear($0) != 0 }.compactMap { AnimalArt.item($0, a.wear($0))?.title }
        let line = NSTextField(labelWithString: worn.isEmpty ? "아무것도 입지 않았어요" : worn.joined(separator: " · "))
        line.alignment = .center; line.textColor = PetWindow.ink; line.frame = NSRect(x: 0, y: 372, width: 420, height: 20); root.addSubview(line)
        center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
}
