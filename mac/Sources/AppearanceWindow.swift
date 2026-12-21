import AppKit

/// The character's looks, picked one by one and bought with the pet's stars (user, 2026-12-09); see Windows
/// AppearanceWindow: a big preview, the part's choices (✓ worn, 보유 owned, ★price), and a bar that buys and applies.
/// One choice: its picture, its name, and ✓ worn / 보유 / ★price; tried on but not owned has a pink dashed edge.
final class LookCell: NSView {
    /// The picture's room above the name; a desk's or a room's card is wider than tall.
    static let picture = NSSize(width: 88, height: 56), widePicture = NSSize(width: 112, height: 62), compactPicture = NSSize(width: 66, height: 30)
    /// Drawn when the card is first seen, so a long list opens at once.
    var make: (() -> NSImage)?
    private var drawn: NSImage?
    var image: NSImage? { get { if drawn == nil { drawn = make?() }; return drawn } set { drawn = newValue } }
    var caption = "", note = ""; var worn = false, trying = false
    var wide = false, compact = false, favorite = false, cross = false
    var run: () -> Void = {}, heart: (() -> Void)?, sale: (() -> Void)?
    private var hovered = false
    private var tracking: NSTrackingArea?
    /// A narrow card has room for the heart next to a price, not next to "✓ 사용 중" or "현재 사용".
    private var showsHeart: Bool { heart != nil && !(compact && note.count > 4) }
    override var isFlipped: Bool { true }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if p.y > bounds.height - 27 { // the bottom line's two corners, clear of the picture
            if showsHeart, let heart, p.x > bounds.width - 24 { heart(); return }
            if let sale, p.x < 30 { sale(); return }
        }
        run()
    }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { caption + ", " + note }
    override func accessibilityPerformPress() -> Bool { run(); return true }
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
            let box = NSSize(width: bounds.width - 12, height: bounds.height - 50)
            let fit = min(1, min(box.width / image.size.width, box.height / image.size.height))
            let w = (image.size.width * fit).rounded(.down), h = (image.size.height * fit).rounded(.down)
            NSGraphicsContext.current?.imageInterpolation = .none
            image.draw(in: NSRect(x: 6 + ((box.width - w) / 2).rounded(.down), y: 6 + ((box.height - h) / 2).rounded(.down), width: w, height: h))
        }
        // The same two lines as the pet room's cards: the name, then ✓ / 보유 / the price with its star.
        let small = PixelTheme.smallFont(15), pink = Sprites.color(0xE86A8A), brown = Sprites.color(0x825518)
        if showsHeart {
            drawLine(cross ? "✕" : favorite ? "♥" : "♡", font: PixelTheme.font(), color: favorite || cross ? pink : Sprites.color(0xA39581), in: NSRect(x: bounds.width - 23, y: bounds.height - 25, width: 21, height: 19))
        }
        if sale != nil { drawLine("판매", font: small, color: brown, in: NSRect(x: 5, y: bounds.height - 24, width: 30, height: 18), align: .left) }
        drawLine(PixelTheme.shorten(caption, small, bounds.width - 8), font: small, color: PixelTheme.ink, in: NSRect(x: 3, y: bounds.height - 43, width: bounds.width - 6, height: 18))
        let from: CGFloat = sale != nil ? 28 : 0, to = showsHeart ? bounds.width - 20 : bounds.width
        let color = trying ? Sprites.color(0xD14A72) : worn ? PetText.board : note.hasPrefix(AnimalShop.star) ? brown : Sprites.color(0x756859)
        let words = PetText.starred(note, font: small, color: color), size = words.size()
        words.draw(at: NSPoint(x: (from + max(0, (to - from - size.width) / 2)).rounded(), y: (bounds.height - 15 - size.height / 2).rounded()))
    }
}

final class AppearanceWindow: NSWindow, NSWindowDelegate, NSTextFieldDelegate {
    private struct Option { var key: String?; var title: String; var apply: () -> Void; var worn: () -> Bool }
    private struct Part { var title: String; var options: [Option] }

    private var values: [Int], originalValues: [Int]
    private var custom: Customization, original: Customization
    private var ribbon: Int, originalRibbon: Int
    private var views = Wardrobe.views
    private let originalViews = Wardrobe.views
    private var selected: Look
    private var applied = false
    private let originallyWorn: Set<String>
    private let classroom: PetWindow
    private let minutes: Int
    private var setID = 0, seasonalOnly = false
    private var folded = Set<String>()
    private var group = "sets", part = 0, display = 0, closet = 0, detail = "hair"
    /// A friend's outfit to look through; the scenery shown in the room preview; the whole look (character, room, desk) at once.
    private var friend: Look?, previewView: Int?, combined = false, browsing = false
    private var wishes = Set(Settings.get("wishes").split(separator: ",").map(String.init))
    private static let collections: [String: Int] = {
        var result = [String: Int]()
        for category in Customization.categories {
            for item in category.art { if let id = item["id"] as? Int, let set = item["collection"] as? Int { result[category.key + String(id)] = set } }
        }
        for (i, set) in [12, 4, 5, 8, 13, 2, 14, 11].enumerated() { result["view\(11 + i)"] = set }
        return result
    }()
    /// Seasonal picks next to the themes (Windows: Seasonal): sold all year, only shown first in their months.
    private static let seasonal: [(name: String, items: Set<String>, months: [Int])] = (Customization.root["seasonal"] as? [[String:Any]] ?? []).map {
        ($0["title"] as? String ?? "", Set(($0["items"] as? String ?? "").split(separator: " ").map(String.init)), ($0["months"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.intValue })
    }
    private static func inSet(_ k: String?, _ set: Int) -> Bool {
        guard let k else { return false }
        return set <= Extras.themes.count ? collections[k] == set : seasonal[set - Extras.themes.count - 1].items.contains(k)
    }
    private static func productGroup(_ slot: String) -> String {
        slot == "view" ? "classroom" : slot == "bg" ? "desk" : Customization.categories.first { $0.key == slot }?.group ?? "character"
    }
    /// The room's decorations that come with the theme worn now; what follows the theme is free (Windows: ThemeParts, Included).
    private func themeParts(_ source: Customization? = nil) -> [String: Int] {
        var out = [String: Int]()
        for (key, value) in (source ?? custom).worn("theme")?["defaults"] as? [String: Any] ?? [:] { if let n = (value as? NSNumber)?.intValue { out[key] = n } }
        return out
    }
    private func included() -> [String] {
        themeParts().filter { custom.slots[$0.key]?.locked != true && (!custom.on($0.key) || custom.value($0.key) == 0) }.map { $0.key + String($0.value) }.sorted()
    }
    private func followTheme(_ slot: String) {
        custom.slots[slot] = Customization.Choice(enabled: !(Customization.categories.first { $0.key == slot }?.optional ?? false), value: 0)
    }

    private let width: CGFloat = 800, height: CGFloat
    private let page: PixelPage, preview = NSImageView(), tools = FlippedView(), pinned = FlippedView(), body = FlippedView(), scroll = NSScrollView()
    private let search = PixelField(), filter = PixelPopUp(), status = PixelTheme.label("", wraps: true)
    private var tabs: [(key: String, button: ClosureButton)] = []
    private var ownedOnly: ClosureButton!, wallet: ClosureButton!, global: ClosureButton!
    private var cartButton: ClosureButton!, resetButton: ClosureButton!, rentButton: ClosureButton!, applyButton: ClosureButton!, cancelButton: ClosureButton!
    private var cards: [(cell: LookCell, option: Option, section: Option)] = []
    /// The list on screen: when a change leaves it as it was, only its cards are refreshed.
    private var shown = ""

    init(_ look: Look, classroom: PetWindow, minutes: Int = 0, friend: Look? = nil) {
        self.classroom = classroom
        values = Self.numbers(look); originalValues = values
        custom = (look.customization ?? Customization.legacy(look)).copy(); original = custom.copy()
        originallyWorn = Set(LookShop.worn(custom, look)); selected = look; ribbon = look.additions & 1; originalRibbon = ribbon; self.minutes = minutes
        LookShop.grant(custom, look) // what is worn now stays free
        height = min(790, (NSScreen.main?.visibleFrame.height ?? 820) - 40)
        page = PixelPage(frame: NSRect(x: 0, y: 0, width: width, height: height))
        super.init(contentRect: page.frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "꾸미기 · 공부 친구"; isReleasedWhenClosed = false; delegate = self; dressPixel(); contentView = page

        let bar = PixelWoodBar(frame: NSRect(x: 0, y: 0, width: width, height: 48)); page.addSubview(bar)
        var x: CGFloat = 12
        for (key, label) in [("sets", "테마"), ("character", "캐릭터"), ("desk", "책상"), ("classroom", "교실"), ("closet", "옷장")] {
            let tab = ClosureButton(label, kind: .tab) { [weak self] in self?.open(key) }
            tab.frame.origin = NSPoint(x: x, y: 10); x += tab.frame.width + 6; bar.addSubview(tab); tabs.append((key, tab))
        }
        wallet = ClosureButton("") { AppController.showLedger() }; wallet.toolTip = "별 통장"; bar.addSubview(wallet)

        preview.frame = NSRect(x: 0, y: 48, width: width, height: max(134, min(198, (height / 4).rounded(.down)))); preview.imageScaling = .scaleNone
        preview.wantsLayer = true; preview.layer?.backgroundColor = Self.paper.cgColor; page.addSubview(preview)

        tools.frame = NSRect(x: 0, y: preview.frame.maxY + 4, width: width, height: 34); page.addSubview(tools)
        let find = PixelTheme.label("상품 검색"); find.setFrameOrigin(NSPoint(x: 12, y: 7)); tools.addSubview(find)
        search.frame = NSRect(x: find.frame.maxX + 6, y: 1, width: 180, height: 30); search.delegate = self; search.setAccessibilityLabel("상품 이름 검색")
        global = ClosureButton("캐릭터·책상·교실", checkbox: true) { [weak self] in self?.rebuild() }; global.state = .on; global.setAccessibilityLabel("캐릭터·책상·교실에서 모두 찾기")
        global.setFrameOrigin(NSPoint(x: search.frame.maxX + 6, y: 3)); global.toolTip = "끄면 지금 탭에서만 찾아요"
        filter.frame = NSRect(x: global.frame.maxX + 6, y: 1, width: 100, height: 30); filter.addItems(withTitles: ["전체", "신상품", "미보유", "살 수 있음", "♥ 찜"]); filter.setAccessibilityLabel("조건")
        filter.target = self; filter.action = #selector(picked)
        let clear = ClosureButton("초기화") { [weak self] in self?.clearFilter() }
        clear.setFrameOrigin(NSPoint(x: filter.frame.maxX + 6, y: 0))
        for view in [search, global, filter, clear] as [NSView] { tools.addSubview(view) }

        ownedOnly = ClosureButton("보유만 보기", checkbox: true) { [weak self] in self?.rebuild() }
        ownedOnly.setAccessibilityLabel("보유만 보기")
        page.addSubview(pinned)
        scroll.hasVerticalScroller = true; scroll.drawsBackground = false; scroll.documentView = body; page.addSubview(scroll)
        let footer = NSBox(frame: NSRect(x: 0, y: height - 52, width: width, height: 52)); footer.boxType = .custom; footer.borderWidth = 0; footer.fillColor = Sprites.color(0xFBF4E6); page.addSubview(footer)
        cancelButton = ClosureButton("취소") { NSApp.stopModal() }; cancelButton.keyEquivalent = "\u{1b}"
        resetButton = ClosureButton("원래대로") { [weak self] in self?.reset() }
        applyButton = ClosureButton("적용") { [weak self] in self?.apply() }
        rentButton = ClosureButton("대여") { [weak self] in self?.rent() }
        cartButton = ClosureButton("장바구니 0") { [weak self] in self?.openCart() }
        for b in [cancelButton!, applyButton!, rentButton!, resetButton!, cartButton!, status] as [NSView] { page.addSubview(b) }
        if let friend { self.friend = friend; group = "friend" }
        rebuild(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private static let paper = Sprites.color(0xF6EEDF)
    private static func numbers(_ look: Look) -> [Int] {
        [look.hair, look.hairColor, look.top, look.topColor, look.bottom, look.ribbon, 0, look.skin, 0, look.sleeve, look.leftHanded ? 1 : 0, 0, look.bag, look.girl ? 1 : 0]
    }
    private static func slot(_ key: String?) -> String { String((key ?? "").prefix { !$0.isNumber }) }
    private func open(_ key: String) {
        group = key == "wish" ? "character" : key; part = 0; detail = "hair"; combined = false; seasonalOnly = false; clearFilter()
        if key == "wish" { global.state = .on; filter.selectItem(at: 4); filter.needsDisplay = true; rebuild() } // ♥ 찜, from all three
    }
    /// A present put on to look at: its tab and shelf, tried on; nothing is saved until 적용.
    private func tryOn(_ item: String) {
        for tab in ["character", "desk", "classroom"] {
            for (i, chip) in parts(tab).enumerated() {
                guard let option = chip.sections.flatMap({ $0.options }).first(where: { $0.key == item }) else { continue }
                open(tab); part = i; if !option.worn() { option.apply() }; rebuild(); return
            }
        }
    }
    private func clearFilter() {
        search.stringValue = ""; filter.selectItem(at: 0); setID = 0; ownedOnly.state = .off
        filter.needsDisplay = true
        rebuild()
    }
    @objc private func picked() { rebuild() }
    func controlTextDidChange(_ notification: Notification) { rebuild() }
    private func reset() {
        custom = original.copy(); values = originalValues; ribbon = originalRibbon; views = originalViews; previewView = nil; combined = false; rebuild()
    }

    /// The chips: a few groups (user, 2026-12-10: twelve part buttons were too many), each showing its parts one under another.
    private func parts(_ scope: String? = nil) -> [(title: String, sections: [Part])] {
        func slot(_ key: String) -> Part {
            let s = Customization.categories.first { $0.key == key }!
            var p = Part(title: s.title, options: [])
            // A room's decoration either follows the theme (free) or is chosen, and a choice, "없음" too, outlasts a change of theme.
            let decor = s.group == "classroom" && key != "theme"
            if decor && themeParts()[key] != nil {
                p.options.append(Option(key: nil, title: "테마 기본", apply: { [unowned self] in followTheme(key) },
                                        worn: { [unowned self] in custom.slots[key]?.locked != true && (!custom.on(key) || custom.value(key) == 0) }))
            }
            if s.optional { p.options.append(Option(key: nil, title: ["cup": "기본 음료", "pen": "기본 연필", "bagShape": "기본 가방", "bottomDye": "원래 색", "shoes": "기본 신발", "board": "기본 칠판", "floor": "기본 바닥"][key] ?? "없음", apply: { [unowned self] in custom.slots[key]!.enabled = false; if decor { custom.slots[key]!.locked = true } }, worn: { [unowned self] in !custom.on(key) && (!decor || custom.slots[key]?.locked == true || themeParts()[key] == nil) })) }
            for value in s.values.dropFirst(s.optional ? 1 : 0) {
                if key == "hair" && value < Look.hairStyles {
                    let shared = Customization.baseTitle(key,value,girl:true) == Customization.baseTitle(key,value,girl:false) // the same drawing for everyone: one card
                    for style in shared ? [0] : [0,1] {
                        p.options.append(Option(key:"hair\(value)",title:Customization.baseTitle(key,value,girl:style == 1),
                            apply:{ [unowned self] in if !shared { values[13] = style }; custom.slots["hair"] = Customization.Choice(enabled:true,value:value) },
                            worn:{ [unowned self] in (shared || values[13] == style) && custom.value("hair") == value }))
                    }
                    continue
                }
                let name = s.art.first { ($0["id"] as? Int) == value }?["title"] as? String ?? Customization.baseTitle(key,value,girl:values[13] == 1)
                p.options.append(Option(key: key + String(value), title: name,
                                        apply: { [unowned self] in custom.slots[key]!.enabled = true; custom.slots[key]!.value = value; if decor { custom.slots[key]!.locked = true } },
                                        worn: { [unowned self] in custom.on(key) && custom.value(key) == value && (value != 0 || !decor || custom.slots[key]?.locked == true || themeParts()[key] == nil) }))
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
                let name = Customization.baseTitle(key,value,girl:false)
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
        func basic(_ key: String, _ name: String, _ index: Int, _ choices: [String]) -> Part {
            Part(title: name, options: choices.enumerated().map { i, text in
                Option(key: key + String(i), title: text, apply: { [unowned self] in values[index] = i }, worn: { [unowned self] in values[index] == i })
            })
        }
        func scenery() -> Part {
            Part(title: "창밖 · 여러 개 선택 가능", options: Extras.views.enumerated().map { i, title in
                Option(key: "view\(i)", title: title, apply: { [unowned self] in
                    if !views.contains(i) { views.insert(i) } else if views.count > 1 { views.remove(i) }
                    previewView = views.contains(i) ? i : views.min()
                },
                       worn: { [unowned self] in views.contains(i) })
            })
        }
        switch scope ?? (group == "friend" ? "character" : group) {
        case "character": return [("머리",[slot("hair"),base("hc"),slot("dye")]),("옷",[base("tc"),slot("top"),base("sl")]),("하의",[slot("bottomDye"),base("bt")]),("겉옷",[slot("outer")]),("신발",[slot("shoes")]),
                                  ("모자",[slot("hat")]),("장식",[slot("glasses"),slot("head"),base("rb"),slot("ear"),slot("neck"),slot("badge")]),
                                  ("표시",[slot("aura"),slot("bubble"),slot("plate")]),("기본",[basic("skin","피부색",7,["복숭아","우윳빛","구릿빛","밤색"]),basic("hand","쓰는 손",10,["오른손","왼손"])])]
        case "desk": return [("책상 모양",[slot("desk")]),("스탠드",[slot("lamp")]),("음료",[slot("cup")]),("소품",[slot("prop"),slot("pen")]),("가방",[slot("bagShape"),base("bg"),slot("charm")])]
        default: return [("교실",[slot("theme"),slot("floor")]),("벽",[slot("wallLeft"),slot("wall"),slot("clock"),slot("board"),slot("corner")]),("창가",[slot("window"),slot("hangingPlant"),slot("lights")]),("창밖",[scenery()])]
        }
    }

    /// Everything worn now that isn't owned yet, as LookShop keys.
    private func unowned() -> [String] {
        let have = LookShop.owned().union(Wardrobe.active); var out: [String] = []
        for k in LookShop.worn(custom, read()) + views.sorted().map({ "view\($0)" }) where LookShop.price(k) > 0 && !have.contains(k) && !out.contains(k) { out.append(k) }
        return out
    }
    private func matches(_ o: Option, _ owned: Set<String>, _ balance: Int) -> Bool {
        let price = o.key.map(LookShop.price) ?? 0, have = price == 0 || owned.contains(o.key!)
        let words = search.stringValue.trimmingCharacters(in: .whitespaces), set = o.key.flatMap { Self.collections[$0] } ?? 0
        if ownedOnly.state == .on && !have { return false }
        if !words.isEmpty && !o.title.contains(words) { return false }
        if setID > 0 && !Self.inSet(o.key, setID) { return false }
        switch filter.indexOfSelectedItem {
        case 1: return set > 0
        case 2: return !have
        case 3: return !have && price <= balance
        case 4: return o.key.map { wishes.contains($0) } ?? false
        default: return true
        }
    }

    /// keep: a change that leaves the list where it was; its part's pictures stay as they are ("*" for all of them).
    private func rebuild(keep: String? = nil) {
        for (key, tab) in tabs { tab.state = key == group ? .on : .off }
        let balance = AnimalShop.balance(minutes), inCloset = group == "closet"
        wallet.title = "★ " + PetText.grouped(balance); wallet.sizeToFit(); wallet.setFrameOrigin(NSPoint(x: width - 12 - wallet.frame.width, y: 8))
        let gallery = group == "sets" && setID == 0
        preview.isHidden = gallery
        tools.isHidden = inCloset || group == "friend" || group == "sets"
        let all = inCloset ? [] : parts(); part = min(part, max(0, all.count - 1))
        var sections: [Part] = []
        browsing = !inCloset && group != "friend" && (!search.stringValue.trimmingCharacters(in: .whitespaces).isEmpty || setID > 0 || filter.indexOfSelectedItem > 0)
        if browsing {
            sections = (group == "sets" || global.state == .on ? ["character", "desk", "classroom"].flatMap { parts($0) } : all).flatMap { $0.sections }
        } else if group == "friend", let peer = friend {
            // What the friend wears, card by card: owned or its price, tried on one at a time.
            let pc = peer.customization ?? Customization.legacy(peer), keys = Set(LookShop.worn(pc, peer))
            sections = all.flatMap { $0.sections }.map { p in
                Part(title: p.title, options: p.options.filter { o in
                    guard let k = o.key, keys.contains(k) else { return false }
                    return !k.hasPrefix("hair") || pc.value("hair") >= Look.hairStyles || o.title == Customization.baseTitle("hair", peer.hair, girl: peer.girl)
                })
            }.filter { !$0.options.isEmpty }
        } else if !inCloset && !gallery {
            sections = all[part].title == "표시" ? [all[part].sections[display]] : all[part].sections
        }
        let owned = LookShop.owned().union(Wardrobe.active)
        var lists: [(part: Part, options: [Option])] = []
        for section in sections {
            let options = section.options.filter { group == "friend" || matches($0, owned, balance) }
            if !options.isEmpty { lists.append((section, options)) }
        }
        var layout = "\(setID)/\(seasonalOnly)/\(folded.sorted())/\(group)/\(part)/\(display)/\(custom.value("theme"))/"
        for list in lists { layout += list.part.title + ":" + list.options.map { ($0.key ?? "") + $0.title }.joined(separator: "/") + "|" }
        if inCloset || layout != shown {
            shown = layout; cards = []
            let offset = keep == nil ? 0 : scroll.contentView.bounds.minY
            body.subviews.forEach { $0.removeFromSuperview() }
            buildChips(all)
            let bottom = gallery ? buildSets() : inCloset ? buildCloset() : buildCards(lists, headed: sections.count > 1)
            body.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: max(bottom + 8, scroll.contentSize.height))
            scroll.contentView.scroll(to: NSPoint(x: 0, y: min(offset, max(0, body.frame.height - scroll.contentSize.height))))
            scroll.reflectScrolledClipView(scroll.contentView)
        }
        let bought = Wardrobe.sale, free = Set(included())
        for (cell, o, section) in cards {
            refresh(cell, o, balance, owned, bought)
            if let k = o.key, free.contains(k) { cell.note = "테마에 포함" }
            if group == "friend" { let price = o.key.map(LookShop.price) ?? 0; cell.note = (cell.worn ? "✓ " : "") + (price == 0 ? "무료" : owned.contains(o.key!) ? "보유" : "★ \(price)") }
            if keep != "*" && keep != Self.slot(section.key) { cell.image = nil }
        }
        drawPreview()
        // The "cart": how many tried-on things are not bought yet, or what is missing, over my stars (Windows: status).
        let need = unowned(), cost = need.reduce(0) { $0 + LookShop.price($1) }, short = cost > balance
        rentButton.isHidden = !need.contains { Wardrobe.costume($0) }
        cartButton.title = "장바구니 \(need.count)"; cartButton.isEnabled = !need.isEmpty || !free.isEmpty
        applyButton.title = cost == 0 ? "적용" : "\(AnimalShop.star)\(cost.formatted())에 사서 적용"
        applyButton.isEnabled = !short; applyButton.keyEquivalent = short ? "" : "\r"
        var x = width - 12
        let buttons: [ClosureButton] = [cancelButton, applyButton, rentButton, resetButton, cartButton]
        for b in buttons where !b.isHidden { b.sizeToFit(); x -= b.frame.width; b.setFrameOrigin(NSPoint(x: x, y: height - 42)); x -= 8 }
        let cart = short ? "★ \((cost - balance).formatted()) 모자라요\n" : need.isEmpty ? "" : "합계 ★ \(cost.formatted())\n"
        status.attributedStringValue = PetText.starred(cart + "내 별 ★ \(balance.formatted())", font: PixelTheme.font(), color: short ? Sprites.color(0xC03A3A) : PixelTheme.ink)
        let tall = status.sizeThatFits(NSSize(width: x - 16, height: 60)).height
        status.frame = NSRect(x: 16, y: (height - 26 - tall / 2).rounded(), width: x - 16, height: tall)
    }
    private func refresh(_ cell: LookCell, _ o: Option, _ balance: Int, _ owned: Set<String>, _ bought: Set<String>) {
        let price = o.key.map(LookShop.price) ?? 0, have = price == 0 || owned.contains(o.key!)
        let before = o.key.map { originallyWorn.contains($0) } ?? false, short = max(0, price - balance)
        cell.worn = o.worn(); cell.trying = cell.worn && !have; cell.favorite = o.key.map { wishes.contains($0) } ?? false
        if cell.worn { cell.note = !have ? "미리 보기" : o.key != nil && !before ? "✓ 선택함" : "✓ 사용 중" }
        else if before { cell.note = "현재 사용" }
        else if cell.favorite && !have && short > 0 && !cell.compact { cell.note = "★\(price) · \(short)분" }
        else { cell.note = have ? (price == 0 ? "무료" : "보유") : AnimalShop.star + price.formatted() }
        if let k = o.key, price > 0 {
            cell.heart = { [weak self] in
                guard let self else { return }
                if self.wishes.remove(k) == nil { self.wishes.insert(k) }
                try? Settings.set("wishes", self.wishes.sorted().joined(separator: ",")); self.rebuild(keep: "*")
            }
            cell.sale = bought.contains(k) ? { [weak self] in self?.sell(k) } : nil
        }
        var tip = o.title + "  ·  " + (price == 0 ? "무료" : "★ \(price)")
        if cell.favorite && !have { tip += "  ·  ★ \(short) 부족 · 공부 \(short)분" }
        if cell.sale != nil { tip += "  ·  판매 버튼으로 되팔기" }
        cell.toolTip = tip; cell.needsDisplay = true
    }
    private func buildChips(_ all: [(title: String, sections: [Part])]) {
        pinned.subviews.forEach { $0.removeFromSuperview() }
        var x: CGFloat = 12, y: CGFloat = 4
        func chip(_ title: String, _ on: Bool, _ run: @escaping () -> Void) {
            let b = ClosureButton(title, kind: .chip, run); b.state = on ? .on : .off
            if x + b.frame.width > width - 130 { x = 12; y += 31 }
            b.setFrameOrigin(NSPoint(x: x, y: y)); pinned.addSubview(b); x += b.frame.width + 4
        }
        for (i, p) in all.enumerated() where group != "sets" {
            let first = Self.slot(p.sections[0].options.last?.key)
            chip(p.title, i == part) { [weak self] in self?.part = i; self?.detail = first; self?.rebuild() }
        }
        if group == "sets" {
            if setID == 0 {
                chip("전체 테마", !seasonalOnly) { [weak self] in self?.seasonalOnly = false; self?.rebuild() }
                chip("제철", seasonalOnly) { [weak self] in self?.seasonalOnly = true; self?.rebuild() }
            } else {
                chip("‹ 목록", false) { [weak self] in self?.setID = 0; self?.rebuild() }
                chip(Self.setTitles[setID-1] + " · 세트 입기", true) { [weak self] in if let self { self.trySet(self.setID) } }
            }
        } else if group == "closet" {
            for (i, title) in ["저장한 코디", "대여 중", "되팔기"].enumerated() { chip(title, i == closet) { [weak self] in self?.closet = i; self?.rebuild() } }
        } else if group == "friend" {
            pinned.subviews.forEach { $0.removeFromSuperview() }; x = 12
            chip("친구 착장 · 모두 입기", false) { [weak self] in if let self, let peer = self.friend { self.wear(peer); self.rebuild(keep: "") } }
            let hint = PixelTheme.label("상품을 누르면 하나씩 입어 볼 수 있어요."); hint.setFrameOrigin(NSPoint(x: x + 6, y: y + 6)); pinned.addSubview(hint)
        } else {
            ownedOnly.setFrameOrigin(NSPoint(x: width - 12 - ownedOnly.frame.width, y: 4)); pinned.addSubview(ownedOnly)
            if all[part].title == "표시" { // its three kinds on a line of their own, under the parts
                x = 12; y += 31
                for (i, p) in all[part].sections.enumerated() {
                    let kind = Self.slot(p.options.last?.key)
                    chip(p.title, i == display) { [weak self] in self?.display = i; self?.detail = kind; self?.rebuild() }
                }
            }
        }
        pinned.frame = NSRect(x: 0, y: preview.isHidden ? 48 : tools.isHidden ? preview.frame.maxY + 4 : tools.frame.maxY, width: width, height: y + 34)
        scroll.frame = NSRect(x: 0, y: pinned.frame.maxY, width: width, height: max(1, height - 52 - pinned.frame.maxY))
    }
    private func buildCards(_ lists: [(part: Part, options: [Option])], headed: Bool) -> CGFloat {
        let available = scroll.contentSize.width - 24
        var y: CGFloat = 4
        var setIndex = 0
        func head(_ text: String) {
            let l = PixelTheme.label(text); l.setFrameOrigin(NSPoint(x: 16, y: y + 4)); body.addSubview(l); y += 28
        }
        if lists.isEmpty && group != "closet" { head("조건에 맞는 상품이 없어요. 검색 조건을 초기화해 보세요.") }
        for (part, options) in lists {
            let section = part.options.last!, kind = Self.slot(section.key), compact = kind == "fabric" || kind == "bottomDye", wide = Self.productGroup(kind) != "character"
            if kind == "cup" && group != "sets" { head("과목을 바꾸면 기본·보유 음료가 랜덤으로 나와요.") }
            if headed && group != "sets" {
                let id = group + "/" + part.title, closed = folded.contains(id)
                let title = (closed ? "▸ " : "▾ ") + part.title + "  (\(options.count))"
                let toggle = ClosureButton(title, kind: .chip) { [weak self] in
                    guard let self else { return }
                    if !self.folded.insert(id).inserted { self.folded.remove(id) }
                    self.rebuild(keep: "*")
                }
                toggle.frame = NSRect(x: 12, y: y, width: available, height: 31)
                body.addSubview(toggle); y += 37
                if closed { continue }
            }
            let least: CGFloat = group == "sets" ? 122 : compact ? 78 : wide ? 122 : 100, columns = max(1, Int((available + 6) / (least + 6)))
            let size = NSSize(width: compact && group != "sets" ? 78 : ((available + 6) / CGFloat(columns)).rounded(.down) - 6, height: group == "sets" ? 114 : compact ? 80 : wide ? 114 : 108)
            for (offset, o) in options.enumerated() {
                let i = group == "sets" ? setIndex : offset
                setIndex += 1
                let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % columns) * (size.width + 6), y: y + CGFloat(i / columns) * (size.height + 6), width: size.width, height: size.height))
                cell.wide = wide; cell.compact = compact; cell.caption = o.title
                cell.make = { [weak self] in self?.thumb(o, section) ?? NSImage() }
                cell.run = { [weak self] in
                    guard let self else { return }
                    if let k = o.key, self.included().contains(k), !LookShop.owned().contains(k),
                       PixelAlert.ask(o.title, "현재 테마에서는 무료로 사용할 수 있어요. 다른 테마에서도 쓰도록 개별 상품을 담을까요?", ["★ \(LookShop.price(k))에 담기", "취소"]) != 0 { return }
                    self.detail = Self.slot(o.key ?? section.key)
                    if self.group == "sets" || self.browsing && self.global.state == .on { self.combined = true }
                    o.apply(); self.rebuild(keep: kind)
                }
                body.addSubview(cell); cards.append((cell, o, section))
            }
            if group != "sets" { y += CGFloat((options.count + columns - 1) / columns) * (size.height + 6) + 4 }
        }
        if group == "sets", setIndex > 0 {
            let columns = max(1, Int((available + 6) / 128))
            return y + CGFloat((setIndex + columns - 1) / columns) * 120
        }
        return y
    }

    // ---- Trying on: a theme, a friend's clothes, the cart, renting and selling (Windows: Wardrobe.cs) ----
    private static let setTitles = Extras.themes + seasonal.map { $0.name }
    private static func featured(_ id: Int) -> Bool {
        let month = Calendar.current.component(.month, from: Date())
        if id > Extras.themes.count { return seasonal[id - Extras.themes.count - 1].months.contains(month) }
        switch month {
        case 1, 2: return id == 11
        case 3...5: return id == 1
        case 6...8: return id == 2 || id == 3
        case 12: return id == 10
        default: return false
        }
    }
    private func buildSets() -> CGFloat {
        let available = scroll.contentSize.width - 24
        let columns = max(1, Int((available + 6) / 210))
        let w = floor((available + 6) / CGFloat(columns)) - 6
        let ids = Array(1...Self.setTitles.count)
        let visible = ids.filter(Self.featured) + (seasonalOnly ? [] : ids.filter { !Self.featured($0) })
        for (i, id) in visible.enumerated() {
            let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % columns) * (w + 6), y: 4 + CGFloat(i / columns) * 200, width: w, height: 194))
            cell.caption = Self.setTitles[id-1]
            cell.note = Self.featured(id) ? "제철 추천  ·  구성 보기" : "구성 보기"
            cell.make = { [weak self] in self?.setImage(id, NSSize(width: w - 12, height: 142), sample: true) ?? NSImage() }
            cell.run = { [weak self] in self?.setID = id; self?.combined = false; self?.rebuild() }
            body.addSubview(cell)
        }
        return CGFloat((visible.count + columns - 1) / columns) * 200 + 4
    }
    private func setImage(_ id: Int, _ size: NSSize, sample: Bool) -> NSImage {
        let (style, room) = styled(id), classroom = self.classroom
        let look = sample ? style.legacyLook(read()) : read()
        let view = sample ? setView(id) : previewView
        return NSImage(size: size, flipped: true) { rect in
            Self.paper.setFill(); rect.fill()
            if room || view != nil { classroom.drawClassroomPreview(look, in: rect.insetBy(dx: 2, dy: 2), view: view, seated: true) }
            else { Self.drawPortrait(rect, look, "") }
            return true
        }
    }
    private func setView(_ set: Int) -> Int? {
        Extras.views.indices.first { $0 >= 11 && Self.inSet("view" + String($0), set) }
    }
    private func styled(_ set: Int) -> (Customization, Bool) {
        let custom = self.custom.copy()
        var room = false
        // A theme owns the room's default decorations: they are not put in the cart again (Windows: TrySet).
        func wanted(_ c: Customization.Category) -> Int { c.values.first { $0 > 0 && Self.inSet(c.key + String($0), set) } ?? 0 }
        if let c = Customization.categories.first(where: { $0.key == "theme" }), wanted(c) > 0 { custom.slots["theme"] = Customization.Choice(enabled: true, value: wanted(c)) }
        let defaults = themeParts(custom)
        for c in Customization.categories {
            let id = wanted(c)
            if id == 0 { continue }
            if c.group != "character" { room = true }
            if c.key == "theme" || c.group == "classroom" && (defaults[c.key] != nil || custom.slots[c.key]?.locked == true || custom.on(c.key) && custom.value(c.key) > 0) { continue }
            custom.slots[c.key] = Customization.Choice(enabled: true, value: id)
        }
        return (custom, room)
    }
    private func trySet(_ set: Int) {
        guard set > 0 else { return }
        custom = styled(set).0
        previewView = setView(set)
        if let previewView { views.insert(previewView) }
        group = "sets"; setID = set; part = 0; detail = "theme"; combined = true; rebuild()
    }
    private func wear(_ look: Look) {
        let c = look.customization ?? Customization.legacy(look), theirs = Self.numbers(look)
        for cat in Customization.categories where cat.group == "character" { custom.slots[cat.key] = c.slots[cat.key] }
        for i in [0, 1, 2, 3, 4, 5, 9, 13] { values[i] = theirs[i] }
        ribbon = look.additions & 1
    }
    private func undo(_ k: String) {
        let slot = Self.slot(k)
        if slot == "view" { views.remove(Int(k.dropFirst(4)) ?? 0); if views.isEmpty { views.insert(0) }; return }
        if let cat = Customization.categories.first(where: { $0.key == slot }) {
            custom.slots[slot] = original.slots[slot]
            if slot == "hair" { values[13] = originalValues[13] }
            if custom.on(slot) && slot + String(custom.value(slot)) == k { custom.slots[slot] = Customization.Choice(enabled: !cat.optional, value: 0) }
        } else if let i = ["hc": 1, "tc": 3, "bt": 4, "rb": 5, "sl": 9, "bg": 12][slot] {
            values[i] = slot + String(originalValues[i]) == k ? 0 : originalValues[i]
            if slot == "rb" { ribbon = originalRibbon }
        }
    }
    private func openCart() { let cart = cartWindow(); NSApp.runModal(for: cart); cart.orderOut(nil) }
    func cartWindow() -> NSWindow {
        let dialog = CartWindow(contentRect: NSRect(x: 0, y: 0, width: 470, height: 405), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        dialog.title = "장바구니"; dialog.isReleasedWhenClosed = false; dialog.delegate = dialog; dialog.dressPixel()
        let page = PixelPage(frame: NSRect(x: 0, y: 0, width: 470, height: 405)); dialog.contentView = page
        let label = PixelTheme.label("", wraps: true), list = NSScrollView(frame: NSRect(x: 0, y: 46, width: 470, height: 305))
        list.hasVerticalScroller = true; list.drawsBackground = false
        label.frame = NSRect(x: 8, y: 4, width: 454, height: 40); page.addSubview(label); page.addSubview(list)
        let done = ClosureButton("선택 완료", kind: .primary) { NSApp.stopModal() }
        done.keyEquivalent = "\r"; done.frame = NSRect(x: 12, y: 361, width: 446, height: 34); page.addSubview(done)
        func fill() {
            let keys = unowned(), sum = keys.reduce(0) { $0 + LookShop.price($1) }, stars = AnimalShop.balance(minutes), look = read(), free = included()
            let words = "\(keys.count)개 · 합계 ★ \(sum.formatted())\n보유 ★ \(stars.formatted())  →  " + (sum > stars ? "★ \((sum - stars).formatted()) 부족" : "구매 후 ★ \((stars - sum).formatted())")
            label.attributedStringValue = PetText.starred(words, font: PixelTheme.font(), color: PixelTheme.ink, align: .center)
            let cells = PixelPage(frame: NSRect(x: 0, y: 0, width: list.contentSize.width, height: max(list.contentSize.height, CGFloat((free.count + keys.count + 2) / 3) * 114 + 8)))
            for (i, k) in free.enumerated() { // free with the theme, shown so the total is clear
                let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % 3) * 146, y: 4 + CGFloat(i / 3) * 114, width: 140, height: 108))
                cell.caption = Wardrobe.title(k); cell.note = "테마에 포함"; cell.worn = true
                if let item = GiftBox.items[k] { cell.image = GiftWindow.picture(item, look, nil, classroom) }
                cells.addSubview(cell)
            }
            for (j, k) in keys.enumerated() {
                let i = j + free.count
                let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % 3) * 146, y: 4 + CGFloat(i / 3) * 114, width: 140, height: 108))
                cell.caption = Wardrobe.title(k); cell.note = AnimalShop.star + LookShop.price(k).formatted(); cell.cross = true
                if let item = GiftBox.items[k] { cell.image = GiftWindow.picture(item, look, nil, classroom) }
                let drop: () -> Void = { [weak self] in self?.undo(k); self?.rebuild(); fill() }
                cell.run = drop; cell.heart = drop; cells.addSubview(cell)
            }
            list.documentView = cells
        }
        fill(); dialog.center(); return dialog
    }
    private func pay(_ amount: Int, _ key: String, _ value: String) throws {
        guard amount <= AnimalShop.balance(minutes), value.count <= 16384 else { throw RoomError("별이 부족하거나 저장 공간이 가득 찼어요.") }
        try Settings.setMany((key, value), AnimalShop.extraWith(0, AnimalShop.unlimited ? 0 : amount))
        Extras.log(key == "rentals" ? "rent" : "outfit", amount)
    }
    private func attempt(_ action: () throws -> Void) {
        do { try action() } catch { PixelAlert.tell(error.localizedDescription) }
        rebuild(keep: "")
    }
    private func rent() {
        let keys = unowned().filter { Wardrobe.costume($0) }, price = keys.reduce(0) { $0 + LookShop.price($1) }
        guard !keys.isEmpty else { return }
        let names = keys.map { Wardrobe.title($0) }.joined(separator: ", ")
        let i = PixelAlert.ask("의상 대여", names + "\n기한이 지나면 자동으로 벗어요.", ["24시간 ★\(price / 10)", "72시간 ★\(price / 5)", "취소"])
        guard i == 0 || i == 1 else { return }
        var rows = Wardrobe.rows.filter { !keys.contains($0[0]) }
        let end = String(Wardrobe.now + (i == 0 ? 86400 : 259200))
        for k in keys { rows.append([k, end, String(LookShop.price(k) * (i + 1) / 10)]) }
        attempt { try pay(price * (i + 1) / 10, "rentals", Wardrobe.pack(rows)) }
    }
    private func sell(_ k: String) {
        let refund = LookShop.paid(k) * 4 / 10
        guard PixelAlert.ask("되팔기", "\(Wardrobe.title(k))을(를) 팔까요?\n구매가의 40%인 ★ \(refund)을 돌려받고 착용은 해제돼요.", ["판매", "취소"]) == 0 else { return }
        attempt {
            try Wardrobe.sell(k)
            if k.hasPrefix("view") || LookShop.worn(custom, read()).contains(k) { undo(k) }
        }
    }
    private func permanent(_ row: [String]) {
        let key = row[0], credit = Int(row[2]) ?? 0, cost = LookShop.price(key) - credit
        guard PixelAlert.ask("대여 내역", "\(Wardrobe.title(key)) · 대여료 ★ \(credit) 차감\n★ \(cost)에 영구 구매할까요?", ["구매", "취소"]) == 0 else { return }
        attempt { try Wardrobe.permanent(key, minutes: minutes) }
    }

    // ---- 내 옷장 ----
    private func load(_ fields: [String]) {
        values = (0..<14).map { Int(fields[$0]) ?? 0 }; ribbon = Int(fields[14]) ?? 0
        for pair in fields.dropFirst(15) {
            let p = pair.components(separatedBy: "=")
            if p.count == 2, let n = Int(p[1]), let cat = Customization.categories.first(where: { $0.key == p[0] && $0.group == "character" }), n == -1 || cat.values.contains(n) {
                custom.slots[cat.key] = Customization.Choice(enabled: n >= 0, value: max(0, n))
            }
        }
    }
    private func saveOutfit(_ i: Int, _ title: String?, rename: Bool) {
        var outfits = Settings.get("outfits").components(separatedBy: "|")
        if !rename && unowned().contains(where: { Wardrobe.costume($0) }) { PixelAlert.tell("입어 본 의상을 먼저 구매하거나 대여해 주세요."); return }
        let prompt = rename ? "새 이름을 적어 주세요." : title != nil ? "이 칸에 지금 코디를 덮어써요." : "코디 이름을 적어 주세요."
        let (alert, field) = AppController.askAlert(prompt, title: "내 옷장", value: title ?? "코디 \(i + 1)", maxLength: 14)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let name = field.stringValue.components(separatedBy: CharacterSet(charactersIn: "|:\n\r=")).joined().trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        var now = (values + [ribbon]).map { String($0) }
        for cat in Customization.categories where cat.group == "character" { now.append("\(cat.key)=\(custom.on(cat.key) ? custom.value(cat.key) : -1)") }
        outfits[i] = name + ":" + (rename ? outfits[i].components(separatedBy: ":").last! : now.joined(separator: ","))
        attempt { try pay(0, "outfits", outfits.joined(separator: "|")) }
    }
    private func buildCloset() -> CGFloat {
        var y: CGFloat = 4
        if closet == 0 {
            for (i, outfit) in Settings.get("outfits").components(separatedBy: "|").enumerated() {
                let fields = outfit.components(separatedBy: ":").last!.components(separatedBy: ",")
                let filled = fields.count >= 15 && fields.prefix(15).allSatisfy { Int($0) != nil }
                let title = filled ? outfit.components(separatedBy: ":")[0] : nil
                let cell = LookCell(frame: NSRect(x: 12, y: y, width: 164, height: 166)); cell.caption = title ?? "빈 칸"; cell.note = filled ? "입어 보기" : "새 코디 저장"
                let wearIt: () -> Void = { [weak self] in self?.load(fields); self?.rebuild(keep: "") }
                let save: () -> Void = { [weak self] in self?.saveOutfit(i, title, rename: false) }
                if filled {
                    let keep = (custom.copy(), values, ribbon); load(fields); let look = read()
                    // The outfit I have on now says so (Windows: the same check).
                    let wearing = keep.1 == values && keep.2 == ribbon && Customization.categories.filter { $0.group == "character" }.allSatisfy { c in
                        keep.0.on(c.key) == custom.on(c.key) && (!custom.on(c.key) || keep.0.value(c.key) == custom.value(c.key)) }
                    (custom, values, ribbon) = keep
                    cell.image = NSImage(size: NSSize(width: 142, height: 112), flipped: true) { r in Self.drawPortrait(r, look, ""); return true }
                    cell.worn = wearing; if wearing { cell.note = "✓ 착용 중" }
                }
                cell.run = filled ? wearIt : save; body.addSubview(cell)
                var buttons: [ClosureButton] = []
                if filled {
                    buttons.append(ClosureButton("입어 보기", wearIt))
                    buttons.append(ClosureButton("이름 변경") { [weak self] in self?.saveOutfit(i, title, rename: true) })
                }
                buttons.append(ClosureButton(filled ? "덮어쓰기" : "현재 코디 저장", save))
                var x = cell.frame.maxX + 12
                for b in buttons { b.setFrameOrigin(NSPoint(x: x, y: y + 4)); body.addSubview(b); x += b.frame.width + 8 } // top, beside the card (Windows: the same)
                y += 176
            }
            let more = ClosureButton("+ 한 칸 추가  ★500") { [weak self] in
                guard let self, PixelAlert.ask("내 옷장", "★ 500에 옷장 한 칸을 추가할까요?", ["구매", "취소"]) == 0 else { return }
                self.attempt { try self.pay(500, "outfits", Settings.get("outfits") + "|") }
            }
            more.setFrameOrigin(NSPoint(x: 12, y: y + 4)); body.addSubview(more)
            return y + 40
        }
        let keys = (closet == 1 ? Wardrobe.active : Wardrobe.sale).filter { GiftBox.items[$0] != nil }.sorted(), look = read()
        if keys.isEmpty {
            let none = PixelTheme.label(closet == 1 ? "대여 중인 상품이 없어요." : "되팔 유료 구매품이 없어요.")
            none.setFrameOrigin(NSPoint(x: 16, y: 12)); body.addSubview(none); return 40
        }
        for (i, k) in keys.enumerated() {
            let cell = LookCell(frame: NSRect(x: 12 + CGFloat(i % 7) * 108, y: y + CGFloat(i / 7) * 114, width: 102, height: 108))
            cell.caption = Wardrobe.title(k); cell.make = { [classroom] in GiftWindow.picture(GiftBox.items[k]!, look, nil, classroom) }
            if closet == 1, let row = Wardrobe.rows.first(where: { $0[0] == k }) {
                let left = max(1, ((Int(row[1]) ?? 0) - Wardrobe.now) / 60)
                cell.note = "\(left)분 · ★\(LookShop.price(k) - (Int(row[2]) ?? 0))"; cell.run = { [weak self] in self?.permanent(row) }
            } else { cell.note = "판매 +★\(LookShop.paid(k) * 4 / 10)"; cell.run = { [weak self] in self?.sell(k) } }
            body.addSubview(cell)
        }
        return y + CGFloat((keys.count + 6) / 7) * 114
    }

    // ---- Drawing ----
    private func read() -> Look {
        let extra = "0" + String(values[7]) + "0" + String(values[9]) + String(values[10]) + "0" + String(values[12]) + String(ribbon)
        // A copy: pictures are drawn later, and a card tries its choice on in `custom` for a moment.
        return custom.copy().legacyLook(Look(girl: values[13] == 1, values[0], values[1], values[2], values[3], values[4], values[5]).withExtras(extra))
    }
    private func previewLook(_ slot: String) -> Look {
        let look = read()
        guard ["hair", "hc", "dye", "glasses", "head", "rb", "ear"].contains(slot), custom.on("hat") else { return look }
        let bare = custom.copy(); bare.slots["hat"]?.enabled = false
        return bare.legacyLook(look)
    }

    /// One desk with its sitter (columns 0..59, rows 0..40 of the drawing, a tall hat included), or the room.
    private func scene(_ size: NSSize, _ look: Look, scale: CGFloat, room: Bool, seated: Bool = false, back: NSColor = AppearanceWindow.paper) -> NSImage {
        let c = look.customization ?? Customization.legacy(look), laptop = Settings.get("laptop") == "1", classroom = self.classroom, view = previewView
        return NSImage(size: size, flipped: true) { rect in
            back.setFill(); rect.fill()
            if room { classroom.drawClassroomPreview(look, in: rect.insetBy(dx: 4, dy: 4), view: view); return true }
            let x = ((size.width - 60 * scale) / 2).rounded(.down), y = ((size.height - 41 * scale) / 2).rounded(.down)
            if c.on("lamp") { Sprites.drawLampGlow(left: x, top: y, scale: scale, lamp: c.value("lamp")) }
            if seated { Sprites.draw(.writeA,look,left:x,top:y,scale:scale,decor:Sprites.Decor(drink:.mug,laptop:laptop,seed:7,lit:true,clock:Sprites.sheetClock,still:true)) }
            else { Sprites.draw(layers:Sprites.displayDesk(look,laptop:laptop),look,left:x,top:y,scale:scale) }
            if c.on("lamp") { Sprites.drawLampPool(left: x, top: y, scale: scale) }
            return true
        }
    }
    private func drawPreview() {
        let size = preview.frame.size
        if group == "sets" {
            preview.image = setID == 0 ? nil : setImage(setID, size, sample: !combined)
            return
        }
        if combined && group != "closet" && group != "friend" { // a set: the character, the room and the desk at once
            let look = read(), quarter = (size.width / 4).rounded(.down), classroom = self.classroom, view = previewView
            let seated = scene(NSSize(width: quarter, height: size.height), look, scale: max(1, min(quarter / 60, size.height / 41).rounded(.down)), room: false, seated: true)
            preview.image = NSImage(size: size, flipped: true) { rect in
                Self.paper.setFill(); rect.fill()
                Self.drawPortrait(NSRect(x: 0, y: 0, width: quarter, height: size.height), look, "")
                classroom.drawClassroomPreview(look, in: NSRect(x: quarter, y: 2, width: quarter * 2, height: size.height - 4), view: view, seated: true)
                seated.draw(in: NSRect(x: quarter * 3, y: 0, width: quarter, height: size.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                return true
            }
            return
        }
        guard group == "character" || group == "closet" || group == "friend" else {
            let scale = max(2, min(((size.width - 16) / 60).rounded(.down), ((size.height - 8) / 41).rounded(.down)))
            preview.image = scene(size, read(), scale: scale, room: group == "classroom"); return
        }
        let slot = detail, look = previewLook(slot), half = (size.width / 2).rounded(.down), label: CGFloat = 22
        // Small things get a close-up over the desk; the rest leave the desk the whole side.
        let mid: CGFloat = ["plate", "aura", "bubble", "head", "ear", "rb", "neck", "badge", "glasses", "shoes"].contains(slot) ? (size.height / 2).rounded(.down) : 0
        let seat = NSRect(x: half + 2, y: mid + 2, width: size.width - half - 4, height: size.height - mid - label - 4)
        let seated = scene(seat.size, look, scale: max(1, min(seat.width / 60, seat.height / 41).rounded(.down)), room: false, seated: true)
        let names = ["plate": "명패", "bubble": "말풍선", "aura": "공부 효과", "shoes": "신발 확대"]
        preview.image = NSImage(size: size, flipped: true) { rect in
            Self.paper.setFill(); rect.fill()
            Self.drawPortrait(NSRect(x: 2, y: 2, width: half - 4, height: size.height - label - 4), look, "")
            seated.draw(in: seat, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            Sprites.color(0xD6BFA0).setFill(); NSRect(x: half, y: 8, width: 1, height: size.height - 16).fill()
            func caption(_ text: String, _ x: CGFloat, _ y: CGFloat) { drawLine(text, font: PixelTheme.font(), color: PixelTheme.ink, in: NSRect(x: x, y: y, width: half, height: label)) }
            if mid > 0 {
                let close = NSRect(x: half + 2, y: 2, width: size.width - half - 4, height: mid - label - 4)
                if slot == "plate" || slot == "bubble" { PetWindow.drawDisplayStyle(slot, look: look, in: close) }
                else if slot == "aura" { Self.drawEffect(close, look) }
                else { Self.drawPortrait(close, look, slot, faceOnly: true) }
                Sprites.color(0xD6BFA0).setFill(); NSRect(x: half + 8, y: mid, width: half - 16, height: 1).fill()
                caption(names[slot] ?? "얼굴 확대", half, mid - label)
            }
            caption("착용 모습", 0, size.height - label); caption("앉은 모습", half, size.height - label)
            return true
        }
    }
    private static func below(_ slot: String) -> Bool { ["bt", "bottom", "bottomDye", "shoes"].contains(slot) }
    /// The character in an area: all of it, or the part a slot is about (Windows: Portrait).
    static func drawPortrait(_ area: NSRect, _ wearing: Look, _ slot: String, faceOnly asked: Bool = false) {
        let faceOnly = asked && !below(slot) // the close-up is of the legs
        let shoulders = faceOnly && ["neck","top","tc","fabric","badge","sl"].contains(slot)
        let head = ["hair","dye","hc","hat","glasses","head","ear","rb"].contains(slot), upper = !faceOnly && !slot.isEmpty && !head && !below(slot)
        // What would hide the thing comes off: a hat over hair, a coat or a scarf over a top.
        let off = shoulders || slot.isEmpty || slot == "hat" ? [] : faceOnly ? ["neck", "badge"] : head ? ["hat"] : upper ? ["outer", "neck", "badge"] : []
        var look = wearing
        if !off.isEmpty {
            let c = (look.customization ?? Customization.legacy(look)).copy()
            for over in off where over != slot { c.slots[over]?.enabled = false }
            look = c.legacyLook(look)
        }
        var crop = NSRect(x: 21, y: slot == "neck" ? 16 : 17, width: 21, height: 14)
        if faceOnly { crop = NSRect(x: 16, y: -5, width: 30, height: 24) }
        else if slot.isEmpty { crop = NSRect(x: 13, y: -7, width: 36, height: 55) }
        else if head { crop = NSRect(x: 16, y: -7, width: 30, height: 26) }
        else if slot == "shoes" { crop = NSRect(x: 22, y: 32, width: 19, height: 10) }
        else if below(slot) { crop = NSRect(x: 22, y: 27, width: 19, height: 15) }
        var layers = Sprites.fittingPose(look,faceOnly:faceOnly && !shoulders,arms:!below(slot))
        if upper { layers = layers.filter { $0.y >= 16 } } // from the neck down: half a face at the edge took a third of the card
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
            if !bounds.isNull { crop = bounds.insetBy(dx:-2,dy:-2) }
        }
        let k = max(1, min(area.width / crop.width, area.height / crop.height).rounded(.down))
        let left = area.minX + ((area.width - crop.width * k) / 2).rounded(.down), top = area.minY + ((area.height - crop.height * k) / 2).rounded(.down)
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: area).addClip()
        Sprites.draw(layers: layers, look, left: left - crop.minX * k, top: top - crop.minY * k, scale: k)
    }
    /// The study effect as it is around a studying head: the head and what surrounds it, without the desk (Windows: DrawEffect).
    private static func drawEffect(_ area: NSRect, _ wearing: Look) {
        let c = (wearing.customization ?? Customization.legacy(wearing)).copy(); c.slots["lamp"]?.enabled = false; c.slots["prop"]?.enabled = false
        let look = c.legacyLook(wearing), crop = NSRect(x: Sprites.dx - 10, y: -3, width: 52, height: 23)
        let k = max(1, min(area.width / crop.width, area.height / crop.height).rounded(.down))
        let left = area.minX + ((area.width - crop.width * k) / 2).rounded(.down), top = area.minY + ((area.height - crop.height * k) / 2).rounded(.down)
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: NSRect(x: left, y: top, width: crop.width * k, height: crop.height * k)).addClip()
        Sprites.draw(layers: Sprites.compose(.writeA, look, decor: Sprites.Decor(seed: 7, still: true)), look, left: left - crop.minX * k, top: top - crop.minY * k, scale: k)
    }
    /// A thing by itself, as big as its card allows, in the shop, the cart and a gift alike; nil for what is seen on someone or only in the room (Windows: Thing).
    static func thing(_ slot: String, _ look: Look, _ size: NSSize) -> NSImage? {
        if slot == "plate" || slot == "bubble" { return NSImage(size: size, flipped: true) { rect in PetWindow.drawDisplayStyle(slot, look: look, in: rect); return true } }
        let c = look.customization ?? Customization.legacy(look), worn = c.worn(slot)
        let time = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 10, minute: 10))!
        let art: [String]?
        switch slot {
        case "desk": art = c.layers("desk").first?.grid ?? Sprites.art("Desk") // no book, cup or bag on it
        case "cup": art = Sprites.drinkArt(look, .mug)
        case "bg", "bagShape", "charm": art = Sprites.bagArt(look)
        case "pen": art = worn.map { Customization.grid($0, "icon") } ?? Sprites.art("Pencil") // one pixel wide in the hand
        case "aura": art = worn.map { Customization.grid($0, "icon") } // one icon of the effect; the whole of it is in the preview
        case "prop": art = c.layers("prop", clock: time, minutes: 10).first?.grid // a timer with its hand
        case "clock": art = worn.map { Customization.grid($0) } ?? Sprites.clockGrid(10, 10)
        default: art = slot == "theme" || productGroup(slot) == "character" ? nil : worn.map { Customization.grid($0) }
        }
        guard let grid = art, let top = grid.first, !top.isEmpty else { return nil }
        let layers = [Sprites.Layer(grid, 0, 0)] + (slot == "charm" ? c.layers("charm") : []) // where it hangs on my bag
        let w = CGFloat(layers.map { $0.x + $0.grid[0].count }.max()!), h = CGFloat(layers.map { $0.y + $0.grid.count }.max()!)
        let k = max(1, min(size.width / w, size.height / h).rounded(.down))
        let x = ((size.width - w * k) / 2).rounded(.down), y = ((size.height - h * k) / 2).rounded(.down)
        return NSImage(size: size, flipped: true) { _ in
            if slot == "clock" { c.drawClock(look, x, y, k, time) } else { Sprites.draw(layers: layers, look, left: x, top: y, scale: k) }
            return true
        }
    }
    /// The choice tried on in a small picture: the character's head and body, the desk, or the room.
    private func thumb(_ o: Option, _ section: Option) -> NSImage {
        let made = Self.productGroup(Self.slot(o.key ?? section.key)), compact = ["fabric", "bottomDye"].contains(Self.slot(section.key))
        let size = made != "character" ? LookCell.widePicture : compact ? LookCell.compactPicture : LookCell.picture
        if let key = o.key, key.hasPrefix("view"), let view = Int(key.dropFirst(4)) {
            return NSImage(size: size, flipped: true) { _ in Sprites.drawWindow(Int(size.width), Int(size.height), sky: 2, season: 1, left: 0, top: 0, scale: 1, scene: view); return true }
        }
        let keep = (custom.copy(), values, ribbon)
        o.apply()
        defer { (custom, values, ribbon) = keep }
        let slot = Self.slot(o.key ?? section.key), look = read()
        if slot == "hand" { return scene(size, look, scale: 1, room: false, seated: true, back: .clear) }
        // Drawn at the card's own size on its own colour: scaled down they lost rows of pixels, and their ground showed as a box.
        if let thing = Self.thing(slot, look, size) { return thing }
        if made == "classroom" { return classroom.roomPicture(size, look, slot) }
        if made == "desk" { return scene(size, look, scale: 1, room: false, back: .clear) }
        return NSImage(size: size, flipped: true) { rect in Self.drawPortrait(rect, look, slot == "aura" ? "hair" : slot, faceOnly: slot == "skin"); return true }
    }

    private func apply() {
        let pending = unowned()
        if !pending.isEmpty && applyButton.title == "적용" { rebuild(); return }
        if !LookShop.buy(pending, minutes: minutes, views: views) { rebuild(); return }
        selected = read(); applied = true; NSApp.stopModal()
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    // Self-test hooks.
    var testCells: [LookCell] { body.subviews.compactMap { $0 as? LookCell } }
    var testPreview: NSImage? { preview.image }
    var testApply: ClosureButton { applyButton }
    var testStatus: String { status.stringValue }
    var testSelected: Look { selected }
    func testGroup(_ g: String, part p: Int = 0, display d: Int = 0, closet c: Int = 0) {
        group = g; setID = 0; part = p; display = d; closet = c
        if g != "closet" {
            let sections = parts()[p].sections
            detail = Self.slot(sections[min(d, sections.count - 1)].options.last?.key)
        }
        rebuild()
    }
    func testPartTitles() -> [String] { parts().map { $0.title } }
    func testReset() { reset() }
    func testApplyNow() { apply() }
    func testOwned(_ on: Bool) { ownedOnly.state = on ? .on : .off; rebuild() }
    func testTheme(_ set: Int) { trySet(set) }
    var testUnowned: [String] { self.unowned() }
    var testIncluded: [String] { included() }
    func testWearFriend() { if let peer = friend { wear(peer); rebuild() } }
    func testCart() -> NSWindow { cartWindow() }
    static func choose(_ classroom: PetWindow, minutes: Int = 0, friend: Look? = nil, tab: String = "sets") -> Look? {
        let window = AppearanceWindow(classroom.look, classroom: classroom, minutes: minutes, friend: friend)
        if friend == nil && tab.hasPrefix("try:") { window.tryOn(String(tab.dropFirst(4))) } else if friend == nil && tab != "sets" { window.open(tab) }
        NSApp.activate(ignoringOtherApps: true); NSApp.runModal(for: window); window.orderOut(nil)
        return window.applied ? window.selected : nil
    }
}
private final class CartWindow: NSWindow, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    override func cancelOperation(_ sender: Any?) { NSApp.stopModal() }
}
