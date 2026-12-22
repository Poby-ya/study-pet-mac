import AppKit

/// The owner's record of what was said in one room, newest first (Windows: RoomLogWindow). People are told apart by their
/// account, not by nickname. Another room starts afresh: its own lines, no person or words kept.
final class RoomLogWindow: NSWindow, NSTextFieldDelegate {
    private let me: String, load: (String) async throws -> [Room.LogEntry]
    private let which = PixelPopUp(frame: NSRect(x: 40, y: 14, width: 150, height: 28), pullsDown: false)
    private let person = PixelPopUp(frame: NSRect(x: 244, y: 14, width: 170, height: 28), pullsDown: false)
    private let words = PixelField(frame: NSRect(x: 466, y: 12, width: 180, height: 32)), caption = PixelTheme.label("방")
    private var typedOnly: ClosureButton!, notMe: ClosureButton!, table: PixelTable!
    private let status = PixelTheme.label("", color: PixelTheme.quiet)
    private var entries: [Room.LogEntry] = [], people: [(uid: String, name: String)] = [], owned: [(id: String, name: String)] = []
    private var senders: [String] = [] // of the lines on screen
    private var shown = "", turn = 0 // the room these lines are from; a reply for a room left meanwhile is dropped
    private(set) var room = ""
    var rows: [[String]] { table.rows }
    var names: [String] { person.itemTitles }

    init(me: String, load: @escaping (String) async throws -> [Room.LogEntry]) {
        self.me = me; self.load = load
        super.init(contentRect: NSRect(x: 0, y: 0, width: 760, height: 520), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        title = "메시지 내역"; isReleasedWhenClosed = false; dressPixel(); contentMinSize = NSSize(width: 680, height: 320)
        let page = PixelPage(frame: NSRect(x: 0, y: 0, width: 760, height: 520)); contentView = page
        func put(_ v: NSView, _ x: CGFloat, _ y: CGFloat) { v.setFrameOrigin(NSPoint(x: x, y: y)); page.addSubview(v) }
        put(caption, 16, 20); page.addSubview(which); put(PixelTheme.label("사람"), 208, 20); page.addSubview(person); put(PixelTheme.label("검색"), 430, 20); page.addSubview(words)
        which.setAccessibilityLabel("방"); person.setAccessibilityLabel("사람"); words.setAccessibilityLabel("검색"); words.delegate = self
        which.target = self; which.action = #selector(pickRoom); person.target = self; person.action = #selector(refill)
        typedOnly = ClosureButton("직접 쓴 말만", checkbox: true) { [weak self] in self?.refill() }; put(typedOnly, 16, 52)
        notMe = ClosureButton("나 제외", checkbox: true) { [weak self] in self?.refill() }; put(notMe, typedOnly.frame.maxX + 8, 52)
        table = PixelTable(frame: NSRect(x: 14, y: 90, width: 732, height: 392), columns: [(title: "시간", width: 100), (title: "누가 → 누구에게", width: 220), (title: "내용", width: 400)])
        table.ink = { [weak self] row, column in column == 1 ? self.map { Self.nameColor($0.senders[row]) } : nil } // one colour per sender, so a person's lines are easy to follow
        table.autoresizingMask = [.width, .height]; page.addSubview(table)
        status.frame = NSRect(x: 16, y: 490, width: 720, height: 20); status.autoresizingMask = [.width, .minYMargin]; page.addSubview(status)
        center()
    }

    private func titles(_ box: PixelPopUp, _ list: [String], _ at: Int) { // addItem(withTitle:) would drop a second room of the same name
        box.removeAllItems(); for text in list { box.menu?.addItem(NSMenuItem(title: text, action: nil, keyEquivalent: "")) }
        box.selectItem(at: at); box.needsDisplay = true
    }
    /// The rooms that are mine now, from the server. The one on screen gone from them: the window goes too.
    func allow(_ now: [(id: String, name: String)], _ wanted: String = "") {
        owned = now; let id = !wanted.isEmpty ? wanted : room.isEmpty && now.count == 1 ? now[0].id : room // one left: nothing to choose
        let at = owned.firstIndex { $0.id == id }
        if at == nil, !id.isEmpty || now.isEmpty { room = ""; close(); return }
        titles(which, owned.map { RoomManagerWindow.called($0.name) }, at ?? -1)
        which.isHidden = owned.count < 2; caption.isHidden = which.isHidden
        if at == nil { status.stringValue = "볼 방을 위에서 골라 주세요."; return }
        if id != room || shown != id { go(id) }
    }
    @objc private func pickRoom() { let at = which.indexOfSelectedItem; if owned.indices.contains(at) { go(owned[at].id) } }
    func go(_ id: String) {
        turn += 1; let mine = turn; room = id; clear()
        title = "메시지 내역 · " + RoomManagerWindow.called(owned.first { $0.id == id }?.name ?? ""); status.stringValue = "불러오는 중…"
        Task { @MainActor in
            do { let loaded = try await load(id); if mine == turn { shown = id; fill(loaded) } }
            catch let error as RoomError where error.refused { if mine == turn { room = ""; close() } } // no longer mine to read
            catch { if mine == turn { status.stringValue = "불러오지 못했어요: " + describe(error) } }
        }
    }
    /// No connection to check whose room this is: the lines go until there is one (allow reads them again).
    func lock() { if !shown.isEmpty { turn += 1; clear(); status.stringValue = "연결이 끊겨 잠갔어요. 다시 연결되면 열려요." } }
    override func close() { turn += 1; clear(); super.close() }
    private func clear() { shown = ""; entries = []; people = []; person.removeAllItems(); person.needsDisplay = true; words.stringValue = ""; table.rows = [] }

    private func fill(_ loaded: [Room.LogEntry]) {
        entries = loaded; var newest: [String: String] = [:] // the newest name each account used
        for e in loaded { for (uid, name) in [(e.from, e.name), (e.to, e.toName)] where !uid.isEmpty { newest[uid] = name } }
        people = newest.map { (uid: $0.key, name: $0.value) }.sorted { ($0.name, $0.uid) < ($1.name, $1.uid) }
        titles(person, ["모두"] + people.map { label($0.uid, $0.name) }, 0); refill()
    }
    /// Two people of one nickname carry the end of their account id.
    private func label(_ uid: String, _ name: String) -> String {
        let twin = !uid.isEmpty && people.contains { $0.name == name && $0.uid != uid }
        return twin ? "\(name) (\(uid.suffix(4)))" : name
    }
    func controlTextDidChange(_ note: Notification) { refill() }
    private static let when: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.dateFormat = "M/d HH:mm"; return f }()
    @objc private func refill() {
        let at = person.indexOfSelectedItem - 1, who = people.indices.contains(at) ? people[at].uid : nil, find = words.stringValue.trimmingCharacters(in: .whitespaces)
        let typed = typedOnly.state == .on, others = notMe.state == .on
        let lines = entries.reversed().filter { e in
            if let who, e.from != who, e.to != who { return false }
            if typed && !e.typed { return false }
            if others && (e.from == me || e.to == me) { return false }
            return find.isEmpty || e.message.range(of: find, options: .caseInsensitive) != nil
        }
        senders = lines.map(\.from)
        table.rows = lines.map { e in
            let at = Self.when.string(from: Date(timeIntervalSince1970: Double(e.at) / 1000))
            return [at, "● " + label(e.from, e.name) + " → " + label(e.to, e.toName), e.message]
        }
        if !shown.isEmpty { status.stringValue = "쪽지는 7일, 나머지는 \(Room.logDays)일 · \(lines.count)개" + (lines.count < entries.count ? " / 전체 \(entries.count)개" : "") }
    }
    private static let dots = [0xD04A6A, 0x3A7AC0, 0x2E8A5A, 0xB06A10, 0x7A4AB0, 0x1A8A9A]
    static func nameDot(_ uid: String) -> Int { Int(uid.utf16.reduce(Int32(0)) { $0 &* 31 &+ Int32($1) } & 0x7FFF_FFFF) % dots.count } // the same colour as on Windows
    private static func nameColor(_ uid: String) -> NSColor { Sprites.color(dots[nameDot(uid)]) }
    func choose(person name: String) { person.selectItem(withTitle: name); refill() } // the self-test's hand
}

/// The owner's card for one join request, bottom-right without taking focus: who it is, and 승인 / 거절 / 나중에 (Windows: RequestCard).
final class RequestCard: NSPanel {
    private var buttons: [ClosureButton] = []
    /// true: approve, false: reject, nil: decide later. The card stays when it answers false.
    var decided: @MainActor (Bool?) async -> Bool = { _ in true } // it touches windows
    init(_ request: JoinRequest, room: String, near: NSRect) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating; hidesOnDeactivate = false; isReleasedWhenClosed = false; hasShadow = true; title = "가입 요청"; isOpaque = false; backgroundColor = .clear
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        let page = PixelCard(); var y: CGFloat = 16
        let head = PixelTheme.label(room.isEmpty ? "방에 들어오고 싶대요" : room + "에\n들어오고 싶대요", wraps: true)
        head.frame = NSRect(x: 16, y: y, width: 268, height: room.isEmpty ? 18 : 36); page.addSubview(head); y = head.frame.maxY + 8
        for (what, value) in [("닉네임", request.name), ("이름", request.realName), ("추천인", request.referrer)] {
            let l = PixelTheme.label(what, font: PixelTheme.smallFont(), color: PixelTheme.quiet); l.setFrameOrigin(NSPoint(x: 16, y: y)); page.addSubview(l)
            let v = PixelTheme.label(value); v.lineBreakMode = .byTruncatingTail; v.frame = NSRect(x: 80, y: y - 1, width: 204, height: 18); page.addSubview(v); y += 22
        }
        y += 8; var x: CGFloat = 16
        func choice(_ text: String, _ kind: PixelKind, _ answer: Bool?) {
            let b = ClosureButton(text, kind: kind) { [weak self] in self?.decide(answer) }
            b.setFrameOrigin(NSPoint(x: x, y: y)); page.addSubview(b); buttons.append(b); x = b.frame.maxX + 8
        }
        choice("승인", .good, true); choice("거절", .danger, false); choice("나중에", .normal, nil)
        setContentSize(NSSize(width: 300, height: y + 48)); page.frame = NSRect(x: 0, y: 0, width: 300, height: y + 48); contentView = page
        let area = (NSScreen.screens.first { $0.frame.intersects(near) } ?? NSScreen.main)?.visibleFrame ?? .zero
        setFrameOrigin(NSPoint(x: max(area.minX, min(near.maxX, area.maxX) - frame.width), y: min(max(near.minY, area.minY), area.maxY - frame.height)))
    }
    override var canBecomeKey: Bool { false }
    private func decide(_ answer: Bool?) {
        buttons.forEach { $0.isEnabled = false }
        Task { @MainActor in if await decided(answer) { orderOut(nil) } else { buttons.forEach { $0.isEnabled = true } } }
    }
}
