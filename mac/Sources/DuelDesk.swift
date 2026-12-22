import AppKit

/// 지금 대결할 수 있는 친구 한 사람.
struct DuelFriend {
    var id = "", name = "", roomName = ""
    var channel: Room
    var pet: Animal? = nil
}

/// 대결에 필요한, 앱이 알려 주는 것들.
struct DuelHost {
    var rooms: () -> StudyRooms? = { nil }
    var me: () -> String = { "" }, device: () -> String = { "" }, name: () -> String = { "" }
    var pet: () -> Animal? = { nil }
    /// 1시간 알림 끄기. 신청이 와도 알리지 않고 조용히 거둡니다.
    var quiet: () -> Bool = { false }
    /// 연결한 다른 기기를 쓰는 중: 신청은 그 기기가 받습니다.
    var away: () -> Bool = { false }
    /// 신청 카드가 뜰 곳 가까이(화면 좌표).
    var near: () -> NSRect? = { nil }
    /// 첫 카운트다운과 최종 결과. 이 기기의 대결 때문에 멈춘 공부만 다시 잽니다.
    var begun: (String) -> Void = { _ in }, ended: (String) -> Void = { _ in }
    /// "수학 · 자동 일시정지", "수학 공부를 다시 시작했어요", 또는 이 대결과 상관없으면 빈 글.
    var study: () -> String = { "" }
}

/// 1대1 대결의 신청·수락·진행. 창(DuelWindow)이 닫혀 있거나 가려져 있어도 대결은 여기서 계속 갑니다. Windows: DuelDesk.cs.
final class DuelDesk {
    let host: DuelHost
    private(set) var window: DuelWindow?
    private(set) var link: DuelLink?
    private(set) var peer: DuelFriend?
    /// 끝난 판: 종목, 내 점수, 상대 점수, 결과(1 이김, 2 짐, 3 비김).
    private(set) var played: [(game: Int, mine: String, theirs: String, result: Int)] = []
    private var card: DuelCard?
    private var begun = false, ended = false, answering = false, gone = false
    var retry: UInt64 = 3_000_000_000
    private(set) var sending = false
    private var clock: Timer?
    static let blocked = "지금은 대결을 신청할 수 없어요"
    static let closed = "무료 사용 한도에 가까워져 새 대결 신청을 잠시 쉬어요"
    static let withdrawn = "수락 전이라 초대를 취소했어요. 공부 시간과 전적은 그대로예요"

    init(_ host: DuelHost) { self.host = host }
    /// 수락이 서버에 가는 동안도 바쁜 것입니다: 그 사이의 내 신청과 다른 신청은 거둡니다.
    var busy: Bool { answering || link.map { !$0.game.done() } ?? false }

    private func startClock() {
        if clock != nil { return }
        let timer = Timer(timeInterval: 0.015, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(timer, forMode: .common); clock = timer
    }
    private func stopClock() { clock?.invalidate(); clock = nil }

    /// 같은 방에 접속해 있고 이 컴퓨터 버전으로 대결할 수 있는 친구. 방을 여럿 같이 써도 한 번만, 칠판에 보이는 방을 먼저.
    func friends(only: Room? = nil) -> [DuelFriend] {
        guard let rooms = host.rooms() else { return [] }
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let ids = Set(rooms.byRoom.flatMap { $0.members }.map(\.id)).subtracting([host.me()])
        return ids.compactMap { id -> DuelFriend? in
            guard let s = rooms.shared(id).first(where: { (only == nil || $0.channel === only) && Self.able($0.mate, $0.latest, now) }) else { return nil }
            return DuelFriend(id: s.mate.id, name: s.mate.name, roomName: s.name, channel: s.channel, pet: s.mate.animal)
        }.sorted { $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name }
    }
    static func able(_ m: Member, _ latest: Int64, _ now: Int64) -> Bool { DuelLink.able(m.version) && (Room.isHere(m, latest) || Room.atDesktop(m, now: now)) }

    func open(_ friend: String = "", game: Int = -1) {
        if window == nil {
            let w = DuelWindow(self)
            w.closed = { [weak self] in self?.window = nil; if self?.link == nil { self?.stopClock() } }
            window = w; w.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        if !busy && (!friend.isEmpty || game >= 0) { window?.choose(friend, game) }
        startClock()
    }

    func openScores() { open(); if !busy { window?.showScores() } }
    /// Why a friend picked first cannot be challenged now; "" when they can.
    func reason(_ id: String) -> String {
        if friends().contains(where: { $0.id == id }) { return "" }
        let now = Int64(Date().timeIntervalSince1970 * 1000), seen = host.rooms()?.shared(id) ?? []
        if seen.isEmpty { return "지금은 같은 방에 없어요" }
        if seen.contains(where: { $0.mate.phone && Room.isHere($0.mate, $0.latest) }) { return "휴대폰으로 공부 중이라 대결할 수 없어요" }
        if !seen.contains(where: { Room.isHere($0.mate, $0.latest) || Room.atDesktop($0.mate, now: now) }), seen.contains(where: { Room.onStandby($0.mate, now: now) }) { return "지금 휴대폰만 보고 있어서 대결할 수 없어요" }
        return seen.contains { Room.isHere($0.mate, $0.latest) || Room.onStandby($0.mate, now: now) } ? "친구의 앱이 새 버전이면 대결할 수 있어요" : "지금 자리를 비웠어요"
    }

    @MainActor func invite(_ friend: DuelFriend, best: Int, order: [Int]) async -> String {
        if busy || sending { return "" }
        // 목록을 연 뒤에 방을 나갔거나 앱을 껐을 수 있습니다.
        guard let now = friends().first(where: { $0.id == friend.id }) else { return Self.blocked }
        sending = true; defer { sending = false }
        if await DuelLink.closed(now.channel) { shut = true; return Self.closed }
        do {
            let next = try await DuelLink.invite(now.channel, device: host.device(), me: host.me(), friend: now.id, best: best, order: order)
            // 답을 기다리는 사이 다른 대결을 수락했으면 이 신청은 거둡니다.
            if busy { next.dispose(); await DuelLink.cancel(now.channel, next.meta); return "" }
            if let c = card {
                if c.meta.host != now.id { hush() } // 다른 친구의 신청을 두고 새로 신청하면 그 신청은 거절입니다
                else if c.meta.id < next.meta.id { next.dispose(); await DuelLink.cancel(now.channel, next.meta); return Self.first(now.name) } // 서로 동시에: invited와 같은 규칙
                else { closeCard() }
            }
            begin(next, now)
            return ""
        } catch {
            guard (error as? RoomError)?.refused == true else { return "연결을 확인하고 다시 신청해 주세요" }
            return await DuelLink.closed(now.channel) ? Self.closed : Self.blocked
        }
    }

    private func begin(_ next: DuelLink, _ friend: DuelFriend) {
        link?.dispose(); link = next; peer = friend; begun = false; ended = false; settled = 0; played = []
        let mine = host.pet(), me = host.name().isEmpty ? "나" : host.name()
        next.game.petPx = next.side == 0 ? DuelPets.pixels(mine, friend.pet) : DuelPets.pixels(friend.pet, mine)
        next.game.names = next.side == 0 ? [me, friend.name] : [friend.name, me]
        remember(next); startClock()
        window?.follow()
    }

    // ---- 받은 신청 -----------------------------------------------------------------------------------------------
    func invited(_ channel: Room, _ from: String, _ id: String, _ at: Int64) {
        if id.isEmpty { if card?.channel === channel { closeCard() }; return }
        if host.away() || at + DuelLink.inviteMs <= DuelLink.now { return }
        if link?.meta.id == id || card?.meta.id == id { return }
        Task { @MainActor in
            guard let meta = try? await DuelLink.read(channel, id), meta.guest == self.host.me(), meta.host == from else { return }
            // 서로 동시에 신청했으면 번호가 앞선 쪽 하나만 남습니다. 두 기기가 같은 번호를 보므로 같은 쪽을 고릅니다.
            if let crossing = self.link, crossing.side == 0, crossing.phase == 0, crossing.peer == from, !self.host.quiet() {
                if crossing.meta.id < id { return }
                let name = self.peer?.name ?? "친구"
                self.leave(); self.window?.news(Self.first(name))
            }
            // 여러 방을 같이 쓰면 신청이 온 그 방으로 봅니다.
            // 이유는 알려 주지 않습니다: 알림을 껐거나, 겨루는 중이거나, 버전이 달라도 신청자에게는 같은 말이 보입니다.
            guard !self.host.quiet(), !self.busy, meta.version == DuelGame.RULES, let friend = self.friends(only: channel).first(where: { $0.id == from }) else {
                await DuelLink.cancel(channel, meta); return
            }
            // 다른 방에서 온 앞 신청은 거절하고, 같은 방이면 신청한 사람이 이미 거둔 것입니다.
            if let last = self.card, last.channel !== channel { self.hush() } else { self.closeCard() }
            let shown = DuelCard(channel, meta, friend, near: self.host.near())
            shown.answered = { [weak self] yes in
                guard let self, let c = self.card else { return }
                self.closeCard(); self.answer(c, yes)
            }
            self.card = shown; shown.orderFrontRegardless(); self.startClock()
        }
    }
    private static func first(_ name: String) -> String { name + DuelCard.particle(name) + " 먼저 신청했어요. 책상 옆 초대장을 확인해 주세요" }
    private func closeCard() { card?.finish(); card = nil }
    /// 알림을 끄는 순간 열려 있던 신청도 닫습니다.
    func hush() {
        guard let c = card else { return }
        closeCard(); Task { @MainActor in await DuelLink.cancel(c.channel, c.meta) }
    }
    private func answer(_ c: DuelCard, _ yes: Bool) {
        Task { @MainActor in
            if !yes { await DuelLink.cancel(c.channel, c.meta); return }
            self.answering = true; defer { self.answering = false }
            do { self.begin(try await DuelLink.accept(c.channel, device: self.host.device(), c.meta), c.friend); self.open() }
            catch {
                let refused = (error as? RoomError)?.refused == true, shut = refused ? await DuelLink.closed(c.channel) : false
                self.open(); self.window?.news(!refused ? "연결을 확인해 주세요. 수락하지 못했어요" : shut ? Self.closed : "신청이 이미 끝났어요")
            }
        }
    }

    // ---- 진행 ----------------------------------------------------------------------------------------------------
    private var settled = 0
    func frame() {
        if let c = card { if host.quiet() || host.rooms()?.channel(c.meta.room) == nil { hush() } // 신청한 방에서 나왔으면 초대장도 거둡니다
            else if c.meta.at + DuelLink.inviteMs <= DuelLink.now { closeCard() } }
        if let link {
            link.frame()
            let g = link.game
            if !ended {
                // 판 점수는 다음 판으로 넘어가면 사라지므로 끝난 순간 적어 둡니다.
                if g.loaded >= 0 && g.settledCount > g.loaded && settled != g.loaded + 1 {
                    settled = g.loaded + 1
                    let r = (g.ot[g.loaded * 2] - 1) % 4
                    played.append((g.game, g.finalText(link.side), g.finalText(1 - link.side), r == 3 ? 3 : r == link.side + 1 ? 1 : 2))
                }
                if !begun && g.begun() && !g.done() { begun = true; host.begun(link.meta.id) }
                if g.done() {
                    ended = true; remember(nil)
                    if begun || g.fn[DuelGame.FWHY] != DuelGame.CANCEL { host.ended(link.meta.id); if let window { window.finished() } else { drop() } } // 기권하며 창을 닫았으면 보여 줄 결과가 없습니다
                    else {
                        let waiting = !g.accepted, name = peer?.name ?? "친구"
                        drop(); window?.news(waiting ? Self.blocked : name + DuelCard.particle(name) + " 시작 전에 대결을 취소했어요. 기록은 남지 않아요")
                    }
                } else if g.fn[DuelGame.FWHY] == 0 && link.phase == 0 && link.meta.at + DuelLink.inviteMs + 2000 < DuelLink.now { leave(); window?.news("답이 없어 신청을 닫았어요") }
                else if !begun { stillTogether(link) }
            }
        } else if card == nil && window == nil { stopClock() }
        let phase = link?.phase ?? 0
        if window != nil && (phase == 0 || phase == 8) && ProcessInfo.processInfo.systemUptime - askedShut > (link != nil && phase == 0 ? 5 : 60) { askShut() }
        window?.frameTick()
    }
    /// 시작 전에 둘 중 하나가 신청한 방을 나가면 취소합니다. 고른 상대와 종목은 그대로 둡니다.
    private var apart = 0.0
    private func stillTogether(_ link: DuelLink) {
        let now = ProcessInfo.processInfo.systemUptime, rooms = host.rooms(), here = rooms?.channel(link.meta.room) != nil
        if here, let there = rooms?.channel(link.meta.room), rooms?.shared(link.peer).contains(where: { $0.channel === there }) == true { apart = 0; return }
        if apart == 0 { apart = now }
        if now - apart < 2 { return }
        let name = peer?.name ?? "친구"
        apart = 0; leave(); window?.news(here ? name + DuelCard.particle(name) + " 방을 나가 초대를 취소했어요" : "신청한 방에서 나와 초대를 취소했어요")
    }

    // ---- 무료 한도 -----------------------------------------------------------------------------------------------
    /// 새 신청을 받지 않는 중. 둘러보기·연습·전적·진행 중인 대결은 그대로입니다. 풀려도 신청을 저절로 보내지 않습니다.
    private(set) var shut = false
    private var askedShut = -61.0, askingShut = false
    func askShut() {
        guard !askingShut, let rooms = host.rooms(), let channel = rooms.choices.compactMap({ rooms.channel($0.id) }).first else { return }
        askingShut = true; askedShut = ProcessInfo.processInfo.systemUptime
        Task { @MainActor in
            defer { self.askingShut = false }
            let now = await DuelLink.closed(channel)
            if now != self.shut { self.shut = now; self.window?.shifted() }
            // 닫힌 뒤에는 서버가 수락을 받지 않습니다. 그래서 지금 수락이 없으면 취소해도 되고, 이미 있으면 그 대결은 끝까지 합니다.
            guard now, let mine = self.link, mine.side == 0, mine.phase == 0, (try? await DuelLink.accepted(channel, mine.meta.id)) == false,
                  self.link === mine, mine.phase == 0 else { return }
            self.leave(); self.window?.news(Self.withdrawn)
        }
    }
    /// 시작 전이면 기록 없는 취소, 시작했으면 기권입니다.
    func leave() {
        guard let link else { return }
        if link.game.done() { drop(); return }
        if link.game.begun() { link.game.wantQuit = true; return }
        if let channel = host.rooms()?.channel(link.meta.room) ?? peer?.channel { let meta = link.meta; Task { @MainActor in await DuelLink.cancel(channel, meta) } }
        drop()
    }
    func drop() { link?.dispose(); link = nil; settled = 0; remember(nil) }

    // ---- 앱을 다시 켰을 때 ------------------------------------------------------------------------------------------
    private func remember(_ link: DuelLink?) {
        if link != nil || !Settings.get("duelNow").isEmpty { try? Settings.set("duelNow", link.map { "\($0.meta.room)|\($0.meta.id)|\($0.side)" } ?? "") }
    }
    /// 대결 중에 앱이 꺼졌다 켜졌으면 30초 안에는 같은 대결로 돌아갑니다. 그 사이 끝났으면 결과만 확인합니다.
    func restore(_ tries: Int = 0) {
        if gone || link != nil { return }
        let parts = Settings.get("duelNow").components(separatedBy: "|")
        guard parts.count == 3 else { host.ended(""); return } // 끝난 대결의 멈춤만 남아 있으면 풀어 줍니다
        let there = host.rooms()?.channel(parts[0])
        Task { @MainActor in
            var found: DuelMeta?, read = false
            if let there {
                do { found = try await DuelLink.read(there, parts[1]); read = true }
                catch { read = (error as? RoomError)?.refused == true } // 거절: 이미 지워진 대결
            }
            if self.gone || self.link != nil { return }
            // 연결이 없으면 될 때까지, 그 방이 안 보이면 열 번까지 다시 봅니다. 그냥 두면 공부가 멈춘 채로 남습니다.
            if !read && (there != nil || tries < 10) { try? await Task.sleep(nanoseconds: self.retry); self.restore(tries + 1); return }
            guard let meta = found, let channel = there else { self.remember(nil); self.host.ended(parts[1]); return }
            let side = parts[2] == "0" ? 0 : 1, other = side == 0 ? meta.guest : meta.host
            guard (side == 0 ? meta.host : meta.guest) == self.host.me() else { self.remember(nil); return }
            let mate = self.host.rooms()?.shared(other).first?.mate
            self.begin(DuelLink(channel, meta, side), DuelFriend(id: other, name: mate?.name ?? "친구", channel: channel, pet: mate?.animal))
            self.open()
        }
    }
    func dispose() { gone = true; stopClock(); closeCard(); link?.dispose(); window?.forceClose() }
}

/// 받은 신청: 책상 옆에 뜨고 키보드를 뺏지 않습니다. 그래서 다른 창에서 누른 Return이 수락이 되지 않습니다.
final class DuelCard: NSPanel {
    let channel: Room, meta: DuelMeta, friend: DuelFriend
    var answered: (Bool) -> Void = { _ in }
    private var tick: Timer?
    private let left = PixelTheme.label("60초 안에 답해 주세요", font: PixelTheme.smallFont())

    init(_ channel: Room, _ meta: DuelMeta, _ friend: DuelFriend, near: NSRect?) {
        self.channel = channel; self.meta = meta; self.friend = friend
        super.init(contentRect: NSRect(x: 0, y: 0, width: 320, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating; hidesOnDeactivate = false; isReleasedWhenClosed = false; hasShadow = true; title = "1대1 신청"
        isOpaque = false; backgroundColor = .clear
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        let page = PixelCard(); var y: CGFloat = 14
        func add(_ text: String, _ font: NSFont) {
            let l = PixelTheme.label(text, font: font, wraps: true); l.preferredMaxLayoutWidth = 292
            l.frame = NSRect(x: 14, y: y, width: 292, height: ceil(l.sizeThatFits(NSSize(width: 292, height: 1000)).height)); page.addSubview(l); y = l.frame.maxY + 6
        }
        add("\(friend.name)\(Self.particle(friend.name)) \(meta.what)\(Self.object(meta.what)) 신청했어요", PixelTheme.font())
        for line in Self.lines(meta, friend.roomName) { add(line, PixelTheme.smallFont()) }
        left.frame = NSRect(x: 14, y: y, width: 292, height: 14); page.addSubview(left); y += 22
        var x: CGFloat = 14
        for (text, yes) in [("수락", true), ("거절", false)] {
            let b = ClosureButton(text, kind: yes ? .good : .normal) { [weak self] in self?.answered(yes) }
            b.frame = NSRect(x: x, y: y, width: 96, height: 32); page.addSubview(b); x += 104
        }
        setContentSize(NSSize(width: 320, height: y + 46)); page.frame = NSRect(x: 0, y: 0, width: 320, height: y + 46); contentView = page
        let area = (near.flatMap { r in NSScreen.screens.first { $0.frame.intersects(r) } } ?? NSScreen.main)?.visibleFrame ?? .zero
        let corner = near.map { NSPoint(x: $0.maxX, y: $0.minY) } ?? NSPoint(x: area.maxX, y: area.minY)
        setFrameOrigin(NSPoint(x: max(area.minX, min(corner.x, area.maxX) - frame.width), y: min(max(corner.y, area.minY), area.maxY - frame.height)))
        count()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.count() }
        RunLoop.main.add(timer, forMode: .common); tick = timer
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    private func count() { left.stringValue = "\(max(0, (meta.at + DuelLink.inviteMs - DuelLink.now + 999) / 1000))초 안에 답해 주세요" }
    func finish() { tick?.invalidate(); tick = nil; orderOut(nil) }

    /// 방식·순서·시간·첫 종목의 이기는 법. Windows도 같은 글을 보여 줍니다.
    static func lines(_ meta: DuelMeta, _ room: String) -> [String] {
        let first = meta.order[0]; var lines: [String] = []
        if meta.best == 1 { lines.append("\(DuelGame.SECONDS[first])초 · \(DuelGame.GOALS[first])") }
        else {
            lines.append(meta.order.enumerated().map { "\($0.offset + 1)판 \(DuelGame.TITLES[$0.element]) \(DuelGame.SECONDS[$0.element])초" }.joined(separator: "\n"))
            lines.append("\(meta.best)판 모두 진행 시 최대 \(DuelMeta.length(meta.seconds))\n준비·재경기·재접속 시간은 따로예요")
            lines.append("첫 판은 \(DuelGame.GOALS[first])")
        }
        if !room.isEmpty { lines.append("같이 있는 방: " + room) }
        return lines
    }
    private static func batchim(_ word: String) -> Bool {
        guard let c = word.unicodeScalars.last?.value else { return false }
        if c >= 0xAC00 && c <= 0xD7A3 { return (c - 0xAC00) % 28 != 0 }
        return word.lowercased().last.map { "013678lmnr".contains($0) } ?? false
    }
    static func particle(_ name: String) -> String { batchim(name) ? "이" : "가" }
    static func object(_ word: String) -> String { batchim(word) ? "을" : "를" }
    static func with(_ name: String) -> String { name + (batchim(name) ? "과" : "와") }
}
