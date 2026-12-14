import AppKit

/// The character's looks, picked one by one and bought with the pet's stars (user, 2026-12-09); see Windows
/// AppearanceWindow: a big preview, the part's choices (✓ worn, 보유 owned, ★price), and a bar that buys and applies.
/// One choice: its picture, its name, and ✓ worn / 보유 / ★price; tried on but not owned has a pink dashed edge.
final class LookCell: NSView {
    /// The picture's room above the name.
    static let picture = NSSize(width: 88, height: 56)
    var image: NSImage?; var caption = "", note = ""; var worn = false, trying = false
    var run: () -> Void = {}
    private var hovered = false
    private var tracking: NSTrackingArea?
    override var isFlipped: Bool { true }
    override func mouseDown(with event: NSEvent) { run() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.petCard(bounds, picked: worn, trying: trying, hovered: hovered)
        if let image {
            NSGraphicsContext.current?.imageInterpolation = .none
            image.draw(in: NSRect(x: ((bounds.width - image.size.width) / 2).rounded(.down), y: 7, width: image.size.width, height: image.size.height))
        }
        // The same two lines as the pet room's cards: the name, then ✓ / 보유 / the price with its star.
        let font = PixelTheme.font()
        drawLine(PixelTheme.shorten(caption, font, bounds.width - 8), font: font, color: PixelTheme.ink, in: NSRect(x: 3, y: bounds.height - 44, width: bounds.width - 6, height: 18))
        let color = trying ? Sprites.color(0xD14A72) : worn ? PetText.board : note.hasPrefix(AnimalShop.star) ? Sprites.color(0x825518) : Sprites.color(0x756859)
        let words = PetText.starred(note, font: font, color: color), size = words.size()
        words.draw(at: NSPoint(x: ((bounds.width - size.width) / 2).rounded(), y: (bounds.height - 15 - size.height / 2).rounded()))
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
    private let filter = PixelPopUp(), theme = PixelPopUp(), search = NSSearchField()
    private var cartButton: ClosureButton!, rentButton: ClosureButton!, wallet: ClosureButton!
    private var drawer = "", display = 0, closet = 0, query = "", lastView: Int?
    private var friend: Look?
    private var wishes = Set(Settings.get("wishes").split(separator:",").map(String.init))
    private var views = Wardrobe.views
    private static let collections: [String:Int] = {
        var result = [String:Int]()
        for category in Customization.categories {
            for item in category.art {
                if let id = item["id"] as? Int, let number = item["collection"] as? Int {
                    result[category.key + String(id)] = number
                }
            }
        }
        return result
    }()
    private let preview = NSImageView()
    private let pinned = FlippedView()
    private let body = FlippedView()
    private let scroll = NSScrollView()
    private let status = PixelTheme.label("", wraps: true)
    private var applyButton: ClosureButton!
    private let width: CGFloat = 728

    init(_ look: Look, classroom: PetWindow, minutes: Int = 0, friend: Look? = nil) {
        self.friend = friend; if friend != nil { drawer = "friend" }
        self.classroom = classroom
        values = [look.hair, look.hairColor, look.top, look.topColor, look.bottom, look.ribbon, 0, look.skin, 0, look.sleeve, look.leftHanded ? 1 : 0, 0, look.bag, look.girl ? 1 : 0]
        originalValues = values
        custom = (look.customization ?? Customization.legacy(look)).copy(); original = custom.copy()
        originallyWorn = Set(LookShop.worn(custom,look)); selected = look; ribbon = look.additions & 1; originalRibbon = ribbon; self.minutes = minutes
        LookShop.grant(custom, look) // what is worn now stays free
        let height = min(780, (NSScreen.main?.visibleFrame.height ?? 800) - 50)
        super.init(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "캐릭터 꾸미기 · 공부 친구"; isReleasedWhenClosed = false; delegate = self; dressPixel()
        let root = PixelPage(frame: NSRect(x: 0, y: 0, width: width, height: height)); contentView = root
        let bar = PixelWoodBar(frame:NSRect(x:0,y:0,width:width,height:48))
        root.addSubview(bar)
        var tabX: CGFloat = 12
        for (key,label) in [("character","캐릭터"),("desk","책상"),("classroom","교실"),("closet","내 옷장")] {
            let tab = ClosureButton(label, kind: .tab) { [weak self] in
                guard let self else { return }
                self.group = key; self.part = 0; self.detail = "hair"; self.clearFilters(); self.rebuild()
                self.scroll.contentView.scroll(to:.zero)
            }
            tab.frame.origin = NSPoint(x:tabX,y:10); tabX += tab.frame.width + 6
            bar.addSubview(tab); tabs.append((key,tab))
        }
        wallet = ClosureButton("") { AppController.showLedger() }
        wallet.frame = NSRect(x:width-162,y:8,width:152,height:32); bar.addSubview(wallet)
        if friend != nil {
            let button = ClosureButton("친구 착장",kind:.chip) { [weak self] in
                self?.clearFilters(); self?.drawer = "friend"; self?.rebuild()
            }
            button.frame.origin = NSPoint(x:tabX+8,y:10); bar.addSubview(button)
        }
        search.placeholderString = "상품 이름 검색"; search.target = self; search.action = #selector(searchSubmitted)
        filter.addItems(withTitles:["전체","보유","미보유","신상품","지금 살 수 있음","찜 목록"])
        filter.target = self; filter.action = #selector(filterChanged)
        theme.addItems(withTitles:["테마 모아보기"] + Extras.themes)
        theme.target = self; theme.action = #selector(filterChanged)
        preview.frame = NSRect(x: 0, y: 48, width: width, height: max(132,min(190,height/4))); preview.imageScaling = .scaleNone
        preview.wantsLayer = true; preview.layer?.backgroundColor = Sprites.color(0xF6EEDF).cgColor; root.addSubview(preview)
        scroll.frame = NSRect(x: 0, y: 282, width: width, height: height - 282 - 52); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.documentView = body; root.addSubview(scroll); root.addSubview(pinned)
        let footer = NSBox(frame: NSRect(x: 0, y: height - 52, width: width, height: 52)); footer.boxType = .custom; footer.borderWidth = 0; footer.fillColor = Sprites.color(0xFBF4E6); root.addSubview(footer)
        let cancel = ClosureButton("취소") { NSApp.stopModal() }; cancel.keyEquivalent = "\u{1b}"
        let reset = ClosureButton("원래대로") { [weak self] in
            guard let self else { return }
            resetSelection(); rebuild()
        }
        applyButton = ClosureButton("적용") { [weak self] in self?.apply() }
        applyButton.frame.size.width = 176 // room for ★12,300에 사서 적용
        cartButton = ClosureButton("장바구니") { [weak self] in
            guard let self else { return }
            drawer = drawer == "cart" ? "" : "cart"; rebuild()
        }
        cartButton.frame.size.width = 116
        rentButton = ClosureButton("대여") { [weak self] in self?.rent() }
        var x = width - 12
        for b in [cancel, applyButton!, rentButton!, cartButton!, reset] { x -= b.frame.width; b.frame.origin = NSPoint(x: x, y: height - 42); x -= 8; root.addSubview(b) }
        status.frame = NSRect(x: 16, y: height - 46, width: x - 16, height: 38); root.addSubview(status)
        rebuild(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    private func parts() -> [(title: String, sections: [Part])] {
        func slot(_ key: String) -> Part {
            let s = Customization.categories.first { $0.key == key }!
            var p = Part(title: s.title, options: [])
            if s.optional { p.options.append(Option(key: nil, title: ["cup": "기본 음료", "bagShape": "기본 가방", "bottomDye": "원래 색", "shoes": "기본 신발"][key] ?? "없음", apply: { [unowned self] in custom.slots[key]!.enabled = false }, worn: { [unowned self] in !custom.on(key) })) }
            for value in s.values.dropFirst(s.optional ? 1 : 0) {
                if key == "hair" && value < Look.hairStyles {
                    for style in 0...1 {
                        let name = Customization.baseTitle(key,value,girl:style == 1)
                        let twin = name == Customization.baseTitle(key,value,girl:style == 0) && style == 1
                        p.options.append(Option(key:"hair\(value)",title:name+(twin ? " · 긴 머리" : ""),
                            apply:{ [unowned self] in values[13] = style; custom.slots["hair"]!.value = value },
                            worn:{ [unowned self] in values[13] == style && custom.value("hair") == value }))
                    }
                    continue
                }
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
            let count = b.count
            var p = Part(title: b.title, options: [])
            if key == "rb" { p.options.append(Option(key: nil, title: "없음", apply: { [unowned self] in ribbon = 0 }, worn: { [unowned self] in ribbon == 0 })) }
            for value in 0..<count {
                let name = key == "tc" || key == "hc" ? Customization.baseTitle(key,value,girl:false) : key == "bt" ? (value >= 4 ? "치마 \(value - 3)" : "바지 \(value + 1)") : value == 0 ? "기본" : "\(b.title) \(value)"
                p.options.append(Option(key: key + String(value), title: name,
                                        apply: { [unowned self] in values[index] = value; if key == "tc" { custom.slots["fabric"]!.enabled = true; custom.slots["fabric"]!.value = 0 }; if key == "rb" { ribbon = 1 }; if key == "bt" { custom.slots["bottom"]!.enabled = false } },
                                        worn: { [unowned self] in values[index] == value && (key != "bt" || !custom.on("bottom")) && (key != "tc" || custom.on("fabric") && custom.value("fabric") == 0 || !custom.on("fabric") && custom.topTint == nil) && (key != "rb" || ribbon != 0) }))
            }
            if key == "bt" { p.options.append(contentsOf: slot("bottom").options.dropFirst()) } // trousers and skirts anyone may wear (2026-12-12)
            if key == "tc" {
                if custom.worn("top")?["tint"] != nil { p.options.insert(Option(key:nil,title:"옷 고유색",apply:{ [unowned self] in custom.slots["fabric"]!.enabled = false },worn:{ [unowned self] in !custom.on("fabric") && custom.topTint != nil }),at:0) }
                p.options.append(contentsOf:slot("fabric").options.dropFirst())
            }
            return p
        }
        func defaults(_ name:String,_ index:Int,_ choices:[String]) -> Part {
            let options = choices.enumerated().map { i,text in
                Option(key:nil,title:text,apply:{ [unowned self] in values[index] = i },worn:{ [unowned self] in values[index] == i })
            }
            return Part(title:name,options:options)
        }
        func scenery() -> Part {
            let options = Extras.views.enumerated().map { i,title in
                Option(key:"view\(i)",title:title,apply:{ [unowned self] in
                    if views.contains(i) { if views.count > 1 { views.remove(i) } } else { views.insert(i) }
                    lastView = views.contains(i) ? i : views.min()
                },worn:{ [unowned self] in views.contains(i) })
            }
            return Part(title:"고른 풍경은 창문을 누를 때마다 바뀌어요.",options:options)
        }
        switch group {
        case "character": return [("머리",[slot("hair"),base("hc"),slot("dye")]),("옷",[base("tc"),slot("top"),base("sl")]),("하의",[slot("bottomDye"),base("bt")]),("겉옷",[slot("outer")]),("신발",[slot("shoes")]),
                                  ("모자",[slot("hat")]),("장식",[slot("glasses"),slot("head"),base("rb"),slot("ear"),slot("neck"),slot("badge")]),
                                  ("표시",[slot("aura"),slot("bubble"),slot("plate")]),("기본",[defaults("피부색",7,["복숭아","우윳빛","구릿빛","밤색"]),defaults("쓰는 손",10,["오른손","왼손"])])]
        case "desk": return [("책상",[slot("desk")]),("조명",[slot("lamp")]),("음료",[slot("cup")]),("소품",[slot("prop"),slot("pen")]),("가방",[slot("bagShape"),base("bg"),slot("charm")])]
        default: return [("교실",[slot("theme"),slot("floor")]),("벽",[slot("wallLeft"),slot("wall"),slot("clock"),slot("board"),slot("corner")]),("창가",[slot("window"),slot("hangingPlant"),slot("lights")]),("창밖",[scenery()])]
        }
    }

    /// Everything worn now that isn't owned yet, as LookShop keys.
    private func unowned() -> [String] {
        let have = LookShop.owned().union(Wardrobe.active); var out: [String] = []
        for k in LookShop.worn(custom, read()) where LookShop.price(k) > 0 && !have.contains(k) && !out.contains(k) { out.append(k) }
        for i in views.sorted() where i >= 11 && !have.contains("view\(i)") { out.append("view\(i)") }
        return out
    }

    private func rebuild(preserveScroll: Bool = false) {
        for (key, tab) in tabs { tab.state = key == group ? .on : .off }
        let oldOffset = preserveScroll ? scroll.contentView.bounds.minY : 0
        pinned.subviews.forEach { $0.removeFromSuperview() }
        body.subviews.forEach { $0.removeFromSuperview() }
        var y: CGFloat = 8
        hand.isHidden = group != "character"; skin.isHidden = hand.isHidden
        hand.selectItem(at:values[10]); skin.selectItem(at:[1,0,2,3].firstIndex(of:values[7]) ?? 0)
        do {
            let owned = ClosureButton("보유만 보기",checkbox:true,on:ownedOnly) { [weak self] in self?.ownedOnly.toggle(); self?.rebuild() }
            owned.setAccessibilityLabel("보유만 보기")
            owned.frame.origin = NSPoint(x:width-owned.frame.width-12,y:y); owned.setAccessibilityHelp("별로 산 것과 무료인 것만 보여요"); pinned.addSubview(owned)
        }
        let all = parts(); part = min(part, all.count - 1)
        var x: CGFloat = 16
        for (i, p) in all.enumerated() {
            let n = i
            let firstKey = p.sections.first?.options.last?.key ?? ""
            let chip = ClosureButton(p.title, kind: .chip) { [weak self] in
                self?.part = n; self?.detail = String(firstKey.prefix { !$0.isNumber }); self?.rebuild()
            }
            chip.state = i == part ? .on : .off
            if x + chip.frame.width > width - 130 { x = 16; y += 32 }
            chip.frame.origin = NSPoint(x: x, y: y); pinned.addSubview(chip); x += chip.frame.width + 4
        }
        y += 34
        let top = preview.frame.maxY + 4
        pinned.frame = NSRect(x:0,y:top,width:width,height:y)
        scroll.frame = NSRect(x:0,y:pinned.frame.maxY,width:width,height:max(1,contentLayoutRect.height-52-pinned.frame.maxY))
        y = 8
        let have = LookShop.owned().union(Wardrobe.active)
        let sections = all[part].sections
        let available = scroll.contentSize.width - 24
        let columns = max(1, Int((available + 8) / 106))
        let cellSize = NSSize(width:floor((available + 8) / CGFloat(columns)) - 8,height:108)
        for section in sections {
            if group == "desk", section.options.last?.key?.hasPrefix("cup") == true {
                let hint = PixelTheme.label("과목을 바꾸면 기본·보유 음료가 랜덤으로 나와요.")
                hint.frame = NSRect(x: 16, y: y + 2, width: width - 32, height: 22)
                body.addSubview(hint); y += 28
            }
            if sections.count > 1 {
                let heading = PixelTheme.label(section.title)
                heading.frame = NSRect(x:16,y:y+3,width:width-32,height:20); body.addSubview(heading); y += 26
            }
            let options = section.options.filter { option in
                guard ownedOnly, let key = option.key else { return true }
                return LookShop.price(key) == 0 || have.contains(key)
            }
            for (i, o) in options.enumerated() {
                let price = o.key.map(LookShop.price) ?? 0, owned = price == 0 || have.contains(o.key!)
                let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % columns) * (cellSize.width + 8), y: y + CGFloat(i / columns) * (cellSize.height + 8), width: cellSize.width, height: cellSize.height))
                cell.caption = o.title; cell.image = thumb(o, sectionKey:section.options.last?.key); cell.worn = o.worn()
                cell.note = cell.worn ? (owned ? "✓ 사용 중" : "미리 보는 중") : owned ? (price == 0 ? "무료" : "보유") : AnimalShop.star + price.formatted()
                if let key = o.key {
                    if cell.worn && !originallyWorn.contains(key) { cell.note = owned ? "✓ 선택함" : "미리 보는 중" }
                    else if !cell.worn && originallyWorn.contains(key) { cell.note = "현재 사용" }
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
        applyButton.title = cost == 0 ? "적용" : "\(AnimalShop.star)\(cost.formatted())에 사서 적용"
        applyButton.isEnabled = cost <= balance; applyButton.keyEquivalent = cost <= balance ? "\r" : ""
        // The "cart": how many tried-on things are not bought yet, or what is missing, over my stars (Windows: status).
        let trying = unowned().count, short = cost > balance
        let cart = short ? "\(AnimalShop.star)\((cost - balance).formatted()) 모자라요" : trying > 0 ? "미리 보는 중 \(trying)개" : ""
        status.attributedStringValue = PetText.starred((cart.isEmpty ? "" : cart + "\n") + "내 별 \(AnimalShop.star)\(balance.formatted())", font: PixelTheme.font(), color: short ? Sprites.color(0xC03A3A) : PixelTheme.ink)
        let tall = status.sizeThatFits(NSSize(width: status.frame.width, height: 60)).height
        status.frame = NSRect(x: 16, y: ((contentLayoutRect.height - 26) - tall / 2).rounded(), width: status.frame.width, height: tall)
    }
    @objc private func basicChanged(_ sender: NSPopUpButton) {
        if sender === hand { values[10] = hand.indexOfSelectedItem }
        else { values[7] = [1,0,2,3][skin.indexOfSelectedItem] }
        rebuild(preserveScroll:true)
    }
    private func read() -> Look { let extra = "0" + String(values[7]) + "0" + String(values[9]) + String(values[10]) + "0" + String(values[12]) + String(ribbon); return custom.legacyLook(Look(girl: values[13] == 1, values[0], values[1], values[2], values[3], values[4], values[5]).withExtras(extra)) }

    private func previewLook(_ slot: String) -> Look {
        let bare = custom.copy()
        if ["hair", "hc", "dye", "glasses", "head", "rb", "ear"].contains(slot) {
            bare.slots["hat"]?.enabled = false
        }
        return bare.legacyLook(read())
    }

    /// One desk with its sitter (columns 0..59, rows 0..40 of the drawing, a tall hat included), or the room.
    private func scene(_ size: NSSize, scale: CGFloat, left: CGFloat = 0, room: Bool, seated: Bool = false, back: NSColor = Sprites.color(0xF6EEDF), previewLook: Look? = nil) -> NSImage {
        let look = previewLook ?? self.previewLook("")
        let c = look.customization ?? Customization.legacy(look), laptop = Settings.get("laptop") == "1"
        let classroom = self.classroom
        return NSImage(size: size, flipped: true) { rect in
            back.setFill(); rect.fill()
            if room { classroom.drawClassroomPreview(look, in: NSRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3)); return true }
            let x = left == 0 ? ((size.width - 60 * scale) / 2).rounded(.down) : left, y = ((size.height - 41 * scale) / 2).rounded(.down)
            if c.on("lamp") { Sprites.drawLampGlow(left: x, top: y, scale: scale, lamp: c.value("lamp")) }
            if seated { Sprites.draw(.writeA,look,left:x,top:y,scale:scale,decor:Sprites.Decor(drink:.mug,laptop:laptop,seed:7,lit:true,clock:Sprites.sheetClock,still:true)) }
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
            let look = previewLook(slot)
            let full = portrait(body.size, look: look, slot: "")
            let displayStyle = ["plate","bubble"].contains(slot)
            let head = displayStyle ? displaySample(face.size,slot:slot) : slot == "aura" ? effect(face.size) : portrait(face.size, look: look, slot: slot, faceOnly: true)
            let seated = scene(seat.size,scale:max(1,floor(min(seat.width/60,seat.height/41))),room:false,seated:true,previewLook:look)
            preview.image = NSImage(size:size,flipped:true) { rect in
                Sprites.color(0xF6EEDF).setFill(); rect.fill()
                full.draw(in:body); head.draw(in:face); seated.draw(in:seat)
                Sprites.color(0xD6BFA0).setFill(); NSRect(x:half,y:6,width:1,height:size.height-12).fill()
                NSRect(x:half+6,y:mid,width:half-12,height:1).fill()
                let center = NSMutableParagraphStyle(); center.alignment = .center
                let style: [NSAttributedString.Key:Any] = [.font:PixelTheme.font(),.foregroundColor:Planner.ink,.paragraphStyle:center]
                let detailTitle = slot == "plate" ? "명패" : slot == "bubble" ? "말풍선" : slot == "aura" ? "공부 효과" : slot == "shoes" ? "신발 확대" : Self.below(slot) ? "하의 확대" : "얼굴 확대"
                for (text,x,y) in [("착용 모습",CGFloat(0),size.height-label),(detailTitle,half,mid-label),("앉은 모습",half,size.height-label)] {
                    (text as NSString).draw(in:NSRect(x:x,y:y,width:half,height:label),withAttributes:style)
                }
                return true
            }; return
        }
        preview.image = scene(size, scale: max(2, min(((size.width - 16) / 60).rounded(.down), ((size.height - 8) / 41).rounded(.down))), room: group == "classroom")
    }
    /// The choice tried on in a small picture: the character's head and body, the desk, or the room.
    private static func below(_ slot: String) -> Bool { ["bt", "bottom", "bottomDye", "shoes"].contains(slot) }
    private func portrait(_ size: NSSize, look preview: Look, slot: String, faceOnly asked: Bool = false) -> NSImage {
        let faceOnly = asked && !Self.below(slot) // the close-up is of the legs
        let shoulders = faceOnly && ["neck","top","tc","fabric","badge","sl"].contains(slot)
        let look: Look
        if faceOnly && !shoulders {
            let c = (preview.customization ?? Customization.legacy(preview)).copy()
            c.slots["neck"]?.enabled = false; c.slots["badge"]?.enabled = false
            look = c.legacyLook(preview)
        } else {
            look = preview
        }
        let head = ["hair","dye","hc","hat","glasses","head","ear","rb"].contains(slot)
        var crop = faceOnly ? NSRect(x:16,y:-5,width:30,height:24) : slot.isEmpty ? NSRect(x: 13,y: -7,width: 36,height: 55) : head ? NSRect(x: 18,y: -7,width: 28,height: 26)
            : slot == "shoes" ? NSRect(x: 20,y: 30,width: 21,height: 11) : Self.below(slot) ? NSRect(x: 19,y: 25,width: 23,height: 19) : NSRect(x: 17,y: 13,width: 27,height: 18)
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
            Sprites.draw(layers: layers, look,
                         left: (size.width/2 - crop.midX*k).rounded(.down), top: (size.height/2 - crop.midY*k).rounded(.down), scale: k)
            return true
        }
    }
    /// The study effect as it is around a studying head: the head and what surrounds it, without the desk (Windows: DrawEffect).
    private func effect(_ size: NSSize) -> NSImage {
        let c = custom.copy(); c.slots["lamp"]?.enabled = false; c.slots["prop"]?.enabled = false
        let look = c.legacyLook(read()), crop = NSRect(x: Sprites.dx - 10, y: -3, width: 52, height: 23)
        let k = max(1, min(size.width / crop.width, size.height / crop.height).rounded(.down))
        return NSImage(size: size, flipped: true) { _ in
            let left = ((size.width - crop.width * k) / 2).rounded(.down), top = ((size.height - crop.height * k) / 2).rounded(.down)
            NSBezierPath(rect: NSRect(x: left, y: top, width: crop.width * k, height: crop.height * k)).addClip()
            Sprites.draw(layers: Sprites.compose(.writeA, look, decor: Sprites.Decor(seed: 7, still: true)), look, left: left - crop.minX * k, top: top - crop.minY * k, scale: k)
            return true
        }
    }
    private func displaySample(_ size: NSSize, slot: String) -> NSImage {
        let look = custom.copy().legacyLook(read())
        return NSImage(size:size,flipped:true) { rect in
            PetWindow.drawDisplayStyle(slot,look:look,in:rect)
            return true
        }
    }

    private func thumb(_ o: Option, sectionKey: String?) -> NSImage {
        let keep = (custom.copy(), values, ribbon)
        o.apply(); if values[13] == 0 && values[4] >= 4 { values[4] = 0 }
        defer { (custom, values, ribbon) = keep }
        let slot = String((o.key ?? sectionKey ?? "").prefix { !$0.isNumber })
        // Drawn at the card's own size on its own colour: scaled down they lost rows of pixels, and their ground showed as a box.
        let size = LookCell.picture
        if slot == "plate" || slot == "bubble" { return displaySample(size,slot:slot) }
        let look = read()
        let art: [String]? = slot == "cup" ? Sprites.drinkArt(look,.mug) : ["bg","bagShape"].contains(slot) ? Sprites.bagArt(look)
            : custom.worn(slot).map { Customization.grid($0, slot == "aura" ? "icon" : "grid") } // one icon of the effect, big; the whole of it is in the preview
        if slot != "theme", group == "classroom" || group == "desk" || slot == "aura", let grid = art, !grid.isEmpty {
            let cell = max(1, min(size.width / CGFloat(grid[0].count), size.height / CGFloat(grid.count)).rounded(.down))
            return NSImage(size: size, flipped: true) { _ in
                Sprites.draw(layers: [Sprites.Layer(grid, 0, 0)], look, left: ((size.width - CGFloat(grid[0].count) * cell) / 2).rounded(.down), top: ((size.height - CGFloat(grid.count) * cell) / 2).rounded(.down), scale: cell)
                return true
            }
        }
        return group == "classroom" ? scene(size, scale: 1, room: true) : group == "character" ? portrait(size, look: previewLook(slot), slot: slot) : scene(size, scale: 1, room: false, back: .clear)
    }
    private func removeUnavailable() {
        guard let clean = Wardrobe.clean(read()) else { return }
        custom = clean.customization ?? custom
        values[1] = clean.hairColor; values[3] = clean.topColor; values[4] = clean.bottom
        values[5] = clean.ribbon; values[9] = clean.sleeve; values[12] = clean.bag
    }
    private func closetMenu() {
        defer { rebuild() }
        func pick(_ title: String, _ options: [String], _ details: String = "") -> Int {
            let a = PixelAlert(); a.messageText = title; a.informativeText = details
            let list = NSPopUpButton(frame:NSRect(x:0,y:0,width:330,height:30),pullsDown:false)
            if !options.isEmpty {
                for (i,o) in options.enumerated() { list.addItem(withTitle:"\(i+1). " + o) }
                a.accessoryView = list
            }
            a.addButton(withTitle:"확인")
            if !options.isEmpty { a.addButton(withTitle:"취소") }
            return a.runModal() == .alertFirstButtonReturn ? list.indexOfSelectedItem : -1
        }
        do {
            let choice = pick("내 옷장",["코디 저장","코디 불러오기","슬롯 추가  ★500","지금 입어 본 옷 대여","구매품 되팔기","대여 내역 · 영구 구매"],"기본 한 칸 무료 · 내 별 ★\(AnimalShop.balance(minutes))")
            var outfits = Settings.get("outfits").components(separatedBy:"|")
            let names = outfits.map { $0.components(separatedBy:":")[0] }.map { $0.isEmpty ? "빈 칸" : $0 }
            func pay(_ cost: Int,_ key: String,_ text: String) throws {
                guard cost <= AnimalShop.balance(minutes), text.count <= 4096 else { throw RoomError("별이 부족하거나 저장 공간이 가득 찼어요.") }
                try Settings.setMany((key,text),AnimalShop.extraWith(0,AnimalShop.unlimited ? 0 : cost))
            }
            switch choice {
            case 0,1:
                let i = pick(choice == 0 ? "저장할 칸 선택" : "불러올 코디", names)
                guard i >= 0 else { return }
                if choice == 0 {
                    guard unowned().isEmpty else { throw RoomError("먼저 구매하거나 대여해 주세요.") }
                    let (alert,field) = AppController.askAlert("선택한 칸에 덮어써요.",title:"코디 이름",value:"코디 \(i+1)",maxLength:14)
                    guard alert.runModal() == .alertFirstButtonReturn else { return }
                    let name = field.stringValue.components(separatedBy:CharacterSet(charactersIn:"|:\n\r=")).joined()
                    guard !name.isEmpty else { return }
                    var data = (values+[ribbon]).map(String.init)
                    for cat in Customization.categories where cat.group == "character" {
                        if let c = custom.slots[cat.key] { data.append(cat.key+"="+String(c.enabled ? c.value : -1)) }
                    }
                    outfits[i] = name + ":" + data.joined(separator:",")
                    try pay(0,"outfits",outfits.joined(separator:"|"))
                } else {
                    guard !outfits[i].isEmpty else { return }
                    let parts = outfits[i].components(separatedBy:":").last!.components(separatedBy:",")
                    let v = parts.prefix(15).compactMap { Int($0) }
                    guard v.count == 15 else { return }
                    values = Array(v.prefix(14)); ribbon = v[14]
                    for pair in parts.dropFirst(15) {
                        let p = pair.components(separatedBy:"=")
                        if p.count == 2, let n = Int(p[1]), let cat = Customization.categories.first(where:{$0.key == p[0] && $0.group == "character"}), n == -1 || cat.values.contains(n) {
                            custom.slots[p[0]] = Customization.Choice(enabled:n>=0,value:max(0,n))
                        }
                    }
                    removeUnavailable()
                }
            case 2:
                guard pick("코디 슬롯 구매",["★500 내고 한 칸 추가"]) == 0 else { return }
                try pay(500,"outfits",Settings.get("outfits")+"|")
            case 3:
                let keys = unowned()
                guard !keys.isEmpty && keys.allSatisfy(Wardrobe.costume) else { throw RoomError("입어 보고 있는 미보유 의상과 장식만 대여할 수 있어요.") }
                let price = keys.reduce(0){$0 + LookShop.price($1)}
                let i = pick("의상 \(keys.count)개 대여",["24시간 ★\(price/10)","72시간 ★\(price/5)"],"기한이 지나면 자동으로 벗어요.")
                guard i >= 0 else { return }
                var rows = Wardrobe.rows.filter { !keys.contains($0[0]) }
                for k in keys { rows.append([k,String(Wardrobe.now + (i == 0 ? 86400 : 259200)),String(LookShop.price(k)*(i+1)/10)]) }
                try pay(price*(i+1)/10,"rentals",Wardrobe.pack(rows))
            case 4:
                let all = Settings.get("lookOwn").components(separatedBy:",")
                let sale = all.filter { !$0.hasPrefix("~") && LookShop.price($0)>0 }
                guard !sale.isEmpty else { throw RoomError("되팔 유료 구매품이 없어요.") }
                let i = pick("되팔기",sale.map { Wardrobe.title($0)+"  +★\(LookShop.price($0)*4/10)" },"구매가의 40% · 착용 중이면 해제돼요.")
                guard i >= 0 else { return }
                let k = sale[i]
                guard pick("판매 확인",[Wardrobe.title(k)+"  +★\(LookShop.price(k)*4/10)"]) == 0 else { return }
                var sold = Wardrobe.sold; sold.insert(k)
                try Settings.setMany(("lookOwn",all.filter{$0 != k}.joined(separator:",")),("soldLooks",sold.sorted().joined(separator:",")),AnimalShop.extraWith(0,LookShop.price(k)*6/10))
                removeUnavailable()
            case 5:
                let rows = Wardrobe.rows.filter { Wardrobe.active.contains($0[0]) }
                guard !rows.isEmpty else { throw RoomError("대여 중인 상품이 없어요.") }
                let options = rows.map { r in Wardrobe.title(r[0]) + " · \(max(1,((Int(r[1]) ?? 0)-Wardrobe.now)/60))분 남음" }
                let i = pick("대여 내역",options,"영구 구매할 상품을 고르세요.")
                guard i >= 0 else { return }
                let r = rows[i], credit = Int(rows[i][2]) ?? 0
                let cost = LookShop.price(r[0])-credit
                guard pick("대여료 차감 후 구매",["★\(cost) 영구 구매"]) == 0, cost <= AnimalShop.balance(minutes), Wardrobe.active.contains(r[0]) else { return }
                let own = Array(LookShop.owned())
                guard !own.contains(r[0]) else { return }
                try Settings.setMany(("lookOwn",Settings.get("lookOwn")+","+r[0]),("rentals",Wardrobe.pack(Wardrobe.rows.filter{$0[0] != r[0]})),AnimalShop.extraWith(credit,0))
            default: break
            }
        } catch { _ = pick(error.localizedDescription,[]) }
    }

    private func apply() {
        let pending = unowned()
        if !pending.isEmpty && applyButton.title == "적용" { rebuild(); return }
        if !LookShop.buy(pending, minutes: minutes) { rebuild(); return }
        selected = read(); applied = true; NSApp.stopModal()
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    // Self-test hooks.
    var testCells: [LookCell] { body.subviews.compactMap { $0 as? LookCell } }
    var testPreview: NSImage? { preview.image }
    var testApply: ClosureButton { applyButton }
    var testStatus: String { status.stringValue }
    var testSelected: Look { selected }
    func testGroup(_ g: String, part p: Int = 0) { group = g; part = p; rebuild() }
    func testPartTitles() -> [String] { parts().map { $0.title } }
    func testReset() { custom = original.copy(); values = originalValues; ribbon = originalRibbon; rebuild() }
    func testApplyNow() { apply() }
    static func choose(_ classroom: PetWindow, minutes: Int = 0) -> Look? { let window = AppearanceWindow(classroom.look, classroom: classroom, minutes: minutes); NSApp.activate(ignoringOtherApps: true); NSApp.runModal(for: window); window.orderOut(nil); return window.applied ? window.selected : nil }
}
