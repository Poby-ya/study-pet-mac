import AppKit
import CoreText

/// DuelGame이 그린 320×180칸을 화면 점에 맞는 배율로 보여 줍니다. Windows: DuelCanvas.cs.
final class DuelCanvas: NSView {
    private var game: DuelGame?
    /// 종류(0 누름, 1 움직임, 2 뗌, 3 오른쪽 누름), 칸 x, 칸 y.
    var mouse: (Int, Int, Int) -> Void = { _, _, _ in }
    private var tracking: NSTrackingArea?
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
        setAccessibilityElement(true); setAccessibilityRole(.image); setAccessibilityLabel("대결 화면")
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    /// 레티나 화면에서는 반 칸 배율까지 씁니다: 그래도 그림 한 칸이 화면 점의 정수 배입니다.
    private var zoom: CGFloat {
        let dots = max(1, window?.backingScaleFactor ?? 2), fit = min(bounds.width / CGFloat(DuelGame.W), bounds.height / CGFloat(DuelGame.H))
        return max(1, (fit * dots).rounded(.down) / dots)
    }
    private var origin: NSPoint {
        let k = zoom
        return NSPoint(x: ((bounds.width - CGFloat(DuelGame.W) * k) / 2).rounded(.down), y: ((bounds.height - CGFloat(DuelGame.H) * k) / 2).rounded(.down))
    }

    /// draw가 game.px와 글자 목록을 채운 뒤 부릅니다.
    func show(_ shown: DuelGame) { game = shown; needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.ink.setFill(); bounds.fill()
        if let game { Self.paint(game, at: origin, zoom: zoom) }
    }
    static func paint(_ game: DuelGame, at o: NSPoint, zoom k: CGFloat) {
        let wide = CGFloat(DuelGame.W) * k, high = CGFloat(DuelGame.H) * k
        guard game.px.count >= DuelGame.W * DuelGame.H, let picture = image(game.px, DuelGame.W, DuelGame.H, stride: DuelGame.W) else { return }
        picture.draw(in: NSRect(x: o.x, y: o.y, width: wide, height: high), from: .zero, operation: .copy, fraction: 1, respectFlipped: true,
                     hints: [.interpolation: NSImageInterpolation.none.rawValue])
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        for i in 0..<game.textCount {
            var size = game.textBig[i]
            var (line, width) = words(game.textWhat[i], size, k, game.textColor[i])
            if size == 2 && width > 250 * k { size = 1; (line, width) = words(game.textWhat[i], size, k, game.textColor[i]) }
            let shift = game.textAlign[i] == 1 ? width / 2 : game.textAlign[i] == 2 ? width : 0
            let x = o.x + CGFloat(game.textX[i]) * k - shift
            // textY는 글자의 맨 위: 갈무리의 기준선은 그 아래로 글자 크기만큼입니다.
            context.textPosition = CGPoint(x: (x * 2).rounded() / 2, y: o.y + (CGFloat(game.textY[i]) + cells(size)) * k)
            CTLineDraw(line, context)
        }
        context.restoreGState()
    }
    /// 작은 글 10칸, 굵은 글 12칸, 제목 24칸.
    private static func cells(_ size: Int) -> CGFloat { size == 0 ? 10 : size == 1 ? 12 : 24 }
    private static func words(_ text: String, _ size: Int, _ k: CGFloat, _ color: Int) -> (CTLine, CGFloat) {
        let font = size == 0 ? PixelTheme.smallFont(10 * k) : PixelTheme.font(cells(size) * k)
        let paint = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, paint: Sprites.color(color).cgColor]))
        return (line, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
    }
    private static func image(_ px: [Int], _ w: Int, _ h: Int, stride: Int) -> NSImage? {
        var dots = [UInt32](repeating: 0xff000000, count: w * h)
        for y in 0..<h { for x in 0..<w { dots[y * w + x] = 0xff000000 | UInt32(truncatingIfNeeded: px[y * stride + x] & 0xffffff) } }
        let bytes = dots.withUnsafeBytes { Data($0) }
        let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let provider = CGDataProvider(data: bytes as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let bitmap = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: flags),
                                   provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return nil }
        return NSImage(cgImage: bitmap, size: NSSize(width: CGFloat(w), height: CGFloat(h)))
    }
    /// 종목 그림(48×30칸).
    static func icon(_ which: Int, _ k: CGFloat) -> NSImage {
        let game = DuelGame()
        game.px = [Int](repeating: 0, count: DuelGame.W * DuelGame.H)
        game.icon(which)
        let small = image(game.px, 48, 30, stride: DuelGame.W)
        return NSImage(size: NSSize(width: 48 * k, height: 30 * k), flipped: true) { rect in
            small?.draw(in: rect, from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.none.rawValue])
            return true
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area); tracking = area
    }
    private func send(_ kind: Int, _ event: NSEvent) {
        let at = convert(event.locationInWindow, from: nil), o = origin, k = zoom
        mouse(kind, Int(((at.x - o.x) / k).rounded(.down)), Int(((at.y - o.y) / k).rounded(.down)))
    }
    override func mouseDown(with event: NSEvent) { send(0, event) }
    override func mouseDragged(with event: NSEvent) { send(1, event) }
    override func mouseMoved(with event: NSEvent) { send(1, event) }
    override func mouseUp(with event: NSEvent) { send(2, event) }
    override func rightMouseDown(with event: NSEvent) { send(3, event) }
}
