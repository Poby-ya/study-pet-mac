import AppKit

/// The owner's rooms as a column each: who sits there, join requests, invites, names (Windows: RoomManager). Only rooms the
/// server says are mine are here; losing the last one closes the window.
final class RoomManagerWindow: NSWindow {
    private let door: Invite, me: String, token: () async throws -> String
    private let columns = FlippedView(), scroll = NSScrollView(), status = PixelTheme.label("", color: PixelTheme.quiet)
    private var tools: [ClosureButton] = []
    private var rooms: [Room.Info] = []
    private var busy = false, locked = false
    var openLog: (String) -> Void = { _ in }, openRequests: (String) -> Void = { _ in }, waiting: (String) -> Int = { _ in 0 }, roomsChanged: () -> Void = {}

    init(_ door: Invite, me: String, token: @escaping () async throws -> String) {
        self.door = door; self.me = me; self.token = token
        super.init(contentRect: NSRect(x: 0, y: 0, width: 880, height: 520), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        title = "방 관리"; isReleasedWhenClosed = false; dressPixel(); contentMinSize = NSSize(width: 400, height: 420)
        let page = PixelPage(frame: NSRect(x: 0, y: 0, width: 880, height: 520)); contentView = page
        var x: CGFloat = 14
        tools = [ClosureButton("+ 방 추가") { [weak self] in self?.addRoom() }, ClosureButton("새로고침") { [weak self] in self?.reload() }]
        for b in tools { b.setFrameOrigin(NSPoint(x: x, y: 14)); page.addSubview(b); x = b.frame.maxX + 8 }
        let hint = PixelTheme.label("친구를 고른 뒤 ‘다른 방에 추가·옮기기’를 누르면 여러 방에 넣을 수 있어요.", font: PixelTheme.smallFont(), color: PixelTheme.quiet)
        hint.setFrameOrigin(NSPoint(x: x + 6, y: 24)); page.addSubview(hint)
        scroll.frame = NSRect(x: 8, y: 56, width: 864, height: 428); scroll.autoresizingMask = [.width, .height]
        scroll.hasHorizontalScroller = true; scroll.autohidesScrollers = true; scroll.drawsBackground = false; scroll.documentView = columns; page.addSubview(scroll)
        status.frame = NSRect(x: 16, y: 492, width: 840, height: 20); status.autoresizingMask = [.width, .minYMargin]; page.addSubview(status)
        center()
    }
    static func called(_ name: String) -> String { name.isEmpty ? "이름 없는 방" : name }

    /// No connection to check whose rooms these are: nothing to read or press until there is.
    func lock() {
        guard !locked else { return }
        rooms = []; columns.subviews.forEach { $0.removeFromSuperview() } // names and rooms go with the right to see them
        locked = true; scroll.isHidden = true; tools.forEach { $0.isEnabled = false }; status.stringValue = "연결이 끊겨 잠갔어요. 다시 연결되면 열려요."
    }
    /// The rooms that are mine now: read again only when that differs from what is on screen.
    func allow(_ mine: [(id: String, name: String)]) {
        if locked { locked = false; scroll.isHidden = false; tools.forEach { $0.isEnabled = true }; reload() }
        else if !rooms.isEmpty, Set(mine.map(\.id)) != Set(rooms.map(\.id)) { reload() }
    }
    func reload() { run("", nil) }

    /// One change on the server, then the rooms as they are now.
    private func run(_ trouble: String, _ change: ((String) async throws -> Void)?) {
        guard !busy else { return }
        busy = true; if rooms.isEmpty { status.stringValue = "불러오는 중…" }
        Task { @MainActor in
            defer { busy = false }
            if let change {
                do { let token = try await self.token(); try await change(token) }
                catch { PixelAlert.tell(trouble + "\n\n" + describe(error)) }
            }
            do {
                let token = try await self.token(), loaded = try await Room.loadMine(door, me: me, token: token)
                if !locked { show(loaded) }
            }
            catch let error as RoomError where error.refused { rooms = []; close() } // none of them is mine any more
            catch { status.stringValue = "불러오지 못했어요: " + describe(error) }
        }
    }

    func show(_ loaded: [Room.Info]) {
        rooms = loaded
        columns.subviews.forEach { $0.removeFromSuperview() }
        let height = max(340, scroll.contentSize.height - 8); var x: CGFloat = 6
        for (i, room) in rooms.enumerated() {
            let c = column(room, first: i == 0, height: height)
            c.setFrameOrigin(NSPoint(x: x, y: 0)); columns.addSubview(c); x = c.frame.maxX + 12
        }
        columns.frame = NSRect(x: 0, y: 0, width: max(x, scroll.contentSize.width), height: height)
        status.stringValue = "방 \(rooms.count)개 · \(Set(rooms.flatMap(\.people).map(\.uid)).count)명"
    }
    private func column(_ room: Room.Info, first: Bool, height: CGFloat) -> NSView {
        let view = FlippedView(frame: NSRect(x: 0, y: 0, width: 240, height: height)); var y: CGFloat = 4
        func put(_ v: NSView, _ h: CGFloat, at top: CGFloat) { v.frame = NSRect(x: 0, y: top, width: 240, height: h); view.addSubview(v) }
        let name = PixelTheme.label(Self.called(room.name)); name.lineBreakMode = .byTruncatingTail; put(name, 18, at: y); y += 19
        let tags = [first ? "초대 코드 방" : "", room.entry ? "기본 입장" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        put(PixelTheme.label(tags, font: PixelTheme.smallFont(), color: PixelTheme.quiet), 16, at: y); y += 21
        let settings = ClosureButton("방 설정 ▾") {}; put(settings, 32, at: y); y += 38
        settings.runFromButton { [weak self] b in self?.settings(room, below: b) }
        let asked = waiting(room.id)
        if asked > 0 { put(ClosureButton("가입 요청 \(asked)건", kind: .primary) { [weak self] in self?.openRequests(room.id) }, 32, at: y); y += 38 }
        let table = PixelTable(frame: NSRect(x: 0, y: y, width: 240, height: height - y - 84), columns: [(title: "", width: 230)])
        table.rows = room.people.map { [$0.name + ($0.uid == me ? " (나)" : "")] }; table.table.setAccessibilityLabel(room.name + " 방에 앉은 사람"); view.addSubview(table)
        let picked: () -> (uid: String, name: String)? = { [weak self, weak table] in
            if let row = table?.selected { return room.people[row] }
            self?.status.stringValue = "먼저 이 방에서 친구 이름을 골라 주세요."; return nil
        }
        put(ClosureButton("이 방에서 제외") { [weak self] in
            guard let self, let person = picked() else { return }
            guard PixelAlert.ask("방 관리", "\(person.name) 님을 ‘\(Self.called(room.name))’에서 뺄까요?", ["이 방에서 제외", "취소"]) == 0 else { return }
            self.run("제외하지 못했어요.") { try await Room.removeAccess(self.door, me: self.me, person.uid, from: room.id, token: $0) }
        }, 32, at: height - 76)
        let other = ClosureButton("다른 방에 추가·옮기기") {}; other.isEnabled = rooms.count > 1; put(other, 32, at: height - 38)
        other.runFromButton { [weak self] b in if let person = picked() { self?.transfer(person, room, below: b) } }
        return view
    }

    private func settings(_ room: Room.Info, below view: NSView) {
        let menu = NSMenu(); menu.autoenablesItems = false
        menu.addItem(ClosureMenuItem("이 방 메시지 내역") { [weak self] in self?.openLog(room.id) }); menu.addItem(.separator())
        menu.addItem(ClosureMenuItem("이름 바꾸기…") { [weak self] in self?.rename(room) })
        menu.addItem(ClosureMenuItem("기본 입장 방으로 지정", on: room.entry, enabled: !room.entry) { [weak self] in
            guard let self else { return }
            self.run("기본 입장 방을 바꾸지 못했어요.") { try await Room.setEntry(self.door, room.id, token: $0) }
        })
        menu.addItem(ClosureMenuItem("이 방 초대 코드 복사") { [weak self] in
            guard let self else { return }
            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(self.door.withRoom(room.id).code, forType: .string)
            self.status.stringValue = "‘\(Self.called(room.name))’ 초대 코드를 복사했어요. 이 코드로 온 요청은 이 방에 떠요."
        })
        PixelTheme.showMenu(menu, below: view)
    }
    private func transfer(_ person: (uid: String, name: String), _ room: Room.Info, below view: NSView) {
        let menu = NSMenu(); menu.autoenablesItems = false; let others = rooms.filter { $0.id != room.id }
        for to in others {
            let there = to.people.contains { $0.uid == person.uid }
            menu.addItem(ClosureMenuItem("‘\(Self.called(to.name))’에도 추가" + (there ? " (이미 있어요)" : ""), enabled: !there) { [weak self] in
                guard let self else { return }
                self.run("추가하지 못했어요.") { try await Room.grant(self.door, me: self.me, person.uid, from: room.id, to: to.id, token: $0) }
            })
        }
        if person.uid != me { // I sit in every room of mine, so only friends move
            menu.addItem(.separator())
            for to in others {
                menu.addItem(ClosureMenuItem("‘\(Self.called(to.name))’로 옮기기…") { [weak self] in
                    guard let self else { return }
                    let sure = PixelAlert.ask("방 관리", "\(person.name) 님을 ‘\(Self.called(room.name))’에서 ‘\(Self.called(to.name))’로 옮길까요?", ["옮기기", "취소"])
                    if sure == 0 { self.run("옮기지 못했어요.") { try await Room.move(self.door, me: self.me, person.uid, from: room.id, to: to.id, token: $0) } }
                })
            }
        }
        PixelTheme.showMenu(menu, below: view)
    }

    private func named(_ prompt: String, _ title: String, _ value: String) -> String {
        let (alert, field) = AppController.askAlert(prompt, title: title, value: value, maxLength: 20)
        return alert.runModal() == .alertFirstButtonReturn ? Room.cleanName(field.stringValue, max: 20) : ""
    }
    private func rename(_ room: Room.Info) {
        let name = named("방 이름을 적어 주세요. (20자까지)", "방 이름 바꾸기", room.name)
        guard !name.isEmpty, name != room.name else { return }
        run("이름을 바꾸지 못했어요.") { [door, roomsChanged] in try await Room.rename(door, room.id, name, token: $0); roomsChanged() }
    }
    private func addRoom() {
        let name = named("새 방 이름을 적어 주세요. (20자까지)", "방 추가", "\(rooms.count + 1)반")
        guard !name.isEmpty else { return }
        run("방을 만들지 못했어요.") { [door, me, roomsChanged] in try await Room.createRoom(door.withRoom(Room.randomId(20)), me: me, token: $0, name: name); roomsChanged() }
    }
}
