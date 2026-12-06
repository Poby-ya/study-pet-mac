import AppKit

/// 교실 배치 (2026-12-06): pick 3×1, 5×1 or 3×2, then click a desk to choose who sits there (me too).
/// The desks are laid out as the classroom shows them, the back row on top; mine is blue, as my bubble is.
/// Windows: ClassroomWindow.cs.
final class ClassroomWindow: NSWindow {
    static let meBlue = Sprites.color(0xD6EAFF)
    private let current: () -> (layout: String, cells: [String])
    private let describe: (String) -> String // a friend's id → "이름\n상태"; "" when they're not in the room
    private let choices: (Int) -> NSMenu     // who can sit at a desk
    private let setLayout: (String) -> Void
    private let page = FlippedView()

    init(current: @escaping () -> (layout: String, cells: [String]), describe: @escaping (String) -> String,
         choices: @escaping (Int) -> NSMenu, setLayout: @escaping (String) -> Void) {
        self.current = current; self.describe = describe; self.choices = choices; self.setLayout = setLayout
        super.init(contentRect: NSRect(x: 0, y: 0, width: 380, height: 260), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "교실 배치 · 공부 친구"; isReleasedWhenClosed = false; backgroundColor = Planner.paper
        level = .floating // beside the desk, which floats too
        contentView = page
        rebuild()
        center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    func rebuild() {
        let (layout, cells) = current()
        let (columns, rows) = Classroom.size(layout)
        page.subviews.forEach { $0.removeFromSuperview() }
        let pad: CGFloat = 18, cellWidth: CGFloat = 112, cellHeight: CGFloat = 66, gap: CGFloat = 8
        let width = max(CGFloat(columns) * cellWidth + CGFloat(columns - 1) * gap, 330)
        let intro = NSTextField(labelWithString: "배치를 고르고, 칸을 눌러 앉을 친구를 정해요.")
        intro.frame = NSRect(x: pad, y: pad, width: width, height: 20); page.addSubview(intro)
        var x = pad
        for choice in Classroom.layouts {
            let button = NSButton(title: choice.replacingOccurrences(of: "x", with: " × "), target: self, action: #selector(pickLayout(_:)))
            button.bezelStyle = .rounded; button.identifier = NSUserInterfaceItemIdentifier(choice)
            button.keyEquivalent = choice == layout ? "\r" : "" // the one in use shows as the window's default
            button.setAccessibilityLabel(choice.replacingOccurrences(of: "x", with: " 곱하기 ") + " 배치")
            button.sizeToFit(); button.frame = NSRect(x: x, y: pad + 28, width: max(76, button.frame.width), height: 30)
            page.addSubview(button); x += button.frame.width + 6
        }
        let top = pad + 70
        for (i, id) in cells.enumerated() {
            let me = id == Classroom.me
            let who = me ? "" : describe(id)
            let tile = DeskTile(frame: NSRect(x: pad + CGFloat(i % columns) * (cellWidth + gap), y: top + CGFloat(i / columns) * (cellHeight + gap), width: cellWidth, height: cellHeight))
            tile.text = me ? "나" : who.isEmpty ? "빈자리" : who
            tile.fill = me ? Self.meBlue : who.isEmpty ? Planner.paper : .white
            tile.edge = me ? .systemBlue : Sprites.color(0xC9B89A)
            tile.ink = me || !who.isEmpty ? PetWindow.ink : .gray
            tile.bold = me
            tile.setAccessibilityLabel("\(rows > 1 ? (i / columns == 0 ? "뒷줄 " : "앞줄 ") : "")\(i % columns + 1)번 자리, \(tile.text.replacingOccurrences(of: "\n", with: " "))")
            let cell = i
            tile.clicked = { [weak self] tile in
                guard let self else { return }
                self.choices(cell).popUp(positioning: nil, at: NSPoint(x: 0, y: tile.bounds.height + 2), in: tile)
                DispatchQueue.main.async { [weak self] in self?.rebuild() } // after a choice the desks show it
            }
            page.addSubview(tile)
        }
        let bottom = top + CGFloat(rows) * (cellHeight + gap) + 2
        let hint = NSTextField(labelWithString: rows > 1 ? "위가 뒷줄, 아래가 앞줄이에요." : "빈 책상은 접혀서 보이지 않아요.")
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: pad, y: bottom, width: width, height: 20); page.addSubview(hint)
        setContentSize(NSSize(width: width + 2 * pad, height: bottom + 20 + pad))
    }

    @objc private func pickLayout(_ sender: NSButton) { if let layout = sender.identifier?.rawValue { setLayout(layout) } }

    /// For the self-test: the window for a saved classroom, names by id.
    static func preview(_ saved: String, names: [String: String]) -> ClassroomWindow {
        let view = Classroom.parse(saved, left: "", right: "")
        return ClassroomWindow(current: { view }, describe: { names[$0] ?? "" }, choices: { _ in NSMenu() }, setLayout: { _ in })
    }
}

private final class FlippedView: NSView { override var isFlipped: Bool { true } }

/// One desk: a rounded card with who sits there, a menu on click.
private final class DeskTile: NSView {
    var text = "", fill = NSColor.white, edge = NSColor.gray, ink = NSColor.black, bold = false
    var clicked: (DeskTile) -> Void = { _ in }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 6, yRadius: 6)
        fill.setFill(); path.fill()
        edge.setStroke(); path.lineWidth = 1; path.stroke()
        let lines = text.components(separatedBy: "\n"), lineHeight: CGFloat = 18
        let first = bounds.midY - CGFloat(lines.count) * lineHeight / 2
        for (i, line) in lines.enumerated() {
            drawLine(line, font: i == 0 ? (bold ? .boldSystemFont(ofSize: 13) : .systemFont(ofSize: 13)) : .systemFont(ofSize: 11), color: ink,
                     in: NSRect(x: 4, y: first + CGFloat(i) * lineHeight, width: bounds.width - 8, height: lineHeight))
        }
    }
    override func mouseDown(with event: NSEvent) { clicked(self) }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityPerformPress() -> Bool { clicked(self); return true }
}
