import AppKit

/// The room transports the invitation. Only the two participants open a stream for its messages.
final class ChatWindow: NSWindow, NSWindowDelegate, NSTextFieldDelegate {
    let sid: String
    private let channel: Room
    private let me: String, host: String, guest: String, peer: String, friend: String, myName: String
    private var until: Int64, lastSent: Int64 = 0
    private var watcher: Room?, timer: Timer?
    private var slot = "", busy = false, ready = false, finished = false
    private var seen = Set<String>(), acknowledging = Set<String>()
    private let history = NSTextView(), input = NSTextField(), status = NSTextField(labelWithString: "")
    private var action: ClosureButton!
    private var now: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
    private var signal: String { "rooms/\(channel.chatRoomId)/chatInvites/\(guest)" }
    private var path: String { "chatSlots/" + slot }

    init(_ channel: Room, _ me: String, _ host: String, _ guest: String, _ friend: String, _ sid: String, _ at: Int64, nickname: String = "") {
        self.channel = channel; self.me = me; self.host = host; self.guest = guest; self.sid = sid
        self.friend = friend; self.peer = me == host ? guest : host; self.until = at + 30000
        self.myName = nickname.isEmpty ? "나" : nickname + " (나)"
        super.init(contentRect: NSRect(x: 0,y: 0,width: 412,height: 308), styleMask: [.titled,.closable], backing: .buffered, defer: false)
        title = friend + " · 3분 채팅"; delegate = self; isReleasedWhenClosed = false; backgroundColor = Planner.paper
        guard let root = contentView else { return }
        let name = NSTextField(labelWithString: friend)
        name.setAccessibilityLabel("상대 닉네임 " + friend)
        name.font = PixelTheme.font(16); name.textColor = Self.peerInk
        name.lineBreakMode = .byTruncatingTail
        name.frame = NSRect(x:12,y:279,width:230,height:22); root.addSubview(name)
        status.font = PixelTheme.smallFont(12); status.alignment = .right
        status.lineBreakMode = .byTruncatingTail
        status.frame = NSRect(x:249,y:279,width:151,height:21); root.addSubview(status)
        let scroll = NSScrollView(frame:NSRect(x:12,y:52,width:388,height:222)); scroll.hasVerticalScroller = true
        history.isEditable = false; history.isRichText = true; history.backgroundColor = Sprites.color(0xFFF9EC)
        history.textContainerInset = NSSize(width:6,height:6)
        history.frame.size.width = scroll.contentSize.width; history.autoresizingMask = [.width]
        history.textContainer?.widthTracksTextView = true; scroll.documentView = history; root.addSubview(scroll)
        input.frame = NSRect(x:12,y:12,width:278,height:28); input.isEnabled = false; input.delegate = self
        input.font = PixelTheme.font(13); input.setAccessibilityLabel("메시지 입력"); root.addSubview(input)
        action = ClosureButton(me == guest ? "수락" : "기다리는 중") { [weak self] in self?.act() }
        action.frame = NSRect(x: 304,y: 12,width: 96,height: 30); action.isEnabled = me == guest; root.addSubview(action)
        refresh(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    private func refresh() {
        guard !finished else { return }
        timer?.invalidate()
        let remaining = until - now
        if remaining <= 0 { close(); return }
        let sec = (remaining + 999) / 1000
        let next = Timer(timeInterval:Double((remaining - 1) % 1000 + 1) / 1000,repeats:false) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(next,forMode:.common); timer = next
        status.stringValue = ready ? String(format:"%lld:%02lld",sec/60,sec%60)
            : (me == guest ? "수락 요청" : "수락 대기") + " · \(sec)초"
        status.setAccessibilityLabel("남은 시간 " + status.stringValue)
        if ready { action.isEnabled = !busy && now-lastSent >= 2000 }
    }
    private func budget() async throws -> (String,Int) {
        let budget = try await channel.chatRead("chatBudget"), b = budget["status"] as? [String:Any] ?? [:]
        if budget["paused"] as? Bool == true { throw RoomError("오늘 채팅 접수는 마쳤어요. 공부와 쪽지는 이용할 수 있어요.") }
        guard ((b["validUntil"] as? NSNumber)?.int64Value ?? 0) > now else { throw RoomError("지금은 채팅을 잠시 쉬고 있어요. 잠시 후 다시 확인해 주세요.") }
        if b["closed"] as? Bool == true { throw RoomError("이번 달에도 교실을 계속 이용할 수 있도록 오늘 채팅 접수는 마쳤어요. 공부와 쪽지는 그대로 이용할 수 있어요.") }
        let use = try await channel.chatRead("chatUse"), day = b["date"] as? String ?? ""
        let count = use["day"] as? String == day ? use["count"] as? Int ?? 0 : 0
        guard count < 20 else { throw RoomError("오늘 준비된 채팅 20회를 모두 사용했어요.") }
        return (day,count)
    }
    func inviteFriend() {
        Task { @MainActor in
            do {
                _ = try await budget(); guard !finished else { return }
                try await channel.chatPatch([signal:["host":host,"sid":sid,"at":Room.serverTime] as [String:Any]])
                if finished { try? await channel.chatPatch([signal+"/cancel":sid]) }
            } catch { failure(error) }
        }
    }
    private func failure(_ error: Error) {
        guard !finished else { return }
        close(); let alert = NSAlert(); alert.messageText = "3분 채팅"; alert.informativeText = describe(error); alert.runModal()
    }
    private func act() {
        guard !busy else { return }
        if ready { send(); return }
        guard me == guest else { return }; busy = true; action.isEnabled = false
        Task { @MainActor in
            defer { busy = false }
            do {
                for _ in 0..<2 {
                    for choice in ["0","1"] {
                        let (day,count) = try await budget(); guard !finished && now < until else { return }
                        let meta: [String:Any] = ["host":host,"guest":guest,"room":channel.chatRoomId,"sid":sid,"start":Room.serverTime]
                        let use: [String:Any] = ["day":day,"count":count+1,"sid":sid,"slot":choice,"at":Room.serverTime]
                        do { try await channel.chatPatch(["chatSlots/"+choice:["meta":meta],"chatUse":use,signal+"/slot":choice]) }
                        catch { continue }
                        if finished { try? await end(choice) } else { connect(choice) }; return
                    }
                }
                _ = try await budget()
                throw RoomError("지금은 채팅 자리가 비어 있지 않거나 초대가 끝났어요. 잠시 후 다시 신청해 주세요.")
            } catch { failure(error) }
        }
    }
    func connect(_ choice: String) {
        guard !finished, watcher == nil, ["0","1"].contains(choice) else { return }
        slot = choice; until = now+180000
        watcher = channel.watchChat(path) { [weak self] in self?.receive($0) }
    }
    private func receive(_ value: [String:Any]) {
        guard let meta = value["meta"] as? [String:Any], meta["sid"] as? String == sid, value["closed"] as? String != sid else { close(); return }
        until = ((meta["start"] as? NSNumber)?.int64Value ?? 0)+180000
        guard until > now else { close(); return }
        let first = !ready
        ready = true; action.title = "보내기"; input.isEnabled = true; refresh()
        if first && isKeyWindow { makeFirstResponder(input) }
        let mail = value["mail"] as? [String:Any], messages = mail?[peer] as? [String:[String:Any]] ?? [:]
        for (id,msg) in messages.sorted(by:{ (($0.value["at"] as? NSNumber)?.int64Value ?? 0) < (($1.value["at"] as? NSNumber)?.int64Value ?? 0) }) {
            guard msg["sid"] as? String == sid, let text = msg["text"] as? String else { continue }
            if seen.insert(id).inserted { line(mine:false,text) }
            if acknowledging.insert(id).inserted {
                Task { @MainActor in try? await channel.chatPatch([path+"/mail/"+peer+"/"+id:NSNull()]); acknowledging.remove(id) }
            }
        }
    }
    private static let myInk = Sprites.color(0x245C4B), peerInk = Sprites.color(0x4E468C)
    private func line(mine: Bool, _ text: String) {
        let author = mine ? myName : friend
        history.textStorage?.append(NSAttributedString(string:author+"  "+text+"\n",
            attributes:[.font: PixelTheme.font(13), .foregroundColor: mine ? Self.myInk : Self.peerInk]))
        history.scrollToEndOfDocument(nil)
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard control === input, ready, selector == #selector(NSResponder.insertNewline(_:)), !textView.hasMarkedText() else { return false }
        if !busy { send() }
        return true
    }
    private func send() {
        let message = input.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !message.isEmpty, now < until, now-lastSent >= 2000 else { return }
        guard message.utf16.count <= 80 else { status.stringValue = "한 번에 80자까지 보낼 수 있어요."; return }
        busy = true; input.isEditable = false; action.isEnabled = false
        let id = Room.randomId(20)
        Task { @MainActor in
            defer { busy = false; input.isEditable = true }
            do {
                try await channel.chatPatch([path+"/mail/"+me+"/"+id:["text":message,"sid":sid,"at":Room.serverTime] as [String:Any],
                                             path+"/sent/"+me:["id":id,"at":Room.serverTime] as [String:Any]])
                guard !finished else { return }; lastSent = now; input.stringValue = ""; line(mine:true,message)
            } catch { status.stringValue = "보내지 못했어요. 잠시 후 다시 시도해 주세요." }
        }
    }
    private func end(_ number: String) async throws {
        let root = "chatSlots/"+number
        try await channel.chatPatch([root+"/closed":sid,root+"/mail":NSNull()])
    }
    func windowWillClose(_ notification: Notification) {
        finished = true; history.string = ""; input.stringValue = ""; seen.removeAll(); timer?.invalidate(); timer = nil; watcher?.dispose(); watcher = nil
        Task { @MainActor in if slot.isEmpty { try? await channel.chatPatch([signal+"/cancel":sid]) } else { try? await end(slot) } }
    }
}
