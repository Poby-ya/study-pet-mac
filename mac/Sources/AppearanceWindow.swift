import AppKit

/// The character's looks, picked one by one and bought with the pet's stars (user, 2026-12-09); see Windows
/// AppearanceWindow: a big preview, the part's choices (✓ worn, 보유 owned, ★price), and a bar that buys and applies.
private final class AppearanceContent: NSView { override var isFlipped: Bool { true } }

/// One choice: its picture, its name, and ✓ worn / 보유 / ★price; tried on but not owned has a pink dashed edge.
final class LookCell: NSView {
    var image: NSImage?; var caption = "", note = ""; var worn = false, trying = false
    var run: () -> Void = {}
    override var isFlipped: Bool { true }
    override func mouseDown(with event: NSEvent) { run() }
    override func draw(_ dirtyRect: NSRect) {
        let pink = Sprites.color(0xE86A8A)
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 9, yRadius: 9)
        (trying ? Sprites.color(0xFFEEF3) : worn ? Sprites.color(0xFFF5DB) : .white).setFill(); path.fill()
        (trying ? pink : worn ? PetText.board : PetText.edge).setStroke()
        path.lineWidth = trying || worn ? 2 : 1
        if trying { path.setLineDash([3, 2], count: 2, phase: 0) }
        path.stroke()
        if let image {
            let box = NSRect(x: 6, y: 6, width: bounds.width - 12, height: bounds.height - 48)
            let fit = min(box.width / image.size.width, box.height / image.size.height)
            let k = max(1, fit.rounded(.down)) // whole pixels stay crisp
            let w = image.size.width * k, h = image.size.height * k
            NSGraphicsContext.current?.imageInterpolation = .none
            image.draw(in: NSRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h))
        }
        let center = NSMutableParagraphStyle(); center.alignment = .center; center.lineBreakMode = .byTruncatingTail
        (caption as NSString).draw(in: NSRect(x: 4, y: bounds.height - 42, width: bounds.width - 8, height: 18), withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: Planner.ink, .paragraphStyle: center])
        let noteColor = trying ? pink : worn ? PetText.board : note.hasPrefix(AnimalShop.star) ? Sprites.color(0xB07A10) : Sprites.color(0x8A8076)
        (note as NSString).draw(in: NSRect(x: 4, y: bounds.height - 24, width: bounds.width - 8, height: 18), withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: noteColor, .paragraphStyle: center])
    }
}

final class AppearanceWindow: NSWindow, NSWindowDelegate {
    private struct Option { var key: String?; var title: String; var apply: () -> Void; var worn: () -> Bool }
    private struct Part { var title: String; var options: [Option] }

    private var values: [Int], originalValues: [Int]
    private var custom: Customization, original: Customization
    private var ribbon: Int, originalRibbon: Int
    private var selected: Look
    private var applied = false
    private let minutes: Int
    private var group = "character", part = 0
    private let preview = NSImageView()
    private let body = AppearanceContent()
    private let scroll = NSScrollView()
    private let status = NSTextField(labelWithString: "")
    private var applyButton: ClosureButton!
    private let width: CGFloat = 560

    init(_ look: Look, minutes: Int = 0) {
        values = [look.hair, look.hairColor, look.top, look.topColor, look.bottom, look.ribbon, 0, look.skin, 0, look.sleeve, look.leftHanded ? 1 : 0, 0, look.bag, look.girl ? 1 : 0]
        originalValues = values
        custom = (look.customization ?? Customization.legacy(look)).copy(); original = custom.copy()
        selected = look; ribbon = look.additions & 1; originalRibbon = ribbon; self.minutes = minutes
        LookShop.grant(custom, look) // what is worn now stays free
        let height = min(780, (NSScreen.main?.visibleFrame.height ?? 800) - 50)
        super.init(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "꾸미기"; isReleasedWhenClosed = false; delegate = self; backgroundColor = Planner.paper
        let root = AppearanceContent(frame: NSRect(x: 0, y: 0, width: width, height: height)); contentView = root
        let tabs = NSSegmentedControl(labels: ["캐릭터", "책상", "교실"], trackingMode: .selectOne, target: self, action: #selector(tabChanged(_:)))
        tabs.selectedSegment = 0; tabs.frame = NSRect(x: 16, y: 12, width: width - 32, height: 30); root.addSubview(tabs)
        preview.frame = NSRect(x: 0, y: 48, width: width, height: 230); preview.imageScaling = .scaleNone
        preview.wantsLayer = true; preview.layer?.backgroundColor = Sprites.color(0xF6EEDF).cgColor; root.addSubview(preview)
        scroll.frame = NSRect(x: 0, y: 282, width: width, height: height - 282 - 52); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.documentView = body; root.addSubview(scroll)
        let cancel = ClosureButton("취소") { NSApp.stopModal() }; cancel.keyEquivalent = "\u{1b}"
        let reset = ClosureButton("원래 옷으로") { [weak self] in
            guard let self else { return }
            custom = original.copy(); values = originalValues; ribbon = originalRibbon; rebuild()
        }
        applyButton = ClosureButton("적용") { [weak self] in self?.apply() }
        var x = width - 16
        for b in [cancel, applyButton!, reset] { b.frame.size.width += 12; x -= b.frame.width; b.frame.origin = NSPoint(x: x, y: height - 42); x -= 6; root.addSubview(b) }
        status.frame = NSRect(x: 16, y: height - 36, width: x - 24, height: 20); status.lineBreakMode = .byTruncatingTail; root.addSubview(status)
        rebuild(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    @objc private func tabChanged(_ sender: NSSegmentedControl) { group = ["character", "desk", "classroom"][sender.selectedSegment]; part = 0; rebuild() }

    private func parts() -> [Part] {
        func slot(_ key: String) -> Part {
            let s = Customization.categories.first { $0.key == key }!
            var p = Part(title: s.title, options: [])
            if s.optional { p.options.append(Option(key: nil, title: "없음", apply: { [unowned self] in custom.slots[key]!.enabled = false }, worn: { [unowned self] in !custom.on(key) })) }
            for value in (s.optional ? 1 : 0)..<s.count {
                let name = s.art.first { ($0["id"] as? Int) == value }?["title"] as? String ?? (value == 0 ? "기본" : "기본 \(value)")
                p.options.append(Option(key: key + String(value), title: name,
                                        apply: { [unowned self] in custom.slots[key]!.enabled = true; custom.slots[key]!.value = value },
                                        worn: { [unowned self] in custom.on(key) && custom.value(key) == value }))
            }
            return p
        }
        func base(_ key: String) -> Part {
            let b = LookShop.parts.first { $0.key == key }!
            let index = ["hc": 1, "tc": 3, "bt": 4, "rb": 5, "sl": 9][key] ?? 12
            let count = key == "bt" && values[13] == 0 ? 4 : b.count // skirts are girls' only
            var p = Part(title: b.title, options: [])
            if key == "rb" { p.options.append(Option(key: nil, title: "없음", apply: { [unowned self] in ribbon = 0 }, worn: { [unowned self] in ribbon == 0 })) }
            for value in 0..<count {
                let name = key == "bt" ? (value >= 4 ? "치마 \(value - 3)" : "바지 \(value + 1)") : value == 0 ? "기본" : "\(b.title) \(value)"
                p.options.append(Option(key: key + String(value), title: name,
                                        apply: { [unowned self] in values[index] = value; if key == "rb" { ribbon = 1 } },
                                        worn: { [unowned self] in values[index] == value && (key != "rb" || ribbon != 0) }))
            }
            return p
        }
        switch group {
        case "character": return [slot("hair"), base("hc"), slot("top"), base("tc"), base("bt"), base("sl"), slot("hat"), slot("glasses"), slot("dye"), slot("head"), slot("ear"), slot("neck"), slot("badge"), base("rb")]
        case "desk": return [slot("desk"), slot("lamp"), slot("prop"), base("bg")]
        default: return [slot("theme"), slot("clock"), slot("wall"), slot("window"), slot("floor"), slot("hangingPlant"), slot("lights")]
        }
    }

    /// Everything worn now that isn't owned yet, as LookShop keys.
    private func unowned() -> [String] {
        let have = LookShop.owned(); var out: [String] = []
        for k in LookShop.worn(custom, read()) where LookShop.price(k) > 0 && !have.contains(k) && !out.contains(k) { out.append(k) }
        return out
    }

    private func rebuild() {
        body.subviews.forEach { $0.removeFromSuperview() }
        var y: CGFloat = 8
        func toggle(_ title: String, _ index: Int, _ labels: [String], at x: CGFloat, width w: CGFloat) {
            let l = NSTextField(labelWithString: title); l.frame = NSRect(x: x, y: y + 4, width: 60, height: 20); body.addSubview(l)
            let t: NSSegmentedControl
            if index == 7 {
                let images = [0xFFF4EC, 0xFFE0C8, 0xD2A17C, 0x83523E].map { color in NSImage(size: NSSize(width: 28, height: 16), flipped: true) { rect in Sprites.color(color).setFill(); rect.fill(); return true } }
                t = NSSegmentedControl(images: images, trackingMode: .selectOne, target: self, action: #selector(toggleChanged(_:))); t.selectedSegment = [1, 0, 2, 3].firstIndex(of: values[index]) ?? 0
            } else { t = NSSegmentedControl(labels: labels, trackingMode: .selectOne, target: self, action: #selector(toggleChanged(_:))); t.selectedSegment = values[index] }
            t.tag = index; t.frame = NSRect(x: x + 60, y: y, width: w, height: 28); body.addSubview(t)
        }
        if group == "character" {
            toggle("캐릭터", 13, ["남자", "여자"], at: 16, width: 110); toggle("쓰는 손", 10, ["오른손", "왼손"], at: 200, width: 120); y += 34
            toggle("피부색", 7, [], at: 16, width: 170); y += 36
        }
        let all = parts(); part = min(part, all.count - 1)
        var x: CGFloat = 16
        for (i, p) in all.enumerated() {
            let n = i
            let chip = ClosureButton(p.title) { [weak self] in self?.part = n; self?.rebuild() }
            chip.bezelStyle = .recessed; chip.state = i == part ? .on : .off; chip.setButtonType(.pushOnPushOff); chip.state = i == part ? .on : .off
            chip.font = i == part ? .boldSystemFont(ofSize: 12) : .systemFont(ofSize: 12)
            if x + chip.frame.width > width - 16 { x = 16; y += 28 }
            chip.frame.origin = NSPoint(x: x, y: y); body.addSubview(chip); x += chip.frame.width + 6
        }
        y += 34
        let have = LookShop.owned()
        let cellSize = NSSize(width: 100, height: 120); let columns = Int((width - 24) / (cellSize.width + 8))
        for (i, o) in all[part].options.enumerated() {
            let price = o.key.map(LookShop.price) ?? 0, owned = price == 0 || have.contains(o.key!)
            let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % columns) * (cellSize.width + 8), y: y + CGFloat(i / columns) * (cellSize.height + 8), width: cellSize.width, height: cellSize.height))
            cell.caption = o.title; cell.image = thumb(o); cell.worn = o.worn()
            cell.note = cell.worn ? (owned ? "✓ 착용 중" : "입어 보는 중") : owned ? (price == 0 ? "무료" : "보유") : AnimalShop.star + price.formatted()
            cell.trying = cell.worn && !owned
            let choice = o
            cell.run = { [weak self] in guard let self else { return }; choice.apply(); if values[13] == 0 && values[4] >= 4 { values[4] = 0 }; rebuild() }
            body.addSubview(cell)
        }
        y += CGFloat((all[part].options.count + columns - 1) / columns) * (cellSize.height + 8)
        body.frame = NSRect(x: 0, y: 0, width: width - 16, height: max(y + 8, scroll.frame.height))
        drawPreview()
        let cost = unowned().reduce(0) { $0 + LookShop.price($1) }, balance = AnimalShop.balance(minutes)
        applyButton.title = cost == 0 ? "적용" : "\(AnimalShop.star)\(cost.formatted())에 사서 입히기"
        applyButton.isEnabled = cost <= balance; applyButton.keyEquivalent = cost <= balance ? "\r" : ""
        status.stringValue = cost > balance ? "별이 \(AnimalShop.star)\((cost - balance).formatted()) 모자라요 (내 별 \(AnimalShop.star)\(balance.formatted()))" : "내 별 \(AnimalShop.star)\(balance.formatted())"
        status.textColor = cost > balance ? Sprites.color(0xC03A3A) : Planner.ink
    }
    @objc private func toggleChanged(_ sender: NSSegmentedControl) { values[sender.tag] = sender.tag == 7 ? [1, 0, 2, 3][sender.selectedSegment] : sender.selectedSegment; if values[13] == 0 && values[4] >= 4 { values[4] = 0 }; rebuild() }
    private func read() -> Look { let extra = "0" + String(values[7]) + "0" + String(values[9]) + String(values[10]) + "0" + String(values[12]) + String(ribbon); return custom.legacyLook(Look(girl: values[13] == 1, values[0], values[1], values[2], values[3], values[4], values[5]).withExtras(extra)) }

    /// One desk with its sitter (columns 0..59, rows 0..40 of the drawing, a tall hat included), or the room.
    private func scene(_ size: NSSize, scale: CGFloat, left: CGFloat = 0, room: Bool) -> NSImage {
        let look = read(), c = custom.copy()
        return NSImage(size: size, flipped: true) { rect in
            Sprites.color(0xF6EEDF).setFill(); rect.fill()
            if room { c.drawRoom(look, rect.insetBy(dx: 2, dy: 2), Date()); return true }
            let x = left == 0 ? ((size.width - 60 * scale) / 2).rounded(.down) : left, y = ((size.height - 41 * scale) / 2).rounded(.down)
            if c.on("lamp") { Sprites.drawLampGlow(left: x, top: y, scale: scale, lamp: c.value("lamp")) }
            Sprites.draw(.writeA, look, left: x, top: y, scale: scale, decor: Sprites.Decor(seed: 7, lit: true))
            if c.on("lamp") { Sprites.drawLampPool(left: x, top: y, scale: scale) }
            return true
        }
    }
    private func drawPreview() {
        let size = preview.frame.size
        preview.image = scene(size, scale: max(2, min(((size.width - 16) / 60).rounded(.down), ((size.height - 8) / 41).rounded(.down))), room: group == "classroom")
    }
    /// The choice tried on in a small picture: the character's head and body, the desk, or the room.
    private func thumb(_ o: Option) -> NSImage {
        let keep = (custom.copy(), values, ribbon)
        o.apply(); if values[13] == 0 && values[4] >= 4 { values[4] = 0 }
        let image = group == "classroom" ? scene(NSSize(width: 96, height: 64), scale: 1, room: true)
            : group == "character" ? scene(NSSize(width: 36, height: 41), scale: 1, left: -16, room: false) : scene(NSSize(width: 60, height: 41), scale: 1, room: false)
        (custom, values, ribbon) = keep
        return image
    }
    private func apply() {
        if !LookShop.buy(unowned(), minutes: minutes) { rebuild(); return }
        selected = read(); applied = true; NSApp.stopModal()
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    // Self-test hooks.
    var testCells: [LookCell] { body.subviews.compactMap { $0 as? LookCell } }
    var testApply: ClosureButton { applyButton }
    var testStatus: String { status.stringValue }
    var testSelected: Look { selected }
    func testGroup(_ g: String, part p: Int = 0) { group = g; part = p; rebuild() }
    func testPartTitles() -> [String] { parts().map(\.title) }
    func testReset() { custom = original.copy(); values = originalValues; ribbon = originalRibbon; rebuild() }
    func testApplyNow() { apply() }
    static func choose(_ look: Look, minutes: Int = 0) -> Look? { let window = AppearanceWindow(look, minutes: minutes); NSApp.activate(ignoringOtherApps: true); NSApp.runModal(for: window); window.orderOut(nil); return window.applied ? window.selected : nil }
}
