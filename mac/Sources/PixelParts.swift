import AppKit

/// The controls every window shares, painted as on Windows (PixelStyle.cs, PixelDress.cs, PixelStepper.cs, InputForm.cs).
/// They stay AppKit controls, so Return, Tab, VoiceOver and the self-test keep working; only the painting is ours.
enum PixelKind { case normal, primary, danger, good, chip, tab, mine, check }

extension PixelTheme {
    static let paper = Sprites.color(0xF6EBD3), cream = Sprites.color(0xFFF9EC), yellow = Sprites.color(0xFFCB4C), picked = Sprites.color(0xFFE8A6)
    static let offText = Sprites.color(0xA39581), quiet = Sprites.color(0x827060), head = Sprites.color(0xEFDBB6), stripe = Sprites.color(0xFBF2DF)

    /// face, light edge, shade edge
    static func colors(_ kind: PixelKind, active: Bool) -> (face: Int, light: Int, shade: Int) {
        switch kind {
        case .danger: return (0xEE6A55, 0xFFA08F, 0xBF4734)
        case .good: return (0x5DB070, 0x93D9A0, 0x3D8650)
        case .mine: return (0xD6EAFF, 0xF0F7FF, 0xA9C9EE)
        case .check: return (0xFFF6E2, 0xFFFFFF, 0xE6D2AC) // on or off, the box says it
        case _ where active || kind == .primary: return (0xFFCB4C, 0xFFE7A0, 0xE3A12A)
        case .tab: return (0xEFDBB6, 0xFAEED6, 0xCFB080)
        default: return (0xFFF6E2, 0xFFFFFF, 0xE6D2AC)
        }
    }
    /// A rectangle with its four corner pixels left out.
    static func notched(_ r: NSRect, _ n: CGFloat = 2) { r.insetBy(dx: n, dy: 0).fill(); r.insetBy(dx: 0, dy: n).fill() }
    /// A flat card: a notched ink outline around a fill.
    static func frame(_ r: NSRect, fill: NSColor = cream, edge: NSColor = ink) {
        edge.setFill(); notched(r); fill.setFill(); r.insetBy(dx: 2, dy: 2).fill()
    }
    static func label(_ text: String, font: NSFont = font(), color: NSColor = ink, wraps: Bool = false) -> NSTextField {
        let l = wraps ? NSTextField(wrappingLabelWithString: text) : NSTextField(labelWithString: text)
        l.font = font; l.textColor = color; l.isSelectable = false
        if text.contains(AnimalShop.star) { l.attributedStringValue = PetText.starred(text,font:font,color:color) }
        if !wraps { l.sizeToFit() }
        return l
    }
    /// A card's name as it fits: one too long drops its last word (하늘 구름 벽지 → 하늘 구름). Shrinking a pixel font blurs it.
    static func shorten(_ text: String, _ font: NSFont, _ width: CGFloat) -> String {
        guard textWidth(text, font) > width, let space = text.lastIndex(of: " ") else { return text }
        return String(text[..<space])
    }
}

extension NSWindow {
    /// The tan title bar over a window's paper (Windows: PixelDress.TitleBar).
    func dressPixel() { titlebarAppearsTransparent = true; backgroundColor = PixelTheme.head }
}

/// A window's paper.
final class PixelPage: NSView {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { PixelTheme.paper.setFill(); bounds.fill() }
}

/// A flat card that other views sit on.
final class PixelCard: NSView {
    var fill = PixelTheme.cream
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { PixelTheme.frame(bounds, fill: fill) }
}

/// The chalkboard band dialogs open with: chalk words on the board, a wooden rail under it (Windows: Ui.BoardHeader).
final class PixelBoard: NSView {
    private let title: String, note: String
    init(_ title: String, width: CGFloat, note: String = "") { self.title = title; self.note = note; super.init(frame: NSRect(x: 0, y: 0, width: width, height: note.isEmpty ? 48 : 66)) }
    required init?(coder: NSCoder) { fatalError("not used") }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0x2F5D50).setFill(); bounds.fill()
        Sprites.color(0xA8744A).setFill(); NSRect(x: 0, y: bounds.height - 6, width: bounds.width, height: 6).fill()
        Sprites.color(0xC99668).setFill(); NSRect(x: 0, y: bounds.height - 6, width: bounds.width, height: 2).fill()
        drawLine(title, font: PixelTheme.font(24), color: Sprites.color(0xEEF2E6), in: NSRect(x: 14, y: 2, width: bounds.width - 28, height: 38), align: .left)
        drawLine(note, font: PixelTheme.font(), color: Sprites.color(0xB9CDBF), in: NSRect(x: 14, y: 38, width: bounds.width - 28, height: 18), align: .left)
    }
}

/// The wooden buttons: an ink outline with its corner pixels cut, a light edge and a shade, and a lip that goes when pressed.
class PixelButton: NSButton {
    var kind = PixelKind.normal { didSet { needsDisplay = true } }
    var face = PixelTheme.font() // not `font`: NSButton's own initialisers put the system font back
    var picture: NSImage?        // over the words (놀이's games, 교실 배치's desks)
    var beside = false           // or left of them (1대1's games)
    var glow = false { didSet { if glow != oldValue { needsDisplay = true } } } // a paler face for a moment: a button waiting to be pressed pulses
    private var hovered = false
    private var tracking: NSTrackingArea?
    private var lip: CGFloat { kind == .chip || kind == .tab || bounds.height < 30 ? 2 : 4 }
    private var words: NSAttributedString {
        let p = NSMutableParagraphStyle(); p.alignment = kind == .check ? .left : .center; p.lineBreakMode = title.contains("\n") ? .byWordWrapping : .byTruncatingTail
        let white = isEnabled && (kind == .danger || kind == .good)
        let color = !isEnabled ? PixelTheme.offText : white ? NSColor.white : PixelTheme.ink
        let text = NSMutableAttributedString(attributedString:PetText.starred(title,font:face,color:color,star:isEnabled && (kind == .primary || state == .on) ? Sprites.color(0xFFFBE8) : PetText.gold)) // a gold star is lost on yellow
        text.addAttribute(.paragraphStyle,value:p,range:NSRange(location:0,length:text.length))
        return text
    }
    override var intrinsicContentSize: NSSize {
        let size = words.size()
        return NSSize(width: max(ceil(size.width), picture?.size.width ?? 0) + (kind == .check ? 38 : kind == .chip || kind == .tab ? 20 : 26),
                      height: picture.map { $0.size.height + ceil(size.height) + 24 } ?? (kind == .chip || kind == .tab || kind == .check ? 28 : 32))
    }
    override func sizeToFit() { setFrameSize(intrinsicContentSize) }
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsets() } // the face fills the frame; the system bezel's margins closed a stack's gaps
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; needsDisplay = true }
    override func resetCursorRects() { if isEnabled { addCursorRect(bounds, cursor: .pointingHand) } }
    override func draw(_ dirtyRect: NSRect) {
        let on = state == .on || keyEquivalent == "\r", sunk = cell?.isHighlighted == true || !isEnabled
        let paint = isEnabled ? PixelTheme.colors(kind, active: on) : (face: 0xE3D8C2, light: 0xE3D8C2, shade: 0xE3D8C2)
        PixelTheme.raised(bounds, face: paint.face, light: paint.light, shade: paint.shade, lip: lip, flipped: isFlipped, sunk: sunk, lit: (hovered || glow) && isEnabled && !sunk)
        var body = NSRect(x: 4, y: sunk ? lip : 0, width: bounds.width - 8, height: bounds.height - lip)
        if kind == .tab && on { PixelTheme.ink.setFill(); NSRect(x: 8, y: isFlipped ? body.maxY - 6 : body.minY + 4, width: bounds.width - 16, height: 2).fill() } // the open tab, told by more than its colour
        if kind == .check { // a pixel tick box before the words
            let box = NSRect(x: 7, y: body.minY + ((body.height - 14) / 2).rounded(.down), width: 14, height: 14)
            (isEnabled ? PixelTheme.ink : PixelTheme.offText).setFill(); PixelTheme.notched(box, 1)
            (state == .on ? PixelTheme.yellow : NSColor.white).setFill(); box.insetBy(dx: 2, dy: 2).fill()
            if state == .on {
                PixelTheme.ink.setFill()
                for (x, y) in [(3, 6), (5, 8), (7, 8), (9, 6), (11, 4)] { NSRect(x: box.minX + CGFloat(x) - 1, y: box.minY + CGFloat(y) - 1, width: 2, height: 2).fill() }
            }
            body.origin.x = box.maxX + 5; body.size.width = bounds.width - body.minX - 4
        }
        if let picture, beside {
            picture.draw(in: NSRect(x: 8, y: body.minY + ((body.height - picture.size.height) / 2).rounded(.down), width: picture.size.width, height: picture.size.height),
                         from: .zero, operation: .sourceOver, fraction: isEnabled ? 1 : 0.5, respectFlipped: true, hints: nil)
            body.origin.x += picture.size.width + 8; body.size.width -= picture.size.width + 8
        } else if let picture {
            picture.draw(in: NSRect(x: ((bounds.width - picture.size.width) / 2).rounded(.down), y: body.minY + (title.isEmpty ? ((body.height - picture.size.height) / 2).rounded(.down) : 8), width: picture.size.width, height: picture.size.height),
                         from: .zero, operation: .sourceOver, fraction: isEnabled ? 1 : 0.5, respectFlipped: true, hints: nil)
            body.origin.y += picture.size.height + 8; body.size.height -= picture.size.height + 8
        }
        let text = words, size = text.boundingRect(with: NSSize(width: body.width, height: 1000), options: [.usesLineFragmentOrigin]).size
        let at = NSRect(x: body.minX, y: (body.midY - size.height / 2).rounded(), width: body.width, height: ceil(size.height))
        if isEnabled && (kind == .danger || kind == .good) { // a drop shadow under white words
            let shade = NSMutableAttributedString(attributedString: text)
            shade.addAttribute(.foregroundColor, value: Sprites.color(paint.shade), range: NSRange(location: 0, length: shade.length))
            shade.draw(with: at.offsetBy(dx: 0, dy: 1), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
        text.draw(with: at, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        if window?.firstResponder === self {
            let dots = NSBezierPath(rect: NSRect(x: 4.5, y: (sunk ? lip : 0) + 4.5, width: bounds.width - 9, height: bounds.height - lip - 9))
            dots.setLineDash([1, 2], count: 2, phase: 0); PixelTheme.ink.setStroke(); dots.stroke()
        }
    }
}

/// A button or tick box that runs a closure: windows build their rows anew on every change.
final class ClosureButton: PixelButton {
    private var run: () -> Void = {}
    convenience init(_ title: String, kind: PixelKind = .normal, checkbox: Bool = false, on: Bool = false, _ run: @escaping () -> Void) {
        if checkbox { self.init(checkboxWithTitle: title, target: nil, action: nil); state = on ? .on : .off }
        else { self.init(title: title, target: nil, action: nil) }
        self.kind = checkbox ? .check : kind
        self.run = run; target = self; action = #selector(clicked)
        sizeToFit()
    }
    func runFromButton(_ action: @escaping (ClosureButton) -> Void) { run = { [weak self] in if let self { action(self) } } }
    @objc private func clicked() { run() }
}

/// A drop-down: a white pixel box with the choice in it, its list the same menu as a right click's.
final class PixelPopUp: NSPopUpButton {
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.frame(bounds, fill: .white)
        drawLine(titleOfSelectedItem ?? "", font: PixelTheme.font(), color: PixelTheme.ink, in: NSRect(x: 9, y: 0, width: bounds.width - 30, height: bounds.height), align: .left)
        PixelTheme.ink.setFill()
        for i in 0..<3 {
            let y = isFlipped ? bounds.midY - 3 + CGFloat(i) * 2 : bounds.midY + 1 - CGFloat(i) * 2
            NSRect(x: bounds.maxX - 19 + CGFloat(i) * 2, y: y, width: 10 - CGFloat(i) * 4, height: 2).fill()
        }
    }
    override func mouseDown(with event: NSEvent) { drop() }
    override func keyDown(with event: NSEvent) { if [49, 125, 36].contains(event.keyCode) { drop() } else { super.keyDown(with: event) } } // Space, down, Return
    override func accessibilityPerformPress() -> Bool { drop(); return true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    private func drop() {
        let menu = NSMenu(); menu.autoenablesItems = false
        for (i, title) in itemTitles.enumerated() {
            menu.addItem(ClosureMenuItem(title, on: i == indexOfSelectedItem) { [weak self] in
                guard let self else { return }
                self.selectItem(at: i); self.needsDisplay = true; self.sendAction(self.action, to: self.target)
            })
        }
        PixelTheme.showMenu(menu, below: self)
    }
}

/// A text box in a white pixel frame, its words centred in the height.
class PixelField: NSTextField {
    override class var cellClass: AnyClass? { get { PixelFieldCell.self } set {} }
    override init(frame: NSRect) {
        super.init(frame: frame)
        isEditable = true; isSelectable = true; isBordered = false; isBezeled = false; drawsBackground = false; focusRingType = .none
        font = PixelTheme.font(); textColor = PixelTheme.ink
        cell?.isScrollable = true; cell?.wraps = false; cell?.usesSingleLineMode = true
    }
    required init?(coder: NSCoder) { fatalError("not used") }
}
private final class PixelFieldCell: NSTextFieldCell {
    private var typing = false
    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        if typing { return super.drawingRect(forBounds: rect) }
        let height = ceil(NSLayoutManager().defaultLineHeight(for: font ?? PixelTheme.font())) + 2
        return super.drawingRect(forBounds: NSRect(x: rect.minX + 7, y: rect.minY + ((rect.height - height) / 2).rounded(.down), width: rect.width - 14, height: height))
    }
    override func edit(withFrame rect: NSRect, in view: NSView, editor: NSText, delegate: Any?, event: NSEvent?) {
        let inner = drawingRect(forBounds: rect); typing = true; defer { typing = false }
        super.edit(withFrame: inner, in: view, editor: editor, delegate: delegate, event: event)
    }
    override func select(withFrame rect: NSRect, in view: NSView, editor: NSText, delegate: Any?, start: Int, length: Int) {
        let inner = drawingRect(forBounds: rect); typing = true; defer { typing = false }
        super.select(withFrame: inner, in: view, editor: editor, delegate: delegate, start: start, length: length)
    }
    override func draw(withFrame rect: NSRect, in view: NSView) { PixelTheme.frame(rect, fill: .white); drawInterior(withFrame: rect, in: view) }
}

/// Rows in the small pixel font inside a frame, the picked one yellow; columns with titles get a tan header (Windows: PixelDress.Table).
final class PixelTable: NSView, NSTableViewDataSource, NSTableViewDelegate {
    let table = NSTableView()
    private let scroll = NSScrollView()
    private let titled: Bool
    var rows: [[String]] = [] { didSet { table.reloadData() } }
    var marked: (Int) -> Bool = { _ in false } // a long record keeps its pink
    var ink: (_ row: Int, _ column: Int) -> NSColor? = { _, _ in nil }
    var picked: () -> Void = {}, opened: () -> Void = {}
    var selected: Int? { rows.indices.contains(table.selectedRow) ? table.selectedRow : nil }
    override var isFlipped: Bool { true }

    init(frame: NSRect, columns: [(title: String, width: CGFloat)]) {
        titled = columns.contains { !$0.title.isEmpty }
        super.init(frame: frame)
        let top: CGFloat = titled ? 26 : 0
        scroll.frame = NSRect(x: 2, y: 2 + top, width: frame.width - 4, height: frame.height - 4 - top); scroll.autoresizingMask = [.width, .height]
        scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.borderType = .noBorder; scroll.backgroundColor = PixelTheme.cream; addSubview(scroll)
        for (i, c) in columns.enumerated() {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(String(i))); column.title = c.title; column.width = c.width; table.addTableColumn(column)
        }
        table.headerView = nil // the titles are a strip of our own: macOS 26 paints the whole window behind a native header
        table.style = .fullWidth; table.backgroundColor = PixelTheme.cream; table.intercellSpacing = .zero; table.rowHeight = 28; table.focusRingType = .none
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.dataSource = self; table.delegate = self; table.target = self; table.doubleAction = #selector(open)
        scroll.documentView = table; table.sizeLastColumnToFit()
        if titled { addSubview(PixelTableHead(table, frame: NSRect(x: 2, y: 2, width: frame.width - 4, height: top))) }
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func draw(_ dirtyRect: NSRect) { PixelTheme.frame(bounds) }
    @objc private func open() { if table.clickedRow >= 0 { opened() } }
    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }
    func tableViewSelectionDidChange(_ notification: Notification) { picked() }
    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let view = PixelTableRow()
        view.back = marked(row) ? StatsWindow.longRow : row % 2 == 1 && titled ? PixelTheme.stripe : PixelTheme.cream
        return view
    }
    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard let column, let i = Int(column.identifier.rawValue), rows[row].indices.contains(i) else { return nil }
        let cell = NSTableCellView(frame: NSRect(x: 0, y: 0, width: column.width, height: table.rowHeight))
        let label = PixelTheme.label(rows[row][i], font: PixelTheme.smallFont(15)); label.lineBreakMode = .byTruncatingTail
        label.frame = NSRect(x: 8, y: ((table.rowHeight - label.frame.height) / 2).rounded(.down), width: max(1, column.width - 12), height: label.frame.height)
        if let colour = ink(row, i) { label.textColor = colour }
        label.autoresizingMask = [.width]; cell.addSubview(label); cell.textField = label
        return cell
    }
}
private final class PixelTableRow: NSTableRowView {
    var back = PixelTheme.cream
    override var isEmphasized: Bool { get { false } set {} } // the words stay ink on the yellow row
    override func drawBackground(in dirtyRect: NSRect) { back.setFill(); bounds.fill() }
    override func drawSelection(in dirtyRect: NSRect) { PixelTheme.picked.setFill(); bounds.fill() }
}
private final class PixelTableHead: NSView {
    private let table: NSTableView
    init(_ table: NSTableView, frame: NSRect) { self.table = table; super.init(frame: frame); autoresizingMask = [.width] }
    required init?(coder: NSCoder) { fatalError("not used") }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.head.setFill(); bounds.fill()
        for (i, column) in table.tableColumns.enumerated() {
            let r = table.rect(ofColumn: i)
            drawLine(column.title, font: PixelTheme.font(), color: PixelTheme.ink, in: NSRect(x: r.minX + 8, y: 0, width: r.width - 12, height: bounds.height - 2), align: .left)
            PixelTheme.ink.setFill(); NSRect(x: r.maxX - 1, y: 3, width: 1, height: bounds.height - 8).fill()
        }
        PixelTheme.ink.setFill(); NSRect(x: 0, y: bounds.height - 2, width: bounds.width, height: 2).fill()
    }
}

/// − [▮▮▮▯▯] + 120%: press −/+, click or drag the bar, or use the arrow keys; one cell is 5% (Windows: PixelStepper).
final class PixelStepper: NSView {
    private let low: Int, high: Int, step = 5
    private(set) var value: Int
    var changed: (Int) -> Void = { _ in }
    private var minus: StepperButton!, plus: StepperButton!
    private var cells: Int { (high - low) / step + 1 }
    private var bar: NSRect { NSRect(x: 38, y: 6, width: bounds.width - 152, height: bounds.height - 16) }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(frame: NSRect, _ range: ClosedRange<Int>, value: Int, title: String) {
        low = range.lowerBound; high = range.upperBound; self.value = value
        super.init(frame: frame)
        minus = StepperButton(plus: false) { [weak self] in self?.pick((self?.value ?? 0) - 5) }
        plus = StepperButton(plus: true) { [weak self] in self?.pick((self?.value ?? 0) + 5) }
        for b in [minus!, plus!] { b.frame = NSRect(x: 0, y: 0, width: 32, height: bounds.height); addSubview(b) }
        plus.setFrameOrigin(NSPoint(x: bounds.width - 108, y: 0))
        minus.setAccessibilityLabel(title + " 작게"); plus.setAccessibilityLabel(title + " 크게")
        setAccessibilityElement(true); setAccessibilityRole(.slider); setAccessibilityLabel(title)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    /// Shows a value without saying it changed (기본 크기로 되돌리기).
    func show(_ v: Int) { value = v; needsDisplay = true }
    private func pick(_ v: Int) {
        let next = max(low, min(high, v))
        if next != value { show(next); changed(next) }
    }
    private func pick(at x: CGFloat) { pick(low + max(0, min(cells - 1, Int((x - bar.minX) * CGFloat(cells) / bar.width))) * step) }
    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self); pick(at: convert(event.locationInWindow, from: nil).x) }
    override func mouseDragged(with event: NSEvent) { pick(at: convert(event.locationInWindow, from: nil).x) }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123, 125: pick(value - step)
        case 124, 126: pick(value + step)
        default: super.keyDown(with: event)
        }
    }
    override func accessibilityValue() -> Any? { "\(value)%" }
    override func accessibilityPerformIncrement() -> Bool { pick(value + step); return true }
    override func accessibilityPerformDecrement() -> Bool { pick(value - step); return true }
    override func draw(_ dirtyRect: NSRect) {
        let n = cells
        for i in 0..<n {
            let x0 = (bar.minX + bar.width * CGFloat(i) / CGFloat(n)).rounded(), x1 = (bar.minX + bar.width * CGFloat(i + 1) / CGFloat(n)).rounded()
            let cell = NSRect(x: x0, y: bar.minY, width: max(1, x1 - x0 - 1), height: bar.height)
            PixelTheme.ink.setFill(); cell.fill()
            (low + i * step <= value ? PixelTheme.yellow : PixelTheme.cream).setFill(); cell.insetBy(dx: 1, dy: 1).fill()
            if low + i * step == 100 { PixelTheme.ink.setFill(); NSRect(x: cell.minX, y: bar.maxY + 1, width: cell.width, height: 2).fill() } // where 100% sits
        }
        drawLine("\(value)%", font: PixelTheme.font(24), color: PixelTheme.ink, in: NSRect(x: bounds.width - 72, y: 0, width: 72, height: bounds.height - 4), align: .right)
        if window?.firstResponder === self {
            let dots = NSBezierPath(rect: bar.insetBy(dx: -2.5, dy: -2.5)); dots.setLineDash([1, 2], count: 2, phase: 0); PixelTheme.ink.setStroke(); dots.stroke()
        }
    }
}

/// A pair of signs drawn on the same grid so their centers match the button face.
private final class StepperButton: PixelButton {
    private let plus: Bool
    private let run: () -> Void
    init(plus: Bool, run: @escaping () -> Void) {
        self.plus = plus; self.run = run
        super.init(frame: .zero)
        title = ""; target = self; action = #selector(clicked)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    @objc private func clicked() { run() }
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let sunk = cell?.isHighlighted == true || !isEnabled
        let center = NSPoint(x: bounds.midX, y: (bounds.height - 4) / 2 + (sunk ? 4 : 0))
        (isEnabled ? PixelTheme.ink : PixelTheme.offText).setFill()
        NSRect(x: center.x - 6, y: center.y - 1, width: 12, height: 2).fill()
        if plus { NSRect(x: center.x - 1, y: center.y - 6, width: 2, height: 12).fill() }
    }
}

/// NSAlert's questions on the planner's paper: a chalkboard title, the words, a field or list, and wooden buttons
/// (Windows: InputForm). It answers as NSAlert does; the title bar's ✕ and Esc answer none of the buttons.
final class PixelAlert: NSObject, NSWindowDelegate {
    var messageText = "", informativeText = ""
    var accessoryView: NSView?
    private(set) var buttons: [PixelButton] = []
    let window: NSWindow = PixelDialog(contentRect: NSRect(x: 0, y: 0, width: 340, height: 200), styleMask: [.titled, .closable], backing: .buffered, defer: false)

    override init() {
        super.init()
        window.isReleasedWhenClosed = false; window.delegate = self; window.level = .modalPanel; window.dressPixel()
    }
    convenience init(error: Error) { self.init(); messageText = error.localizedDescription }
    @discardableResult func addButton(withTitle title: String) -> PixelButton {
        let answer = NSApplication.ModalResponse(rawValue: NSApplication.ModalResponse.alertFirstButtonReturn.rawValue + buttons.count)
        let b = ClosureButton(title) { NSApp.stopModal(withCode: answer) }
        b.keyEquivalent = buttons.isEmpty ? "\r" : title == "취소" ? "\u{1b}" : ""
        buttons.append(b)
        return b
    }
    func layout() {
        if buttons.isEmpty { addButton(withTitle: "확인") }
        // A heading over more is the board's title; a sentence on its own, or too long for the board, goes under it.
        let short = (!informativeText.isEmpty || accessoryView != nil) && !messageText.contains("\n") && textWidth(messageText, PixelTheme.font(24)) < 390
        window.title = short ? messageText : "공부 친구"
        let said = PixelTheme.label((short ? [informativeText] : [messageText, informativeText]).filter { !$0.isEmpty }.joined(separator: "\n"), wraps: true)
        let wide = said.sizeThatFits(NSSize(width: 420, height: 2000))
        let row = buttons.map { $0.intrinsicContentSize.width }.reduce(0, +) + CGFloat(buttons.count - 1) * 8
        let width = max(300, ceil(textWidth(window.title, PixelTheme.font(24))) + 32, ceil(wide.width), row, accessoryView?.frame.width ?? 0), pad: CGFloat = 16
        let page = PixelPage(); var y = pad
        let board = PixelBoard(window.title, width: width); board.setFrameOrigin(NSPoint(x: pad, y: y)); page.addSubview(board); y += 60
        if !said.stringValue.isEmpty { said.frame = NSRect(x: pad, y: y, width: width, height: ceil(wide.height)); page.addSubview(said); y = said.frame.maxY + 12 }
        if let accessoryView { accessoryView.setFrameOrigin(NSPoint(x: pad, y: y)); page.addSubview(accessoryView); y = accessoryView.frame.maxY + 14 }
        var x = pad + width - row
        for b in buttons { b.sizeToFit(); b.setFrameOrigin(NSPoint(x: x, y: y)); page.addSubview(b); x = b.frame.maxX + 8 }
        page.frame = NSRect(x: 0, y: 0, width: width + 2 * pad, height: y + 32 + pad)
        let first = window.initialFirstResponder
        window.setContentSize(page.frame.size); window.contentView = page; window.initialFirstResponder = first
    }
    @discardableResult func runModal() -> NSApplication.ModalResponse {
        layout(); window.center()
        let answer = NSApp.runModal(for: window)
        window.orderOut(nil)
        return answer
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(withCode: .abort); return false }
    static func tell(_ text: String) { let a = PixelAlert(); a.messageText = text; a.runModal() }
    /// Which answer, from 0; closing the window is none of them.
    static func ask(_ title: String, _ text: String, _ answers: [String]) -> Int {
        let a = PixelAlert(); a.messageText = title; a.informativeText = text
        for answer in answers { a.addButton(withTitle: answer) }
        return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
    }
}
private final class PixelDialog: NSWindow {
    override func cancelOperation(_ sender: Any?) { NSApp.stopModal(withCode: .abort) }
}
