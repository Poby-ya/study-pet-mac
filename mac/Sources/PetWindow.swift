import AppKit
import CoreText

// Sizes in points: the Windows app's layout at 100 %.
private let scale: CGFloat = 4
private let deskWidth = CGFloat(Sprites.width) * scale
private let boardLine: CGFloat = 24
// Room for the tallest chalkboard; a shorter one leaves the top of the window empty.
private let boardSpace = 48 + CGFloat(Room.boardLines) * boardLine
private let bubbleArea: CGFloat = 112 // room for an update reminder above a visitor's bubble
private let floorY = boardSpace + bubbleArea // top of the desks' grid
let petSize = NSSize(width: 3 * deskWidth + 72, height: floorY + CGFloat(Sprites.height) * scale + 10)

/// A little classroom, drawn like the Windows app's PetWindow.cs: my desk in the centre
/// and pinned friends on the left and right, each with a nameplate and a speech bubble, and
/// (unless hidden) a classroom behind them with a chalkboard of who's studying. It floats
/// above every app on every desktop without ever taking focus, and stays out of ⌘-Tab.
/// It starts bottom-right above the Dock; drag it anywhere and it remembers the spot.
final class PetWindow: NSPanel {
    /// Away: my desk is empty, shown only while a friend visits.
    private var textFactor: CGFloat { CGFloat(DisplayPreferences.percent("bubbleTextSize")) / 100 }
    private var boardFactor: CGFloat { CGFloat(DisplayPreferences.percent("boardTextSize")) / 100 }
    private var nameFactor: CGFloat { CGFloat(DisplayPreferences.percent("nameTextSize")) / 100 }
    private var bubbleArea: CGFloat { 142 * max(1, textFactor) }
    private var boardLine: CGFloat { 26 * boardFactor }
    private var boardSpace: CGFloat { 70 + CGFloat(Room.boardLines + 2) * boardLine }
    /// Top of the desks' grid in the row being drawn; the self-test aims at the desk pets with it.
    var floorY: CGFloat { baseFloor + rowShift }
    private var baseFloor: CGFloat { boardSpace + bubbleArea } // the back row's
    /// Two rows: the front one sits this far lower, its heads just below the back row's desk tops.
    private var rowDrop: CGFloat { 26 * scale }
    /// Two rows: room under the front row for its bubbles (theirs face down, so they hide no one behind).
    /// The room's picture ends under one bubble; a second one stacked under mine hangs over see-through
    /// space, as stacks over the back row rise above the board (2026-12-07: the floor under the front row was too deep).
    private var belowArea: CGFloat { belowCard + spill }
    private var belowCard: CGFloat { 2 * scale + 62 * max(1, textFactor) }
    private var spill: CGFloat { 56 * max(1, textFactor) }
    enum Mood { case studying, dozing, leaving, away, notifying }

    /// What the seatmate desk shows. Not here: an empty desk with their nameplate.
    struct Seat {
        var name: String
        var look: Look
        var here: Bool
        var dozing: Bool
        var text: String
        var drink: Sprites.Drink = .none
        var laptop = false
    /// My desk prop's life: minutes on the timer, a plant's growth (0..2), today's book stack (1..5); -1 its usual look.
    var studyMinutes = -1
    var propGrowth = -1
    var propBooks = -1
        var id = ""
        /// A note from a friend waits on this empty desk (anyone in the room can see it there).
        var note = false
        /// Their minutes of study as the room shows them, for the timer on their desk; -1 unknown.
        var minutes = -1
        /// Away, but their app is on (Room.onStandby): their bag stays on its hook.
        var standby = false
        /// Their desk pet, from rooms/<room>/pets (none from versions before 0.9 or without the rule).
        var animal: Animal? = nil
        var secondAnimal: Animal? = nil
        /// How they feel today (Feelings.all), 0 unknown.
        var feeling = 0
    }

    static let ink = Sprites.color(0x3A2E39)
    private static let visitYellow = Sprites.color(0xFFF1A8)
    private static let newsMint = Sprites.color(0xDCF5EA)
    private static let meBlue = Sprites.color(0xD6EAFF) // my bubble, independent of classroom size
    static let wall = Sprites.color(0xF6EEDF)
    static let wainscot = Sprites.color(0xE8D9C0)
    static let wainscotRail = Sprites.color(0xF3E6D0)
    static let wainscotShade = Sprites.color(0xD6C4A6)
    private static let woodLit = Sprites.color(0xC99668)
    private static let woodDark = Sprites.color(0x8B5E3C)
    private static let floorWood = Sprites.color(0xD2A26E)
    static let wood = Sprites.color(0xA8744A)
    static let slate = Sprites.color(0x2F5D50)
    static let chalk = Sprites.color(0xEEF2E6)
    private static let plateFace = Sprites.color(0x4A3326)
    private static let plateTop = Sprites.color(0x7A563E)
    private static let plateText = Sprites.color(0xFFE9B8)

    private var timer: Timer?
    private var lastStepSeconds = 0.0, animationSeconds = 0.0, moodSeconds = 0.0
    private var windowGlass = NSRect.zero
    private var updateShownAt = 0.0
    private var feedbackText = "", feedbackOpen: (() -> Void)?, feedbackHit = NSRect.zero
    private var feedbackUntil = 0.0
    private var transitionFrom = Sprites.Pose.writeA
    private var blends: [Int: PoseBlend] = [:]
    private func blendOf(_ seat: Int) -> PoseBlend { if let blend = blends[seat] { return blend }; let blend = PoseBlend(); blends[seat] = blend; return blend }
    private var roomImage: NSImage?
    private var roomKey = ""
    /// What paints the classroom behind the desks, and how often it has changed.
    private(set) var roomPaint: () -> Void = {}
    private(set) var roomSerial = 0
    private var subjectChangedAt = -100.0
    private var animating = true
    private var updateAvailable = false
    static let updateMessage = "새 버전이 나왔어요\n우클릭 → 새 버전 설치하기"
    private var mood = Mood.away
    private var frameCount = 0  // always counts, for animations that don't restart with the mood
    private var tick = 0        // restarts with each mood
    // My own rhythm for this stretch of study, so no two sessions open with the same moments.
    private var routineSeed = 0
    private var fading = false
    private var visitTick = -1.0 // four units per second, with fractional travel
    private var visitLook = Look(girl: false, 0, 0, 0, 0, 0, 0)
    private var visitText = "", visitFood = ""
    private var onArrival: (() -> Void)? // what happens once the visitor reaches the desk
    private var visitRetort = "", outgoingRetort = "" // the answer to a cheer from someone not studying
    private var visitSeat = -1 // the desk (cell) they come from; -1 from outside
    private var visitThrown = false, outgoingThrown = false // a note folded up and thrown rather than carried
    private var outgoingTick = -1.0
    private var outgoingSeat = -1
    private var outgoingText = ""
    private var shownNews = ""
    private var newsShownAt = 0.0
    private var previousSeats = [Seat?](repeating: nil, count: PetWindow.maxCells)
    private var departingSeats = [Seat?](repeating: nil, count: PetWindow.maxCells)
    private var departureLook: Look?
    private var departureLaptop=false
    private var leavingTicks = Array(repeating: -1.0, count: PetWindow.maxCells)
    // Walking in to study (Departure.arrival), mine and each seatmate's; -1 when not.
    private var arrivalTick = -1.0
    private var arrivingTicks = Array(repeating: -1.0, count: PetWindow.maxCells)
    // When I first saw each seatmate resting, by my clock: how deeply they sleep.
    private var restSince = Array(repeating: -1.0, count: PetWindow.maxCells)
    // A moment played on cue (a snack eaten, a yawn caught from a seatmate): which, from when (moodSeconds × 4), and what it says.
    private var forcedMoment = 0
    private var forcedAt = 0.0
    private var forcedLine = ""
    private var seatForced: [(moment: Int, at: Double)] = Array(repeating: (0, 0), count: PetWindow.maxCells) // at in animationSeconds × 4
    private var lastSeatMoment = Array(repeating: 0, count: PetWindow.maxCells)
    private var mimicked = 0 // catchable moments seen; every other one is copied
    private var lookSide = 0 // a glance at a seatmate until lookUntil (moodSeconds × 4)
    private var lookUntil = -1.0
    private var celebratedAt = Array(repeating: -100.0, count: PetWindow.maxCells)
    private var worried = Array(repeating: false, count: PetWindow.maxCells)
    private var visitorHit = NSRect.zero, newsHit = NSRect.zero, noteHit = NSRect.zero, bellHit = NSRect.zero, replyHit = NSRect.zero, nextHit = NSRect.zero
    private var closeNoteHit = NSRect.zero, hoveredNoteButton = NSRect.zero
    /// 답장하기 on an open note: who it's from. The note comes down.
    var noteReacted: (String, String) -> Void = { _, _ in }
    private var reactionHits: [NSRect] = []
    var quickLabels: (Int) -> [String] = { _ in [] }
    var quickClicked: (Int, Int) -> Void = { _, _ in }
    private var quickHits: [NSRect] = [], hoveredCell = -1, hoveredQuick = -1
    private var myLeftAt = -999.0, highFiveAt = -999.0, highFiveSeat = -1
    private var seatLeftAt = Array(repeating: -999.0, count: PetWindow.maxCells)

    var noteReplyClicked: (String) -> Void = { _ in }
    /// 다음 쪽지 on an open note that has a later one after it in the inbox.
    var noteNextClicked: () -> Void = {}
    // A friend's note opened above my desk until it's clicked off; more: a later note follows it.
    private var note: (to: String, body: String, from: String, more: Bool)?
    /// Received notes not yet opened: 쪽지가 왔어요 ! waits over my desk (and keeps an empty desk up) until clicked.
    var unreadNotes = 0
    var noteBellClicked: () -> Void = {}
    private var keptUp: Bool { note != nil || unreadNotes > 0 }
    // The handwriting on it (나눔손글씨 연지체, in Resources as note-font.ttf), registered for this app only.
    private static let noteFontName: String? = {
        guard let url = Bundle.main.url(forResource: "note-font", withExtension: "ttf"),
              let first = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first else { return nil }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return CTFontDescriptorCopyAttribute(first, kCTFontNameAttribute) as? String
    }()
    static func noteFont(_ size: CGFloat) -> NSFont { noteFontName.flatMap { NSFont(name: $0, size: size) } ?? .systemFont(ofSize: size) }
    private var lastBubble = NSRect.zero
    // A borrowed eraser comes back twenty seconds after the visit: when, and who brings it (my pet, or them).
    private var returnAt = -1.0
    private var returnIncoming = false
    private var returnLook = Look(girl: false, 0, 0, 0, 0, 0, 0)
    private var returnName = ""
    private var returnSeat = -1
    static let displaySizes = Array(stride(from: 50, through: 150, by: 5))
    private(set) var sizePercent = PetWindow.displaySizes.contains(Int(Settings.get("petSize")) ?? 100) ? (Int(Settings.get("petSize")) ?? 100) : 100
    private var dragFrom: NSPoint?
    private var dragOrigin = NSPoint.zero
    private var dragged = false
    // This frame's classroom (arrange): who sits at each cell, each cell's column and row once empty ones fold away (-1 not shown).
    private var seatNow = [Seat?](repeating: nil, count: PetWindow.maxCells)
    private var cellColumn = Array(repeating: 0, count: PetWindow.maxCells), cellRow = Array(repeating: 0, count: PetWindow.maxCells)
    private var myCell = 1, columnsShown = 1, rowsShown = 1

    private var rowShift: CGFloat = 0 // drawing a row: how far below the back row its floor is
    private(set) var minimized = false
    var seated: Bool { mood == .studying || mood == .dozing } // my character at the desk, not leaving or away
    var canvasSize: NSSize {
        let count = columnsShown
        // 12 on the left, 20 on the right where the last bag hangs past its desk.
        let width = CGFloat(count) * deskWidth + CGFloat(count - 1) * deskGap + 32 * scale
        return NSSize(width: max(width, 330 * max(boardFactor,textFactor)),
                      height: baseFloor + CGFloat(rowsShown - 1) * rowDrop + CGFloat(Sprites.height) * scale + (rowsShown > 1 ? 10 + belowArea : scale + menuHeight + 3)) // one row: 메뉴 stands under my desk
    }
    private var deskGap: CGFloat { 6 * scale }
    /// Points on the screen for one of the picture's.
    private var zoom: CGFloat = 1
    // ---- 메뉴 on my desk only, while the mouse is on it: in focus mode and at the smallest size too (Windows: DrawMenuButton) ----
    private(set) var menuHit = NSRect.zero
    var menuShown = false
    /// From my desk to the button: on the way there the mouse is still "on my desk".
    private var menuReach = NSRect.zero
    private var hoveredMenu = false, pressedAt = NSPoint.zero
    var menuClicked: () -> Void = {}
    private var menuHeight: CGFloat { max(20, ceil(18 / zoom)) }
    /// Under the desk's right corner. Where that is off the screen, or over a bubble or an open note, the first free place of:
    /// the left corner, beside my head on the right, then on the left. `edge`: how far down the bubbles under a front-row desk reach.
    private func drawMenuButton(_ edge: CGFloat) {
        guard menuShown else { menuHit = .zero; return }
        let h = menuHeight, gap = max(2, (h / 5).rounded(.down)), font = NSFont.boldSystemFont(ofSize: h * 0.56)
        let square = gap, icon = square * 2 + max(1, (square / 2).rounded(.down)), w = icon + 3 * gap + ceil(textWidth("메뉴", font))
        let top = baseFloor + CGFloat(myRow) * rowDrop, legs = top + CGFloat(Sprites.height) * scale + scale
        let under = below(myRow) ? max(legs, max(edge, bellHit.maxY) + 3) : rowsShown == 1 ? legs : canvasSize.height
        let places = [NSPoint(x: myX + deskWidth - w, y: under), NSPoint(x: myX, y: under), NSPoint(x: myX + 46 * scale, y: top + 2 * scale), NSPoint(x: myX + 18 * scale - w, y: top + 2 * scale)]
        let read = [noteHit, bellHit, newsHit], canvas = NSRect(origin: .zero, size: canvasSize), work = isVisible ? (screen ?? NSScreen.main)?.visibleFrame : nil
        func free(_ p: NSPoint) -> Bool {
            let box = NSRect(x: p.x, y: p.y, width: w, height: h)
            let on = NSRect(x: frame.minX + p.x * zoom, y: frame.maxY - box.maxY * zoom, width: w * zoom, height: h * zoom)
            return canvas.contains(box) && work?.contains(on) != false && !read.contains { $0.intersects(box) }
        }
        let box = NSRect(origin: places.first(where: free) ?? places[2], size: NSSize(width: w, height: h)), lit = hoveredMenu
        menuHit = box
        menuReach = box.union(NSRect(x: myX, y: top + 28 * scale, width: deskWidth, height: 12 * scale))
        stamped(["menu", box.minX, box.minY, h, lit], area: box) {
            let line = scale / 2, inner = NSRect(x: box.minX + line, y: box.minY + line, width: w - 2 * line, height: h - 3 * line) // a lip under it
            PetWindow.ink.setFill(); box.fill()
            Sprites.color(lit ? 0xFFE98A : 0xFFFDF4).setFill(); inner.fill()
            PetWindow.ink.setFill()
            let x = box.minX + gap, y = (inner.midY - icon / 2).rounded(), step = icon - square
            for (dx, dy) in [(0, 0), (step, 0), (0, step), (step, step)] as [(CGFloat, CGFloat)] { NSRect(x: x + dx, y: y + dy, width: square, height: square).fill() }
            drawLine("메뉴", font: font, color: PetWindow.ink, in: NSRect(x: x + icon, y: inner.minY, width: box.maxX - line - x - icon, height: inner.height))
        }
    }
    private var deskInset: CGFloat { max(12, (canvasSize.width - CGFloat(columnsShown) * deskWidth - CGFloat(columnsShown - 1) * deskGap) / 2) }
    // The gap keeps two neighbouring bubbles from running into each other.
    private func cellX(_ cell: Int) -> CGFloat { deskInset + CGFloat(max(0, cellColumn[cell])) * (deskWidth + deskGap) }
    var myX: CGFloat { cellX(myCell) }
    private func rowOf(_ cell: Int) -> Int { max(0, cellRow[cell]) }
    private var myRow: Int { rowOf(myCell) }
    /// The front row of two: its bubbles hang below the desks.
    private func below(_ row: Int) -> Bool { rowsShown > 1 && row == rowsShown - 1 }
    /// Which way a cell is from mine: -1 left (or straight behind or in front), 1 right, 0 none.
    private func sideOf(_ cell: Int) -> Int { cell < 0 || cell >= Self.maxCells ? 0 : cellColumn[cell] > cellColumn[myCell] ? 1 : -1 }
    /// The cell a friend sits at, -1 when not on screen.
    func cellOf(_ id: String) -> Int { id.isEmpty ? -1 : seatNow.firstIndex { $0?.id == id } ?? -1 }

    /// Who sits where this frame, and which columns and rows are out: a column or row nobody sits in folds away.
    private func arrange() {
        let given = arrangement()
        let columns = max(1, min(given.columns, Self.maxCells)), rows = max(1, min(given.rows, Self.maxCells / columns))
        myCell = max(0, min(given.me, columns * rows - 1))
        for i in 0..<Self.maxCells { seatNow[i] = i != myCell && i < columns * rows ? cells[i]() : nil }
        func used(_ i: Int) -> Bool { i == myCell || seatNow[i] != nil }
        let shownColumns = (0..<columns).filter { c in (0..<rows).contains { used($0 * columns + c) } }
        let shownRows = (0..<rows).filter { r in (0..<columns).contains { used(r * columns + $0) } }
        for i in 0..<Self.maxCells {
            cellColumn[i] = i < columns * rows ? shownColumns.firstIndex(of: i % columns) ?? -1 : -1
            cellRow[i] = i < columns * rows ? shownRows.firstIndex(of: i / columns) ?? -1 : -1
        }
        (columnsShown, rowsShown) = (shownColumns.count, shownRows.count)
    }

    /// Read on every frame, so the minutes tick over without anyone pushing updates.
    var bubbleText: () -> String = { "" }
    /// A second bubble above mine for a moment, e.g. "민지가 공부를 시작했어요 !".
    var newsText: () -> String = { "" }
    var myName: () -> String = { "" }
    /// On my desk while I'm at it; an empty desk draws none.
    var drink: Sprites.Drink = .none
    /// A laptop on my desk instead of a book (menu).
    var laptop = false
    /// My desk prop's life: minutes on the timer, a plant's growth (0..2), today's book stack (1..5); -1 its usual look.
    var studyMinutes = -1
    var propGrowth = -1
    var propBooks = -1
    /// The time of day for the window's sky and the lamps; the self-test sets it.
    var clock: () -> Date = { Date() }
    /// Only quiet work and no bubbles, for when the pets would distract. A friend's visit still comes through.
    var focus = false
    func setFocus(_ on: Bool) { focus = on; wake(); redraw() }
    private var night: Bool { Self.skyAt(clock()) == 0 }
    static let maxCells = 6
    /// The classroom (교실 배치, 2026-12-06): desks across, rows (back first), and my cell (Classroom.swift).
    var arrangement: () -> (columns: Int, rows: Int, me: Int) = { (3, 1, 1) }
    /// Who sits at each cell (back row first, left to right); nil for an empty desk. Mine is never asked.
    var cells: [() -> Seat?] = Array(repeating: { nil }, count: PetWindow.maxCells)
    /// The self-test's shorthand for the 3×1 classroom's desks beside mine.
    var seatmate: () -> Seat? { get { cells[0] } set { cells[0] = newValue } }
    var rightSeatmate: () -> Seat? { get { cells[2] } set { cells[2] = newValue } }
    /// The chalkboard; nil hides the whole classroom background.
    var board: () -> (title: String, lines: [String])? = { nil }

    /// A friend's desk was clicked: its cell.
    var seatClicked: (Int) -> Void = { _ in }
    var awayClicked: () -> Void = {}
    var petClicked: () -> Void = {}
    /// The egg at my desk, before I've chosen a pet; and the menu on my pet or its egg.
    var eggClicked: () -> Void = {}
    var animalMenu: (Bool) -> NSMenu? = { _ in nil }
    var boardClicked: () -> Void = {}
    var canSwitchRoom: () -> Bool = { false }
    /// The visiting friend or their bubble was clicked; the news bubble over my desk.
    var visitorClicked: () -> Void = {}
    var newsClicked: () -> Void = {}
    /// A seatmate has been resting ten minutes: their name and how long.
    var worriedAbout: (String, Int) -> Void = { _, _ in }
    /// The menu for a friend's desk (its cell), or nil for the usual one.
    var seatMenu: (Int, Bool) -> NSMenu? = { _, _ in nil }
    var contextMenu: NSMenu?

    var look: Look {
        didSet {
            roomKey = ""
            drawn.removeAll(keepingCapacity:true)
            remember("lookExtras", look.extra)
            if let custom=look.customization {remember("customization",custom.json)}
            remember("style", look.code)
            remember("look", look.girl ? "girl" : "boy")
            redraw()
        }
    }

    init() {
        // Older settings only knew boy or girl; those get a random look of that gender.
        let saved = Settings.get("style")
        var initialLook = saved.isEmpty ? Look.random(girl: Settings.get("look") == "girl") : Look.parse(saved, girl: Settings.get("look") == "girl")
        initialLook = initialLook.withExtras(Settings.get("lookExtras"))
        if !Settings.get("customization").isEmpty {initialLook=initialLook.withCustomization(Customization.parse(Settings.get("customization"),initialLook))}
        if saved.isEmpty { initialLook = initialLook.withAdditions(0) }
        look = initialLook
        super.init(contentRect: NSRect(origin: .zero, size: petSize), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        if saved.isEmpty { remember("style", look.code); remember("lookExtras",look.extra) }
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        contentView = Canvas(owner: self)
        setDisplaySize(sizePercent)
        setFrameOrigin(savedLocation() ?? defaultLocation())
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    static func clampDesk(_ desired: NSPoint, area: NSRect, size: NSSize, deskTop: CGFloat) -> NSPoint {
        NSPoint(x: max(area.minX, min(desired.x, max(area.minX, area.maxX - size.width))),
                y: max(area.minY - size.height + 24, min(desired.y, area.maxY - size.height + deskTop)))
    }
    private var displayedDeskTop: CGFloat { (baseFloor + 27 * scale) * frame.width / canvasSize.width }

    func setDisplaySize(_ percent: Int) {
        guard PetWindow.displaySizes.contains(percent) else { return }
        sizePercent = percent
        redraw()
    }

    private func fitDesks() {
        arrange()
        let area = (screen ?? NSScreen.main)?.visibleFrame ?? NSRect(origin: .zero, size: petSize)
        // The same share of every screen as on Windows: 3.5 points an art pixel at 100% on a 1080-point-high screen (2026-11-29).
        let share = 3.5 / scale * ((screen ?? NSScreen.main)?.frame.height ?? 1080) / 1080
        let wanted = CGFloat(sizePercent) / 100 * share
        zoom = wanted // 메뉴 is at least 18 points high on the screen, so a smaller picture is a little taller: a few rounds settle it
        for _ in 0..<4 { zoom = min(wanted, min(area.width / canvasSize.width, area.height / canvasSize.height)) }
        let factor = zoom
        let size = NSSize(width: canvasSize.width * factor, height: canvasSize.height * factor)
        if frame.size == size && contentView?.bounds.size == canvasSize { return }
        let old = frame
        let x = old.minX - area.minX < area.maxX - old.maxX ? old.minX : old.maxX - size.width
        if frame.size != size { setContentSize(size) }
        contentView?.frame = NSRect(origin: .zero, size: size)
        contentView?.bounds = NSRect(origin: .zero, size: canvasSize)
        (contentView as? Canvas)?.fit()
        setFrameOrigin(Self.clampDesk(NSPoint(x: x, y: old.minY), area: area, size: size, deskTop: displayedDeskTop))
    }

    func minimizeScene() {
        minimized = true
        returnAt = -1
        timer?.invalidate(); timer = nil
        visitTick = -1; outgoingTick = -1
        orderOut(nil)
    }

    func restoreScene() {
        guard minimized else { return }
        minimized = false
        guard mood != .leaving && mood != .away else { return }
        fading = false; alphaValue = 1
        redraw(); orderFrontRegardless(); startAnimation()
    }

    /// `arrive`: walk in with the bag and unpack, for a study session just started here.
    func appear(_ newMood: Mood, arrive: Bool = false) {
        arrivalTick = arrive && newMood == .studying && !minimized && !focus ? 0 : -1
        forcedMoment = 0; lookUntil = -1
        mood = newMood
        routineSeed = Int.random(in: 1...211)
        minimized = false
        tick = 0
        moodSeconds = 0
        fading = false
        alphaValue = 0.25
        redraw()
        orderFrontRegardless()
        startAnimation()
    }

    private func startAnimation() {
        if timer == nil {
            lastStepSeconds = ProcessInfo.processInfo.systemUptime
            let t = Timer(timeInterval: 1.0 / 30, target: self, selector: #selector(step), userInfo: nil, repeats: true)
            t.tolerance = 0.01
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    func setMood(_ newMood: Mood) {
        if mood == newMood { redraw(); return }
        transitionFrom = myPose
        arrivalTick = -1
        forcedMoment = 0; lookUntil = -1 // timed from the mood's own clock
        mood = newMood
        routineSeed = Int.random(in: 1...211)
        tick = 0
        moodSeconds = 0
        wake()
        redraw()
    }

    func setUpdateAvailable(_ available: Bool) {
        if updateAvailable == available { return }
        updateAvailable = available
        updateShownAt = animationSeconds
        if available && !minimized && (!isVisible || mood == .leaving || mood == .away) { appear(.notifying) }
        else if !available && mood == .notifying { timer?.invalidate(); timer = nil; mood = .away; orderOut(nil) }
        else { redraw() }
    }

    /// `open`: what pressing the bubble does (a picnic's photo).
    func showFeedback(_ text: String, open: (() -> Void)? = nil) { feedbackOpen = open; feedbackText = text; feedbackUntil = animationSeconds + 8; updateShownAt = animationSeconds; if minimized { restoreScene() }; if !isVisible { appear(.notifying) }; redraw() }
    var updateText: String {
        if animationSeconds < feedbackUntil { return feedbackText }
        return updateAvailable && animationSeconds - updateShownAt < 8 && (mood == .studying || mood == .dozing || mood == .notifying) ? Self.updateMessage : ""
    }

    /// Stand up, wave for about two seconds, fade out, hide.
    func standUpAndLeave() {
        departureLook = look; departureLaptop = laptop; visitTick = -1; outgoingTick = -1; setMood(.leaving)
        myLeftAt = animationSeconds
        for cell in seatNow.indices { checkHighFive(cell) }
    }
    private func checkHighFive(_ cell: Int) {
        guard !focus, cellColumn[cell] >= 0, rowOf(cell) == myRow, abs(cellColumn[cell] - cellColumn[myCell]) == 1,
              min(myLeftAt, seatLeftAt[cell]) > -999, abs(myLeftAt - seatLeftAt[cell]) <= 60,
              animationSeconds - highFiveAt >= 10 else { return }
        highFiveSeat = cell; highFiveAt = animationSeconds; wake()
    }

    /// A friend comes round behind my desk and taps my pet on the shoulder, saying `text`.
    /// If my pet isn't out, the friend turns up at my empty desk, waves, and leaves again.
    /// `seat` is the cell of the desk they come from, -1 from outside.
    func visit(_ friend: Look, text: String, seat: Int, arrived: (() -> Void)? = nil, retort: String = "", thrown: Bool = false, food: String = "") {
        visitThrown = thrown
        returnAt = -1 // a new visit comes first
        if minimized { arrived?(); return }
        if focus { showFeedback(text); arrived?(); return } // focus mode: just the words, nobody walks over or throws
        if FriendInteractions.isBorrow(text) { (returnAt, returnIncoming, returnLook, returnName, returnSeat) = (animationSeconds + 26, true, friend, text.components(separatedBy: " : ")[0], seat) }
        onArrival = arrived
        arrivalTick = -1 // a visit comes first
        visitLook = friend
        visitText = text; visitFood = food
        visitRetort = retort
        visitSeat = seat
        visitTick = 0
        wake()
        if !isVisible || fading || mood == .leaving { appear(.away) }
    }

    /// A note from `from` to `to`, opened over my desk until clicked; it keeps an empty desk's window open.
    func showNote(to: String, body: String, from: String, more: Bool = false) {
        note = (to.isEmpty ? "나" : to, body, from, more)
        if minimized { restoreScene() } // asked for: opened from the bubble or the menu
        if !isVisible || fading { appear(.away) }
        wake(); redraw()
    }

    /// Play moment `id` (a name from the routines, e.g. "munch") after `delay` ticks, saying `line`
    /// instead of its own caption. Only while studying; a new mood ends it.
    func play(_ id: String, delay: Double = 0, line: String = "") {
        let moment = Routine.momentIndex(id)
        guard moment > 0 && mood == .studying else { return }
        forcedMoment = moment; forcedAt = moodSeconds * 4 + delay; forcedLine = line
        wake()
    }
    private var forced: Int { forcedMoment > 0 && moodSeconds * 4 >= forcedAt && moodSeconds * 4 < forcedAt + 24 ? Int(moodSeconds * 4 - forcedAt) : -1 }
    private func seatForcedFrame(_ i: Int) -> Int { let f = animationSeconds * 4 - seatForced[i].at; return seatForced[i].moment > 0 && f >= 0 && f < 24 ? Int(f) : -1 }

    /// The friend at cell `seat` has just passed another hour: a sparkle over their desk and a hand in the air.
    func celebrate(_ seat: Int) {
        if focus || seat < 0 || seat >= Self.maxCells { return }
        celebratedAt[seat] = animationSeconds
        wake()
    }

    /// Twenty seconds on, the eraser goes back: quietly dropped if anything else is going on.
    private func bringBack() {
        returnAt = -1
        if visitTick >= 0 || outgoingTick >= 0 || minimized || mood == .away || mood == .leaving || mood == .notifying { return }
        if returnIncoming { visit(returnLook, text: returnName + " : " + FriendInteractions.giveBack, seat: returnSeat) }
        else { goVisit(returnName, message: FriendInteractions.giveBack, seat: returnSeat) }
    }

    /// A visitor has reached my desk: a snack gets eaten.
    private func visitorArrived() { if (!visitFood.isEmpty || FriendInteractions.isSnack(visitText)) && mood == .studying { play("munch") } }
    /// My pet has reached a seatmate's desk with a snack: they eat it.
    private func arrivedAtFriend() {
        guard outgoingSeat >= 0 else { return }
        if let seat = seatNow[outgoingSeat], seat.here && !seat.dozing && FriendInteractions.isSnack(outgoingText) { seatForced[outgoingSeat] = (Routine.momentIndex("munch"), animationSeconds * 4) }
    }

    /// A seatmate's yawn is catching and a stretch is better together; a dropped pencil gets a look.
    /// Every other time, and never over anything else my pet is doing. Only the desks right beside mine in my row.
    func mimic(_ i: Int, _ id: String) {
        guard ["yawn", "stretch", "drop"].contains(id) && cellRow[i] == cellRow[myCell] && abs(cellColumn[i] - cellColumn[myCell]) == 1 else { return }
        mimicked += 1
        if mimicked % 2 == 0 || focus || mood != .studying || visitTick >= 0 || outgoingTick >= 0 || arrivalTick >= 0 || sendOffSide != 0 || forcedMoment > 0 || moment > 0 || moodSeconds * 4 < lookUntil { return }
        if id == "drop" { lookSide = sideOf(i); lookUntil = moodSeconds * 4 + 10 }
        else { play(id, delay: id == "yawn" ? 6 : 3, line: id == "yawn" ? "하품이 옮았다…" : "같이 으쌰 !") }
    }

    /// `seat`: the cell of their desk, -1 when they aren't at one on screen (my pet walks off the edge).
    func goVisit(_ name: String, message: String, seat: Int, retort: String = "", thrown: Bool = false, food: String = "") {
        outgoingThrown = thrown
        returnAt = -1
        if minimized { return }
        if focus { showFeedback(name + "에게\n" + message); return }
        if FriendInteractions.isBorrow(message) { (returnAt, returnIncoming, returnName, returnSeat) = (animationSeconds + 26, false, name, seat) }
        arrivalTick = -1
        outgoingTick = 0; outgoingSeat = seat; outgoingText = name + "에게\n" + message; outgoingRetort = seat < 0 && !retort.isEmpty ? name + " : " + retort : retort // no desk on screen to say it from
        wake()
        if !isVisible { appear(.away) }
    }

    /// For the self-test: one moment of the animation, set up without showing the window.
    func preview(_ atMood: Mood, frame atFrame: Int, visitTick atVisitTick: Double = -1,
                 friend: Look = Look(girl: false, 0, 0, 0, 0, 0, 0), friendText: String = "", outgoingTick atOutgoingTick: Double = -1, outgoingDirection: Int = -1, incomingDirection: Int = 0, arrivalTick atArrivalTick: Double = -1, thrown: Bool = false) {
        mood = atMood
        visitThrown = thrown; outgoingThrown = thrown
        arrivalTick = atArrivalTick
        routineSeed = 0
        frameCount = atFrame
        tick = atFrame
        animationSeconds = Double(atFrame) / 4; moodSeconds = animationSeconds
        blends = [:]
        if atMood == .leaving {departureLook=look;departureLaptop=laptop}
        visitTick = atVisitTick
        visitLook = friend
        visitText = friendText; visitFood = ""
        visitSeat = incomingDirection
        outgoingTick = atOutgoingTick; outgoingSeat = outgoingDirection; outgoingText = "민지에게\n화이팅 !"
        fitDesks()
    }

    @objc private func step() {
        let now = ProcessInfo.processInfo.systemUptime
        let seconds = now - lastStepSeconds
        lastStepSeconds = now
        advanceAnimation(seconds)
        timer?.fireDate = Date(timeIntervalSinceNow: nextStep)
    }

    /// Nobody can see the window: covered, on another Space, or the display is asleep.
    private var unseen: Bool { isVisible && !occlusionState.contains(.visible) }
    /// Seconds to the next step: about 30 fps while something moves, otherwise asleep until the next pose is due.
    var nextStep: TimeInterval {
        if minimized || unseen { return 1 }
        return animating ? 1.0 / 30 : max(0.001, Double(frameCount + 1) / 4 - animationSeconds)
    }
    private func wake() { animating = true; timer?.fireDate = Date() }

    func advanceAnimation(_ seconds: Double) {
        if minimized { return }
        let beforeFrame = frameCount
        let visitWas = visitTick, outWas = outgoingTick
        animationSeconds += seconds; moodSeconds += seconds
        frameCount = Int(animationSeconds * 4); tick = Int(moodSeconds * 4)
        for i in 0..<Self.maxCells { if leavingTicks[i] >= 0 && leavingTicks[i] < 26 { leavingTicks[i] += seconds * 4 } }
        for i in 0..<Self.maxCells where arrivingTicks[i] >= 0 { arrivingTicks[i] += seconds * 4; if arrivingTicks[i] >= Departure.arrivalTicks { arrivingTicks[i] = -1 } }
        if arrivalTick >= 0 { arrivalTick += seconds * 4; if arrivalTick >= Departure.arrivalTicks { arrivalTick = -1 } }
        if outgoingTick >= 0 { outgoingTick += seconds * 4; if outgoingTick > Travel.total { outgoingTick = -1; if mood == .away && !keptUp { fading = true } } }
        if visitTick >= Travel.arrive, let arrive = onArrival { onArrival = nil; arrive() }
        if visitTick >= 0 {
            visitTick += seconds * 4
            if visitTick > Travel.total {
                visitTick = -1
                if mood == .away && !keptUp { fading = true }
            }
        }
        if visitWas >= 0 && visitWas < Travel.arrive && visitTick >= Travel.arrive { visitorArrived() }
        if outWas >= 0 && outWas < Travel.arrive && outgoingTick >= Travel.arrive { arrivedAtFriend() }
        if forcedMoment > 0 && moodSeconds * 4 >= forcedAt + 24 { forcedMoment = 0 }
        // Back at their desk with a borrowed eraser: they rub something out.
        if outWas >= 0 && outgoingTick < 0 && FriendInteractions.isBorrow(outgoingText) { play("erase", delay: 4) }
        if visitWas >= 0 && visitTick < 0 && visitSeat >= 0 && FriendInteractions.isBorrow(visitText) { seatForced[visitSeat] = (Routine.momentIndex("erase"), animationSeconds * 4 + 4) }
        if returnAt >= 0 && animationSeconds >= returnAt { bringBack() }
        if mood == .leaving && moodSeconds >= 6.5 || mood == .notifying && animationSeconds - updateShownAt >= 8 { fading = true }

        if fading {
            alphaValue = max(0, alphaValue - seconds * 4 / 3)
            if alphaValue == 0 {
                if updateAvailable && animationSeconds - updateShownAt < 8 { appear(.notifying); return }
                timer?.invalidate()
                timer = nil
                fading = false
                orderOut(nil)
                return
            }
        } else if alphaValue < 1 {
            alphaValue = min(1, alphaValue + seconds * 4)
        }
        // Keep idle pixel poses at 4 fps; interpolate travel, big gestures and fading at about 30 fps.
        func hasEffect(_ moment: Int) -> Bool { moment > 0 && !Routine.effect(moment).isEmpty }
        let seatEffects = seatNow.contains { seat in seat.map { hasEffect(seatMoment($0)) } ?? false }
        let clockTicks = animationSeconds * 4
        let moving = (visitTick >= 0 && Travel.walking(visitTick)) || (outgoingTick >= 0 && Travel.walking(outgoingTick)) || arrivalTick >= 0 || arrivingTicks.contains { $0 >= 0 } || celebratedAt.contains { animationSeconds - $0 < 3 } || blends.values.contains { $0.moving(clockTicks) } || hasEffect(moment) || seatEffects
        animating = moving || fading || alphaValue < 1
        if (frameCount != beforeFrame || animating) && !unseen { redraw() }
    }

    func redraw() { fitDesks(); prepareRoom(); (contentView as? Canvas)?.update() }

    /// Today's weather in the window (by the season it shows; none over the Christmas view) and what is
    /// passing by right now, the same on every screen.
    private func skyNow(_ now: Date) -> (weather: Int, kind: Int, phase: Double) {
        let sky = Self.skyAt(now), weather = weatherIndex
        let event = Sprites.sceneCalm(windowScene) ? (kind: 0, phase: 0.0) : Sprites.skyEvent(now.timeIntervalSince1970, sky: sky, rainDay: weather == 1)
        return (weather, event.kind, event.phase)
    }
    static let wishes = ["합격하게 해 주세요 !", "오늘 목표 다 하게 해 주세요 !", "시험 잘 보게 해 주세요 !", "내일도 같이 공부하게 해 주세요 !"]

    /// "11/10 화"
    static func boardDate(_ now: Date) -> String {
        let parts = Calendar.current.dateComponents([.month, .day, .weekday], from: now)
        return "\(parts.month!)/\(parts.day!) " + String(Array("일월화수목금토")[parts.weekday! - 1])
    }

    /// Whose eyes light up as my pet cheers them on: the cell of their desk, -1 nobody.
    static func cheeredSeat(_ tick: Double, _ seat: Int, _ text: String) -> Int { tick >= 6 && tick <= 16 && !text.contains("일어나") && !text.contains("같이 공부") && !text.contains("업데이트") ? seat : -1 }

    /// A friend packing up and setting off: my pet waves them off from its chair, towards them (-1 left, 1 right, 0 nobody).
    /// A visit or my own arrival comes first; focus mode has no departures to wave at.
    private var sendOffSide: Int {
        if mood != .studying || arrivalTick >= 0 || visitTick >= 0 || outgoingTick >= 0 { return 0 }
        return (0..<Self.maxCells).first { leavingTicks[$0] >= 14 && leavingTicks[$0] < 22 }.map(sideOf) ?? 0
    }
    private var unixSeconds: Int64 { Int64(clock().timeIntervalSince1970.rounded(.down)) }

    private var moment: Int { !focus && mood == .studying && visitTick < 0 && outgoingTick < 0 && arrivalTick < 0 && sendOffSide == 0 && forcedMoment == 0 && moodSeconds * 4 >= lookUntil ? Routine.studyMoment(tick, seed: routineSeed) : 0 }
    /// How I feel today (Feelings.all; 0 skipped): now and then on my face while studying.
    var feeling = 0
    private var emoting: Bool { feeling > 0 && !focus && mood == .studying && visitTick < 0 && outgoingTick < 0 && arrivalTick < 0 && sendOffSide == 0 && forced < 0 }
    private var flaring: Bool { emoting && Feelings.flaring(tick, routineSeed) }
    private var momentText: String {
        let line = Routine.line(moment, Routine.momentFrame(tick, seed: routineSeed), laptop: laptop)
        guard line == "한 모금 마셔야지" else { return line }
        switch Extras.active("drink") {
        case 1: return "딸기랑 크림을 한입에 !"
        case 2: return "하트가 그려진 라떼야"
        case 3: return "따뜻한 유자 향이 난다"
        default: return line
        }
    }

    // One swatch may be skipped to avoid matching the shirt.
    private var coverIndex = 1
    func subjectChanged() { coverIndex = (coverIndex + 2) % 5; subjectChangedAt = animationSeconds; wake(); redraw() }
    func nextSeason() {
        let stored = Int(Settings.get("season")) ?? -1
        let season = (0..<4).contains(stored) ? stored : Self.seasonAt(clock())
        remember("season", String((season + 1) % 4)); let current = windowScene
        sceneIndex = selectedViews.filter { $0 != current }.randomElement() ?? current
        weatherIndex = (weatherIndex + Int.random(in: 1...3)) % 4
        remember("windowScene", String(sceneIndex))
        remember("windowWeather", String(weatherIndex))
        redraw()
    }
    private var myPose: Sprites.Pose {
        switch mood {
        case .studying:
            if !visitRetort.isEmpty && visitTick >= 10 && visitTick < Travel.leave { return sideOf(visitSeat) == 1 ? .lookRight : .lookLeft }
            if forced >= 0 { return Routine.momentPose(forcedMoment, forced) }
            if visitTick >= 6 && visitTick <= 16 && !visitText.contains("일어나") { return .content }
            if animationSeconds - subjectChangedAt < 1.5 { return .bookmark }
            if visitTick >= 0 && visitTick < Travel.arrive { return visitTick < 1 ? (sideOf(visitSeat) == 1 ? .glanceRight : .glanceLeft) : sideOf(visitSeat) == 1 ? .lookRight : .lookLeft }
            if arrivalTick >= 0 { return Departure.pose(Departure.arrival(arrivalTick)) }
            if sendOffSide != 0 { return sendOffSide < 0 ? (tick / 2 % 2 == 0 ? .sitWaveLeftA : .sitWaveLeftB) : tick / 2 % 2 == 0 ? .sitWaveRightA : .sitWaveRightB }
            if moodSeconds * 4 < lookUntil { return lookSide < 0 ? .lookLeft : .lookRight }
            if moodSeconds < 0.75 && Routine.resting(transitionFrom) { return .recover }
            return focus ? Routine.focusPose(tick, seed: routineSeed) : Routine.studyPose(tick, seed: routineSeed)
        case .dozing: if moodSeconds < 0.75 { return .foldArms }; return Routine.restPose(tick, seed: Self.nameSeed(myName()), restSeconds: moodSeconds, unixSeconds: unixSeconds)
        case .away: return .empty
        case .leaving: return Departure.pose(moodSeconds * 4)
        case .notifying: return tick < 2 ? .stand : tick / 2 % 2 == 0 ? .waveA : .waveB
        }
    }

    /// A seatmate's own moments, keyed by name so each friend keeps to their own rhythm.
    private static func seatSeed(_ seat: Seat) -> Int { nameSeed(seat.name) }
    /// Also picks a desk's bag and sticker, so a friend's screen shows mine the same.
    private static func nameSeed(_ name: String) -> Int { 1 + name.utf16.reduce(0) { $0 + Int($1) } % 211 }

    private func seatMoment(_ seat: Seat) -> Int { !focus && seat.here && !seat.dozing ? Routine.studyMoment(frameCount, seed: Self.seatSeed(seat)) : 0 }

    // Each seatmate works and dozes at their own pace, so no two pets move in lockstep.
    private func seatPose(_ seat: Seat, _ i: Int) -> Sprites.Pose {
        if !seat.here { return .empty }
        if arrivingTicks[i] >= 0 { return Departure.pose(Departure.arrival(arrivingTicks[i])) }
        let seed = Self.seatSeed(seat)
        if seat.dozing { return Routine.restPose(frameCount + seed, seed: seed, restSeconds: restSeconds(i), unixSeconds: unixSeconds) }
        return focus ? Routine.focusPose(frameCount, seed: seed) : Routine.studyPose(frameCount, seed: seed)
    }
    private func restSeconds(_ i: Int) -> Double { restSince[i] < 0 ? 0 : animationSeconds - restSince[i] }

    /// Draws one frame into the current (flipped) graphics context.
    /// `room` false: only the desks, over a classroom that is a layer of its own (Canvas).
    func paint(room: Bool = true) {
        rowShift = 0
        painted += 1
        if painted % 40 == 0 { stamps = stamps.filter { painted - $0.value.used < 40 } }
        if room {
            prepareRoom()
            if !roomKey.isEmpty && roomImage == nil {
                let image = NSImage(size: canvasSize, flipped: true) { [weak self] _ in self?.roomPaint(); return true }
                image.cacheMode = .always
                roomImage = image
            }
            roomImage?.draw(in: NSRect(origin: .zero, size: canvasSize), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        if !roomKey.isEmpty { drawRoomMotion() }

        // Who is at each desk this frame: friends going and coming back, resting, worrying me after ten minutes.
        for i in 0..<Self.maxCells {
            guard let seat = seatNow[i] else { previousSeats[i] = nil; leavingTicks[i] = -1; arrivingTicks[i] = -1; restSince[i] = -1; continue }
            if previousSeats[i]?.id != seat.id { seatLeftAt[i] = -999; leavingTicks[i] = -1; arrivingTicks[i] = -1; departingSeats[i] = nil }
            if let away = previousSeats[i], away.id == seat.id && !away.here && seat.here && !focus { arrivingTicks[i] = 0 }
            if !seat.here { arrivingTicks[i] = -1 }
            if !seat.here || !seat.dozing { restSince[i] = -1 } else if restSince[i] < 0 { restSince[i] = animationSeconds }
            if restSince[i] < 0 { worried[i] = false }
            else if !worried[i] && restSeconds(i) >= 600 && !focus {
                worried[i] = true
                if mood == .studying && visitTick < 0 && outgoingTick < 0 { lookSide = sideOf(i); lookUntil = moodSeconds * 4 + 8 }
                worriedAbout(seat.name, Int(restSeconds(i) / 60))
            }
            if let before = previousSeats[i], before.id == seat.id && before.here && !seat.here && !focus { leavingTicks[i] = 0; departingSeats[i] = before; seatLeftAt[i] = animationSeconds; checkHighFive(i) }
            if seat.here { leavingTicks[i] = -1 }
            previousSeats[i] = seat
        }

        visitorHit = .zero; newsHit = .zero; feedbackHit = .zero
        let visiting = visitTick >= 0
        let outgoing = outgoingTick >= 0
        func sameRow(_ cell: Int) -> Bool { cell >= 0 && cell < Self.maxCells && cellRow[cell] == cellRow[myCell] }
        func shift(_ row: Int) -> CGFloat { CGFloat(row) * rowDrop }
        func sitting(_ cell: Int) -> Bool { cell >= 0 && seatNow[cell].map { $0.here && !$0.dozing } == true }
        let visitRight = sideOf(visitSeat) == 1
        let start = visitSeat >= 0 ? cellX(visitSeat) : -deskWidth / 2
        let arrived = myX + (visitRight ? 1 : -1) * (FriendInteractions.touch(visitText) == 2 ? 18 : 25) * scale // a hug stands right up close
        // A cheer from a desk in my row comes on a folded note; the friend stays in their seat.
        // A thrown note comes the same way: from their desk, or in from the side when they aren't at one.
        let seatIn = sitting(visitSeat)
        let throwingIn = visiting && visitThrown
        let passingIn = throwingIn || visiting && sameRow(visitSeat) && FriendInteractions.passesNote(visitText) && seatIn
        let visitorX = passingIn ? (seatIn ? cellX(visitSeat) : visitRight ? canvasSize.width + deskWidth / 2 : -deskWidth / 2) : start + (arrived - start) * CGFloat(Travel.progress(visitTick))
        let visitorRow = passingIn && seatIn ? rowOf(visitSeat) : myRow // a visitor walks along my row
        let walking = Travel.walking(visitTick)
        let cheering = visiting && !visitText.contains("일어나") && !visitText.contains("같이 공부") && !FriendInteractions.isPat(visitText)
        let pat = visiting && FriendInteractions.isPat(visitText)
        let tapping = visiting && !cheering && !walking && !outgoing && (mood == .studying || mood == .dozing) && (!pat || (visitTick >= 6 && visitTick <= 16))
        let tap = tapping && frameCount % 2 == 0
        let cheeredSeat = Self.cheeredSeat(outgoingTick, outgoingSeat, outgoingText)
        let patting = FriendInteractions.isPat(outgoingText) && sitting(cheeredSeat)
        let retorting = visiting && !visitRetort.isEmpty && visitTick >= 10 && visitTick < 22 && mood == .studying
        let sentRetort = outgoing && !outgoingRetort.isEmpty && outgoingTick >= 10 && outgoingTick < 22 && (outgoingSeat < 0 || sitting(outgoingSeat))
        func hop(_ travel: Double, fromSeat: Bool) -> CGFloat { (Travel.walking(travel) ? CGFloat(abs(sin(travel * .pi))) * scale : 0) - (fromSeat ? CGFloat(Travel.seated(travel)) * 4 * scale : 0) }
        let outSide = sideOf(outgoingSeat)
        let beside = (FriendInteractions.touch(outgoingText) == 2 ? 18 : 25) * scale
        let destination = outgoingSeat >= 0 ? cellX(outgoingSeat) + (outSide < 0 ? beside : -beside) : canvasSize.width - deskWidth / 2
        let seatOut = outgoingSeat >= 0 && seatNow[outgoingSeat]?.here == true
        let throwingOut = outgoing && outgoingThrown && mood == .studying // away from the desk, my pet walks it over
        let passingOut = throwingOut || outgoing && sameRow(outgoingSeat) && mood == .studying && FriendInteractions.passesNote(outgoingText) && seatOut
        let outX = passingOut ? myX : myX + (destination - myX) * CGFloat(Travel.progress(outgoingTick))
        let outRow = passingOut || outgoingSeat < 0 ? myRow : rowOf(outgoingSeat) // my pet walks along the row of the desk it goes to
        let myLamp = mood == .studying && (!outgoing || passingOut) && arrivalTick < 0 && (look.customization?.on("lamp") ?? true)
        let shownPose: Sprites.Pose = outgoing && !passingOut ? .empty : passingOut && outgoingTick < Travel.leave ? (outSide < 0 ? .lookLeft : .lookRight) : myPose
        var effects: [(x: CGFloat, row: Int, moment: Int, phase: Double)] = []

        // Row by row, back first: the front row's heads come just under the back row's desk tops (2026-12-06).
        planMeetings()
        drawAura()
        for row in 0..<rowsShown {
            rowShift = shift(row)
            let mine = row == myRow
            let inRow = (0..<Self.maxCells).filter { seatNow[$0] != nil && cellRow[$0] == row }
            // Whoever walks along this row goes behind its desks.
            if mine && visiting && !passingIn { drawVisitor(visitLook, pose: walking ? .walk : cheering && !FriendInteractions.noFlames(visitText) ? .cheer : tapping ? .reach : .wave, x: visitorX,
                                     hop: hop(visitTick, fromSeat: visitSeat >= 0), mirror: visitRight != (visitTick > Travel.leave), carried: !visitFood.isEmpty && visitTick < Travel.arrive ? visitFood : visitTick < Travel.arrive || visitTick > Travel.leave || FriendInteractions.wakeLevel(visitText) >= 2 ? FriendInteractions.carriedArt(visitText, back: visitTick > Travel.leave) : "", held: !walking && FriendInteractions.wakeLevel(visitText) >= 2) }
            // Wave with the far hand: the near one would be behind the friend I'm visiting.
            if row == outRow && outgoing && !passingOut { drawVisitor(look, pose: Travel.walking(outgoingTick) ? .walk : patting ? .reach : outgoingText.contains("일어나") || outgoingText.contains("같이 공부") || FriendInteractions.noFlames(outgoingText) ? .wave : .cheer, x: outX,
                                     hop: hop(outgoingTick, fromSeat: true), mirror: (destination < myX) != (outgoingTick > Travel.leave), leftHand: true, carried: outgoingTick < Travel.arrive || outgoingTick > Travel.leave || FriendInteractions.wakeLevel(outgoingText) >= 2 ? FriendInteractions.carriedArt(outgoingText, back: outgoingTick > Travel.leave) : "", held: !Travel.walking(outgoingTick) && FriendInteractions.wakeLevel(outgoingText) >= 2) }
            for i in inRow {
                if let departing = seatNow[i], !departing.here && leavingTicks[i] >= 0 { drawDepartureWalker((departingSeats[i] ?? departing).look, origin: cellX(i), tick: leavingTicks[i]) }
                if let coming = seatNow[i], coming.here && arrivingTicks[i] >= 0 && !(visiting && visitSeat == i) { drawDepartureWalker(coming.look, origin: cellX(i), tick: Departure.arrival(arrivingTicks[i]), coming: true) }
            }
            if mine && mood == .leaving { drawDepartureWalker(departureLook ?? look, origin: myX, tick: moodSeconds * 4) }
            else if mine && arrivalTick >= 0 { drawDepartureWalker(look, origin: myX, tick: Departure.arrival(arrivalTick), coming: true) }
            // The row's desks and seated pets cover the visitors walking behind them.
            var lamps: [CGFloat] = []
            for i in inRow {
                guard var seat = seatNow[i] else { continue }
                if leavingTicks[i] >= 0, let snapshot = departingSeats[i] { let (note, standby) = (seat.note, seat.standby); seat = snapshot; seat.here = false; seat.note = note; seat.standby = standby }
                let gone = visiting && visitSeat == i && !passingIn
                let cheered = cheeredSeat == i && seat.here && !seat.dozing
                let towardMe: Sprites.Pose = sideOf(i) < 0 ? .lookRight : .lookLeft
                let pose: Sprites.Pose = gone ? .empty : leavingTicks[i] >= 0 ? Departure.pose(leavingTicks[i])
                    : passingIn && seatIn && visitSeat == i && visitTick < Travel.leave ? towardMe : seatForcedFrame(i) >= 0 && seat.here && !seat.dozing ? Routine.momentPose(seatForced[i].moment, seatForcedFrame(i))
                    : animationSeconds - celebratedAt[i] < 2 && seat.here && !seat.dozing && arrivingTicks[i] < 0 ? .cheer
                    : cheered ? (sentRetort ? towardMe : .content) : seatPose(seat, i)
                let arriving = !gone && arrivingTicks[i] >= 0 ? Departure.arrival(arrivingTicks[i]) : -1
                let seatMomentNow = !gone && leavingTicks[i] < 0 && arriving < 0 ? seatMoment(seat) : 0
                if seatMomentNow > 0 && seatMomentNow != lastSeatMoment[i] { mimic(i, Routine.momentId(seatMomentNow)) }
                lastSeatMoment[i] = seatMomentNow
                let x = cellX(i)
                let lit = seat.here && !seat.dozing && !gone && arriving < 0 && (seat.look.customization?.on("lamp") ?? true)
                if lit { Sprites.drawLampGlow(left: x, top: floorY, scale: scale, lamp: seat.look.customization?.value("lamp") ?? 0, night: night) }
                let seed = Self.seatSeed(seat)
                let seatBlend = blendOf(i).track(pose, animationSeconds * 4)
                let showsFeeling = !focus && !cheered && seatForcedFrame(i) < 0
                drawSeat(i, pose, seat.look, left: x, top: floorY, scale: scale,
                             decor: Sprites.Decor(drink: seat.drink, laptop: seat.laptop, seed: seed, lit: lit, away: !seat.here || arriving >= 0, packed: leavingTicks[i] >= 4 || arriving >= 4, minutes: seat.here ? seat.minutes : -1, studying: seat.here && !seat.dozing, still: focus, tick: frameCount + seed, feeling: seat.feeling, face: showsFeeling ? Feelings.face(frameCount, seed) : 0, flare: showsFeeling && Feelings.flaring(frameCount, seed)), from: seatBlend.from, blend: seatBlend.blend, breath: Routine.breathing(frameCount, seed: seed), blink: Routine.blinking(frameCount, seed: seed))
                if cheered && outgoingRetort.isEmpty && !FriendInteractions.noFlames(outgoingText) { Sprites.drawFlameEyes(left: x, top: floorY, scale: scale, alt: frameCount % 2 == 0) }
                if !gone && leavingTicks[i] < 0 && arriving < 0 { effects.append((x, row, seatMoment(seat), Routine.momentPhase(animationSeconds * 4, seed: seed))) }
                drawNameplate(seat.name, deskX: x, custom: seat.look.customization)
                if arriving >= 0 { drawDepartureProps(seat.look, laptop: seat.laptop, x: x, tick: arriving, sign: false) }
                // An empty desk is where leaving ends (26): the sign, and the bag on its hook while their app is on.
                if !seat.here && !gone { drawDepartureProps(seat.look, laptop: seat.laptop, x: x, tick: leavingTicks[i] >= 0 ? leavingTicks[i] : 26, hung: seat.standby) }
                if !seat.here && !gone && seat.note && (leavingTicks[i] < 0 || leavingTicks[i] >= 18) { Sprites.drawArt("PostIt", left: x + 45 * scale, top: floorY + 23 * scale, scale: scale) }
                if let animal = seat.animal {
                    if let sibling = seat.secondAnimal, seat.here, leavingTicks[i] < 0, arriving < 0, meeting[Self.secondBase + i] == nil { drawAnimal(sibling, deskX: x, seed: seed + 17, mode: seat.dozing ? 1 : 0, who: Self.secondBase + i) }
                    if meeting[i] != nil {} // drawn in front of the row's desks, below
                    else if seat.here && leavingTicks[i] < 0 && arriving < 0 { drawAnimal(animal, deskX: x, seed: seed, mode: seat.dozing ? 1 : 0, who: i) } // it waits while they visit me
                    else if !gone { drawAnimalSpot(animal, deskX: x) }
                }
                if lit { lamps.append(x) }
            }
            if mine {
                if myLamp { lamps.append(myX); Sprites.drawLampGlow(left: myX, top: floorY, scale: scale, lamp: look.customization?.value("lamp") ?? 0, night: night) }
                let myBlend = blendOf(-1).track(shownPose, animationSeconds * 4)
                drawSeat(myCell, shownPose, mood == .leaving ? departureLook ?? look : look, left: myX, top: floorY, scale: scale, alert: tapping && !pat, lift: tap && !pat ? 1 : 0,
                             decor: Sprites.Decor(drink: drink, laptop: mood == .leaving && departureLook != nil ? departureLaptop : laptop, seed: Self.nameSeed(myName()), lit: myLamp, away: mood == .away || mood == .leaving || arrivalTick >= 0, packed: (mood == .leaving && moodSeconds >= 1) || (arrivalTick >= 0 && Departure.arrival(arrivalTick) >= 4), minutes: mood == .studying || mood == .dozing ? studyMinutes : -1, growth: propGrowth, books: propBooks, studying: mood == .studying && arrivalTick < 0, still: focus, cover: coverIndex, tick: frameCount, feeling: feeling, face: emoting ? Feelings.face(tick, routineSeed) : 0, flare: flaring, special: Extras.active("drink")), from: myBlend.from, blend: myBlend.blend, breath: Routine.breathing(tick), blink: Routine.blinking(tick))
                drawDeskExtras()
                if cheering && visitTick >= 6 && visitTick <= 16 && mood == .studying && !outgoing && !visitText.contains("업데이트") && visitRetort.isEmpty && !FriendInteractions.noFlames(visitText) { Sprites.drawFlameEyes(left: myX, top: floorY, scale: scale, alt: frameCount % 2 == 0) }
                // The tapping arm goes over my pet, or only a stub of it would show.
                if tapping {
                    NSGraphicsContext.saveGraphicsState()
                    if visitRight { let t = NSAffineTransform(); t.translateX(by: visitorX + 58 * scale, yBy: 0); t.scaleX(by: -1, yBy: 1); t.concat() }
                    Sprites.draw(layers: Sprites.reachLayers(visitLook, down: tap, touch: FriendInteractions.touch(visitText)), visitLook, left: visitRight ? 0 : visitorX, top: floorY, scale: scale)
                    NSGraphicsContext.restoreGraphicsState()
                }
                drawNameplate(myName(), deskX: myX, custom: look.customization)
                if mood == .leaving { drawDepartureProps(departureLook ?? look, laptop: departureLook == nil ? laptop : departureLaptop, x: myX, tick: moodSeconds * 4) }
                else if arrivalTick >= 0 { drawDepartureProps(look, laptop: laptop, x: myX, tick: Departure.arrival(arrivalTick), sign: false) }
                else if mood == .away { drawDepartureProps(look, laptop: laptop, x: myX, tick: 26, sign: !outgoing) } // my app is on: my bag stays on its hook
                if let own = myAnimal {
                    if let sibling = secondAnimal, myAnimalHere, meeting[Self.secondBase + Self.minePet] == nil { drawAnimal(sibling, deskX: myX, seed: Self.nameSeed(myName()) + 17, mode: mood == .dozing ? 1 : 0, who: Self.secondBase + Self.minePet) }
                    if meeting[Self.minePet] != nil {} // drawn in front of the row's desks, below
                    else if myAnimalHere { drawAnimal(own, deskX: myX, seed: Self.nameSeed(myName()), mode: mood == .dozing ? 1 : 0, who: Self.minePet) }
                    else if mood == .away || mood == .leaving || arrivalTick >= 0 { drawAnimalSpot(own, deskX: myX) }
                } else if eggShown && myAnimalHere {
                    AnimalArt.drawBackdrop(left: myX + CGFloat(AnimalArt.deskX) * scale, top: floorY + CGFloat(AnimalArt.deskY) * scale, scale: scale)
                    Sprites.drawPlain(AnimalArt.eggLayers(unixNow), left: myX + CGFloat(AnimalArt.deskX) * scale, top: floorY + CGFloat(AnimalArt.deskY) * scale, scale: scale)
                }
            }
            if row == outRow && patting {
                NSGraphicsContext.saveGraphicsState()
                let fromRight = destination < myX
                if fromRight { let t = NSAffineTransform(); t.translateX(by: outX + 58 * scale, yBy: 0); t.scaleX(by: -1, yBy: 1); t.concat() }
                Sprites.draw(layers: Sprites.reachLayers(look, down: frameCount % 2 == 0, touch: FriendInteractions.touch(outgoingText)), look, left: fromRight ? 0 : outX, top: floorY, scale: scale)
                NSGraphicsContext.restoreGraphicsState()
            }
            // Pets meeting a neighbour walk in front of the next desk, so they are drawn after all of the row's desks.
            for (who, m) in meeting where m.row == row { drawAnimal(m.pet, deskX: m.deskX, seed: m.seed, mode: 0, who: who) }
            for (who, m) in meeting where m.row == row && m.heart {
                guard let other = meeting[m.partner] else { continue }
                let hy = m.pet.atDesk.art.head[m.frame]?.y ?? 2
                let kind = Animal.meet(unixNow,pair:0).kind
                let a = m.deskX - (who >= Self.secondBase ? CGFloat(Self.siblingGap)*scale : 0), b = other.deskX - (m.partner >= Self.secondBase ? CGFloat(Self.siblingGap)*scale : 0)
                let cx = (a + b) / 2 + CGFloat(AnimalArt.deskX + (m.dx + other.dx) / 2 + AnimalArt.width / 2) * scale
                if kind == 2 || kind == 4 {
                    let x = cx + CGFloat((sin((unixNow.truncatingRemainder(dividingBy:150)-3) * .pi)*7).rounded())*scale
                    let y = floorY+CGFloat(AnimalArt.deskY+AnimalArt.width-4)*scale
                    if kind == 2 {
                        Sprites.color(0xFF7F50).setFill(); NSRect(x:x-2*scale,y:y-3*scale,width:4*scale,height:4*scale).fill()
                        Sprites.color(0xFFFACD).setFill(); NSRect(x:x-scale,y:y-3*scale,width:2*scale,height:scale).fill()
                    } else { NSColor.systemPink.setFill(); for k in 0..<8 { NSRect(x:x+CGFloat(k)*scale,y:y+CGFloat((sin(unixNow*6+Double(k))*2).rounded())*scale,width:scale,height:2*scale).fill() } }
                } else if kind == 0 && Int64((unixNow * 4).rounded(.down)) % 4 != 3 { Sprites.drawHeart(left: cx - 3 * scale, top: floorY + CGFloat(AnimalArt.deskY + hy - 9) * scale, scale: scale) }
            }
            // Pets go out with their owners and come back in with them, in front of the row's desks.
            for i in inRow {
                if leavingTicks[i] >= 0, let going = departingSeats[i]?.animal { drawFollowingAnimal(going, deskX: cellX(i), tick: leavingTicks[i], leaving: true) }
                if let coming = seatNow[i], coming.here, let pet = coming.animal, arrivingTicks[i] >= 0 && !(visiting && visitSeat == i) { drawFollowingAnimal(pet, deskX: cellX(i), tick: Departure.arrival(arrivingTicks[i]), leaving: false) }
            }
            if mine, let follower = myAnimal, mood == .leaving { drawFollowingAnimal(follower, deskX: myX, tick: moodSeconds * 4, leaving: true) }
            else if mine, let returner = myAnimal, arrivalTick >= 0 { drawFollowingAnimal(returner, deskX: myX, tick: Departure.arrival(arrivalTick), leaving: false) }
            // The lamps' light over everything at their desks (but under the next row and the speech bubbles).
            for x in lamps { Sprites.drawLampPool(left: x, top: floorY, scale: scale, night: night) }
        }
        rowShift = shift(myRow)
        if passingIn { drawPassedNote(visitorX, myX, visitTick, thrown: throwingIn, fromShift: shift(visitorRow), toShift: shift(myRow)) }
        if passingOut { drawPassedNote(myX, seatOut ? cellX(outgoingSeat) : outSide < 0 ? -deskWidth / 2 : canvasSize.width + deskWidth / 2, outgoingTick, thrown: throwingOut, fromShift: shift(myRow), toShift: seatOut ? shift(rowOf(outgoingSeat)) : shift(myRow)) }
        effects.append((myX, myRow, moment, Routine.momentPhase(moodSeconds * 4, seed: routineSeed)))

        // Bubbles over the back row; the front row of two hangs its bubbles under its desks, so none hides a face behind.
        func tip(_ row: Int) -> CGFloat { below(row) ? baseFloor + shift(row) + 42 * scale : baseFloor + shift(row) - 2 }
        func say(_ text: String, _ cx: CGFloat, _ row: Int, _ maxWidth: CGFloat, _ fill: NSColor, _ who: Look? = nil) -> CGFloat { drawBubble(text, cx: cx, tipY: tip(row), maxWidth: maxWidth, fill: fill, below: below(row), shape: Self.bubbleShape(who)) }
        let mid = CGFloat(Sprites.dx + 16) * scale
        let narrow = min(canvasSize.width-2,rowsShown > 1 ? deskWidth + deskGap - 14 : max(deskWidth+16,deskWidth+deskGap-6))
        let myFill = PetWindow.meBlue
        var stackRow = myRow
        var edge = tip(myRow) // the far edge of the bubbles at my desk, where the next one stacks
        func next() -> CGFloat { below(stackRow) ? edge + 2 : edge - 2 }
        func offer() { if feedbackOpen != nil && updateText == feedbackText { feedbackHit = lastBubble } }
        if visiting || outgoing {
            if retorting { edge = say(visitRetort, myX + mid, myRow, canvasSize.width - 2, myFill, look) }
            else if sentRetort {
                let at = outgoingSeat < 0 ? myCell : outgoingSeat
                stackRow = rowOf(at)
                edge = say(outgoingRetort, cellX(at) + mid, stackRow, canvasSize.width - 2, .white)
            } else {
                stackRow = visiting ? visitorRow : outRow
                edge = say(visiting ? visitText : outgoingText, (visiting ? (throwingIn && !seatIn ? myX : visitorX) : outX) + mid, stackRow, canvasSize.width - 2, PetWindow.visitYellow)
            }
            if visiting { visitorHit = lastBubble.union(NSRect(x: visitorX + CGFloat(Sprites.dx + 4) * scale, y: baseFloor + shift(visitorRow), width: 24 * scale, height: 36 * scale)) }
            if !updateText.isEmpty { edge = drawBubble(updateText, cx: (outgoing ? outX : myX) + mid, tipY: next(), maxWidth: canvasSize.width - 2, fill: PetWindow.newsMint, below: below(stackRow)); offer() }
        }
        else {
            let murmur = flaring ? Feelings.line(feeling, tick, routineSeed) : ""
            let talk = mood == .dozing ? Routine.sleepTalk(tick, seed: Self.nameSeed(myName()), restSeconds: moodSeconds) : ""
            if mood != .away && (arrivalTick < 0 || !updateText.isEmpty) { edge = say(!updateText.isEmpty ? updateText : sendOffSide != 0 ? "잘 가 !" : forced >= 0 ? (forcedLine.isEmpty ? Routine.line(forcedMoment, forced, laptop: laptop) : forcedLine) : !talk.isEmpty ? talk : moment != 0 ? momentText : !murmur.isEmpty ? murmur : bubbleText(), myX + mid, myRow, updateText.isEmpty ? narrow : canvasSize.width - 2, myFill, updateText.isEmpty ? look : nil); offer() }
            for i in 0..<Self.maxCells {
                if let seat = seatNow[i] { let talk = seat.here && seat.dozing ? Routine.sleepTalk(frameCount, seed: Self.seatSeed(seat), restSeconds: restSeconds(i)) : ""; _ = say(leavingTicks[i] >= 0 && leavingTicks[i] < 18 ? "다녀올게요!" : !talk.isEmpty ? talk : seat.text,
                                                    cellX(i) + (seat.here || leavingTicks[i] >= 0 ? mid : 34 * scale), rowOf(i), narrow, .white, seat.look) }
            }
            let news = newsText() // over the empty desk too: friends starting is news even when I'm not studying
            if news != shownNews { shownNews = news; newsShownAt = animationSeconds }
            // Flashes yellow for its first three seconds, so a glance away doesn't miss it.
            let flash = animationSeconds - newsShownAt < 3 && frameCount / 2 % 2 == 0
            if !news.isEmpty { edge = drawBubble(news, cx: myX + mid, tipY: next(), maxWidth: canvasSize.width - 2, fill: flash ? PetWindow.visitYellow : PetWindow.newsMint, below: below(stackRow)); newsHit = lastBubble }
        }
        // Under a front-row desk there is no room for the note: it opens over my head, hiding the back row until read.
        (noteHit, replyHit, nextHit) = note.map { drawNote($0, cx: myX + mid, bottom: below(stackRow) ? baseFloor + shift(myRow) - 4 : edge - 4) } ?? (.zero, .zero, .zero)
        bellHit = .zero
        // Not while the friend is still at my desk saying it, nor over an open note.
        if note == nil && unreadNotes > 0 && visitTick < 0 {
            // Blinks white and yellow until opened: gentler than the news flash, but hard to miss for long.
            _ = drawBubble((unreadNotes == 1 ? FriendInteractions.noteArrived : "쪽지 \(unreadNotes)장이 도착했어요 !!") + "\n눌러서 확인", cx: myX + mid, tipY: next(), maxWidth: canvasSize.width - 2, fill: frameCount / 3 % 2 == 0 ? PetWindow.visitYellow : .white, below: below(stackRow))
            bellHit = lastBubble
        }
        // 능이 and 포비: hearts while one visits the other, and now and then from each other's desk.
        rowShift = shift(myRow)
        if visitTick >= Travel.arrive && visitTick <= Travel.leave && FriendInteractions.isLove(visitText) { drawHearts(myX, visitTick - Travel.arrive, column: visitRight ? 44 : 16) }
        if outgoingTick >= Travel.arrive && outgoingTick <= Travel.leave && FriendInteractions.isLove(outgoingText) && outgoingSeat >= 0 { rowShift = shift(rowOf(outgoingSeat)); drawHearts(cellX(outgoingSeat), outgoingTick - Travel.arrive, column: outSide < 0 ? 44 : 16) }
        for i in 0..<Self.maxCells {
            guard let partner = seatNow[i] else { continue }
            rowShift = shift(rowOf(i))
            if !focus && partner.here && FriendInteractions.isCouple(myName(), partner.name) { drawHearts(cellX(i), Double(frameCount % 480)) }
            if animationSeconds - celebratedAt[i] < 3 { drawSparkles(cellX(i), (animationSeconds - celebratedAt[i]) * 4) }
        }
        // Over the bubbles, so a bubble never hides them.
        for effect in effects where effect.moment > 0 {
            rowShift = shift(effect.row)
            if Routine.effect(effect.moment) == "butterfly" { drawButterfly(effect.x, effect.phase) }
            if Routine.effect(effect.moment) == "hearts" { drawHearts(effect.x, effect.phase) }
        }
        if !focus, highFiveSeat >= 0, animationSeconds - highFiveAt < 3 {
            let t = animationSeconds - highFiveAt, unit = scale / 2
            let mid = (myX + cellX(highFiveSeat) + deskWidth) / 2
            rowShift = shift(myRow)
            let y = floorY - 10 * scale, gap = CGFloat(max(0, 0.4 - t) / 0.4) * 14 * unit
            Sprites.drawPlain([Sprites.Layer(AnimalArt.hand(1),0,0)],left:mid - 24 * unit - gap,top:y,scale:unit)
            Sprites.drawPlain([Sprites.Layer(AnimalArt.hand(1, flipped:true),0,0)],left:mid + gap,top:y,scale:unit)
            if t >= 0.4 {
                drawSparkles(mid - 30 * scale, (t - 0.4) * 6)
                drawLine("짝 !",font:PixelTheme.font(5 * scale),color:PetWindow.ink,
                         in:NSRect(x:mid - 12 * scale,y:y - 8 * scale,width:24 * scale,height:7 * scale))
            }
        }
        rowShift = 0
        drawQuickButtons()
        drawMenuButton(edge)
    }

    private func drawQuickButtons() {
        quickHits.removeAll(keepingCapacity: true)
        guard note == nil, hoveredCell >= 0, hoveredCell != myCell, seatNow[hoveredCell] != nil else { return }
        let labels = quickLabels(hoveredCell), font = PixelTheme.font(3.4 * scale)
        let widths = labels.map { ceil(textWidth($0, font)) + 3 * scale }
        var x = cellX(hoveredCell) + deskWidth - widths.reduce(0, +) - CGFloat(max(0, labels.count - 1)) * scale - 2 * scale
        let y = baseFloor + CGFloat(rowOf(hoveredCell)) * rowDrop + 30 * scale
        for (index, label) in labels.enumerated() {
            let rect = NSRect(x:x,y:y,width:widths[index],height:6 * scale)
            PixelTheme.raised(rect,face:hoveredQuick == index ? 0xFFCB4C : 0xFFF6E2,lip:2,flipped:true)
            drawLine(label,font:font,color:PetWindow.ink,in:rect.offsetBy(dx:0,dy:-1))
            quickHits.append(rect); x += widths[index] + scale
        }
    }

    private func drawDepartureWalker(_ actor: Look, origin: CGFloat, tick: Double, coming: Bool = false) {
        guard tick>=18 && tick<26 else {return}
        let x=origin-(origin+deskWidth)*CGFloat(Departure.walk(tick))
        drawVisitor(actor,pose:.walk,x:x,hop:CGFloat(abs(sin(tick * .pi)))*scale,mirror:false,eyes:coming ? "Right" : "Left") // the bag stays on its hook
    }
    /// `hung`: the bag stays on its hook once packed (the app is on); without it the desk ends bare.
    /// `sign`: arriving has no sign to pick up. Windows: DrawDepartureProps.
    private func drawDepartureProps(_ actor: Look, laptop: Bool, x: CGFloat, tick: Double, hung: Bool = true, sign: Bool = true) {
        if tick>=4 && tick<10 {let p=Departure.item(tick,laptop);NSGraphicsContext.saveGraphicsState();NSRect(x:x,y:0,width:deskWidth,height:floorY+20*scale).clip();Sprites.drawPackingItem(actor,laptop:laptop,left:x+CGFloat(p.0)*scale,top:floorY+CGFloat(p.1)*scale,scale:scale,turn:Departure.ease((tick-4)/3));NSGraphicsContext.restoreGraphicsState()}
        if tick<12 || hung {let bag=Departure.bag(tick);Sprites.drawBag(actor,left:x+CGFloat(bag.0)*scale,top:floorY+CGFloat(bag.1)*scale,scale:scale,open:tick>=5 && tick<10)}
        if tick>=2 && tick<12 {let target=Departure.hand(tick,laptop);Sprites.drawPackingReach(actor,left:x,top:floorY,scale:scale,targetX:Int(target.0.rounded()),targetY:Int(target.1.rounded()),leftHand:target.0<28)}
        if tick>=12 && sign {drawAwaySign(x,lift:CGFloat(Departure.signLift(tick)));if tick<16 {Sprites.drawPackingReach(actor,left:x,top:floorY,scale:scale,targetX:34,targetY:Int((20-Departure.signLift(tick)).rounded()))}}
    }
    private func drawAwaySign(_ x: CGFloat, lift: Double = 0) {
        let height = 18
        let top = floorY + (CGFloat(27 - height) - CGFloat(lift)) * scale
        let antialias = NSGraphicsContext.current?.shouldAntialias ?? true
        NSGraphicsContext.current?.shouldAntialias = false
        let grid = Array(Sprites.art("AwaySign").suffix(height))
        let left = 23 // the middle of the desk to the right of the nameplate
        for (y, row) in grid.enumerated() {
            for (col, c) in row.enumerated() where c != "." {
                (c == "k" ? PetWindow.wood : c == "d" ? PetWindow.floorWood : c == "u" ? Sprites.color(0xFFF9E7) : Sprites.color(0xFFF1B8)).setFill()
                NSRect(x: x + CGFloat(left + col) * scale, y: top + CGFloat(y) * scale, width: scale, height: scale).fill()
            }
        }
        NSGraphicsContext.current?.shouldAntialias = antialias
        drawLine("자리 비움", font: .systemFont(ofSize: 3.5 * scale, weight: .bold), color: PetWindow.ink,
                 in: NSRect(x: x + CGFloat(left + 1) * scale, y: top + scale, width: 20 * scale, height: 9 * scale))
    }

    /// Flutters in from the right (phase 0..12 of the moment), rests on the head with its
    /// wings mostly shut, and flies off up and away from phase 20.
    private func drawButterfly(_ deskX: CGFloat, _ phase: Double) {
        let small = scale / 2
        var x = deskX + 28 * scale - 8.5 * small, y = floorY + 7 * scale - 12 * small
        var folded = Int(phase * 2) % 2 == 0
        if phase < 12 {
            let away = CGFloat(1 - phase / 12)
            x += away * 16 * scale
            y -= away * (6 + 2 * CGFloat(sin(phase * 1.6))) * scale
        } else if phase < 20 {
            folded = Int(phase) % 4 != 0
        } else {
            let gone = CGFloat((phase - 20) / 4)
            x += gone * 14 * scale
            y -= gone * 12 * scale
        }
        Sprites.drawButterfly(left: x, top: y, scale: small, folded: folded)
    }

    /// The folded note: lifted off one desk, over the gap, onto the next, and read there until tick 10.
    /// Thrown: quicker, in a high lob, from as far as the edge of the window.
    /// `fromShift`, `toShift`: the rows' floors below the back row's, for a throw from one row to the other.
    private func drawPassedNote(_ fromDesk: CGFloat, _ toDesk: CGFloat, _ tick: Double, thrown: Bool, fromShift: CGFloat, toShift: CGFloat) {
        if tick < 1 || tick > 10 { return }
        let t = thrown ? CGFloat(min(1, (tick - 1) / 3)) : CGFloat(Departure.ease((tick - 1) / 4)) // a throw flies at an even pace
        let x = fromDesk + (toDesk - fromDesk) * t + CGFloat(Sprites.dx + 14) * scale
        let rowTop = baseFloor + fromShift + (toShift - fromShift) * t
        Sprites.drawArt("Folded", left: x.rounded(), top: (rowTop + (22 - sin(t * .pi) * (thrown ? 20 : 6)) * scale).rounded(), scale: scale)
    }

    /// Three sparkles rising off a desk over three seconds (phase in ticks).
    private func drawSparkles(_ deskX: CGFloat, _ phase: Double) {
        for i in 0..<3 {
            let t = phase - Double(i * 2)
            if t < 0 || t > 8 { continue }
            Sprites.drawArt("Sparkle", left: deskX + CGFloat(18 + i * 9) * scale, top: floorY + CGFloat(12 - Int((t * 1.2).rounded())) * scale - CGFloat(i % 2 * 3) * scale, scale: scale)
        }
    }

    /// Little hearts rising one after another beside the head.
    private func drawHearts(_ deskX: CGFloat, _ phase: Double, column: Int = 38) {
        let small = scale / 2
        for i in 0..<4 {
            let t = phase - Double(i * 5)
            if t < 0 || t > 10 { continue }
            Sprites.drawHeart(left: deskX + CGFloat(column + i % 2 * 3) * scale + CGFloat(sin(t * 1.2)) * small,
                              top: floorY + 20 * scale - CGFloat(t * 1.8) * scale, scale: small)
        }
    }
    /// `eyes`: where someone walking looks, the way they go (`mirror` turns them round).
    private func drawVisitor(_ actor: Look, pose: Sprites.Visiting, x: CGFloat, hop: CGFloat, mirror: Bool, leftHand: Bool = false, carried: String = "", held: Bool = false, eyes: String = "Right") {
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: 0, y: 0, width: canvasSize.width, height: canvasSize.height).clip()
        if mirror { let t = NSAffineTransform(); t.translateX(by: x + 58 * scale, yBy: 0); t.scaleX(by: -1, yBy: 1); t.concat() }
        Sprites.draw(layers: Sprites.visitor(actor, pose, alt: frameCount % 2 == 0, leftHand: leftHand, eyes: pose == .walk ? eyes : "Open"), actor, left: mirror ? 0 : x, top: floorY - hop, scale: scale)
        if !carried.isEmpty { Sprites.drawCarried(actor, art: carried, left: mirror ? 0 : x, top: floorY - hop, scale: scale, held: held, shake: held ? frameCount % 2 : 0) }
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Lines (split on "\n") in a rounded box whose tail points down at `cx`. Returns the
    /// box's top, so another bubble can stack above it. `below`: the box hangs under the tip, its tail
    /// pointing up, and the box's bottom comes back instead.
    @discardableResult
    /// Someone's chosen bubble shape (`bubble` slot): "", cloud, memo, heart or board (Windows: BubbleShape).
    static func bubbleShape(_ who: Look?) -> String { who?.customization?.worn("bubble")?["shape"] as? String ?? "" }

    private func drawBubble(_ text: String, cx: CGFloat, tipY: CGFloat, maxWidth: CGFloat, fill: NSColor, below: Bool = false, shape: String = "") -> CGFloat {
        lastBubble = .zero
        if text.isEmpty { return tipY }
        let key: [AnyHashable] = ["bubble", text, cx, tipY, maxWidth, fill, below, shape, textFactor, canvasSize.width]
        stamped(key, area: lastBubble.union(NSRect(x: cx, y: tipY, width: 1, height: 1)).insetBy(dx: -16, dy: -16)) {
            paintBubble(text, cx: cx, tipY: tipY, maxWidth: maxWidth, fill: fill, below: below, shape: shape)
        }
        if lastBubble == .zero { lastBubble = stamps[key]?.bubble ?? .zero } else { stamps[key]?.bubble = lastBubble }
        return below ? lastBubble.maxY : lastBubble.minY
    }

    /// What looks the same frame after frame (a bubble, a nameplate) is painted once and then copied, a pixel for a pixel
    /// (Windows: Stamped). Only from the second frame on: a picture that keeps moving is never worth keeping.
    private struct Stamp { var area: NSRect, used: Int, image: CGImage? = nil, at = CGRect.zero, to = CGAffineTransform.identity, bubble = NSRect.zero }
    private var stamps = [[AnyHashable]: Stamp]()
    private(set) var painted = 0
    private func stamped(_ key: [AnyHashable], area: @autoclosure () -> NSRect, _ paint: () -> Void) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return paint() }
        guard var stamp = stamps[key] else { paint(); stamps[key] = Stamp(area: area(), used: painted); return }
        stamp.used = painted
        let to = cg.userSpaceToDeviceSpaceTransform, bitmap = cg.bitsPerPixel > 0
        // A context that doesn't tell the screen's real pixels would leave the copies blurred.
        if !bitmap, let view = contentView, hypot(to.a, to.b) < view.convertToBacking(NSSize(width: 1, height: 1)).width * 0.99 { return paint() }
        if stamp.image == nil || stamp.to != to {
            stamp.to = to
            stamp.at = stamp.area.applying(to).insetBy(dx: -1, dy: -1).integral
            let wanted = cg.colorSpace ?? colorSpace?.cgColorSpace, space = wanted?.model == .rgb ? wanted! : CGColorSpace(name: CGColorSpace.sRGB)!
            guard let on = CGContext(data: nil, width: Int(stamp.at.width), height: Int(stamp.at.height), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return paint() }
            if !bitmap { on.setShouldSmoothFonts(false) } // as on the clear window itself
            on.translateBy(x: -stamp.at.minX, y: -stamp.at.minY)
            on.concatenate(to)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: on, flipped: true)
            paint()
            NSGraphicsContext.restoreGraphicsState()
            stamp.image = on.makeImage()
        }
        stamps[key] = stamp
        guard let image = stamp.image else { return paint() }
        cg.saveGState()
        cg.concatenate(to.inverted())
        cg.interpolationQuality = .none
        cg.draw(image, in: stamp.at)
        cg.restoreGState()
    }

    private func paintBubble(_ text: String, cx: CGFloat, tipY: CGFloat, maxWidth: CGFloat, fill: NSColor, below: Bool, shape: String) {
        let lines = text.components(separatedBy: "\n")
        let factor = textFactor
        let font = NSFont.boldSystemFont(ofSize: (text == Self.updateMessage ? 12 : 13) * factor)
        let lineHeight: CGFloat = 18 * factor
        let w = min(maxWidth, (lines.map { textWidth($0, font) }.max() ?? 0) + 22)
        let h = CGFloat(lines.count) * lineHeight + 10
        let tailHeight: CGFloat = 6
        let left = max(1, min(cx - w / 2, canvasSize.width - 1 - w))
        let box = NSRect(x: left, y: below ? tipY + tailHeight : tipY - tailHeight - h, width: w, height: h)
        lastBubble = box
        Self.drawBubbleFrame(box, cx:cx, tipY:tipY, fill:fill, below:below, shape:shape)
        let board = shape == "board"
        for (i, line) in lines.enumerated() {
            let width = textWidth(line,font)
            let fitted = width > box.width - 12 ? NSFont.boldSystemFont(ofSize:max(9,font.pointSize * (box.width - 12)/width)) : font
            drawLine(line, font: fitted, color: board ? .white : PetWindow.ink,
                     in: NSRect(x: box.minX + 6, y: box.minY + 5 + CGFloat(i) * lineHeight, width: box.width - 12, height: lineHeight))
        }
    }

    private static let bubbleOrnaments = Dictionary(uniqueKeysWithValues:
        Customization.categories.first { $0.key == "bubble" }!.art.compactMap { art -> (String, [String:Any])? in
            guard art["edge"] != nil, let shape = art["shape"] as? String else { return nil }
            return (shape, art)
        })

    private static func drawBubbleFrame(_ box: NSRect, cx: CGFloat, tipY: CGFloat, fill: NSColor, below: Bool, shape: String) {
        // A chalkboard piece is dark with white words; a meaningful fill (blue = mine, yellow = a note) moves to its frame.
        let board = shape == "board", plain = fill.isEqual(NSColor.white)
        let inside = board ? NSColor(srgbRed: 0x2F / 255.0, green: 0x5D / 255.0, blue: 0x50 / 255.0, alpha: 1) : fill
        let ornament = bubbleOrnaments[shape]
        let accent = (ornament?["edge"] as? String).flatMap { Int($0.dropFirst(),radix:16) }.map { Sprites.color($0) }
        let edge = accent ?? (board ? (plain ? NSColor(srgbRed: 0x8B / 255.0, green: 0x5E / 255.0, blue: 0x3C / 255.0, alpha: 1) : fill) : shape == "heart" ? NSColor(srgbRed: 0xF0 / 255.0, green: 0x5A / 255.0, blue: 0x8C / 255.0, alpha: 1) : PetWindow.ink)
        let width: CGFloat = board || shape == "heart" ? 2.5 : 1.5
        let radius = shape == "memo" || board ? 0.5 : shape == "cloud" ? box.height / 2 : min(box.height / 2, CGFloat(ornament?["radius"] as? Int ?? 12))

        let border = ornament?["border"] as? String ?? ""
        let outline = borderPath(box, max(1, radius), border)
        outline.lineWidth = width
        inside.setFill()
        outline.fill()
        edge.setStroke()
        if border == "dash" { outline.setLineDash([3 * width, 2 * width], count: 2, phase: 0) }
        outline.stroke()
        if border == "double" {
            let inner = NSBezierPath(roundedRect: box.insetBy(dx: 3, dy: 3), xRadius: max(1, radius - 3), yRadius: max(1, radius - 3)); inner.lineWidth = 1; inner.stroke()
        }
        let root = below ? box.minY + 1 : box.maxY - 1
        if shape == "cloud" {
            // Overlapping puffs from one rounded end to the other, and a trail of two little puffs instead of a pointed tail.
            let r: CGFloat = 5, from = box.minX + box.height / 2, span = max(0, box.width - box.height), n = max(1, Int((span / 9).rounded()))
            NSRect(x: from, y: box.minY - 1, width: span, height: 4).fill()
            for k in 0...n {
                let px = from + span * CGFloat(k) / CGFloat(n), puff = NSRect(x: px - r, y: box.minY - r * 0.6, width: 2 * r, height: 2 * r)
                NSBezierPath(ovalIn: puff).fill()
                let arc = NSBezierPath(); arc.appendArc(withCenter: NSPoint(x: puff.midX, y: puff.midY), radius: r, startAngle: 180, endAngle: 360); arc.lineWidth = width; arc.stroke()
            }
            for (t, pr) in [(CGFloat(0.35), CGFloat(3.5)), (0.8, 2.2)] {
                let py = root + (tipY - root) * t, dot = NSBezierPath(ovalIn: NSRect(x: cx - pr, y: py - pr, width: 2 * pr, height: 2 * pr))
                dot.lineWidth = width; dot.fill(); dot.stroke()
            }
        } else {
            let tail = NSBezierPath()
            tail.move(to: NSPoint(x: cx - 6, y: root))
            tail.line(to: NSPoint(x: cx, y: tipY))
            tail.line(to: NSPoint(x: cx + 6, y: root))
            tail.lineWidth = width
            tail.fill()
            if border == "spike" || border == "wave" { // the tail starts at the tips of the teeth; those behind it go
                let lip = root + (below ? -3 : 3)
                NSRect(x: cx - 6, y: min(root, lip), width: 12, height: 4).fill()
                tail.removeAllPoints(); tail.move(to: NSPoint(x: cx - 6, y: lip)); tail.line(to: NSPoint(x: cx, y: tipY)); tail.line(to: NSPoint(x: cx + 6, y: lip))
                tail.fill()
            }
            tail.stroke()
        }
        if let ornament {
            let grid = Customization.grid(ornament), unit: CGFloat = 1.45
            Sprites.drawPlain([Sprites.Layer(grid,0,0)],left:box.maxX-CGFloat(grid[0].count)*unit,top:box.minY-2,scale:unit)
        }
        if shape == "memo" { // a folded top-right corner
            let f: CGFloat = 7
            NSColor(white: 0, alpha: 70.0 / 255).setFill()
            let fold = NSBezierPath(); fold.move(to: NSPoint(x: box.maxX - f, y: box.minY)); fold.line(to: NSPoint(x: box.maxX, y: box.minY + f)); fold.line(to: NSPoint(x: box.maxX - f, y: box.minY + f)); fold.close(); fold.fill()
            let crease = NSBezierPath(); crease.move(to: NSPoint(x: box.maxX - f, y: box.minY)); crease.line(to: NSPoint(x: box.maxX - f, y: box.minY + f)); crease.line(to: NSPoint(x: box.maxX, y: box.minY + f)); crease.lineWidth = width; crease.stroke()
        }
        if shape == "heart" { // a small heart on the top-right corner
            edge.setFill()
            let hx = box.maxX - 4, hy = box.minY - 1, s: CGFloat = 4
            NSBezierPath(ovalIn: NSRect(x: hx - s, y: hy - s / 2, width: s, height: s)).fill()
            NSBezierPath(ovalIn: NSRect(x: hx, y: hy - s / 2, width: s, height: s)).fill()
            let point = NSBezierPath(); point.move(to: NSPoint(x: hx - s, y: hy + 0.1 * s)); point.line(to: NSPoint(x: hx + s, y: hy + 0.1 * s)); point.line(to: NSPoint(x: hx, y: hy + 1.2 * s)); point.close(); point.fill()
        }
    }

    /// The edge of a bubble with a `border` (tools/art-display.cjs): teeth or waves all the way round, stairs at the corners, or a ticket's two bites (Windows: BorderPath).
    private static func borderPath(_ b: NSRect, _ r: CGFloat, _ border: String) -> NSBezierPath {
        var points: [NSPoint] = []
        switch border {
        case "spike", "wave":
            // Round the box clockwise from its top-left, `s` along it: side k, then the corner after it.
            let w = b.width - 2 * r, h = b.height - 2 * r, quarter = .pi * r / 2, round = 2 * (w + h) + 4 * quarter
            let teeth = max(8, Int((round / (border == "spike" ? 7 : 9)).rounded())), fine = border == "spike" ? 2 : 6
            let corners = [NSPoint(x: b.minX + r, y: b.minY + r), NSPoint(x: b.maxX - r, y: b.minY + r), NSPoint(x: b.maxX - r, y: b.maxY - r), NSPoint(x: b.minX + r, y: b.maxY - r)]
            for i in 0..<(teeth * fine) {
                var s = round * CGFloat(i) / CGFloat(teeth * fine)
                let reach = r + 3 * (border == "spike" ? CGFloat(i % 2) : sin(.pi * CGFloat(i % fine) / CGFloat(fine)))
                for k in 0..<4 {
                    let side = k % 2 == 0 ? w : h, a = CGFloat(k - 1) * .pi / 2
                    if s <= side { points.append(NSPoint(x: corners[k].x + reach * cos(a) - s * sin(a), y: corners[k].y + reach * sin(a) + s * cos(a))); break }
                    s -= side
                    if s <= quarter || k == 3 { let at = corners[(k + 1) % 4]; points.append(NSPoint(x: at.x + reach * cos(a + s / r), y: at.y + reach * sin(a + s / r))); break }
                    s -= quarter
                }
            }
        case "pixel":
            let u: CGFloat = 3, l = b.minX, t = b.minY, e = b.maxX, o = b.maxY
            let corners: [(CGFloat, CGFloat)] = [(l + 2 * u, t), (e - 2 * u, t), (e - 2 * u, t + u), (e - u, t + u), (e - u, t + 2 * u), (e, t + 2 * u),
                (e, o - 2 * u), (e - u, o - 2 * u), (e - u, o - u), (e - 2 * u, o - u), (e - 2 * u, o), (l + 2 * u, o),
                (l + 2 * u, o - u), (l + u, o - u), (l + u, o - 2 * u), (l, o - 2 * u), (l, t + 2 * u), (l + u, t + 2 * u), (l + u, t + u), (l + 2 * u, t + u)]
            points = corners.map { NSPoint(x: $0.0, y: $0.1) }
        case "ticket":
            let bite: CGFloat = 4, turns = (0...12).map { CGFloat($0) * .pi / 12 }
            points = [NSPoint(x: b.minX, y: b.minY), NSPoint(x: b.maxX, y: b.minY)] + turns.map { NSPoint(x: b.maxX - bite * sin($0), y: b.midY - bite * cos($0)) }
                + [NSPoint(x: b.maxX, y: b.maxY), NSPoint(x: b.minX, y: b.maxY)] + turns.map { NSPoint(x: b.minX + bite * sin($0), y: b.midY + bite * cos($0)) }
        default: return NSBezierPath(roundedRect: b, xRadius: r, yRadius: r)
        }
        let path = NSBezierPath(); path.move(to: points[0])
        for point in points.dropFirst() { path.line(to: point) }
        path.close(); return path
    }

    static func drawDisplayStyle(_ slot: String, look: Look, in area: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect:area).addClip()
        let fit = min(area.width / 90, area.height / 57)
        let transform = NSAffineTransform()
        transform.translateX(by:area.midX - 45*fit,yBy:area.midY - 28.5*fit)
        transform.scale(by:fit); transform.concat()
        let font = NSFont.boldSystemFont(ofSize:12)
        if slot == "plate" {
            drawNameplateStyle("내 자리", face:NSRect(x:9,y:22,width:72,height:19), font:font, scale:3, custom:look.customization)
        } else {
            let shape = bubbleShape(look), box = NSRect(x:10,y:15,width:70,height:27)
            drawBubbleFrame(box,cx:45,tipY:49,fill:.white,below:false,shape:shape)
            drawLine("공부 중",font:font,color:shape == "board" ? .white : ink,in:box)
        }
    }

    /// A friend's note, bottom at `bottom`: a yellow post-it written in pen, tilted a little, its
    /// corner folded over, with 답장하기 under the sender and 다음 쪽지 beside it when another follows. Returns where
    /// clicking takes it down, and the two buttons.
    private func drawNote(_ n: (to: String, body: String, from: String, more: Bool), cx: CGFloat, bottom: CGFloat) -> (NSRect, NSRect, NSRect) {
        let hand = Self.noteFont(24 * textFactor), small = Self.noteFont(20 * textFactor)
        let w = min(canvasSize.width - 12, 210 * textFactor), pad: CGFloat = 14, strip: CGFloat = 10, fold: CGFloat = 16
        let line = ceil(small.ascender - small.descender + small.leading)
        let ink = Sprites.color(0x2B3A6E) // ballpoint blue
        // The pen's own space is 0.3em against syllables of about 0.65em, so words looked far apart: each space is kerned
        // to 0.22em, a syllable's share of the bubbles' system font space (2026-12-05). Windows: DrawNote.
        func penned(_ s: String) -> NSAttributedString {
            let text = NSMutableAttributedString(string: s, attributes: [.font: hand, .foregroundColor: ink])
            for (i, c) in s.utf16.enumerated() where c == 0x20 { text.addAttribute(.kern, value: -0.08 * hand.pointSize, range: NSRange(location: i, length: 1)) }
            return text
        }
        // Lines break between words, and a lone "!" or "?" stays with the word before it.
        var rows: [String] = []
        for word in n.body.split(separator: " ").map(String.init) {
            if let last = rows.last, word.allSatisfy({ $0.isPunctuation }) || penned(last + " " + word).size().width <= w - 2 * pad { rows[rows.count - 1] = last + " " + word } else { rows.append(word) }
        }
        let text = penned(rows.joined(separator: "\n"))
        let wrap = w - pad - 4 // slack past the rows' own width: a row that just fits must not wrap again inside a word
        let body = ceil(text.boundingRect(with: NSSize(width: wrap, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil).height)
        let button = NSSize(width: ceil(textWidth("답장하기", small)) + 12, height: line + 4)
        let h = strip + 6 + line + body + line + 6 + button.height + 4 + line + 10
        let box = NSRect(x: max(6, min(cx - w / 2, canvasSize.width - 6 - w)), y: bottom - h, width: w, height: h)
        NSGraphicsContext.saveGraphicsState()
        let turn = NSAffineTransform(); turn.translateX(by: box.midX, yBy: box.midY); turn.rotate(byDegrees: -3); turn.translateX(by: -w / 2, yBy: -h / 2); turn.concat()
        func paper(_ dx: CGFloat, _ dy: CGFloat) -> NSBezierPath {
            let p = NSBezierPath(); p.move(to: NSPoint(x: dx, y: dy))
            for (x, y) in [(w, 0), (w, h - fold), (w - fold, h), (0, h)] { p.line(to: NSPoint(x: x + dx, y: y + dy)) }
            p.close(); return p
        }
        NSColor(srgbRed: 70 / 255, green: 50 / 255, blue: 0, alpha: 55 / 255).setFill(); paper(3, 4).fill()
        NSGradient(starting: Sprites.color(0xFFF6A8), ending: Sprites.color(0xFFEA7E))?.draw(in: paper(0, 0), angle: 90)
        NSColor(srgbRed: 150 / 255, green: 110 / 255, blue: 0, alpha: 28 / 255).setFill(); NSBezierPath(rect: NSRect(x: 0, y: 0, width: w, height: strip)).fill()
        let back = NSBezierPath(); back.move(to: NSPoint(x: w, y: h - fold)); back.line(to: NSPoint(x: w - fold, y: h)); back.line(to: NSPoint(x: w - fold, y: h - fold)); back.close()
        Sprites.color(0xE9D05C).setFill(); back.fill()
        let y = strip + 6
        let closeNote = NSRect(x: w - pad - 23, y: y, width: 23, height: line)
        drawLine("To. " + n.to, font: small, color: ink, in: NSRect(x: pad, y: y, width: closeNote.minX - pad, height: line), align: .left)
        text.draw(in: NSRect(x: pad, y: y + line, width: wrap, height: body + 1))
        drawLine("From. " + n.from, font: small, color: ink, in: NSRect(x: pad, y: y + line + body, width: w - pad - fold, height: line), align: .right)
        let reply = NSRect(x: pad, y: y + line + body + line + 6, width: button.width, height: button.height)
        let nextWidth = ceil(textWidth("다음 쪽지", small)) + 12
        let next = n.more ? NSRect(x: w - fold - nextWidth, y: reply.minY, width: nextWidth, height: button.height) : .zero // right edge with From's
        var reactions: [NSRect] = [], x = pad
        for (i, mark) in FriendInteractions.reactions.enumerated() {
            let r = NSRect(x:x,y:reply.maxY + 4,width:ceil(textWidth(mark,small)) + 6,height:line)
            let active = reactionHits.indices.contains(i) && hoveredNoteButton == reactionHits[i]
            NSColor.white.withAlphaComponent(active ? 1 : 0.55).setFill(); r.fill()
            drawLine(mark,font:small,color:i == 0 ? Sprites.color(0xC83E61) : ink,in:r)
            reactions.append(r); x += r.width + 6
        }
        for (rect, label, previousHit) in [(reply, "답장하기", replyHit), (next, "다음 쪽지", nextHit), (closeNote, "✕", closeNoteHit)] where !rect.isEmpty {
            if !previousHit.isEmpty && previousHit == hoveredNoteButton {
                NSColor.white.setFill(); rect.fill()
            } else if label != "✕" {
                Sprites.color(0xFFFDF4).setFill(); rect.fill()
            }
            if label != "✕" { ink.setStroke(); let edge = NSBezierPath(rect: rect); edge.lineWidth = 1.5; edge.stroke() }
            drawLine(label, font: small, color: ink, in: rect, align: .center)
        }
        NSGraphicsContext.restoreGraphicsState()
        // The buttons in view coordinates: the same turn as the paper, then their bounding boxes.
        func hit(_ r: NSRect) -> NSRect {
            if r.isEmpty { return .zero }
            let corners = [NSPoint(x: r.minX, y: r.minY), NSPoint(x: r.maxX, y: r.minY), NSPoint(x: r.maxX, y: r.maxY), NSPoint(x: r.minX, y: r.maxY)].map { turn.transform($0) }
            return NSRect(x: corners.map(\.x).min()!, y: corners.map(\.y).min()!, width: corners.map(\.x).max()! - corners.map(\.x).min()!, height: corners.map(\.y).max()! - corners.map(\.y).min()!)
        }
        reactionHits = reactions.map(hit)
        closeNoteHit = hit(closeNote)
        return (box, hit(reply), hit(next))
    }

    /// A wooden nameplate standing on the left end of the desk top, like on a teacher's desk.
    static let deskExtras = [
            ["...p...", "..pwp..", "...k...", ".kkkkk.", ".krrFk.", ".krrFk.", ".kkkkk."],
            [".....k.", "....D..", "...D...", "..D....", "kkkkkkk", "k0ddd0k", ".kkkkk."],
            [".r..pp.", "rwrpwp.", ".r585..", "..8585.", ".kwwwk.", ".k666k.", ".k666k.", ".kkkkk."],
            ["..F.r..", ".rwrwr.", "5FrBrF5", ".58p85.", "..ppp..", "..kFk..", ".krFrk."],
            ["..kkk..", ".kpppk.", ".kpmpk.", ".kpmwk.", ".kpmpk.", ".kpppk.", ".kkkkk.", "..m.m.."],
            [".rr.rr.", "..rrr..", "kkkrkkk", "kpprppk", "kkkrkkk", "kFFrFFk", "kFFrFFk", "kkkkkkk"]
    ]
    private func drawDeskExtras() {
        let scent = Extras.active("scent"), cheer = Extras.active("cheer")
        if (1...3).contains(scent) {
            let grid = Self.deskExtras[scent - 1]
            Sprites.draw(layers: [Sprites.Layer(grid,9,29 - grid.count)], look, left:myX,top:floorY,scale:scale)
            if !focus && scent != 3 {
                let rise = Int(animationSeconds * 3) % 5
                NSColor.white.withAlphaComponent(CGFloat(185 - rise * 26)/255).setFill()
                NSRect(x:myX + CGFloat(12 + rise % 2) * scale, y:floorY + CGFloat(20 - rise) * scale, width:scale, height:scale * 2).fill()
            }
        }
        if (1...3).contains(cheer) {
            Sprites.draw(layers:[Sprites.Layer(Self.deskExtras[cheer+2],43,30)],look,left:myX,top:floorY,scale:scale)
        }
    }
    private func drawAura() {
        let effect = Extras.active("aura")
        if effect == 0 { return }
        Self.drawAura(effect,focus ? 0 : animationSeconds,NSRect(x:0,y:boardSpace,width:canvasSize.width,height:canvasSize.height-boardSpace),scale)
    }
    /// 1 petals drifting down, 2 fireflies floating and blinking, 3 snow crystals. Scattered by hash (Windows: DrawAura).
    static func drawAura(_ effect: Int,_ t: Double,_ area: NSRect,_ scale: CGFloat) {
        let w = max(1,Int(area.width/scale)), h = max(1,Int(area.height/scale))
        func fill(_ color: Int,_ alpha: CGFloat,_ x: Int,_ y: Int,_ wide: Int,_ high: Int) {
            Sprites.color(color).withAlphaComponent(alpha).setFill()
            NSRect(x:area.minX+CGFloat(x)*scale,y:area.minY+CGFloat(y)*scale,width:CGFloat(wide)*scale,height:CGFloat(high)*scale).fill(using:.sourceOver)
        }
        for i in 0..<24 {
            let sway = Int((sin(t*0.8+Double(i))*4).rounded(.down))
            let fall = Int((t*(effect == 2 ? -1.2 : Double(4+i%3))).rounded(.down))
            let x = ((Int(Sprites.hash(Int64(i*2+1))%UInt32(w))+sway)%w+w)%w
            let y = ((Int(Sprites.hash(Int64(i*2+2))%UInt32(h))+fall)%h+h)%h
            if effect == 1 {
                fill(0xff9fb8,1,x,y,2,1); fill(0xffd3df,1,(i+Int(t*2))%2 == 0 ? x+1 : x,y-1,1,1)
            } else if effect == 2 {
                let lit = sin(t*2+Double(i)*1.7) > -0.3
                if lit { fill(0xffe27a,0.35,x-1,y,3,1); fill(0xffe27a,0.35,x,y-1,1,3) }
                fill(lit ? 0xfff3a8 : 0xc9b458,1,x,y,1,1)
            } else {
                if i%3 == 0 { fill(0xa9d3ec,1,x-1,y,3,1); fill(0xa9d3ec,1,x,y-1,1,3) }
                fill(0xffffff,1,x,y,1,1)
            }
        }
    }
    private func drawNameplate(_ name: String, deskX: CGFloat, custom: Customization? = nil) {
        if name.isEmpty { return }
        let plate = custom?.worn("plate") == nil ? 0 : custom!.value("plate")
        stamped(["plate", name, deskX, floorY, nameFactor, plate], area: NSRect(x: deskX - 4 * scale, y: floorY + 10 * scale, width: 30 * scale, height: 24 * scale)) {
            paintNameplate(name, deskX: deskX, custom: custom)
        }
    }
    private func paintNameplate(_ name: String, deskX: CGFloat, custom: Customization?) {
        let font = NSFont.boldSystemFont(ofSize: 3.4 * scale * nameFactor)
        // Between the desk's left edge and the person's hand (cols 1..16).
        let maxName: CGFloat = min(20,15 * nameFactor)
        let w = min(maxName * scale, max(8 * scale, textWidth(name, font) + 3 * scale))
        let x = deskX + scale + (maxName * scale - w) / 2
        let labelHeight = max(5 * scale, font.ascender - font.descender + 2)
        let face = NSRect(x: x, y: floorY + 29 * scale - labelHeight, width: w, height: labelHeight)
        Self.drawNameplateStyle(name, face:face, font:font, scale:scale, custom:custom)
    }

    private static func drawNameplateStyle(_ name: String, face: NSRect, font: NSFont, scale: CGFloat, custom: Customization?) {
        // A chosen border (`plate`) keeps the shape and changes the colours, with a mark on the two top corners.
        let plate = custom?.worn("plate"), colors = plate?["colors"] as? [String: String]
        func pick(_ key: String, _ usual: NSColor) -> NSColor { colors?[key].map { Sprites.color(Int($0.dropFirst(), radix: 16) ?? 0) } ?? usual }
        pick("top", PetWindow.plateTop).setFill()
        NSRect(x: face.minX + scale / 2, y: face.minY - scale, width: face.width - scale, height: scale + 1).fill()
        pick("face", PetWindow.plateFace).setFill()
        face.fill()
        PetWindow.ink.setStroke()
        NSBezierPath(rect: face).stroke()
        if let mark = plate?["mark"] as? String {
            for mx in [face.minX + scale, face.maxX - 2 * scale] {
                let my = face.minY + scale, u = scale / 2
                (mark == "star" ? NSColor(srgbRed: 1, green: 0xE2 / 255.0, blue: 0x7A / 255.0, alpha: 1) : NSColor.white).setFill()
                NSRect(x: mx - u, y: my, width: 3 * u, height: u).fill(); NSRect(x: mx, y: my - u, width: u, height: 3 * u).fill() // a plus: a star's or a flower's four points
                if mark == "flower" { NSColor(srgbRed: 1, green: 0xC9 / 255.0, blue: 0x3C / 255.0, alpha: 1).setFill(); NSRect(x: mx, y: my, width: u, height: u).fill() }
            }
        }
        if let rows = plate?["icon"] as? [String], let first = rows.first {
            let u = scale / 2
            for x in [face.minX - u, face.maxX + u - CGFloat(first.count) * u] { Sprites.drawSwatch(rows, left: x, top: face.minY - 2 * u, scale: u) }
        }
        drawLine(name, font: font, color: pick("text", PetWindow.plateText), in: face)
    }

    /// The classroom hardly changes, so it is painted once and reused until something in it does:
    /// the board's text, the sky, the scene, or a cloud moving on (one column every six seconds).
    func prepareRoom() {
        guard let (title, lines) = board() else {
            if !roomKey.isEmpty { roomKey = ""; roomSerial += 1 }
            windowGlass = .zero; roomPaint = {}; roomImage = nil
            return
        }
        let now = clock()
        let drift = Int(now.timeIntervalSince1970 / 6) % 100000
        let swing = look.customization.map { $0.on("clock") && $0.value("clock") == 1 } ?? false
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let season = Self.seasonNow(now), sky = Self.skyAt(now), scene = windowScene
        let key = "\(canvasSize)|\(title)|\(lines)|\(sky)|\(season)|\(scene)|\(weatherIndex)|\(drift)|\(swing ? 0 : minute)|\(boardFactor)|\(Calendar.current.startOfDay(for: now))"
        if key == roomKey { return }
        roomKey = key; roomSerial += 1; roomImage = nil
        windowGlass = windowRect() ?? .zero
        roomPaint = { [weak self] in self?.drawClassroom(title, lines, withClock: !swing, sky: sky, season: season, scene: scene, drift: drift) }
    }
    /// What moves in the classroom: the swinging clock, and the weather behind the glass.
    private func drawRoomMotion() {
        let now = clock(), season = Self.seasonNow(now), sky = Self.skyAt(now), scene = windowScene
        if look.customization.map({ $0.on("clock") && $0.value("clock") == 1 }) ?? false { drawWallClock(now, look) }
        if windowGlass == .zero { return }
        // Whatever the season blows past the glass, behind the desks and in front of the view.
        NSGraphicsContext.saveGraphicsState()
        windowGlass.insetBy(dx: 2 * scale, dy: 2 * scale).clip()
        let passing = skyNow(now)
        let underwater = scene == 9
        if underwater || passing.weather == 1 {
            let area = windowGlass.insetBy(dx: 2 * scale, dy: 2 * scale)
            if underwater {
                Sprites.color([0x00ffff,0x6a5acd,0xffffff,0x40e0d0][passing.weather]).withAlphaComponent(0.165).setFill()
                area.fill()
            }
            Sprites.color(0xdbf7ff).withAlphaComponent(0.61).setFill()
            let h = max(1,Int(area.height / scale)), w = max(1,Int(area.width / scale))
            for i in 0..<(underwater ? 8 + 5 * passing.weather : 20) {
                let rise = Int((focus ? 0 : animationSeconds) * Double(underwater ? 4 + i % 3 : -1))
                let x = area.minX + CGFloat(i * 31 % w) * scale
                let y = area.maxY - CGFloat(((rise + i * 19) % h + h) % h) * scale
                NSRect(x:x,y:y,width:scale,height:scale).fill()
                if underwater || i % 2 == 0 { NSRect(x:x+scale,y:y-scale,width:scale,height:scale).fill() }
            }
        }
        if !underwater {
            if passing.weather == 2 || season != 3 {
                Sprites.drawParticles(Int(windowGlass.width / scale), Int(windowGlass.height / scale), sky: sky, season: passing.weather == 2 ? 3 : season, t: animationSeconds, left: windowGlass.minX, top: windowGlass.minY, scale: scale)
            }
            Sprites.drawWeather(Int(windowGlass.width / scale), Int(windowGlass.height / scale), weather: passing.weather, kind: passing.kind, phase: passing.phase, t: animationSeconds, left: windowGlass.minX, top: windowGlass.minY, scale: scale, frame: windowFrame)
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private var liveLeftHangingBottom: CGFloat = 0
    private func drawWallClock(_ now: Date, _ look: Look, leftBottom: CGFloat? = nil) {
        let top = max(boardSpace + 22,leftBottom ?? liveLeftHangingBottom)
        if let c = look.customization { c.drawClock(look, 9, top, 2, now) }
        else { let date = Calendar.current.dateComponents([.hour, .minute], from: now); Sprites.drawClock(date.hour ?? 0, date.minute ?? 0, left: 9, top: top, scale: 2) }
    }

    /// The classroom behind the desks: a wall with a chalkboard (one line per person, so it
    /// grows), wainscoting and a wooden floor, all on one rounded card.
    /// All of the room inside `bounds`; with `fill` a part of it that covers them, where 0...1 says which part from left and top.
    func drawClassroomPreview(_ wearing: Look, in bounds: NSRect, view: Int? = nil, seated: Bool = false, fill: NSPoint? = nil) {
        let (title, lines) = board() ?? ("공부 친구", [])
        let now = clock()
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        drawClassroom(title, lines, withClock: true, sky: Self.skyAt(now), season: Self.seasonNow(now),
                      scene: view ?? windowScene, drift: Int(now.timeIntervalSince1970 / 6) % 100000, wearing: wearing, into: bounds, seated: seated, fill: fill)
    }
    /// The part of the room a choice changes, for its card. A theme shows its wall above its floor (Windows: RoomPicture).
    func roomPicture(_ size: NSSize, _ wearing: Look, _ slot: String) -> NSImage {
        NSImage(size: size, flipped: true) { [self] _ in
            let wall = slot == "theme" ? (size.height * 0.7).rounded(.down) : size.height
            let x: CGFloat = slot == "wallLeft" ? 0 : ["wall", "theme", "hangingPlant"].contains(slot) ? 1 : 0.5
            func part(_ top: CGFloat, _ height: CGFloat, _ y: CGFloat) {
                drawClassroomPreview(wearing, in: NSRect(x: 0, y: top, width: size.width, height: height), fill: NSPoint(x: x, y: y))
            }
            part(0, wall, slot == "board" || slot == "corner" ? 0 : slot == "floor" ? 1 : 0.4)
            if wall < size.height { part(wall, size.height - wall, 1) }
            return true
        }
    }

    private func drawClassroom(_ title: String, _ lines: [String], withClock: Bool, sky: Int, season: Int, scene: Int, drift: Int, wearing: Look? = nil, into bounds: NSRect? = nil, seated: Bool = false, fill: NSPoint? = nil) {
        var look = wearing ?? self.look
        if let source = look.customization, let defaults = source.worn("theme")?["defaults"] as? [String:Int] {
            let copy = source.copy()
            for (key,value) in defaults where copy.slots[key] != nil && (!copy.on(key) || copy.value(key) == 0) && copy.slots[key]?.locked != true {
                copy.slots[key] = Customization.Choice(enabled:true,value:value)
            }
            look = look.withCustomization(copy)
        }
        func themed(_ part: String) -> NSColor? { look.customization?.themeColor(part) }
        let columns = lines.count >= 4 ? 2 : 1
        let shownLines = CGFloat((lines.count + columns - 1) / columns)
        let boardBottom = boardSpace - 18
        let titleLines = title.components(separatedBy: "\n")
        let boardTop = boardBottom - ((shownLines + CGFloat(titleLines.count)) * boardLine + 32)
        let card = NSRect(x: 2, y: boardTop - 14, width: canvasSize.width - 4, height: canvasSize.height - (rowsShown > 1 ? spill : 0) - 2 - (boardTop - 14))

        if let bounds, let ctx = NSGraphicsContext.current?.cgContext {
            bounds.clip()
            let at = fill ?? NSPoint(x: 0.5, y: 0.5)
            let seen = fill == nil ? card : card.insetBy(dx: 5, dy: 5) // a filled card keeps clear of the round corners
            let ratio = fill == nil ? min(bounds.width / seen.width, bounds.height / seen.height)
                : max(bounds.width / min(seen.width, 316), bounds.height / seen.height) // a wide classroom shows one seat's worth
            ctx.translateBy(x: bounds.minX + (bounds.width - seen.width * ratio) * at.x, y: bounds.minY + (bounds.height - seen.height * ratio) * at.y)
            ctx.scaleBy(x: ratio, y: ratio)
            ctx.translateBy(x: -seen.minX, y: -seen.minY)
        }
        let cardPath = NSBezierPath(roundedRect: card, xRadius: 14, yRadius: 14)
        (themed("wall") ?? PetWindow.wall).setFill()
        cardPath.fill()
        NSGraphicsContext.saveGraphicsState()
        cardPath.addClip()
        // Wainscoting under a lit rail, its panels marked off every twelve pixels.
        let railTop = floorY + 20 * scale
        let theme = look.customization?.worn("theme")
        if let motif = theme?["motif"] as? Int {
            (themed("shade") ?? PetWindow.wainscotShade).withAlphaComponent(0.17).setFill()
            var y=boardSpace
            while y<railTop {
                var x=card.minX
                while x<card.maxX {
                    func mark(_ dx:CGFloat,_ dy:CGFloat,_ w:CGFloat,_ h:CGFloat) {
                        NSRect(x:x+dx*scale,y:y+dy*scale,width:w*scale,height:h*scale).fill(using:.sourceOver)
                    }
                    switch motif {
                    case 1: mark(0,0,1,12);mark(0,0,12,1)
                    case 2: mark(0,0,12,1);mark(0,6,12,1);mark(3,0,1,6);mark(9,6,1,6)
                    case 3: mark(2,3,5,1);mark(4,1,1,5);mark(10,9,1,1)
                    case 4: mark(2,2,2,2);mark(8,8,2,2)
                    case 5: mark(4,0,1,12);mark(6,0,1,12)
                    default: mark(1,4,5,1);mark(6,5,6,1);mark(0,5,1,1)
                    }
                    x += 12*scale
                }
                y += 12*scale
            }
        }
        (themed("wainscot") ?? PetWindow.wainscot).setFill()
        NSRect(x: card.minX, y: railTop, width: card.width, height: card.height).fill()
        (themed("rail") ?? PetWindow.wainscotRail).setFill()
        NSRect(x: card.minX, y: railTop, width: card.width, height: scale).fill()
        (themed("shade") ?? PetWindow.wainscotShade).setFill()
        NSRect(x: card.minX, y: railTop + scale, width: card.width, height: scale).fill()
        var panel = card.minX + 6 * scale
        while panel < card.maxX { NSRect(x: panel, y: railTop + 2 * scale, width: max(1, scale / 2), height: 13 * scale).fill(); panel += 12 * scale }
        let floorTop = floorY + 35 * scale
        Customization.drawFloor(NSRect(x:card.minX,y:floorTop,width:card.width,height:card.maxY-floorTop),scale,look.customization?.on("floor") == true,fill:themed("floor"),seam:themed("seam"),tile:look.customization?.floorTile)
        // The room's lights go down at night so the desk lamps show; the window and garland stay bright.
        Sprites.color([0x181c3a,0xffd092,0xffffe1,0xff8a5d][sky]).withAlphaComponent([0.376,0.165,0.047,0.224][sky]).setFill()
        card.fill(using: .sourceOver)
        Sprites.color(0xfff7d8).withAlphaComponent(sky == 0 ? 0.047 : 0.11).setFill()
        let count = theme?["beams"] as? Int ?? 3
        for i in 0..<count {
            let x = card.minX + card.width * (0.23 + CGFloat(i) * 0.54 / CGFloat(count))
            let w = card.width * 0.35 / CGFloat(count)
            let skew = card.width * (sky == 1 ? 0.08 : sky == 3 ? -0.08 : 0)
            let ray=NSBezierPath()
            ray.move(to:NSPoint(x:x,y:railTop));ray.line(to:NSPoint(x:x+w,y:railTop))
            ray.line(to:NSPoint(x:x+w+skew,y:card.maxY));ray.line(to:NSPoint(x:x+skew,y:card.maxY))
            ray.close();ray.fill()
        }
        let leftBottom = drawWindow(sky: sky, season: season, scene: scene, drift: drift, look: look)
        if bounds == nil { liveLeftHangingBottom = leftBottom }
        if withClock { drawWallClock(clock(), look, leftBottom:leftBottom) }
        if seated {
            let decor=Sprites.Decor(drink:.mug,laptop:Settings.get("laptop")=="1",seed:7,lit:true,clock:Sprites.sheetClock,still:true)
            Sprites.draw(.writeA,look,left:card.midX-30*scale,top:floorY,scale:scale,decor:decor)
        }
        NSGraphicsContext.restoreGraphicsState()
        cardPath.lineWidth = 1
        Sprites.color(0xC9B89A).setStroke()
        cardPath.stroke()

        let frame = NSRect(x: 18, y: boardTop, width: canvasSize.width - 36, height: boardBottom - boardTop)
        let slate = frame.insetBy(dx: 5, dy: 5)
        // Square wooden corners, lit along the top like everything else in the room.
        PetWindow.ink.setFill()
        frame.insetBy(dx: -max(1, scale / 3), dy: -max(1, scale / 3)).fill()
        (look.customization?.boardColor("wood") ?? PetWindow.wood).setFill()
        frame.fill()
        (look.customization?.boardColor("woodLit") ?? PetWindow.woodLit).setFill()
        NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: max(1, scale / 2)).fill()
        (look.customization?.boardColor("slate") ?? PetWindow.slate).setFill()
        slate.fill()
        (look.customization?.boardColor("woodDark") ?? PetWindow.woodDark).setFill()
        NSRect(x: frame.minX + 20, y: frame.maxY - 2, width: frame.width - 40, height: 5).fill()
        if let trim = look.customization { Sprites.draw(layers: trim.layers("corner"), look, left:frame.minX - 4, top:frame.minY - 8, scale:2) }
        let trayTop = frame.maxY - 2
        PetWindow.chalk.setFill()
        NSRect(x: frame.maxX - 58, y: trayTop - 2, width: 13, height: 2).fill()
        Sprites.color(0xF7D774).setFill()
        NSRect(x: frame.maxX - 40, y: trayTop - 2, width: 9, height: 2).fill()
        Sprites.color(0x4A4F5C).setFill()
        NSRect(x: frame.minX + 30, y: trayTop - 4, width: 18, height: 4).fill()
        Sprites.color(0xC8AD86).setFill()
        NSRect(x: frame.minX + 30, y: trayTop - 4, width: 18, height: 1).fill()

        let faint = PetWindow.chalk.withAlphaComponent(150.0 / 255)
        let textX = slate.minX + 10
        let textW = slate.width - 20
        let date = Self.boardDate(clock())
        let cornerFont = NSFont.boldSystemFont(ofSize: 11 * boardFactor)
        let cornerW = min(textW * 0.4, textWidth(date, cornerFont))
        for (n, header) in titleLines.enumerated() {
            drawLine(header, font: .boldSystemFont(ofSize: (n == 0 && titleLines.count > 1 ? 19 : 14) * boardFactor), color: n == 0 ? PetWindow.chalk : faint,
                     in: NSRect(x: textX, y: slate.minY + 6 + CGFloat(n) * boardLine, width: n == 0 ? textW - cornerW - 6 : textW, height: boardLine), align: .center)
        }
        // The corner: today's date. Clicks still switch rooms.
        drawLine(date, font: cornerFont, color: faint, in: NSRect(x: textX + textW - cornerW, y: slate.minY + 4, width: cornerW, height: boardLine / 2), align: .right)
        // Each column left-aligned and centred as a block, so lines of any length start together; a friend
        // whose app is on gets a green dot in front (user, 2026-11-20). Windows: DrawClassroom.
        let cellWidth = textW / CGFloat(columns)
        let font = NSFont.systemFont(ofSize: 16 * boardFactor)
        let bare = { (line: String) in line.hasPrefix(Room.standbyMark) ? String(line.dropFirst(Room.standbyMark.count)) : line }
        let gutter: CGFloat = lines.contains { $0.hasPrefix(Room.standbyMark) } ? 13 * boardFactor : 0
        for c in 0..<columns {
            let column = lines.indices.filter { $0 % columns == c }
            guard !column.isEmpty else { continue }
            let width = min(cellWidth, gutter + (column.map { ceil((bare(lines[$0]) as NSString).size(withAttributes: [.font: font]).width) + 2 }.max() ?? 0))
            let left = textX + CGFloat(c) * cellWidth + (cellWidth - width) / 2
            for i in column {
                let row = NSRect(x: left + gutter, y: slate.minY + CGFloat(titleLines.count) * boardLine + 10 + CGFloat(i / columns) * boardLine, width: width - gutter, height: boardLine)
                if lines[i].hasPrefix(Room.standbyMark) {
                    let d = 8 * boardFactor
                    PetWindow.standbyGreen.setFill()
                    NSBezierPath(ovalIn: NSRect(x: left + (gutter - d) / 2, y: row.midY - d / 2, width: d, height: d)).fill()
                }
                let text = bare(lines[i])
                let color = text.hasSuffix("째 노는 중") ? PetWindow.chalk.withAlphaComponent(0.73) : text.contains(" · 쉬는 중") ? Sprites.color(0xF8E1AE) : PetWindow.chalk
                drawLine(text, font: font, color: color, in: row, align: .left)
            }
        }
    }
    private static let standbyGreen = Sprites.color(0x7CE88A)

    /// The kind of sky at an hour: 0 night, 1 dawn, 2 day, 3 sunset. Dawn and sunset get an
    /// hour each; the rest of the day is a blue sky, in every season.
    static func skyAt(_ time: Date) -> Int {
        let hour = Calendar.current.component(.hour, from: time)
        return hour < 5 || hour >= 19 ? 0 : hour == 5 ? 1 : hour < 18 ? 2 : 3
    }

    /// The season of a date: 0 spring (Mar–May), 1 summer, 2 autumn, 3 winter (Dec–Feb).
    static func seasonAt(_ time: Date) -> Int {
        let s = Calendar.current.component(.month, from: time) % 12 / 3
        return s == 0 ? 3 : s - 1
    }

    /// The classroom's window, a little narrower than the wall: the hour's sky and the season's tree.
    private func windowRect() -> NSRect? {
        let cardWidth = canvasSize.width - 4
        let wallWidth = cardWidth - 28, wallHeight = floorY + 18 * scale - boardSpace - 10
        let w = Int(wallWidth * 0.72 / scale), h = Int(wallHeight / scale)
        guard w >= 20, h >= 16 else { return nil }
        return NSRect(x: (2 + 14 + (wallWidth - CGFloat(w) * scale) / 2).rounded(.down), y: boardSpace + 10, width: CGFloat(w) * scale, height: CGFloat(h) * scale)
    }
    private func drawWindow(sky: Int, season: Int, scene: Int, drift: Int, look: Look) -> CGFloat {
        guard let glass = windowRect() else { return 0 }
        Sprites.drawWindow(Int(glass.width / scale), Int(glass.height / scale), sky: sky, season: season, left: glass.minX, top: glass.minY, scale: scale, scene: scene, drift: drift, frame: frameFor(look,scene))
        if weatherIndex == 1 && scene != 9 { Sprites.color(0xb8cde2).withAlphaComponent(0.19).setFill(); glass.insetBy(dx: 2*scale,dy: 2*scale).fill() }
        Sprites.drawMonthDecor(Int(glass.width / scale), sky: sky, season: season, month: Calendar.current.component(.month, from: clock()), left: glass.minX, top: glass.minY, scale: scale)
        return look.customization?.drawWindowDecor(look, glass, pixel: scale) ?? 0
    }
    static func seasonNow(_ now: Date) -> Int {
        let stored = Int(Settings.get("season")) ?? -1
        return (0..<4).contains(stored) ? stored : seasonAt(now)
    }

    private var sceneIndex = Int(Settings.get("windowScene")) ?? -1
    private var weatherIndex = min(3, max(0, Int(Settings.get("windowWeather")) ?? 0))
    private var viewKey: String?
    private var selectedViews = [Int]()
    var windowScene: Int {
        let key = Extras.get("views")
        if key != viewKey {
            viewKey = key
            selectedViews = key.split(separator: ",").compactMap { Int($0) }.filter { (0..<Sprites.windowScenes).contains($0) }
            if selectedViews.isEmpty { selectedViews = Array(0..<min(11,Sprites.windowScenes)) }
            if !selectedViews.contains(sceneIndex) { sceneIndex = selectedViews[0] }
        }
        return sceneIndex
    }
    private func frameFor(_ wearing:Look,_ view:Int) -> Int { wearing.customization?.worn("theme")?["frame"] as? Int ?? view % Sprites.windowFrames }
    var windowFrame: Int { frameFor(look,windowScene) }

    // ---- Mouse ----------------------------------------------------------------------

    fileprivate func mouseDown(_ event: NSEvent, at p: NSPoint) {
        if event.modifierFlags.contains(.control) {
            showMenu(event)
            return
        }
        dragFrom = NSEvent.mouseLocation; pressedAt = p
        dragOrigin = frame.origin
        dragged = false
    }

    fileprivate func mouseDragged() {
        guard let from = dragFrom else { return }
        let now = NSEvent.mouseLocation
        if abs(now.x - from.x) + abs(now.y - from.y) > 3 { dragged = true }
        if dragged {
            let area = NSScreen.screens.first(where: { $0.frame.contains(now) })?.visibleFrame ?? NSScreen.main!.visibleFrame
            setFrameOrigin(Self.clampDesk(NSPoint(x: dragOrigin.x + now.x - from.x, y: dragOrigin.y + now.y - from.y), area: area, size: frame.size, deskTop: displayedDeskTop))
        }
    }

    fileprivate func mouseUp(at p: NSPoint) {
        guard dragFrom != nil else { return }
        dragFrom = nil
        if dragged {
            remember("position", "\(Int(frame.origin.x)),\(Int(frame.origin.y))")
            return
        }
        if menuHit.contains(pressedAt) { if menuHit.contains(p) { menuClicked() }; return } // pressed and let go on it, never the desk under it
        if let opened = note, ([noteHit, closeNoteHit, replyHit, nextHit] + reactionHits).contains(where: { $0.contains(p) }) {
            let reaction = reactionHits.firstIndex { $0.contains(p) }
            let replyTo = replyHit.contains(p) ? note?.from : nil
            let next = nextHit.contains(p) && note?.more == true
            note = nil
            if mood == .away && visitTick < 0 && outgoingTick < 0 && !keptUp && !next { fading = true } // nothing else kept the empty desk up
            wake(); redraw()
            if let reaction { noteReacted(opened.from, FriendInteractions.reactions[reaction]) }
            else if let replyTo { noteReplyClicked(replyTo) }
            if next { noteNextClicked() }
            return
        }
        if hoveredCell >= 0, let i = quickHits.firstIndex(where: { $0.contains(p) }) { quickClicked(hoveredCell, i); return }
        if bellHit.contains(p) { noteBellClicked(); return }
        if visitTick >= 0 && visitorHit.contains(p) { visitorClicked(); return }
        if feedbackHit.contains(p), let open = feedbackOpen { feedbackUntil = 0; redraw(); open(); return }
        if newsHit.contains(p) { newsClicked(); return }
        if canSwitchRoom() && hitBoard(p) { boardClicked(); return }
        // A pet before the desk it sits at: a pat must not pause my study.
        let who = animalUnder(p)
        if who >= 0 { if who == Self.myEgg { eggClicked() } else { patAnimal(who) }; return }
        let cell = cellUnder(p)
        if cell >= 0 {
            if cell != myCell { seatClicked(cell) }
            else if mood == .away { awayClicked() }
            else { petClicked() }
            return
        }
        // Grant a wish before changing scenes.
        if windowGlass.contains(p) { if skyNow(clock()).kind == 5 { showFeedback("별똥별에 소원 빌었다 ✨\n" + Self.wishes[Int(clock().timeIntervalSince1970 / 3600) % Self.wishes.count]) }; nextSeason() }
    }

    fileprivate func hover(at p: NSPoint?) {
        let button = note == nil ? NSRect.zero : ([closeNoteHit, replyHit, nextHit] + reactionHits).first { rect in p.map { rect.contains($0) } ?? false } ?? .zero
        let quick = p.flatMap { point in quickHits.firstIndex { $0.contains(point) } } ?? -1
        let cell = quick >= 0 ? hoveredCell : p.map { cellUnder($0) } ?? -1
        let menu = p.map { menuHit.contains($0) } ?? false
        let shown = p.map { cell == myCell || menuShown && menuReach.contains($0) } ?? false
        if button != hoveredNoteButton || cell != hoveredCell || quick != hoveredQuick || menu != hoveredMenu || shown != menuShown {
            hoveredMenu = menu; menuShown = shown; hoveredNoteButton = button; hoveredCell = cell; hoveredQuick = quick; redraw()
        }
        let clickable = menu || p.map { point in
            feedbackHit.contains(point) || (note != nil && noteHit.contains(point)) || bellHit.contains(point) || windowGlass.contains(point)
            || newsHit.contains(point) || (canSwitchRoom() && hitBoard(point)) || cell >= 0 || animalUnder(point) >= 0
        } ?? false
        if clickable { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
    }

    // ---- Desk pets (2026-12-05) -----------------------------------------------------------

    /// Mine, from settings; nil with none chosen or with 책상에 펫 두기 off.
    var secondAnimal: Animal?
    var myAnimal: Animal?
    /// No pet chosen yet: an egg waits at its spot.
    var eggShown = false
    /// animalUnder: my pet and my egg, after the desks' cells.
    static let minePet = PetWindow.maxCells, myEgg = PetWindow.maxCells + 1, secondBase = PetWindow.maxCells + 2
    /// Someone patted a pet (each desk's, then mine), Unix seconds: it is happy for a moment, on this screen only.
    private var pattedAt = Array(repeating: -99.0, count: PetWindow.secondBase + PetWindow.maxCells + 1)
    /// Pats in a row on each, and when the last run of them set off its trick.
    private var patRun = Array(repeating: 0, count: PetWindow.secondBase + PetWindow.maxCells + 1)
    private var trickAt = Array(repeating: -99.0, count: PetWindow.secondBase + PetWindow.maxCells + 1)
    private static let siblingGap = 29
    private var unixNow: Double { clock().timeIntervalSince1970 }
    /// My pet is at the desk while I am: studying, resting, or standing up to tell me something. On a visit it waits there.
    private var myAnimalHere: Bool { (mood == .studying || mood == .dozing || mood == .notifying) && arrivalTick < 0 }

    /// a in its desk outfit. Out on a stroll its cushion stays behind (and no longer lifts it).
    private func animalPose(_ a: Animal, seed: Int, mode: Int, who: Int) -> (pet: Animal, frame: String, dx: Int, left: Bool, bowl: Bool, food: Bool, twinkle: Int) {
        let t = unixNow
        var pet = a.atDesk
        var pose = Animal.pose(t, seed: seed, mode: mode, sinceFed: t - Double(pet.fedAt), sincePat: t - pattedAt[who], hungry: pet.hunger(Int64(t)) == 2, focus: focus)
        let owner = who >= Self.secondBase ? who - Self.secondBase : who
        let hasSibling = owner == Self.minePet ? secondAnimal != nil : seatNow[owner]?.secondAnimal != nil
        if pose.dx != 0 && hasSibling {
            pose.dx = pose.dx * 3 / 2
            if who >= Self.secondBase { pose.dx = -pose.dx; if pose.frame.hasPrefix("walk") { pose.left.toggle() } }
        }
        if let met = meeting[who] { pose = (met.frame, met.dx, met.left) }
        if t - trickAt[who] >= 0 && t - trickAt[who] < 2 && !pose.frame.hasPrefix("eat") { pose.frame = Int64((t * 4).rounded(.down)) % 2 == 0 ? "actA" : "actB"; pose.left = false }
        let eating = pose.frame.hasPrefix("eat")
        if pose.dx != 0 || pose.frame.hasPrefix("walk") { pet = pet.with("bed", 0) }
        return (pet, pose.frame, pose.dx, pose.left, eating || pose.frame == "lie", eating, focus || !pet.sparkles ? 0 : Animal.twinkle(t, seed: seed))
    }
    /// This frame's meetings between neighbouring pets (Animal.meet): who → where it walks, and its partner (Windows: PlanMeetings).
    private var meeting: [Int: (dx: Int, frame: String, left: Bool, heart: Bool, partner: Int, row: Int, deskX: CGFloat, seed: Int, pet: Animal)] = [:]
    private func planMeetings() {
        meeting = [:]
        if focus { return }
        let t = unixNow, m = Animal.meet(unixNow, pair:0)
        guard !m.frame.isEmpty else { return }
        var free: [(who: Int, row: Int, column: Int, deskX: CGFloat, seed: Int, pet: Animal)] = []
        func consider(_ who: Int, _ cell: Int, _ seed: Int, _ a: Animal) {
            let desk = a.atDesk, hungry = desk.hunger(Int64(t)) == 2
            let frame = Animal.pose(t, seed: seed, mode: 0, sinceFed: t - Double(desk.fedAt), sincePat: t - pattedAt[who], hungry: hungry, focus: false).frame
            if !hungry && !frame.hasPrefix("eat") && t - trickAt[who] >= 2 && t - pattedAt[who] >= 2 { free.append((who, rowOf(cell), cellColumn[cell], cellX(cell), seed, a)) }
        }
        for i in 0..<Self.maxCells {
            if let seat = seatNow[i], seat.here, !seat.dozing, let a = seat.animal, cellColumn[i] >= 0, leavingTicks[i] < 0, arrivingTicks[i] < 0, !(visitTick >= 0 && visitSeat == i) {
                consider(i,i,Self.seatSeed(seat),a)
                if let second = seat.secondAnimal { consider(Self.secondBase+i,i,Self.seatSeed(seat)+17,second) }
            }
        }
        if let own = myAnimal, myAnimalHere, mood != .dozing, outgoingTick < 0 {
            consider(Self.minePet,myCell,Self.nameSeed(myName()),own)
            if let second = secondAnimal { consider(Self.secondBase+Self.minePet,myCell,Self.nameSeed(myName())+17,second) }
        }
        func origin(_ index: Int) -> CGFloat { free[index].deskX - (free[index].who >= Self.secondBase ? CGFloat(Self.siblingGap)*scale : 0) }
        var pairs: [(Int,Int)] = []
        for i in free.indices { for j in free.indices where free[i].row == free[j].row && abs(free[i].column-free[j].column)<=1 && origin(i)<origin(j) { pairs.append((i,j)) } }
        guard !pairs.isEmpty else { return }
        let (i,j) = pairs[Int(t/Animal.meetEvery)%pairs.count], l = free[i], r = free[j]
        let advance = max(0, Int((origin(j)-origin(i))/scale)-17)
        var left = m.leftDx*advance/39, right = m.rightDx*advance/39
        let play = !m.frame.hasPrefix("walk"), swing = Int((sin((t.truncatingRemainder(dividingBy:150)-3) * .pi)*4).rounded())
        if play && m.kind == 3 { left += swing; right += swing }
        if play && m.kind == 5 { left -= abs(swing); right += abs(swing) }
        meeting[l.who] = (left,m.frame,m.back,play,r.who,l.row,l.deskX,l.seed,l.pet)
        meeting[r.who] = (right,m.frame,!m.back,false,l.who,r.row,r.deskX,r.seed,r.pet)
    }
    private func drawAnimal(_ a: Animal, deskX: CGFloat, seed: Int, mode: Int, who: Int) {
        let pose = animalPose(a, seed: seed, mode: mode, who: who)
        let x = deskX + CGFloat(AnimalArt.deskX - (who >= Self.secondBase ? Self.siblingGap : 0)) * scale, y = floorY + CGFloat(AnimalArt.deskY) * scale
        if pose.pet.bed == 0 && a.atDesk.bed != 0 { Sprites.drawPlain(AnimalArt.layers(a.atDesk, "sit", body: false), left: x, top: y, scale: scale) }
        AnimalArt.drawDesk(pose.pet, pose.frame, left: x + CGFloat(pose.dx) * scale, top: y, scale: scale, bowl: pose.bowl, food: pose.food, twinkle: pose.twinkle, facingLeft: pose.left)
        for heart in Animal.patHearts(unixNow - pattedAt[who]) {
            var head = pose.pet.art.head[pose.frame] ?? (x: 8, y: 0)
            if pose.left { head.x = AnimalArt.width - 1 - head.x }
            // the heart's centre
            let ox = x + CGFloat(pose.dx + head.x + heart.x) * scale, oy = y + CGFloat(head.y - 6 - (pose.pet.bed != 0 ? 2 : 0) + heart.y) * scale
            if heart.big { Sprites.drawHeart(left: ox - 3 * scale, top: oy - 3 * scale, scale: scale) }
            else { Sprites.drawArt("HeartSmall", left: ox - 2 * scale, top: oy - 2 * scale, scale: scale) }
        }
    }
    /// Leaving (departure ticks 0 → 26) or coming in (26 → 0): it sits at its spot while its owner packs or unpacks,
    /// and walks in step with them (ticks 18 → 26), off the screen's edge with them. Its cushion stays.
    private func drawFollowingAnimal(_ a: Animal, deskX: CGFloat, tick: Double, leaving: Bool) {
        guard tick < 26 else { return }
        let walking = tick >= 18
        let shift = (-(deskX + deskWidth) * CGFloat(Departure.walk(tick))).rounded() // as drawDepartureWalker
        let pet = walking ? a.atDesk.with("bed", 0) : a.atDesk
        AnimalArt.drawDesk(pet, walking ? Animal.frame(unixNow, seed: 0, mode: 2, sinceFed: 999, sincePat: 999, hungry: false, focus: false) : "sit",
                           left: deskX + CGFloat(AnimalArt.deskX) * scale + shift, top: floorY + CGFloat(AnimalArt.deskY) * scale, scale: scale,
                           bowl: !walking && pet.bowl > 0, facingLeft: walking && leaving)
    }
    /// Away, the pet has gone along; its cushion and bowl wait at the desk.
    private func drawAnimalSpot(_ a: Animal, deskX: CGFloat) {
        Sprites.drawPlain(AnimalArt.layers(a.atDesk, "sit", bowl: a.atDesk.bowl > 0, body: false), left: deskX + CGFloat(AnimalArt.deskX) * scale, top: floorY + CGFloat(AnimalArt.deskY) * scale, scale: scale)
    }
    /// Whose pet is at p: a desk's cell, minePet, myEgg, or -1 none. The front row first.
    func animalUnder(_ p: NSPoint) -> Int {
        func on(_ a: Animal, _ cell: Int, _ seed: Int, _ mode: Int, _ who: Int) -> Bool {
            let pose = animalPose(a, seed: seed, mode: mode, who: who)
            let px = Int(floor((p.x - cellX(cell)) / scale)) - AnimalArt.deskX - pose.dx + (who >= Self.secondBase ? Self.siblingGap : 0), py = Int(floor((p.y - baseFloor - CGFloat(rowOf(cell)) * rowDrop) / scale)) - AnimalArt.deskY
            return AnimalArt.hit(pose.pet, pose.frame, px, py, bowl: pose.bowl, left: pose.left)
        }
        for i in (0..<Self.maxCells).sorted(by: { rowOf($0) > rowOf($1) }) {
            if i == myCell {
                if let sibling = secondAnimal, myAnimalHere, on(sibling, myCell, Self.nameSeed(myName()) + 17, mood == .dozing ? 1 : 0, Self.secondBase + Self.minePet) { return Self.secondBase + Self.minePet }
                if let mine = myAnimal, myAnimalHere, on(mine, myCell, Self.nameSeed(myName()), mood == .dozing ? 1 : 0, Self.minePet) { return Self.minePet }
                if myAnimal == nil && eggShown && myAnimalHere {
                    let ex = Int(floor((p.x - myX) / scale)) - AnimalArt.deskX, ey = Int(floor((p.y - baseFloor - CGFloat(myRow) * rowDrop) / scale)) - AnimalArt.deskY
                    if AnimalArt.eggLayers(0).contains(where: { ey >= $0.y - 1 && ey < $0.y + $0.grid.count && ex >= $0.x - 1 && ex <= $0.x + $0.grid[0].count }) { return Self.myEgg }
                }
            } else if let s = seatNow[i], s.here, let sibling = s.secondAnimal, on(sibling, i, Self.seatSeed(s) + 17, s.dozing ? 1 : 0, Self.secondBase + i) { return Self.secondBase + i }
            else if let s = seatNow[i], s.here, let theirs = s.animal, on(theirs, i, Self.seatSeed(s), s.dozing ? 1 : 0, i) { return i }
        }
        return -1
    }
    /// A pat: a heart over it, here only. A friend's pet answers in its own voice over my desk.
    private func patAnimal(_ who: Int) {
        let i = who
        // Three pats close together and it shows off its trick (2026-12-06: more to do with a pet).
        patRun[i] = unixNow - pattedAt[i] < 2 ? patRun[i] + 1 : 1
        var didTrick = false
        if patRun[i] >= Animal.trickPats { trickAt[i] = unixNow; patRun[i] = 0; didTrick = true }
        pattedAt[i] = unixNow
        let second = who >= Self.secondBase, cell = who >= Self.secondBase ? who - Self.secondBase : who
        if cell == Self.minePet && didTrick && !focus, let mine = second ? secondAnimal : myAnimal {
            showFeedback("\(mine.name.isEmpty ? mine.art.title : mine.name) : \(mine.trickLine(Int(unixNow)))")
        } else if cell < Self.maxCells, let seat = seatNow[cell], let a = second ? seat.secondAnimal : seat.animal {
            showFeedback("\(seat.name)네 \(a.name.isEmpty ? a.art.title : a.name) : \(a.sound) !")
        }
        wake(); redraw()
    }

    /// Whose desk is at p: its cell (mine too), or -1. The front row first: it is in front.
    private struct RenderKey: Equatable {
        let look: Look
        let pose: Sprites.Pose
        let alert: Bool
        let lift: Int
        let decor: Sprites.Decor
        let from: Sprites.Pose?
        let blend: Double
        let breath, blink: Bool
    }
    private var drawn = [Int:(RenderKey, Sprites.SeatImage, [UInt32])]()
    private func drawSeat(_ seat: Int, _ pose: Sprites.Pose, _ look: Look, left: CGFloat, top: CGFloat, scale: CGFloat, alert: Bool = false, lift: Int = 0, decor: Sprites.Decor, from: Sprites.Pose?, blend: Double, breath: Bool, blink: Bool) {
        var stamp = decor
        stamp.clock = Date(timeIntervalSince1970:floor(decor.clock.timeIntervalSince1970))
        if look.customization?.on("aura") != true { stamp.tick = 0 } // only a study effect moves by it
        let key = RenderKey(look:look,pose:pose,alert:alert,lift:lift,decor:stamp,from:from,blend:blend,breath:breath,blink:blink)
        if let cached = drawn[seat], cached.0 == key { cached.1.draw(left,top,scale); return }
        let layers = Sprites.compose(pose,look,alert:alert,lift:lift,decor:decor,from:from,blend:blend,breath:breath,blink:blink)
        let table: [UInt32]
        if let cached = drawn[seat], cached.0.look == look { table = cached.2 }
        else { table = Sprites.packedPalette(look) }
        if let image = Sprites.raster(layers,table) {
            drawn[seat] = (key,image,table)
            image.draw(left,top,scale)
        } else {
            drawn[seat] = nil
            Sprites.draw(layers:layers,look,left:left,top:top,scale:scale)
        }
    }
    func cellUnder(_ p: NSPoint) -> Int {
        for i in (0..<Self.maxCells).sorted(by: { rowOf($0) > rowOf($1) }) {
            let rowTop = baseFloor + CGFloat(rowOf(i)) * rowDrop
            if p.y < rowTop - 8 { continue }
            guard i == myCell || seatNow[i] != nil else { continue }
            let origin = i == myCell ? myX : cellX(i)
            let x = Int(floor((p.x - origin)/scale)), y = Int(floor((p.y - rowTop)/scale))
            if (1..<17).contains(x) && (23..<29).contains(y) { return i }
            if let cached = drawn[i] {
                if cached.0.pose == .empty && (17..<39).contains(x) && (9..<27).contains(y) { return i }
                if cached.1.hit(x,y) { return i }
            } else if (1..<Sprites.width).contains(x) && (26..<Sprites.height).contains(y) { return i }
        }
        return -1
    }
    /// A friend's desk at p: its cell, or -1 (mine and empty desks too).
    func seatUnder(_ p: NSPoint) -> Int { let cell = cellUnder(p); return cell != myCell ? cell : -1 }

    func hitBoard(_ p: NSPoint) -> Bool {
        guard let board = board() else { return false }
        let bottom = boardSpace - 18
        let rows = board.lines.count >= 4 ? (board.lines.count + 1) / 2 : board.lines.count
        let top = bottom - (CGFloat(rows + board.title.components(separatedBy: "\n").count) * boardLine + 32)
        return NSRect(x: 18, y: top, width: canvasSize.width - 36, height: bottom - top).contains(p)
    }

    fileprivate func showMenu(_ event: NSEvent) {
        guard let view = contentView else { return }
        let p = view.convert(event.locationInWindow, from: nil)
        let who = animalUnder(p)
        let second = who >= Self.secondBase
        let owner = second ? who - Self.secondBase : who
        if owner == Self.minePet || who == Self.myEgg, let menu = animalMenu(second) { PixelTheme.showMenu(menu); return }
        var cell = seatUnder(p)
        if owner >= 0 && owner < Self.maxCells { cell = owner } // a friend's pet is part of their desk
        if cell >= 0, let friend = seatMenu(cell, second) { PixelTheme.showMenu(friend); return }
        guard let menu = contextMenu else { return }
        PixelTheme.showMenu(menu)
    }

    // ---- Position -------------------------------------------------------------------

    private func savedLocation() -> NSPoint? {
        let xy = Settings.get("position").split(separator: ",")
        guard xy.count == 2, let x = Double(xy[0]), let y = Double(xy[1]) else { return nil }
        // A spot on a screen that's no longer attached falls back to the default corner.
        let spot = NSRect(x: x, y: y, width: frame.width, height: frame.height)
        guard let screen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(spot) }) else { return nil }
        // Pulled fully on screen: the window may have grown between versions, or the Dock moved.
        let area = screen.visibleFrame
        return Self.clampDesk(NSPoint(x: x, y: y), area: area, size: frame.size, deskTop: displayedDeskTop)
    }

    private func defaultLocation() -> NSPoint {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return .zero }
        return NSPoint(x: screen.visibleFrame.maxX - frame.width - 8, y: screen.visibleFrame.minY)
    }

    private func remember(_ key: String, _ value: String) {
        // A forgotten position or look is harmless; not worth interrupting anyone over.
        try? Settings.set(key, value)
    }
}

/// The pet window's view: transparent, with the top-left as origin like the Windows app. The classroom is a layer of its own
/// behind the desks, painted only when something in it changes: copying it for every frame was most of the work.
private final class Canvas: NSView {
    private final class Sheet: NSView {
        var paint: () -> Void = {}
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); needsDisplay = true }
        override func draw(_ dirtyRect: NSRect) {
            NSColor.clear.set()
            dirtyRect.fill(using: .copy)
            paint()
        }
    }
    private let room = Sheet(), desks = Sheet()
    private var shownRoom = -1
    weak var owner: PetWindow?
    private var tracking: NSTrackingArea?

    init(owner: PetWindow) {
        self.owner = owner
        super.init(frame: NSRect(origin: .zero, size: petSize))
        room.paint = { [weak owner] in owner?.roomPaint() }
        desks.paint = { [weak owner] in owner?.paint(room: false) }
        for sheet in [room, desks] { sheet.wantsLayer = true; addSubview(sheet) }
        fit()
    }
    func fit() { for sheet in [room, desks] { sheet.frame = bounds; sheet.needsDisplay = true } }
    func update() {
        if let serial = owner?.roomSerial, serial != shownRoom { shownRoom = serial; room.needsDisplay = true }
        desks.needsDisplay = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }

    // The pet never takes focus, so the first click has to count.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
        window?.acceptsMouseMovedEvents = true
    }
    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    override func mouseMoved(with event: NSEvent) { owner?.hover(at: convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) { owner?.hover(at: nil) }

    override func mouseDown(with event: NSEvent) { owner?.mouseDown(event, at: convert(event.locationInWindow, from: nil)) }
    override func mouseDragged(with event: NSEvent) { owner?.mouseDragged() }
    override func mouseUp(with event: NSEvent) { owner?.mouseUp(at: convert(event.locationInWindow, from: nil)) }
    override func rightMouseDown(with event: NSEvent) { owner?.showMenu(event) }
}

func textWidth(_ s: String, _ font: NSFont) -> CGFloat { (s as NSString).size(withAttributes: [.font: font]).width }

/// One line of text, vertically centred in `rect`, cut with "…" when too long.
func drawLine(_ s: String, font: NSFont, color: NSColor, in rect: NSRect, align: NSTextAlignment = .center, strike: Bool = false) {
    if s.isEmpty { return }
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineBreakMode = .byTruncatingTail
    var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
    if strike { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
    let height = ceil((s as NSString).size(withAttributes: attributes).height) + 1
    let area = NSRect(x:rect.minX,y:rect.midY - height / 2,width:rect.width,height:height)
    if s.contains(AnimalShop.star) {
        let words = NSMutableAttributedString(attributedString:PetText.starred(s,font:font,color:color))
        let all = NSRange(location:0,length:words.length)
        words.addAttribute(.paragraphStyle,value:style,range:all)
        if strike { words.addAttribute(.strikethroughStyle,value:NSUnderlineStyle.single.rawValue,range:all) }
        words.draw(in:area)
    } else {
        (s as NSString).draw(in:area,withAttributes:attributes)
    }
}
