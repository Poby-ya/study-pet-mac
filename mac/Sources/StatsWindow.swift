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
    private weak var changeButton: ClosureButton?, exportButton: ClosureButton?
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
    private let calendarPage = RecordPage(frame:NSRect(x:0,y:0,width:740,height:400))
    private let receiptPage = RecordPage(frame:NSRect(x:0,y:0,width:740,height:400))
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
        let prior = calendar.date(byAdding:.day,value:-7,to:week)!
        let sameDay = calendar.date(byAdding:.day,value:-7,to:until)!
        let delta = Int((Records.minutes(daily,from:week,to:until) - Records.minutes(daily,from:prior,to:sameDay)).rounded())
        let gap = abs(delta) // "지난주보다 +25:57": the long form ran into the next cell
        header.comparison = "지난주보다 " + (delta == 0 ? "±0분" : (delta > 0 ? "+" : "−") + (gap < 60 ? "\(gap)분" : String(format: "%d:%02d", gap / 60, gap % 60)))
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
        pills = pillRow(["과목별", "일별", "월별", "최근 기록", "감정", "달력", "기록 카드"], x: 14, y: 90, kind: .normal, in: content) { [weak self] i in self?.tabs.selectTabViewItem(at: i) }

        tabs.tabViewType = .noTabsNoBorder; tabs.delegate = self
        tabs.frame = NSRect(x: 14, y: 130, width: size.width - 28, height: size.height - 142)
        tabs.autoresizingMask = [.width, .height]

        periodStarts = [today, week, month, .distantPast]
        let subjects = FlippedView(frame: NSRect(x: 0, y: 0, width: 740, height: 400))
        periods = pillRow(["오늘", "이번 주", "이번 달", "전체"], x: 0, y: 2, kind: .chip, in: subjects) { [weak self] i in self?.showPeriod(i) }
        let under = NSRect(x: 0, y: 38, width: 740, height: 362) // not donut.frame below: the tab view has stretched that one by then
        donut.frame = under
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
        let bars = BarChart(points: days, daily: true, tips: tips)
        /// A bar's subjects from the bottom up, in the planner's order and colours (Windows: PaintBars).
        func stack(_ from: Date, _ to: Date) -> [(String,Double,NSColor)] {
            var sum: [String:Double] = [:]
            for (day,subjects) in daily where day >= from && day < to { sum.merge(subjects, uniquingKeysWith: +) }
            func place(_ s: String) -> Int { ranked.firstIndex(of: s) ?? Int.max }
            return sum.sorted { (place($0.key),$0.key) < (place($1.key),$1.key) }.map { ($0.key,$0.value,colors[$0.key] ?? Planner.spines[0]) }
        }
        for i in 0..<30 { bars.parts.append(stack(calendar.date(byAdding:.day,value:i-29,to:today)!, calendar.date(byAdding:.day,value:i-28,to:today)!)) }
        bars.select = { [weak self] index in
            guard let self else { return }
            self.calendarPage.selected = calendar.date(byAdding:.day,value:index-29,to:today)!
            self.tabs.selectTabViewItem(at:5)
        }
        tabs.addTabViewItem(page("일별 (30일)",bars))
        let months = (0..<12).map { i -> (String, Double, Bool) in
            let m = calendar.date(byAdding: .month, value: i - 11, to: month)!
            return (calendar.component(.month, from: m) == 1 ? label(m, "yy.M") : "\(calendar.component(.month, from: m))월", Records.minutes(daily, from: m, to: calendar.date(byAdding: .month, value: 1, to: m)!), m == month)
        }
        let monthly = BarChart(points: months, daily: false)
        for i in 0..<12 { monthly.parts.append(stack(calendar.date(byAdding:.month,value:i-11,to:month)!, calendar.date(byAdding:.month,value:i-10,to:month)!)) }
        tabs.addTabViewItem(page("월별 (12개월)", monthly))
        tabs.addTabViewItem(page("최근 기록", recentPage()))
        let moods = FlippedView(frame: NSRect(x: 0, y: 0, width: 740, height: 400))
        periods += pillRow(["오늘", "이번 주", "이번 달", "전체"], x: 0, y: 2, kind: .chip, in: moods) { [weak self] i in self?.showPeriod(i) }
        feelings.frame = under; feelings.autoresizingMask = [.width, .height]
        moods.addSubview(feelings); feelings.diary = Feelings.diary()
        tabs.addTabViewItem(page("감정", moods))
        receiptPage.receipt = true
        for view in [calendarPage,receiptPage] {
            view.segments = segments
            view.daily = daily
            view.colors = colors
            view.diary = feelings.diary
            view.needsDisplay = true
        }
        tabs.addTabViewItem(page("달력",calendarPage))
        tabs.addTabViewItem(page("기록 카드",receiptPage))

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
        let export = ClosureButton("CSV 내보내기…") { [weak self] in self?.exportCsv() }
        changeButton = change; exportButton = export
        for b in [change, erase, export, ClosureButton("폴더 열기") { [weak self] in self?.openRecordsFolder() }] {
            b.setFrameOrigin(NSPoint(x: x, y: 366)); b.autoresizingMask = [.minYMargin]; view.addSubview(b); x = b.frame.maxX + 6
        }
        why.setFrameOrigin(NSPoint(x: x + 6, y: 374)); why.autoresizingMask = [.minYMargin]; view.addSubview(why)
        return view
    }

    /// 최근 기록 수정 and CSV 내보내기 from the menu: the page with the button ready under the finger; nothing changes by itself.
    func openRecent(csv: Bool) {
        tabs.selectTabViewItem(at: 3)
        if !csv && !recent.isEmpty { table.table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false) }
        makeFirstResponder(csv || changeButton?.isEnabled != true ? exportButton : changeButton)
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
    var comparison = ""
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
            drawLine(value, font: PixelTheme.font(18), color: StatsWindow.chalk, in: NSRect(x: x, y: i == 1 ? 24 : 32, width: cell, height: 26))
            if i == 1 { drawLine(comparison,font:PixelTheme.font(11),color:StatsWindow.chalkFaint,in:NSRect(x:x-cell*0.3,y:49,width:cell*1.6,height:16)) } // wider than its cell (Windows: the same)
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
        let unit = radius / 26
        for py in 0..<52 {
            for px in 0..<52 {
                let x = Double(px) - 25.5, y = Double(py) - 25.5
                let r = x*x + y*y
                if r < 14*14 || r > 26*26 { continue }
                let fraction = (atan2(x,-y) / (2 * Double.pi) + 1).truncatingRemainder(dividingBy:1)
                var position = total * fraction
                var color = StatsWindow.grid
                for slice in slices {
                    position -= slice.1
                    if position <= 0 { color = slice.2; break }
                }
                color.setFill()
                let left = center.x - radius + CGFloat(px)*unit
                let top = center.y - radius + CGFloat(py)*unit
                NSRect(x:left,y:top,width:unit,height:unit).integral.fill()
            }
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
    var parts = [[(String,Double,NSColor)]]()
    var select: ((Int) -> Void)?
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow,from:nil)
        let width = (bounds.width - 96) / CGFloat(points.count)
        let idx = Int(floor((point.x - 76)/width))
        if points.indices.contains(idx), point.y >= 12, point.y <= bounds.height - 26 { select?(idx) }
    }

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
        let plot = NSRect(x:76,y:34,width:bounds.width - 96,height:bounds.height - (daily ? 96 : 70))
        if daily {
            var legend: [(String,NSColor)] = [], totals: [String:Double] = [:]
            for day in parts {
                for part in day {
                    totals[part.0, default: 0] += part.1
                    if !legend.contains(where: { $0.0 == part.0 }) { legend.append((part.0,part.2)) }
                }
            }
            // Most studied first, as on Windows; packed from the left, each name as wide as it is: in even columns they
            // stood far apart (2026-12-19).
            legend = legend.enumerated().sorted { totals[$0.element.0]! != totals[$1.element.0]! ? totals[$0.element.0]! > totals[$1.element.0]! : $0.offset < $1.offset }.map { $0.element }
            let small = PixelTheme.smallFont(), end = bounds.width - 18, ly = bounds.height - 29
            func wide(_ text: String) -> CGFloat { (text as NSString).size(withAttributes: [.font: small]).width }
            var lx: CGFloat = 18
            for (n,item) in legend.enumerated() {
                let more = "외 \(legend.count - n)과목", span = 16 + wide(item.0)
                if lx + span > (n == legend.count - 1 ? end : end - wide(more) - 16) {
                    drawLine(more, font:small, color:StatsWindow.pencil, in:NSRect(x:lx,y:ly,width:end - lx,height:18), align:.left); break
                }
                item.1.setFill(); NSRect(x:lx,y:ly+3,width:12,height:12).fill()
                drawLine(item.0, font:small, color:StatsWindow.ink, in:NSRect(x:lx+16,y:ly,width:span,height:18), align:.left)
                lx += span + 16
            }
        }
        let longest = points.map(\.1).sorted(by: >)
        var most = max(longest.first ?? 0, 30)
        // One very long day flattened every other bar: the axis then stops at 1.5 times the next longest, and that bar is
        // broken at the top with its real time over it (2026-12-19, Windows: StatsWindow.PaintBars).
        if longest.count > 1 && longest[1] >= 30 && longest[0] > longest[1] * 2.5 { most = longest[1] * 1.5 }
        let step = [15.0, 30, 60, 120, 180, 240, 300, 600, 1200, 1800, 3000, 6000].first { most / $0 <= 5 } ?? 12000
        let top = (most / step).rounded(.up) * step
        func y(_ value: Double) -> CGFloat { plot.maxY - CGFloat(min(value, top) / top) * plot.height }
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
        // Today's column first: painted in its turn it covered the label of the bar before it.
        if let now = points.firstIndex(where: { $0.2 }) { StatsWindow.todayColumn.setFill(); NSRect(x: plot.minX + CGFloat(now) * slot, y: plot.minY - 22, width: slot, height: plot.height + 42).fill() }
        for (i, point) in points.enumerated() {
            let cx = plot.minX + (CGFloat(i) + 0.5) * slot
            if point.1 >= 0.5 {
                var base = 0.0
                for (_,minutes,color) in parts[i] {
                    color.setFill()
                    NSRect(x:cx - bar / 2,y:y(base + minutes),width:bar,height:y(base) - y(base + minutes)).fill()
                    base += minutes
                }
                StatsWindow.ink.setFill(); NSRect(x:cx - bar / 2,y:y(point.1),width:bar,height:plot.maxY - y(point.1)).frame()
                if point.1 > top { // broken: it runs past the top of the axis
                    let cut = NSBezierPath(), by = plot.minY + 14
                    cut.move(to: NSPoint(x: cx - bar / 2 - 2, y: by + 3)); cut.line(to: NSPoint(x: cx + bar / 2 + 2, y: by - 3))
                    cut.move(to: NSPoint(x: cx - bar / 2 - 2, y: by + 9)); cut.line(to: NSPoint(x: cx + bar / 2 + 2, y: by + 3))
                    cut.lineWidth = 3; (point.2 ? StatsWindow.todayColumn : StatsWindow.card).setStroke(); cut.stroke()
                }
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


/// Shared click targets keep hit testing in the same coordinate system as the
/// pixel artwork, including after a resize or a live refresh of today's record.
private final class RecordPage: NSView {
    var receipt = false
    var segments: [Segment] = []
    var daily: [Date:[String:Double]] = [:]
    var colors: [String:NSColor] = [:]
    var diary: [(at:Date,subject:String,feeling:Feeling)] = []
    var selected = Calendar.current.startOfDay(for:Date()) {
        didSet { detailPage = 0; needsDisplay = true }
    }
    private var detailPage = 0, skin = 0
    private var weekly = false
    private var actions: [(NSRect,() -> Void)] = []
    private let skins = ["공부 일지","영수증","학생증","도서관 대출증","기차표","엽서","영화표"]
    private let format = DateFormatter()
    private let cal = Calendar.current
    override var isFlipped: Bool { true }
    private func label(_ date: Date, _ pattern: String) -> String {
        format.dateFormat = pattern
        return format.string(from:date)
    }
    private func tile(_ name: String, _ box: NSRect, _ chosen: Bool = false, _ click: @escaping () -> Void) {
        let fill = chosen ? StatsWindow.board : Sprites.color(0xfcf5e7)
        PixelTheme.frame(box,fill:fill)
        drawLine(name,font:PixelTheme.font(13),color:chosen ? StatsWindow.chalk : StatsWindow.ink,in:box)
        actions.append((box,click))
    }
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow,from:nil)
        if let action = actions.first(where: { $0.0.contains(point) }) {
            action.1()
            needsDisplay = true
        }
    }
    override func draw(_ dirtyRect: NSRect) {
        actions.removeAll(keepingCapacity:true)
        PixelTheme.frame(bounds,fill:StatsWindow.card)
        guard bounds.width > 300, bounds.height > 180 else { return }
        if receipt { paintCard() } else { paintCalendar() }
    }
    private func paintCalendar() {
        let today = cal.startOfDay(for:Date())
        guard let month = cal.dateInterval(of:.month,for:selected),
              let tomorrow = cal.date(byAdding:.day,value:1,to:selected) else { return }
        let first = month.start, split = bounds.width * 0.55
        let cell = (split - 30)/7, h = (bounds.height - 80)/6
        let right = bounds.width - split - 12
        tile("‹",NSRect(x:16,y:10,width:cell,height:28)) { [weak self] in
            if let self, let day = self.cal.date(byAdding:.month,value:-1,to:self.selected) { self.selected = day }
        }
        tile("›",NSRect(x:16+cell*6,y:10,width:cell,height:28)) { [weak self] in
            if let self, let day = self.cal.date(byAdding:.month,value:1,to:self.selected) { self.selected = day }
        }
        tile(label(first,"yyyy년 M월")+"  ·  오늘",NSRect(x:19+cell,y:10,width:cell*5-6,height:28)) { [weak self] in self?.selected = today }
        for (i,name) in ["월","화","수","목","금","토","일"].enumerated() {
            drawLine(name,font:PixelTheme.font(),color:StatsWindow.pencil,in:NSRect(x:16+CGFloat(i)*cell,y:41,width:cell,height:20))
        }
        let tones = [0xf4f0e8,0xd4ece0,0x96d5b2,0x5fae90,0x387e72,0x25574e]
        let offset = (cal.component(.weekday,from:first) + 5) % 7
        for i in 0..<31 {
            guard let day = cal.date(byAdding:.day,value:i,to:first), day < month.end else { break }
            let n = i + offset
            let box = NSRect(x:18+CGFloat(n%7)*cell,y:65+CGFloat(n/7)*h,width:cell-4,height:h-4)
            let minutes = daily[day]?.values.reduce(0,+) ?? 0
            let bucket = minutes <= 0 ? 0 : minutes < 30 ? 1 : minutes < 60 ? 2 : minutes < 120 ? 3 : minutes < 240 ? 4 : 5
            Sprites.color(tones[bucket]).setFill()
            box.fill()
            if day == selected || day == today {
                (day == selected ? StatsWindow.ink : StatsWindow.today).setStroke()
                let path = NSBezierPath(rect:box); path.lineWidth = day == selected ? 3 : 1; path.stroke()
            }
            drawLine(String(i+1),font:PixelTheme.font(13),color:bucket >= 3 ? .white : StatsWindow.ink,in:box)
            actions.append((box,{ [weak self] in self?.selected = day }))
        }
        let total = Records.duration(Records.minutes(daily,from:selected,to:tomorrow))
        drawLine(label(selected,"M/d") + "   ·   " + total,font:PixelTheme.font(14),color:StatsWindow.ink,in:NSRect(x:split,y:10,width:right,height:28))
        var entries: [(Date,String)] = []
        for row in segments where row.end > selected && row.start < tomorrow {
            let a = label(max(selected,row.start),"HH:mm"), b = row.end >= tomorrow ? "24:00" : label(row.end,"HH:mm")
            entries.append((max(selected,row.start),"\(a)–\(b)   \(row.subject)"))
        }
        for mood in diary where mood.at >= selected && mood.at < tomorrow {
            entries.append((mood.at,label(mood.at,"HH:mm") + "   \(mood.subject) · \(mood.feeling.title)"))
        }
        entries.sort { $0.0 < $1.0 }
        let per = max(1,Int((bounds.height-92)/26)), last = max(0,(entries.count-1)/per)
        detailPage = min(last,detailPage)
        if entries.isEmpty { drawLine("이날의 공부 기록이 없어요.",font:PixelTheme.font(),color:StatsWindow.pencil,in:NSRect(x:split,y:52,width:right,height:30)) }
        for (i,item) in entries.dropFirst(detailPage*per).prefix(per).enumerated() {
            drawLine(item.1,font:PixelTheme.font(),color:StatsWindow.ink,in:NSRect(x:split,y:48+CGFloat(i)*26,width:right,height:24),align:.left)
        }
        if last == 0 { return }
        let bottom = bounds.height - 38
        tile("이전",NSRect(x:split,y:bottom,width:60,height:26)) { [weak self] in
            if let self { self.detailPage = max(0,self.detailPage-1) }
        }
        tile("다음",NSRect(x:split+right-60,y:bottom,width:60,height:26)) { [weak self] in
            if let self { self.detailPage = min(last,self.detailPage+1) }
        }
        drawLine("\(detailPage+1) / \(last+1)",font:PixelTheme.font(),color:StatsWindow.ink,in:NSRect(x:split,y:bottom,width:right,height:26))
    }
    private var key: String { "receipt\(skin)" }
    private var owned: Bool { skin == 0 || Extras.owns(key) }
    private func paintCard() {
        let w = bounds.width * 0.33, step = (bounds.height - 28) / 10
        tile("오늘",NSRect(x:16,y:14,width:w/2-2,height:step-3),!weekly) { [weak self] in self?.weekly = false }
        tile("이번 주",NSRect(x:18+w/2,y:14,width:w/2-2,height:step-3),weekly) { [weak self] in self?.weekly = true }
        for (i,name) in skins.enumerated() {
            let title = name + (i == 0 ? "  ·  무료" : Extras.owns("receipt\(i)") ? "  ·  보유" : "  ·  ★300")
            tile(title,NSRect(x:16,y:14+(CGFloat(i)+1.3)*step,width:w,height:step-3),i == skin) { [weak self] in self?.skin = i }
        }
        tile(owned ? "PNG 저장" : "★300에 영구 소장",NSRect(x:16,y:14+8.75*step,width:w,height:1.25*step),true) { [weak self] in self?.export() }
        guard let image = render() else { return }
        let width = CGFloat(image.width), height = CGFloat(image.height)
        let ratio = min((bounds.width-w-44)/width,(bounds.height-28)/height)
        let box = NSRect(x:(bounds.width+w+16-width*ratio)/2,y:(bounds.height-height*ratio)/2,width:width*ratio,height:height*ratio)
        NSImage(cgImage:image,size:NSSize(width:width,height:height)).draw(in:box,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
    }
    private func render() -> CGImage? {
        let today = cal.startOfDay(for:Date())
        let offset = (cal.component(.weekday,from:today)+5)%7
        let start = weekly ? cal.date(byAdding:.day,value:-offset,to:today)! : today
        var totals: [String:Double] = [:]
        for (day,parts) in daily where day >= start && day <= today {
            for (name,minutes) in parts { totals[name,default:0] += minutes }
        }
        let rows = totals.sorted { $0.value > $1.value }, total = totals.values.reduce(0,+)
        let height = 520 + max(1,rows.count)*46
        guard let cg = CGContext(data:nil,width:800,height:height,bitsPerComponent:8,bytesPerRow:0,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        cg.translateBy(x:0,y:CGFloat(height)); cg.scaleBy(x:1,y:-1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:cg,flipped:true)
        defer { NSGraphicsContext.restoreGraphicsState() }
        let band = Sprites.color([0x356758,0x564d48,0x3b6091,0x8a543d,0x35516c,0xa55565,0x7a3955][skin])
        let paper = Sprites.color([0xf7f1dd,0xfffef3,0xe6f2fd,0xf7ebd6,0xf0f7f6,0xffeff0,0xfcecc8][skin])
        let ink = StatsWindow.ink
        func rect(_ color:NSColor,_ x:Int,_ y:Int,_ w:Int,_ h:Int) {
            color.setFill(); NSRect(x:CGFloat(x),y:CGFloat(y),width:CGFloat(w),height:CGFloat(h)).fill()
        }
        func line(_ text:String,_ color:NSColor,_ size:CGFloat,_ x:Int,_ y:Int,_ width:Int) {
            drawLine(text,font:PixelTheme.font(size),color:color,
                     in:NSRect(x:CGFloat(x),y:CGFloat(y),width:CGFloat(width),height:size+12),align:.left)
        }
        rect(paper,0,0,800,height)
        rect(band,0,0,800,80)
        line("공부 친구   /   "+skins[skin],.white,25,36,22,440)
        let days = weekly ? label(start,"M/d")+" – "+label(today,"M/d") : label(today,"yyyy.MM.dd")
        line(days,.white,25,556,22,220)
        if skin == 2 { rect(.white,39,98,318,192) }
        if skin == 3 { for i in 0..<6 { rect(band,10,120+i*30,9,13) } }
        if skin == 4 { for i in 0..<10 { rect(band,367,90+i*22,4,13) } }
        if skin == 5 { for i in 0..<10 { rect(band,734,105+i*8,8,5) } }
        if skin == 6 { for i in 0..<22 { rect(.white,i*37+6,5,16,9) } }
        let actor = Look.parse(Settings.get("style"),girl:Settings.get("look") == "girl").withExtras(Settings.get("lookExtras"))
        let dressed = actor.withCustomization(Customization.parse(Settings.get("customization"),actor))
        Sprites.draw(.content,dressed,left:48,top:115,scale:4,decor:Sprites.Decor(drink:.mug))
        if let pet = AnimalShop.mine() { AnimalPortrait.draw(pet,mood:"happy",t:0,since:0,box:NSRect(x:223,y:153,width:126,height:126)) }
        line(weekly ? "이번 주 공부 시간" : "오늘 공부 시간",band,25,400,130,350)
        line(Records.duration(total),ink,40,398,177,375)
        let mood = Feelings.diary().last { $0.at >= start }?.feeling.title
        line("\(rows.count)과목" + (mood.map { "   ·   " + $0 } ?? ""),band,20,400,247,360)
        for i in stride(from:0,to:800,by:20) { rect(band,i,310,12,3) }
        var y = 340
        for item in rows {
            let color = colors[item.key] ?? Planner.spines[0]
            rect(color,48,y+8,20,20)
            line(item.key,ink,25,80,y,260)
            rect(color,360,y+11,Int(item.value/max(1,total)*180),14)
            line(Records.duration(item.value),ink,25,565,y,215)
            y += 46
        }
        if rows.isEmpty { line("아직 기록이 없어요.",ink,25,48,y,500) }
        let footer = height - 126
        rect(band,40,footer,720,3)
        if [1,2,4,6].contains(skin) {
            for i in 0..<48 { rect(band,46+i*7,footer+28,2+(i*i+skin)%5,48) }
        } else { line("공부 친구   ·   STUDY PET",band,20,46,footer+36,345) }
        let captions = ["오늘도 한 걸음","합계  ·  \(Int(total))분","자율 학습실","열람 완료","공부역  →  꿈역","나에게 보내는 엽서","상영 종료"]
        line(captions[skin],band,25,442,footer+31,330)
        return cg.makeImage()
    }
    private func export() {
        do {
            if !owned {
                let alert = PixelAlert()
                alert.messageText = "\(skins[skin]) 스킨을 ★300에 영구 소장할까요?"
                alert.addButton(withTitle:"구매"); alert.addButton(withTitle:"취소")
                guard alert.runModal() == .alertFirstButtonReturn else { return }
                if try !Extras.buy(key,300,Extras.minutes) {
                    let note = PixelAlert(); note.messageText = "별이 부족해요."; note.runModal()
                }
                return
            }
            let file = NSSavePanel()
            file.allowedContentTypes = [.png]
            file.nameFieldStringValue = "공부-"+skins[skin]+"-"+label(Date(),"yyyyMMdd")+".png"
            guard file.runModal() == .OK, let url = file.url, let image = render(),
                  let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { return }
            try data.write(to:url,options:.atomic)
            let note = PixelAlert()
            note.messageText = "기록 카드를 저장했어요."
            note.addButton(withTitle:"폴더 열기"); note.addButton(withTitle:"닫기")
            if note.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        } catch { PixelAlert(error:error).runModal() }
    }
}
