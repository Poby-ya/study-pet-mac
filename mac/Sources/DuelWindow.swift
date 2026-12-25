import AppKit

/// 친구와 1대1: 상대·방식·종목 고르기 → 기다리기 → 경기 → 결과. 연습과 친구별 전적도 여기 있습니다. Windows: DuelWindow.cs.
final class DuelWindow: NSWindow, NSWindowDelegate {
    enum Page { case setup, waiting, play, result, scores, practice }
    private(set) var at: Page?
    private unowned let desk: DuelDesk
    private let body = PixelPage()
    var closed: () -> Void = {}
    private var forced = false

    // 고른 것. 창을 닫기 전까지, 대결이 끝난 뒤에도 그대로 둡니다.
    private var friend = "", best = 1, mode = 0, slot = 0, group = -1
    private var order = [0, 4, 8, 9, 3], pinned = [Bool](repeating: false, count: 5)
    private var note = ""
    private var scores: [String: (won: Int, lost: Int)] = [:]
    private var friends: [DuelFriend] = []
    private var chosen: DuelFriend? { friends.first { $0.id == friend } }
    private var peerName: String { desk.peer?.name ?? "친구" }

    init(_ desk: DuelDesk) {
        self.desk = desk
        super.init(contentRect: NSRect(x: 0, y: 0, width: 704, height: 590), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        title = "친구와 1대1"; isReleasedWhenClosed = false; delegate = self; dressPixel()
        contentMinSize = NSSize(width: 400, height: 420)
        contentView = body
        follow(); loadScores()
    }

    /// 지금 대결의 상태에 맞는 화면으로.
    func follow() {
        guard let link = desk.link else { go(.setup); return }
        go(link.game.done() ? .result : link.game.accepted || link.side == 1 ? .play : .waiting)
    }
    func choose(_ who: String, _ game: Int) {
        if !who.isEmpty { friend = who }
        if game >= 0 { mode = 0; put(game, slot) }
        note = who.isEmpty ? "" : desk.reason(who)
        go(.setup)
    }
    func showScores() { go(.scores); loadScores() }
    func news(_ text: String) { note = text; go(.setup) }
    func finished() { releaseKeys(); go(.result); loadScores() }
    func forceClose() { forced = true; close() }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if !forced, let link = desk.link, !link.game.done() {
            // 닫기 = 나가기. 시작한 대결이면 기권이라 먼저 묻습니다.
            if link.game.begun() && !reallyQuit() { return false }
            desk.leave()
        }
        return true
    }
    func windowWillClose(_ notification: Notification) {
        if let over = desk.link, over.game.done() { desk.drop() }
        solo = nil; closed()
    }
    func windowDidResignKey(_ notification: Notification) { releaseKeys() }
    func windowDidResize(_ notification: Notification) { if at != .play && at != .practice { refill() } }
    private func reallyQuit() -> Bool {
        PixelAlert.ask("대결 나가기", "지금 나가면 이번 대결 전체가 기권패로 기록돼요.", ["계속하기", "기권하고 나가기"]) == 1 && desk.link.map { !$0.game.done() } == true
    }

    private func loadScores() {
        guard let rooms = desk.host.rooms(), let channel = rooms.choices.compactMap({ rooms.channel($0.id) }).first else { return }
        Task { @MainActor [weak self] in
            guard let self, let read = try? await DuelLink.scores(channel, self.desk.host.me()) else { return }
            self.scores = read
            if self.at == .setup || self.at == .result || self.at == .scores { self.refill() }
        }
    }
    private func record(_ id: String) -> String { scores[id].map { "\($0.won)승 \($0.lost)패" } ?? "" }
    /// 무료 한도가 닫히거나 풀렸을 때: 신청 단추만 바뀌고 고른 것은 그대로입니다.
    func shifted() { if at == .setup || at == .result { refill() } }

    // ---- 화면 바꾸기 -----------------------------------------------------------------------------------------------
    private var canvas: DuelCanvas?
    private var line: NSTextField?, study: NSTextField?
    private var primary: ClosureButton?, columns = 4
    private var ready: ClosureButton?, inviteButton: ClosureButton?, leaveButton: ClosureButton?, rehearse: ClosureButton?
    private weak var list: NSScrollView?
    private func go(_ page: Page) {
        let same = at == page; at = page
        if same && (page == .play || page == .practice) && canvas != nil { return }
        refill()
    }
    private func refill() {
        let kept = at == .setup ? list?.contentView.bounds.origin : nil
        body.subviews.forEach { $0.removeFromSuperview() }
        canvas = nil; line = nil; study = nil; ready = nil; primary = nil; inviteButton = nil; leaveButton = nil; rehearse = nil; shown = ""
        switch at {
        case .setup, nil: setup()
        case .waiting: waiting()
        case .play: stage(false)
        case .practice: stage(true)
        case .result: result()
        case .scores: scorePage()
        }
        if let kept, let list, at == .setup { list.contentView.scroll(to: kept); list.reflectScrolledClipView(list.contentView) }
    }
    private var wide: CGFloat { body.bounds.width }
    private var high: CGFloat { body.bounds.height }
    @discardableResult private func words(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ font: NSFont = PixelTheme.smallFont(), _ color: NSColor = PixelTheme.ink, in view: NSView? = nil) -> NSTextField {
        let l = PixelTheme.label(text, font: font, color: color, wraps: true); l.preferredMaxLayoutWidth = width
        l.frame = NSRect(x: x, y: y, width: width, height: ceil(l.sizeThatFits(NSSize(width: width, height: 1000)).height)); (view ?? body).addSubview(l)
        return l
    }
    /// 왼쪽부터 놓고, 자리가 없으면 다음 줄로. 다음 y를 돌려줍니다.
    private func flow(_ items: [NSView], _ y: CGFloat, left: CGFloat = 12) -> CGFloat {
        var x = left, top = y, tall: CGFloat = 0
        for v in items {
            if x > left && x + v.frame.width > wide - 8 { x = left; top += tall + 4; tall = 0 }
            v.setFrameOrigin(NSPoint(x: x, y: top)); body.addSubview(v); x += v.frame.width + 6; tall = max(tall, v.frame.height)
        }
        return items.isEmpty ? y : top + tall + 6
    }
    private func button(_ text: String, _ kind: PixelKind = .normal, on: Bool = false, _ run: @escaping () -> Void) -> ClosureButton {
        let b = ClosureButton(text, kind: kind, run); b.state = on ? .on : .off
        if kind == .primary { primary = b } // 엔터로도 누릅니다
        b.setAccessibilityLabel(text.replacingOccurrences(of: "\n", with: " ") + (on ? ", 고름" : ""))
        return b
    }

    // ---- 고르기 --------------------------------------------------------------------------------------------------
    @objc private func pickedFriend(_ sender: NSPopUpButton) {
        if friends.indices.contains(sender.indexOfSelectedItem) { friend = friends[sender.indexOfSelectedItem].id; note = ""; DispatchQueue.main.async { [weak self] in self?.refill() } }
    }
    private func setup() {
        friends = desk.friends()
        if friend.isEmpty, let first = friends.first { friend = first.id }
        var y: CGFloat = 8
        let who = PixelPopUp(frame: NSRect(x: 12, y: y, width: 230, height: 28), pullsDown: false); who.setAccessibilityLabel("상대")
        if !friends.isEmpty {
            for f in friends { who.menu?.addItem(NSMenuItem(title: f.name + " · " + f.roomName, action: nil, keyEquivalent: "")) } // addItem(withTitle:)은 같은 이름을 하나로 합칩니다
            if let i = friends.firstIndex(where: { $0.id == friend }) { who.selectItem(at: i) } else { who.select(nil) }
        }
        who.target = self; who.action = #selector(pickedFriend(_:))
        if friends.isEmpty {
            let none = words("지금 같은 방에서 대결할 수 있는 친구가 없어요", 12, y + 4, wide - 24, PixelTheme.font())
            y = words("종목 둘러보기와 연습은 지금도 할 수 있어요.", 12, none.frame.maxY + 4, wide - 24).frame.maxY + 8
        } else {
            body.addSubview(who)
            let past = chosen.map { record($0.id) }, about = past.map { $0.isEmpty ? "첫 대결" : "상대 전적 " + $0 } ?? "상대를 골라 주세요"
            let said = words(about, 252, y + 8, max(120, wide - 264)); y = max(y + 34, said.frame.maxY + 6)
        }

        var top: [NSView] = [1, 3, 5].map { n in
            button(DuelMeta.format(n), .tab, on: best == n) { [unowned self] in
                if self.best == n { return }
                self.best = n; if n == 1 && self.mode == 2 { self.mode = 0 }
                self.slot = min(self.slot, n - 1)
                if self.mode == 1 || Set(self.order.prefix(n)).count < n { self.draw(all: self.mode == 1) }
                self.refill()
            }
        }
        for (m, name) in [(0, best == 1 ? "직접 고르기" : "직접 선택"), (1, best == 1 ? "무작위" : "전체 랜덤"), (2, "일부 랜덤")] where best > 1 || m < 2 {
            top.append(button(name, .tab, on: mode == m) { [unowned self] in if self.mode == m { return }; self.mode = m; if m > 0 { self.draw(all: m == 1) }; self.refill() })
        }
        if mode > 0 { top.append(button(best == 1 ? "다시 뽑기" : mode == 1 ? "전체 다시 뽑기" : "랜덤만 다시 뽑기", .chip) { [unowned self] in self.draw(all: self.mode == 1); self.refill() }) }
        y = flow(top, y)
        if best > 1 {
            var rounds: [NSView] = (0..<best).map { i in
                let b = button("\(i + 1)판\(mode == 2 && pinned[i] ? " 고정" : mode > 0 ? " 랜덤" : "")\n\(DuelGame.TITLES[order[i]])", on: mode != 1 && slot == i) { [unowned self] in self.slot = i; self.refill() }
                b.face = PixelTheme.smallFont(); b.setFrameSize(NSSize(width: 126, height: 46)); b.isEnabled = mode != 1; return b
            }
            if mode == 2 { rounds.append(button(pinned[slot] ? "고정 풀기" : "이 판 고정", .chip) { [unowned self] in self.pinned[self.slot].toggle(); self.refill() }) }
            y = flow(rounds, y)
        }
        y = flow((["전체"] + DuelGame.GROUPS).enumerated().map { i, name in button(name, .chip, on: group == i - 1) { [unowned self] in self.group = i - 1; self.refill() } }, y)

        // 아래에서부터: 버튼, 설명, 알림. 남는 자리가 목록입니다.
        let look = order[best == 1 ? 0 : slot]
        let send = button(chosen.map { "\($0.name)에게 \(best == 1 ? DuelGame.TITLES[order[0]] : DuelMeta.format(best)) 신청" } ?? "상대를 골라 주세요", .primary) { [unowned self] in self.send() }
        send.isEnabled = chosen != nil && !desk.shut; inviteButton = send
        let foot = [send, button("잠깐 연습") { [unowned self] in self.practise(look) }, button("친구별 전적") { [unowned self] in self.go(.scores); self.loadScores() }]
        var bottom = high - 42
        for (i, b) in foot.enumerated() { b.setFrameOrigin(NSPoint(x: i == 0 ? 12 : foot[i - 1].frame.maxX + 6, y: bottom)); body.addSubview(b) }
        let limit = best == 1 ? "제한 시간 \(DuelGame.SECONDS[look])초. 비기면 다른 종목으로 한 번 더 겨뤄요."
            : "최대 \(DuelMeta.length(order.prefix(best).map { DuelGame.SECONDS[$0] }.reduce(0, +))). 비긴 판은 다른 종목으로 다시 겨뤄요."
        let how = words("\(DuelGame.TITLES[look]) — \(DuelGame.GOALS[look])\n\(DuelGame.CONTROLS[look])\n\(limit)", 12, 0, wide - 24)
        bottom -= how.frame.height + 8; how.setFrameOrigin(NSPoint(x: 12, y: bottom))
        let notice = [desk.shut ? DuelDesk.closed : "", note == DuelDesk.closed ? "" : note].filter { !$0.isEmpty }.joined(separator: "\n")
        if !notice.isEmpty { let n = words(notice, 12, 0, wide - 24, PixelTheme.font(), Sprites.color(0xB4472E)); bottom -= n.frame.height + 6; n.setFrameOrigin(NSPoint(x: 12, y: bottom)) }

        let scroll = NSScrollView(frame: NSRect(x: 12, y: y, width: wide - 18, height: max(60, bottom - y - 6))), page = FlippedView()
        scroll.drawsBackground = false; scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.scrollerStyle = .overlay
        let room = scroll.frame.width - 14; columns = room >= 560 ? 4 : room >= 400 ? 3 : 2
        let w = ((room - 6 * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
        var i = 0
        for g in shownGames {
            let on = best == 1 ? order[0] == g : mode != 1 && order[slot] == g, round = order.prefix(best).firstIndex(of: g), name = DuelGame.TITLES[g]
            let b = button("\(on ? "✓ " : "")\(name.count > 7 ? name.replacingOccurrences(of: " ", with: "\n") : name)\n\(DuelGame.SECONDS[g])초" + (best > 1 ? round.map { " · \($0 + 1)판" } ?? "" : ""), on: on) { [unowned self] in self.pick(g) }
            b.face = PixelTheme.smallFont(); b.picture = DuelCanvas.icon(g, 1); b.beside = true
            b.setAccessibilityLabel("\(name), \(DuelGame.GOALS[g]), \(DuelGame.SECONDS[g])초" + (on ? ", 고름" : ""))
            b.frame = NSRect(x: CGFloat(i % columns) * (w + 6), y: CGFloat(i / columns) * 72, width: w, height: 66); page.addSubview(b); i += 1
        }
        page.frame = NSRect(x: 0, y: 0, width: room, height: max(1, CGFloat((i + columns - 1) / columns) * 72)); scroll.documentView = page
        body.addSubview(scroll); list = scroll
    }
    private func draw(all: Bool) {
        let keep = (0..<best).map { i in !all && (mode == 0 || pinned[i]) && order.firstIndex(of: order[i]) == i ? order[i] : -1 }
        let drawn = DuelGame().draft(keep, best, Int.random(in: 1..<2_147_483_647))
        for i in 0..<best { order[i] = drawn[i] }
    }
    /// `game`을 그 판에 넣습니다. 다른 판에 이미 있으면 두 판을 맞바꿉니다.
    private func put(_ game: Int, _ into: Int) {
        if let other = order.firstIndex(of: game), other != into { order[other] = order[into]; pinned.swapAt(other, into) } // 고정도 종목을 따라갑니다
        order[into] = game
    }
    private func pick(_ game: Int) {
        if best > 1 && mode == 1 {
            if PixelAlert.ask("종목 고르기", "전체 랜덤은 종목을 앱이 골라요.\n\(DuelGame.TITLES[game])을(를) 연습해 볼까요?", ["잠깐 연습", "취소"]) == 0 { practise(game) }
            return
        }
        if best > 1, let other = order.prefix(best).firstIndex(of: game), other != slot,
           PixelAlert.ask("종목 순서", "\(DuelGame.TITLES[game])은(는) \(other + 1)판에 있어요.\n\(slot + 1)판과 순서를 바꿀까요?", ["바꾸기", "취소"]) != 0 { return }
        if best == 1 { mode = 0 }
        put(game, slot)
        if mode == 2 { pinned[slot] = true }
        note = ""; refill()
    }
    private func send() {
        guard let to = chosen else { return }
        inviteButton?.isEnabled = false; note = ""
        let format = best, games = Array(order.prefix(best))
        Task { @MainActor [weak self] in
            guard let self else { return }
            let why = await self.desk.invite(to, best: format, order: games)
            if !why.isEmpty && self.isVisible { self.news(why) }
        }
    }

    // ---- 기다리기 -------------------------------------------------------------------------------------------------
    private func waiting() {
        guard let link = desk.link else { at = .setup; setup(); return }
        var y = words("\(peerName)에게 \(link.meta.what) 신청", 24, 24, wide - 48, PixelTheme.font(18)).frame.maxY + 12, x: CGFloat = 24
        for g in link.meta.order {
            if x + 96 > wide - 12 { x = 24; y += 66 }
            let v = NSImageView(frame: NSRect(x: x, y: y, width: 96, height: 60)); v.image = DuelCanvas.icon(g, 2); v.setAccessibilityLabel(DuelGame.TITLES[g]); body.addSubview(v); x += 104
        }
        line = words("답을 기다리는 중 · 60초", 24, y + 72, wide - 48, PixelTheme.font()); y += 96
        for text in DuelCard.lines(link.meta, desk.peer?.roomName ?? "") { y = words(text, 24, y, wide - 48).frame.maxY + 6 }
        _ = flow([button("신청 취소") { [unowned self] in self.desk.leave(); self.news("") }], y + 8, left: 24)
    }

    // ---- 경기와 연습 -----------------------------------------------------------------------------------------------
    private var solo: DuelGame?, soloFrom = 0.0, soloGame = 0
    private var soloTime: Int { Int((ProcessInfo.processInfo.systemUptime - soloFrom) * 1000) }
    /// 조작법 튜토리얼: 경기와 따로 도는 게임입니다. 연습에서는 `taught`가 켜질 때까지, 대결에서는 준비하는 동안 나옵니다.
    private(set) var lesson: DuelGame?
    private var lessonFrom = 0.0, taught = false
    private var teaching: Int {
        if at == .practice { return taught ? -1 : soloGame }
        guard at == .play, let link = desk.link else { return -1 }
        return link.game.teaching(link.clock)
    }
    /// 준비 단계라 방향키와 스페이스를 경기로 보내지 않는 동안.
    private var preparing: Bool {
        if at == .practice { return !taught }
        return at == .play && [1, 5].contains(desk.link?.phase ?? 0)
    }
    private func teach(_ shown: DuelGame, _ which: Int) -> DuelGame {
        let now = ProcessInfo.processInfo.systemUptime
        let game: DuelGame
        if let kept = lesson, kept.game == which { game = kept } else {
            game = DuelGame()
            // 튜토리얼에서는 언제나 내가 왼쪽입니다.
            let half = shown.petPx.count / 2
            if at == .play && desk.link?.side == 1 { game.petPx = Array(shown.petPx[half...]) + Array(shown.petPx[..<half]) } else { game.petPx = shown.petPx }
            game.lessonStart(which); lesson = game; lessonFrom = now
        }
        game.lessonScene(Int((now - lessonFrom) * 1000))
        return game
    }
    /// 연습의 조작법: 끝까지 보기 전에는 건너뛰기, 다 본 뒤에는 시작입니다.
    private var skip: String {
        lesson?.lessonSeen == true ? "연습 시작" : "건너뛰고 시작"
    }
    private func practise(_ which: Int, known: Bool = false) {
        taught = known; lesson = nil
        if at == .practice { at = nil } // 버튼이 바뀌므로 화면을 새로 만듭니다
        let game = DuelGame()
        game.names = [desk.host.name().isEmpty ? "나" : desk.host.name(), "연습 상대"]; game.petPx = DuelPets.pixels(desk.host.pet(), nil)
        game.soloStart(which, Int.random(in: 1..<2_147_483_647))
        solo = game; soloGame = which; soloFrom = ProcessInfo.processInfo.systemUptime; held = []
        go(.practice)
    }
    private var game: DuelGame? { at == .practice ? solo : desk.link?.game }
    private var playing: Bool {
        if at == .practice { return taught && solo.map { soloTime >= DuelGame.COUNTDOWN && $0.s[DuelGame.OVER] == 0 } ?? false }
        return at == .play && desk.link?.phase == 3
    }
    private func stage(_ practice: Bool) {
        let view = DuelCanvas(frame: NSRect(x: 0, y: 0, width: wide, height: max(180, high - 72))); view.autoresizingMask = [.width, .height]
        body.addSubview(view); canvas = view
        line = words(" ", 12, high - 64, wide - 24, PixelTheme.font()) // 조작법은 그림 안의 안내판에 있습니다
        var foot: [ClosureButton] = []
        if practice {
            let go = button(taught ? "다시 연습" : skip, .primary) { [unowned self] in self.practise(self.soloGame, known: true) }; ready = go
            foot = [go]
            if taught { foot.append(button("조작법 보기") { [unowned self] in self.practise(self.soloGame) }) }
            foot += [button(desk.link == nil ? "연습 끝내고 목록으로" : "대결 준비로 돌아가기") { [unowned self] in self.solo = nil; self.follow() }]
            if !taught { words(Self.turning, foot.reduce(22) { $0 + $1.frame.width + 6 }, high - 32, 200).autoresizingMask = [.minYMargin] }
        } else {
            // 준비는 한 줄을 다 차지합니다(2026-12-25 사용자: 눌러야 하는 게 잘 안 보임).
            let b = button(Self.readyWords(false, false, false), .primary) { [unowned self] in self.desk.link?.game.wantReady = true }; ready = b; b.isEnabled = false
            b.face = PixelTheme.font(24); b.frame = NSRect(x: 12, y: high - 44 - Self.callHeight, width: wide - 24, height: Self.callHeight - 6); b.autoresizingMask = [.minYMargin, .width]; body.addSubview(b)
            let out = button("기권하고 나가기") { [unowned self] in self.quit() }; leaveButton = out // 넓은 글로 자리를 잡고, 시작 전에는 ‘신청 취소’로 보입니다
            let try_ = button("잠깐 연습") { [unowned self] in if let link = self.desk.link { self.practise(link.game.game, known: true) } }; rehearse = try_
            foot = [out, try_]
            let said = words(" ", out.frame.width + try_.frame.width + 30, high - 32, 260); said.autoresizingMask = [.minYMargin]; study = said
        }
        for (i, b) in foot.enumerated() { b.setFrameOrigin(NSPoint(x: i == 0 ? 12 : foot[i - 1].frame.maxX + 6, y: high - 40)); body.addSubview(b) }
        foot.forEach { $0.autoresizingMask = [.minYMargin] } // 뒤집힌 좌표에서 아래에 붙음
        line?.autoresizingMask = [.minYMargin, .width]
        wasPlaying = false; calling = false
        if !practice { callFor(true) }
        makeFirstResponder(nil)
    }
    private static let callHeight: CGFloat = 54
    private var calling = false
    /// 준비 단추의 줄을 펴거나 접고, 그림과 안내를 그만큼 옮깁니다. 겨루는 동안에는 누를 일이 없습니다.
    private func callFor(_ on: Bool) {
        guard on != calling else { return }
        calling = on; ready?.isHidden = !on
        canvas?.frame = NSRect(x: 0, y: 0, width: wide, height: max(180, high - 72 - (on ? Self.callHeight : 0)))
        if let line { line.setFrameOrigin(NSPoint(x: line.frame.minX, y: high - 64 - (on ? Self.callHeight : 0))) }
    }
    /// 준비 단추에 적는 말. 첫 판은 눌러야만 시작하고, 판 사이에는 기다려도 시작합니다.
    static func readyWords(_ said: Bool, _ peerReady: Bool, _ between: Bool) -> String {
        if said { return "준비 완료 · 상대를 기다려요" }
        return "준비하기 · " + (peerReady ? "상대가 기다려요" : between ? "누르면 바로 시작해요" : "눌러야 시작해요")
    }
    private static let turning = "← →로 장면 넘기기"
    private func quit() {
        guard let link = desk.link else { go(.setup); return }
        if link.game.begun() && !link.game.done() && !reallyQuit() { return }
        let early = !link.game.begun(); desk.leave(); if early { news("") }
    }
    private var held = Set<UInt16>()
    private static func code(_ key: UInt16) -> Int {
        switch key {
        case 123: return 1
        case 124: return 2
        case 126: return 4
        case 125: return 8
        case 49, 36, 76: return 16 // 스페이스, 엔터
        default: return 0
        }
    }
    private var capturing: Bool {
        if at == .practice { return taught && solo?.s[DuelGame.OVER] == 0 }
        return at == .play && [2, 3, 4, 6, 7].contains(desk.link?.phase ?? 0)
    }
    /// 버튼에 초점이 있어도 경기 키는 경기로 갑니다.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.modifierFlags.intersection([.command, .control, .option]).isEmpty, capturing, Self.code(event.keyCode) > 0 {
            press(event.keyCode, true, again: event.isARepeat); return
        }
        if event.type == .keyDown, event.modifierFlags.intersection([.command, .control, .option]).isEmpty, preparing, turn(event.keyCode, again: event.isARepeat) { return }
        if event.type == .keyDown, event.modifierFlags.intersection([.command, .control, .option]).isEmpty, !(firstResponder is NSControl), browse(event.keyCode) { return }
        if event.type == .keyUp, held.contains(event.keyCode) { press(event.keyCode, false); return }
        super.sendEvent(event)
    }
    /// 조작법이 나오는 동안: ← →는 앞뒤 단계, 엔터는 건너뛰기(버튼), 스페이스는 잘못 넘기지 않게 삼킵니다.
    /// 경기에서 누르고 있던 엔터가 되풀이돼 오는 것과 결과가 나오는 동안의 엔터도 준비로 세지 않습니다.
    func turn(_ key: UInt16, again: Bool = false) -> Bool {
        let pressed = Self.code(key)
        guard pressed > 0 else { return false }
        if pressed <= 2, let lesson, teaching >= 0, !again { lesson.lessonMove(pressed == 1 ? -1 : 1) }
        return !(key == 36 || key == 76) || again || teaching < 0
    }
    private var shownGames: [Int] { let rules = DuelGame(); return (0..<DuelGame.GAMES).filter { group < 0 || rules.category($0) == group } }
    /// 경기 밖에서도 키보드로: 엔터는 가장 큰 버튼, 고르는 화면의 방향키는 종목.
    private func browse(_ key: UInt16) -> Bool {
        if key == 36 || key == 76 { guard let primary, primary.isEnabled, !primary.isHidden else { return false }; primary.performClick(nil); return true }
        guard at == .setup, best == 1 || mode != 1, let by = [123: -1, 124: 1, 126: -columns, 125: columns][Int(key)] else { return false }
        let shown = shownGames, now = shown.firstIndex(of: order[slot]) ?? 0
        if shown.indices.contains(now + by) { pick(shown[now + by]) }
        return true
    }
    /// 누르고 있으면 되풀이해 오는 신호는 한 번만 셉니다.
    func press(_ key: UInt16, _ down: Bool, again: Bool = false) {
        if down { if !again && held.insert(key).inserted && playing { game?.uiKey(Self.code(key), true) } }
        else if held.remove(key) != nil && playing { game?.uiKey(Self.code(key), false) }
    }
    private func releaseKeys() { if playing { for k in held { game?.uiKey(Self.code(k), false) } }; held = [] }
    override func cancelOperation(_ sender: Any?) { if at == .scores || at == .practice { solo = nil; follow() } }

    private var friendsAt = 0.0, wasPlaying = false, shown = ""
    /// 화면마다(약 15ms) DuelDesk가 부릅니다.
    func frameTick() {
        let now = ProcessInfo.processInfo.systemUptime
        if at == .practice, taught, let solo { solo.soloTick(soloTime) }
        if let canvas, let g = game {
            // 카운트다운 동안 누르고 있던 방향키는 시작할 때 넣습니다.
            if playing && !wasPlaying { for k in held where Self.code(k) < 16 { g.uiKey(Self.code(k), true) } }
            wasPlaying = playing
            let which = teaching
            if which >= 0 { canvas.show(teach(g, which)) } else {
                lesson = nil
                if at == .practice { g.soloScene(soloTime) } else if let link = desk.link { g.scene(link.clock) }
                canvas.show(g)
            }
            say(g)
        }
        if at == .waiting, let link = desk.link {
            if link.game.accepted { go(.play) }
            else { line?.stringValue = "답을 기다리는 중 · \(max(0, (link.meta.at + DuelLink.inviteMs - DuelLink.now + 999) / 1000))초" }
        }
        if at == .result, let study, study.stringValue != desk.host.study() { study.stringValue = desk.host.study() } // 공유 타이머는 서버의 답을 받고서 이어집니다
        // 고르는 동안 친구가 들어오거나 나가면 목록만 새로 그리고, 고른 것은 그대로 둡니다.
        if at == .setup && now - friendsAt > 3 && RunLoop.main.currentMode != .eventTracking { // 상대 목록을 펼쳐 둔 동안에는 닫지 않습니다
            friendsAt = now
            if desk.friends().map({ $0.id + $0.name + $0.roomName }) != friends.map({ $0.id + $0.name + $0.roomName }) { refill() }
        }
    }
    /// 내가 이미 준비했는지. 판 사이(5)의 readyOf는 방금 끝난 판의 것이라 보지 않습니다: 보면 둘째 판의 준비 단추가 늘 막힙니다(2.8.0).
    static func readySaid(_ g: DuelGame, _ side: Int, _ phase: Int) -> Bool { g.wantReady || phase == 1 && g.readyOf(side) > 0 }
    private func say(_ g: DuelGame) {
        // 판 사이에는 다음 종목을 미리 알립니다.
        let next = at == .play && desk.link?.phase == 5 && g.playing >= 0 ? g.playing : g.game
        let which = at == .practice ? soloGame : next; var top = "\(taught ? "연습" : "조작법") · \(DuelGame.TITLES[which]) — \(DuelGame.GOALS[which])"
        if at == .play, let link = desk.link {
            let phase = link.phase, mine = link.side == 0 ? g.winsA : g.winsB, theirs = link.side == 0 ? g.winsB : g.winsA
            var place = link.meta.best == 1 ? DuelGame.TITLES[which] : "\(min(g.round + 1, link.meta.best))판 \(DuelGame.TITLES[which]) · \(mine) 대 \(theirs)"
            if g.replay > 0 { place = "재경기 · " + place }
            let waits = Self.readySaid(g, link.side, phase)
            switch phase {
            case 1:
                let peerReady = g.readyOf(1 - link.side) > 0
                top = waits ? "\(place) — \(peerName)의 준비를 기다려요" : peerReady ? "\(place) — \(peerName)의 준비가 끝났어요" : "\(place) — \(DuelGame.GOALS[which])"
            case 5 where g.playing < 0: top = "\(place) — 승부가 났어요. 결과를 정리하고 있어요"
            case 5:
                let turn = (g.replay > 0 ? "재경기 · " : "") + (link.meta.best > 1 ? "\(g.round + 1)판 " : "") + DuelGame.TITLES[which]
                top = turn + " — " + (waits ? "\(peerName)의 준비를 기다려요" : "준비를 누르거나 잠시 기다리면 시작돼요")
            case 6: top = "\(peerName)의 연결이 끊겼어요. 돌아오면 이어서 겨뤄요"
            case 7: top = "연결이 끊겼어요. 다시 연결하는 중이에요"
            default: top = "\(place) — \(DuelGame.GOALS[which])"
            }
            let asks = phase == 1 || phase == 5 && g.playing >= 0, can = asks && !waits
            callFor(asks)
            if let ready {
                let said = Self.readyWords(waits, phase == 1 && g.readyOf(1 - link.side) > 0, phase == 5)
                if asks && ready.title != said { ready.title = said; ready.setAccessibilityLabel(said); ready.needsDisplay = true }
                ready.glow = can && Int(ProcessInfo.processInfo.systemUptime / 0.6) % 2 != 0
            }
            if let ready, ready.isEnabled != can { ready.isEnabled = can; if can { makeFirstResponder(ready) } }
            let out = g.begun() ? "기권하고 나가기" : "신청 취소"
            if let leaveButton, leaveButton.title != out { leaveButton.title = out; leaveButton.setAccessibilityLabel(out); leaveButton.needsDisplay = true }
            rehearse?.isHidden = !(phase == 1 && !g.begun() && !waits)
            let aside = teaching >= 0 ? Self.turning : desk.host.study(), last = rehearse?.isHidden == false ? rehearse : leaveButton
            if let study, let last, study.stringValue != aside || study.frame.minX != last.frame.maxX + 10 { study.stringValue = aside; study.setFrameOrigin(NSPoint(x: last.frame.maxX + 10, y: study.frame.minY)) }
        }
        if let ready, at == .practice, teaching >= 0, ready.title != skip { ready.title = skip; ready.setAccessibilityLabel(skip); ready.needsDisplay = true }
        if top == shown { return }
        shown = top; line?.stringValue = top
    }

    // ---- 결과와 전적 -----------------------------------------------------------------------------------------------
    private func result() {
        guard let link = desk.link else { at = .setup; setup(); return }
        let g = link.game, w = g.fn[DuelGame.FW], why = g.fn[DuelGame.FWHY], won = w == link.side + 1
        let mine = g.fn[DuelGame.FWINSA + link.side], theirs = g.fn[DuelGame.FWINSA + 1 - link.side], who = peerName + DuelCard.particle(peerName)
        var detail = link.meta.best == 1 ? "" : "이번 대결 \(mine)대 \(theirs) \(won ? "승리" : "패배")"
        switch why {
        case DuelGame.QUIT: detail = won ? "\(who) 나가 기권승으로 기록됐어요" : "대결에서 나와 기권패로 기록됐어요"
        case DuelGame.GONE: detail = won ? "상대의 연결이 끊겨 기권승으로 기록됐어요" : "30초 안에 돌아오지 못해 기권패로 기록됐어요"
        case DuelGame.CLASH: detail = "두 기기의 계산이 달라 전적에 넣지 않았어요"
        case DuelGame.BOTHGONE: detail = "둘 다 연결이 끊겨 전적에 넣지 않았어요"
        default: break
        }
        var y = words(w == 0 ? "승부를 가리지 못했어요" : won ? "이겼어요!" : "졌어요", 24, 20, wide - 48, PixelTheme.font(24)).frame.maxY + 8
        if !detail.isEmpty { y = words(detail, 24, y, wide - 48, PixelTheme.font()).frame.maxY + 10 }
        let scroll = NSScrollView(frame: NSRect(x: 24, y: y, width: wide - 36, height: max(40, high - 56 - y))), page = FlippedView(); var row: CGFloat = 0
        scroll.drawsBackground = false; scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.scrollerStyle = .overlay
        for p in desk.played {
            let v = NSImageView(frame: NSRect(x: 0, y: row, width: 48, height: 30)); v.image = DuelCanvas.icon(p.game, 1); page.addSubview(v)
            words("\(DuelGame.TITLES[p.game])   \(p.mine) : \(p.theirs)   \(p.result == 1 ? "승" : p.result == 2 ? "패" : "비김 → 재경기")", 58, row + 9, scroll.frame.width - 72, in: page)
            row += 36
        }
        let past = record(link.peer), across = scroll.frame.width - 14
        if w > 0 && !past.isEmpty { row = words("\(DuelCard.with(peerName))의 전적 \(past)", 0, row + 6, across, PixelTheme.font(), in: page).frame.maxY }
        let said = words("한글", 0, row + 8, across, in: page); said.stringValue = desk.host.study(); study = said; row = said.frame.maxY
        if desk.shut { row = words(DuelDesk.closed, 0, row + 8, across, PixelTheme.font(), Sprites.color(0xB4472E), in: page).frame.maxY }
        page.frame = NSRect(x: 0, y: 0, width: scroll.frame.width - 14, height: max(1, row)); scroll.documentView = page; body.addSubview(scroll)
        let more = button(link.meta.best == 1 ? "한 판 더" : "같은 구성으로 재대결", .primary) { [unowned self] in self.again(link) }; more.isEnabled = !desk.shut
        _ = flow([more, button("다른 종목") { [unowned self] in self.friend = link.peer; self.desk.drop(); self.news("") },
                  button("대결 나가기") { [unowned self] in self.performClose(nil) }], high - 48, left: 24)
    }
    private func again(_ link: DuelLink) {
        // 처음 신청한 순서 그대로, 점수는 0 대 0부터. 새 신청이라 접수 제한도 다시 봅니다.
        friend = link.peer; best = link.meta.best; mode = 0; slot = 0
        let first = link.meta.order, rest = order.filter { !first.contains($0) }
        order = Array((first + rest + (0..<DuelGame.GAMES).filter { !first.contains($0) && !rest.contains($0) }).prefix(5))
        desk.drop(); news(""); send()
    }
    private func scorePage() {
        var names: [String: String] = [:]
        for m in desk.host.rooms()?.byRoom.flatMap({ $0.members }) ?? [] { names[m.id] = m.name }
        var y = words("친구별 전적", 24, 20, wide - 48, PixelTheme.font(18)).frame.maxY + 8
        y = words(scores.isEmpty ? "아직 마친 대결이 없어요" : "한 판이든 연전이든 대결 하나를 한 번으로 세요.", 24, y, wide - 48).frame.maxY + 10
        let scroll = NSScrollView(frame: NSRect(x: 24, y: y, width: wide - 36, height: max(40, high - 56 - y))), page = FlippedView(); var row: CGFloat = 0
        scroll.drawsBackground = false; scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.scrollerStyle = .overlay
        for s in scores.sorted(by: { $0.value.won + $0.value.lost > $1.value.won + $1.value.lost }) {
            row = words("\(names[s.key] ?? "방을 나간 친구")   \(s.value.won)승 \(s.value.lost)패", 0, row, scroll.frame.width - 14, PixelTheme.font(), in: page).frame.maxY + 8
        }
        page.frame = NSRect(x: 0, y: 0, width: scroll.frame.width - 14, height: max(1, row)); scroll.documentView = page; body.addSubview(scroll)
        _ = flow([button(scores.isEmpty ? "친구와 대결하기" : "목록으로") { [unowned self] in self.go(.setup) }], high - 48, left: 24)
    }
}
