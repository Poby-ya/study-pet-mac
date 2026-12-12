import AppKit

final class OutfitBarView: NSView {
    var worn: [String] = []
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0xF8F1E3).setFill(); bounds.fill()
        PetText.edge.setStroke()
        let line = NSBezierPath(); line.lineWidth = 1; line.move(to: .zero); line.line(to: NSPoint(x: bounds.width, y: 0)); line.stroke()
        if worn.isEmpty {
            drawLine("아무것도 입지 않은 자연 그대로의 모습이에요", font: PixelTheme.font(), color: Sprites.color(0x8A786A), in: bounds)
            return
        }
        let font = PixelTheme.font()
        let widths = worn.map { ceil(textWidth($0, font)) + 16 }
        let total = widths.reduce(0, +) + CGFloat(max(0, worn.count - 1)) * 6
        var x = max(8, ((bounds.width - total) / 2).rounded())
        let y = (bounds.height - 24) / 2
        for (i, w) in widths.enumerated() {
            if x + w > bounds.width - 6 { break }
            let pill = NSRect(x: x, y: y, width: w, height: 24)
            PixelTheme.frame(pill, fill: .white)
            drawLine(worn[i], font: font, color: PetWindow.ink, in: pill)
            x += w + 6
        }
    }
}

/// A friend's pet up close (their desk's menu ▸ 펫 크게 보기): interactive stage + worn outfit pills.
final class AnimalViewWindow: NSWindow {
    let stage = AnimalStage()
    init(owner: String, _ a: Animal) {
        let name = a.name.isEmpty ? a.fullTitle : a.name
        super.init(contentRect: NSRect(x: 0, y: 0, width: 440, height: 420), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(owner)네 \(name) · 공부 친구"; isReleasedWhenClosed = false; dressPixel(); level = .floating
        let root = PixelPage(frame: NSRect(x: 0, y: 0, width: 440, height: 420)); contentView = root
        stage.frame = NSRect(x: 0, y: 0, width: 440, height: 380)
        stage.animal = a; stage.caption = "\(owner)네 \(name)"; stage.corner = a.name.isEmpty ? "" : a.fullTitle; stage.bowlOut = a.bowl != 0
        root.addSubview(stage)
        let bar = OutfitBarView(frame: NSRect(x: 0, y: 380, width: 440, height: 40))
        bar.worn = Animal.roomSlots.filter { a.wear($0) != 0 }.compactMap { AnimalArt.item($0, a.wear($0))?.title }
        root.addSubview(bar)
        center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
}
