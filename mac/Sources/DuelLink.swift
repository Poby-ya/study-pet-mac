import AppKit

/// duels/<번호>/meta: 신청할 때 정해지고 바뀌지 않는 것. Windows: DuelLink.cs.
struct DuelMeta {
    var id = "", room = "", host = "", guest = ""
    var version = 0, seed = 0, best = 0
    var order: [Int] = []
    var at: Int64 = 0

    static func parse(_ id: String, _ data: Any?) -> DuelMeta? {
        guard let d = data as? [String: Any] else { return nil }
        var meta = DuelMeta()
        meta.id = id; meta.room = DeviceSync.str(d, "room"); meta.host = DeviceSync.str(d, "host"); meta.guest = DeviceSync.str(d, "guest")
        meta.version = Int(DeviceSync.num(d, "v")); meta.seed = Int(DeviceSync.num(d, "seed")); meta.best = Int(DeviceSync.num(d, "best")); meta.at = DeviceSync.num(d, "at")
        meta.order = DeviceSync.str(d, "order").components(separatedBy: ",").map { Int($0) ?? -1 }
        guard [1, 3, 5].contains(meta.best), meta.order.count == meta.best, meta.order.allSatisfy({ $0 >= 0 && $0 < DuelGame.GAMES }),
              !meta.host.isEmpty, !meta.guest.isEmpty, meta.at > 0 else { return nil }
        return meta
    }
    var seconds: Int { order.map { DuelGame.SECONDS[$0] }.reduce(0, +) }
    static func length(_ seconds: Int) -> String { seconds < 60 ? "\(seconds)초" : seconds % 60 == 0 ? "\(seconds / 60)분" : "\(seconds / 60)분 \(seconds % 60)초" }
    static func format(_ best: Int) -> String { best == 1 ? "한 판" : best == 3 ? "3판 2선승" : "5판 3선승" }
    /// "쪽지 피구", or "5판 3선승".
    var what: String { best == 1 ? DuelGame.TITLES[order[0]] : Self.format(best) }
}

/// 대결 하나의 통신. 진행·끊김·승패는 모두 DuelGame(원본 tools/duel/4-link.ts)이 정하고, 여기서는 서버의 값을 넣고 보낼 것을 꺼내 보냅니다.
/// 방 스트림에는 아무것도 보내지 않습니다. 메인 스레드에서만 씁니다.
final class DuelLink {
    static let inviteMs: Int64 = 60_000
    /// 이 버전부터 대결할 수 있습니다. 휴대폰 앱은 이보다 낮은 번호를 씁니다.
    static func able(_ version: String) -> Bool {
        let parts = version.split(separator: ".").map { Int($0) ?? -1 }
        return parts.count == 3 && !parts.contains(-1) && !parts.lexicographicallyPrecedes([2, 8, 0])
    }

    // 서버 시각: 보낸 뒤 가장 빨리 돌아온 답에 적힌 시각으로 맞춥니다.
    private static var offset: Int64 = 0, bestTrip = Int64.max
    private static var here: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
    // 아직 맞춘 적이 없으면 다른 답의 머리글로 어림합니다. 1초 단위라, 작은 차이면 이 Mac의 시계를 그대로 씁니다.
    static var now: Int64 { here + (bestTrip != Int64.max ? offset : abs(Room.skew) > 2000 ? Room.skew : 0) }
    private static func stamp(_ reply: String) -> Int64? {
        guard let found = reply.range(of: "at\":[0-9]{13}", options: .regularExpression) else { return nil }
        return Int64(String(reply[found].suffix(13)))
    }
    private static func learn(_ reply: String, _ sent: Int64) {
        let back = here
        guard let at = stamp(reply), back - sent <= bestTrip else { return }
        bestTrip = back - sent; offset = at - (sent + back) / 2
    }

    let game = DuelGame()
    let meta: DuelMeta
    let side: Int
    var peer: String { side == 0 ? meta.guest : meta.host }
    private let channel: Room
    private let basis: Int64
    private var stream: Room?
    private var heard = 0.0, askedSecret = 0, sends = 0
    private var disposed = false, fetching = false

    var clock: Int { Int(Self.now - basis) }
    var phase: Int { game.phase(clock) }

    init(_ channel: Room, _ meta: DuelMeta, _ side: Int) {
        self.channel = channel; self.meta = meta; self.side = side; basis = meta.at - 1
        game.linkStart(meta.id, meta.host, meta.guest, side, meta.best, meta.order, meta.seed)
        listen()
    }

    /// 신청을 보내고 연결합니다. 접수가 닫혔거나 방을 나갔으면 refused인 RoomError.
    @MainActor static func invite(_ channel: Room, device: String, me: String, friend: String, best: Int, order: [Int]) async throws -> DuelLink {
        var meta = DuelMeta()
        meta.id = Room.randomId(20); meta.room = channel.channelId; meta.host = me; meta.guest = friend
        meta.version = DuelGame.RULES; meta.seed = Int.random(in: 1..<2_147_483_647); meta.best = best; meta.order = order
        bestTrip = Int64.max
        let sent = here
        let reply = try await channel.patchJson(paper(meta, 0).inviteBody(channel.channelId, device))
        learn(reply, sent)
        meta.at = stamp(reply) ?? now
        return DuelLink(channel, meta, 0)
    }
    /// 수락. 서버가 받아 준 순간부터 대결입니다.
    @MainActor static func accept(_ channel: Room, device: String, _ meta: DuelMeta) async throws -> DuelLink {
        bestTrip = Int64.max
        let sent = here
        learn(try await channel.patchJson(paper(meta, 1).acceptBody(channel.channelId, device)), sent)
        return DuelLink(channel, meta, 1)
    }
    /// 시작 전의 취소와 거절.
    @MainActor static func cancel(_ channel: Room, _ meta: DuelMeta) async { _ = try? await channel.patchJson(paper(meta, 0).cancelBody(channel.channelId)) }
    private static func paper(_ meta: DuelMeta, _ side: Int) -> DuelGame {
        let game = DuelGame()
        game.linkStart(meta.id, meta.host, meta.guest, side, meta.best, meta.order, meta.seed)
        return game
    }
    @MainActor static func read(_ channel: Room, _ id: String) async throws -> DuelMeta? { DuelMeta.parse(id, try await channel.readValue("duels/\(id)/meta")) }
    /// 새 대결을 잠시 받지 않는 중인지. 값이 없거나 읽지 못하면 받는 중입니다(측정이 늦었다고 막지 않음).
    @MainActor static func closed(_ channel: Room) async -> Bool {
        let budget = try? await channel.readValue("duelBudget")
        return (budget as? [String: Any])?["closed"] as? Bool == true
    }
    @MainActor static func accepted(_ channel: Room, _ id: String) async throws -> Bool { try await channel.readValue("duels/\(id)/accept") is [String: Any] }
    /// 친구 계정 → (이긴 수, 진 수).
    @MainActor static func scores(_ channel: Room, _ me: String) async throws -> [String: (won: Int, lost: Int)] {
        let all = try await channel.readValue("duelScores/" + me) as? [String: Any] ?? [:]
        var result: [String: (won: Int, lost: Int)] = [:]
        for (id, value) in all { if let v = value as? [String: Any] { result[id] = (won: Int(DeviceSync.num(v, "w")), lost: Int(DeviceSync.num(v, "l"))) } }
        return result
    }

    private func listen() {
        stream?.dispose(); heard = ProcessInfo.processInfo.systemUptime
        stream = channel.watchEvents("duels/" + meta.id) { [weak self] type, path, data in self?.receive(type, path, data) }
    }
    func receive(_ type: String, _ path: String, _ data: Any?) {
        if disposed { return }
        heard = ProcessInfo.processInfo.systemUptime
        if type == "put" && path == "/" { game.linkClear() }
        leaves(path.split(separator: "/").map(String.init), data)
        game.refresh(clock)
    }
    private func leaves(_ at: [String], _ raw: Any?) {
        guard let value = Room.nonNull(raw) else { return }
        if let node = value as? [String: Any] {
            for (key, child) in node { leaves(at + key.split(separator: "/").map(String.init), child) }
            return
        }
        guard let first = at.first, let kind = DuelGame.KINDS.firstIndex(of: first) else { return }
        var n: [Int] = []
        for part in at.dropFirst() { n.append(DuelGame.FIELDS.firstIndex(of: part) ?? Int(String(part.dropFirst())) ?? 0) }
        while n.count < 3 { n.append(0) }
        var v = (value as? NSNumber)?.int64Value ?? 1, tick = 0
        if kind == 2 { tick = Int(v % 4096); v /= 4096 } else if v > 1_000_000_000_000 { v -= basis }
        guard v >= Int64(Int32.min), v <= Int64(Int32.max) else { return }
        game.put(kind, n[0], n[1], n[2], Int(v), tick)
    }

    /// 화면마다 한 번: 진행하고, 보낼 것이 있으면 보냅니다.
    func frame() {
        if disposed { return }
        let now = clock
        game.advance(now)
        let body = game.poll(now)
        if !body.isEmpty { post(game.message, body) }
        let want = game.wanted()
        if want > 0 && !fetching && now - askedSecret > 250 { askedSecret = now; reveal((want - 1) / 2, (want - 1) % 2) }
        // 내가 1~2초마다 쓰는 신호가 스트림으로 되돌아옵니다. 5초 넘게 조용하면 끊긴 스트림이라 새로 엽니다.
        if !game.done() && game.accepted && ProcessInfo.processInfo.systemUptime - heard > 5 { listen() }
    }
    private func post(_ message: Int, _ body: String) {
        let sent = Self.here, at = clock
        sends += 1
        let silent = sends > 3 && sends % 8 != 0
        Task { @MainActor in
            var answer = 1
            do { Self.learn(try await self.channel.patchJson(body, silent: silent), sent) }
            catch { answer = (error as? RoomError)?.refused == true ? -1 : 0 }
            if !self.disposed { self.game.ack(message, answer, at) }
        }
    }
    private func reveal(_ turn: Int, _ side: Int) {
        fetching = true
        let match = game.loaded
        Task { @MainActor in
            let value = try? await self.channel.readValue("duelSecrets/\(self.meta.id)/m\(match)/t\(turn)/p\(side)")
            if let number = value as? NSNumber, !self.disposed { self.game.reveal(match, turn, side, number.intValue) }
            self.fetching = false
        }
    }
    func dispose() { disposed = true; stream?.dispose() }
}

/// 대결 화면의 펫: 책상 위 펫과 같은 도트를 다섯 자세로 넘깁니다(방석은 뺌).
/// 몸은 17×12칸이지만 모자와 왕관이 위로 7칸까지 나가므로, 둘레에 여유를 둔 PETW×PETH칸에 담습니다.
enum DuelPets {
    private static let frames = ["sit", "walkA", "walkB", "happy", "lie"]
    private static func rgb(_ paint: NSColor) -> Int {
        let r = Int((paint.redComponent * 255).rounded()), g = Int((paint.greenComponent * 255).rounded()), b = Int((paint.blueComponent * 255).rounded())
        return r << 16 | g << 8 | b
    }
    static func pixels(_ first: Animal?, _ second: Animal?) -> [Int] {
        var all = [Int](repeating: -1, count: 2 * frames.count * DuelGame.PETH * DuelGame.PETW)
        for p in 0..<2 {
            // 펫이 없으면 고양이와 강아지가 대신 나옵니다.
            var stand = Animal(); stand.kind = p
            var pet = ((p == 0 ? first : second) ?? stand).atDesk
            pet.bed = 0
            for (f, frame) in frames.enumerated() {
                for layer in AnimalArt.layers(pet, frame) {
                    for (j, row) in layer.grid.enumerated() {
                        for (i, c) in row.enumerated() {
                            let y = layer.y + j + DuelGame.PETDY, x = layer.x + i + DuelGame.PETDX
                            guard y >= 0, y < DuelGame.PETH, x >= 0, x < DuelGame.PETW, let paint = Sprites.palette[c] else { continue }
                            all[((p * frames.count + f) * DuelGame.PETH + y) * DuelGame.PETW + x] = rgb(paint)
                        }
                    }
                }
            }
        }
        return all
    }
}
