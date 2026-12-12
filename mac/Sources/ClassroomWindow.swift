import AppKit

/// 교실 배치 (2026-12-06): pick 3×1, 5×1 or 3×2, then click a desk to choose who sits there (me too).
/// The desks are laid out as the classroom shows them, the back row on top; mine is blue, as my bubble is.
/// Windows: ClassroomWindow.cs.
final class ClassroomWindow: NSWindow {
    private let current: () -> (layout: String, cells: [String])
    private let describe: (String) -> String // a friend's id → "이름\n상태"; "" when they're not in the room
    private let choices: (Int) -> NSMenu     // who can sit at a desk
    private let setLayout: (String) -> Void
    private let lookOf: (String) -> Look?    // a seat's id (Classroom.me for me) → how they look, for the little desk
    private let page = PixelPage()

    init(current: @escaping () -> (layout: String, cells: [String]), describe: @escaping (String) -> String,
         choices: @escaping (Int) -> NSMenu, setLayout: @escaping (String) -> Void, lookOf: @escaping (String) -> Look? = { _ in nil }) {
        self.current = current; self.describe = describe; self.choices = choices; self.setLayout = setLayout; self.lookOf = lookOf
        super.init(contentRect: NSRect(x: 0, y: 0, width: 380, height: 260), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "교실 배치 · 공부 친구"; isReleasedWhenClosed = false; dressPixel()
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
        let pad: CGFloat = 18, cell = NSSize(width: 116, height: 112), gap: CGFloat = 8
        let intro = PixelTheme.label("배치를 고르고, 칸을 눌러 앉을 친구를 정해요.")
        let width = max(CGFloat(columns) * (cell.width + gap) - gap, intro.frame.width)
        intro.setFrameOrigin(NSPoint(x: pad, y: pad)); page.addSubview(intro)
        var x = pad
        for choice in Classroom.layouts {
            let button = ClosureButton(choice.replacingOccurrences(of: "x", with: " × ")) { [weak self] in self?.setLayout(choice) }
            button.keyEquivalent = choice == layout ? "\r" : "" // the one in use shows as the window's default
            button.setAccessibilityLabel(choice.replacingOccurrences(of: "x", with: " 곱하기 ") + " 배치")
            button.frame = NSRect(x: x, y: pad + 28, width: max(76, button.frame.width), height: 32)
            page.addSubview(button); x += button.frame.width + 8
        }
        let top = pad + 74
        for (i, id) in cells.enumerated() {
            let me = id == Classroom.me, who = me ? "" : describe(id)
            let desk = ClosureButton(me ? "나" : who.isEmpty ? "빈자리" : who, kind: me ? .mine : .normal) {}
            desk.runFromButton { [weak self] sender in
                guard let self else { return }
                PixelTheme.showMenu(self.choices(i), below: sender)
            }
            desk.picture = Self.deskPicture(me || !who.isEmpty ? lookOf(id) ?? Look(girl: i % 2 == 0, 0, 0, 0, 0, 0, 0) : nil)
            desk.frame = NSRect(x: pad + CGFloat(i % columns) * (cell.width + gap), y: top + CGFloat(i / columns) * (cell.height + gap), width: cell.width, height: cell.height)
            desk.toolTip = who.isEmpty ? nil : who
            desk.setAccessibilityLabel("\(rows > 1 ? (i / columns == 0 ? "뒷줄 " : "앞줄 ") : "")\(i % columns + 1)번 자리, \(desk.title.replacingOccurrences(of: "\n", with: " "))")
            page.addSubview(desk)
        }
        let bottom = top + CGFloat(rows) * (cell.height + gap) + 4
        let hint = PixelTheme.label(rows > 1 ? "위가 뒷줄, 아래가 앞줄이에요." : "빈 책상은 접혀서 보이지 않아요.", color: PixelTheme.quiet)
        hint.setFrameOrigin(NSPoint(x: pad, y: bottom)); page.addSubview(hint)
        setContentSize(NSSize(width: width + 2 * pad, height: bottom + hint.frame.height + pad))
    }

    /// A little desk for a seat: the sitter writing, or the empty desk with no one at it.
    private static func deskPicture(_ look: Look?) -> NSImage {
        NSImage(size: NSSize(width: 60, height: 41), flipped: true) { _ in
            Sprites.draw(look == nil ? .empty : .writeA, look ?? Look(girl: false, 0, 0, 0, 0, 0, 0), left: 0, top: 0, scale: 1)
            return true
        }
    }

    /// For the self-test: the window for a saved classroom, names by id.
    static func preview(_ saved: String, names: [String: String]) -> ClassroomWindow {
        let view = Classroom.parse(saved, left: "", right: "")
        return ClassroomWindow(current: { view }, describe: { names[$0] ?? "" }, choices: { _ in NSMenu() }, setLayout: { _ in })
    }
}
