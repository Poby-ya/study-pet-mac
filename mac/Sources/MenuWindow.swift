import AppKit

/// One place in the app the whole menu can take me to, from Shared/menu.json (the Windows app reads the same file).
struct Feature {
    var id = "", title = "", words = "", note = "", under = "", when = "", part = "", same = ""
    /// The one it is searched and pinned as: a row that only repeats another place in a second group is not found twice.
    var key: String { same.isEmpty ? id : same }
    var group = 0, game = -1
    /// Only for whoever owns a room / turns something on or off on the spot.
    var owner = false, isSwitch = false
    var path: String { Features.groups[group].title + (under.isEmpty ? "" : " › " + under) }
}

enum Features {
    /// The first of each group are its shortcuts on the front page; they never move.
    static let front = 3
    private static let file: [String: Any] = {
        guard let url = Bundle.main.url(forResource: "menu", withExtension: "json"), let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return root
    }()
    private static let inks: [Character: NSColor] = {
        var out: [Character: NSColor] = [:]
        for (key, value) in file["palette"] as? [String: String] ?? [:] {
            if let letter = key.first, let rgb = Int(value, radix: 16) { out[letter] = Sprites.color(rgb) }
        }
        return out
    }()
    static let groups: [(title: String, icon: [String])] = (file["groups"] as? [[String: Any]] ?? []).map { ($0["title"] as? String ?? "", $0["icon"] as? [String] ?? []) }
    static let all: [Feature] = {
        var out: [Feature] = []
        for item in file["items"] as? [[String: Any]] ?? [] {
            func of(_ key: String) -> String { item[key] as? String ?? "" }
            out.append(Feature(id: of("id"), title: of("title"), words: of("words"), note: of("note"), under: of("under"), when: of("when"), part: of("part"), same: of("same"),
                               group: item["group"] as? Int ?? 0, owner: item["owner"] != nil, isSwitch: item["switch"] != nil))
        }
        guard let duel = out.first(where: { $0.id == "duel" }) else { return out }
        for (i, title) in DuelGame.TITLES.enumerated() {
            out.append(Feature(id: "game\(i)", title: title, words: "대결 게임 종목", note: "이 종목이 골라진 1대1 화면으로 가요. 상대를 보고 직접 신청해요.", under: duel.title, group: duel.group, game: i))
        }
        return out
    }()
    static func find(_ id: String) -> Feature? { all.first { $0.id == id } }

    static func plain(_ text: String) -> String { String(text.lowercased().filter { !$0.isWhitespace && $0 != "·" && $0 != "×" }) }
    /// By name, old names, tabs and everyday words, whatever the case and the spaces; the closest names first.
    static func search(_ query: String, _ shown: (Feature) -> Bool) -> [Feature] {
        let whole = plain(query)
        if whole.isEmpty { return [] }
        let words = query.split(whereSeparator: { $0.isWhitespace }).map { plain(String($0)) }.filter { !$0.isEmpty }
        func rank(_ f: Feature) -> Int {
            let title = plain(f.title), all = title + "|" + plain(f.words), far = all + "|" + plain(f.path)
            if title == whole { return 0 }
            if title.hasPrefix(whole) { return 1 }
            if title.contains(whole) { return 2 }
            if all.contains(whole) { return 3 }
            if words.allSatisfy({ all.contains($0) }) { return 4 }
            return words.allSatisfy({ far.contains($0) }) ? 5 : -1
        }
        let found = all.filter { $0.same.isEmpty && shown($0) }.enumerated().map { (at: $0.offset, rank: rank($0.element), feature: $0.element) }.filter { $0.rank >= 0 }
        return found.sorted { ($0.rank, $0.at) < ($1.rank, $1.at) }.map { $0.feature } // sorted(by:) need not keep equal ranks in order
    }

    static func picture(_ rows: [String], _ scale: CGFloat = 2) -> NSImage {
        let width = rows.map { $0.count }.max() ?? 1
        return NSImage(size: NSSize(width: CGFloat(width) * scale, height: CGFloat(max(1, rows.count)) * scale), flipped: true) { _ in
            for (y, row) in rows.enumerated() {
                for (x, letter) in row.enumerated() {
                    if let ink = inks[letter] { ink.setFill(); NSRect(x: CGFloat(x) * scale, y: CGFloat(y) * scale, width: scale, height: scale).fill() }
                }
            }
            return true
        }
    }
    /// The favourites' bookmark: never a star, which is money here.
    static let bookmark = ["kkkkkkk", "krrrrrk", "krrrrrk", "krrrrrk", "krrrrrk", "krrkrrk", "krk.krk", "kk...kk"]

    // ---- My favourites: ids and their order only, for this account on this device --------------------------------
    private static func pinKey(_ account: String) -> String { "menuPins." + (account.isEmpty ? "local" : account) }
    static func pins(_ account: String) -> [String] {
        // What was pinned before I joined any room goes to the first account I get, once.
        let before = Settings.get(pinKey(""))
        if !account.isEmpty && Settings.get(pinKey(account)).isEmpty && !before.isEmpty { try? Settings.setMany((pinKey(account), before), (pinKey(""), "")) }
        var out: [String] = []
        for id in Settings.get(pinKey(account)).components(separatedBy: ",").compactMap({ find($0)?.key }) where !out.contains(id) { out.append(id) }
        return out
    }
    static func pin(_ account: String, _ id: String, _ on: Bool) throws {
        var list = pins(account).filter { $0 != id }
        if on { list.append(id) }
        // "-" is an emptied list: different from one never used, which may take over the local one.
        try Settings.set(pinKey(account), list.isEmpty ? "-" : list.joined(separator: ","))
    }
}

struct MenuRow {
    var id = "", title = "", note = "", state = ""
    var feature: Feature? = nil
    var run: () -> Void = {}
}

/// What the whole menu asks the app.
struct MenuHost {
    var status: () -> String = { "" }, account: () -> String = { "" }
    var shown: (Feature) -> Bool = { _ in true }
    /// 켜짐·꺼짐 of a switch, or what waits there (새 쪽지 2개).
    var state: (String) -> String = { _ in "" }
    var open: (String) -> Void = { _ in }
    var friends: () -> [(id: String, name: String, status: String)] = { [] }
    var friend: (String) -> [MenuRow] = { _ in [] }
    var friendPhoto: (String) -> Void = { _ in }
    /// 알림: how things stand now, and its switches.
    var alarmNote: () -> String = { "" }
}

/// 전체 메뉴: search, my favourites, six groups with three fixed shortcuts each. The desk's 메뉴 button, the right-click menus
/// and the menu bar all open this one window. Finding something never buys, deletes, invites or changes the study (Windows: MenuWindow.cs).
final class MenuWindow: NSWindow, NSWindowDelegate, NSTextFieldDelegate {
    private let host: MenuHost
    private let status = PixelTheme.label("", font: PixelTheme.smallFont(15), color: Sprites.color(0xEEF2E6))
    let query = PixelField(frame: NSRect(x: 0, y: 0, width: 200, height: 32))
    private let paper = PixelPage(), head = MenuBand(), scroll = NSScrollView(), document = FlippedView()
    private let caption = PixelTheme.label("기능 검색"), hint = PixelTheme.label("묶음 이름을 누르면 기능을 더 보고 고정할 수 있어요.", font: PixelTheme.smallFont(15), color: MenuWindow.muted)
    private var homeButton: ClosureButton!, helpButton: ClosureButton!
    private var live: Timer?
    private var back: [(page: String, query: String, down: CGFloat, focus: String)] = []
    private(set) var page = ""
    private var drawn = "", said = "", editing = false, everyPin = false, wide: CGFloat = 0
    static let muted = Sprites.color(0x6E5A48)

    init(_ host: MenuHost) {
        self.host = host
        super.init(contentRect: NSRect(x: 0, y: 0, width: 704, height: 596), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        title = "전체 메뉴 · 공부 친구"; isReleasedWhenClosed = false; delegate = self; dressPixel(); autorecalculatesKeyViewLoop = true
        contentMinSize = NSSize(width: 300, height: 360); contentView = paper
        homeButton = ClosureButton("처음으로") { [weak self] in self?.home() }
        helpButton = ClosureButton("사용 설명서") { [weak self] in self?.host.open("help") }
        status.alignment = .right; status.lineBreakMode = .byTruncatingTail; hint.lineBreakMode = .byTruncatingTail
        query.delegate = self; query.placeholderString = "사진, 자리, 코드, 땅따먹기"; query.setAccessibilityLabel("기능 검색")
        scroll.drawsBackground = false; scroll.hasVerticalScroller = true; scroll.scrollerStyle = .legacy; scroll.autohidesScrollers = true; scroll.documentView = document
        for v in [head, status, caption, query, homeButton!, scroll, hint, helpButton!] as [NSView] { paper.addSubview(v) }
        arrange(); draw(0, ""); center(); makeFirstResponder(query)
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common); live = timer
    }
    func windowWillClose(_ notification: Notification) { live?.invalidate(); live = nil }
    func windowDidResize(_ notification: Notification) { arrange(); if wide != paper.bounds.width { again() } } // only the width moves the columns

    private func arrange() {
        let w = paper.bounds.width, h = paper.bounds.height
        head.frame = NSRect(x: 0, y: 0, width: w, height: 44)
        status.frame = NSRect(x: 120, y: 13, width: max(0, w - 134), height: 20)
        caption.setFrameOrigin(NSPoint(x: 14, y: 61))
        homeButton.setFrameOrigin(NSPoint(x: w - 14 - homeButton.frame.width, y: 53))
        let left = caption.frame.maxX + 8
        query.frame = NSRect(x: left, y: 52, width: max(60, homeButton.frame.minX - 8 - left), height: 32)
        helpButton.setFrameOrigin(NSPoint(x: w - 14 - helpButton.frame.width, y: h - 40))
        hint.frame = NSRect(x: 14, y: h - 33, width: max(0, helpButton.frame.minX - 22), height: 20)
        scroll.frame = NSRect(x: 0, y: 92, width: w, height: max(60, h - 92 - 48))
    }

    // ---- Where I am ------------------------------------------------------------------------------------------------
    private func go(_ to: String) {
        back.append((page, query.stringValue, down, focused))
        editing = false; turn(to, page == "search" ? "" : query.stringValue, 0, "")
        point(rows.first)
    }
    private func turn(_ to: String, _ words: String, _ at: CGFloat, _ focus: String) {
        page = to; if query.stringValue != words { query.stringValue = words } // set from here, the field does not report a change
        draw(at, focus)
    }
    func goBack() {
        if editing { editing = false; draw(0, "편집"); return }
        guard let at = back.popLast() else { home(); return }
        turn(at.page, at.query, at.down, at.focus)
        if focused.isEmpty { makeFirstResponder(query) }
    }
    func home() { back = []; editing = false; turn("", "", 0, ""); makeFirstResponder(query) }
    func controlTextDidChange(_ note: Notification) {
        editing = false; back = []; page = Features.plain(query.stringValue).isEmpty ? "" : "search"; draw(0, "")
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        if textView.hasMarkedText() { return false } // the word being composed takes the key
        switch command {
        case #selector(NSResponder.cancelOperation(_:)): escape()
        case #selector(NSResponder.insertNewline(_:)): first()
        case #selector(NSResponder.moveDown(_:)): point(rows.first)
        default: return false
        }
        return true
    }
    /// Return in the search box: straight to the closest one; a switch is only pointed at.
    private func first() {
        guard page == "search", let best = Features.search(query.stringValue, host.shown).first else { return }
        if best.isSwitch { point(rows.first) } else { press(best) }
    }
    func press(_ f: Feature) {
        if !host.shown(f) { again(); return } // the right to it has gone since it was drawn
        if ["alarm", "photo", "friends", "friendphoto"].contains(f.id) { go(f.id) }
        else { host.open(f.id); if isVisible { again() } }
    }
    /// Esc: the word being composed (macOS keeps that one), then the search, this page, the menu. Never the study.
    override func cancelOperation(_ sender: Any?) { escape() }
    private func escape() {
        if (query.currentEditor() as? NSTextView)?.hasMarkedText() == true { return }
        if query.currentEditor() != nil && !query.stringValue.isEmpty { home() }
        else if !page.isEmpty || editing { goBack() }
        else { performClose(nil) }
    }

    // ---- Drawing ---------------------------------------------------------------------------------------------------
    private var down: CGFloat { scroll.contentView.bounds.minY }
    private var focused: String { (firstResponder as? PixelButton).flatMap { $0.isDescendant(of: document) ? $0.identifier?.rawValue : nil } ?? "" }
    private func every(_ view: NSView) -> [NSView] { view.subviews.flatMap { [$0] + every($0) } }
    var rows: [MenuRowButton] { every(document).compactMap { $0 as? MenuRowButton } }
    var buttons: [PixelButton] { every(document).compactMap { $0 as? PixelButton } }
    private func point(_ row: NSView?) { if let row { makeFirstResponder(row) } }
    /// Anything shown changed: rights, a room, a switch, favourites, a friend's state.
    private func signature() -> String {
        var parts = [page, query.stringValue, "\(editing)", host.account(), Features.pins(host.account()).joined(separator: ","), host.alarmNote()]
        parts += Features.all.filter(host.shown).map { $0.id + host.state($0.id) }
        if page.hasPrefix("friend") { parts += host.friends().map { $0.id + $0.name + $0.status } }
        return parts.joined(separator: "|")
    }
    func refresh() {
        let now = host.status()
        if now != said { said = now; status.stringValue = now }
        if signature() != drawn { again() }
    }
    private func again() { draw(down, focused) }

    private func make(_ text: String, _ id: String, _ kind: PixelKind = .normal, on: Bool = false, _ run: @escaping () -> Void) -> ClosureButton {
        let b = ClosureButton(text, kind: kind, run); b.identifier = NSUserInterfaceItemIdentifier(id); b.state = on ? .on : .off
        return b
    }
    private func draw(_ at: CGFloat, _ focus: String) {
        said = host.status(); status.stringValue = said; wide = paper.bounds.width
        // A friend who has left, or a page I no longer may see: back to the front.
        if page.hasPrefix("friend:"), !host.friends().contains(where: { "friend:" + $0.id == page }) { page = "friends" }
        if let held = firstResponder as? NSView, held.isDescendant(of: document) { makeFirstResponder(nil) }
        document.subviews.forEach { $0.removeFromSuperview() }
        // Room for the scroll bar is always kept, so it never comes and goes with the words' wrapping.
        let width = max(220, paper.bounds.width - 28 - NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy))
        var y: CGFloat = 6
        func put(_ v: NSView, _ gap: CGFloat = 8) { v.setFrameOrigin(NSPoint(x: 14, y: y)); document.addSubview(v); y += v.frame.height + gap }
        if page.isEmpty { put(favourites(width), 14); put(tiles(width)) } else { list(width, put) }
        document.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: max(y + 4, scroll.contentSize.height))
        scroll.contentView.scroll(to: NSPoint(x: 0, y: max(0, min(at, document.frame.height - scroll.contentSize.height)))); scroll.reflectScrolledClipView(scroll.contentView)
        if !focus.isEmpty, let b = buttons.first(where: { $0.identifier?.rawValue == focus }) { makeFirstResponder(b) }
        drawn = signature()
    }

    private func favourites(_ width: CGFloat) -> NSView {
        let box = PixelCard(); box.setAccessibilityLabel("즐겨찾기")
        let mark = NSImageView(image: Features.picture(Features.bookmark)); mark.frame = NSRect(x: 12, y: 12, width: 14, height: 16); box.addSubview(mark)
        let title = PixelTheme.label("즐겨찾기"); title.setFrameOrigin(NSPoint(x: 32, y: 12)); box.addSubview(title)
        let pins = Features.pins(host.account()).compactMap { Features.find($0) }.filter(host.shown)
        var left = title.frame.maxX + 12, top: CGFloat = 5; let line: CGFloat = 38
        if width < 430 { left = 10; top += 34 }
        let edit = make(editing ? "편집 완료" : "편집", editing ? "편집 완료" : "편집", .chip) { [unowned self] in self.editing.toggle(); self.draw(self.down, self.editing ? "편집 완료" : "편집") }
        edit.setFrameSize(NSSize(width: edit.frame.width, height: 32)); edit.setFrameOrigin(NSPoint(x: width - edit.frame.width - 10, y: 6))
        var y = top
        // Side by side from the top; how many lines that takes.
        func lay(_ chips: [ClosureButton]) -> Int {
            var x = left, lines = 1; y = top
            for b in chips {
                if x > left && x + b.frame.width > (y < 30 ? edit.frame.minX - 6 : width - 8) { x = left; y += line; lines += 1 }
                b.setFrameOrigin(NSPoint(x: x, y: y + 1)); x += b.frame.width + 6
            }
            return lines
        }
        let all: [ClosureButton] = pins.map { f in
            let state = host.state(f.id)
            let b = make(f.title + (editing ? " ×" : !state.isEmpty && !f.isSwitch ? " · " + state : ""), "pin:" + f.id, .chip) { [unowned self] in
                if !self.editing { self.press(f); return }
                self.pin(f, false); self.draw(self.down, "편집 완료")
            }
            b.setAccessibilityLabel(editing ? f.title + " 즐겨찾기 해제" : f.title)
            b.setFrameSize(NSSize(width: min(width - 20, b.frame.width), height: 32))
            return b
        }
        var chips = all
        if lay(all) > 2 && !editing { // two lines, so the six groups below stay in sight; every one while editing
            var n = everyPin ? all.count : all.count - 1
            repeat {
                let more = make(everyPin ? "접기" : "더보기 +\(all.count - n)", "pins", .chip) { [unowned self] in self.everyPin.toggle(); self.draw(self.down, "pins") }
                more.setFrameSize(NSSize(width: more.frame.width, height: 32))
                chips = Array(all.prefix(n)) + [more]; n -= 1
            } while lay(chips) > 2 && !everyPin && n > 0
        }
        chips.forEach { box.addSubview($0) }
        if pins.isEmpty {
            let words = PixelTheme.label("묶음이나 검색 결과에서 원하는 기능 옆의 ‘고정’을 눌러 보세요.", font: PixelTheme.smallFont(15), color: Self.muted, wraps: true)
            let room = width - left - 8, tall = ceil(words.sizeThatFits(NSSize(width: room, height: 1000)).height)
            words.frame = NSRect(x: left, y: y + 6, width: room, height: tall); box.addSubview(words); y += max(0, tall - 22)
        }
        if !pins.isEmpty || editing { box.addSubview(edit) }
        box.setFrameSize(NSSize(width: width, height: y + line + 6))
        return box
    }

    private func tiles(_ width: CGFloat) -> NSView {
        let columns = width >= 600 ? 3 : width >= 400 ? 2 : 1, gap: CGFloat = 10
        let across = ((width - gap * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down), tall: CGFloat = 180 // the name, three features and the air around them
        let rows = (Features.groups.count + columns - 1) / columns
        let all = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: CGFloat(rows) * (tall + gap)))
        for (g, group) in Features.groups.enumerated() {
            let left = CGFloat(g % columns) * (across + gap), top = CGFloat(g / columns) * (tall + gap)
            let card = PixelCard(frame: NSRect(x: left, y: top, width: across, height: tall))
            let name = make(group.title, "group:\(g)", .tab) { [unowned self] in self.go("group:\(g)") }
            name.picture = Features.picture(group.icon); name.beside = true; name.setAccessibilityLabel(group.title + " 전체 보기")
            name.frame = NSRect(x: 8, y: 8, width: across - 16, height: 40); card.addSubview(name)
            for (i, f) in Features.all.filter({ $0.group == g }).prefix(Features.front).enumerated() {
                let b = make(f.title, f.id) { [unowned self] in self.press(f) }
                let top = 54 + CGFloat(i) * 40
                b.frame = NSRect(x: 8, y: top, width: across - 16, height: 36); card.addSubview(b)
            }
            all.addSubview(card)
        }
        return all
    }

    private func list(_ width: CGFloat, _ put: (NSView, CGFloat) -> Void) {
        var title = "", note = "", rows: [MenuRow] = []
        func of(_ f: Feature, path: Bool) -> MenuRow {
            MenuRow(id: f.id, title: f.title, note: (path ? f.path + "\n" : "") + f.note, state: host.state(f.id), feature: f, run: { [unowned self] in self.press(f) })
        }
        if page == "search" {
            rows = Features.search(query.stringValue, host.shown).map { of($0, path: true) }; title = "검색 결과 \(rows.count)개"
            if rows.isEmpty { note = "찾는 기능이 없어요. 더 짧은 말로 찾아보세요." }
        } else if page.hasPrefix("group:"), let g = Int(page.dropFirst(6)), Features.groups.indices.contains(g) {
            title = Features.groups[g].title
            let mine = Features.all.filter { $0.group == g && $0.game < 0 && host.shown($0) }
            for part in [["", "화면과 알림"], ["내 정보와 실행"], ["계정과 업데이트"]] { rows += mine.filter { part.contains($0.part) }.map { of($0, path: false) } }
        } else if page == "photo" {
            title = "사진 찍기"
            rows = [MenuRow(id: "selfphoto", title: "혼자 찍기", note: "네 컷 사진이나 프로필 사진", run: { [unowned self] in self.host.open("selfphoto") }),
                    MenuRow(id: "friendphoto", title: "친구와 찍기", note: "함께 찍을 친구 고르기", run: { [unowned self] in self.go("friendphoto") })]
        } else if page == "alarm" {
            title = "알림"; note = host.alarmNote()
            rows = [MenuRow(id: "focus", title: "집중 모드", note: "움직임을 줄여요. 대결 초대는 받아요.", state: host.state("focus"), run: { [unowned self] in self.host.open("focus"); self.again() }),
                    MenuRow(id: "quiet", title: host.state("quiet") == "꺼짐" ? "1시간 동안 알림 끄기" : "알림 다시 켜기", note: "부르기와 소식을 띄우지 않아요. 대결 초대도 차단해요.", state: host.state("quiet"), run: { [unowned self] in self.host.open("quiet"); self.again() })]
        } else if page == "friends" || page == "friendphoto" {
            let photo = page == "friendphoto"; title = photo ? "함께 찍을 친구" : "친구 목록"
            for f in host.friends() {
                rows.append(MenuRow(id: f.id, title: f.name, note: f.status, run: { [unowned self] in if photo { self.host.friendPhoto(f.id) } else { self.go("friend:" + f.id) } }))
            }
            if rows.isEmpty {
                note = "아직 같은 방 친구가 없어요. 방에 들어가거나 친구를 초대해 보세요."
                rows = ["join", "waiting", "code"].compactMap { Features.find($0) }.filter(host.shown).map { of($0, path: false) }
            }
        } else if page.hasPrefix("friend:"), let who = host.friends().first(where: { "friend:" + $0.id == page }) {
            title = who.name; note = who.status; rows = host.friend(who.id)
        }
        let bar = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: 34))
        let up = make(back.last?.page.isEmpty != false ? "‹ 전체 메뉴" : "‹ 뒤로", "‹", .chip) { [unowned self] in if self.page == "search" { self.home() } else { self.goBack() } }
        up.setFrameSize(NSSize(width: up.frame.width, height: 32)); bar.addSubview(up)
        let name = PixelTheme.label(title); name.lineBreakMode = .byTruncatingTail
        name.frame = NSRect(x: up.frame.maxX + 10, y: 8, width: max(0, width - up.frame.maxX - 10), height: 18); bar.addSubview(name)
        put(bar, 10)
        if !note.isEmpty {
            let words = PixelTheme.label(note, font: PixelTheme.smallFont(15), wraps: true)
            words.setFrameSize(NSSize(width: width, height: ceil(words.sizeThatFits(NSSize(width: width, height: 2000)).height))); put(words, 10)
        }
        var part = ""
        for row in rows {
            if page.hasPrefix("group:"), let p = row.feature?.part, !p.isEmpty, p != part {
                part = p; let l = PixelTheme.label(p, color: Sprites.color(0x2F5D50)); put(l, 6)
            }
            put(line(row, width), 6)
        }
        if page == "search" && rows.isEmpty { put(make("검색어 지우고 전체 보기", "clear") { [unowned self] in self.home() }, 6) }
    }

    /// A name, what it does under it, how it stands at the right; beside it 고정 or 해제.
    private func line(_ row: MenuRow, _ width: CGFloat) -> NSView {
        guard let f = row.feature else { return MenuRowButton(row, width) }
        let on = Features.pins(host.account()).contains(f.key)
        let pin = make(on ? "해제" : "고정", "pin:" + f.id, .chip, on: on) { [unowned self] in self.pin(f, !on); self.draw(self.down, "pin:" + f.id) }
        pin.setAccessibilityLabel(f.title + (on ? " 즐겨찾기 해제" : " 즐겨찾기 고정"))
        let b = MenuRowButton(row, width - 64)
        let both = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: b.frame.height))
        pin.frame = NSRect(x: width - 58, y: ((b.frame.height - 36) / 2).rounded(.down), width: 58, height: 36)
        both.addSubview(b); both.addSubview(pin)
        return both
    }
    private func pin(_ f: Feature, _ on: Bool) {
        do { try Features.pin(host.account(), f.key, on) } catch { PixelAlert.tell("저장하지 못했어요.\n" + error.localizedDescription) }
    }
}

/// The green band across the top of the whole menu.
private final class MenuBand: NSView {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0x2F5D50).setFill(); bounds.fill()
        drawLine("전체 메뉴", font: PixelTheme.font(18), color: .white, in: NSRect(x: 14, y: 0, width: 110, height: bounds.height), align: .left)
    }
}

final class MenuRowButton: PixelButton {
    let row: MenuRow
    private let inner: CGFloat, tall: CGFloat
    init(_ row: MenuRow, _ width: CGFloat) {
        self.row = row; inner = width - 24
        tall = row.note.isEmpty ? 0 : ceil(Self.words(row.note).boundingRect(with: NSSize(width: width - 24, height: 5000), options: [.usesLineFragmentOrigin]).height)
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: max(40, 16 + tall + (tall > 0 ? 24 : 18))))
        title = ""; identifier = NSUserInterfaceItemIdentifier(row.id); target = self; action = #selector(clicked)
        setAccessibilityLabel(row.title + (row.state.isEmpty ? "" : " · " + row.state)); setAccessibilityHelp(row.note.replacingOccurrences(of: "\n", with: " "))
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    @objc private func clicked() { row.run() }
    private static func words(_ text: String) -> NSAttributedString { NSAttributedString(string: text, attributes: [.font: PixelTheme.smallFont(15), .foregroundColor: MenuWindow.muted]) }
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let sunk: CGFloat = cell?.isHighlighted == true ? 4 : 0
        let top = ((bounds.height - 4 - 16 - (tall > 0 ? tall + 4 : 0)) / 2).rounded(.down) + sunk
        let small = PixelTheme.smallFont(15), side = row.state.isEmpty ? 0 : ceil(textWidth(row.state, small)) + 2
        drawLine(row.title, font: PixelTheme.font(), color: PixelTheme.ink, in: NSRect(x: 12, y: top, width: inner - side - 6, height: 16), align: .left)
        drawLine(row.state, font: small, color: row.state == "꺼짐" ? MenuWindow.muted : Sprites.color(0x2F5D50), in: NSRect(x: 12 + inner - side, y: top, width: side, height: 16), align: .right)
        if tall > 0 { Self.words(row.note).draw(with: NSRect(x: 12, y: top + 20, width: inner, height: tall), options: [.usesLineFragmentOrigin]) }
    }
}
