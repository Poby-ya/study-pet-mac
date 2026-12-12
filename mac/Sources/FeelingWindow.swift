import AppKit

/// "지금 기분이 어때요?": one big card per feeling, my own character making that face on it. Asked after a subject is
/// picked (user, 2026-12-12); 건너뛰기, Esc and the close button all start without one. Windows: FeelingWindow.
final class FeelingWindow: NSWindow, NSWindowDelegate {
    private(set) var picked = 0
    private static var open: FeelingWindow?
    /// The self-test answers here instead of a window on someone's screen.
    static var instead: (() -> Int)?
    private static let card = NSSize(width: 150, height: 116)

    /// The feeling picked, or 0.
    static func ask(_ look: Look, subject: String) -> Int {
        if let instead { return instead() }
        if let open { open.makeKeyAndOrderFront(nil); return Feelings.current } // asked already
        let window = FeelingWindow(look, subject: subject)
        open = window; defer { open = nil }
        NSApp.activate(ignoringOtherApps: true)
        NSApp.runModal(for: window); window.orderOut(nil)
        return window.picked
    }

    init(_ look: Look, subject: String) {
        let pad: CGFloat = 14, gap: CGFloat = 8, columns = 4, rows = (Feelings.all.count + columns - 1) / columns
        let width = pad * 2 + CGFloat(columns) * Self.card.width + CGFloat(columns - 1) * gap
        let top = pad + 76, foot = top + CGFloat(rows) * (Self.card.height + gap) + 4, height = foot + 32 + pad
        super.init(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "오늘의 감정"; isReleasedWhenClosed = false; delegate = self; dressPixel(); level = .modalPanel
        let page = PixelPage(frame: NSRect(x: 0, y: 0, width: width, height: height)); contentView = page
        let head = PixelBoard("지금 기분이 어때요 ?", width: width - pad * 2, note: subject); head.setFrameOrigin(NSPoint(x: pad, y: pad)); page.addSubview(head)
        for (i, feeling) in Feelings.all.enumerated() {
            let card = FeelingCard(look, feeling) { [weak self] in self?.picked = feeling.id; NSApp.stopModal() }
            card.frame = NSRect(origin: NSPoint(x: pad + CGFloat(i % columns) * (Self.card.width + gap), y: top + CGFloat(i / columns) * (Self.card.height + gap)), size: Self.card)
            page.addSubview(card)
        }
        let hint = PixelTheme.label("표정은 친구들에게도 보이고, 혼잣말은 내 화면에만 나와요."); hint.setFrameOrigin(NSPoint(x: pad, y: foot + 8)); page.addSubview(hint)
        let skip = ClosureButton("건너뛰기") { NSApp.stopModal() }; skip.setFrameOrigin(NSPoint(x: width - pad - skip.frame.width, y: foot)); page.addSubview(skip)
        center()
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    override func cancelOperation(_ sender: Any?) { NSApp.stopModal() }
}

final class FeelingCard: NSButton {
    private var look = Look.parse("", girl: false), feeling = Feelings.all[0], run: () -> Void = {}
    private var hovered = false, tracking: NSTrackingArea?
    convenience init(_ look: Look, _ feeling: Feeling, _ run: @escaping () -> Void) {
        self.init(title: feeling.title, target: nil, action: nil)
        self.look = look; self.feeling = feeling; self.run = run; target = self; action = #selector(clicked)
    }
    @objc private func clicked() { run() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.petCard(bounds, picked: window?.firstResponder === self, trying: false, hovered: hovered)
        let scale: CGFloat = 3, big: CGFloat = 4, gap: CGFloat = 8, name: CGFloat = 26
        let area = NSRect(x: 6, y: 8, width: bounds.width - 12, height: bounds.height - name - 18)
        // Face and picture side by side in the middle, both measured by what is drawn: hair, hats and pictures differ in size.
        let face = Sprites.feelingFace(look, feeling), head = Sprites.extent(face), icon = feeling.icon
        let headWide = CGFloat(head.width) * scale, headHigh = CGFloat(head.height) * scale, iconWide = CGFloat(icon[0].count) * big, iconHigh = CGFloat(icon.count) * big
        let left = (area.minX + (area.width - headWide - gap - iconWide) / 2).rounded(.down)
        let top = (area.minY + min(area.height - headHigh, (area.height - headHigh) / 2)).rounded(.down) // a tall hat loses its tip, not the chin
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: area).addClip()
        Sprites.draw(layers: face, look, left: left - CGFloat(head.x) * scale, top: top - CGFloat(head.y) * scale, scale: scale)
        Sprites.drawPlain([Sprites.Layer(icon, 0, 0)], left: left + headWide + gap, top: (area.minY + (area.height - iconHigh) / 2).rounded(.down), scale: big)
        NSGraphicsContext.restoreGraphicsState()
        drawLine(feeling.title, font: PixelTheme.font(), color: PetWindow.ink, in: NSRect(x: 0, y: bounds.height - name - 4, width: bounds.width, height: name))
    }
}
