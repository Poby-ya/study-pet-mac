import Foundation

/// One person in the room, as everyone else sees them.
struct Member {
    var id = ""
    var name = ""
    var subject = ""
    var state = "off" // studying, paused, off
    var girl = false
    var backdrop: [String:Any]? = nil
    var customization: [String:Any]? = nil
    var extra = ""
    var version = ""
    var style = ""     // Look.code; empty from versions before random looks
    var minutes = 0    // as last reported; use shownMinutes to show it
    var updated: Int64 = 0 // server clock, ms
    var viewingAt: Int64 = 0
    var desktopAt: Int64 = 0 // the same from their PCs alone: a phone looking on cannot be called to a duel (2.6)
    var drink: Sprites.Drink = .none // from desks/{uid}; none from older versions or rules
    var laptop = false
    var waiting = "" // a poke left for them and not yet picked up (their app is off)
    var secondAnimal: Animal? = nil
    var feeling = 0 // feelings/{uid}: how they feel while studying (Feelings.all); 0 from older versions or rules
    var animalData: Any? = nil // pets/{uid}: their desk pet; none from older versions or with it put away
    var animal: Animal? { Animal.fromData(animalData) }
    var phone: Bool { version.hasPrefix(Room.phoneVersion) }
    /// The phone reports only what changes (a locked screen sends nothing), so its minutes run on from there.
    var shownMinutes: Int { phone && state == "studying" ? minutes + max(0, Int((Int64(Date().timeIntervalSince1970 * 1000) - updated) / 60_000)) : minutes }
    var look: Look {let value=Look.parse(style,girl:girl).withExtras(extra);return customization == nil ? value : value.withCustomization(Customization.parse(customization,value))}
}

/// A friend came over to wake you up.
struct Poke {
    var from = ""
    var name = ""
    var message = ""
    var girl = false
    var extra = ""
    var style = ""
    var at: Int64 = 0
    var delivery = "", receipt = ""
    var missed = false // it was waiting when we connected: sent while the app was off
    var room = "", letter = "" // where it came from, and its number in my mailbox
    var look: Look { Look.parse(style, girl: girl).withExtras(extra) }
}

struct RoomError: Error {
    let message: String
    /// Firebase answered, and said no (as opposed to not answering at all).
    var refused = false
    var invalidIdentity = false
    init(_ message: String, refused: Bool = false) {
        self.message = message
        self.refused = refused
    }
}

/// What went wrong, in words for the menu or a message box.
func describe(_ error: Error) -> String { (error as? RoomError)?.message ?? error.localizedDescription }

/// What an invite code holds: the database, the room, and the project's Web API key for
/// anonymous sign-in. Written as https://{database}/rooms/{room}?key={apiKey}. Without a
/// key it only works on this machine (the local test server, which has no sign-in).
struct Invite {
    let database: String
    let roomId: String
    let key: String

    var code: String { "\(database)/rooms/\(roomId)" + (key.isEmpty ? "" : "?key=" + key) }

    func url(_ path: String, _ token: String) -> String {
        "\(database)/\(path).json" + (token.isEmpty ? "" : "?auth=" + escape(token))
    }

    static func parse(_ text: String) -> Invite? {
        guard let parsed = Invite.database(text) else { return nil }
        let (components, database) = parsed
        let segments = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).components(separatedBy: "/")
        guard segments.count == 2, segments[0] == "rooms", isRoomId(segments[1]) else { return nil }
        let key = (components.percentEncodedQuery ?? "").split(separator: "&").first { $0.hasPrefix("key=") }.map { String($0.dropFirst(4)) } ?? ""
        guard keyFits(components, key) else { return nil }
        return Invite(database: database, roomId: segments[1], key: key)
    }

    /// Another room in the same database, e.g. the one the owner seated me in.
    func withRoom(_ roomId: String) -> Invite { Invite(database: database, roomId: roomId, key: key) }

    static func isRoomId(_ text: String) -> Bool { matches(text, "^[a-z0-9]{16,40}$") }

    // A real database needs sign-in, so a key; the local test server takes none.
    private static func keyFits(_ components: URLComponents, _ key: String) -> Bool {
        isLoopback(components) ? key.isEmpty : matches(key, "^AIza[0-9A-Za-z_-]{30,45}$")
    }

    private static func isLoopback(_ components: URLComponents) -> Bool {
        let host = components.host?.lowercased() ?? ""
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        return host == "localhost" || host == "[::1]" || host == "::1" ||
            (parts.count == 4 && parts[0] == "127" && parts.allSatisfy { Int($0).map { (0...255).contains($0) } ?? false })
    }

    /// https anywhere, or plain http on this machine; and the scheme://host[:port] part.
    private static func database(_ text: String) -> (URLComponents, String)? {
        guard let components = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = components.scheme?.lowercased(), let host = components.host?.lowercased(), !host.isEmpty,
              components.user == nil, components.password == nil, components.fragment == nil,
              (scheme == "http" && isLoopback(components)) ||
                (scheme == "https" && (components.port == nil || components.port == 443) &&
                    (host.hasSuffix(".firebaseio.com") || host.hasSuffix(".firebasedatabase.app"))) else { return nil }
        let defaultPort = scheme == "https" ? 443 : 80
        let port = components.port.map { $0 == defaultPort ? "" : ":\($0)" } ?? ""
        return (components, "\(scheme)://\(host)\(port)")
    }
}

func matches(_ text: String, _ pattern: String) -> Bool { text.range(of: pattern, options: .regularExpression) != nil }

func escape(_ text: String) -> String {
    text.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")) ?? text
}

/// Anonymous sign-in with Firebase Authentication, like Auth.cs, so the database rules can
/// tell who is writing. The first call signs up (Firebase makes a user id for this
/// install); later calls refresh the hour-long ID token.
actor Auth {
    private let apiKey: String
    private let remember: Bool
    private var refreshToken: String
    private var idToken = ""
    private var expires = Date.distantPast
    private var pending: Task<String, Error>?

    /// This install's Firebase user id; empty until the first sign-in.
    private(set) var uid: String

    /// `remember: false` keeps the identity in memory only (the self-test's clients).
    init(apiKey: String, remember: Bool = true) {
        self.apiKey = apiKey
        self.remember = remember
        uid = remember ? Settings.get("uid") : ""
        // shortcut: the refresh token sits in settings.txt in the user's own Library, not the
        // Keychain, because an ad-hoc signed app would ask for Keychain access after every update.
        refreshToken = remember ? Settings.get("refresh") : ""
    }

    /// A valid ID token, signing up or refreshing when needed. One renewal at a time, so
    /// two callers never sign up twice.
    func token() async throws -> String {
        if !idToken.isEmpty && Date() < expires { return idToken }
        if let pending { return try await pending.value }
        let saved = (uid, refreshToken, idToken, expires)
        let task = Task<String, Error> {
            do { return try await self.renew() }
            catch { (self.uid, self.refreshToken, self.idToken, self.expires) = saved; throw error }
        }
        pending = task
        defer { pending = nil }
        return try await task.value
    }

    private func renew() async throws -> String {
        var seconds = ""
        if !refreshToken.isEmpty && !uid.isEmpty {
            do {
                let reply = try await Auth.post("https://securetoken.googleapis.com/v1/token?key=" + apiKey,
                                                type: "application/x-www-form-urlencoded",
                                                body: "grant_type=refresh_token&refresh_token=" + escape(refreshToken))
                idToken = Auth.str(reply, "id_token")
                refreshToken = Auth.str(reply, "refresh_token")
                uid = Auth.str(reply, "user_id")
                seconds = Auth.str(reply, "expires_in")
            } catch let error as RoomError where error.invalidIdentity {
                // Firebase turned the token down (another project's, or a deleted user): start over
                // below. A plain network error propagates instead, so being offline never costs the uid.
                if Settings.get("cloudSync") == "1" { throw RoomError("기기 연결을 다시 확인해 주세요. 기존 기록은 보관했어요.") }
                refreshToken = ""
                uid = ""
            }
        }
        if uid.isEmpty {
            let reply = try await Auth.post("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + apiKey,
                                            type: "application/json", body: #"{"returnSecureToken":true}"#)
            idToken = Auth.str(reply, "idToken")
            refreshToken = Auth.str(reply, "refreshToken")
            uid = Auth.str(reply, "localId")
            seconds = Auth.str(reply, "expiresIn")
        }
        guard !uid.isEmpty, !idToken.isEmpty, !refreshToken.isEmpty else { throw RoomError("로그인 응답을 읽지 못했어요. 다시 시도해 주세요.") }
        // Renew five minutes early, so a token never runs out mid-request.
        expires = Date().addingTimeInterval(Double((Int(seconds) ?? 3600) - 300))
        if remember {
            try Settings.setMany(("uid", uid), ("refresh", refreshToken))
        }
        return idToken
    }

    private static func post(_ url: String, type: String, body: String) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: url)!, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue(type, forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(body.utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        let reply = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if !(200..<300).contains(status) {
            var error = RoomError(explain(reply, status), refused: true)
            let code = (reply["error"] as? [String: Any])?["message"] as? String ?? ""
            error.invalidIdentity = ["INVALID_REFRESH_TOKEN", "TOKEN_EXPIRED", "USER_NOT_FOUND"].contains(code)
            throw error
        }
        return reply
    }

    /// Firebase's error codes, in words the person can act on.
    private static func explain(_ reply: [String: Any], _ status: Int) -> String {
        let code = (reply["error"] as? [String: Any])?["message"] as? String ?? ""
        if code.contains("CONFIGURATION_NOT_FOUND") { return "Firebase Authentication을 먼저 시작하고 로그인 방법에서 익명을 켜 주세요." }
        if code.contains("OPERATION_NOT_ALLOWED") || code.contains("ADMIN_ONLY_OPERATION") {
            return "Firebase에서 익명 로그인이 꺼져 있어요. Authentication → 로그인 방법 → 익명을 켜 주세요."
        }
        if code.range(of: "API key", options: .caseInsensitive) != nil || code.contains("API_KEY") {
            return "웹 API 키가 맞지 않아요. 프로젝트 설정 → 일반의 웹 API 키를 다시 확인해 주세요."
        }
        return "로그인하지 못했어요 (\(status) \(code))"
    }

    private static func str(_ reply: [String: Any], _ key: String) -> String { reply[key] as? String ?? "" }
}

/// A study room in a Firebase Realtime Database through its REST API, speaking exactly
/// what the Windows app's Room.cs speaks. Writes are plain PUTs, one at a time in order;
/// a streaming GET (server-sent events) keeps a local copy of the room current. Every call
/// carries the signed-in user's token. What a room's owner may do is in RoomOwner.swift;
/// a first room is still made on Windows.
///
/// seats/{uid}                  = the room that person sits in (the owner moves people)
/// rooms/{room}/name            = the room's name, set by the owner
/// rooms/{room}/owner           = owner's uid
/// rooms/{room}/approved/{uid}  = true (written by the owner)
/// rooms/{room}/members/{uid}   = { name, look, style, state, subject, minutes, updated }
/// rooms/{room}/pokes/{to}      = { from, name, look, style, message, at }
/// rooms/{room}/notes/{to}/{id} = the same, one per note (v0.7.1): none is overwritten while the app is off
/// requests/{room}/{uid}        = { name, realName, referrer, look, style, at }
private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

final class Room: @unchecked Sendable {
    enum Standing { case approved, waiting, rejected }

    /// Heartbeats go out every minute; three missed ones and the person counts as away.
    static let staleMs: Int64 = 3 * 60_000
    /// The Android app's mark in versions/{uid}: it keeps notes (0.7.1) and plays no duels (2.6). Its last word stands
    /// this long, for the shared timer runs on while the phone lies locked.
    static let phoneVersion = "0.99."; static let phoneMs: Int64 = 6 * 3_600_000
    static let maxNameLength = 12
    static let maxRealNameLength = 20
    static let boardLines = 6
    static let serverTime = [".sv": "timestamp"]

    private static let stream: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpMaximumConnectionsPerHost = 128
        config.timeoutIntervalForRequest = 75 // Firebase sends a keep-alive every 30 s; Windows: Room.StallTimeout
        return URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }()

    /// After sleep or a Wi-Fi change the old streams can be dead without saying so until the timeout: drop
    /// them, and not the writes sharing the session, so every listener reconnects at once.
    static func reconnectStreams() {
        stream.getAllTasks { tasks in
            for task in tasks where task.originalRequest?.value(forHTTPHeaderField: "Accept") == "text/event-stream" { task.cancel() }
        }
    }

    private let invite: Invite
    private let me: String
    private let token: @Sendable () async throws -> String
    private let writeLock = NSLock()
    private var lastWrite: Task<Void, Never>?
    private var listeners: [Task<Void, Never>] = []
    private var tree: [String: Any] = [:]        // only touched by the room listener
    private var lastPokeAt: Int64 = -1           // -1 until the first snapshot: pokes already waiting then are stale

    /// Called on the main thread with everyone in the room.
    var chatSignal: ((Room,String,String,String,String,Int64,String) -> Void)?
    var connected: (() -> Void)?
    private var seenChat: [String:String] = [:]
    var channelId: String { invite.roomId }
    func chatRead(_ path: String) async throws -> [String:Any] {
        let data = try await Room.call("GET", invite.url(path, try await token()), nil)
        return try JSONSerialization.jsonObject(with: Data(data.utf8), options: [.fragmentsAllowed]) as? [String:Any] ?? [:]
    }
    func patchTree(_ fields: [String:Any]) async throws {
        _ = try await Room.call("PATCH", invite.url("", try await token()), Room.json(fields))
    }
    func watchTree(_ path: String, changed: @escaping ([String:Any]) -> Void) -> Room {
        let watcher = Room(invite: invite, me: me, token: token, followSeat: false, listenToRoom: false)
        watcher.listeners.append(Task.detached { [weak watcher] in
            guard let watcher else { return }
            var tree: [String:Any] = [:]
            await watcher.listen(path) { type, json in
                guard let e = Room.event(json) else { return }
                tree = Room.applyEvent(tree, type, e.path, e.data)
                let snapshot = tree
                DispatchQueue.main.async { if !watcher.disposed { changed(snapshot) } }
            }
        }); return watcher
    }
    /// 1대1: 나에게 온 신청(방, 보낸 사람, 번호, 시각). 거둬 가면 번호가 "".
    var duelInvited: ((Room, String, String, Int64) -> Void)?
    private var seenDuel = "" // room listener only
    /// Every event under `path` as it comes, on the main thread (watchTree gives whole snapshots instead).
    func watchEvents(_ path: String, each: @escaping (String, String, Any?) -> Void) -> Room {
        let watcher = Room(invite: invite, me: me, token: token, followSeat: false, listenToRoom: false)
        watcher.listeners.append(Task.detached { [weak watcher] in
            guard let watcher else { return }
            await watcher.listen(path) { type, json in
                guard let e = Room.event(json) else { return }
                DispatchQueue.main.async { if !watcher.disposed { each(type, e.path, e.data) } }
            }
        }); return watcher
    }
    /// Several paths in one ready-made JSON; a short wait, so a dead connection shows. Not silent: the reply has the server's time in it.
    func patchJson(_ json: String, silent: Bool = false) async throws -> String {
        try await Room.call("PATCH", invite.url("", try await token()), Data(json.utf8), silent: silent, seconds: 5)
    }
    func readValue(_ path: String) async throws -> Any? {
        let text = try await Room.call("GET", invite.url(path, try await token()), nil)
        return Room.nonNull(try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]))
    }
    var changed: (([Member]) -> Void)?
    var poked: ((Poke) -> Void)?
    /// The owner has seated me in another room; reconnect there.
    var moved: ((String) -> Void)?
    var accessChanged: (([String]) -> Void)?
    private var accessTree: [String: Any] = [:]

    /// The room's name as the owner set it; "" until known. Main thread.
    private(set) var name = ""
    private var notesSeen = Set<String>() // each note is shown once, even before its delete lands; room listener only

    /// Why the last request failed, or "" while things work. Main thread.
    private var readErrors: [String:String] = [:]
    private var writeError = ""
    var error: String { readErrors.values.first ?? writeError }

    /// `token` gives the signed-in user's ID token ("" for the local test server).
    init(invite: Invite, me: String, token: @escaping @Sendable () async throws -> String, followSeat: Bool = true, watchAccess: Bool = false, listenToRoom: Bool = true) {
        self.invite = invite
        self.me = me
        self.token = token
        if listenToRoom { listeners.append(Task.detached { [weak self] in await self?.listen(self?.roomPath ?? "") { self?.applyRoom($0, $1) } }) }
        if followSeat { listeners.append(Task.detached { [weak self] in await self?.listen("seats/" + me) { self?.applySeat($0, $1) } }) }
        if watchAccess { listeners.append(Task.detached { [weak self] in await self?.listen("access/" + me) { self?.applyAccess($0, $1) } }) }
    }

    private var roomPath: String { "rooms/" + invite.roomId }

    /// `status` may carry a "desk", which goes to desks/{me} on its own and quietly: a room
    /// whose owner hasn't published the rules that allow it then shows plain desks, and nothing breaks.
    /// What I last wrote at each path, so a heartbeat sends only what changed (2026-12-07, Firebase download): every
    /// friend's stream gets my member entry with each write, the whole of it for a whole-entry write. Every sixth
    /// publish, and after a failed write, everything goes again. Windows: Room.sent.
    private var sent: [String: Data] = [:]
    private var publishes = 0
    private let sentLock = NSLock()
    /// Also when another of my devices has been writing here: the next publish is a whole one.
    func forget() { sentLock.lock(); sent = [:]; publishes = 0; sentLock.unlock() }
    /// Notes `value` as written at `path`; false when it was already, unchanged.
    private func fresh(_ path: String, _ value: Any?) -> Bool {
        let json = value.flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.fragmentsAllowed, .sortedKeys]) } ?? Data("null".utf8)
        sentLock.lock(); defer { sentLock.unlock() }
        if sent[path] == json { return false }
        sent[path] = json; return true
    }

    func publish(_ status: [String: Any]) {
        var member = status
        let backdrop = member.removeValue(forKey: "backdrop")
        let custom = member.removeValue(forKey: "customization")
        let extra = member.removeValue(forKey: "extra")
        let desk = member.removeValue(forKey: "desk") as? Int
        let revision = member.removeValue(forKey: "syncRevision")
        let second = member.removeValue(forKey: "pet2")
        let animal = member.removeValue(forKey: "pet")
        let feeling = member.removeValue(forKey: "feeling") as? Int
        let entry = "\(roomPath)/members/\(me)"
        sentLock.lock()
        if publishes % 6 == 0 { sent = [:] }
        publishes += 1
        let whole = sent[entry] == nil
        sent[entry] = Data()
        sentLock.unlock()
        var patch: [String: Any] = [:]
        // A whole entry replaces what's there; otherwise each changed field on its own path, and always the time.
        if whole { patch[entry] = member }
        for (key, value) in member where fresh("\(entry)/\(key)", value) || key == "updated" {
            if !whole { patch["\(entry)/\(key)"] = value }
        }
        let name = member["name"] ?? ""
        if fresh("\(roomPath)/names/\(me)", name) { patch["\(roomPath)/names/\(me)"] = name }
        if let revision, fresh("\(roomPath)/presenceRevisions/\(me)", revision) { patch["\(roomPath)/presenceRevisions/\(me)"] = revision }
        write("PATCH", "", patch, failed: { [weak self] in self?.forget() })
        // The rest only when it changed, quietly: a room without the rule for one just doesn't show it, and it's tried
        // again with the next heartbeat. My desk pet: "" takes it away.
        func side(_ path: String, _ value: Any?) {
            guard fresh(path, value) else { return }
            write(value == nil ? "DELETE" : "PUT", path, value, quiet: true, failed: { [weak self] in
                guard let self else { return }
                self.sentLock.lock(); self.sent[path] = nil; self.sentLock.unlock()
            })
        }
        if let backdrop { side("\(roomPath)/classrooms/\(me)", backdrop) }
        if let custom { side("\(roomPath)/customization/\(me)", custom) }
        if let extra { side("\(roomPath)/wardrobe/\(me)", extra) }
        side("\(roomPath)/versions/\(me)", Updater.current)
        if let second { side("\(roomPath)/secondPets/\(me)", second is String ? nil : second) }
        if let feeling { side("\(roomPath)/feelings/\(me)", feeling == 0 ? nil : feeling) }
        if let animal { side("\(roomPath)/pets/\(me)", animal is String ? nil : animal) }
        if let desk { side("\(roomPath)/desks/\(me)", desk) }
        ringStart(member["state"] as? String ?? "", member["minutes"] as? Int ?? 0)
    }
    /// A friend's phone hears only its bell (2.7): it rings when I sit down to study, not after a break, a restart or a change of subject. Windows: Room.RingStart.
    private func ringStart(_ state: String, _ minutes: Int) {
        let began = state == "studying" && minutes <= 1 && (presence.isEmpty || presence == "off")
        sentLock.lock(); let to = others; sentLock.unlock()
        if began && to.isEmpty { return } // the room has not been read yet: with the next publish
        presence = state
        if began { for id in to { write("PUT", "bells/\(id)/\(invite.roomId)", Self.serverTime, quiet: true) } }
    }
    private var presence = "", others: [String] = [] // what I last said I was doing; everyone else let into this room (under sentLock)


    func setViewing(_ device: String, _ viewing: Bool) {
        write(viewing ? "PUT" : "DELETE", "\(roomPath)/viewing/\(me)/\(device)/desktop", viewing ? Self.serverTime : nil, quiet: true)
    }

    func poke(_ to: String, _ poke: [String: Any], name: String = "") { deliver("\(roomPath)/pokes/\(to)", Room.randomId(20), to, name, poke) }
    /// A note in its own entry, so notes left while the friend's app is off all wait for them.
    func leaveNote(_ to: String, _ note: [String: Any], name: String = "") { let id = Room.randomId(20); deliver("\(roomPath)/notes/\(to)/\(id)", id, to, name, note) }

    // ---- My mailbox, and the friend's bell (2.6; Windows: Room.Shares) ----
    /// On while other devices of mine share this account: what comes and goes is also kept in mail/<me>, which only they
    /// read. Whichever of them takes a note out of the room puts it there in the same step, so the others still get it.
    var shares: () -> Bool = { false }
    /// The friend's phone listens to bells/<friend> alone, not to every word in the room. Rules from before 2.6 refuse the
    /// whole write, and then the words go by themselves, as they always did.
    private func deliver(_ path: String, _ id: String, _ to: String, _ name: String, _ said: [String: Any]) {
        var all: [String: Any] = shares() ? kept(id, "out", to, name, said["message"] as? String ?? "", said["at"] ?? Self.serverTime) : [:]
        all[path] = said; all["bells/\(to)/\(invite.roomId)"] = Self.serverTime
        write("PATCH", "", all, instead: ("PUT", path, said))
    }
    private func take(_ path: String, _ poke: Poke, _ id: String) -> Poke {
        var poke = poke; poke.room = invite.roomId
        guard shares() else { write("DELETE", path, nil, quiet: true); return poke }
        poke.letter = id
        var all = kept(id, "in", poke.from, poke.name, poke.message, poke.at); all[path] = NSNull()
        write("PATCH", "", all, quiet: true, instead: ("DELETE", path, nil))
        return poke
    }
    /// Field by field, so that it stays read if another device has already shown it.
    private func kept(_ id: String, _ way: String, _ who: String, _ name: String, _ text: String, _ at: Any) -> [String: Any] {
        let to = "mail/\(me)/\(id)/", called = Room.cleanName(name)
        return [to + "way": way, to + "who": who, to + "name": called.isEmpty ? "친구" : called, to + "room": invite.roomId, to + "text": Room.cleanName(text, max: 20), to + "at": at]
    }
    /// Read here: my other devices take their notice down.
    func seen(_ letter: String) { write("PATCH", "", ["mail/\(me)/\(letter)/seen": true, "bells/\(me)/\(invite.roomId)": Self.serverTime] as [String: Any], quiet: true) }
    /// So that my own phone looks again (a chat taken up here).
    func ring() { write("PUT", "bells/\(me)/\(invite.roomId)", Self.serverTime, quiet: true) }
    /// A line in the record only the room's owner reads (v0.7.7): what I just sent. Quiet: without the rule
    /// that allows it nothing is kept, and the poke itself has already gone. Windows: Room.Log.
    func log(_ line: [String: Any]) { write("PUT", "roomLogs/\(invite.roomId)/\(Room.randomId(20))", line, quiet: true) }
    static func logLine(from: String, name: String, to: String, toName: String, message: String, typed: Bool, at: Any) -> [String: Any] {
        ["from": from, "name": name, "to": to, "toName": toName, "message": message, "typed": typed, "at": at]
    }

    func leave() { forget(); write("DELETE", "\(roomPath)/members/\(me)", nil) }

    /// Waits up to two seconds for queued writes, so "off" reaches friends before exit.
    func pendingWrites() -> Task<Void, Never>? {
        writeLock.lock(); defer { writeLock.unlock() }; return lastWrite
    }

    func flush() {
        writeLock.lock()
        let last = lastWrite
        writeLock.unlock()
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            await last?.value
            done.signal()
        }
        _ = done.wait(timeout: .now() + 2)
    }

    private var disposed = false
    func dispose() { disposed = true; listeners.forEach { $0.cancel() } }

    // ---- Before being in a room ----------------------------------------------------

    static func request(_ invite: Invite, me: String, token: String, _ request: [String: Any]) async throws {
        _ = try await call("PUT", invite.url("requests/\(invite.roomId)/\(me)", token), json(request))
    }

    static func cancelRequest(_ invite: Invite, me: String, token: String) async throws {
        _ = try await call("DELETE", invite.url("requests/\(invite.roomId)/\(me)", token), nil)
    }

    /// Approved, still waiting, or turned down (the owner deleted the request).
    static func check(_ invite: Invite, me: String, token: String) async throws -> Standing {
        if try await resolve(invite, me: me, token: token) != nil { return .approved }
        return try await call("GET", invite.url("requests/\(invite.roomId)/\(me)", token), nil) == "null" ? .rejected : .waiting
    }

    static func resolve(_ invite: Invite, me: String, token: String) async throws -> String? {
        let text = try await call("GET", invite.url("seats/\(me)", token), nil)
        let seat = (try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])) as? String ?? invite.roomId
        guard Invite.isRoomId(seat) else { return nil }
        return try await call("GET", invite.url("rooms/\(seat)/approved/\(me)", token), nil) == "true" ? seat : nil
    }

    static func json(_ value: Any) -> Data? { try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]) }

    /// The server's clock less this Mac's, to about a second, from the last reply's Date.
    static var skew: Int64 { skewLock.lock(); defer { skewLock.unlock() }; return lastSkew }
    private static let skewLock = NSLock()
    private static var lastSkew: Int64 = 0
    private static let httpDate: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "GMT"); f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"; return f
    }()
    private static func learnClock(_ date: String?) {
        guard let date, let at = httpDate.date(from: date) else { return }
        skewLock.lock(); lastSkew = Int64((at.timeIntervalSince1970 - Date().timeIntervalSince1970) * 1000) + 500; skewLock.unlock()
    }

    /// One request; the body of the reply, or an error saying what went wrong.
    static func call(_ method: String, _ url: String, _ body: Data?, silent: Bool = true, seconds: TimeInterval = 15) async throws -> String {
        let address = method == "GET" || !silent ? url : url + (url.contains("?") ? "&" : "?") + "print=silent"
        guard let target = URL(string: address) else { throw RoomError("주소가 올바르지 않아요: " + url) }
        var request = URLRequest(url: target, timeoutInterval: seconds)
        request.httpMethod = method
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await Room.stream.data(for: request)
        let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        learnClock((response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Date"))
        if (200..<300).contains(status) { return text }
        throw RoomError(status == 401 ? "방의 공유 권한을 확인하지 못했어요. 기기 연결과 방 승인을 확인해 주세요." : "\(status) \(text)",
                        refused: (400..<500).contains(status) && status != 408 && status != 429)
    }

    // ---- In the room ---------------------------------------------------------------

    /// `instead`: what older rules take when they refuse this.
    private func write(_ method: String, _ path: String, _ body: Any?, quiet: Bool = false, failed: (() -> Void)? = nil, instead: (method: String, path: String, body: Any?)? = nil) {
        let data = body.flatMap(Room.json), plainWay = instead?.method, plainPath = instead?.path ?? "", plain = instead?.body.flatMap(Room.json)
        writeLock.lock()
        defer { writeLock.unlock() }
        // One at a time, in order: a quick pause-then-resume must not land backwards.
        let previous = lastWrite
        lastWrite = Task.detached { [weak self] in
            await previous?.value
            guard let self else { return }
            do {
                let token = try await self.token()
                let url = self.invite.url(path, token)
                do { _ = try await Room.call(method, url, data) }
                catch let error as RoomError where error.refused && plainWay != nil { _ = try await Room.call(plainWay ?? "", self.invite.url(plainPath, token), plain) }
                if !quiet { self.report("") }
            } catch {
                failed?()
                if !quiet { self.report(describe(error)) }
            }
        }
    }

    private func report(_ message: String, path: String? = nil) {
        DispatchQueue.main.async {
            if let path { self.readErrors[path] = message.isEmpty ? nil : message }
            else { self.writeError = message }
        }
    }

    private func listen(_ path: String, _ apply: (String, String) -> Void) async {
        var wait: UInt64 = 2
        while !Task.isCancelled {
            var revoked = false
            do {
                let current = try await token()
                guard let url = URL(string: invite.url(path, current)) else { return }
                var request = URLRequest(url: url)
                request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                let (bytes, response) = try await Room.stream.bytes(for: request)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    throw RoomError(http.statusCode == 401 ? "방에 들어갈 권한이 없어요"
                                    : "\(http.statusCode) \(HTTPURLResponse.localizedString(forStatusCode: http.statusCode))")
                }
                report("", path: path)
                wait = 2
                var type = ""
                for try await line in bytes.lines {
                    if line.hasPrefix("event: ") {
                        type = String(line.dropFirst(7))
                    } else if !line.hasPrefix("data: ") {
                        continue
                    } else if type == "put" || type == "patch" {
                        apply(type, String(line.dropFirst(6)))
                    } else if type == "auth_revoked" {
                        revoked = true // the hour-long token ran out: reconnect with a new one
                        break
                    } else if type == "cancel" {
                        throw RoomError("방에 들어갈 권한이 없어요: " + String(line.dropFirst(6)))
                    }
                }
            } catch {
                if Task.isCancelled { return }
                if (error as? URLError)?.code == .cancelled { continue } // reconnectStreams: straight back, no error shown
                report(describe(error), path: path)
            }
            if revoked { continue }

            // Dropped or refused: try again, backing off to every 15 s.
            do { try await Task.sleep(nanoseconds: wait * 1_000_000_000) } catch { return }
            wait = min(wait * 2, 15) // a call gets through soon after the Wi-Fi is back, as on Windows
        }
    }

    private static func event(_ json: String) -> (path: String, data: Any?)? {
        guard let e = (try? JSONSerialization.jsonObject(with: Data(json.utf8), options: [.fragmentsAllowed])) as? [String: Any] else { return nil }
        return (e["path"] as? String ?? "/", nonNull(e["data"]))
    }

    /// seats/{me}: the room the owner has me sitting in. Being moved out also takes my
    /// approval in the old room away, so its stream gets a "cancel"; that's expected.
    private func applyAccess(_ type: String, _ json: String) {
        guard let e = Room.event(json) else { return }
        accessTree = Room.applyEvent(accessTree, type, e.path, e.data)
        let ids = accessTree.filter { $0.value as? Bool == true && Invite.isRoomId($0.key) }.map(\.key).sorted()
        DispatchQueue.main.async { if !self.disposed { self.accessChanged?(ids) } }
    }

    private func applySeat(_ type: String, _ json: String) {
        guard let e = Room.event(json), e.path == "/", let seat = e.data as? String,
              seat != invite.roomId, Invite.isRoomId(seat) else { return }
        DispatchQueue.main.async { if !self.disposed { self.moved?(seat) } }
    }

    private func applyRoom(_ type: String, _ json: String) {
        guard let e = Room.event(json) else { return }
        tree = Room.applyEvent(tree, type, e.path, e.data)
        let roomName = Room.str(tree, "name")
        let seated = (tree["approved"] as? [String: Any] ?? [:]).keys.filter { $0 != me }; sentLock.lock(); others = Array(seated); sentLock.unlock()
        let members = Room.members(tree)
        for (guest, v) in tree["chatInvites"] as? [String:[String:Any]] ?? [:] {
            let host = Room.str(v,"host"), sid = Room.str(v,"sid"), at = Room.num(v,"at")
            let slot = Room.str(v,"cancel") == sid ? "cancel" : Room.str(v,"slot")
            guard (host == me || guest == me), at + 210000 > Int64(Date().timeIntervalSince1970*1000),
                  Invite.isRoomId(sid), seenChat[guest] != sid+slot else { continue }
            seenChat[guest] = sid+slot
            let peerName = members.first(where: { $0.id == (me == host ? guest : host) })?.name ?? "친구"
            DispatchQueue.main.async { if !self.disposed { self.chatSignal?(self,host,guest,sid,slot,at,peerName) } }
        }
        let duel = (tree["duelInvites"] as? [String:Any])?[me] as? [String:Any] ?? [:], duelId = Room.str(duel, "id")
        if duelId != seenDuel {
            seenDuel = duelId
            let from = Room.str(duel, "from"), at = Room.num(duel, "at")
            DispatchQueue.main.async { if !self.disposed { self.duelInvited?(self, from, duelId, at) } }
        }
        // Every note waiting for me, oldest first; each taken off the room once read.
        var notes: [Poke] = []
        for (id, note) in Room.notesFor(tree, me) where notesSeen.insert(id).inserted {
            let kept = take("\(roomPath)/notes/\(me)/\(id)", note, id)
            if note.at > Int64(Date().addingTimeInterval(-7 * 86400).timeIntervalSince1970 * 1000) { notes.append(kept) }
        }
        var waiting = Room.pokeFor(tree, me)
        let fresh = waiting != nil && Room.deliverPoke(&waiting!, lastPokeAt: lastPokeAt, now: Int64(Date().timeIntervalSince1970 * 1000))
        let poke = waiting.map { take("\(roomPath)/pokes/\(me)", $0, "\($0.at)-\($0.from)") }
        if let poke {
            lastPokeAt = max(lastPokeAt, poke.at)
        } else if lastPokeAt < 0 {
            lastPokeAt = 0
        }
        DispatchQueue.main.async {
            if self.disposed { return }
            self.name = roomName
            self.changed?(members)
            for note in notes { self.poked?(note) }
            if fresh, let poke { self.poked?(poke) }
            if type == "put" && e.path == "/" { self.connected?() } // the whole room: the first time, or after a break
        }
    }

    static func notesFor(_ tree: [String: Any], _ me: String) -> [(id: String, note: Poke)] {
        let waiting = (tree["notes"] as? [String: Any])?[me] as? [String: Any] ?? [:]
        return waiting.compactMap { entry -> (id: String, note: Poke)? in (entry.value as? [String: Any]).map { (id: entry.key, note: toPoke($0)) } }.sorted { $0.note.at < $1.note.at }
    }

    static func nonNull(_ value: Any?) -> Any? { value is NSNull ? nil : value }

    /// Applies one streaming event to the local copy. "put" replaces the value at path;
    /// "patch" replaces each child it names.
    static func applyEvent(_ tree: [String: Any], _ type: String, _ path: String, _ data: Any?) -> [String: Any] {
        if type == "patch" {
            var result = tree
            var base = path
            while base.hasSuffix("/") { base.removeLast() }
            for (key, value) in data as? [String: Any] ?? [:] { result = applyEvent(result, "put", base + "/" + key, nonNull(value)) }
            return result
        }
        let keys = path.split(separator: "/").map(String.init)
        if keys.isEmpty { return data as? [String: Any] ?? [:] }
        return put(tree, keys[...], data) as? [String: Any] ?? [:]
    }

    private static func put(_ node: Any?, _ keys: ArraySlice<String>, _ data: Any?) -> Any? {
        guard let key = keys.first else { return data }
        var dict = node as? [String: Any] ?? [:]
        dict[key] = put(dict[key], keys.dropFirst(), data)
        return dict
    }

    static func members(_ tree: [String: Any]) -> [Member] {
        let all = tree["members"] as? [String: Any] ?? [:]
        let classrooms = tree["classrooms"] as? [String:[String:Any]] ?? [:]
        let customizations=tree["customization"] as? [String:[String:Any]] ?? [:]
        let wardrobe = tree["wardrobe"] as? [String: String] ?? [:]
        let versions = tree["versions"] as? [String: String] ?? [:]
        let desks = tree["desks"] as? [String: Any] ?? [:]
        let pokes = tree["pokes"] as? [String: Any] ?? [:]
        let notes = tree["notes"] as? [String: Any] ?? [:]
        let seconds = tree["secondPets"] as? [String: Any] ?? [:]
        let pets = tree["pets"] as? [String: Any] ?? [:]
        let feelings = tree["feelings"] as? [String: Any] ?? [:]
        let viewing = tree["viewing"] as? [String: [String: [String: NSNumber]]] ?? [:]
        var result = all.compactMap { (id, value) -> Member? in
            guard let m = value as? [String: Any] else { return nil }
            let desk = Int(num(desks, id))
            let ok = desk >= 0 && desk < 100
            return Member(id: id, name: str(m, "name"), subject: str(m, "subject"), state: str(m, "state"), girl: str(m, "look") == "girl",
                          backdrop: classrooms[id], customization:customizations[id],extra: wardrobe[id] ?? "", version: versions[id] ?? "", style: str(m, "style"), minutes: Int(num(m, "minutes")), updated: num(m, "updated"),
                          viewingAt: viewing[id]?.values.flatMap { $0.values.map(\.int64Value) }.max() ?? 0,
                          desktopAt: viewing[id]?.values.compactMap { $0["desktop"]?.int64Value }.max() ?? 0, // a phone's session has a number of its own
                          drink: ok ? Sprites.Drink(rawValue: desk % 10) ?? .none : .none, laptop: ok && desk / 10 == 1,
                          // A waiting note first: it's what the desk shows (a post-it).
                          waiting: ((notes[id] as? [String: Any])?.values.compactMap { $0 as? [String: Any] }.first ?? pokes[id] as? [String: Any]).map { str($0, "message") } ?? "",
                          secondAnimal: Animal.fromData(seconds[id]), feeling: feelings[id] as? Int ?? 0, animalData: pets[id])
        }
        for (id, value) in tree["names"] as? [String: Any] ?? [:] {
            if let name = value as? String, !result.contains(where: { $0.id == id }) { result.append(Member(id: id, name: name)) }
        }
        return result
    }

    /// A poke left while my app was off still counts for this long: a week, as long as the room counts minutes away.
    static let missedPokeMs: Int64 = 7 * 24 * 3_600_000
    /// Older than this when it reaches a connected app, a poke waited out a dropped connection (or sleep); the
    /// margin is for clocks a little off the server's.
    static let latePokeMs: Int64 = 5 * 60_000
    /// Under my outgoing bubble when the friend isn't at their desk: their app may be off.
    static let offPokeHint = "꺼져 있으면 켤 때 전해져요"

    /// Under a call that waited for me, so it isn't taken for one sent just now: "20분 전에 왔었어요", "어제 21:30에 왔었어요".
    static func missedNote(_ at: Int64, now: Date) -> String {
        let sent = Date(timeIntervalSince1970: Double(at) / 1000), calendar = Calendar.current
        let minutes = max(1, Int(now.timeIntervalSince(sent) / 60))
        let time = DateFormatter(); time.dateFormat = "HH:mm"
        let when = minutes < 60 ? "\(minutes)분 전" : calendar.isDate(sent, inSameDayAs: now) ? "\(minutes / 60)시간 전"
            : calendar.isDate(sent, inSameDayAs: calendar.date(byAdding: .day, value: -1, to: now)!) ? "어제 \(time.string(from: sent))"
            : "\(calendar.component(.month, from: sent))/\(calendar.component(.day, from: sent)) \(time.string(from: sent))"
        return when + "에 왔었어요"
    }

    /// Whether to show a poke. One already waiting at the first snapshot (lastPokeAt -1) was sent while the
    /// app was off: shown, marked missed, if it's from the last week. A later one is missed when it waited out a
    /// dropped connection.
    static func deliverPoke(_ poke: inout Poke, lastPokeAt: Int64, now: Int64) -> Bool {
        if lastPokeAt >= 0 {
            poke.missed = now - poke.at > latePokeMs
            return poke.at > lastPokeAt
        }
        poke.missed = poke.at > 0 && now - poke.at < missedPokeMs
        return poke.missed
    }

    static func pokeFor(_ tree: [String: Any], _ me: String) -> Poke? {
        guard let p = (tree["pokes"] as? [String: Any])?[me] as? [String: Any] else { return nil }
        return toPoke(p)
    }
    private static func toPoke(_ p: [String: Any]) -> Poke {
        let paid = p["paid"] as? [String:Any] ?? [:]
        return Poke(from: str(p, "from"), name: str(p, "name"), message: str(p, "message"), girl: str(p, "look") == "girl", style: str(p, "style"), at: num(p, "at"), delivery: str(paid,"kind"), receipt: str(paid,"device")+"-"+String(num(paid,"total")))
    }

    // Other people's data: nothing read back is trusted to have the right type or size.
    private static func str(_ node: [String: Any], _ key: String) -> String { node[key] as? String ?? "" }

    private static func num(_ node: [String: Any], _ key: String) -> Int64 {
        guard let n = node[key] as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return 0 }
        let d = n.doubleValue
        return d.isFinite ? Int64(max(-9e15, min(9e15, d))) : 0
    }

    /// The newest heartbeat anyone sent. Comparing against it rather than the local clock
    /// keeps a laptop with a wrong clock from marking everyone away.
    static func latest(_ members: [Member]) -> Int64 { members.map(\.updated).max() ?? 0 }

    static func isHere(_ m: Member, _ latest: Int64) -> Bool { (m.state == "studying" || m.state == "paused") && latest - m.updated <= (m.phone ? phoneMs : staleMs) }

    /// Off the timer, with a fresh signal from a visible and recently used screen.
    static let standbyMs: Int64 = 3 * 60_000
    static func onStandby(_ m: Member, now: Int64) -> Bool { m.state == "off" && m.viewingAt > 0 && now - m.viewingAt <= standbyMs }
    /// The same, at a PC.
    static func atDesktop(_ m: Member, now: Int64) -> Bool { onStandby(m, now: now) && now - m.desktopAt <= standbyMs }
    /// Starts a chalkboard line for a friend on standby; the board draws it as a green dot.
    static let standbyMark = "● "

    /// The chalkboard: everyone else at their desk, studying first. It grows a line per
    /// person up to boardLines; the title always has the head count.
    static func board(_ members: [Member], now: Int64 = 0) -> (title: String, lines: [String]) {
        let newest = latest(members)
        let clock = max(now > 0 ? now : Int64(Date().timeIntervalSince1970 * 1000), newest)
        let here = members.filter { isHere($0, newest) }.sorted { a, b in
            if (a.state == "paused") != (b.state == "paused") { return b.state == "paused" }
            if a.shownMinutes != b.shownMinutes { return a.shownMinutes > b.shownMinutes }
            return a.name < b.name
        }
        let studying = here.map { m -> String in
            if m.state == "paused" { return "\(m.name) · 쉬는 중" + (m.minutes > 0 ? " \(Records.duration(Double(m.minutes)))" : "") }
            let what = m.subject.isEmpty ? "" : m.subject + " "
            return m.shownMinutes < 1 ? "\(m.name) · \(what)방금 시작" : "\(m.name) · \(what)\(Records.duration(Double(m.shownMinutes)))"
        }
        let hereIds = Set(here.map(\.id))
        let away = members.filter { !hereIds.contains($0.id) && $0.updated > 0 }.sorted {
            let a = onStandby($0, now: clock), b = onStandby($1, now: clock)
            return a == b ? $0.updated > $1.updated : a
        }.map { (onStandby($0, now: clock) ? standbyMark : "") + "\($0.name) · \(awayText($0, now: clock))" }
        let lines = Array((studying + away).prefix(2 * boardLines))
        return ("공부 중 \(here.filter { $0.state == "studying" }.count) / 쉬는 중 \(here.filter { $0.state == "paused" }.count) / 노는 중 \(members.count - here.count)", lines)
    }

    /// Who went from away (or not in the room) to studying between two snapshots.
    /// Coming back from a pause doesn't count.
    static func newlyStarted(before: [Member], after: [Member], me: String) -> [String] {
        let latestBefore = latest(before)
        let latestAfter = latest(after)
        return after.filter { m in
            m.id != me && m.state == "studying" && isHere(m, latestAfter) && !before.contains { $0.id == m.id && isHere($0, latestBefore) }
        }.map(\.name).sorted()
    }

    /// The reminder every 20 minutes: "민지, 준혁도 같이 공부하고 있어요 !", or "" when no one else is.
    static func companyText(_ members: [Member], me: String) -> String {
        let newest = latest(members)
        let names = members.filter { $0.id != me && $0.state == "studying" && isHere($0, newest) }.map(\.name).sorted()
        if names.isEmpty { return "" }
        let shown = names.count > 3 ? names.prefix(2).joined(separator: ", ") + " 외 \(names.count - 2)명" : names.joined(separator: ", ")
        return shown + "도 같이 공부하고 있어요 !"
    }

    /// "민지가 공부를 시작했어요 !" / "민지, 준혁이 공부를 시작했어요 !"
    static func startedText(_ names: [String]) -> String {
        guard let last = names.last else { return "" }
        return (Array(names.dropLast()) + [withSubjectMarker(last)]).joined(separator: ", ") + startedTail
    }
    static let startedTail = " 공부를 시작했어요 !"

    /// 민지가 / 준혁이: 이 after a final consonant.
    static func withSubjectMarker(_ name: String) -> String {
        let last = name.unicodeScalars.last?.value ?? 0
        let batchim = last >= 0xAC00 && last <= 0xD7A3 && (last - 0xAC00) % 28 != 0
        return name + (batchim ? "이" : "가")
    }

    /// "45분째 노는 중", and from an hour on always in hours, however many. Someone who stopped on
    /// a new version sends how long they had already been away as `minutes`, so reopening the app
    /// (which refreshes `updated`) doesn't restart the count.
    static func awayText(_ m: Member, now: Int64) -> String {
        if m.updated <= 0 { return "자리 비움" }
        let minutes = max(0, (now - m.updated) / 60_000) + (m.state == "off" ? Int64(m.minutes) : 0)
        return minutes < 60 ? "\(max(1, minutes))분째 노는 중" : "\(minutes / 60)시간째 노는 중"
    }

    /// The seatmate's bubble; their name is on the desk's name tag.
    static func seatText(_ m: Member, here: Bool, now: Int64 = 0) -> String {
        if !here { return awayText(m, now: now) }
        let time = Records.duration(Double(m.shownMinutes))
        let subject = m.subject.isEmpty ? "공부" : m.subject
        if m.state == "paused" { return "\(subject) · \(time)\n잠깐 쉬는 중" }
        return m.shownMinutes < 1 ? subject + "\n공부 시작!" : "\(subject)\n\(time)째 공부 중"
    }

    static func pokeMessage(_ m: Member, here: Bool) -> String { !here ? "같이 공부하자 !" : m.state == "paused" ? "일어나 !" : "화이팅 !" }

    static func cleanName(_ raw: String, max: Int = maxNameLength) -> String {
        // The Korean IME's full-width mode types '　' and '？': kept as the plain ones, so a post-it isn't spaced out. Windows: CleanName.
        let plain = String(String.UnicodeScalarView(raw.unicodeScalars.map { s -> Unicode.Scalar in
            s.value == 0x3000 ? Unicode.Scalar(0x20) : (0xFF01...0xFF5E).contains(s.value) ? Unicode.Scalar(s.value - 0xFEE0)! : s }))
        return Records.cut(String(plain.filter { !Records.isControl($0) }).trimmingCharacters(in: .whitespacesAndNewlines), max)
    }

    /// Lowercase letters and digits: safe as a Firebase key and in a URL.
    static func randomId(_ length: Int) -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<length).map { _ in alphabet.randomElement()! })
    }
}
