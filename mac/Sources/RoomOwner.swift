import Foundation

/// Someone asking to be let into one of my rooms (Windows: JoinRequest). Deleted once decided, so real names don't stay on the server.
struct JoinRequest {
    var uid = "", room = "", name = "", realName = "", referrer = ""
    var at: Int64 = 0
}

/// What a room's owner may do, as in Room.cs. Whether a room is mine is asked of the server each time, never of a setting or a nickname (2026-12-21).
extension Room {
    struct LogEntry { var at: Int64 = 0, from = "", name = "", to = "", toName = "", message = "", typed = false }
    struct Info { var id = "", name = "", entry = false, people: [(uid: String, name: String)] = [] }
    /// The record is kept this long, notes 7 days; older lines are taken off when the owner opens it.
    static let logDays = 30

    private static func read(_ invite: Invite, _ path: String, _ token: String) async throws -> Any? {
        let text = try await call("GET", invite.url(path, token), nil)
        return nonNull(try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]))
    }
    private static func tree(_ invite: Invite, _ path: String, _ token: String) async throws -> [String: Any] {
        try await read(invite, path, token) as? [String: Any] ?? [:]
    }
    private static func patch(_ invite: Invite, _ changes: [String: Any], _ token: String) async throws {
        _ = try await call("PATCH", invite.url("", token), json(changes))
    }
    private static let gone = NSNull()

    /// The rooms whose owner is me: the invite's own first, then the oldest. A room that refuses to say isn't mine;
    /// without a connection this throws, so a dropped Wi-Fi takes nobody's rooms away.
    static func owned(_ invite: Invite, me: String, token: String) async throws -> [(id: String, name: String)] {
        func refusable<T>(_ work: () async throws -> T) async throws -> T? {
            do { return try await work() } catch let error as RoomError where error.refused { return nil }
        }
        guard let listed = try await refusable({ try await tree(invite, "owned/" + me, token) }) else { return [] }
        let others = listed.keys.filter { $0 != invite.roomId && Invite.isRoomId($0) }.sorted { (DeviceSync.num(listed, $0), $0) < (DeviceSync.num(listed, $1), $1) }
        var mine: [(id: String, name: String)] = []
        for id in [invite.roomId] + others {
            let owner = try await refusable({ try await read(invite, "rooms/\(id)/owner", token) as? String ?? "" })
            if owner != me { continue }
            let name = try await refusable({ try await read(invite, "rooms/\(id)/name", token) as? String ?? "" })
            mine.append((id: id, name: name ?? ""))
        }
        return mine
    }

    /// My rooms, the front door first, each with who sits in it.
    static func loadMine(_ door: Invite, me: String, token: String) async throws -> [Info] {
        let mine = try await owned(door, me: me, token: token)
        if mine.isEmpty { throw RoomError("관리할 수 있는 방이 없어요.", refused: true) }
        var rooms: [Info] = [], entry = door.roomId
        for (id, _) in mine {
            let room = try await tree(door, "rooms/" + id, token)
            if id == door.roomId, Invite.isRoomId(DeviceSync.str(room, "entry")) { entry = DeviceSync.str(room, "entry") }
            let members = DeviceSync.obj(room, "members"), names = DeviceSync.obj(room, "names")
            var info = Info(id: id, name: DeviceSync.str(room, "name"))
            for uid in DeviceSync.obj(room, "approved").keys.sorted() {
                var name = DeviceSync.str(DeviceSync.obj(members, uid), "name")
                if name.isEmpty { name = DeviceSync.str(names, uid) }
                info.people.append((uid: uid, name: name.isEmpty ? "접속 전 · " + String(uid.suffix(4)) : name))
            }
            rooms.append(info)
        }
        var known: [String: String] = [:]
        for person in rooms.flatMap(\.people) where !person.name.hasPrefix("접속 전 · ") && known[person.uid] == nil { known[person.uid] = person.name }
        for i in rooms.indices {
            rooms[i].entry = rooms[i].id == entry
            rooms[i].people = rooms[i].people.map { (uid: $0.uid, name: known[$0.uid] ?? $0.name) }
        }
        return rooms
    }

    static func createRoom(_ invite: Invite, me: String, token: String, name: String) async throws {
        let room = "rooms/" + invite.roomId
        let changes: [String: Any] = [room + "/owner": me, "\(room)/approved/\(me)": true, room + "/name": name,
                                      "owned/\(me)/\(invite.roomId)": serverTime, "access/\(me)/\(invite.roomId)": true]
        try await patch(invite, changes, token)
    }
    static func rename(_ invite: Invite, _ room: String, _ name: String, token: String) async throws { _ = try await call("PUT", invite.url("rooms/\(room)/name", token), json(name)) }
    static func setEntry(_ invite: Invite, _ room: String, token: String) async throws { _ = try await call("PUT", invite.url("rooms/\(invite.roomId)/entry", token), json(room)) }

    private static func person(_ mine: [Info], _ uid: String, in room: String) -> String? { mine.first { $0.id == room }?.people.first { $0.uid == uid }?.name }
    private static func seat(_ uid: String, _ name: String, in room: String) -> [String: Any] { ["rooms/\(room)/approved/\(uid)": true, "rooms/\(room)/names/\(uid)": name, "access/\(uid)/\(room)": true] }
    private static func unseat(_ uid: String, from room: String) -> [String: Any] { ["rooms/\(room)/approved/\(uid)": gone, "rooms/\(room)/names/\(uid)": gone, "rooms/\(room)/members/\(uid)": gone, "access/\(uid)/\(room)": gone] }
    /// Lets someone of one room of mine into another as well.
    static func grant(_ invite: Invite, me: String, _ uid: String, from: String, to: String, token: String) async throws {
        let mine = try await loadMine(invite, me: me, token: token)
        guard let name = person(mine, uid, in: from), mine.contains(where: { $0.id == to }) else { throw RoomError("명단이 바뀌었어요. 새로고침해 주세요.") }
        try await patch(invite, seat(uid, name, in: to), token)
    }
    /// The same, then off the old room, in one write. I stay in every room I own.
    static func move(_ invite: Invite, me: String, _ uid: String, from: String, to: String, token: String) async throws {
        if from == to { return }
        if uid == me { throw RoomError("방장은 모든 방에 함께 있어요.") }
        let mine = try await loadMine(invite, me: me, token: token)
        guard let name = person(mine, uid, in: from), mine.contains(where: { $0.id == to }) else { throw RoomError("명단이 바뀌었어요. 새로고침한 뒤 다시 옮겨 주세요.") }
        var changes = seat(uid, name, in: to); changes["seats/" + uid] = to
        changes.merge(unseat(uid, from: from)) { _, new in new }
        try await patch(invite, changes, token)
    }
    static func removeAccess(_ invite: Invite, me: String, _ uid: String, from room: String, token: String) async throws {
        if uid == me { throw RoomError("방장은 모든 방에 함께 있어요.") }
        let mine = try await loadMine(invite, me: me, token: token)
        let left = mine.first { $0.id != room && person(mine, uid, in: $0.id) != nil }
        guard person(mine, uid, in: room) != nil, let left else { throw RoomError("친구에게 최소 한 개의 방을 남겨 주세요.") }
        var changes = unseat(uid, from: room)
        if try await read(invite, "seats/" + uid, token) as? String == room { changes["seats/" + uid] = left.id }
        try await patch(invite, changes, token)
    }

    // ---- Join requests ----
    static func requests(_ tree: [String: Any], in room: String) -> [JoinRequest] {
        let list: [JoinRequest] = tree.compactMap { uid, value in
            guard let r = value as? [String: Any], !DeviceSync.str(r, "name").isEmpty else { return nil }
            return JoinRequest(uid: uid, room: room, name: DeviceSync.str(r, "name"), realName: DeviceSync.str(r, "realName"), referrer: DeviceSync.str(r, "referrer"), at: DeviceSync.num(r, "at"))
        }
        return list.sorted { ($0.at, $0.uid) < ($1.at, $1.uid) }
    }
    static func requests(_ invite: Invite, in room: String, token: String) async throws -> [JoinRequest] { requests(try await tree(invite, "requests/" + room, token), in: room) }
    /// Seats them at the room's entry, or just drops the request. False when it had already been decided, here or on another of my devices.
    static func decide(_ invite: Invite, _ request: JoinRequest, approve: Bool, token: String) async throws -> Bool {
        let path = "requests/\(request.room)/\(request.uid)"
        if try await tree(invite, path, token).isEmpty { return false } // a timed-out reply may already have succeeded
        var changes: [String: Any] = [path: gone]
        if approve {
            let set = try await read(invite, "rooms/\(request.room)/entry", token) as? String ?? "", entry = Invite.isRoomId(set) ? set : request.room
            changes.merge(seat(request.uid, request.name, in: entry)) { _, new in new }
            changes["seats/" + request.uid] = entry
        }
        // The request goes with the decision, and the server refuses that once it has gone: of two devices at once only the first counts.
        do { try await patch(invite, changes, token) }
        catch let error as RoomError where error.refused { if try await tree(invite, path, token).isEmpty { return false }; throw error }
        return true
    }

    // ---- The message record ----
    /// Which lines stay, oldest first, and the ids of those past their days.
    static func keepLog(_ all: [String: Any], now: Int64) -> (lines: [LogEntry], old: [String]) {
        var lines: [LogEntry] = [], old: [String] = []
        for (id, value) in all {
            guard Invite.isRoomId(id), let v = value as? [String: Any] else { continue }
            let line = LogEntry(at: DeviceSync.num(v, "at"), from: DeviceSync.str(v, "from"), name: DeviceSync.str(v, "name"), to: DeviceSync.str(v, "to"), toName: DeviceSync.str(v, "toName"),
                                message: DeviceSync.str(v, "message"), typed: v["typed"] as? Bool ?? false)
            let days = FriendInteractions.isNote(line.message) ? 7 : logDays
            if line.at < now - Int64(days) * 86_400_000 { old.append(id) } else { lines.append(line) }
        }
        return (lines.sorted { $0.at < $1.at }, old)
    }
    static func loadLog(_ invite: Invite, _ room: String, token: String) async throws -> [LogEntry] {
        let kept = keepLog(try await tree(invite, "roomLogs/" + room, token), now: DeviceSync.now)
        if !kept.old.isEmpty {
            var changes: [String: Any] = [:]
            for id in kept.old { changes["roomLogs/\(room)/\(id)"] = gone }
            try await patch(invite, changes, token)
        }
        return kept.lines
    }
}
