import AppKit
import UniformTypeIdentifiers

/// The record book, in the planner's colours, like StatsWindow.cs: a chalkboard with today, this week,
/// this month and the streak; then time per subject, the last 30 days, the last 12 months, and the
/// recent stretches, where one left running too long can be shortened or removed.
final class StatsWindow: NSWindow, NSTabViewDelegate {
    static let card = NSColor.white, ink = PixelTheme.ink
    static let pencil = Sprites.color(0x8A8088), grid = Sprites.color(0xEFE6D6), board = Sprites.color(0x2F5D50), chalk = Sprites.color(0xEEF2E6)
    static let chalkFaint = Sprites.color(0xB9CDBF), woodDark = Sprites.color(0x8B5E3C), today = Sprites.color(0xE2574C), todayColumn = Sprites.color(0xFFF4BF), longRow = Sprites.color(0xFFE1DC)
    /// Longer than this, a stretch was most likely left running.
    static let long: TimeInterval = 4 * 3600

    let tabs = NSTabView()
    private var pills: [ClosureButton] = [], periods: [ClosureButton] = []
    private var recent: [Segment] = []
    private var table: PixelTable!
    private var segments: [Segment]
    private var daily: [Date: [String: Double]]
    private var colors: [String: NSColor] = [:]
    private var until = Date()
    private var periodIndex = 1
    private var live: Timer?
    private var periodStarts: [Date] = []
    private let donut = Donut()
    private let feelings = FeelingsPage()
    private let closed: () -> [Segment]
    private let edit: ((Segment, Date?) -> Void)?

    init(segments: [Segment], closed: @escaping () -> [Segment] = { [] }, edit: ((Segment, Date?) -> Void)? = nil) {
        self.segments = segments
        daily = Records.daily(segments)
        self.closed = closed
        self.edit = edit
        super.init(contentRect: NSRect(x: 0, y: 0, width: 780, height: 540), styleMask: [.titled, .closable, .miniaturizable, .resizable],
                   backing: .buffered, defer: false)
        rebuild(); center()
    }
    private func rebuild() {
        let selected = tabs.selectedTabViewItem?.identifier as? String
        for tab in tabs.tabViewItems { tabs.removeTabViewItem(tab) }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        until = calendar.date(byAdding: .day, value: 1, to: today)!
        let weekday = calendar.component(.weekday, from: today)
        let week = calendar.date(byAdding: .day, value: -((weekday + 5) % 7), to: today)!
        let month = calendar.dateInterval(of: .month, for: today)!.start
        title = "공부 기록 · 공부 친구"
        isReleasedWhenClosed = false
        minSize = NSSize(width: 640, height: 460)
        dressPixel()
        // The planner's colour for each subject: its place in this month's ranking.
        let ranked = Records.ranking(segments, hidden: [], monthStart: month, count: Int.max).map(\.subject)
        colors = Dictionary(uniqueKeysWithValues: ranked.enumerated().map { ($1, Planner.spines[$0 % Planner.spines.count]) })

        let size = contentView?.frame.size ?? NSSize(width: 780, height: 540), content = PixelPage(frame: NSRect(origin: .zero, size: size))
        let total = { (from: Date) in Records.duration(Records.minutes(self.daily, from: from, to: self.until)) }
        let streak = Records.streak(daily, today: today)
        let header = Board(cells: [("오늘", total(today)), ("이번 주", total(week)), ("이번 달", total(month)), ("연속", streak > 0 ? "\(streak)일째" : "오늘부터 !")])
        header.frame = NSRect(x: 12, y: 10, width: size.width - 24, height: 70)
        header.autoresizingMask = [.width, .maxYMargin]
        content.addSubview(header)
        func pillRow(_ names: [String], x: CGFloat, y: CGFloat, kind: PixelKind, in view: NSView, _ press: @escaping (Int) -> Void) -> [ClosureButton] {
            var x = x
            return names.enumerated().map { i, name in
                let pill = ClosureButton(name, kind: kind) { press(i) }
                pill.setFrameOrigin(NSPoint(x: x, y: y)); view.addSubview(pill); x = pill.frame.maxX + 6
                return pill
            }
        }
        pills = pillRow(["과목별", "일별 (30일)", "월별 (12개월)", "최근 기록", "감정"], x: 14, y: 90, kind: .normal, in: content) { [weak self] i in self?.tabs.selectTabViewItem(at: i) }

        tabs.tabViewType = .noTabsNoBorder; tabs.delegate = self
        tabs.frame = NSRect(x: 14, y: 130, width: size.width - 28, height: size.height - 142)
        tabs.autoresizingMask = [.width, .height]

        periodStarts = [today, week, month, .distantPast]
        let subjects = FlippedView(frame: NSRect(x: 0, y: 0, width: 740, height: 400))
        periods = pillRow(["오늘", "이번 주", "이번 달", "전체"], x: 0, y: 2, kind: .chip, in: subjects) { [weak self] i in self?.showPeriod(i) }
        donut.frame = NSRect(x: 0, y: 38, width: 740, height: 362)
        donut.autoresizingMask = [.width, .height]
        subjects.addSubview(donut)
        tabs.addTabViewItem(page("과목별", subjects))
        showPeriod(periodIndex)

        let days = (0..<30).map { i -> (String, Double, Bool) in
            let d = calendar.date(byAdding: .day, value: i - 29, to: today)!
            return (calendar.component(.day, from: d) == 1 ? label(d, "M/d") : "\(calendar.component(.day, from: d))", Records.minutes(daily, from: d, to: calendar.date(byAdding: .day, value: 1, to: d)!), d == today)
        }
        let tips = days.enumerated().map { i, point -> String in
            let day = calendar.date(byAdding: .day, value: i-29, to: today)!
            let subjects = (daily[day] ?? [:]).sorted { $0.value > $1.value }.map { "\($0.key) · \(Records.duration($0.value))" }
            return (["\(label(day,"M/d")) · 총 \(Records.duration(point.1))"] + subjects).joined(separator:"\n")
        }
        tabs.addTabViewItem(page("일별 (30일)", BarChart(points: days, daily: true, tips: tips)))
        let months = (0..<12).map { i -> (String, Double, Bool) in
            let m = calendar.date(byAdding: .month, value: i - 11, to: month)!
            return (calendar.component(.month, from: m) == 1 ? label(m, "yy.M") : "\(calendar.component(.month, from: m))월", Records.minutes(daily, from: m, to: calendar.date(byAdding: .month, value: 1, to: m)!), m == month)
        }
        tabs.addTabViewItem(page("월별 (12개월)", BarChart(points: months, daily: false)))
        tabs.addTabViewItem(page("최근 기록", recentPage()))
        let moods = FlippedView(frame: NSRect(x: 0, y: 0, width: 740, height: 400))
        periods += pillRow(["오늘", "이번 주", "이번 달", "전체"], x: 0, y: 2, kind: .chip, in: moods) { [weak self] i in self?.showPeriod(i) }
        feelings.frame = donut.frame; feelings.autoresizingMask = [.width, .height]
        moods.addSubview(feelings); feelings.diary = Feelings.diary()
        tabs.addTabViewItem(page("감정", moods))

        content.addSubview(tabs)
        contentView = content
        if let selected { tabs.selectTabViewItem(withIdentifier: selected) }
        restyle()
    }
    func tabView(_ tabView: NSTabView, didSelect item: NSTabViewItem?) { restyle() }
    private func restyle() {
        let page = tabs.selectedTabViewItem.map(tabs.indexOfTabViewItem) ?? 0
        for (i, pill) in pills.enumerated() { pill.state = i == page ? .on : .off }
        for (i, pill) in periods.enumerated() { pill.state = i % periodStarts.count == periodIndex ? .on : .off }
    }

    /// The last hundred finished stretches, newest first; the one picked can be shortened or removed.
    private func recentPage() -> NSView {
        let view = FlippedView(frame: NSRect(x: 0, y: 0, width: 740, height: 400))
        let hint = PixelTheme.label("4시간이 넘는 기록은 분홍색이에요. 앱을 그대로 둔 기록이라면 끝 시각을 앞당기거나 지울 수 있어요.\n늘리거나 옮길 수는 없고, 지금 공부 중인 기록은 끝난 뒤에 고칠 수 있어요.", color: PixelTheme.quiet, wraps: true)
        hint.frame = NSRect(x: 2, y: 2, width: 736, height: 36); hint.autoresizingMask = [.width]
        view.addSubview(hint)
        recent = Array(closed().sorted { $0.start > $1.start }.prefix(100))
        let date = DateFormatter(); date.locale = Locale(identifier: "ko_KR"); date.dateFormat = "M/d (E)"
        let time = DateFormatter(); time.dateFormat = "HH:mm"
        let dayTime = DateFormatter(); dayTime.dateFormat = "M/d HH:mm"
        table = PixelTable(frame: NSRect(x: 0, y: 44, width: 740, height: 314), columns: [("날짜", 110), ("과목", 170), ("시간", 250), ("길이", 140)])
        table.autoresizingMask = [.width, .height]
        table.marked = { [unowned self] in recent[$0].end.timeIntervalSince(recent[$0].start) > Self.long }
        table.rows = recent.map { s in
            let ends = Calendar.current.isDate(s.start, inSameDayAs: s.end) ? time.string(from: s.end) : dayTime.string(from: s.end)
            return [date.string(from: s.start), s.subject, "\(time.string(from: s.start)) ~ \(ends)", Records.duration(s.end.timeIntervalSince(s.start) / 60)]
        }
        view.addSubview(table)
        let change = ClosureButton("끝 시각 앞당기기…") { [weak self] in self?.shorten() }, erase = ClosureButton("지우기") { [weak self] in self?.remove() }
        // Grey buttons say why they are grey.
        let why = PixelTheme.label("← 위에서 기록을 하나 고르면 고칠 수 있어요", color: PixelTheme.quiet)
        table.picked = { [unowned self] in change.isEnabled = table.selected != nil && edit != nil; erase.isEnabled = change.isEnabled; why.isHidden = change.isEnabled || edit == nil }
        table.opened = { [weak self] in self?.shorten() }
        table.picked()
        var x: CGFloat = 0
        for b in [change, erase, ClosureButton("CSV 내보내기…") { [weak self] in self?.exportCsv() }, ClosureButton("폴더 열기") { [weak self] in self?.openRecordsFolder() }] {
            b.setFrameOrigin(NSPoint(x: x, y: 366)); b.autoresizingMask = [.minYMargin]; view.addSubview(b); x = b.frame.maxX + 6
        }
        why.setFrameOrigin(NSPoint(x: x + 6, y: 374)); why.autoresizingMask = [.minYMargin]; view.addSubview(why)
        return view
    }

    private func exportCsv() {
        let save = NSSavePanel()
        save.allowedContentTypes = [.commaSeparatedText]
        save.nameFieldStringValue = "study-pet-sessions.csv"
        guard save.runModal() == .OK, let url = save.url else { return }
        do { try Records.exportCsv(closed(),to:url) }
        catch { PixelAlert(error:error).runModal() }
    }

    private func openRecordsFolder() {
        do {
            try FileManager.default.createDirectory(at:Records.folder,withIntermediateDirectories:true)
            NSWorkspace.shared.open(Records.folder)
        } catch { PixelAlert(error:error).runModal() }
    }

    private func shorten() {
        guard let row = table.selected, let edit else { return }
        let s = recent[row]
        let latest = s.end.addingTimeInterval(-1)
        let picker = NSDatePicker(frame: NSRect(x: 0, y: 0, width: 200, height: 26))
        picker.datePickerStyle = .textFieldAndStepper; picker.datePickerElements = [.yearMonthDay, .hourMinute]
        picker.minDate = min(s.start.addingTimeInterval(60), latest); picker.maxDate = latest; picker.dateValue = latest
        let alert = PixelAlert()
        let f = DateFormatter(); f.dateFormat = "M/d HH:mm"
        alert.messageText = "\(s.subject) · \(f.string(from: s.start))에 시작한 기록을 언제 끝낸 것으로 할까요?"
        alert.informativeText = "원래 \(f.string(from: s.end))"
        alert.accessoryView = picker
        alert.addButton(withTitle: "앞당기기"); alert.addButton(withTitle: "취소")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        edit(s, picker.dateValue)
        reload()
    }

    private func remove() {
        guard let row = table.selected, let edit else { return }
        let s = recent[row]
        let f = DateFormatter(); f.dateFormat = "M/d HH:mm"
        let alert = PixelAlert()
        alert.messageText = "\(f.string(from: s.start))부터 \(Records.duration(s.end.timeIntervalSince(s.start) / 60)) 동안의 \(s.subject) 기록을 지울까요?"
        alert.addButton(withTitle: "지우기"); alert.addButton(withTitle: "취소")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        edit(s, nil)
        reload()
    }

    private var source: (() -> [Segment])?
    private func reload() { if let source { segments = source(); daily = Records.daily(segments) }; rebuild() }

    func follow(_ source: @escaping () -> [Segment]) {
        self.source = source
        live = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            guard let self, self.isVisible else { return }
            // Rebuilding flickers, so only when a recorded minute has actually changed.
            let next = source()
            if abs(Records.minutes(Records.daily(next), from: .distantPast, to: .distantFuture) - Records.minutes(self.daily, from: .distantPast, to: .distantFuture)) < 1 { return }
            self.segments = next; self.daily = Records.daily(next); self.rebuild()
        }
        RunLoop.main.add(live!, forMode: .common)
    }
    deinit { live?.invalidate() }
    required init?(coder: NSCoder) { fatalError("not used") }

    private func showPeriod(_ index: Int) {
        periodIndex = index; restyle()
        let from = periodStarts[index]; feelings.from = from
        var minutes: [String: Double] = [:]
        for (day, subjects) in daily where day >= from && day < until {
            for (subject, m) in subjects { minutes[subject, default: 0] += m }
        }
        donut.caption = ["오늘", "이번 주", "이번 달", "전체"][periodIndex]
        donut.slices = minutes.filter { $0.value >= 0.5 }.sorted { $0.value > $1.value }.map { ($0.key, $0.value, colors[$0.key] ?? Planner.spines[abs($0.key.hashValue) % Planner.spines.count]) }
    }

    private func page(_ title: String, _ view: NSView) -> NSTabViewItem {
        let item = NSTabViewItem(identifier: title)
        item.label = title
        item.view = view
        return item
    }

    private func label(_ date: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f.string(from: date)
    }
}

/// How often each feeling was picked, most first, and the latest few beside them (feelings.csv, this Mac only; Windows: PaintFeelings).
final class FeelingsPage: NSView {
    var diary: [(at: Date, subject: String, feeling: Feeling)] = [] { didSet { needsDisplay = true } }
    var from = Date.distantPast { didSet { needsDisplay = true } }
    private static let stamp: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "M/d HH:mm"; return f }()
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.frame(bounds)
        let shown = diary.filter { $0.at >= from }, font = PixelTheme.font(), small = PixelTheme.smallFont(), pencil = Sprites.color(0x827060)
        if shown.isEmpty {
            drawLine("아직 고른 감정이 없어요.", font: font, color: pencil, in: NSRect(x: 0, y: bounds.midY - 22, width: bounds.width, height: 20))
            drawLine("공부를 시작하거나 과목을 바꿀 때 지금 기분을 물어봐요.", font: font, color: pencil, in: NSRect(x: 0, y: bounds.midY + 2, width: bounds.width, height: 20))
            return
        }
        func icon(_ f: Feeling, _ x: CGFloat, _ y: CGFloat) {
            Sprites.drawPlain([Sprites.Layer(f.icon, 0, 0)], left: x + ((26 - CGFloat(f.icon[0].count) * 2) / 2).rounded(.down), top: y + ((26 - CGFloat(f.icon.count) * 2) / 2).rounded(.down), scale: 2)
        }
        let counts = Feelings.all.map { f in (feeling: f, n: shown.filter { $0.feeling.id == f.id }.count) }.filter { $0.n > 0 }.sorted { $0.n > $1.n }
        let split = (bounds.width * 0.54).rounded(), bar: CGFloat = 148
        var row = min(32, (bounds.height - 24) / CGFloat(counts.count)), y: CGFloat = 14
        for c in counts {
            icon(c.feeling, 16, y)
            drawLine(c.feeling.title, font: font, color: PixelTheme.ink, in: NSRect(x: 48, y: y + 3, width: bar - 52, height: 20), align: .left)
            let width = max(4, (split - bar - 56) * CGFloat(c.n) / CGFloat(counts[0].n)).rounded()
            Sprites.color(0xF3B0C3).setFill(); NSRect(x: bar, y: y + 5, width: width, height: 15).fill()
            drawLine("\(c.n)번", font: small, color: pencil, in: NSRect(x: bar + width + 5, y: y + 3, width: 50, height: 20), align: .left)
            y += row
        }
        Sprites.color(0xE6D9BF).setFill(); NSRect(x: split, y: 14, width: 2, height: bounds.height - 28).fill()
        y = 14; row = 30
        for entry in shown.prefix(max(0, Int((bounds.height - 20) / row))) {
            icon(entry.feeling, split + 12, y - 2)
            drawLine("\(Self.stamp.string(from: entry.at)) · \(entry.subject)", font: small, color: PixelTheme.ink, in: NSRect(x: split + 44, y: y + 2, width: bounds.width - split - 54, height: 22), align: .left)
            y += row
        }
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// The chalkboard across the top: a label and a big number per cell, on slate in a wooden frame.
private final class Board: NSView {
    private let cells: [(String, String)]
    init(cells: [(String, String)]) { self.cells = cells; super.init(frame: .zero) }
    required init?(coder: NSCoder) { fatalError("not used") }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        StatsWindow.woodDark.setFill(); bounds.fill()
        StatsWindow.board.setFill(); bounds.insetBy(dx: 3, dy: 3).fill()
        let cell = bounds.width / CGFloat(cells.count)
        for (i, (name, value)) in cells.enumerated() {
            let x = CGFloat(i) * cell
            drawLine(name, font: PixelTheme.font(), color: StatsWindow.chalkFaint, in: NSRect(x: x, y: 10, width: cell, height: 18))
            drawLine(value, font: PixelTheme.font(18), color: StatsWindow.chalk, in: NSRect(x: x, y: 32, width: cell, height: 26))
            if value.hasSuffix("일째") { // a pixel flame beside the streak
                let left = (x + cell / 2 + textWidth(value, PixelTheme.font(18)) / 2 + 4).rounded()
                for (r, row) in ["..o...", "..oo..", ".oyo..", ".oyyo.", "oyyyo.", "oyyyo.", ".ooo.."].enumerated() {
                    for (c, dot) in row.enumerated() where dot != "." { Sprites.color(dot == "o" ? 0xF07A2A : 0xFFD84A).setFill(); NSRect(x: left + CGFloat(c) * 2, y: 37 + CGFloat(r) * 2, width: 2, height: 2).fill() }
                }
            }
            if i > 0 { Sprites.color(0x4A7568).setFill(); NSRect(x: x, y: 12, width: 1, height: bounds.height - 24).fill() }
        }
    }
}

/// Time per subject as a ring in the planner's colours, the total in the hole and a legend on the right.
private final class Donut: NSView {
    var slices: [(String, Double, NSColor)] = [] { didSet { needsDisplay = true } }
    var caption = ""

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.frame(bounds, fill: StatsWindow.card)
        let total = slices.reduce(0) { $0 + $1.1 }
        let area = NSRect(x: 0, y: bounds.height * 0.02, width: bounds.width * 0.5, height: bounds.height * 0.96)
        let radius = min(area.width, area.height) / 2 * 0.9
        let center = NSPoint(x: area.midX, y: area.midY)
        if total < 0.5 { StatsWindow.grid.setFill(); NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)).fill() }
        // From twelve o'clock, clockwise on screen (the view is flipped), like the Windows chart.
        var angle: CGFloat = -90
        for slice in slices where total > 0 {
            let sweep = CGFloat(slice.1 / total) * 360
            let ring = NSBezierPath()
            ring.appendArc(withCenter: center, radius: radius, startAngle: angle, endAngle: angle + sweep, clockwise: false)
            ring.appendArc(withCenter: center, radius: radius * 0.54, startAngle: angle + sweep, endAngle: angle, clockwise: true)
            ring.close()
            slice.2.setFill()
            ring.fill()
            angle += sweep
        }
        drawLine(total < 0.5 ? "기록 없음" : Records.duration(total), font: PixelTheme.font(18), color: StatsWindow.ink,
                 in: NSRect(x: center.x - radius, y: center.y - 22, width: 2 * radius, height: 28))
        drawLine(caption, font: PixelTheme.font(), color: StatsWindow.pencil, in: NSRect(x: center.x - radius, y: center.y + 8, width: 2 * radius, height: 18))

        let rowHeight: CGFloat = 28
        var y = max(16, bounds.midY - CGFloat(min(slices.count, 10)) * rowHeight / 2)
        let x = bounds.width * 0.54
        for slice in slices.prefix(10) {
            slice.2.setFill()
            NSRect(x: x, y: y + 7, width: 14, height: 14).fill()
            drawLine(slice.0, font: PixelTheme.font(), color: StatsWindow.ink, in: NSRect(x: x + 22, y: y + 3, width: 160, height: 22), align: .left)
            let percent = total > 0 ? Int((slice.1 / total * 100).rounded()) : 0
            drawLine("\(Records.duration(slice.1))  \(percent)%", font: PixelTheme.font(), color: StatsWindow.pencil,
                     in: NSRect(x: x, y: y + 4, width: bounds.width - x - 20, height: 20), align: .right)
            y += rowHeight
        }
        if slices.count > 10 { drawLine("그 밖에 \(slices.count - 10)과목", font: PixelTheme.font(), color: StatsWindow.pencil, in: NSRect(x: x + 22, y: y + 4, width: 200, height: 20), align: .left) }
    }
}

/// Bars with their value on top and the axis in minutes and hours; today's (or this month's) stands out.
private final class BarChart: NSView {
    private let points: [(String, Double, Bool)] // label, minutes, now
    private let daily: Bool
    private let tips: [String]

    init(points: [(String, Double, Bool)], daily: Bool, tips: [String] = []) {
        self.points = points
        self.daily = daily
        self.tips = tips
        super.init(frame: NSRect(x: 0, y: 0, width: 740, height: 400))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }

    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); updateTips() }
    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); updateTips() }
    private func updateTips() {
        removeAllToolTips()
        guard !tips.isEmpty, bounds.width > 96, bounds.height > 70 else { return }
        let slot = (bounds.width-96) / CGFloat(tips.count)
        for (i,tip) in tips.enumerated() {
            addToolTip(NSRect(x:76+CGFloat(i)*slot,y:34,width:slot,height:bounds.height-48),owner:tip as NSString,userData:nil)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.frame(bounds, fill: StatsWindow.card)
        let plot = NSRect(x: 76, y: 34, width: bounds.width - 96, height: bounds.height - 70)
        let most = max(points.map(\.1).max() ?? 0, 30)
        let step = [15.0, 30, 60, 120, 180, 240, 300, 600, 1200, 1800, 3000, 6000].first { most / $0 <= 5 } ?? 12000
        let top = (most / step).rounded(.up) * step
        func y(_ value: Double) -> CGFloat { plot.maxY - CGFloat(value / top) * plot.height }
        let font = PixelTheme.smallFont(), bold = PixelTheme.font()

        var value = 0.0
        while value <= top + 1e-9 {
            StatsWindow.grid.setFill()
            NSRect(x: plot.minX, y: y(value), width: plot.width, height: 1).fill()
            drawLine(value == 0 ? "0" : Records.duration(value), font: font, color: StatsWindow.pencil, in: NSRect(x: 0, y: y(value) - 9, width: plot.minX - 8, height: 18), align: .right)
            value += step
        }
        let n = points.count
        let slot = plot.width / CGFloat(n)
        let bar = max(2, slot * 0.66)
        for (i, point) in points.enumerated() {
            let cx = plot.minX + (CGFloat(i) + 0.5) * slot
            if point.2 { StatsWindow.todayColumn.setFill(); NSRect(x: cx - slot / 2, y: plot.minY - 22, width: slot, height: plot.height + 42).fill() }
            if point.1 >= 0.5 {
                (point.2 ? StatsWindow.today : Planner.spines[0]).setFill()
                NSRect(x: cx - bar / 2, y: y(point.1), width: bar, height: plot.maxY - y(point.1)).fill()
                // Every bar gets its value, short enough to fit over a day's narrow bar.
                let m = Int(point.1)
                let text = daily ? (m < 60 ? "\(m)분" : String(format: "%d:%02d", m / 60, m % 60)) : Records.duration(point.1)
                drawLine(text, font: point.2 ? bold : font, color: point.2 ? StatsWindow.today : StatsWindow.ink, in: NSRect(x: cx - slot, y: y(point.1) - 18, width: slot * 2, height: 16))
            }
            if !daily || point.2 || (n - 1 - i) % 5 == 0 {
                drawLine(point.2 ? (daily ? "오늘" : "이번 달") : point.0, font: point.2 ? bold : font, color: point.2 ? StatsWindow.today : StatsWindow.pencil,
                         in: NSRect(x: cx - slot * 2, y: plot.maxY + 4, width: slot * 4, height: 18))
            }
        }
        StatsWindow.pencil.setFill()
        NSRect(x: plot.minX, y: plot.maxY, width: plot.width, height: 1).fill()
    }
}
