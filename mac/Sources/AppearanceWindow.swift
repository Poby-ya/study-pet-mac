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
        PixelTheme.card(bounds,picked:worn,trying:trying)
        if let image {
            let box = NSRect(x: 6, y: 6, width: bounds.width - 12, height: bounds.height - 48)
            let fit = min(box.width / image.size.width, box.height / image.size.height)
            let k = fit < 1 ? fit : fit.rounded(.down) // whole pixels stay crisp
            let w = image.size.width * k, h = image.size.height * k
            NSGraphicsContext.current?.imageInterpolation = .none
            image.draw(in: NSRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h))
        }
        let center = NSMutableParagraphStyle(); center.alignment = .center; center.lineBreakMode = .byTruncatingTail
        (caption as NSString).draw(in: NSRect(x: 4, y: bounds.height - 42, width: bounds.width - 8, height: 18), withAttributes: [.font: PixelTheme.smallFont(), .foregroundColor: Planner.ink, .paragraphStyle: center])
        let noteColor = trying ? pink : worn ? PetText.board : note.hasPrefix(AnimalShop.star) ? Sprites.color(0xB07A10) : Sprites.color(0x8A8076)
        (note as NSString).draw(in: NSRect(x: 4, y: bounds.height - 24, width: bounds.width - 8, height: 18), withAttributes: [.font: PixelTheme.smallFont(), .foregroundColor: noteColor, .paragraphStyle: center])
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
    private let originallyWorn: Set<String>
    private let classroom: PetWindow
    private let minutes: Int
    private var group = "character", part = 0, detail = "hair"
    private var tabs: [(String, ClosureButton)] = []
    private var ownedOnly = false
    private let preview = NSImageView()
    private let pinned = AppearanceContent()
    private let body = AppearanceContent()
    private let scroll = NSScrollView()
    private let status = NSTextField(labelWithString: "")
    private var applyButton: ClosureButton!
    private let width: CGFloat = 560

    init(_ look: Look, classroom: PetWindow, minutes: Int = 0) {
        self.classroom = classroom
        values = [look.hair, look.hairColor, look.top, look.topColor, look.bottom, look.ribbon, 0, look.skin, 0, look.sleeve, look.leftHanded ? 1 : 0, 0, look.bag, look.girl ? 1 : 0]
        originalValues = values
        custom = (look.customization ?? Customization.legacy(look)).copy(); original = custom.copy()
        originallyWorn = Set(LookShop.worn(custom,look)); selected = look; ribbon = look.additions & 1; originalRibbon = ribbon; self.minutes = minutes
        LookShop.grant(custom, look) // what is worn now stays free
        let height = min(780, (NSScreen.main?.visibleFrame.height ?? 800) - 50)
        super.init(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "꾸미기"; isReleasedWhenClosed = false; delegate = self; backgroundColor = Planner.paper
        let root = AppearanceContent(frame: NSRect(x: 0, y: 0, width: width, height: height)); contentView = root
        let bar = PixelWoodBar(frame:NSRect(x:0,y:0,width:width,height:46))
        root.addSubview(bar)
        var tabX: CGFloat = 12
        for (key,label) in [("character","캐릭터"),("desk","책상"),("classroom","교실")] {
            let tab = ClosureButton(label) { [weak self] in
                guard let self else { return }
                self.group = key; self.part = 0; self.detail = "hair"; self.rebuild()
                self.scroll.contentView.scroll(to:.zero)
            }
            tab.frame.origin = NSPoint(x:tabX,y:9); tabX += tab.frame.width + 6
            bar.addSubview(tab); tabs.append((key,tab))
        }
        preview.frame = NSRect(x: 0, y: 48, width: width, height: 230); preview.imageScaling = .scaleNone
        preview.wantsLayer = true; preview.layer?.backgroundColor = Sprites.color(0xF6EEDF).cgColor; root.addSubview(preview)
        scroll.frame = NSRect(x: 0, y: 282, width: width, height: height - 282 - 76); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.documentView = body; root.addSubview(scroll); root.addSubview(pinned)
        let cancel = ClosureButton("취소") { NSApp.stopModal() }; cancel.keyEquivalent = "\u{1b}"
        let reset = ClosureButton("원래 옷으로") { [weak self] in
            guard let self else { return }
            custom = original.copy(); values = originalValues; ribbon = originalRibbon; rebuild()
        }
        applyButton = ClosureButton("적용") { [weak self] in self?.apply() }
        applyButton.frame.size.width = 158
        var x = width - 16
        for b in [cancel, applyButton!, reset] { b.frame.size.width += 12; x -= b.frame.width; b.frame.origin = NSPoint(x: x, y: height - 42); x -= 6; root.addSubview(b) }
        status.frame = NSRect(x: 16, y: height - 66, width: width - 32, height: 20); status.lineBreakMode = .byTruncatingTail; root.addSubview(status)
        rebuild(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    private func parts() -> [(title: String, sections: [Part])] {
        func slot(_ key: String) -> Part {
            let s = Customization.categories.first { $0.key == key }!
            var p = Part(title: s.title, options: [])
            if s.optional { p.options.append(Option(key: nil, title: key == "cup" ? "기본 음료" : "없음", apply: { [unowned self] in custom.slots[key]!.enabled = false }, worn: { [unowned self] in !custom.on(key) })) }
            for value in s.values.dropFirst(s.optional ? 1 : 0) {
                let name = s.art.first { ($0["id"] as? Int) == value }?["title"] as? String ?? Customization.baseTitle(key,value,girl:values[13] == 1)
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
                let name = key == "tc" || key == "hc" ? Customization.baseTitle(key,value,girl:false) : key == "bt" ? (value >= 4 ? "치마 \(value - 3)" : "바지 \(value + 1)") : value == 0 ? "기본" : "\(b.title) \(value)"
                p.options.append(Option(key: key + String(value), title: name,
                                        apply: { [unowned self] in values[index] = value; if key == "tc" { custom.slots["fabric"]!.enabled = true; custom.slots["fabric"]!.value = 0 }; if key == "rb" { ribbon = 1 } },
                                        worn: { [unowned self] in values[index] == value && (key != "tc" || custom.on("fabric") && custom.value("fabric") == 0 || !custom.on("fabric") && custom.topTint == nil) && (key != "rb" || ribbon != 0) }))
            }
            if key == "tc" {
                if custom.worn("top")?["tint"] != nil { p.options.insert(Option(key:nil,title:"옷 고유색",apply:{ [unowned self] in custom.slots["fabric"]!.enabled = false },worn:{ [unowned self] in !custom.on("fabric") && custom.topTint != nil }),at:0) }
                p.options.append(contentsOf:slot("fabric").options.dropFirst())
            }
            return p
        }
        switch group {
        case "character": return [("머리",[slot("hair"),base("hc"),slot("dye")]),("옷",[slot("top"),base("bt"),base("sl")]),("상의 색",[base("tc")]),
                                  ("모자",[slot("hat")]),("장식",[slot("glasses"),slot("head"),base("rb"),slot("ear"),slot("neck"),slot("badge")]),
                                  ("표시",[slot("aura"),slot("bubble"),slot("plate")])]
        case "desk": return [("책상",[slot("desk")]),("조명",[slot("lamp")]),("음료",[slot("cup")]),("소품",[slot("prop"),slot("pen")]),("가방",[slot("bagShape"),base("bg")])]
        default: return [("교실",[slot("theme"),slot("floor")]),("벽",[slot("wallLeft"),slot("wall"),slot("clock"),slot("board")]),("창가",[slot("window"),slot("hangingPlant"),slot("lights")])]
        }
    }

    /// Everything worn now that isn't owned yet, as LookShop keys.
    private func unowned() -> [String] {
        let have = LookShop.owned(); var out: [String] = []
        for k in LookShop.worn(custom, read()) where LookShop.price(k) > 0 && !have.contains(k) && !out.contains(k) { out.append(k) }
        return out
    }

    private func rebuild(preserveScroll: Bool = false) {
        for (key, tab) in tabs { tab.state = key == group ? .on : .off; tab.needsDisplay = true }
        let oldOffset = preserveScroll ? scroll.contentView.bounds.minY : 0
        pinned.subviews.forEach { $0.removeFromSuperview() }
        body.subviews.forEach { $0.removeFromSuperview() }
        var y: CGFloat = 8
        func toggle(_ title: String, _ index: Int, _ labels: [String], at x: CGFloat, width w: CGFloat) {
            let l = NSTextField(labelWithString: title); l.font = PixelTheme.smallFont(12); l.frame = NSRect(x: x, y: y + 4, width: 60, height: 20); pinned.addSubview(l)
            let t: NSSegmentedControl
            if index == 7 {
                let images = [0xFFF4EC, 0xFFE0C8, 0xD2A17C, 0x83523E].map { color in NSImage(size: NSSize(width: 28, height: 16), flipped: true) { rect in Sprites.color(color).setFill(); rect.fill(); return true } }
                t = NSSegmentedControl(images: images, trackingMode: .selectOne, target: self, action: #selector(toggleChanged(_:))); t.selectedSegment = [1, 0, 2, 3].firstIndex(of: values[index]) ?? 0
            } else { t = NSSegmentedControl(labels: labels, trackingMode: .selectOne, target: self, action: #selector(toggleChanged(_:))); t.selectedSegment = values[index] }
            t.tag = index; t.frame = NSRect(x: x + 60, y: y, width: w, height: 28); pinned.addSubview(t)
        }
        if group == "character" {
            let owned = ClosureButton("보유만 보기",checkbox:true,on:ownedOnly) { [weak self] in self?.ownedOnly.toggle(); self?.rebuild() }
            owned.frame.origin = NSPoint(x: 274,y:y+34)
            pinned.addSubview(owned)
            toggle("캐릭터", 13, ["남자", "여자"], at: 16, width: 110); toggle("쓰는 손", 10, ["오른손", "왼손"], at: 200, width: 120); y += 34
            toggle("피부색", 7, [], at: 16, width: 170); y += 36
        }
        let all = parts(); part = min(part, all.count - 1)
        var x: CGFloat = 16
        for (i, p) in all.enumerated() {
            let n = i
            let firstKey = p.sections.first?.options.last?.key ?? ""
            let chip = ClosureButton(p.title) { [weak self] in
                self?.part = n; self?.detail = String(firstKey.prefix { !$0.isNumber }); self?.rebuild()
            }
            chip.bezelStyle = .recessed; chip.state = i == part ? .on : .off; chip.setButtonType(.pushOnPushOff); chip.state = i == part ? .on : .off
            chip.font = PixelTheme.font()
            if x + chip.frame.width > width - 16 { x = 16; y += 28 }
            chip.frame.origin = NSPoint(x: x, y: y); pinned.addSubview(chip); x += chip.frame.width + 6
        }
        y += 34
        let top = preview.frame.maxY + 4
        pinned.frame = NSRect(x:0,y:top,width:width,height:y)
        scroll.frame = NSRect(x:0,y:pinned.frame.maxY,width:width,height:max(1,status.frame.minY-pinned.frame.maxY-5))
        y = 8
        let have = LookShop.owned()
        let sections = all[part].sections
        let captionWidth = sections.flatMap { $0.options }.map {
            ceil(($0.title as NSString).size(withAttributes: [.font: PixelTheme.smallFont()]).width)
        }.max() ?? 0
        let cellSize = NSSize(width: max(100, captionWidth + 16), height: 120)
        let columns = max(1, Int((width - 24) / (cellSize.width + 8)))
        for section in sections {
            if sections.count > 1 {
                let heading = NSTextField(labelWithString: section.title)
                heading.font = PixelTheme.font(13); heading.textColor = PetWindow.ink
                heading.frame = NSRect(x:16,y:y+3,width:width-32,height:20); body.addSubview(heading); y += 26
            }
            let options = section.options.filter { option in
                guard group == "character", ownedOnly, let key = option.key else { return true }
                return LookShop.price(key) == 0 || have.contains(key)
            }
            for (i, o) in options.enumerated() {
                let price = o.key.map(LookShop.price) ?? 0, owned = price == 0 || have.contains(o.key!)
                let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % columns) * (cellSize.width + 8), y: y + CGFloat(i / columns) * (cellSize.height + 8), width: cellSize.width, height: cellSize.height))
                cell.caption = o.title; cell.image = thumb(o, sectionKey:section.options.last?.key); cell.worn = o.worn()
                cell.note = cell.worn ? (owned ? "✓ 착용 중" : "입어 보는 중") : owned ? (price == 0 ? "무료" : "보유") : AnimalShop.star + price.formatted()
                if let key = o.key {
                    if cell.worn && !originallyWorn.contains(key) { cell.note = owned ? "✓ 선택함" : "입어 보는 중" }
                    else if !cell.worn && originallyWorn.contains(key) { cell.note = "원래 착용" }
                }
                cell.trying = cell.worn && !owned
                let choice = o, detailKey = o.key ?? section.options.last?.key ?? ""
                cell.run = { [weak self] in guard let self else { return }; detail = String(detailKey.prefix { !$0.isNumber }); choice.apply(); if values[13] == 0 && values[4] >= 4 { values[4] = 0 }; rebuild(preserveScroll:true) }
                body.addSubview(cell)
            }
            y += CGFloat((options.count + columns - 1) / columns) * (cellSize.height + 8)
        }
        body.frame = NSRect(x: 0, y: 0, width: width - 16, height: max(y + 8, scroll.frame.height))
        scroll.contentView.scroll(to:NSPoint(x:0,y:min(oldOffset,max(0,body.frame.height-scroll.contentSize.height))))
        scroll.reflectScrolledClipView(scroll.contentView)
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
    private func scene(_ size: NSSize, scale: CGFloat, left: CGFloat = 0, room: Bool, seated: Bool = false) -> NSImage {
        let c = custom.copy(), laptop = Settings.get("laptop") == "1"
        let look = c.legacyLook(read()), classroom = self.classroom
        return NSImage(size: size, flipped: true) { rect in
            Sprites.color(0xF6EEDF).setFill(); rect.fill()
            if room { classroom.drawClassroomPreview(look, in: NSRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3)); return true }
            let x = left == 0 ? ((size.width - 60 * scale) / 2).rounded(.down) : left, y = ((size.height - 41 * scale) / 2).rounded(.down)
            if c.on("lamp") { Sprites.drawLampGlow(left: x, top: y, scale: scale, lamp: c.value("lamp")) }
            if seated { Sprites.draw(.writeA,look,left:x,top:y,scale:scale,decor:Sprites.Decor(drink:.mug,laptop:laptop,seed:7,lit:true)) }
            else { Sprites.draw(layers:Sprites.displayDesk(look,laptop:laptop),look,left:x,top:y,scale:scale) }
            if c.on("lamp") { Sprites.drawLampPool(left: x, top: y, scale: scale) }
            return true
        }
    }
    private func drawPreview() {
        let size = preview.frame.size
        if group == "character" {
            let slot = detail
            let half = floor(size.width/2), mid = floor(size.height/2), label: CGFloat = 20
            let body = NSRect(x:2,y:2,width:half-4,height:size.height-label-4)
            let face = NSRect(x:half+2,y:2,width:size.width-half-4,height:mid-label-4)
            let seat = NSRect(x:half+2,y:mid+2,width:face.width,height:size.height-mid-label-4)
            let full = portrait(body.size,slot:"")
            let displayStyle = ["plate","bubble"].contains(slot)
            let head = displayStyle ? displaySample(face.size,slot:slot) : portrait(face.size,slot:slot,faceOnly:true)
            let seated = scene(seat.size,scale:max(1,floor(min(seat.width/60,seat.height/41))),room:false,seated:true)
            preview.image = NSImage(size:size,flipped:true) { rect in
                Sprites.color(0xF6EEDF).setFill(); rect.fill()
                full.draw(in:body); head.draw(in:face); seated.draw(in:seat)
                Sprites.color(0xD6BFA0).setFill(); NSRect(x:half,y:6,width:1,height:size.height-12).fill()
                NSRect(x:half+6,y:mid,width:half-12,height:1).fill()
                let center = NSMutableParagraphStyle(); center.alignment = .center
                let style: [NSAttributedString.Key:Any] = [.font:PixelTheme.font(),.foregroundColor:Planner.ink,.paragraphStyle:center]
                let detailTitle = slot == "plate" ? "명패" : slot == "bubble" ? "말풍선" : "얼굴 확대"
                for (text,x,y) in [("착용 모습",CGFloat(0),size.height-label),(detailTitle,half,mid-label),("앉은 모습",half,size.height-label)] {
                    (text as NSString).draw(in:NSRect(x:x,y:y,width:half,height:label),withAttributes:style)
                }
                return true
            }; return
        }
        preview.image = scene(size, scale: max(2, min(((size.width - 16) / 60).rounded(.down), ((size.height - 8) / 41).rounded(.down))), room: group == "classroom")
    }
    /// The choice tried on in a small picture: the character's head and body, the desk, or the room.
    private func portrait(_ size: NSSize, slot: String, faceOnly: Bool = false) -> NSImage {
        let c = custom.copy()
        if ["hair","hc","dye"].contains(slot) { c.slots["hat"]?.enabled = false }
        let shoulders = faceOnly && ["neck","top","tc","fabric","badge","sl"].contains(slot)
        if faceOnly && !shoulders { c.slots["neck"]?.enabled = false; c.slots["badge"]?.enabled = false }
        let look = c.legacyLook(read()), head = ["hair","dye","hc","hat","glasses","head","ear","rb"].contains(slot)
        var crop = faceOnly ? NSRect(x:16,y:-5,width:30,height:24) : slot.isEmpty ? NSRect(x: 13,y: -7,width: 36,height: 55) : head ? NSRect(x: 18,y: -7,width: 28,height: 26)
            : slot == "bt" ? NSRect(x: 19,y: 29,width: 23,height: 18) : NSRect(x: 17,y: 13,width: 27,height: 18)
        var layers = Sprites.fittingPose(look,faceOnly:faceOnly && !shoulders)
        if shoulders { layers = layers.filter{$0.y<24}.map{Sprites.Layer(Array($0.grid.prefix(24-$0.y)),$0.x,$0.y)} }
        if faceOnly || slot.isEmpty {
            var bounds = CGRect.null
            for layer in layers {
                for (row,line) in layer.grid.enumerated() {
                    let bytes = Array(line.utf8)
                    guard let a = bytes.firstIndex(where:{$0 != 46}), let b = bytes.lastIndex(where:{$0 != 46}) else { continue }
                    bounds = bounds.union(CGRect(x:layer.x+a,y:layer.y+row,width:b-a+1,height:1))
                }
            }
            if !bounds.isNull { crop=bounds.insetBy(dx:-2,dy:-2) }
        }
        let k = max(1, min(size.width / crop.width, size.height / crop.height).rounded(.down))
        return NSImage(size: size, flipped: true) { rect in
            Sprites.color(0xF6EEDF).setFill(); rect.fill()
            Sprites.draw(layers: layers, look,
                         left: (size.width/2 - crop.midX*k).rounded(.down), top: (size.height/2 - crop.midY*k).rounded(.down), scale: k)
            return true
        }
    }
    private func displaySample(_ size: NSSize, slot: String) -> NSImage {
        let look = custom.copy().legacyLook(read())
        return NSImage(size:size,flipped:true) { rect in
            Sprites.color(0xF6EEDF).setFill(); rect.fill()
            PetWindow.drawDisplayStyle(slot,look:look,in:rect)
            return true
        }
    }

    private func thumb(_ o: Option, sectionKey: String?) -> NSImage {
        let keep = (custom.copy(), values, ribbon)
        o.apply(); if values[13] == 0 && values[4] >= 4 { values[4] = 0 }
        defer { (custom, values, ribbon) = keep }
        let slot = String((o.key ?? sectionKey ?? "").prefix { !$0.isNumber })
        if slot == "plate" || slot == "bubble" { return displaySample(NSSize(width:96,height:64),slot:slot) }
        let look = read()
        let art: [String]? = slot == "cup" ? Sprites.drinkArt(look,.mug) : custom.worn(slot).map(Customization.grid)
        if slot != "theme", group == "classroom" || group == "desk" || slot == "aura", let grid = art {
            let cell = max(1, floor(min(90 / CGFloat(grid[0].count),58 / CGFloat(grid.count))))
            let image = NSImage(size: NSSize(width: 96, height: 64), flipped: true) { rect in
                Sprites.color(0xF6EEDF).setFill(); rect.fill()
                Sprites.draw(layers: [Sprites.Layer(grid, 0, 0)], look, left: ((96 - CGFloat(grid[0].count) * cell) / 2).rounded(.down), top: ((64 - CGFloat(grid.count) * cell) / 2).rounded(.down), scale: cell)
                return true
            }
            return image
        }
        let image = group == "classroom" ? scene(NSSize(width: 96, height: 64), scale: 1, room: true)
            : group == "character" ? portrait(NSSize(width: 90, height: 64), slot: slot) : scene(NSSize(width: 60, height: 41), scale: 1, room: false)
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
    func testPartTitles() -> [String] { parts().map { $0.title } }
    func testReset() { custom = original.copy(); values = originalValues; ribbon = originalRibbon; rebuild() }
    func testApplyNow() { apply() }
    static func choose(_ classroom: PetWindow, minutes: Int = 0) -> Look? { let window = AppearanceWindow(classroom.look, classroom: classroom, minutes: minutes); NSApp.activate(ignoringOtherApps: true); NSApp.runModal(for: window); window.orderOut(nil); return window.applied ? window.selected : nil }
}
