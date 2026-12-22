import AppKit
import Network
import Darwin
import Carbon.HIToolbox
import ServiceManagement
import IOKit.pwr_mgt

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: AppController?
    private var terminating = false
    private var awake: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A menu bar app with its desk closed gets App Nap: a friend's call reached it late and the peek's timers
        // stalled. Kept out of it for good; idle sleep is still allowed.
        awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "친구가 부르면 바로 알리기")
        controller = AppController()
        // Opened at login: just the menu bar face, until I open it or a friend calls. Windows: --login.
        let launch = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = launch?.eventID == AEEventID(kAEOpenApplication) && launch?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
        if !atLogin { controller?.openPlanner(onlyWhenIdle: true) }
        controller?.turnOnLoginItemOnce() // here, not in the controller: self-tests build controllers too
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.openPlanner()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if terminating { return .terminateLater }
        guard controller?.prepareQuit() != false else { return .terminateCancel }
        if controller?.beginFarewell() == true {
            terminating = true
            // Termination may run a modal loop; dispatching back to the busy main queue can stall it.
            let farewell = Timer(timeInterval: 3, repeats: false) { _ in sender.reply(toApplicationShouldTerminate: true) }
            RunLoop.main.add(farewell, forMode: .common)
            RunLoop.main.add(farewell, forMode: .modalPanel)
            return .terminateLater
        }
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) { controller?.shutDown() }
}

/// Owns the study state (off / studying / paused), the shortcuts, the menu bar icon and
/// the shared room, and turns them into pet moods, rows in sessions.csv and status
/// updates for friends, the way AppController.cs does on Windows.
final class AppController: NSObject, NSMenuDelegate {
    private enum State { case off, studying, paused }

    private static let pokeCooldown: TimeInterval = 10
    private static let companyEvery: TimeInterval = 20 * 60
    private static let newsSeconds: TimeInterval = 15

    private let pet = PetWindow()
    private lazy var peek: PeekWindow = {
        let window = PeekWindow(pet: pet)
        window.answered = { [weak self] in
            guard let self else { return }
            if self.waitingPoke != nil { self.answerPoke() }
            else if self.pet.minimized && self.pet.unreadNotes > 0 { self.pet.restoreScene() } // a note's peek opens the desk
            else { self.openPlanner(onlyWhenIdle: true) } // a friend started studying: start too
        }
        return window
    }()
    private var quietUntil = Date.distantPast // set from the peek's right-click menu
    private var startPeeks: [String: Date] = [:] // a friend who started studying peeks once an hour at most
    private var studyingCount = 0 // friends studying now, on the menu bar face's green badge
    private var faceTip: String { studyingCount > 0 ? "공부 친구 · 지금 친구 \(studyingCount)명이 공부 중" : "공부 친구 · ⌃⌥S로 공부 시작" }
    /// The menu bar face: friends studying right now on a green badge. Windows: UpdateTrayIcons.
    private func updateFace() {
        let latest = Room.latest(members)
        let count = Set(members.filter { $0.id != myId && $0.state == "studying" && Room.isHere($0, latest) }.map(\.id)).count
        guard count != studyingCount else { return }
        studyingCount = count
        statusItem.button?.image = Sprites.face(pet.look, dot: waitingPoke != nil && blinks % 2 == 0, studying: count)
        if waitingPoke == nil { statusItem.button?.toolTip = faceTip }
    }
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let hotkeys = Hotkeys()
    private var heartbeat: Timer?    // runs while the pet is out: saves the open segment, tells friends we're here
    private var pendingCheck: Timer? // runs while waiting for the owner's approval
    private let localId: String      // my id on the local test server, which has no sign-in
    private var myId = ""            // my member id in the room: the Firebase uid, or localId
    private var auth: Auth?
    private var deviceSync: DeviceSync?
    private var syncCheck: Timer?
    private var syncBusy = false
    private var changing = false                 // one of my own changes to the shared timer is on its way
    private var queuedChange: (String, String)?  // pressed during the background sync; runs when it ends
    private var sleptFrom: Int64 = 0             // linked devices: where an unmeasured stretch began, until the shared timer has it
    private var sleepPaused = false              // ...and its pause is in, with the resume still to send
    private var carryOver = false                // an update restarts the app: the shared timer runs on
    private var endingSession = false            // quitting ends the shared timer this Mac runs
    private var syncReady = false
    private var openHere = false                 // opened by hand before the first pull: the timer comes over once it is in
    private var profileDirty = false
    private var profileEdit = 0
    private var deviceLink: DeviceLinkWindow?
    // The rooms I own (2026-12-21). Windows: AppOwner.cs
    private var manager: RoomManagerWindow?, roomLog: RoomLogWindow?, ownerCheck: Timer?
    private var requests: [JoinRequest] = [], later = Set<String>() // later: the ones the owner put off
    private var card: RequestCard?, cardFor: JoinRequest?

    private var state = State.off
    private var subject = ""
    private var banked: TimeInterval = 0 // closed segments of the current session
    private var segmentStart: Date?      // set while studying
    private var farewell = ""
    private var lastPokes: [String: Date] = [:]
    private var invitePromptOpen = false
    // A friend's call not answered yet: the menu bar face's red dot blinks until it is.
    private var waitingPoke: Poke?
    private var blink: Timer?
    private var blinks = 0
    private var quitting = false
    private var news = ""                // "민지가 공부를 시작했어요 !", in a bubble above mine for a while
    private var newsUntil = Date.distantPast
    private var thankable: Poke? // the last cheer or treat, while a thank-you can still go back
    private var thankUntil = Date.distantPast
    private var companyAt = Date.distantFuture // next "민지도 같이 공부하고 있어요 !"
    private var planner: Planner?
    private var stats: StatsWindow?
    private var help: HelpWindow?
    private var settingsWindow: SettingsWindow?
    private var classroomWindow: ClassroomWindow?
    private let updater = Updater()
    private let releaseChannel = ReleaseChannel()
    private let updateNotifications = UpdateNotifications()
    private let networkMonitor = NWPathMonitor()
    private var signalledTag = ""
    private var wakeObserver: NSObjectProtocol?
    private var segmentClock = 0.0
    private static func continuousSeconds() -> Double {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return Double(mach_continuous_time()) * Double(info.numer) / Double(info.denom) / 1_000_000_000
    }
    private static func awakeSeconds() -> Double {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return Double(mach_absolute_time()) * Double(info.numer) / Double(info.denom) / 1_000_000_000
    }
    private var segmentAwake = 0.0
    private var sleepSeen = AppController.continuousSeconds() - AppController.awakeSeconds()
    private var countWhileClosed: Bool { Settings.get("countWhileClosed") == "1" }
    private func segmentEnd(_ start: Date) -> Date { start.addingTimeInterval(max(0, countWhileClosed ? Self.continuousSeconds() - segmentClock : Self.awakeSeconds() - segmentAwake)) }
    private var updateCheck: Timer?
    private var pendingCommit: Segment?
    private var room: StudyRooms?
    private var roomConnection=""
    // Keep the parsed appearances for a single membership snapshot. Timed captions
    // expire every second, even if nobody has published since the previous frame.
    private var seatCache = [String: (Int64, PetWindow.Seat)]()
    private var memberArt = [String: (Look, Animal?)]()
    private var boardCache: (Int64, String, [String])?
    private var members: [Member] = [] {
        didSet { seatCache.removeAll(keepingCapacity:true); memberArt.removeAll(keepingCapacity:true); boardCache = nil }
    }
    private var interactions = FriendInteractions()
    private var roomSeen = false         // the first snapshot after connecting is the baseline, not news
    private var checking = false

    override init() {
        let saved = Settings.get("id")
        localId = saved.isEmpty ? Room.randomId(12) : saved
        super.init()
        if saved.isEmpty { safely("설정 저장") { try Settings.set("id", self.localId) } }

        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.button?.image = Sprites.face(pet.look)
        statusItem.button?.toolTip = "공부 친구 · ⌃⌥S로 공부 시작"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        pet.contextMenu = menu
        startHeartbeat()
        pet.bubbleText = { [unowned self] in self.bubble() }
        pet.arrangement = { [unowned self] in
            let now = self.classroomNow, size = Classroom.size(now.layout)
            return (size.columns, size.rows, now.cells.firstIndex(of: Classroom.me) ?? 0)
        }
        pet.cells = (0..<PetWindow.maxCells).map { cell -> () -> PetWindow.Seat? in
            { [unowned self] in let cells = self.classroomNow.cells; return cell < cells.count ? self.seatView(cells[cell]) : nil }
        }
        pet.myName = { Settings.get("name") }
        pet.boardClicked = { [unowned self] in self.safely("방 선택") { try self.room?.next();self.profileDirty=self.deviceSync != nil;self.profileEdit += 1;self.syncNow() } }
        pet.canSwitchRoom = { [unowned self] in (self.room?.choices.count ?? 0) > 1 }
        pet.newsText = { [unowned self] in Date() < self.newsUntil ? self.news : "" }
        pet.laptop = Settings.get("laptop") == "1"
        pet.focus = Settings.get("focusMode") == "1"
        loadAnimal()
        pet.board = { [unowned self] in
            if Settings.get("background") == "hidden" { return nil }
            if let room = self.room {
                let second = Int64(Date().timeIntervalSince1970)
                if let cached = self.boardCache, cached.0 == second { return (cached.1,cached.2) }
                let board = Room.board(room.boardMembers)
                let name = room.boardName
                let title = name.isEmpty ? board.title : "\(name)\n\(board.title)"
                self.boardCache = (second,title,board.lines)
                return (title, board.lines)
            }
            return (Settings.get("pending") == "1" ? "방장의 승인을 기다리는 중이에요" : "친구를 초대하면 여기에 적혀요", [])
        }
        pet.seatClicked = { [unowned self] cell in if let mate = self.cellMember(cell) { self.pokeMember(mate) } }
        pet.visitorClicked = { [unowned self] in self.sendThanks() }
        pet.newsClicked = { [unowned self] in self.sendThanks() }
        pet.noteBellClicked = { [unowned self] in self.openNote(self.inbox.firstIndex { !$0.read } ?? -1) }
        pet.noteNextClicked = { [unowned self] in self.openNextNote() }
        pet.noteReplyClicked = { [unowned self] from in // to the open note's sender: by id, so a namesake or a new nickname can't take it
            if let mate = FriendInteractions.replyTarget(self.members, fromId: self.openNoteKey.id, fromName: from, me: self.myId) {
                DispatchQueue.main.async { self.writeNote(to: mate) } // after the click, not inside it
            } else { self.news = from + " · 지금 방에 없어서 답장할 수 없어요"; self.newsUntil = Date().addingTimeInterval(5) }
        }
        pet.noteReacted = { [unowned self] from, reaction in
            if let mate = FriendInteractions.replyTarget(self.members, fromId:self.openNoteKey.id, fromName:from, me:self.myId) {
                self.pokeMember(mate, FriendInteractions.reactionMark + reaction)
            } else { self.pet.showFeedback(from + " · 지금 방에 없어서 반응을 보낼 수 없어요") }
        }
        pet.quickLabels = { [unowned self] cell in self.cellMember(cell).map { self.quick($0).map { $0.label } } ?? [] }
        pet.quickClicked = { [unowned self] cell, index in
            guard let mate = self.cellMember(cell) else { return }
            let actions = self.quick(mate)
            if actions.indices.contains(index) { actions[index].run() }
        }
        if !Settings.get("notes").isEmpty { keep(inbox) }
        pet.worriedAbout = { [unowned self] name, minutes in
            if self.state == .off { return }
            self.news = Room.withSubjectMarker(name) + " \(minutes)분째 졸고 있어요"; self.newsUntil = Date().addingTimeInterval(AppController.newsSeconds)
        }
        pet.seatMenu = { [unowned self] cell, second in self.friendMenu(cell, second: second) }
        pet.petClicked = { [unowned self] in
            if self.state != .off { self.toggle() } // pause or resume; never reopens the planner mid-farewell
        }
        pet.awayClicked = { [unowned self] in
            if self.state == .off { self.showPlanner() }
        }
        pet.eggClicked = { [unowned self] in self.showAnimalRoom("pets") }
        pet.menuClicked = { [unowned self] in self.showMenu() }
        pet.animalMenu = { [unowned self] second in self.animalMenu(second) }

        Hotkeys.pressed = { [weak self] id in
            if id == 1 { self?.toggle() } else if id == 2 { self?.stop() } else { self?.toggleFocus() }
        }
        let startKey = hotkeys.register(1, keyCode: kVK_ANSI_S)
        let stopKey = hotkeys.register(2, keyCode: kVK_ANSI_X)
        _ = hotkeys.register(4, keyCode: kVK_ANSI_F) // an extra, as on Windows: taken by another program, the menu still has it
        if !startKey || !stopKey {
            alert("⌃⌥S 또는 ⌃⌥X를 다른 프로그램이 쓰고 있어요. 메뉴 막대의 펫 얼굴을 눌러 시작할 수 있어요.")
        }

        safely("지난 기록 복구") { try Records.recoverOpen() }
        restoreUpdateState()
        connect()
        startViewingMonitor()
        updater.found = { [weak self] in self?.showUpdateNotice($0) }
        updater.availabilityChanged = { [weak self] available in
            self?.pet.setUpdateAvailable(available)
            if self?.planner?.isVisible == true { self?.planner?.orderFront(nil) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.updater.check() }
        let check = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in self?.updater.check() }
        RunLoop.main.add(check, forMode: .common)
        updateCheck = check
        updateNotifications.open = { [weak self] in self?.showSettings() }
        releaseChannel.start { [weak self] tag in
            guard let self, tag != self.signalledTag else { return }
            self.signalledTag = tag
            self.updater.check()
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.updater.check(); self?.afterSleep(); Room.reconnectStreams() }
        networkMonitor.pathUpdateHandler = { [weak self] path in
            let up = path.status == .satisfied
            DispatchQueue.main.async { self?.networkChanged(up) }
        }
        networkMonitor.start(queue: DispatchQueue(label: "StudyPet.reconnect"))
    }

    private var online = true // the first update is the path at launch, when the streams are just starting
    /// Back online (Wi-Fi rejoined): reconnect the room streams now, not when the dead ones time out.
    private func networkChanged(_ up: Bool) {
        if up { updater.check(); if !online { viewingRoom = nil; updateViewing(); Room.reconnectStreams() } }
        online = up
    }

    private var nickname: String { Settings.get("name") }

    private var viewingTimer: Timer?
    private var viewingObservers: [(NotificationCenter, NSObjectProtocol)] = []
    private var sessionLocked = false, inactiveSession = false, sleepingScreen = false, sleepingSystem = false
    private weak var viewingRoom: StudyRooms?
    private var viewing = false
    private var viewingSent = Date.distantPast
    private var heldDisplay = false, displayCheckedAt = Date.distantPast
    private static let viewingInput: [CGEventType] = [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown,
        .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .keyDown, .flagsChanged, .scrollWheel]

    private func startViewingMonitor() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        func watch(_ center: NotificationCenter, _ name: Notification.Name, _ change: @escaping (AppController) -> Void) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self else { return }
                change(self)
                self.updateViewing()
            }
            viewingObservers.append((center, token))
        }
        watch(workspace, NSWorkspace.screensDidSleepNotification) { $0.sleepingScreen = true }
        watch(workspace, NSWorkspace.screensDidWakeNotification) { $0.sleepingScreen = false }
        watch(workspace, NSWorkspace.willSleepNotification) { $0.sleepingSystem = true }
        watch(workspace, NSWorkspace.didWakeNotification) { $0.sleepingSystem = false }
        watch(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.inactiveSession = true }
        watch(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.inactiveSession = false }
        watch(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.sessionLocked = true }
        watch(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.sessionLocked = false }
        // Every 5 s with slack (battery, 2026-12-09): the 5-minute rule doesn't need the second.
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.updateViewing() }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        viewingTimer = timer
        updateViewing()
    }

    /// The screen counts as in use with input in the last 5 minutes, or while the app in front keeps the display awake
    /// (a video, a call). 2026-12-09: any process's display assertion used to count, so a muted background tab, a call
    /// app or Amphetamine showed a friend "화면 보는 중" long after they had left; Windows only excuses full screen.
    static func screenInUse(inputAge: TimeInterval, displayHeldByFront: Bool) -> Bool { inputAge < 300 || displayHeldByFront }
    private static let displayAssertions: Set<String> = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]

    private func displayIsHeldAwake(_ now: Date) -> Bool {
        if now.timeIntervalSince(displayCheckedAt) >= 5 {
            displayCheckedAt = now
            heldDisplay = false
            var byProcess: Unmanaged<CFDictionary>?
            if let front = NSWorkspace.shared.frontmostApplication?.processIdentifier,
               IOPMCopyAssertionsByProcess(&byProcess) == kIOReturnSuccess,
               let all = byProcess?.takeRetainedValue() as NSDictionary?,
               let held = all[NSNumber(value: front)] as? [[String: Any]] {
                heldDisplay = held.contains { ($0["AssertType"] as? String).map(Self.displayAssertions.contains) ?? false }
            }
        }
        return heldDisplay
    }

    private var studyCheck = StudyCheck()
    private func myStart() -> Date? {
        guard !quitting, state == .studying else { return nil }
        guard let sync = deviceSync else { return segmentStart }
        guard syncReady, sync.mine, DeviceSync.str(sync.active,"state") == "studying" else { return nil }
        let stamp = DeviceSync.num(sync.active,"start")
        guard stamp > 0, stamp <= DeviceSync.now else { return nil }
        return Date(timeIntervalSince1970: Double(stamp) / 1000)
    }
    private func checkMyTime(_ available: Bool, _ recent: Bool) {
        let sync = deviceSync, start = myStart()
        let end = sync == nil ? (start.map { segmentEnd($0) } ?? Date()) : Date()
        func ready() -> Bool { !changing && !syncBusy && sleptFrom == 0 && !pet.minimized && Date() >= quietUntil }
        let canAsk = recent && ready()
        let due = studyCheck.due(start, end, available, canAsk) { StudyCheck.threshold((try? Records.load()) ?? []) }
        guard due, let start else { return }
        let f = DateFormatter(); f.dateFormat = "M월 d일 HH:mm"
        let note = PixelAlert()
        note.messageText = "내 공부 시간 확인"
        note.informativeText = "\(f.string(from: start))부터 \(Records.duration(end.timeIntervalSince(start) / 60))째예요.\n한동안 화면을 쓰지 않았어요. 계속 공부 중인가요?"
        note.addButton(withTitle: "계속 공부"); note.addButton(withTitle: "끝 시각 고치기")
        guard note.runModal() == .alertSecondButtonReturn else { return }
        let picker = NSDatePicker(frame: NSRect(x: 0, y: 0, width: 200, height: 26))
        picker.datePickerStyle = .textFieldAndStepper; picker.datePickerElements = [.yearMonthDay, .hourMinute]
        let latest = end.addingTimeInterval(-1)
        picker.minDate = start.addingTimeInterval(60); picker.maxDate = latest; picker.dateValue = latest
        let confirm = PixelAlert(); confirm.messageText = "언제 공부를 마쳤나요?"
        confirm.informativeText = "\(f.string(from: start))부터 선택한 시각까지만 기록해요."
        confirm.accessoryView = picker
        confirm.addButton(withTitle: "공부 마치기"); confirm.addButton(withTitle: "취소")
        guard confirm.runModal() == .alertFirstButtonReturn else { return }
        let earlier = picker.dateValue
        guard earlier > start, earlier < end else { return }
        guard deviceSync === sync, start == myStart(), ready() else { alert("타이머 상태가 바뀌어 수정하지 않았어요."); return }
        if let sync {
            syncChange("stop", correction: ["at": Int64(earlier.timeIntervalSince1970 * 1000), "observed": sync.active])
            return
        }
        guard closeSegment(earlier: earlier) else { state = .paused; pet.setMood(.dozing); publish(); return }
        state = .off; farewell = "수고했어요!"; pet.standUpAndLeave(); publish()
    }

    private func updateViewing() {
        let now = Date()
        let inputAge = Self.viewingInput.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? .infinity
        let available = !quitting && !sleepingSystem && !sleepingScreen && !sessionLocked && !inactiveSession &&
            Self.screenInUse(inputAge: inputAge, displayHeldByFront: inputAge >= 300 && displayIsHeldAwake(now))
        if !quitting, let clean = Wardrobe.clean(pet.look) {
            pet.look = clean; profileDirty = deviceSync != nil; profileEdit += 1; syncNow(); publish()
        }
        checkMyTime(available, inputAge < 300)
        guard let room else { return }
        seeShown()
        // Read on my phone meanwhile: the desk stops blinking here too. Asked only while something waits.
        if deviceSync != nil, available, pet.unreadNotes > 0 || waitingPoke != nil, now.timeIntervalSince(mailAsked) > 60 {
            mailAsked = now; Task { @MainActor in await room.readMail() }
        }
        if viewingRoom === room && viewing == available && (!available || now.timeIntervalSince(viewingSent) < 120) { return }
        // Auth saves the device UID, independently of the linked account that appears in the room.
        let device = auth == nil ? localId : Settings.get("uid")
        guard !device.isEmpty else { return }
        room.setViewing(device, available)
        viewingRoom = room; viewing = available; viewingSent = now
    }

    @objc private func toggle() {
        if quitting { return }
        if pet.minimized { restoreView(); return }
        switch state {
        case .studying: pause()
        case .paused: resume()
        case .off: showPlanner()
        }
    }

    private func restoreView() {
        if quitting { return }
        pet.restoreScene()
        if takeOver() { return }
        if state == .off { showPlanner() }
    }

    /// The shared timer runs on my other linked device. Only one is ever in use, so this one keeps its desk
    /// off the screen, as if closed, until I open the app here (user, 2026-12-19).
    private var elsewhere: Bool { deviceSync.map { !$0.mine } == true && state != .off }

    /// Opening the app here brings that timer over; the other device's desk leaves at its next pull.
    @discardableResult private func takeOver() -> Bool {
        guard elsewhere else { return false }
        syncChange("takeover")
        return true
    }

    @objc private func toggleMinimized() {
        if pet.minimized { restoreView() } else { pet.minimizeScene() }
    }

    private func showPlanner() {
        if quitting { return }
        if let planner, planner.isVisible {
            planner.present()
            return
        }
        var ranking: [Records.Rank] = []
        let month = Calendar.current.dateInterval(of: .month, for: Date())!.start
        safely("기록 읽기") { ranking = try Records.ranking(Records.load(), hidden: Records.hidden(), monthStart: month, count: 8) }
        let page = Planner(ranking: ranking, anchor: pet.frame)
        page.picked = { [weak self] in self?.pickSubject($0) }
        page.removed = { [weak self] removed, alsoRecords in
            guard let self else { return }
            self.safely("과목 지우기") {
                if self.deviceSync != nil { self.syncDelete(removed,all:alsoRecords); return }
                try Records.hide(removed)
                if alsoRecords { try Records.deleteSubject(removed) }
            }
        }
        planner = page
        page.present()
    }

    func openPlanner(onlyWhenIdle: Bool = false) {
        if deviceSync != nil && !syncReady { openHere = true } // not known yet where the timer runs
        else if takeOver() { return }
        if !onlyWhenIdle || state == .off { showPlanner() }
    }

    private func startHeartbeat() {
        heartbeat?.invalidate()
        let timer = Timer(timeInterval: 60, target: self, selector: #selector(beat), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        heartbeat = timer
    }
    private func start(_ picked: String) {
        if deviceSync != nil { syncChange("start", picked); return }
        guard state == .off, tryCommit() else { return }
        do { try Records.recoverOpen() } catch { alert("지난 기록을 먼저 저장해야 해요.\n" + describe(error)); return }
        safely("과목 목록 저장") { try Records.unhide(picked) }
        subject = picked
        banked = 0
        state = .studying
        openSegment()
        startHeartbeat()
        companyAt = Date().addingTimeInterval(AppController.companyEvery)
        clearWaitingPoke()
        updateProps()
        pet.appear(.studying, arrive: true)
        publish()
    }

    /// A new subject, or a new session, brings a drink other than the last one.
    private func newDrink() {
        let cup = DrinkCollection.choices(DrinkCollection.current(pet.look), owned: LookShop.owned()).randomElement()!
        pet.look = DrinkCollection.withCup(pet.look, cup)
        pet.drink = DrinkCollection.kind(cup)
    }

    private func pickSubject(_ picked: String) {
        if quitting { return }
        // Asked on its own after the subject (user, 2026-12-12); picking the running subject again just changes the feeling.
        let felt = FeelingWindow.ask(pet.look, subject: picked)
        if quitting { return }
        let same = state != .off && subject == picked
        if !same || felt > 0 { feel(felt, picked) }
        if same { publish(); return }
        if deviceSync != nil { if subject != picked { syncChange(state == .off ? "start" : "subject",picked) }; return }
        if state == .off { start(picked); return }
        guard closeSegment() else { state = .paused; pet.setMood(.dozing); publish(); return }
        safely("과목 목록 저장") { try Records.unhide(picked) }
        subject = picked
        pet.subjectChanged()
        newDrink()
        updateProps() // a new subject adds a book
        banked = 0
        if state == .studying { openSegment() }
        pet.setMood(state == .studying ? .studying : .dozing)
        publish()
    }

    private func feel(_ feeling: Int, _ about: String) {
        safely("감정 저장") { try Settings.set("feeling", feeling == 0 ? "" : String(feeling)); try Feelings.write(Date(), about, feeling) }
        pet.feeling = feeling; pet.redraw()
        profileDirty = deviceSync != nil; profileEdit += 1 // before the sync of a start, or the account's old feeling would come back with it
    }

    @objc private func beat() {
        saveOpen()
        publish()
        remindCompany()
        updateProps()
        tripNotice()
        // Once, the first time the egg is there to see: what it is.
        if pet.eggShown && pet.isVisible && !pet.minimized && state == .studying && Settings.get("animalIntro") != "1" {
            safely("펫 안내 저장") { try Settings.set("animalIntro", "1") }
            pet.showFeedback("책상 앞에 알이 생겼어요 !\n눌러서 펫 데려오기")
        }
    }

    /// My desk prop, kept on this device only: the timer's minutes, a plant that grows with all the hours
    /// recorded here (under 10, under 50, more), and a book for each subject studied today.
    /// A picnic ends by itself once its hour is studied, and a special photo comes when it is earned, with a small note on a
    /// desk already showing; nothing opens or pops up (Windows: TripNotice).
    private func tripNotice() {
        guard let a = AnimalShop.mine() else { return }
        safely("소풍 사진 저장") {
            var kind = a.kind
            if let trip = PetTrips.pending(), studiedMinutes >= trip.due { kind = trip.kind }
            let gone = [a, AnimalShop.mine("animal2")].compactMap { $0 }.first { $0.kind == kind } ?? a
            let news = try PetTrips.collect(a, studiedMinutes, todayMinutes)
            if !news.isEmpty && pet.isVisible && !pet.minimized {
                pet.showFeedback((gone.name.isEmpty ? gone.art.title : gone.name) + " : " + news + "\n눌러서 사진 보기") { [weak self] in self?.showAlbum(kind) }
            }
        }
    }

    private func updateProps() {
        let all = (try? Records.load()) ?? []
        // Only the stretch still running: a pause already wrote the earlier ones to the file. Windows: UpdateProps.
        var running = segmentStart.map { segmentEnd($0).timeIntervalSince($0) } ?? 0
        if let sync = deviceSync, DeviceSync.str(sync.active, "state") == "studying" { running += Double(DeviceSync.now - DeviceSync.num(sync.active, "start")) / 1000 }
        let hours = (all.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } + max(0, running)) / 3600
        // The stars count only what was studied since they began (AnimalShop.start), the running stretch included.
        let from = AnimalShop.start().since
        let since = from > 0 ? Date(timeIntervalSince1970: TimeInterval(from)) : Date.distantPast
        func counted(_ start: Date, _ end: Date) -> TimeInterval { max(0, end.timeIntervalSince(max(start, since))) }
        var stars = all.reduce(0) { $0 + counted($1.start, $1.end) }
        if let s = segmentStart { stars += counted(s, segmentEnd(s)) }
        if let sync = deviceSync, DeviceSync.str(sync.active, "state") == "studying" {
            stars += counted(Date(timeIntervalSince1970: Double(DeviceSync.num(sync.active, "start")) / 1000), Date(timeIntervalSince1970: Double(DeviceSync.now) / 1000))
        }
        studiedMinutes = Int(stars / 60)
        Extras.minutes = studiedMinutes
        Extras.changed = { [weak self] in self?.animalChanged() }
        if state == .off && !Settings.get("drink").isEmpty {try? Settings.set("drink","")}
        pet.propGrowth = hours < 10 ? 0 : hours < 50 ? 1 : 2
        let today = Calendar.current.startOfDay(for: Date())
        // Today's, the same way: daily draw and homework. Windows: UpdateProps.
        func todays(_ start: Date, _ end: Date) -> TimeInterval { max(0, end.timeIntervalSince(max(start, today))) }
        var studiedToday = all.reduce(0) { $0 + todays($1.start, $1.end) }
        if let s = segmentStart { studiedToday += todays(s, segmentEnd(s)) }
        if let sync = deviceSync, DeviceSync.str(sync.active, "state") == "studying" {
            studiedToday += todays(Date(timeIntervalSince1970: Double(DeviceSync.num(sync.active, "start")) / 1000), Date(timeIntervalSince1970: Double(DeviceSync.now) / 1000))
        }
        todayMinutes = Int(studiedToday / 60)
        let subjects = Set(all.filter { $0.end > today }.map(\.subject) + (state == .off ? [] : [subject])).filter { !$0.isEmpty }
        pet.propBooks = max(1, min(5, subjects.count))
        pet.studyMinutes = state == .off ? -1 : Int(elapsed / 60)
    }

    // ---- My desk pet (2026-12-05) -----------------------------------------------------------------
    private var studiedMinutes = 0 // every minute in the records since the stars began (AnimalShop.start): the stars come from it (updateProps)
    private var todayMinutes = 0   // and today's: daily draw and homework
    private var animalRoom: AnimalRoomWindow?
    private var animalViews: [AnimalViewWindow] = [] // friends' pets up close, kept while open

    /// Settings → the desk: my pet, or the egg before I've chosen one; nothing with the pet put away.
    private func loadAnimal() {
        safely("펫 저장") { try AnimalShop.startNow(Int64(Date().timeIntervalSince1970)) } // a linked device's start, if it has one, replaces it with the profile
        let off = Settings.get("animalOff") == "1"
        let mine = Animal.parse(Settings.get("animal"))
        pet.myAnimal = off ? nil : mine
        pet.secondAnimal = off || mine == nil ? nil : AnimalShop.mine("animal2")
        pet.feeling = Feelings.current // it travels with the profile too
        pet.eggShown = !off && mine == nil
        animalRoom?.reload()
        pet.redraw()
    }
    /// After any change to the pet, what it wears or owns: the desk, my linked devices, the room.
    private func animalChanged() {
        loadAnimal()
        profileDirty = deviceSync != nil; profileEdit += 1; syncNow()
        publish()
    }
    private func showAnimalRoom(_ tab: String = "home") {
        updateProps()
        NSApp.activate(ignoringOtherApps: true)
        if let open = animalRoom, open.isVisible || open.isMiniaturized {
            open.openPage(tab)
            open.deminiaturize(nil); open.makeKeyAndOrderFront(nil)
            return
        }
        let window = AnimalRoomWindow(minutes: { [unowned self] in self.studiedMinutes }, start: tab,
                                      today: { [unowned self] in self.updateProps(); return self.todayMinutes })
        window.changed = { [unowned self] in self.animalChanged() }
        animalRoom = window
        window.makeKeyAndOrderFront(nil)
    }
    /// A meal (0) or a treat: the pet eats at the desk, and every friend sees it eat.
    private func feed(_ treat: Int) {
        guard var a = Animal.parse(Settings.get(menuPetKey)) else { return }
        let now = Int64(Date().timeIntervalSince1970)
        a.fedAt = now
        safely("펫 저장") { if treat > 0 { try AnimalShop.eatTreat(treat) }; let otherKey = menuPetKey == "animal" ? "animal2" : "animal"
            if treat == 0, var other = AnimalShop.mine(otherKey) { other.fedAt = now; try Settings.setMany((menuPetKey, a.code), (otherKey, other.code)) }
            else { try Settings.set(menuPetKey, a.code) } }
        animalChanged()
        let who = a.name.isEmpty ? a.art.title : a.name
        if treat > 0, let t = AnimalArt.treat(treat) {
            if let open = animalRoom, open.isVisible { open.selectPet(menuPetKey == "animal2"); open.playTreat(treat) }
            pet.showFeedback("\(who) : \(t.line(for: a, turn: Int(now % 7)))")
        } else {
            pet.showFeedback("\(who) : \(a.mealLine(Int(now % 5)))")
        }
    }
    /// The right-click menu on my pet or its egg.
    private var menuPetKey = "animal"
    private func animalMenu(_ second: Bool) -> NSMenu? {
        menuPetKey = second ? "animal2" : "animal"
        let menu = NSMenu()
        guard let a = Animal.parse(Settings.get(menuPetKey)) else { menu.addItem(item("펫 데려오기…", #selector(openAnimalCare))); return menu }
        let now = Int64(Date().timeIntervalSince1970)
        let pct = Int((a.fullness(now) * 100).rounded())
        let label = a.name.isEmpty ? a.fullTitle : a.name
        menu.addItem(NSMenuItem(title: "\(label) · \(a.hungerLabel(now)) (\(pct)%)", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(item("🍚 밥 주기 (무료)", #selector(feedAnimal(_:)))) // tag 0: a meal
        let treats = NSMenu()
        for t in AnimalArt.treats where AnimalShop.treatsLeft(t.id) > 0 {
            let fav = t.isFavorite(a.kind) ? "♥ " : ""
            let i = item("\(fav)\(t.title) (\(AnimalShop.treatsLeft(t.id))개)", #selector(feedAnimal(_:)))
            i.tag = t.id; treats.addItem(i)
        }
        if !treats.items.isEmpty { treats.addItem(.separator()) }
        treats.addItem(item(treats.items.isEmpty ? "간식이 없어요 · 사러 가기…" : "간식 상점 열기…", #selector(openAnimalShop)))
        let treatItem = NSMenuItem(title: "🍪 간식 주기", action: nil, keyEquivalent: ""); treatItem.submenu = treats; menu.addItem(treatItem)
        menu.addItem(item("✎ 이름 바꾸기…", #selector(nameAnimal)))
        menu.addItem(.separator())
        menu.addItem(item("✨ 펫 방 열기 (꾸미기·돌보기)…", #selector(openAnimalRoom)))
        return menu
    }
    @objc private func openAnimalRoom() { showAnimalRoom(); animalRoom?.selectPet(menuPetKey == "animal2") }
    @objc private func openPetWardrobe() { showAnimalRoom("dress") }
    @objc private func openPlay() { showPlay("games") }
    @objc private func openPetHome() { showAnimalRoom() }
    @objc private func openAnimalCare() { showAnimalRoom("pets") }
    @objc private func openAnimalShop() { showAnimalRoom("food"); animalRoom?.selectPet(menuPetKey == "animal2") }
    @objc private func feedAnimal(_ sender: NSMenuItem) { feed(sender.tag) }
    @objc private func nameAnimal() {
        guard let current = Animal.parse(Settings.get(menuPetKey)) else { return }
        let (alert, field) = Self.askAlert("펫 이름을 적어 주세요. (\(Animal.nameLength)자까지)", title: "펫 이름", value: current.name)
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn, var named = Animal.parse(Settings.get(menuPetKey)) else { return } // cancel keeps the name
        named.name = Room.cleanName(field.stringValue, max: Animal.nameLength)
        safely("펫 저장") { try Settings.set(menuPetKey, named.code) }
        animalChanged()
    }
    @objc private func viewFriendAnimal(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let mate = members.first(where: { $0.id == id }), let a = (sender.tag == 1 ? mate.secondAnimal : mate.animal) else { return }
        animalViews.removeAll { !$0.isVisible }
        let window = AnimalViewWindow(owner: mate.name, a)
        animalViews.append(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private var wholeMenu: MenuWindow?
    private var giftWindow: GiftWindow?
    @objc private func showReceived() {
        let history = room?.gifts?.history ?? []
        let panel = PixelAlert(); panel.messageText = "받은 선물"
        panel.informativeText = history.isEmpty ? "아직 받은 선물이 없어요" : "물건을 누르면 쓰는 곳이 열려요."
        var used = ""
        if let received=room?.gifts?.receivedNames,!received.isEmpty {
            let scroll=NSScrollView(frame:NSRect(x:0,y:0,width:370,height:300))
            scroll.documentView=GiftWindow.grid(received.keys.sorted().compactMap{GiftBox.items[$0]},pet.look,pet.myAnimal,pet,{received[$0.key] ?? ""},{ item in used = item.key; NSApp.stopModal(withCode: .abort) },use:true)
            scroll.hasVerticalScroller=true;panel.accessoryView=scroll
        }
        panel.runModal()
        if used.isEmpty { return }
        if GiftBox.lookGift(used) { openLooks(nil, tab: "try:" + used) }
        else if used.hasPrefix("fx") { starShop() }
        else if used.hasPrefix("pet_coat") || used.hasPrefix("pet_spot") { showAnimalRoom("pets") }
        else if used.hasPrefix("pet_") { showAnimalRoom("dress"); animalRoom?.show(String((GiftBox.items[used]?.slot ?? "pet_hat").dropFirst(4))) }
        else { showAnimalRoom("terrace") }
    }
    private func showGifts(_ mate: Member) {
        guard let box = room?.gifts, box.ready, let channel = room?.channel(of:mate.id) else {
            alert("선물함에 연결하지 못했어요. 방 연결과 서버 설정을 확인해 주세요."); return
        }
        updateProps()
        if let giftWindow, giftWindow.busy { giftWindow.makeKeyAndOrderFront(nil); return }
        giftWindow?.close()
        giftWindow = GiftWindow(pet, mate, balance:{ [weak self] in AnimalShop.balance(self?.studiedMinutes ?? 0) },sent:box.sent(mate.id)) { [weak self] keys in
            guard let self, self.room?.gifts === box, self.room?.channel(of:mate.id) === channel else { return "방 연결이 바뀌었어요. 다시 방문해 주세요." }
            return await box.send(channel,mate.id,self.nickname,keys,self.studiedMinutes)
        }
        giftWindow?.makeKeyAndOrderFront(nil)
    }
    private var closeUp: CloseUpWindow?
    private var booth: PhotoBooth?
    /// A friend's menu, the same under 친구 부르기 and on their desk: first what I can say, then what there is to see (Windows: AddFriendActions).
    private func addFriendActions(_ menu: NSMenu, _ mate: Member, _ talk: [NSMenuItem], second: Bool = false) {
        for action in talk { menu.addItem(action) }
        if !talk.isEmpty { menu.addItem(.separator()) }
        let duel = item("친구와 1대1", #selector(openDuel(_:))); duel.representedObject = mate.id; menu.addItem(duel)
        let visit = item("교실 놀러가기", #selector(showCloseUp(_:))); visit.representedObject = mate.id; menu.addItem(visit)
        if !mate.style.isEmpty { let look = item("친구 착장 보기", #selector(friendLooks(_:))); look.representedObject = mate.id; menu.addItem(look) }
        if (second ? mate.secondAnimal : mate.animal) != nil {
            let view = item("펫 크게 보기", #selector(viewFriendAnimal(_:)))
            view.representedObject = mate.id; view.tag = second ? 1 : 0; menu.addItem(view)
        }
    }
    @objc private func showCloseUp(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, id != myId, let mate = findMember(id) else { return }
        closeUp?.close()
        let window = CloseUpWindow(me(), .host(mate)) { [weak self] in self?.showGifts(mate) }
        closeUp = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // ---- 1대1 대결 (Windows: AppDuel.cs) ----------------------------------------------------------------------------
    private lazy var duels = DuelDesk(DuelHost(
        rooms: { [weak self] in self?.room }, me: { [weak self] in self?.myId ?? "" },
        device: { [weak self] in guard let self else { return "" }; return self.auth == nil ? self.localId : Settings.get("uid") },
        name: { [weak self] in self?.nickname ?? "" }, pet: { AnimalShop.mine() },
        quiet: { [weak self] in Date() < self?.quietUntil ?? .distantPast }, away: { [weak self] in self?.elsewhere ?? false },
        near: { [weak self] in self.flatMap { $0.pet.isVisible && !$0.pet.minimized ? $0.pet.frame : nil } },
        begun: { [weak self] in self?.pauseForDuel($0) }, ended: { [weak self] in self?.resumeAfterDuel($0) }, study: { [weak self] in self?.duelStudy() ?? "" }))
    @objc private func openDuel(_ sender: NSMenuItem) { duels.open(sender.representedObject as? String ?? "") }

    // 첫 카운트다운에 멈추고 최종 결과에 다시 잽니다. 다시 재는 것은 이 대결이 멈춘 바로 그 공부일 때뿐입니다:
    // 그 사이 직접 이어 하거나 멈췄거나 마쳤거나, 과목이나 기기를 바꿨으면 손대지 않습니다. 앱을 다시 켜도 이어지게 설정에 적습니다.
    struct DuelPause {
        /// 대결 번호, 멈춘 공부(연결 기기는 공부 번호, 아니면 과목), 멈춤 요청의 번호.
        var duel = "", session = "", op = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        /// 카운트다운과 최종 결과의 시각. 연결이 늦어도 이 시각으로 셉니다. till이 0이면 아직 대결 중입니다.
        var from: Int64 = 0, till: Int64 = 0
        var banked = 0.0
        var encoded: String { [duel, op, String(from), String(till), String(banked), session].joined(separator: "|") }
        static func parse(_ text: String) -> DuelPause? {
            let p = text.split(separator: "|", maxSplits: 5, omittingEmptySubsequences: false).map(String.init)
            guard p.count == 6, let from = Int64(p[2]), let till = Int64(p[3]), let banked = Double(p[4]), banked >= 0, banked.isFinite else { return nil }
            return DuelPause(duel: p[0], session: p[5], op: p[1], from: from, till: till, banked: banked)
        }
    }
    private var held: DuelPause?
    private var pauses = 0, heldPauses = 0 // 기기 연결 없이 쓸 때: 그 사이 다른 멈춤이 있었는지
    private var duelResumed = false
    /// 앱이 이보다 오래 꺼져 있었으면 대결 때문에 멈춘 공부도 저절로 다시 재지 않습니다.
    private static let duelPauseMs: Int64 = 15 * 60_000
    private func duelStudy() -> String {
        if state == .paused, held?.till == 0, stillHeld { return subject + " · 자동 일시정지" }
        return duelResumed && state == .studying ? subject + " 공부를 다시 시작했어요" : ""
    }
    private var stillHeld: Bool {
        guard let held else { return false }
        guard let sync = deviceSync else { return state == .paused && subject == held.session && pauses == heldPauses }
        return !Self.duelStep(held, sync.data, sync.device).isEmpty
    }
    private func pauseForDuel(_ id: String) {
        duelResumed = false
        if quitting { return }
        // 앞 대결의 ‘다시 재기’가 아직 안 갔거나 앱을 다시 켜고 돌아온 대결이면 멈춘 채로 이어 갑니다.
        if stillHeld { held?.duel = id; held?.till = 0 }
        else if state == .studying && deviceSync?.mine != false {
            var next = DuelPause(duel: id, session: deviceSync.map { DeviceSync.str($0.active, "id") } ?? subject, from: DeviceSync.now)
            if deviceSync == nil { pause(); heldPauses = pauses; next.banked = banked }
            held = next
        } else { held = nil }
        keepDuelPause(); settleDuelPause()
    }
    private func resumeAfterDuel(_ id: String) {
        guard let mine = held, mine.till == 0, id.isEmpty || mine.duel == id else { return }
        if deviceSync == nil { if stillHeld { resume(); duelResumed = state == .studying }; held = nil }
        else { held?.till = DeviceSync.now }
        keepDuelPause(); settleDuelPause()
    }
    private func keepDuelPause() {
        let now = held?.encoded ?? ""
        safely("대결 상태 저장") { if Settings.get("duelPause") != now { try Settings.set("duelPause", now) } }
    }
    private func recallDuelPause() {
        if held != nil { return }
        held = DuelPause.parse(Settings.get("duelPause"))
        if let mine = held, DeviceSync.now - mine.from > Self.duelPauseMs { held = nil }
        guard let mine = held else { keepDuelPause(); return }
        if mine.till > 0 { held?.till = DeviceSync.now } // 꺼져 있던 동안은 공부가 아닙니다
        if deviceSync != nil || Settings.get("cloudSync") == "1" { return }
        if state == .off {
            subject = mine.session; banked = mine.banked; state = .paused
            startHeartbeat(); companyAt = Date().addingTimeInterval(AppController.companyEvery); pet.appear(.dozing); publish()
        }
        heldPauses = pauses
    }
    /// 공유 기록을 보고 할 일을 정합니다: "pause", "wait"(멈춘 채 대결 중), "resume", 또는 이 대결과 상관없어졌으면 "".
    static func duelStep(_ held: DuelPause, _ record: [String: Any], _ device: String) -> String {
        let active = DeviceSync.obj(record, "active"), start = DeviceSync.num(active, "start"), paused = DeviceSync.str(active, "state") == "paused"
        if active.isEmpty || DeviceSync.str(active, "id") != held.session || DeviceSync.str(active, "device") != device { return "" }
        // 내 멈춤 요청이 기록에 없으면 아직 못 보낸 것입니다. 그 사이 직접 멈췄거나 다시 쟀으면 그대로 둡니다.
        if DeviceSync.obj(record, "operations")[held.op] == nil { return paused || start > held.from ? "" : "pause" }
        return !paused || start != held.from ? "" : held.till > 0 ? "resume" : "wait"
    }
    /// 연결이 잠시 없으면 동기화 때마다(10초) 다시 합니다.
    private func settleDuelPause() {
        guard var mine = held, let current = deviceSync, !changing, !syncBusy, syncReady, !quitting else { return }
        let step = Self.duelStep(mine, current.data, current.device)
        if step.isEmpty { held = nil; keepDuelPause(); return }
        if step == "wait" { return }
        var fields: [String: Any] = ["at": mine.till]
        if step == "pause" {
            if let cut = sleepCut("pause")["at"] as? Int64 { mine.from = min(mine.from, cut) }
            fields = ["at": mine.from, "id": mine.op]; held = mine; keepDuelPause()
        }
        syncBusy = true; changing = true
        Task { @MainActor in
            var done = false
            do {
                try await current.change(step, fields: fields); done = true
                if self.deviceSync === current && !quitting {
                    if step == "resume", let now = held, now.op == mine.op {
                        // 가는 사이 새 대결이 시작됐으면 그 대결의 멈춤을 새로 보냅니다.
                        if now.till > 0 { held = nil; duelResumed = true } else { held = DuelPause(duel: now.duel, session: now.session, from: DeviceSync.now) }
                        keepDuelPause()
                    }
                    try applySync(); publish()
                }
            } catch { }
            syncBusy = false; changing = false; runQueuedChange()
            if done { settleDuelPause() }
        }
    }

    /// Every 20 minutes of study, a reminder of who else is at their desk.
    private func remindCompany() {
        guard state == .studying, Date() >= companyAt else { return }
        companyAt = Date().addingTimeInterval(AppController.companyEvery)
        let text = Room.companyText(members, me: myId)
        guard !text.isEmpty, Date() >= newsUntil else { return }
        news = text
        newsUntil = Date().addingTimeInterval(AppController.newsSeconds)
    }

    private func pause() {
        if let sync = deviceSync { syncChange(sync.mine ? "pause" : "takeover"); return }
        pauses += 1
        closeSegment()
        state = .paused
        pet.setMood(.dozing)
        publish()
    }

    private func resume() {
        if let sync = deviceSync { syncChange(sync.mine ? "resume" : "takeover"); return }
        if quitting { return }
        guard tryCommit() else { return }
        state = .studying
        openSegment()
        clearWaitingPoke()
        pet.setMood(.studying)
        publish()
    }

    @objc private func stop() {
        let stars = state == .off || pet.myAnimal == nil ? "" : "\n\(AnimalShop.star) +\(Int(elapsed / 60))" // what this stretch earned the pet
        if deviceSync != nil { if !stars.isEmpty { farewell = "수고했어요!" + stars }; syncChange("stop"); return }
        if quitting { return }
        guard state != .off else { return }
        guard closeSegment() else { state = .paused; pet.setMood(.dozing); publish(); return }
        state = .off
        var today = 0.0
        let midnight = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: midnight)!
        safely("기록 읽기") { today = Records.minutes(Records.daily(try Records.load()), from: midnight, to: tomorrow) }
        farewell = "수고했어요!\n오늘 \(Records.duration(today))" + stars
        pet.standUpAndLeave()
        publish()
    }

    private func openSegment() {
        segmentClock = Self.continuousSeconds()
        segmentAwake = Self.awakeSeconds()
        segmentStart = Date()
        saveOpen()
    }

    private func saveOpen() {
        guard let start = segmentStart else { return }
        safely("기록 저장") { try Records.saveOpen(start: start, lastSeen: self.segmentEnd(start), subject: self.subject) }
    }

    /// Writes the running segment to sessions.csv. Safe to call when nothing is running.
    @discardableResult private func closeSegment(earlier: Date? = nil) -> Bool {
        if deviceSync != nil { return true }
        if let start = segmentStart {
            var end = segmentEnd(start)
            if let earlier, earlier >= start && earlier < end { end = earlier }
            pendingCommit = Segment(start: start, end: end, subject: subject)
            segmentStart = nil
            banked += end.timeIntervalSince(start)
        }
        return tryCommit()
    }

    private func tryCommit() -> Bool {
        guard let segment = pendingCommit else { return true }
        do { try Records.commit(segment); pendingCommit = nil; return true }
        catch { alert("기록을 저장하지 못했어요. 다시 시작하거나 그만하기를 누르면 재시도해요.\n\n" + describe(error)); return false }
    }

    private var elapsed: TimeInterval { deviceSync?.elapsed ?? (banked + (segmentStart.map { segmentEnd($0).timeIntervalSince($0) } ?? 0)) }

    private var feedback = ""
    private var feedbackUntil = Date.distantPast
    private func bubble() -> String {
        if Date() < feedbackUntil { return feedback }
        if let sync = deviceSync, !sync.mine { return subject + "\n다른 기기에서 공부 중\n클릭해서 이어하기" }
        if state == .studying {
            let cheer = StudyCheer.text(elapsed)
            if !cheer.isEmpty { return cheer }
        }
        switch state {
        case .studying: return elapsed < 60 ? "\(subject)\n공부 시작!" : "\(subject)\n\(Records.duration(elapsed / 60))째 공부 중"
        case .paused: return "\(subject) · \(Records.duration(elapsed / 60))\n잠깐 쉬는 중"
        case .off: return farewell
        }
    }

    /// One button rolls a complete new look.
    @objc private func openLookTab(_ sender: NSMenuItem) { openLooks(nil, tab: sender.representedObject as? String ?? "sets") }
    private func openLooks(_ friend:Look?, tab: String = "sets") {
        let selected = AppearanceWindow.choose(pet, minutes: studiedMinutes, friend:friend, tab: tab) ?? pet.look
        pet.look = Wardrobe.clean(selected) ?? selected
        room?.gifts?.shareOwned()
        if state != .off { pet.drink = DrinkCollection.kind(DrinkCollection.current(pet.look)) }
        profileDirty = deviceSync != nil; profileEdit += 1; syncNow()
        statusItem.button?.image = Sprites.face(pet.look, dot: waitingPoke != nil, studying: studyingCount)
        publish()
    }

    // ---- Friends ------------------------------------------------------------------

    private func connect() {
        room?.dispose()
        room = nil;roomConnection=""; requests = []; putCardAway(); closeOwnerWindows()
        members = []; interactions = FriendInteractions()
        roomSeen = false
        pendingCheck?.invalidate()
        pendingCheck = nil
        syncCheck?.invalidate(); deviceSync = nil; syncReady = false
        let invite: Invite
        if let saved = Invite.parse(Settings.get("room")) { invite = saved } else if Settings.get("cloudSync") == "1", let configured = try? DeviceLinkWindow.defaultInvite() { invite = configured } else { return }
        auth = invite.key.isEmpty ? nil : Auth(apiKey: invite.key)
        myId = auth != nil ? (Settings.get("linkedUid").isEmpty ? Settings.get("uid") : Settings.get("linkedUid")) : localId
        AnimalShop.unlimited = AnimalShop.isOwner(myId)
        if let auth, Settings.get("cloudSync") == "1" { deviceSync = DeviceSync(invite:invite,auth:auth); syncCheck = Timer.scheduledTimer(withTimeInterval:10,repeats:true) { [weak self] _ in self?.skipSyncedSleep(); self?.settleDuelPause(); self?.syncNow() }; syncNow()
            if let sync = deviceSync { Task { try? await sync.sayHere() } } // rules from before 2.6: no list of devices yet
        }
        if Settings.get("pending") == "1" {
            let check = Timer(timeInterval: 10, target: self, selector: #selector(checkPending), userInfo: nil, repeats: true)
            RunLoop.main.add(check, forMode: .common)
            pendingCheck = check
            return
        }
        connectRoomView(invite)
    }
    private func connectRoomView(_ invite: Invite) {
        if nickname.isEmpty || myId.isEmpty || Settings.get("pending") == "1" {return}
        if room != nil && roomConnection == invite.code {return}
        room?.dispose();members=[];interactions=FriendInteractions();roomSeen=false;roomConnection=invite.code
        let auth = self.auth
        let joined = StudyRooms(invite: invite, me: myId, token: { [weak self] in
            guard let self else { throw RoomError("연결이 종료됐어요.") }; return try await self.roomToken(auth)
        }, shares: { [weak self] in self?.deviceSync != nil })
        joined.mailRead = { [weak self, weak joined] list in if let self, self.room === joined { self.mergeMail(list) } }
        joined.changed = { [weak self, weak joined] list in
            guard let self, self.room === joined else { return }
            let started = Room.newlyStarted(before: self.members, after: list, me: self.myId)
            if self.roomSeen && !started.isEmpty {
                self.news = Room.startedText(started)
                self.newsUntil = Date().addingTimeInterval(AppController.newsSeconds)
                // Not studying with the desk put away: the friend peeks up (each once an hour; a click starts me too),
                // or else a notification, so everyone hears, not just whoever is at a desk. Windows: room.Changed.
                if self.state == .off && (!self.pet.isVisible || self.pet.minimized) && Date() >= self.quietUntil {
                    if self.waitingPoke == nil, let first = list.first(where: { $0.id != self.myId && started.contains($0.name) && Date() >= (self.startPeeks[$0.id] ?? .distantPast) }) {
                        self.startPeeks[first.id] = Date().addingTimeInterval(3600)
                        self.peek.peek(first.look, text: Room.startedText([first.name]), delay: 0)
                    } else { self.updateNotifications.news(self.news) }
                }
            }
            if !self.roomSeen { self.recallDuelPause(); DispatchQueue.main.async { [weak self] in self?.duels.restore() } }
            self.roomSeen = true
            for id in self.interactions.observe(list) { self.pet.celebrate(self.pet.cellOf(id)) }
            if Settings.get("friendMenuHint") != "1" && self.state != .off && self.classroomNow.cells.contains(where: { self.findMember($0) != nil }) && Date() >= self.newsUntil {
                self.news = "친구 자리를 우클릭하면\n간식·응원을 보낼 수 있어요"; self.newsUntil = Date().addingTimeInterval(AppController.newsSeconds)
                try? Settings.set("friendMenuHint", "1")
            }
            self.members = list
            self.updateFace()
        }
        joined.giftsChanged = { [weak self, weak joined] name in
            guard let self, self.room === joined else { return }
            if !name.isEmpty { self.pet.showFeedback(name + "님이 선물을 보냈어요"); self.animalChanged() }
            else { self.animalRoom?.reload() }
            if let box = self.room?.gifts, box.ready, !box.playAward.isEmpty {
                if self.deviceSync != nil { self.syncNow() }
                else { self.safely("별 보상") { try self.localAward(box) } }
            }
        }
        joined.chatSignal = { [weak self,weak joined] channel,host,guest,sid,slot,at,peerName in
            guard let self, self.room === joined else { return }
            if let chat = self.chat, chat.isVisible {
                if chat.sid == sid { if slot == "cancel" { chat.close() } else if !slot.isEmpty { if guest == self.myId { chat.takenUp() } else { chat.connect(slot) } } }; return
            }
            guard guest == self.myId, slot.isEmpty, at + 30000 > Int64(Date().timeIntervalSince1970*1000) else { return }
            let w = ChatWindow(channel,self.myId,host,guest,peerName,sid,at,nickname:self.nickname)
            w.takenElsewhere = { [weak self] in self?.pet.showFeedback("다른 기기에서 채팅을 받았어요") }
            self.chat = w; w.makeKeyAndOrderFront(nil)
        }
        joined.requested = { [weak self, weak joined] list in
            guard let self, self.room === joined else { return }
            self.requests = list
            if let shown = self.cardFor, !list.contains(where: { $0.uid == shown.uid && $0.room == shown.room }) { self.putCardAway() } // decided on another device, or not my room any more
            if self.manager?.isVisible == true { self.manager?.reload() }
            self.showNextRequest()
        }
        joined.ownedChanged = { [weak self, weak joined] in if let self, self.room === joined { self.ownerChanged() } }
        joined.duelInvited = { [weak self, weak joined] channel, from, id, at in
            guard let self, self.room === joined, !self.quitting else { return }
            self.duels.invited(channel, from, id, at)
        }
        joined.poked = { [weak self, weak joined] poke in
            guard let self, self.room === joined else { return }
            self.receivePoke(poke)
        }
        room = joined
        publish()
    }

    private func roomToken(_ current: Auth?) async throws -> String {
        guard let current else { return "" }
        let value = try await current.token()
        let uid = await current.uid
        let changed = await MainActor.run { () -> Bool in
            guard self.auth === current, self.myId != (Settings.get("linkedUid").isEmpty ? uid : Settings.get("linkedUid")) else { return false }
            self.safely("로그인 저장") { try Settings.set("pending", "1") }
            self.alert("로그인 정보가 바뀌어 재승인이 필요해요. 초대 코드를 다시 넣어 주세요.")
            self.connect()
            return true
        }
        if changed { throw RoomError("재승인이 필요해요. 초대 코드를 다시 넣어 주세요.") }
        return value
    }

    /// Held while studying: the screen may switch itself off, but the Mac must not fall
    /// asleep, or friends see an empty desk. A closed lid still sleeps.
    private var awake: NSObjectProtocol?

    private func publish() {
        if state == .studying, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: .idleSystemSleepDisabled, reason: "공부 중")
        } else if state != .studying, let activity = awake {
            ProcessInfo.processInfo.endActivity(activity)
            awake = nil
        }
        // A new drink for each study session: cleared on stopping, picked on starting.
        if state == .off { pet.drink = .none; if !Settings.get("drink").isEmpty { try? Settings.set("drink","") } } else if pet.drink == .none { newDrink() }
        if let sync = deviceSync, !syncReady || !sync.mine || !endingSession && (!sync.pending.isEmpty || quitting) { return }
        var status: [String:Any] = [
            "desk": (state == .off ? 0 : pet.drink.rawValue) + (pet.laptop ? 10 : 0),
            "name": nickname,
            "look": pet.look.girl ? "girl" : "boy",
            "style": pet.look.code,
            "extra": pet.look.extra,
            "customization": (pet.look.customization ?? Customization.legacy(pet.look)).data(shared:true),
            "backdrop": CloseUpPerson.background(pet.look, pet.windowScene, pet.windowFrame),
            "state": state == .studying ? "studying" : state == .paused ? "paused" : "off",
            "subject": state == .off ? "" : subject,
            "minutes": state == .off ? 0 : min(10080, Int(elapsed / 60)), // the room's rules cap it at a week
            "feeling": state == .off ? 0 : pet.feeling,
            "pet2": pet.secondAnimal.map { $0.data() as Any } ?? "",
            "pet": pet.myAnimal.map { $0.data() as Any } ?? "", // "" takes it off the room
        ]
        if let sync = deviceSync { status["syncRevision"] = DeviceSync.num(sync.data,"revision") }
        // Linked devices sync every ten seconds and each sync ends here. The same status goes out
        // again only as a sign of life: each minute at the desk, now and then while away. Every
        // write is passed on to everyone in the room, so the rest would be traffic for nothing.
        let key = (try? JSONSerialization.data(withJSONObject: status, options: .sortedKeys)) ?? Data()
        let now = ProcessInfo.processInfo.systemUptime
        if key == publishedKey && room === publishedRoom && (state == .off && !viewing || now - publishedAt < (state == .off ? 300 : 55)) { return }
        publishedKey = key; publishedRoom = room; publishedAt = now
        if state == .off { status["minutes"] = awayMinutes }
        status["updated"] = Room.serverTime
        room?.publish(status)
    }
    private var publishedKey = Data()
    private weak var publishedRoom: StudyRooms?
    private var publishedAt = 0.0

    /// Off: how long since I last studied. The records are the same on every linked device and
    /// outlast the app, so neither reopening it nor studying elsewhere upsets the count.
    private var awayMinutes: Int { (try? Records.load()).map { Records.minutesSinceLast($0, now: Date()) } ?? 0 }

    @discardableResult
    @objc private func askNickname() -> Bool {
        let name = Room.cleanName(ask("친구들에게 보일 이름을 정해 주세요. (\(Room.maxNameLength)자까지)", title: "닉네임", value: nickname))
        if name.isEmpty { return false }
        safely("닉네임 저장") { try Settings.set("name", name) }
        profileDirty = deviceSync != nil; profileEdit += 1; syncNow()
        if room == nil { connect() } else { publish() }
        return true
    }

    /// Signs in to the invite's database; the local test server has no sign-in.
    private func signIn(_ invite: Invite) async throws -> (me: String, token: String) {
        if invite.key.isEmpty { return (localId, "") }
        let signIn = Auth(apiKey: invite.key)
        let token = try await signIn.token()
        return (Settings.get("linkedUid").isEmpty ? await signIn.uid : Settings.get("linkedUid"), token)
    }

    /// Asking to join: nickname, real name and referrer go to the owner, who decides.
    @objc private func joinRoom() {
        var code = ask("친구 방에 들어가는 코드예요. 친구에게 받은 초대 코드를 붙여 넣어 주세요.", title: "초대 코드 넣기", value: "", aside: ("내 기기 연결은 여기", { [weak self] in self?.showDeviceLink() })).trimmingCharacters(in: .whitespacesAndNewlines)
        if code.isEmpty { return }
        // The install guide gives just the room's name, a room on our own server: a long link wrapped in a PDF pasted short (2026-11-29).
        if Invite.isRoomId(code), let ours = try? DeviceLinkWindow.defaultInvite() { code = ours.withRoom(code).code }
        guard let invite = Invite.parse(code) else {
            alert("초대 코드가 올바르지 않아요. 받은 코드를 앞뒤 빠짐없이 그대로 붙여 넣었는지 확인해 주세요.")
            return
        }
        guard let form = askJoinForm() else { return }
        safely("닉네임 저장") { try Settings.set("name", form.nickname) }
        let look = pet.look
        Task { @MainActor in
            do {
                let (me, token) = try await self.signIn(invite)
                if let seat = try await Room.resolve(invite, me: me, token: token) {
                    try Settings.setMany(("room", invite.code), ("seat", seat), ("seatmate", ""), ("seatmateRight", ""), ("classroom", self.emptyClassroom), ("viewRoom", ""), ("pending", ""))
                    self.connect()
                    return
                }
                try await Room.request(invite, me: me, token: token, [
                    "name": form.nickname, "realName": form.realName, "referrer": form.referrer,
                    "look": look.girl ? "girl" : "boy", "style": look.code, "at": Room.serverTime,
                ])
            } catch {
                self.alert("가입 요청을 보내지 못했어요.\n\n" + describe(error))
                return
            }
            self.safely("방 저장") {
                try Settings.setMany(("room", invite.code), ("seat", ""), ("seatmate", ""), ("seatmateRight", ""), ("classroom", self.emptyClassroom), ("pending", "1"))
            }
            self.alert("가입 요청을 보냈어요. 방장이 승인하면 알려 드릴게요.")
            self.connect()
        }
    }

    /// The join form: nickname, real name and who invited you, all required.
    private func askJoinForm() -> (nickname: String, realName: String, referrer: String)? {
        var values = [nickname, "", ""]
        while true {
            let (alert, fields) = Self.joinAlert(values)
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() != .alertFirstButtonReturn { return nil }
            values = [Room.cleanName(fields[0].stringValue), Room.cleanName(fields[1].stringValue, max: Room.maxRealNameLength),
                      Room.cleanName(fields[2].stringValue)]
            if !values.contains(where: \.isEmpty) { return (values[0], values[1], values[2]) }
            self.alert("닉네임, 이름, 추천인을 모두 적어 주세요.")
        }
    }

    /// The join form's window; the self-test draws it for the install guide too.
    static func joinAlert(_ values: [String]) -> (PixelAlert, [NSTextField]) {
        let alert = PixelAlert()
        alert.messageText = "방에 들어가기"
        alert.informativeText = "방장이 확인하고 승인하면 들어갈 수 있어요.\n이름은 방장만 보고, 승인·거절이 정해지면 지워져요."
        alert.addButton(withTitle: "요청 보내기")
        alert.addButton(withTitle: "취소")
        let labels = ["닉네임", "이름", "추천인"]
        let form = FlippedView(frame: NSRect(x: 0, y: 0, width: 330, height: 3 * 38 - 6))
        let fields = labels.indices.map { i -> NSTextField in
            let label = PixelTheme.label(labels[i]); label.setFrameOrigin(NSPoint(x: 0, y: CGFloat(i) * 38 + 8)); form.addSubview(label)
            let field = PixelField(frame: NSRect(x: 60, y: CGFloat(i) * 38, width: 270, height: 32))
            field.stringValue = values[i]; field.placeholderString = labels[i]; form.addSubview(field)
            return field
        }
        alert.accessoryView = form
        alert.window.initialFirstResponder = fields[0]
        return (alert, fields)
    }

    /// While waiting to be let in: has the owner decided yet?
    @objc private func checkPending() {
        guard !checking, let invite = Invite.parse(Settings.get("room")) else { return }
        checking = true
        let auth = self.auth
        Task { @MainActor in
            defer { self.checking = false }
            do {
                let token = try await auth?.token() ?? ""
                let me = await auth?.uid ?? self.localId
                let standing = try await Room.check(invite, me: me, token: token)
                if standing == .waiting || Settings.get("room") != invite.code { return }
                let seat = standing == .approved ? try await Room.resolve(invite, me: me, token: token) ?? "" : ""
                if Settings.get("room") != invite.code { return }
                try Settings.setMany(("pending", ""), ("room", standing == .rejected ? "" : invite.code), ("seat", seat))
                self.alert(standing == .approved ? "방에 들어왔어요! 메뉴 → 친구와 공부하기 → 교실 배치에서 친구 자리를 정해 보세요."
                                                 : "방장이 가입 요청을 받지 않았어요.")
                self.connect()
            } catch {
                // Offline or the server hiccupped: the next tick tries again.
            }
        }
    }

    @objc private func copyInvite() {
        let invite = Settings.get("room")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(invite, forType: .string)
        alert("초대 코드를 복사했어요. 카카오톡 등으로 친구에게 보내 주세요.\n\n" + invite)
    }

    /// Leaves the room, or withdraws a join request still waiting.
    @objc private func leaveRoom() {
        if Settings.get("pending") == "1", let invite = Invite.parse(Settings.get("room")) {
            let auth = self.auth, me = myId
            // The owner just won't find it, or will find a stale one; nothing to undo here.
            Task {
                guard let token = try? await auth?.token() ?? "" else { return }
                try? await Room.cancelRequest(invite, me: me, token: token)
            }
        }
        room?.leave()
        room?.flush()
        room?.dispose()
        room = nil; requests = []; putCardAway(); closeOwnerWindows()
        members = []; interactions = FriendInteractions()
        pendingCheck?.invalidate()
        pendingCheck = nil
        safely("방 나가기") {
                try Settings.setMany(("room", ""), ("seat", ""), ("seatmate", ""), ("seatmateRight", ""), ("classroom", emptyClassroom), ("viewRoom", ""), ("pending", ""))
        }
    }

    private func findMember(_ id: String) -> Member? { id.isEmpty || id == Classroom.me ? nil : members.first { $0.id == id } }
    /// The classroom (교실 배치, 2026-12-06): Settings "classroom", or the old pair beside me.
    private var layoutCache: ((String,String,String), (layout:String,cells:[String]))?
    private var classroomNow: (layout: String, cells: [String]) {
        let key = (Settings.get("classroom"),Settings.get("seatmate"),Settings.get("seatmateRight"))
        if let cached = layoutCache, cached.0 == key { return cached.1 }
        let result = Classroom.parse(key.0,left:key.1,right:key.2)
        layoutCache = (key,result)
        return result
    }
    /// A new room: the same layout, nobody at the desks yet.
    private var emptyClassroom: String { classroomNow.layout + "|" }
    private func cellMember(_ cell: Int) -> Member? { let cells = classroomNow.cells; return cell >= 0 && cell < cells.count ? findMember(cells[cell]) : nil }

    private func seatView(_ id: String) -> PetWindow.Seat? {
        guard room != nil, !id.isEmpty else { return nil }
        let second = Int64(Date().timeIntervalSince1970)
        if let cached = seatCache[id], cached.0 == second { return cached.1 }
        guard let mate = findMember(id) else { return nil }
        let art = memberArt[id] ?? (mate.look, mate.animal)
        memberArt[id] = art
        let latest = Room.latest(members)
        let here = Room.isHere(mate, latest)
        let now = max(Int64(Date().timeIntervalSince1970 * 1000), latest)
        let seat = PetWindow.Seat(name: mate.name, look: art.0, here: here, dozing: here && mate.state == "paused", text: Room.seatText(mate, here: here, now: now), drink: mate.drink, laptop: mate.laptop, id: mate.id, note: !here && FriendInteractions.isNote(mate.waiting), minutes: here ? mate.minutes : -1, standby: Room.onStandby(mate, now: now), animal: art.1, secondAnimal: mate.secondAnimal, feeling: mate.feeling)
        seatCache[id] = (second, seat)
        return seat
    }

    /// `id` (a friend, Classroom.me, or "" for nobody) to desk `cell`; whoever sat there swaps places.
    private func placeSeat(_ cell: Int, _ id: String) { let now = classroomNow; saveClassroom(now.layout, Classroom.place(now.cells, cell, id)) }
    private func switchLayout(_ layout: String) { let now = classroomNow; if now.layout != layout { saveClassroom(layout, Classroom.switchLayout(now.layout, now.cells, to: layout)) } }
    /// The old seatmate keys follow as my row's nearest neighbours, for older versions on linked devices.
    private func saveClassroom(_ layout: String, _ cells: [String]) {
        safely("자리 저장") {
            let (left, right) = Classroom.neighbours(layout, cells)
            try Settings.setMany(("classroom", Classroom.format(layout, cells)), ("seatmate", left), ("seatmateRight", right))
            profileDirty = deviceSync != nil; profileEdit += 1; syncNow()
        }
        classroomWindow?.rebuild()
        pet.redraw()
    }
    @objc private func showClassroom() {
        if classroomWindow == nil {
            classroomWindow = ClassroomWindow(current: { [unowned self] in self.classroomNow },
                                              describe: { [unowned self] id in self.findMember(id).map { "\($0.name)\n\(Self.friendStatus($0))" } ?? "" },
                                              choices: { [unowned self] cell in self.seatChoices(cell) }, setLayout: { [unowned self] in self.switchLayout($0) },
                                              lookOf: { [unowned self] id in id == Classroom.me ? self.pet.look : self.findMember(id)?.look })
        }
        classroomWindow?.rebuild()
        NSApp.activate(ignoringOtherApps: true)
        classroomWindow?.makeKeyAndOrderFront(nil)
    }
    @objc private func pokePerson(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? [String], let mate = members.first(where: { $0.id == value[0] }) else { return }
        pokeMember(mate, value.count > 1 ? value[1] : nil)
    }

    /// What I can do for a friend, by what they're doing: the right-click menu on their desk and 친구 부르기.
    private var chat: ChatWindow?
    @objc private func inviteChat(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let mate = findMember(id), let channel = room?.channel(of:id) else { return }
        if let chat, chat.isVisible { chat.makeKeyAndOrderFront(nil); return }
        let w = ChatWindow(channel,myId,myId,id,mate.name,Room.randomId(20),Int64(Date().timeIntervalSince1970*1000),nickname:nickname)
        chat = w; w.makeKeyAndOrderFront(nil); w.inviteFriend()
    }
    private func quick(_ mate: Member) -> [(label: String, run: () -> Void)] {
        var items: [(label: String, run: () -> Void)] = []
        if !Room.isHere(mate, Room.latest(members)) {
            items.append(("부르기", { self.writeCall(to:mate) }))
        } else if mate.state == "paused" {
            items.append(("깨우기", { self.pokeMember(mate) }))
        } else {
            items.append(("응원", { self.pokeMember(mate) }))
            items.append(("간식", { self.pokeMember(mate,FriendInteractions.snacks.randomElement()!) }))
        }
        items.append(("쪽지", { self.writeNote(to:mate) }))
        return items
    }
    private func friendActions(_ mate: Member) -> [NSMenuItem] {
        func act(_ label: String, _ message: String?) -> NSMenuItem { let i = item(label, #selector(pokePerson(_:))); i.representedObject = message.map { [mate.id, $0] } ?? [mate.id]; return i }
        let note = item("쪽지 남기기…", #selector(leaveNote(_:))); note.representedObject = mate.id
        let chat = item("3분 채팅 신청", #selector(inviteChat(_:))); chat.representedObject = mate.id
        if !Room.isHere(mate, Room.latest(members)) {
            let call = item("부르기…", #selector(callMember(_:))); call.representedObject = mate.id
            return Room.onStandby(mate, now: Int64(Date().timeIntervalSince1970 * 1000)) ? [call, note, chat] : [call, note]
        }
        if mate.state == "paused" { return [act("깨우기", nil), note, chat] }
        let cheer = item("특급 응원", #selector(paidCheer(_:))); cheer.representedObject = mate.id
        var actions = [act("응원하기", nil), act("간식 주기", FriendInteractions.snacks.randomElement()!), cheer, act("뭐 공부해 ?", FriendInteractions.whatStudy), act("지우개 빌리기", FriendInteractions.borrow)]
        if !classroomNow.cells.contains(mate.id) { actions.append(act("내 옆에 앉아 !", FriendInteractions.seatInvite)) }
        actions.append(contentsOf:[note,chat])
        return actions
    }

    // The menu bar keeps these actions; the desk's hover buttons already offer both.
    static func deskFriendActions(_ actions: [NSMenuItem]) -> [NSMenuItem] {
        chatFirst(actions.filter { $0.action != #selector(callMember(_:)) && $0.action != #selector(leaveNote(_:)) })
    }
    private static func chatFirst(_ actions: [NSMenuItem]) -> [NSMenuItem] {
        actions.sorted { $0.action == #selector(inviteChat(_:)) && $1.action != #selector(inviteChat(_:)) }
    }

    /// The right-click menu on a friend's desk (its cell); nil when nobody sits there.
    private func friendMenu(_ cell: Int, second: Bool) -> NSMenu? {
        guard let mate = cellMember(cell) else { return nil }
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: mate.name, action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        addFriendActions(menu, mate, Self.deskFriendActions(friendActions(mate)), second: second)
        menu.addItem(.separator())
        // 자리 비우기 on its own, outside 자리 바꾸기 (user, 2026-12-09); the classroom window keeps it in the list.
        let seats = seatChoices(cell)
        if let clear = seats.items.last, clear.title == "자리 비우기", clear.action != nil { seats.removeItem(clear); menu.addItem(clear) }
        let change = NSMenuItem(title: "자리 바꾸기", action: nil, keyEquivalent: ""); change.submenu = seats
        menu.addItem(change)
        menu.addItem(item("교실 배치…", #selector(showClassroom)))
        return menu
    }

    /// The classroom window and a friend's 자리 바꾸기 both show all candidates in one scrollable menu.
    private func seatChoices(_ cell: Int) -> NSMenu {
        let cells = classroomNow.cells
        let sitting = cell >= 0 && cell < cells.count ? cells[cell] : ""
        return Self.buildSeatChoices(sitting, myId: myId, members: members, byRoom: room?.byRoom ?? []) { [weak self] id in
            self?.placeSeat(cell, id)
        }
    }

    static func buildSeatChoices(_ sitting: String, myId: String, members: [Member],
                                 byRoom: [(name: String, members: [Member])], place: @escaping (String) -> Void) -> NSMenu {
        func pick(_ m: Member) -> NSMenuItem {
            ClosureMenuItem("\(m.name) (\(friendStatus(m)))", on: m.id == sitting) { place(m.id) }
        }
        func friends(_ list: [Member]) -> [Member] { list.filter { $0.id != myId }.sorted { $0.name < $1.name } }
        let rooms = byRoom.map { (name: $0.name, friends: friends($0.members)) }.filter { !$0.friends.isEmpty }
        let seats = SeatChoiceMenu()
        if rooms.count > 1 {
            for (name, list) in rooms {
                if seats.numberOfItems > 0 { seats.addItem(.separator()) }
                let heading = NSMenuItem(title: name, action: nil, keyEquivalent: "")
                heading.isEnabled = false
                seats.addItem(heading)
                list.map(pick).forEach(seats.addItem)
            }
        } else { friends(members).map(pick).forEach(seats.addItem) }
        if sitting != Classroom.me {
            if seats.numberOfItems > 0 { seats.addItem(.separator()) }
            seats.addItem(ClosureMenuItem("나 여기 앉기") { place(Classroom.me) })
            if !sitting.isEmpty { seats.addItem(ClosureMenuItem("자리 비우기") { place("") }) }
        }
        return seats
    }

    private static func friendStatus(_ member: Member) -> String {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        if Room.isHere(member, now) { return member.state == "paused" ? "쉬는 중" : "공부 중" }
        return Room.onStandby(member, now: now) ? "● 화면 보는 중" : "자리 비움"
    }

    @objc private func toggleQuiet() {
        quietUntil = Date() < quietUntil ? .distantPast : Date().addingTimeInterval(3600)
    }

    private var inbox: [FriendInteractions.Received] { FriendInteractions.inbox(Settings.get("notes")).filter { $0.at > Int64(Date().addingTimeInterval(-7 * 86400).timeIntervalSince1970 * 1000) } }
    private func keep(_ notes: [FriendInteractions.Received]) {
        safely("쪽지 저장") { try Settings.set("notes", FriendInteractions.inbox(notes)) }
        pet.unreadNotes = inbox.filter { !$0.read }.count
        pet.redraw()
    }

    /// Opens a received note as the handwritten post-it, and marks it read; 다음 쪽지 on it opens the one after.
    private var noteSender: String?
    private func senderKey(_ n: FriendInteractions.Received) -> String { n.id.isEmpty ? "name/" + n.from : "id/" + n.id }
    private func openNote(_ index: Int, sender: String? = nil) {
        var notes = inbox
        guard notes.indices.contains(index) else { return }
        noteSender = sender
        notes[index].read = true
        keep(notes)
        openNoteKey = (notes[index].at, notes[index].from, notes[index].text, notes[index].id)
        sayRead(letters.first { $0.at == notes[index].at && $0.who == notes[index].id && !$0.mine })
        pet.showNote(to: nickname, body: notes[index].text, from: notes[index].from, more: notes.dropFirst(index + 1).contains { sender == nil || senderKey($0) == sender })
    }
    private var openNoteKey: (at: Int64, from: String, text: String, id: String) = (0, "", "", "") // found again by value: a new note may have pushed the oldest out
    private func openNextNote() {
        if let i = inbox.firstIndex(where: { $0.at == openNoteKey.at && $0.from == openNoteKey.from && $0.text == openNoteKey.text }) , let next = inbox.indices.dropFirst(i + 1).first(where: { noteSender == nil || senderKey(inbox[$0]) == noteSender }) { openNote(next, sender: noteSender) }
    }
    /// 받은 쪽지's window; the self-test draws it.
    static func inboxAlert(_ notes: [FriendInteractions.Received]) -> (PixelAlert, InboxList) {
        let alert = PixelAlert(), panel = InboxList(notes)
        alert.messageText = "받은 쪽지"; alert.accessoryView = panel
        let open = alert.addButton(withTitle: "쪽지 열기")
        alert.addButton(withTitle: "닫기")
        open.isEnabled = !notes.isEmpty
        panel.open = { [weak open] in open?.performClick(nil) }
        return (alert, panel)
    }
    /// What my phone took out of the room comes first; without an answer in two seconds, what is here.
    @objc private func showInbox() {
        guard let room, deviceSync != nil else { listInbox(); return }
        var listed = false
        let list = { [weak self] in if !listed { listed = true; self?.listInbox() } }
        Task { @MainActor in await room.readMail(); list() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { list() }
    }
    private func listInbox() {
        let (alert, panel) = Self.inboxAlert(inbox)
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn, let n = panel.selected,
              let i = inbox.firstIndex(where: { $0.at == n.at && $0.from == n.from && $0.id == n.id && $0.text == n.text }) else { return }
        openNote(i, sender: panel.sender)
    }

    // ---- The mailbox my phone and other PCs share (Room.shares; Windows: AppController.MergeMail) ----
    private var letters: [Letter] = []
    private var shownCalls: [(letter: Letter, at: Date)] = [] // on this screen, until someone is known to have been here
    private var mailAsked = Date.distantPast
    private var lastCall: Int64 { Int64(Settings.get("mailAt")) ?? 0 }

    private func remember(_ poke: Poke) {
        let known = letters.first { $0.id == poke.letter } // from the mailbox itself (mergeMail)
        let letter = known ?? Letter(poke.letter, ["who": poke.from, "name": poke.name, "room": poke.room, "text": poke.message, "at": NSNumber(value: poke.at)])
        if known == nil { letters.append(letter) }
        if FriendInteractions.isNote(poke.message) { return } // read when it's opened
        if poke.at > lastCall { safely("쪽지함") { try Settings.set("mailAt", String(poke.at)) } }
        if Date() >= quietUntil { shownCalls.append((letter, Date())); seeShown() }
    }
    /// A call counts as seen when the Mac is touched between ten seconds before it came and half a minute after:
    /// with nobody in the chair my phone speaks up instead.
    private func seeShown() {
        guard !shownCalls.isEmpty else { return }
        let idle = Self.viewingInput.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? .infinity
        let dark = sleepingSystem || sleepingScreen || sessionLocked || inactiveSession
        shownCalls = shownCalls.filter { one in
            let age = Date().timeIntervalSince(one.at)
            if !dark && idle < age + 10 { sayRead(one.letter); return false }
            return age < 30
        }
    }
    private func sayRead(_ letter: Letter?) { guard let letter, !letter.seen else { return }; letter.seen = true; room?.seen(letter) }

    /// What another device took out of the room while this one was off or offline: notes join 받은 쪽지, the last call
    /// comes as one that waited, and what was read there is read here.
    private func mergeMail(_ list: [Letter]) {
        if quitting { return }
        for l in letters where l.seen { list.first { $0.id == l.id }?.seen = true } // on its way
        letters = list
        var notes = inbox, changed = false, fresh: [Letter] = []
        for l in list where !l.mine && FriendInteractions.isNote(l.text) {
            if let i = notes.firstIndex(where: { $0.at == l.at && $0.id == l.who }) {
                if notes[i].read { sayRead(l) } else if l.seen { notes[i].read = true; changed = true }
            } else if !l.seen { fresh.append(l) }
            else { notes.append((l.at, l.name, FriendInteractions.noteText(l.text), true, l.who)); changed = true }
        }
        // Only the last twenty stay: one pushed out by newer ones is not new.
        if inbox.count >= FriendInteractions.inboxSize, let oldest = inbox.first?.at { fresh.removeAll { $0.at < oldest } }
        if changed { keep(notes.sorted { $0.at < $1.at }) }
        if let call = list.last(where: { !$0.mine && !$0.seen && $0.at > lastCall && !FriendInteractions.isNote($0.text) }) { fresh.append(call) }
        for l in fresh { receivePoke(Poke(from: l.who, name: l.name, message: l.text, at: l.at, missed: true, room: l.room, letter: l.id)) }
        if fresh.count > 1 { keep(inbox.sorted { $0.at < $1.at }) }
        if let waiting = waitingPoke, !waiting.letter.isEmpty, list.contains(where: { $0.id == waiting.letter && $0.seen }), !shownCalls.contains(where: { $0.letter.id == waiting.letter }) { clearWaitingPoke() }
    }

    /// 쪽지 남기기: written by hand, up to the room's 20 characters with noteMark.
    @objc private func leaveNote(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let mate = members.first(where: { $0.id == id }) else { return }
        writeNote(to: mate)
    }
    private func writeNote(to mate: Member) {
        let text = Room.cleanName(ask("\(mate.name)에게 남길 쪽지를 적어 주세요. (\(FriendInteractions.noteLength)자까지)\n친구 책상에 포스트잇으로 보여요.", title: "쪽지 남기기", value: "", maxLength: FriendInteractions.noteLength), max: FriendInteractions.noteLength)
        if !text.isEmpty { pokeMember(mate, FriendInteractions.noteMark + text, typed: true) }
    }

    /// 부르기: a call to a friend who isn't here, written by hand; it peeks up on their screen as it is.
    @objc private func callMember(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let mate = members.first(where: { $0.id == id }) else { return }
        writeCall(to: mate)
    }
    private func writeCall(to mate: Member) {
        let text = Room.cleanName(ask("\(mate.name)에게 보낼 말을 적어 주세요. (\(FriendInteractions.callLength)자까지)\n친구 화면 아래에 빼꼼 나타나요.", title: "부르기", value: "", maxLength: FriendInteractions.callLength), max: FriendInteractions.callLength)
        if !text.isEmpty { pokeMember(mate, text, typed: true) }
    }

    /// 내 옆에 앉아 !: the friend takes the empty desk nearest mine, or I pick whose desk to give up.
    private func acceptSeat(_ poke: Poke) {
        guard let friend = members.first(where: { $0.id == poke.from }) else { return }
        let now = classroomNow
        if now.cells.contains(friend.id) { news = friend.name + " · 이미 옆자리예요"; newsUntil = Date().addingTimeInterval(5); return }
        // A friend who has left the room leaves their desk free.
        var cell = Classroom.nearest(now.layout, now.cells.map { $0 == Classroom.me || findMember($0) != nil ? $0 : "" })
        if cell < 0 {
            invitePromptOpen = true
            defer { invitePromptOpen = false }
            let taken = now.cells.indices.filter { findMember(now.cells[$0]) != nil }
            let alert = PixelAlert()
            alert.messageText = "\(friend.name) · 누구 자리에 앉힐까요?"
            alert.informativeText = "그 자리에 있던 친구는 자리에서 빠져요."
            for i in taken { alert.addButton(withTitle: "\(findMember(now.cells[i])?.name ?? "") 대신") }
            alert.addButton(withTitle: "취소")
            NSApp.activate(ignoringOtherApps: true)
            let pick = alert.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            guard pick >= 0 && pick < taken.count else { return }
            cell = taken[pick]
        }
        placeSeat(cell, friend.id)
        news = Room.withSubjectMarker(friend.name) + " 옆자리에 앉았어요"; newsUntil = Date().addingTimeInterval(AppController.newsSeconds)
    }

    private func sendThanks() {
        guard let poke = thankable, Date() < thankUntil, let friend = members.first(where: { $0.id == poke.from }) else { return }
        thankable = nil
        if news.hasPrefix("눌러서 ") { newsUntil = Date() }
        pokeMember(friend, FriendInteractions.thanks)
    }
    @objc private func chooseRoom(_ sender: NSMenuItem) { if let id = sender.representedObject as? String { safely("방 선택") { try room?.select(id);profileDirty=deviceSync != nil;profileEdit += 1;syncNow() } } }

    /// `chosen`: the friend menu's own message; otherwise the usual one for what they're doing.
    private func pokeMember(_ mate: Member, _ chosen: String? = nil, typed: Bool = false) {
        guard let room else { return }
        // Something written by hand is never thrown away for coming too soon after the last call.
        guard typed || Date().timeIntervalSince(lastPokes[mate.id] ?? .distantPast) >= AppController.pokeCooldown else { news = mate.name + " · 방금 불렀어요"; newsUntil = Date().addingTimeInterval(3); return }
        lastPokes[mate.id] = Date()
        let here = Room.isHere(mate, Room.latest(members))
        let message = chosen ?? interactions.message(mate, here: here, current: Updater.current, me: nickname)
        let sent: [String: Any] = ["from": myId, "name": nickname, "look": pet.look.girl ? "girl" : "boy", "style": pet.look.code, "message": message, "at": Room.serverTime]
        if FriendInteractions.isNote(message) && FriendInteractions.keepsNotes(mate.version) { room.leaveNote(mate.id, sent) } else { room.poke(mate.id, sent) }
        room.log(to: mate.id, Room.logLine(from: myId, name: nickname, to: mate.id, toName: mate.name, message: message, typed: typed, at: Room.serverTime))
        // The pet room's homework: a word to a friend today.
        safely("펫 저장") { if try AnimalShop.mark(AnimalShop.said) { profileDirty = deviceSync != nil; profileEdit += 1; animalRoom?.reload() } }
        pet.goVisit(mate.name, message: !here ? message + "\n" + Room.offPokeHint : FriendInteractions.isSeatInvite(message) ? message + "\n받아 줬는지는 알 수 없어요" : message,
                    seat: pet.cellOf(mate.id),
                    retort: !here || mate.state != "studying" ? "" : FriendInteractions.isWhatStudy(message) ? FriendInteractions.answer(mate.subject, mate.shownMinutes) : FriendInteractions.isBorrow(message) ? FriendInteractions.handOver
                        : state != .studying ? FriendInteractions.retort(message, couple: FriendInteractions.isCouple(nickname, mate.name)) : "",
                    thrown: FriendInteractions.throwsNote(message))
    }

    /// What my pet says back when someone who isn't studying comes to cheer me on.
    private func retort(to poke: Poke) -> String {
        guard state == .studying, !poke.missed, let sender = members.first(where: { $0.id == poke.from }) else { return "" }
        // The minutes the room shows for me, which is what the friend asking sees too.
        if FriendInteractions.isBorrow(poke.message) { return FriendInteractions.handOver }
        if FriendInteractions.isWhatStudy(poke.message) { return FriendInteractions.answer(subject, members.first(where: { $0.id == myId })?.shownMinutes ?? Int(elapsed / 60)) }
        return Room.isHere(sender, Room.latest(members)) && sender.state == "studying" ? "" : FriendInteractions.retort(poke.message, couple: FriendInteractions.isCouple(nickname, sender.name))
    }

    /// The friend visits my desk if it's on screen and the menu bar face's red dot blinks; with the desk
    /// closed or minimized the friend peeks up at the screen's corner instead of bringing it up. Clicking
    /// the face or the peek answers. For an hour after "1시간 동안 알림 끄기" on the peek, nothing pops up
    /// (I may be sharing my screen): only the red dot, and a visit to a desk already on screen.
    private func receivePoke(_ poke: Poke) {
        if quitting || !Delivery.accept(poke) { return }
        if !poke.letter.isEmpty { remember(poke) }
        if poke.message == FriendInteractions.updateNotice { updater.check() }
        let side = pet.cellOf(poke.from) // their desk, -1 when they aren't at one
        // The caller as they look in the room, hat and all; a name-only entry (never published) has no look of its own.
        let friendLook = members.first(where: { $0.id == poke.from && !$0.style.isEmpty })?.look ?? poke.look
        let muted = Date() < quietUntil
        let hushed = muted && !pet.isVisible && !pet.minimized // a visit would bring the desk up on screen
        // A reaction to a note I wrote: a line over my desk and sparkles on theirs, no visit, nothing to thank.
        if FriendInteractions.isReaction(poke.message) {
            pet.showFeedback("\(poke.name) : 내 쪽지에 \(FriendInteractions.reaction(poke.message))")
            if side >= 0 { pet.celebrate(side) }
            return
        }
        // A note goes in the inbox and waits over my desk as 쪽지가 왔어요 ! until clicked open; it isn't a call to study.
        if FriendInteractions.isNote(poke.message) {
            var notes = inbox
            let received: FriendInteractions.Received = (poke.at, Room.cleanName(poke.name), Room.cleanName(FriendInteractions.noteText(poke.message), max: 20), false, Room.cleanName(poke.from, max: 64))
            // The same poke can come twice on a reconnect.
            if !notes.contains(where: { $0.at == received.at && $0.from == received.from && $0.text == received.text }) { notes.append(received); keep(notes) }
            if !hushed { pet.visit(friendLook, text: FriendInteractions.noteArrived, seat: side, thrown: FriendInteractions.throwsNote(poke.message)) }
            // A minimized desk shows no visit: the friend peeks up instead, and a click brings the desk back.
            if pet.minimized && !muted && !poke.missed { peek.peek(friendLook, text: "\(poke.name) : \(FriendInteractions.noteArrived)", delay: 0) }
            return
        }
        let text = "\(poke.name) : \(poke.message)"
        let late = poke.missed ? "\n" + Room.missedNote(poke.at, now: Date()) : "" // a call that waited for me says when it came
        var arrived: (() -> Void)?
        if FriendInteractions.isTreat(poke.message) && state != .off { arrived = { [weak self] in self?.pet.drink = FriendInteractions.treatDrink(poke.message); self?.publish() } }
        // Minimized it only hands over a treat; closed, the peek below calls me.
        if pet.isVisible || pet.minimized { pet.visit(friendLook, text: text + late, seat: side, arrived: arrived, retort: retort(to: poke), food: Delivery.food(poke.delivery)) }
        if FriendInteractions.thankable(poke.message) {
            // Clicking the visitor, or the bubble left over my desk for ten seconds after, says thank you.
            thankable = poke; thankUntil = Date().addingTimeInterval(16)
            if state != .off { news = "눌러서 " + poke.name + "에게 고마워 !"; newsUntil = thankUntil }
        }
        // An invitation to sit together waits for one click on the menu bar face, even mid-study.
        guard state != .studying || FriendInteractions.isSeatInvite(poke.message) else { return }
        waitingPoke = poke
        statusItem.button?.toolTip = text + " · 눌러서 답하기"
        blink?.invalidate()
        blinks = 0
        let timer = Timer(timeInterval: 0.5, target: self, selector: #selector(blinkFace), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        blink = timer
        statusItem.button?.image = Sprites.face(pet.look, dot: true, studying: studyingCount)
        // The dot is easy to miss; the friend peeks up from the corner for a few seconds.
        if !muted && !pet.isVisible { peek.peek(friendLook, text: text + late, delay: 0) }
    }

    @objc private func blinkFace() {
        blinks += 1
        statusItem.button?.image = Sprites.face(pet.look, dot: blinks % 2 == 0, studying: studyingCount)
    }

    private func clearWaitingPoke() {
        guard waitingPoke != nil else { return }
        waitingPoke = nil
        peek.dismiss()
        blink?.invalidate()
        blink = nil
        statusItem.button?.image = Sprites.face(pet.look, studying: studyingCount)
        statusItem.button?.toolTip = faceTip
    }

    /// While a call waits, a click answers it; otherwise, and on a right-click, the menu opens.
    @objc private func statusClicked() {
        if pet.minimized && NSApp.currentEvent?.type != .rightMouseUp { restoreView(); return }
        if waitingPoke != nil && NSApp.currentEvent?.type != .rightMouseUp { answerPoke(); return }
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func answerPoke() {
        guard let poke = waitingPoke, !quitting, !invitePromptOpen else { return }
        clearWaitingPoke()
        sayRead(letters.first { $0.id == poke.letter })
        if poke.message == FriendInteractions.updateNotice { DispatchQueue.main.async { [weak self] in self?.showSettings() }; return }
        if FriendInteractions.isSeatInvite(poke.message) { DispatchQueue.main.async { [weak self] in self?.acceptSeat(poke) }; return }
        invitePromptOpen = true
        // After the menu has closed: a modal alert inside its tracking loop misbehaves.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            defer { self.invitePromptOpen = false }
            if self.quitting { return }
            let friend = self.members.first(where: { $0.id == poke.from })
            let alert = PixelAlert()
            alert.messageText = "\(poke.name) : \(poke.message)" + (poke.missed ? "\n" + Room.missedNote(poke.at, now: Date()) : "")
            for title in ["답장하기", "공부 시작", FriendInteractions.playMore] { alert.addButton(withTitle: title) }
            alert.buttons[0].keyEquivalent = ""
            alert.buttons[1].keyEquivalent = "\r"
            NSApp.activate(ignoringOtherApps: true)
            switch alert.runModal() {
            case .alertFirstButtonReturn: // a written answer arrives as a note, kept in their inbox, not as another call (user, 2026-11-19)
                if let friend { self.writeNote(to: friend) } else { self.news = poke.name + " · 지금 방에 없어서 답장할 수 없어요"; self.newsUntil = Date().addingTimeInterval(5) }
            case .alertSecondButtonReturn:
                if self.state != .off { self.stop() }
                if self.state == .off { self.showPlanner() }
            case .alertThirdButtonReturn:
                if let friend { self.pokeMember(friend, FriendInteractions.playMore, typed: true) }
            default: break
            }
        }
    }

    // ---- Menu ---------------------------------------------------------------------

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let toggleItem = item(pet.minimized ? "다시 보이기" : elsewhere ? "이 기기에서 이어하기" : state == .studying ? "일시정지" : state == .paused ? "다시 시작" : "공부 시작", #selector(toggle))
        toggleItem.keyEquivalent = "s"
        toggleItem.keyEquivalentModifierMask = [.control, .option]
        let focusItem = item("집중 모드", #selector(toggleFocus)); focusItem.state = pet.focus ? .on : .off
        focusItem.keyEquivalent = "f"; focusItem.keyEquivalentModifierMask = [.control, .option]
        // 2026-12-19 (user: so much in here that nothing is easy to find): above the first line what acts at once, then the places to go,
        // grouped by what I want to do, then settings. 꾸미기 has the names and the order of the dressing room's own tabs. Windows: the same order.
        menu.addItem(focusItem)
        menu.addItem(toggleItem)
        let changeItem = item("공부 과목 변경…", #selector(changeSubject))
        changeItem.isEnabled = state != .off && !quitting
        menu.addItem(changeItem)
        let stopItem = item("그만하기", #selector(stop))
        stopItem.keyEquivalent = "x"
        stopItem.keyEquivalentModifierMask = [.control, .option]
        stopItem.isEnabled = state != .off
        menu.addItem(stopItem)
        menu.addItem(item(Settings.get("background") == "hidden" ? "배경 보이기" : "배경 숨기기", #selector(toggleBackground)))
        menu.addItem(.separator())
        menu.addItem(item("전체 메뉴…", #selector(openWholeMenu)))
        func group(_ title: String, _ items: [NSMenuItem]) {
            let sub = NSMenu(); items.forEach(sub.addItem)
            let entry = NSMenuItem(title: title, action: nil, keyEquivalent: ""); entry.submenu = sub; menu.addItem(entry)
        }

        let share = NSMenu()
        if Settings.get("pending") == "1" {
            share.addItem(NSMenuItem(title: "방장의 승인을 기다리는 중…", action: nil, keyEquivalent: ""))
            share.addItem(item("가입 요청 취소", #selector(leaveRoom)))
        } else if let room {
            var status = room.error.isEmpty ? "등록 \(room.boardMembers.count)명 · 공부 중 \(room.boardMembers.filter { Room.isHere($0, Room.latest(members)) }.count)명" : "연결 안 됨: " + room.error
            if status.count > 60 { status = String(status.prefix(60)) + "…" }
            share.addItem(NSMenuItem(title: status, action: nil, keyEquivalent: ""))
            if !requests.isEmpty { share.addItem(ClosureMenuItem("가입 요청 \(requests.count)건 보기") { [weak self] in self?.later = []; self?.showNextRequest() }) }
            let calls = NSMenu()
            for friend in members.filter({ $0.id != myId }).sorted(by: { $0.name < $1.name }) {
                let actions = NSMenu(); addFriendActions(actions, friend, Self.chatFirst(friendActions(friend)))
                let call = NSMenuItem(title: "\(friend.name) (\(Self.friendStatus(friend)))", action: nil, keyEquivalent: ""); call.submenu = actions; calls.addItem(call)
            }
            let callItem = NSMenuItem(title: "친구 부르기", action: nil, keyEquivalent: ""); callItem.submenu = calls; share.addItem(callItem)
            share.addItem(item("교실 배치…", #selector(showClassroom)))
            let views = NSMenu()
            for choice in room.choices {
                let view = item(choice.name, #selector(chooseRoom(_:)))
                view.representedObject = choice.id; view.state = choice.id == room.selected ? .on : .off
                views.addItem(view)
            }
            if views.items.count > 1 { let viewItem = NSMenuItem(title: "칠판 방 선택", action: nil, keyEquivalent: ""); viewItem.submenu = views; share.addItem(viewItem) }
            share.addItem(.separator())
            if !room.owned.isEmpty { share.addItem(item("방 관리…", #selector(showManager))) }
            share.addItem(item("초대 코드 복사", #selector(copyInvite)))
            share.addItem(item("방 나가기", #selector(askLeave)))
        } else {
            share.addItem(item("초대 코드 넣기…", #selector(joinRoom)))
        }
        let shareItem = NSMenuItem(title: "친구와 공부하기", action: nil, keyEquivalent: "")
        shareItem.submenu = share
        menu.addItem(shareItem)

        func look(_ title: String, _ tab: String) -> NSMenuItem { let entry = item(title, #selector(openLookTab(_:))); entry.representedObject = tab; return entry }
        group("꾸미기", [look("테마", "sets"), look("캐릭터", "character"), look("책상", "desk"), look("교실", "classroom"), look("옷장", "closet"), item("펫 방", #selector(openPetHome)), .separator(),
                     item(pet.laptop ? "책상에 책 놓기" : "책상에 노트북 놓기", #selector(toggleLaptop))])
        group("놀이·상점", [item("친구와 1대1", #selector(openDuel(_:))), item("혼자 놀기 (별 벌기)", #selector(openPlay)), item("상점 (별 쓰기)", #selector(starShop)), item("별 통장", #selector(starLedger))])
        let notes = inbox, unread = notes.filter { !$0.read }.count
        let notesItem = item(unread > 0 ? "받은 쪽지 (\(unread)장 안 읽음)" : "받은 쪽지", #selector(showInbox))
        group("기록", [item("공부 기록", #selector(showStats)), notesItem, item("받은 선물", #selector(showReceived)), item("사진 찍기", #selector(openPhoto))])
        menu.addItem(.separator())
        let remaining = Int(ceil(quietUntil.timeIntervalSinceNow / 60))
        let quietItem = item(remaining > 0 ? "알림 끄는 중 · \(remaining)분 남음 (해제)" : "1시간 동안 알림 끄기", #selector(toggleQuiet))
        quietItem.state = remaining > 0 ? .on : .off
        let countItem = item("노트북을 덮어도 계속 측정", #selector(toggleCountWhileClosed)); countItem.state = countWhileClosed ? .on : .off
        let login = item("로그인할 때 자동 실행", #selector(toggleLogin)); login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        let minimize = item("책상 최소화", #selector(toggleMinimized))
        minimize.isEnabled = pet.isVisible && !pet.minimized
        group("설정", [quietItem, minimize, .separator(), item("닉네임", #selector(askNickname)), item("크기 조정…", #selector(showSizes)), countItem, login, .separator(), item("계정·기기 연결…", #selector(showDeviceLink)), item("업데이트 확인 및 설치", #selector(showSettings))])
        menu.addItem(item("사용 설명서", #selector(showHelp)))
        // A new version is announced at the top level, never inside 설정.
        if updater.available { menu.addItem(item("새 버전 설치하기", #selector(showSettings))) }
        // No 종료 (user, 2026-11-15): it read as "stop studying"; 그만하기 does that, and the app keeps waiting in the menu bar for calls.
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    /// The time asleep is left out unless asked for: the study either side of it is recorded separately.
    private func afterSleep() {
        let total = Self.continuousSeconds() - Self.awakeSeconds()
        let slept = total - sleepSeen
        sleepSeen = total
        if slept >= 60, let mine = held, mine.till > 0 { held?.till = DeviceSync.now } // the study a duel paused starts again now, not where the lid closed
        guard slept >= 60, !countWhileClosed, state == .studying, deviceSync?.mine != false else { return }
        if deviceSync != nil { if sleptFrom == 0 { sleptFrom = DeviceSync.now - Int64(slept * 1000) }; skipSyncedSleep() }
        else if closeSegment() { openSegment() }
        else { state = .paused; pet.setMood(.dozing); publish(); return }
        if !pet.minimized { pet.showFeedback("화면이 꺼져 있는 동안은 측정되지 않았어요!\n메뉴에서 닫혀 있어도 계속 재게 할 수 있어요!") }
    }

    /// Linked devices share one timer that runs by the clock: the stretch asleep comes out of it as
    /// a pause where it began and a resume now. The network usually returns a little after the lid
    /// opens and another sync may be under way, so every sync tick tries again until it is in.
    private func skipSyncedSleep() {
        guard sleptFrom != 0, let sync = deviceSync, !syncBusy, !quitting else { return }; syncBusy = true
        Task { @MainActor in
            defer { syncBusy = false; runQueuedChange() }
            do {
                try await sync.pull()
                // Someone else's timer, or one started after the sleep, has nothing to take out.
                if sync.mine && !sleepPaused && DeviceSync.str(sync.active,"state") == "studying" && DeviceSync.num(sync.active,"start") < sleptFrom {
                    try await sync.change("pause", fields: ["at": sleptFrom]); sleepPaused = true
                    if self.deviceSync === sync && !quitting { try applySync() } // paused on screen too until the resume is in
                }
                // Still paused by me alone: a resume or stop pressed meanwhile already settled it.
                if sync.mine && sleepPaused && DeviceSync.str(sync.active,"state") == "paused" { try await sync.change("resume") }
                sleptFrom = 0; sleepPaused = false
                if self.deviceSync === sync && !quitting { try applySync(); syncReady = true; publish() }
            } catch { }
        }
    }

    /// A pause or stop of my own before that lands ends the study where the sleep began.
    private func sleepCut(_ action: String) -> [String: Any] {
        guard sleptFrom != 0, !sleepPaused, ["pause", "stop"].contains(action), let sync = deviceSync, sync.mine, DeviceSync.num(sync.active,"start") < sleptFrom else { return [:] }
        let at = sleptFrom; sleptFrom = 0
        return ["at": at]
    }

    private func runQueuedChange() {
        guard let queued = queuedChange else { return }
        queuedChange = nil; syncChange(queued.0, queued.1)
    }

    @objc private func toggleCountWhileClosed() {
        // What's measured so far stays as it was measured.
        let running = segmentStart != nil
        if running && !closeSegment() { state = .paused; pet.setMood(.dozing); publish(); return }
        let on = countWhileClosed
        safely("측정 설정 저장") { try Settings.set("countWhileClosed", on ? "" : "1") }
        if running { openSegment() }
    }

    @objc private func toggleFocus() {
        pet.setFocus(!pet.focus)
        let on = pet.focus
        safely("집중 모드 저장") { try Settings.set("focusMode", on ? "1" : "") }
    }

    @objc private func toggleLaptop() {
        pet.laptop.toggle()
        profileDirty = deviceSync != nil; profileEdit += 1; syncNow()
        let on = pet.laptop
        safely("책상 설정 저장") { try Settings.set("laptop", on ? "1" : "") }
        publish()
    }

    @objc private func toggleBackground() {
        safely("배경 설정 저장") { try Settings.set("background", Settings.get("background") == "hidden" ? "" : "hidden") }
    }

    @objc private func toggleLogin() {
        safely("자동 실행 설정") {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        }
        if SMAppService.mainApp.status == .requiresApproval {
            alert("시스템 설정 → 일반 → 로그인 항목에서 '공부 친구'를 허용해 주세요.")
        }
    }

    /// Once per install, on a real launch: open at login from now on, so a friend's call finds the app in
    /// the menu bar after a restart. Turned off from the menu afterwards, it stays off.
    func turnOnLoginItemOnce() {
        guard Settings.get("autoLaunchDefault").isEmpty else { return }
        try? Settings.set("autoLaunchDefault", "1")
        guard SMAppService.mainApp.status == .notRegistered, (try? SMAppService.mainApp.register()) != nil else { return }
        pet.showFeedback("이제 컴퓨터를 켜면 같이 켜져요 !\n메뉴 → 설정에서 끌 수 있어요")
    }

    @objc private func showDeviceLink() {
        if deviceLink == nil { deviceLink = DeviceLinkWindow(connected:{ [weak self] in self?.connect() }, finishForLink:{ [weak self] in self?.finishForLink() ?? false }) }
        deviceLink?.lost = { [weak self] in self?.loseLink() }
        deviceLink?.toRoomCode = { [weak self] in
            guard let self, let join = Features.find("join") else { return }
            self.openFeature(self.featureShown(join) ? "join" : "friends")
        }
        NSApp.activate(ignoringOtherApps:true); deviceLink?.makeKeyAndOrderFront(nil); deviceLink?.list()
    }

    // ---- The rooms I own (Windows: AppOwner.cs) ----
    // These windows open only on rooms the server says are mine, are asked about again while they stay open, and close
    // with the right to them or with this device's link to the account.
    var ownedRooms: [(id: String, name: String)] { room?.owned ?? [] }
    /// Asks the server now. Nil, said aloud, with nothing of mine or no connection.
    @MainActor private func verified() async -> StudyRooms? {
        guard let current = room, !quitting else { return nil }
        let reached = await current.checkOwned()
        guard room === current, !quitting else { return nil }
        if reached && !current.owned.isEmpty { return current }
        alert(reached ? "관리할 수 있는 방이 없어요." : "인터넷 연결을 확인한 뒤 다시 열어 주세요.")
        return nil
    }
    /// My rooms: people, names, requests, invites.
    @objc func showManager() {
        if let manager, manager.isVisible { NSApp.activate(ignoringOtherApps: true); manager.makeKeyAndOrderFront(nil); return }
        Task { @MainActor in
            guard let mine = await verified() else { return }
            await mine.checkRequests()
            guard room === mine, !mine.owned.isEmpty, manager?.isVisible != true else { return }
            let auth = self.auth
            let window = RoomManagerWindow(mine.door, me: myId, token: { [weak self] in
                guard let self else { throw RoomError("연결이 종료됐어요.") }; return try await self.roomToken(auth)
            })
            window.openLog = { [weak self] id in self?.showRoomLog(id) }
            window.waiting = { [weak self] id in self?.requests.filter { $0.room == id }.count ?? 0 }
            window.roomsChanged = { [weak mine] in Task { @MainActor in await mine?.checkOwned() } }
            window.openRequests = { [weak self] id in
                guard let self else { return }
                for r in self.requests where r.room == id { self.later.remove(r.uid) }
                self.showNextRequest(id); self.card?.orderFrontRegardless()
            }
            manager = window; NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil); window.reload(); watchOwner()
        }
    }
    /// One room's messages; with several rooms and none named, the window asks which.
    func showRoomLog(_ id: String = "") {
        Task { @MainActor in
            guard let mine = await verified() else { return }
            let wanted = id.isEmpty && mine.owned.count == 1 ? mine.owned[0].id : id
            if roomLog?.isVisible != true {
                let auth = self.auth, door = mine.door
                roomLog = RoomLogWindow(me: myId) { [weak self] id in
                    guard let self else { throw RoomError("연결이 종료됐어요.") }
                    return try await Room.loadLog(door, id, token: try await self.roomToken(auth))
                }
            }
            NSApp.activate(ignoringOtherApps: true); roomLog?.makeKeyAndOrderFront(nil); roomLog?.allow(mine.owned, wanted); watchOwner()
        }
    }
    private func watchOwner() {
        guard ownerCheck == nil else { return }
        let check = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.checkOwner() }
        RunLoop.main.add(check, forMode: .common); ownerCheck = check
    }
    private func checkOwner() {
        guard manager?.isVisible == true || roomLog?.isVisible == true else { ownerCheck?.invalidate(); ownerCheck = nil; return }
        guard let current = room else { closeOwnerWindows(); return }
        Task { @MainActor in
            let reached = await current.checkOwned()
            guard room === current, !quitting else { return }
            if reached { ownerChanged() }
            else { if manager?.isVisible == true { manager?.lock() }; if roomLog?.isVisible == true { roomLog?.lock() } }
        }
    }
    private func ownerChanged() {
        wholeMenu?.refresh() // the owner's rows come and go at once
        if ownedRooms.isEmpty { closeOwnerWindows(); return }
        if roomLog?.isVisible == true { roomLog?.allow(ownedRooms) }
        if manager?.isVisible == true { manager?.allow(ownedRooms) }
    }
    private func closeOwnerWindows() {
        ownerCheck?.invalidate(); ownerCheck = nil
        manager?.close(); manager = nil
        roomLog?.close(); roomLog = nil
    }
    private func putCardAway() { card?.orderOut(nil); card = nil; cardFor = nil }
    /// The owner's card for the next request that hasn't been put off.
    private func showNextRequest(_ first: String = "") {
        let waiting = requests.filter { !later.contains($0.uid) }
        guard card == nil, let next = waiting.first(where: { $0.room == first }) ?? waiting.first, let current = room else { return }
        let several = ownedRooms.count > 1 ? ownedRooms.first { $0.id == next.room }?.name ?? "" : ""
        let shown = RequestCard(next, room: several, near: pet.frame); cardFor = next; card = shown
        shown.decided = { [weak self, weak current] answer in
            guard let self, let current, self.room === current else { return true }
            do {
                if let answer { if !(try await current.decide(next, approve: answer)) { self.pet.showFeedback("다른 기기에서 이미 처리한 요청이에요") } }
                else { self.later.insert(next.uid) }
            } catch { self.alert("처리하지 못했어요. 다시 시도해 주세요.\n\n" + describe(error)); return false }
            if answer != nil { self.requests.removeAll { $0.uid == next.uid && $0.room == next.room }; if self.manager?.isVisible == true { self.manager?.reload() } }
            self.putCardAway()
            DispatchQueue.main.async { self.showNextRequest() }
            return true
        }
        shown.orderFrontRegardless()
    }
    /// Unlinked, here or from another of my devices: the account's rooms and timer go, the records made so far stay on this Mac.
    private func loseLink() {
        closeOwnerWindows(); wholeMenu?.refresh()
        if state != .off { state = .off; farewell = ""; pet.standUpAndLeave() }
        subject = ""; myId = ""; AnimalShop.unlimited = false
        safely("기기 연결 해제") {
            try Settings.setMany(("linkedUid", ""), ("cloudSync", ""), ("room", ""), ("seat", ""), ("seatmate", ""), ("seatmateRight", ""), ("classroom", emptyClassroom), ("viewRoom", ""), ("pending", ""))
        }
        connect()
        alert("이 기기의 계정 연결이 풀렸어요.\n지금까지의 공부 기록은 이 기기에 남아 있어요.\n다시 쓰려면 설정 → 계정·기기 연결에서 새 코드로 연결해 주세요.")
    }
    private func finishForLink() -> Bool {
        if deviceSync != nil || state == .off { return true }
        let prompt = PixelAlert()
        prompt.messageText = "공부를 마친 뒤 연결할 수 있어요. 지금 공부를 마치겠습니까?"
        prompt.addButton(withTitle: "공부 마치고 연결"); prompt.addButton(withTitle: "취소")
        guard prompt.runModal() == .alertFirstButtonReturn else { return false }
        stop(); return state == .off
    }
    private func localAward(_ box: GiftBox) throws {
        let award = box.playAward
        guard ["grant400","notice"].contains(award), Settings.get("cloudSync") != "1" else { return }
        let patch = try PlayRecovery.patch(SocialProfile.capture(), myId, award, 0, 0, [])
        if !patch.isEmpty { try SocialProfile.apply(patch); animalRoom?.reload() }
        try awardNotice(award)
    }
    private func awardNotice(_ award: String) throws {
        let key = PlayRecovery.key(myId, award)
        guard !key.isEmpty, Settings.get("playReceipt") == key, Settings.get("playNotice") != key else { return }
        try Settings.set("playNotice", key)
        let note = PixelAlert(); note.messageText = award == "reset2000" ? "별과 구매품 조정 안내" : "크리스마스 선물"
        note.informativeText = PlayRecovery.message(award); note.runModal()
    }

    private func syncNow() {
        guard let current = deviceSync, !syncBusy, !quitting else { return }; syncBusy = true
        Task { @MainActor in
            defer { syncBusy = false; runQueuedChange(); settleDuelPause() } // a duel that began or ended meanwhile was waiting for this
            do {
                try await current.pull()
                guard self.deviceSync === current, current.account == myId, !quitting else { return }
                let remote = DeviceSync.obj(current.data, "profile")
                let receipt = DeviceSync.str(remote, "playReceipt")
                if !receipt.isEmpty && receipt != Settings.get("playReceipt") { profileDirty = false }
                if current.account == (await auth?.uid),!DeviceSync.obj(current.data,"profile").isEmpty {var local=SocialProfile.capture();local["invite"]=Settings.get("room");let missing=SocialProfile.missing(DeviceSync.obj(current.data,"profile"),local);if !missing.isEmpty {try await current.change("profile",fields:["profile":missing])}}
                let award = room?.gifts?.playAward ?? "", key = PlayRecovery.key(myId, award)
                if profileDirty {
                    let edit = profileEdit
                    var profile: [String:Any] = ["name":nickname,"style":pet.look.code,"extra":pet.look.extra,"customization":(pet.look.customization ?? Customization.legacy(pet.look)).data(),"desk":pet.drink.rawValue + (pet.laptop ? 10 : 0),"invite":Settings.get("room")]
                    profile.merge(SocialProfile.capture()) {_,value in value}
                    try await current.change("profile",fields:["profile":profile])
                    if profileEdit == edit { profileDirty = false }
                }
                if !profileDirty, self.deviceSync === current, !quitting, let box = room?.gifts, box.ready, !key.isEmpty, receipt != key {
                    let keys = Dictionary(uniqueKeysWithValues: box.receivedKeys.map { ($0, true) })
                    try await current.change("play1213", fields:["id":DeviceSync.hash(key), "account":myId,
                        "award":award, "spent":GiftBox.spent, "received":keys])
                    guard self.deviceSync === current && !quitting else { return }
                    profileDirty = false
                }
                if self.deviceSync === current && !quitting {
                    try applySync(); syncReady = true
                    if !key.isEmpty && Settings.get("playNotice") != key {
                        updateProps(); room?.gifts?.shareOwned(); try awardNotice(award)
                    }
                    publish()
                }
            }
            catch {
                // Refused: this Mac may have been unlinked on another of my devices.
                if (error as? RoomError)?.refused == true, let linked = try? await current.stillLinked(), !linked, deviceSync === current { loseLink(); return }
                feedback = describe(error); feedbackUntil = Date().addingTimeInterval(8)
            }
        }
    }
    private func syncChange(_ action: String, _ picked: String = "", correction: [String:Any]? = nil) {
        guard let sync = deviceSync, !changing else { return }
        // A press during the background sync waits for it instead of being lost.
        if syncBusy { queuedChange = (action, picked); return }
        syncBusy = true; changing = true
        Task { @MainActor in
            defer { syncBusy = false; changing = false }
            do {
                try await sync.change(action, subject: picked, fields: correction ?? sleepCut(action))
                guard self.deviceSync === sync && !quitting else { return }
                try applySync(); syncReady = true
                // As without linked devices: the bookmark goes in and the drink changes. It travels with my profile.
                if action == "start" || action == "subject" { if action == "subject" { pet.subjectChanged() }; newDrink(); profileDirty = true; profileEdit += 1 }
                publish()
            }
            catch { alert(error.localizedDescription) }
        }
    }
    private func syncDelete(_ subject: String, all: Bool) {
        guard let sync = deviceSync, !syncBusy else { return }; syncBusy = true
        Task { @MainActor in defer { syncBusy = false }; do { try await sync.change(all ? "delete" : "hide",subject:subject); if self.deviceSync === sync && !quitting { try applySync(); syncReady = true; publish() } } catch { alert(error.localizedDescription) } }
    }
    private func applySync() throws {
        guard let sync = deviceSync else { return }; try sync.mirror()
        let active = sync.active, profile = DeviceSync.obj(sync.data,"profile")
        if !profileDirty && !DeviceSync.str(profile,"name").isEmpty { try Settings.set("name",DeviceSync.str(profile,"name")) }
        if !profileDirty && !DeviceSync.str(profile,"style").isEmpty { let next=Look.parse(DeviceSync.str(profile,"style"),girl:false).withExtras(DeviceSync.str(profile,"extra"));pet.look=next.withCustomization(Customization.parse(profile["customization"],next)) }
        if !profileDirty {try SocialProfile.apply(profile);loadAnimal() /* the pet, what it owns and wears come with the profile */;if let shared=Invite.parse(DeviceSync.str(profile,"invite")),shared.database == sync.database {try Settings.set("room",shared.code)};if let restored=Invite.parse(Settings.get("room")) ?? Invite.parse(sync.defaultRoomCode) {connectRoomView(restored)};if let id=profile["viewRoom"] as? String,let room,room.choices.contains(where:{$0.id == id}),room.selected != id {try room.select(id)}}
        if !profileDirty { let desk = Int(DeviceSync.num(profile,"desk")); pet.laptop = desk >= 10; pet.drink = Sprites.Drink(rawValue:desk%10) ?? .none }
        let next: State = active.isEmpty ? .off : DeviceSync.str(active,"state") == "paused" ? .paused : .studying
        let changed = state != next; let started = changed && state == .off && syncReady; state = next // not the first pull: already studying when the app opened
        if elsewhere { publishedKey = Data(); room?.forget() }
        subject = DeviceSync.str(active,"subject"); segmentStart = nil; banked = 0
        if state != .off {
            startHeartbeat()
            let mood: PetWindow.Mood = state == .studying ? .studying : .dozing
            if elsewhere { if pet.isVisible && pet.seated { pet.standUpAndLeave() } } // packs up and stays away, no popping back up
            else if changed || !pet.isVisible && !pet.minimized { pet.appear(mood, arrive: started) }
            else { pet.setMood(mood) }
        }
        else if changed { pet.standUpAndLeave() }
        pet.redraw()
        if openHere && !changing { openHere = false; takeOver() }
    }

    @objc private func showSizes() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindow(updater: updater, apply: { [weak self] in self?.installUpdate() }, login: { [weak self] in self?.toggleLogin() }, resize: { [weak self] in self?.pet.setDisplaySize($0) })
        }
        if pet.isVisible { settingsWindow?.showPreview(nil) }
        else {
            let sample = PetWindow()
            sample.board = pet.board
            sample.myName = pet.myName
            sample.newsText = { "말풍선 미리보기" }
            settingsWindow?.showPreview(sample)
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func showSettings() {
        guard !updater.installing else { return }
        Task { @MainActor in
            updater.check()
            while updater.checking { try? await Task.sleep(nanoseconds: 50_000_000) }
            if updater.available && updater.checkSucceeded { installUpdate() }
            else { feedback = updater.checkSucceeded ? "지금이 최신버전이에요!" : updater.status; feedbackUntil = Date().addingTimeInterval(8); pet.showFeedback(feedback) }
        }
    }

    private func showUpdateNotice(_ tag: String) {
        updateNotifications.show(tag)
        statusItem.button?.toolTip = "공부 친구 · 새 버전 \(tag) · 업데이트 확인"
    }

    @objc private func changeSubject() { showPlanner() }

    private func installUpdate() {
        Task { @MainActor in
            do {
                let prepared = try await updater.prepare()
                let previous = state
                guard closeSegment() else { state = .paused; pet.setMood(.dozing); updater.finish("공부 기록을 먼저 저장해야 해요."); return }
                do {
                    let saved = UpdateSession(state: previous == .studying ? "studying" : "paused", subject: subject, seconds: banked)
                    try Settings.set("updateResume", previous == .off ? "" : saved.encode())
                    try Updater.launch(prepared)
                    carryOver = true
                    NSApp.terminate(nil)
                } catch {
                    try? Settings.set("updateResume", "")
                    if previous == .studying { resume() }
                    throw error
                }
            } catch { updater.finish(error.localizedDescription) }
        }
    }

    private func restoreUpdateState() {
        if Settings.get("cloudSync") == "1" { try? Settings.set("updateResume",""); return }
        let raw = Settings.get("updateResume")
        guard !raw.isEmpty else { return }
        safely("업데이트 상태 복구") {
            try Settings.set("updateResume", "")
            guard let saved = UpdateSession.parse(raw) else { return }
            subject = saved.subject
            banked = saved.seconds
            state = saved.state == "studying" ? .studying : .paused
            if state == .studying { openSegment() }
            startHeartbeat()
            companyAt = Date().addingTimeInterval(AppController.companyEvery)
            pet.appear(state == .studying ? .studying : .dozing)
        }
    }

    @objc private func showHelp() {
        if help == nil { help = HelpWindow { [weak self] in self?.openFeature($0) } }
        NSApp.activate(ignoringOtherApps: true)
        help?.makeKeyAndOrderFront(nil)
    }

    @objc private func showStats() {
        if let stats, stats.isVisible {
            NSApp.activate(ignoringOtherApps: true)
            stats.makeKeyAndOrderFront(nil)
            return
        }
        var segments: [Segment] = []
        safely("기록 읽기") { segments = try Records.load() }
        if let start = segmentStart { segments.append(Segment(start: start, end: segmentEnd(start), subject: subject)) }
        let window = StatsWindow(segments: segments, closed: { (try? Records.load()) ?? [] }, edit: { [weak self] segment, end in self?.editRecord(segment, end: end) })
        window.follow { [weak self] in
            var latest = (try? Records.load()) ?? []
            if let self, let start = self.segmentStart { latest.append(Segment(start: start, end: self.segmentEnd(start), subject: self.subject)) }
            return latest
        }
        stats = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// From the record book: a finished stretch ends earlier (`end`) or goes. A linked account changes
    /// the cloud, which every device then mirrors; the file alone would be overwritten within seconds.
    private func editRecord(_ segment: Segment, end: Date?) {
        guard let sync = deviceSync else { safely("기록 고치기") { try Records.edit(segment, end: end) }; return }
        let key = sync.keyOf(segment)
        guard !key.isEmpty else { alert("그 기록을 찾지 못했어요. 기록 창을 다시 열어 주세요."); return }
        var fields: [String: Any] = ["segment": key]
        if let end { fields["end"] = Int64((end.timeIntervalSince1970 * 1000).rounded()) }
        Task { @MainActor in
            do { try await sync.change(end == nil ? "drop" : "trim", fields: fields); if self.deviceSync === sync && !self.quitting { try self.applySync() } }
            catch { self.alert("기록을 고치지 못했어요.\n" + error.localizedDescription) }
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    /// On quitting (from the menu, or when the Mac logs out or shuts down).
    func prepareQuit() -> Bool { closeSegment() }

    func beginFarewell() -> Bool {
        // Quitting, logging out or shutting down ends a shared timer this Mac runs, instead of
        // leaving it to run on by the clock with nobody at it. Kept on this Mac first, so it holds offline.
        endingSession = !carryOver && state != .off && deviceSync?.mine == true
        if endingSession, let sync = deviceSync { let cut = sleepCut("stop"); Task { @MainActor in try? await sync.change("stop", fields: cut) } }
        quitting = true
        updateViewing()
        pet.setUpdateAvailable(false)
        guard state != .off, pet.isVisible || endingSession else { return false }
        state = .off
        farewell = "다녀올게요!"
        publish()
        heartbeat?.invalidate()
        if pet.isVisible { pet.standUpAndLeave() }
        return true
    }

    func shutDown() {
        quitting = true
        updateViewing()
        viewingTimer?.invalidate()
        for (center, observer) in viewingObservers { center.removeObserver(observer) }
        syncCheck?.invalidate(); duels.dispose()
        releaseChannel.stop(); networkMonitor.cancel(); updateCheck?.invalidate()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        closeSegment()
        if state != .off { state = .off; publish() }
        room?.flush()
    }

    private func safely(_ what: String, _ action: () throws -> Void) {
        do {
            try action()
        } catch {
            alert("\(what) 실패: \(error.localizedDescription)")
        }
    }

    private func alert(_ text: String) {
        let alert = PixelAlert()
        alert.messageText = "공부 친구"
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    /// A one-line question; "" when cancelled.
    /// `maxLength`: typing and pasting stop there (2026-12-09: a longer note used to go out cut short), 0 for none.
    /// `aside`: a button for someone who came to the wrong place; what was typed stays here and goes nowhere.
    private func ask(_ prompt: String, title: String, value: String, maxLength: Int = 0, aside: (text: String, go: () -> Void)? = nil) -> String {
        let (alert, field) = Self.askAlert(prompt, title: title, value: value, maxLength: maxLength)
        if let aside { alert.addButton(withTitle: aside.text) }
        NSApp.activate(ignoringOtherApps: true)
        let answer = alert.runModal()
        if let aside, answer == .alertThirdButtonReturn { aside.go() }
        return answer == .alertFirstButtonReturn ? field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }

    /// A one-line question's window; the self-test draws the invite one for the install guide.
    static func askAlert(_ prompt: String, title: String, value: String, maxLength: Int = 0) -> (PixelAlert, NSTextField) {
        let alert = PixelAlert()
        alert.messageText = title
        alert.informativeText = prompt
        let send = alert.addButton(withTitle: title == "쪽지 남기기" ? "보내기" : "확인")
        send.keyEquivalent = "\r"
        alert.addButton(withTitle: "취소")
        let field = PixelField(frame: NSRect(x: 0, y: 0, width: 360, height: 32))
        field.stringValue = value
        if maxLength > 0 { alert.accessoryView = LimitedInput(field, max: maxLength) }
        else { alert.accessoryView = field }
        alert.window.initialFirstResponder = field
        return (alert, field)
    }
}

/// Displays the count above the field and clips text after IME composition.
final class LimitedInput: NSView, NSTextFieldDelegate {
    private let max: Int
    let counter = NSTextField(labelWithString: "")

    init(_ field: NSTextField, max: Int) {
        self.max = max
        super.init(frame: NSRect(x: 0, y: 0, width: field.frame.width, height: field.frame.height + 18))
        counter.frame = NSRect(x: 0, y: field.frame.maxY + 2, width: field.frame.width, height: 16)
        counter.alignment = .right
        counter.font = PixelTheme.font()
        counter.textColor = Sprites.color(0xA75918)
        counter.setAccessibilityLabel("글자 수")
        field.delegate = self
        addSubview(field)
        addSubview(counter)
        updateCount(field)
    }

    required init?(coder: NSCoder) { nil }
    static func clip(_ text: String, _ max: Int) -> String { text.count > max ? String(text.prefix(max)) : text }

    private func updateCount(_ field: NSTextField) {
        let clipped = Self.clip(field.stringValue, max)
        if clipped != field.stringValue { field.stringValue = clipped }
        counter.stringValue = "\(clipped.count)/\(max)"
    }

    func controlTextDidChange(_ note: Notification) {
        guard let field = note.object as? NSTextField, (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
        updateCount(field)
    }
    // A syllable composed past the limit is clipped once it is done.
    func controlTextDidEndEditing(_ note: Notification) { controlTextDidChange(note) }
}

/// ⌃⌥S, ⌃⌥X and ⌃⌥F anywhere, through Carbon's hot keys (no accessibility permission needed).
final class Hotkeys {
    static var pressed: ((UInt32) -> Void)?
    private var refs: [EventHotKeyRef?] = []

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // At the dispatcher, which sees them first whatever window, menu or question is open.
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            Hotkeys.pressed?(id.id)
            return noErr
        }, 1, &spec, nil, nil)
    }

    deinit { for ref in refs { if let ref { UnregisterEventHotKey(ref) } } }

    func register(_ id: UInt32, keyCode: Int) -> Bool {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x53545950, id: id),
                                         GetEventDispatcherTarget(), 0, &ref)
        if status == noErr { refs.append(ref) }
        return status == noErr
    }
}

/// 받은 쪽지: who wrote them in a drop-down, the notes under it, newest first.
final class InboxList: NSView {
    typealias Note = FriendInteractions.Received
    private let notes: [Note]
    private let filter = PixelPopUp(frame: NSRect(x: 0, y: 0, width: 392, height: 32), pullsDown: false)
    private let table = PixelTable(frame: NSRect(x: 0, y: 40, width: 392, height: 222), columns: [("", 380)])
    private let empty = PixelTheme.label("최근 7일 동안 받은 쪽지가 없어요", color: PixelTheme.quiet)
    private var visibleNotes: [Note] = []
    private let senders: [(key: String, name: String)]
    var open: (() -> Void)?
    var selected: Note? { table.selected.map { visibleNotes[$0] } }
    var sender: String? { filter.indexOfSelectedItem > 0 ? senders[filter.indexOfSelectedItem - 1].key : nil }
    private static func key(_ n: Note) -> String { n.id.isEmpty ? "name/" + n.from : "id/" + n.id }
    override var isFlipped: Bool { true }

    init(_ notes: [Note]) {
        self.notes = notes
        senders = Dictionary(grouping: notes, by: Self.key).map { (key: $0.key, name: $0.value.last!.from) }.sorted { $0.name < $1.name }
        super.init(frame: NSRect(x: 0, y: 0, width: 392, height: 262))
        filter.addItem(withTitle: "전체")
        for s in senders { filter.menu?.addItem(NSMenuItem(title: s.name, action: nil, keyEquivalent: "")) } // not addItem(withTitle:), which merges two friends of one name
        filter.setAccessibilityLabel("보낸 사람"); filter.target = self; filter.action = #selector(reloadRows); addSubview(filter)
        table.opened = { [weak self] in self?.open?() }; addSubview(table)
        empty.setFrameOrigin(NSPoint(x: ((392 - empty.frame.width) / 2).rounded(), y: 142)); empty.isHidden = !notes.isEmpty; addSubview(empty)
        reloadRows()
    }
    required init?(coder: NSCoder) { nil }
    @objc private func reloadRows() {
        visibleNotes = notes.reversed().filter { sender == nil || Self.key($0) == sender }
        table.rows = visibleNotes.map { ["\($0.read ? "\u{3000}" : "●") \($0.from)   \($0.text)"] }
        if !visibleNotes.isEmpty { table.table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false) }
    }
}

extension AppController {
    /// What a paid cheer leaves on the friend's desk for an hour, told apart by its message alone (20 letters at most).
    private static let cheers = ["꽃다발을 보냈어요!", "합격 부적을 보냈어요!", "특별 간식 상자를 보냈어요!"]
    private static let feasts = ["붕어빵", "귤", "쿠키", "샌드위치"]
    @objc private func starLedger() { Self.showLedger() }
    static func showLedger() {
        let book = StarBook.window()
        NSApp.activate(ignoringOtherApps: true); NSApp.runModal(for: book); book.orderOut(nil)
    }
    @objc private func starShop() {
        updateProps()
        let shop = StarShopWindow(studying: { [weak self] in self?.state != .off }, used: { [weak self] in self?.pet.showFeedback($0) })
        NSApp.activate(ignoringOtherApps: true); NSApp.runModal(for: shop); shop.orderOut(nil)
        switch shop.next {
        case "": break
        case "treat": paidCheer(NSMenuItem())
        case "dress", "food": showAnimalRoom(shop.next)
        default: openLooks(nil, tab: shop.next)
        }
    }
    /// 기록 ▸ 사진 찍기: the booth with just me (2.2).
    @objc private func openBooth() {
        booth?.close()
        let window = PhotoBooth([me()]); booth = window
        NSApp.activate(ignoringOtherApps: true); window.center(); window.makeKeyAndOrderFront(nil)
    }
    private func me() -> CloseUpPerson {
        CloseUpPerson(name: nickname.isEmpty ? "나" : nickname, look: pet.look, feeling: pet.feeling,
                      pets: [pet.myAnimal, pet.secondAnimal].compactMap { $0 }, scene: pet.windowScene, frame: pet.windowFrame)
    }
    @objc private func friendLooks(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String, let m = members.first(where: { $0.id == id }) { openLooks(m.look) }
    }
    @objc private func paidCheer(_ sender: NSMenuItem) {
        guard Extras.held == 0 else { return }
        guard let room else { PixelAlert.tell("공부방에 들어가면 공부 중인 친구에게 보낼 수 있어요."); return }
        let id = sender.representedObject as? String
        let targets = id == nil ? room.boardMembers.filter { $0.id != myId && $0.state == "studying" && Room.isHere($0, Room.latest(members)) } : members.filter { $0.id == id }
        guard !targets.isEmpty else { PixelAlert.tell("지금 방에서 공부하는 친구가 없어요."); return }
        let choices = id == nil ? Self.feasts : ["꽃다발", "합격 부적", "특별 간식 상자"]
        let total = targets.count * (id == nil ? 10 : 50), stars = AnimalShop.balance(studiedMinutes)
        let bill = "\n\(targets.count)명 · 합계 ★ \(PetText.grouped(total))  (★ \(PetText.grouped(stars)) → ★ \(PetText.grouped(max(0, stars - total))))"
        let pick = PixelAlert.ask(id == nil ? "한턱 쏘기" : "특급 응원 · 1시간", targets.map { $0.name }.joined(separator: ", ") + bill, choices + ["취소"])
        guard choices.indices.contains(pick) else { return }
        guard AnimalShop.balance(studiedMinutes) >= total else { PixelAlert.tell("별이 부족해요."); return }
        let message = id == nil ? choices[pick] + " 한턱 쏠게요!" : Self.cheers[pick]
        let device = Extras.device(), counter = Delivery.next(device,total)
        let paid:[String:Any] = ["kind":(id == nil ? "f":"c")+String(pick+1),"device":device,"total":counter]
        var patch = [String: Any](), channel: Room?
        patch["giftBoxes/\(myId)/deliveries/\(device)"] = counter
        for m in targets {
            guard let c = room.channel(of: m.id) else { PixelAlert.tell("방 연결을 확인해 주세요."); return }
            channel = c
            let sent: [String: Any] = ["from": myId, "name": nickname, "look": pet.look.girl ? "girl" : "boy", "style": pet.look.code, "message": message, "paid":paid, "at": Room.serverTime]
            patch["rooms/\(c.channelId)/pokes/\(m.id)"] = sent
        }
        guard let channel else { return }
        Extras.held = total
        Task { @MainActor in
            defer { Extras.held = 0; Delivery.pending = "" }
            do {
                try Settings.set("shopDevice",device)
                Delivery.pending = device+"-"+String(counter)
                try await channel.patchTree(patch)
                Extras.held = 0
                if try Delivery.recover([device:counter]) { Extras.changed?() }
                self.pet.showFeedback("\(targets.count)명에게 보냈어요!")
            } catch { PixelAlert.tell("전송 또는 결제를 확인하지 못했어요.\n" + error.localizedDescription) }
        }
    }
}

// ---- The whole menu and what it opens (Windows: AppMenu.cs) --------------------------------------------------------
// Everything goes through openFeature, so a shortcut, a favourite, a search result and the help's buttons can never lead to
// different places.
extension AppController {
    @objc private func openWholeMenu() { showMenu() }
    @objc private func openPhoto() { openFeature("photo") }
    @discardableResult func showMenu() -> MenuWindow {
        let window: MenuWindow
        if let open = wholeMenu, open.isVisible || open.isMiniaturized { window = open } else { window = MenuWindow(menuCalls()); wholeMenu = window }
        NSApp.activate(ignoringOtherApps: true)
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil); window.refresh()
        return window
    }
    private func menuCalls() -> MenuHost {
        var host = MenuHost()
        host.status = { [weak self] in self?.studyLine() ?? "" }
        host.account = { [weak self] in self?.myId ?? "" }
        host.shown = { [weak self] in self?.featureShown($0) ?? false }
        host.state = { [weak self] in self?.featureState($0) ?? "" }
        host.open = { [weak self] in self?.openFeature($0) }
        host.friends = { [weak self] in self?.menuFriends() ?? [] }
        host.friend = { [weak self] in self?.friendRows($0) ?? [] }
        host.friendPhoto = { [weak self] in self?.photoWith($0) }
        host.alarmNote = { [weak self] in self?.alarmNote() ?? "" }
        return host
    }
    private func studyLine() -> String {
        let time = Records.duration(elapsed / 60)
        if elsewhere { return subject + " · 다른 기기에서 공부 중" }
        if state == .paused && !duelStudy().isEmpty { return duelStudy() }
        return state == .studying ? "\(subject) 공부 중 · \(time)" : state == .paused ? "\(subject) · 쉬는 중 · \(time)" : "지금은 공부를 재지 않아요"
    }
    private var pending: Bool { Settings.get("pending") == "1" }
    func featureShown(_ f: Feature) -> Bool {
        if f.id == "create" { return false } // a first room is made in the Windows app
        if f.owner && ownedRooms.isEmpty { return false }
        switch f.when {
        case "none": return room == nil && !pending
        case "pending": return pending
        case "room": return room != nil && !pending
        case "rooms": return (room?.choices.count ?? 0) > 1
        case "pet": return AnimalShop.mine() != nil
        default: return true
        }
    }
    private var quietMinutes: Int { max(0, Int(ceil(quietUntil.timeIntervalSinceNow / 60))) }
    private func alarmNote() -> String {
        let left = quietMinutes
        if left > 0 { return "알림과 대결 초대를 막고 있어요 · \(left)분 남음" + (pet.focus ? "\n집중 모드도 켜져 있지만, 지금은 대결 초대가 오지 않아요." : "") }
        return pet.focus ? "집중 모드예요. 움직임은 줄고, 대결 초대는 그대로 받아요." : "알림을 모두 받고 있어요."
    }
    private func featureState(_ id: String) -> String {
        func on(_ yes: Bool) -> String { yes ? "켜짐" : "꺼짐" }
        switch id {
        case "focus": return on(pet.focus)
        case "quiet": return quietMinutes > 0 ? "\(quietMinutes)분 남음" : "꺼짐"
        case "alarm": return quietMinutes > 0 ? "차단 중" : pet.focus ? "집중 모드" : ""
        case "background": return on(Settings.get("background") == "hidden")
        case "hide": return on(pet.minimized)
        case "lid": return on(countWhileClosed)
        case "auto": return on(SMAppService.mainApp.status == .enabled)
        case "laptop": return on(pet.laptop)
        case "notes": let unread = inbox.filter { !$0.read }.count; return unread > 0 ? "\(unread)장 안 읽음" : ""
        case "manager": return requests.isEmpty ? "" : "가입 요청 \(requests.count)건"
        case "name": return nickname
        case "update": return updater.available ? "새 버전" : ""
        default: return ""
        }
    }

    func openFeature(_ id: String) {
        if quitting { return }
        // Asked again at the press: the room, or the right to it, may have gone since the row was drawn.
        if let f = Features.find(id), !featureShown(f) { wholeMenu?.refresh(); return }
        if id.hasPrefix("game"), let game = Int(id.dropFirst(4)) { duels.open("", game: game); return }
        switch id {
        case "classroom", "seats": showClassroom()
        case "manager": showManager()
        case "log": showRoomLog()
        case "join": joinRoom()
        case "code": copyInvite()
        case "board": pickBoard()
        case "leave", "waiting": askLeave()
        case "duel": duels.open()
        case "scores": duels.openScores()
        case "solo": showPlay("games")
        case "draw", "homework", "themes": showPlay(id)
        case "shop": starShop()
        case "book": starLedger()
        case "treat": paidCheer(NSMenuItem())
        case "food", "album", "pets", "terrace": showAnimalRoom(id)
        case "petdress": showAnimalRoom("dress")
        case "pethome", "petroom": showAnimalRoom()
        case "petname": showAnimalRoom(); animalRoom?.askName()
        case "look": openLooks(nil, tab: "character")
        case "desk": openLooks(nil, tab: "desk")
        case "room": openLooks(nil, tab: "classroom")
        case "sets", "closet", "wish": openLooks(nil, tab: id)
        case "laptop": toggleLaptop()
        case "stats": showStats()
        case "edit", "csv": showStats(); stats?.openRecent(csv: id == "csv")
        case "card": showStats(); stats?.tabs.selectTabViewItem(at: 6)
        case "photo", "alarm", "friends", "friendphoto": if let f = Features.find(id) { showMenu().press(f) }
        case "selfphoto": openBooth()
        case "notes": showInbox()
        case "gifts": showReceived()
        case "focus": toggleFocus()
        case "quiet": toggleQuiet()
        case "sizes": showSizes()
        case "background": toggleBackground()
        case "hide": if pet.isVisible || pet.minimized { toggleMinimized() } else { PixelAlert.tell("지금은 책상이 화면에 없어요. 공부를 시작하면 나타나요.") }
        case "link": showDeviceLink()
        case "name": _ = askNickname()
        case "lid": toggleCountWhileClosed()
        case "auto": toggleLogin()
        case "update": showSettings()
        case "help": showHelp()
        default: break
        }
    }

    private func showPlay(_ part: String) { showAnimalRoom("play"); animalRoom?.show(section: part) }
    /// A picnic's note on my desk was pressed: the album, on the pet that brought the photo back.
    private func showAlbum(_ kind: Int) {
        showAnimalRoom("album")
        animalRoom?.selectPet(AnimalShop.mine()?.kind != kind && AnimalShop.mine("animal2")?.kind == kind)
    }
    private func pickBoard() {
        guard let current = room else { return }
        let choices = current.choices
        let picked = PixelAlert.ask("칠판 방 선택", "칠판에 어느 방을 보일까요?", choices.map { ($0.id == current.selected ? "✓ " : "") + $0.name } + ["취소"])
        guard choices.indices.contains(picked), room === current else { return }
        let view = NSMenuItem(); view.representedObject = choices[picked].id; chooseRoom(view)
    }
    /// Leaving a room, or giving up a join request, is asked about once: nothing here brings the seat back.
    @objc private func askLeave() {
        let waiting = pending
        let said = waiting ? "가입 요청을 취소할까요?" : "방에서 나갈까요?\n다시 들어오려면 초대 코드와 방장의 승인이 필요해요. 공부 기록은 그대로 남아요."
        if PixelAlert.ask(waiting ? "가입 요청 취소" : "방 나가기", said, [waiting ? "요청 취소하기" : "방 나가기", "취소"]) == 0 { leaveRoom() }
    }

    private func menuFriends() -> [(id: String, name: String, status: String)] {
        var seen = Set<String>(), out: [(id: String, name: String, status: String)] = []
        for m in members.sorted(by: { $0.name < $1.name }) where m.id != myId && seen.insert(m.id).inserted { out.append((id: m.id, name: m.name, status: Self.friendStatus(m))) }
        return out
    }
    /// What I can do for one friend: the same actions as their desk's right-click, then a photo and a present.
    private func friendRows(_ id: String) -> [MenuRow] {
        guard let mate = findMember(id) else { return [] }
        let holder = NSMenu(); addFriendActions(holder, mate, Self.chatFirst(friendActions(mate)))
        var rows: [MenuRow] = []
        for i in holder.items where !i.isSeparatorItem {
            rows.append(MenuRow(id: i.title, title: i.title, run: { if let to = i.target as? NSObject, let act = i.action { _ = to.perform(act, with: i) } }))
            if i.title == "친구와 1대1" { rows[rows.count - 1].note = duels.reason(id) }
            if i.title == "교실 놀러가기" { rows.append(MenuRow(id: "친구와 사진 찍기", title: "친구와 사진 찍기", run: { [weak self] in self?.photoWith(id) })) }
        }
        rows.append(MenuRow(id: "선물하기", title: "선물하기", note: "물건을 담고 합계를 확인한 뒤 보내요.", run: { [weak self] in if let self, let to = self.findMember(id) { self.showGifts(to) } }))
        return rows
    }
    private func photoWith(_ id: String) {
        guard let mate = findMember(id) else { return }
        booth?.close()
        let window = PhotoBooth([me(), .host(mate)]); booth = window
        NSApp.activate(ignoringOtherApps: true); window.center(); window.makeKeyAndOrderFront(nil)
    }
}
