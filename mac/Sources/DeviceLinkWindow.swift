import AppKit

final class DeviceLinkWindow: NSWindow {
    private let status = PixelTheme.label("", wraps: true)
    private let code = PixelField(frame: NSRect(x: 16, y: 40, width: 300, height: 32))
    private let issued = NSTextField(labelWithString: "")
    private let expiry = PixelTheme.label("")
    private var copyButton: NSButton?
    private var expiration: Int64 = 0
    private var countdown: Timer?
    private let connected: () -> Void
    private var sync: DeviceSync?
    private var auth: Auth?
    private var offered = "", requested = ""
    private var timer: Timer?
    private var busy = false
    private let finishForLink: () -> Bool
    private var source: PixelCard?, target: PixelCard?, devices: PixelCard?, wrong: PixelCard?
    /// This device's own link is gone.
    var lost: () -> Void = {}
    var toRoomCode: () -> Void = {}
    init(connected: @escaping () -> Void, finishForLink: @escaping () -> Bool) {
        self.connected = connected; self.finishForLink = finishForLink
        super.init(contentRect:NSRect(x:0,y:0,width:500,height:404),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        title = "계정·기기 연결"; isReleasedWhenClosed = false; dressPixel()
        let page = PixelPage(); contentView = page
        func section(_ title: String, y: CGFloat, height: CGFloat) -> PixelCard {
            let card = PixelCard(frame:NSRect(x:18,y:y,width:464,height:height))
            let head = PixelTheme.label(title, color: PetText.board); head.setFrameOrigin(NSPoint(x:16,y:14)); card.addSubview(head)
            page.addSubview(card)
            return card
        }
        let source = section("이 기기의 기록을 새 기기로 연결",y:18,height:172), target = section("다른 기기의 기록을 이 기기로 연결",y:202,height:126)
        let rows = (try? Records.load()) ?? []
        let count = PixelTheme.label("이 기기 기록 \(rows.count)개 · 처음 연결할 때 가져오고 원본은 백업해요.\n새 기기에서 코드를 입력한 뒤 이 기기에서 승인하세요.", wraps: true)
        count.font = PixelTheme.smallFont(); count.frame = NSRect(x:16,y:38,width:432,height:30); source.addSubview(count) // regular, as on Windows
        let create = ClosureButton("연결 코드 만들기", kind: .primary) { [weak self] in self?.createCode() }
        create.setFrameOrigin(NSPoint(x:16,y:74)); source.addSubview(create)
        issued.font = .monospacedSystemFont(ofSize:18,weight:.semibold); issued.textColor = PixelTheme.ink; issued.isSelectable = true
        issued.frame = NSRect(x:16,y:120,width:148,height:25); source.addSubview(issued)
        let copy = ClosureButton("복사") { [weak self] in self?.copyCode() }
        copy.setFrameOrigin(NSPoint(x:170,y:116)); copy.isHidden = true; source.addSubview(copy); copyButton = copy
        expiry.frame = NSRect(x:250,y:124,width:80,height:18); source.addSubview(expiry)
        code.placeholderString = "받은 코드 10자리"; code.setAccessibilityLabel("다른 기기에서 받은 연결 코드"); target.addSubview(code)
        let use = ClosureButton("연결 요청") { [weak self] in self?.useCode() }
        use.setFrameOrigin(NSPoint(x:16,y:82)); target.addSubview(use)
        let wrong = section("친구 방에 들어가려고 한다면",y:340,height:118)
        let hint = PixelTheme.label("연결 코드는 내 기록을 다른 컴퓨터에서 이어 쓸 때만 써요.\n친구에게 받은 방 초대 코드는 아래 버튼을 눌러 넣으세요.", font: PixelTheme.smallFont(), wraps: true)
        hint.frame = NSRect(x:16,y:38,width:432,height:30); wrong.addSubview(hint)
        let there = ClosureButton("방 초대 코드 입력으로") { [weak self] in self?.close(); self?.toRoomCode() }
        there.setFrameOrigin(NSPoint(x:16,y:74)); wrong.addSubview(there); self.wrong = wrong
        status.frame = NSRect(x:20,y:340,width:460,height:50); page.addSubview(status)
        status.stringValue = Settings.get("cloudSync") == "1" ? "연결된 기기예요. 책상은 지금 쓰는 기기 한 대에만 나오고, 다른 기기에서 열면 그쪽으로 옮겨 가요."
            : "연결하면 기록과 자리를 함께 써요. 책상은 지금 쓰는 기기 한 대에만 나와요."
        self.source = source; self.target = target; fit(); center()
    }
    /// The cards fit what they hold: the code's row only once a code is made (Windows: sections that size themselves).
    private func fit() {
        guard let source, let target else { return }
        source.frame.size.height = issued.stringValue.isEmpty ? 118 : 160
        target.frame.origin.y = source.frame.maxY + 12
        var last = target.frame.maxY
        if let devices { devices.frame.origin.y = last + 12; last = devices.frame.maxY }
        if let wrong { wrong.frame.origin.y = last + 12; last = wrong.frame.maxY }
        status.frame.origin.y = last + 12
        let height = max(404, last + 12 + 50 + 14), top = frame.maxY
        guard contentLayoutRect.height != height else { return }
        setContentSize(NSSize(width: 500, height: height)); setFrameTopLeftPoint(NSPoint(x: frame.minX, y: top))
    }
    /// Reads the account's devices each time the window comes up.
    func list() { if Settings.get("cloudSync") == "1" { run { try await self.readDevices() } } }
    private func readDevices() async throws {
        try await prepare(); guard let sync else { return }
        showDevices(try await sync.devices(), account: sync.account, mine: sync.device)
    }
    private static let when: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.dateFormat = "M월 d일 HH:mm"; return f }()
    /// Each device of the account and when it last opened, with a button to take its link away. The first one is the account itself.
    func showDevices(_ all: [(id: String, kind: String, seen: Int64)], account: String, mine: String) {
        devices?.removeFromSuperview(); devices = nil
        if !all.isEmpty {
            let card = PixelCard(frame: NSRect(x: 18, y: 0, width: 464, height: 0)); var y: CGFloat = 42
            let head = PixelTheme.label("연결된 기기", color: PetText.board); head.setFrameOrigin(NSPoint(x: 16, y: 14)); card.addSubview(head)
            for (id, system, seen) in all {
                let kind = system == "Android" ? "휴대폰" : system
                let who = "\(kind) · \(id.prefix(6))" + (id == mine ? " · 이 기기" : "") + (id == account ? " · 처음 만든 기기" : "")
                let at = Self.when.string(from: Date(timeIntervalSince1970: Double(seen) / 1000)) + "에 켬"
                let l = PixelTheme.label(who + "\n" + at, font: PixelTheme.smallFont(), wraps: true); l.frame = NSRect(x: 16, y: y, width: 270, height: 30); card.addSubview(l)
                if id != account {
                    let b = ClosureButton(id == mine ? "이 기기 연결 풀기" : "연결 풀기") { [weak self] in self?.unlink(id, kind, id == mine) }
                    b.setFrameOrigin(NSPoint(x: 448 - b.frame.width, y: y - 2)); card.addSubview(b)
                }
                y += 40
            }
            let note = PixelTheme.label("2.6부터 켠 적이 있는 기기만 보여요.", font: PixelTheme.smallFont(), color: PixelTheme.quiet); note.setFrameOrigin(NSPoint(x: 16, y: y)); card.addSubview(note)
            card.frame.size.height = y + 28; contentView?.addSubview(card); devices = card
        }
        fit()
    }
    private func unlink(_ id: String, _ kind: String, _ mine: Bool) {
        let said = mine ? "방과 방장 화면이 닫히고, 공부 기록은 이 기기에 남아요." : "그 기기에서는 방과 기록을 더 볼 수 없어요. 다시 쓰려면 새 코드로 연결해야 해요."
        guard PixelAlert.ask(mine ? "이 기기의 계정 연결을 풀까요?" : "\(kind) · \(id.prefix(6)) 기기의 연결을 풀까요?", said, ["연결 풀기", "취소"]) == 0 else { return }
        run {
            if self.sync == nil { try await self.prepare() }
            try await self.sync?.unlink(id)
            if mine { self.close(); self.lost(); return }
            self.status.stringValue = "연결을 풀었어요."; try await self.readDevices()
        }
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    private func copyCode() {
        guard !issued.stringValue.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(issued.stringValue,forType:.string)
    }
    private func clearOffer() {
        offered = ""; issued.stringValue = ""; expiry.stringValue = ""; copyButton?.isHidden = true; fit()
        countdown?.invalidate(); countdown = nil
    }
    private func updateExpiry() {
        let left = expiration - DeviceSync.now
        if left <= 0 {
            timer?.invalidate(); clearOffer()
            status.stringValue = "코드가 만료됐어요. 새 코드를 만들어 주세요."
        } else {
            let seconds = Int((left + 999)/1000)
            expiry.stringValue = String(format:"%02d:%02d",seconds/60,seconds%60)
        }
    }
    static func defaultInvite() throws -> Invite {
        guard let url = Bundle.main.url(forResource:"web-config",withExtension:"json"), let config = try? DeviceSync.parse(Data(contentsOf:url)), let invite = Invite.parse(DeviceSync.str(config,"database") + "/rooms/accountlink00000001?key=" + DeviceSync.str(config,"key")) else { throw RoomError("기기 연결 설정을 확인하지 못했어요.") }
        return invite
    }
    private func run(_ action: @escaping () async throws -> Void) {
        guard !busy else { return }; busy = true
        Task { @MainActor in defer { busy = false }; do { try await action() } catch { status.stringValue = error.localizedDescription } }
    }
    private func prepare() async throws {
        let invite: Invite
        if let saved = Invite.parse(Settings.get("room")) { invite = saved } else { invite = try Self.defaultInvite() }
        guard invite.database == (try Self.defaultInvite()).database else { throw RoomError("이 교실에서는 아직 기기 연결을 지원하지 않아요.") }
        let auth = Auth(apiKey:invite.key); _ = try await auth.token(); self.auth = auth
        sync = DeviceSync(invite:invite,auth:auth)
    }
    private func startTimer() { timer?.invalidate(); timer = Timer.scheduledTimer(withTimeInterval:2.5,repeats:true) { [weak self] _ in Task { @MainActor in guard let self, self.isVisible else { return }; self.run { try await self.check() } } } }
    private func createCode() { run {
        guard self.finishForLink() else { return }
        try await self.prepare(); guard let sync = self.sync, let auth = self.auth else { return }
        try await sync.pull()
        var profile=SocialProfile.capture();profile.merge(["name":Settings.get("name"),"style":Settings.get("style"),"extra":Settings.get("lookExtras"),"customization":Customization.parse(Settings.get("customization"),Look.parse(Settings.get("style"),girl:false).withExtras(Settings.get("lookExtras"))).data(),"desk":Settings.get("laptop") == "1" ? 11 : 1,"invite":Settings.get("room")]) {_,value in value};try await sync.importRecords(profile)
        try Settings.set("cloudSync","1"); self.connected()
        let next = Room.randomId(10).uppercased()
        let response = try await sync.request("pairings/"+next,"PUT",["issuer":await auth.uid,"account":sync.account,"created":Room.serverTime])
        self.offered = next; self.requested = ""
        self.expiration = DeviceSync.num(response.value,"created") + 600000
        self.issued.stringValue = String(next.prefix(5))+"-"+String(next.suffix(5))
        self.copyButton?.isHidden = false; self.fit()
        self.countdown?.invalidate()
        self.countdown = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in self?.updateExpiry() }
        self.updateExpiry()
        self.status.stringValue = "새 기기에 위 코드를 입력하세요. 연결 요청이 오면 승인할 수 있어요."; self.startTimer()
    } }
    private func useCode() { run {
        guard Settings.get("cloudSync") != "1" else { throw RoomError("이미 연결된 기기예요.") }
        let alert = PixelAlert(); alert.messageText = "이 기기의 기록을 백업하고 원래 계정의 기록을 불러올까요?"; alert.addButton(withTitle:"연결"); alert.addButton(withTitle:"취소"); guard alert.runModal() == .alertFirstButtonReturn else { return }
        self.requested = self.code.stringValue.replacingOccurrences(of:"-",with:"").trimmingCharacters(in:.whitespacesAndNewlines).uppercased()
        guard matches(self.requested,"^[A-Z0-9]{10}$") else { throw RoomError("연결 코드 10자리를 확인해 주세요.") }
        guard self.finishForLink() else { return }
        try await self.prepare(); guard let sync = self.sync, let auth = self.auth else { return }
        let uid = await auth.uid
        _ = try await sync.request("pairings/"+self.requested+"/candidate","PUT",uid)
        self.clearOffer(); self.status.stringValue = "원래 기기에서 승인해 주세요. 요청 기기 " + String(uid.prefix(6)); self.startTimer()
    } }
    private func check() async throws {
        guard let sync, let auth else { return }; let key = offered.isEmpty ? requested : offered
        let pair = try await sync.request("pairings/"+key).value
        guard DeviceSync.now-DeviceSync.num(pair,"created") <= 600000 else { timer?.invalidate(); clearOffer(); throw RoomError("코드가 만료됐어요.") }
        if !offered.isEmpty {
            let candidate = DeviceSync.str(pair,"candidate"); guard !candidate.isEmpty && pair["accepted"] == nil else { return }; timer?.invalidate()
            let alert = PixelAlert(); alert.messageText = "요청 기기 " + String(candidate.prefix(6)) + "…"; alert.informativeText = "직접 입력한 기기가 맞으면 연결을 승인하세요."; alert.addButton(withTitle:"승인"); alert.addButton(withTitle:"거절")
            guard alert.runModal() == .alertFirstButtonReturn else { _ = try await sync.request("pairings/"+key,"DELETE"); clearOffer(); status.stringValue = "연결을 거절했어요."; return }
            _ = try await sync.request("","PATCH",["deviceAccounts/"+candidate:["account":sync.account,"pair":key],"pairings/"+key+"/accepted":true]); clearOffer(); status.stringValue = "연결을 승인했어요. 같은 자리와 기록을 사용해요."
        } else if pair["accepted"] as? Bool == true {
            guard finishForLink() else { timer?.invalidate(); return }
            let uid = await auth.uid; let mapping = try await sync.request("deviceAccounts/"+uid).value
            try Settings.set("linkedUid",DeviceSync.str(mapping,"account")); try await prepare(); guard let current = self.sync else { return }; try await current.pull()
            try Settings.setMany(("cloudSync","1"),("room",DeviceSync.str(DeviceSync.obj(current.data,"profile"),"invite")),("pending","")); try current.mirror(); timer?.invalidate(); connected(); status.stringValue = "기기 연결이 완료됐어요."
        }
    }
}
