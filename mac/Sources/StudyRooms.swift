import Foundation

/// One line of my mailbox: come in, or sent from any of my devices (Windows: Letter).
final class Letter {
    let id: String, who: String, name: String, room: String, text: String, at: Int64, mine: Bool
    var seen: Bool
    init(_ id: String, _ from: [String: Any]) {
        func of(_ key: String) -> String { from[key] as? String ?? "" }
        self.id = id; who = of("who"); name = of("name"); room = of("room"); text = of("text")
        at = (from["at"] as? NSNumber)?.int64Value ?? 0; mine = of("way") == "out"; seen = from["seen"] as? Bool == true
    }
}

/// A room is a chalkboard filter. All permitted rooms carry one shared study state.
final class StudyRooms {
    private let invite: Invite
    private let me: String
    private let token: @Sendable () async throws -> String
    private let shares: () -> Bool
    private var channels: [String: Room] = [:]
    private var snapshots: [String: [Member]] = [:]
    private var monitor: Room?
    private(set) var gifts: GiftBox?
    var giftsChanged: ((String) -> Void)?
    private var status: [String: Any]?
    private var viewingDevice = ""
    private var setupError = ""
    private var disposed = false
    private(set) var selected: String
    var changed: (([Member]) -> Void)?
    var chatSignal: ((Room,String,String,String,String,Int64,String) -> Void)?
    var poked: ((Poke) -> Void)?
    var duelInvited: ((Room, String, String, Int64) -> Void)?
    var choices: [(id: String, name: String)] {
        channels.map { (id: $0.key, name: $0.value.name.isEmpty ? "방 · " + String($0.key.suffix(4)) : $0.value.name) }.sorted { $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name }
    }
    var name: String { channels[selected]?.name ?? "" }
    var boardName: String {
        let list = choices
        guard list.count > 1, let index = list.firstIndex(where: { $0.id == selected }) else { return name }
        return "\(index + 1)/\(list.count) ↻  \(list[index].name)"
    }
    var error: String { setupError.isEmpty ? channels.values.first(where: { !$0.error.isEmpty })?.error ?? "" : setupError }
    var boardMembers: [Member] { snapshots[selected] ?? [] }
    /// Each room's members under its name, in the order of choices: lists that group friends by room.
    var byRoom: [(name: String, members: [Member])] { choices.map { ($0.name, snapshots[$0.id] ?? []) } }

    // ---- The rooms I own (Windows: StudyRooms) ----
    /// The rooms the server says are mine, the front door (whose code newcomers get) first; empty until asked.
    private(set) var owned: [(id: String, name: String)] = []
    var ownedChanged: (() -> Void)?, requested: (([JoinRequest]) -> Void)?
    /// The invite whose room is my front door.
    var door: Invite { owned.first.map { invite.withRoom($0.id) } ?? invite }
    private var doorWatch: Room?, doorId = "", waiting: [String: [JoinRequest]] = [:], asks = 0

    /// Asks the server again which rooms are mine. False without a connection: what was known stays.
    @MainActor @discardableResult func checkOwned() async -> Bool {
        asks += 1; let turn = asks
        let now: [(id: String, name: String)]
        do { now = try await Room.owned(invite, me: me, token: try await token()) } catch { return false }
        if disposed || turn != asks { return !disposed } // a later answer is on its way
        if now.map(\.id) == owned.map(\.id) && now.map(\.name) == owned.map(\.name) { return true }
        owned = now
        let front = now.first?.id ?? ""
        if front != doorId {
            doorWatch?.dispose(); doorWatch = nil; doorId = front
            if !front.isEmpty {
                let base = Room(invite: invite.withRoom(front), me: me, token: token, followSeat: false, listenToRoom: false)
                doorWatch = base.watchTree("requests/" + front) { [weak self] tree in
                    guard let self, !self.disposed, self.doorId == front else { return }
                    self.hold(front, Room.requests(tree, in: front))
                }
            }
        }
        waiting = waiting.filter { row in now.contains { $0.id == row.key } }
        requested?(allWaiting); ownedChanged?()
        return true
    }
    private func hold(_ id: String, _ list: [JoinRequest]) {
        guard owned.contains(where: { $0.id == id }), waiting[id].map({ $0.map(\.uid) != list.map(\.uid) }) ?? true else { return }
        waiting[id] = list; requested?(allWaiting)
    }
    private var allWaiting: [JoinRequest] { waiting.values.flatMap { $0 }.sorted { $0.at < $1.at } }
    /// My other rooms' requests: asked now and then, not streamed, as each stream holds one of the database's 100 connections.
    @MainActor func checkRequests() async {
        for id in owned.dropFirst().map(\.id) {
            guard let credential = try? await token(), let list = try? await Room.requests(invite, in: id, token: credential), !disposed else { continue }
            hold(id, list)
        }
    }
    /// False when another of my devices had already decided.
    @MainActor func decide(_ request: JoinRequest, approve: Bool) async throws -> Bool {
        let done = try await Room.decide(invite, request, approve: approve, token: try await token())
        if var list = waiting[request.room] { list.removeAll { $0.uid == request.uid }; waiting[request.room] = list }
        return done
    }

    /// shares: whether other devices of mine use this account (Room.shares).
    init(invite: Invite, me: String, token: @escaping @Sendable () async throws -> String, shares: @escaping () -> Bool = { false }) {
        self.invite = invite; self.me = me; self.token = token; self.shares = shares
        selected = Settings.get("viewRoom")
        Task { @MainActor [weak self] in
            while let self, !self.disposed {
                let reached = await self.checkOwned()
                if reached { await self.checkRequests() }
                try? await Task.sleep(nanoseconds: (!reached ? 10 : self.owned.isEmpty ? 600 : 120) * 1_000_000_000)
            }
        }
        Task { @MainActor in
            while !disposed {
            do {
                let credential = try await token()
                let text = try await Room.call("GET", invite.url("access/" + me, credential), nil)
                let map = (try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])) as? [String: Any] ?? [:]
                var ids = map.filter { $0.value as? Bool == true && Invite.isRoomId($0.key) }.map(\.key)
                let legacy = ids.isEmpty
                if legacy, let id = try await Room.resolve(invite, me: me, token: credential) { ids = [id] }
                guard !disposed else { return }
                setupError = ""
                sync(ids)
                monitor = Room(invite: invite, me: me, token: token, followSeat: false, watchAccess: true, listenToRoom: false)
                if let monitor {
                    gifts = GiftBox(monitor, me) { [weak self] name in self?.giftsChanged?(name) }
                }
                var hasIndex = !legacy
                monitor?.accessChanged = { [weak self] ids in
                    if !ids.isEmpty { hasIndex = true }
                    if hasIndex { self?.sync(ids) }
                }
                return
            } catch {
                if !disposed {
                    setupError = "여러 방에 연결하지 못했어요. 방장의 최신 보안 규칙 게시와 인터넷 연결을 확인해 주세요. " + describe(error)
                    changed?([])
                }
            }
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
    }

    private func sync(_ ids: [String]) {
        guard !disposed else { return }
        for id in Array(channels.keys) where !ids.contains(id) {
            if let channel = channels.removeValue(forKey: id) {
                if !viewingDevice.isEmpty { channel.setViewing(viewingDevice, false) }
                channel.dispose()
            }
            snapshots.removeValue(forKey: id)
        }
        for id in ids where channels[id] == nil {
            let channel = Room(invite: invite.withRoom(id), me: me, token: token, followSeat: false)
            channels[id] = channel
            channel.shares = shares
            channel.changed = { [weak self, weak channel] members in
                guard let self, let channel, !self.disposed, self.channels[id] === channel else { return }
                self.snapshots[id] = members
                self.changed?(Self.merge(Array(self.snapshots.values)))
            }
            channel.chatSignal = { [weak self] r,h,g,s,slot,at,name in if let self, !self.disposed, self.channels[id] === r { self.chatSignal?(r,h,g,s,slot,at,name) } }
            channel.duelInvited = { [weak self] r, from, duel, at in if let self, !self.disposed, self.channels[id] === r { self.duelInvited?(r, from, duel, at) } }
            channel.poked = { [weak self] poke in if let self, !self.disposed, self.channels[id] != nil { self.poked?(poke) } }
            channel.connected = { [weak self] in
                guard let self, !self.disposed, self.shares(), Date().timeIntervalSince(self.mailAsked) > 10 else { return }
                Task { @MainActor in await self.readMail() }
            }
            if let status { channel.publish(status) }
            if !viewingDevice.isEmpty { channel.setViewing(viewingDevice, true) }
        }
        if channels[selected] == nil {
            selected = ids.contains(invite.roomId) ? invite.roomId : ids.sorted().first ?? ""
            try? Settings.set("viewRoom", selected)
        }
        changed?(Self.merge(Array(snapshots.values)))
    }

    static func merge(_ rooms: [[Member]]) -> [Member] {
        var unique: [String: Member] = [:]
        for member in rooms.flatMap({ $0 }) {
            if unique[member.id] == nil || unique[member.id]!.updated < member.updated { unique[member.id] = member }
        }
        return unique.values.sorted { $0.name < $1.name }
    }

    func select(_ id: String) throws {
        guard channels[id] != nil else { return }
        try Settings.set("viewRoom", id); selected = id
        changed?(Self.merge(Array(snapshots.values)))
    }
    func next() throws {
        let list = choices
        if list.count > 1 { try select(list[((list.firstIndex { $0.id == selected } ?? -1) + 1) % list.count].id) }
    }
    func publish(_ value: [String: Any]) { gifts?.shareOwned(); status = value; channels.values.forEach { $0.publish(value) } }
    func forget() { channels.values.forEach { $0.forget() } }
    func setViewing(_ device: String, _ viewing: Bool) {
        guard !device.isEmpty, viewing || !viewingDevice.isEmpty else { return }
        viewingDevice = viewing ? device : ""
        channels.values.forEach { $0.setViewing(device, viewing) }
    }
    func poke(_ to: String, _ value: [String: Any]) { channel(of: to)?.poke(to, value, name: nameOf(to)) }
    func leaveNote(_ to: String, _ value: [String: Any]) { channel(of: to)?.leaveNote(to, value, name: nameOf(to)) }
    private func nameOf(_ to: String) -> String { snapshots.values.joined().first { $0.id == to }?.name ?? "" }

    // ---- My mailbox, shared with my phone and other PCs (Room.shares; Windows: StudyRooms.ReadMail) ----
    var mailRead: (([Letter]) -> Void)?
    private var mailAsked = Date.distantPast
    /// What came and went in the last week, oldest first. The older is taken out here, as on the phone.
    @MainActor func readMail() async {
        guard !disposed, shares() else { return }
        mailAsked = Date()
        guard let credential = try? await token(), let text = try? await Room.call("GET", invite.url("mail/" + me, credential), nil),
              let all = try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]) else { return } // offline, or rules from before 2.6: next time
        let letters = (all as? [String: Any] ?? [:]).compactMap { row in (row.value as? [String: Any]).map { Letter(row.key, $0) } }.sorted { $0.at < $1.at }
        let since = Int64(Date().timeIntervalSince1970 * 1000) - Room.missedPokeMs
        let old = letters.filter { $0.at < since }
        if !old.isEmpty { _ = try? await Room.call("PATCH", invite.url("", credential), Room.json(Dictionary(uniqueKeysWithValues: old.map { ("mail/\(me)/\($0.id)", NSNull()) }))) }
        if !disposed { mailRead?(letters.filter { $0.at >= since }) }
    }
    func seen(_ letter: Letter) { (channels[letter.room] ?? channels.values.first)?.seen(letter.id) }
    /// Into the record of the room the friend I sent to sits in.
    func log(to: String, _ line: [String: Any]) { channel(of: to)?.log(line) }
    /// Every room I share with `uid`, the board's room first (Windows: StudyRooms.Shared).
    func shared(_ uid: String) -> [(channel: Room, name: String, mate: Member, latest: Int64)] {
        choices.sorted { $0.id == selected && $1.id != selected }.compactMap { choice in
            guard let channel = channels[choice.id], let list = snapshots[choice.id], let mate = list.first(where: { $0.id == uid }) else { return nil }
            return (channel, choice.name, mate, Room.latest(list))
        }
    }
    func channel(_ id: String) -> Room? { channels[id] }
    func channel(of to: String) -> Room? {
        snapshots.first(where: { $0.value.contains(where: { $0.id == to }) }).flatMap { channels[$0.key] }
    }
    func leave() { setViewing(viewingDevice, false); channels.values.forEach { $0.leave() } }
    func flush() {
        let pending = channels.values.compactMap { $0.pendingWrites() }
        let done = DispatchSemaphore(value: 0)
        Task.detached { for task in pending { await task.value }; done.signal() }
        _ = done.wait(timeout: .now() + 2)
    }
    func dispose() { setViewing(viewingDevice, false); disposed = true; gifts?.dispose(); monitor?.dispose(); doorWatch?.dispose(); channels.values.forEach { $0.dispose() } }
}
