import AppKit
import CoreText

enum PixelTheme {
    private static func register(_ resource: String) -> String? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let descriptor = descriptors.first else { return nil }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return CTFontDescriptorCopyAttribute(descriptor,kCTFontNameAttribute) as? String
    }
    private static let family = register("pixel-font")
    private static let smallFamily = register("pixel-font-small")
    static func smallFont(_ size: CGFloat = 11) -> NSFont {
        smallFamily.flatMap { NSFont(name:$0,size:size) } ?? font(size)
    }
    static func font(_ size: CGFloat = 12) -> NSFont {
        family.flatMap { NSFont(name:$0,size:size) } ?? NSFont.systemFont(ofSize:size,weight:.medium)
    }
    static func showMenu(_ menu: NSMenu, at point: NSPoint = NSEvent.mouseLocation) {
        PixelPopup.show(menu,at:point)
    }
    static func showMenu(_ menu: NSMenu, below view: NSView) {
        guard let window = view.window else { return }
        let bottom = view.isFlipped ? view.bounds.maxY : view.bounds.minY
        showMenu(menu,at:window.convertPoint(toScreen:view.convert(NSPoint(x:0,y:bottom),to:nil)))
    }
    static func card(_ bounds: NSRect, picked: Bool, trying: Bool, hovered: Bool = false) {
        let face = trying ? 0xFFE9F0 : picked ? 0xFFE6A0 : hovered ? 0xFFFFFF : 0xFFF9EC
        func fill(_ rect: NSRect, _ color: Int) {
            Sprites.color(color).setFill()
            rect.insetBy(dx:2,dy:0).fill(); rect.insetBy(dx:0,dy:2).fill()
        }
        fill(bounds,0x4A3426)
        let inner = NSRect(x:2,y:2,width:bounds.width-4,height:bounds.height-6)
        fill(inner,face)
        if trying {
            let path=NSBezierPath(rect:inner.insetBy(dx:2,dy:2))
            path.setLineDash([3,2],count:2,phase:0); path.lineWidth=1.5
            Sprites.color(0xD65C7E).setStroke(); path.stroke()
        }
    }
    static func petCard(_ bounds: NSRect, picked: Bool, trying: Bool, hovered: Bool) {
        let face = trying ? 0xFFE9F0 : picked ? 0xFFE8A6 : hovered ? 0xFFFFFF : 0xFFF9EC
        raised(bounds, face:face, lip:2, flipped:true)
        if trying {
            let outline = NSBezierPath(rect:NSRect(x:3,y:3,width:bounds.width-6,height:bounds.height-8))
            outline.setLineDash([4,3],count:2,phase:0)
            outline.lineWidth = 2
            Sprites.color(0xE8578A).setStroke()
            outline.stroke()
        }
    }
    static func raised(_ rect: NSRect, face: Int, lip: CGFloat, flipped: Bool, sunk: Bool = false) {
        let step: CGFloat = 2
        let ink = Sprites.color(0x4A3426)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        if !flipped {
            let flip = NSAffineTransform()
            flip.translateX(by:0,yBy:rect.minY + rect.maxY)
            flip.scaleX(by:1,yBy:-1)
            flip.concat()
        }
        func notch(_ box: NSRect) {
            box.insetBy(dx:step,dy:0).fill()
            box.insetBy(dx:0,dy:step).fill()
        }
        ink.setFill()
        let shell = NSRect(x:rect.minX,y:rect.minY+(sunk ? lip : 0),width:rect.width,height:rect.height-lip)
        if !sunk { notch(shell.offsetBy(dx:0,dy:lip)) }
        notch(shell)
        let inner = shell.insetBy(dx:step,dy:step)
        let paint = Sprites.color(face)
        paint.setFill(); inner.fill()
        (paint.blended(withFraction:0.6,of:.white) ?? paint).setFill()
        NSRect(x:inner.minX,y:inner.minY,width:inner.width-step,height:step).fill()
        NSRect(x:inner.minX,y:inner.minY,width:step,height:inner.height-step).fill()
        (paint.blended(withFraction:0.12,of:ink) ?? paint).setFill()
        NSRect(x:inner.minX+step,y:inner.maxY-step,width:inner.width-step,height:step).fill()
        NSRect(x:inner.maxX-step,y:inner.minY+step,width:step,height:inner.height-step).fill()
    }
    static func button(_ rect: NSRect, active: Bool, pressed: Bool, enabled: Bool) {
        let face = enabled ? active ? 0xFFCB4C : 0xFFF9EC : 0xE3D8C2
        let box = rect.insetBy(dx:1,dy:1)
        Sprites.color(0x4A3426).setFill()
        NSRect(x:box.minX+2,y:box.minY,width:max(0,box.width-4),height:box.height).fill()
        NSRect(x:box.minX,y:box.minY+2,width:box.width,height:max(0,box.height-4)).fill()
        Sprites.color(face).setFill(); box.insetBy(dx:2,dy:2).fill()
        Sprites.color(pressed ? 0xD29C66 : 0xFFFFFF).setFill()
        NSRect(x:box.minX+2,y:box.minY+2,width:box.width-4,height:2).fill()
        Sprites.color(0xD29C66).setFill()
        NSRect(x:box.minX+2,y:box.maxY-4,width:box.width-4,height:2).fill()
    }
}

/// Draws the same cream rows, ink border and warm selection as the Windows context menu.
/// The items and actions come from the same AppKit menu that drives the native status bar.
private final class PixelPopup {
    private struct Level {
        let panel: NSPanel
        let rows: [PixelMenuRow]
        var selection: Int?
    }
    private static var active: PixelPopup?
    private var levels: [Level] = []
    private var local: Any?, outside: Any?
    private var resign: NSObjectProtocol?

    static func show(_ menu: NSMenu, at point: NSPoint) {
        active?.dismiss()
        let popup = PixelPopup()
        active = popup
        guard popup.open(menu,at:point) else { popup.dismiss(); return }
        popup.watchEvents()
    }

    private func open(_ menu: NSMenu, at point: NSPoint, leftOf: CGFloat? = nil) -> Bool {
        menu.delegate?.menuNeedsUpdate?(menu)
        let items = menu.items.filter { !$0.isHidden }
        guard !items.isEmpty, let screen = NSScreen.screens.first(where:{$0.frame.contains(point)}) ?? NSScreen.main else { return false }
        let available = screen.visibleFrame
        let rows = items.map { PixelMenuRow($0) }
        let width = min(available.width, max(156, rows.map(\.requiredWidth).max() ?? 0))
        let height = rows.reduce(CGFloat(0)) { $0 + $1.rowHeight } + 4
        let visibleHeight = min(height, available.height)
        let preferredX = point.x + width > available.maxX ? (leftOf ?? point.x) - width : point.x
        let x = max(available.minX,min(preferredX,available.maxX-width))
        let y = max(available.minY,min(point.y-visibleHeight,available.maxY-visibleHeight))
        let frame = NSRect(x:x,y:y,width:width,height:visibleHeight)
        let panel = NSPanel(contentRect:frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isReleasedWhenClosed = false; panel.level = .popUpMenu; panel.hasShadow = true
        panel.backgroundColor = Sprites.color(0x4A3426)
        let scroll = NSScrollView(frame:NSRect(x:1,y:1,width:width-2,height:visibleHeight-2))
        scroll.drawsBackground = true; scroll.backgroundColor = Sprites.color(0xFFF9EC)
        scroll.hasVerticalScroller = height > visibleHeight
        let document = FlippedView(frame:NSRect(x:0,y:0,width:scroll.contentSize.width,height:height-2))
        scroll.documentView = document
        let depth = levels.count
        var top: CGFloat = 1
        for (index,row) in rows.enumerated() {
            row.frame = NSRect(x:0,y:top,width:document.bounds.width,height:row.rowHeight)
            top += row.rowHeight
            row.hover = { [weak self] in self?.select(depth,index,expand:true) }
            row.choose = { [weak self] in self?.choose(depth,index) }
            document.addSubview(row)
        }
        panel.contentView?.addSubview(scroll)
        panel.orderFrontRegardless()
        levels.append(Level(panel:panel,rows:rows,selection:nil))
        return true
    }

    private func close(after depth: Int) {
        while levels.count > depth+1 { levels.removeLast().panel.orderOut(nil) }
    }
    private func select(_ depth: Int, _ index: Int, expand: Bool) {
        guard levels.indices.contains(depth), levels[depth].rows.indices.contains(index) else { return }
        let row = levels[depth].rows[index]
        guard row.selectable else { return }
        if levels[depth].selection != index {
            close(after:depth)
            if let previous = levels[depth].selection { levels[depth].rows[previous].highlighted = false }
            row.highlighted = true; levels[depth].selection = index
        }
        if expand && levels.count == depth+1, let child = row.item.submenu, let parent = row.window {
            let top = parent.convertPoint(toScreen:row.convert(NSPoint(x:row.bounds.maxX,y:0),to:nil))
            _ = open(child,at:top,leftOf:parent.frame.minX)
        }
    }
    private func choose(_ depth: Int, _ index: Int) {
        let row = levels[depth].rows[index]
        guard row.selectable else { return }
        if row.item.submenu != nil { select(depth,index,expand:true); return }
        let item = row.item
        dismiss()
        if let action = item.action { NSApp.sendAction(action,to:item.target,from:item) }
    }
    private func watchEvents() {
        local = NSEvent.addLocalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.otherMouseDown,.keyDown]) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown { return self.key(event) ? nil : event }
            if !levels.contains(where:{$0.panel === event.window}) { dismiss() }
            return event
        }
        outside = NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.otherMouseDown]) { [weak self] _ in self?.dismiss() }
        resign = NotificationCenter.default.addObserver(forName:NSApplication.didResignActiveNotification,object:NSApp,queue:.main) { [weak self] _ in self?.dismiss() }
    }
    private func key(_ event: NSEvent) -> Bool {
        guard let level = levels.last else { return false }
        let depth = levels.count-1
        switch event.keyCode {
        case 53: dismiss() // Escape
        case 123: if depth > 0 { close(after:depth-1) } else { dismiss() } // left
        case 124, 36, 76, 49: // right, Return, keypad Enter, Space
            if let index = level.selection {
                if event.keyCode == 124 { select(depth,index,expand:true) }
                else { choose(depth,index) }
            }
        case 125, 126: // down, up
            let choices = level.rows.indices.filter { level.rows[$0].selectable }
            if !choices.isEmpty {
                let down = event.keyCode == 125
                let current = choices.firstIndex(of:level.selection ?? -1) ?? (down ? -1 : 0)
                let index = choices[(current + (down ? 1 : -1) + choices.count) % choices.count]
                select(depth,index,expand:false)
                level.rows[index].scrollToVisible(level.rows[index].bounds)
            }
        default: return false
        }
        return true
    }
    private func dismiss() {
        close(after:-1)
        if let local { NSEvent.removeMonitor(local) }; local = nil
        if let outside { NSEvent.removeMonitor(outside) }; outside = nil
        if let resign { NotificationCenter.default.removeObserver(resign) }; resign = nil
        if Self.active === self { Self.active = nil }
    }
}

private final class PixelMenuRow: NSView {
    let item: NSMenuItem
    var highlighted = false { didSet { needsDisplay = true } }
    var hover: () -> Void = {}, choose: () -> Void = {}
    private var tracking: NSTrackingArea?
    override var isFlipped: Bool { true }
    var selectable: Bool { !item.isSeparatorItem && item.isEnabled && (item.action != nil || item.submenu != nil) }
    var rowHeight: CGFloat { item.isSeparatorItem ? 8 : 26 }
    private var tail: String {
        if item.submenu != nil { return "▸" }
        guard !item.keyEquivalent.isEmpty else { return "" }
        let flags: [(NSEvent.ModifierFlags,String)] = [(.control,"⌃"),(.option,"⌥"),(.shift,"⇧"),(.command,"⌘")]
        return flags.filter { item.keyEquivalentModifierMask.contains($0.0) }.map { $0.1 }.joined() + item.keyEquivalent.uppercased()
    }
    var requiredWidth: CGFloat { ceil(textWidth(item.title,PixelTheme.smallFont(13))) + ceil(textWidth(tail,.systemFont(ofSize:12))) + 57 }
    init(_ item: NSMenuItem) {
        self.item = item
        super.init(frame:.zero)
        setAccessibilityElement(!item.isSeparatorItem); setAccessibilityRole(.menuItem)
        setAccessibilityLabel(item.title); setAccessibilityEnabled(selectable)
    }
    required init?(coder:NSCoder) { fatalError("not used") }
    override func accessibilityPerformPress() -> Bool { guard selectable else { return false }; choose(); return true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect:.zero,options:[.mouseEnteredAndExited,.activeAlways,.inVisibleRect],owner:self,userInfo:nil)
        addTrackingArea(area); tracking = area
    }
    override func mouseEntered(with event:NSEvent) { hover() }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func mouseDown(with event:NSEvent) { }
    override func mouseUp(with event:NSEvent) { choose() }
    override func draw(_ dirtyRect:NSRect) {
        let ink = Sprites.color(0x4A3426), muted = Sprites.color(0xA39581)
        Sprites.color(0xFFF9EC).setFill(); bounds.fill()
        Sprites.color(0xFBF2DF).setFill(); NSRect(x:0,y:0,width:24,height:bounds.height).fill()
        if item.isSeparatorItem {
            muted.setFill(); NSRect(x:29,y:3,width:max(0,bounds.width-35),height:1).fill(); return
        }
        if highlighted {
            ink.setFill(); bounds.insetBy(dx:1,dy:0).fill()
            Sprites.color(0xFFE6A0).setFill(); bounds.insetBy(dx:2,dy:1).fill()
        }
        let paint = selectable ? ink : muted
        let tailWidth = ceil(textWidth(tail,.systemFont(ofSize:12))) + 10
        let style = NSMutableParagraphStyle(); style.lineBreakMode = .byTruncatingTail
        let font = PixelTheme.smallFont(13)
        (item.title as NSString).draw(in:NSRect(x:31,y:5,width:max(0,bounds.width-36-tailWidth),height:20),
            withAttributes:[.font:font,.foregroundColor:paint,.paragraphStyle:style])
        if item.state != .off { drawLine(item.state == .mixed ? "–" : "✓",font:.systemFont(ofSize:13),color:paint,in:NSRect(x:0,y:0,width:24,height:26)) }
        drawLine(tail,font:.systemFont(ofSize:12),color:paint,in:NSRect(x:bounds.width-tailWidth,y:0,width:tailWidth-5,height:26),align:.right)
    }
}

final class PixelWoodBar: NSView {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        Sprites.color(0xB07A4A).setFill(); bounds.fill()
        Sprites.color(0xD29C66).setFill(); NSRect(x:0,y:0,width:bounds.width,height:2).fill()
        Sprites.color(0x7A4E36).setFill(); NSRect(x:0,y:bounds.height-2,width:bounds.width,height:2).fill()
        Sprites.color(0x9E6238).setFill()
        for (row,y) in stride(from:CGFloat(6),to:bounds.height-3,by:8).enumerated() {
            for x in stride(from:CGFloat((row%2)*18),to:bounds.width,by:38) {
                NSRect(x:x,y:y,width:13,height:1).fill()
            }
        }
    }
}

class PixelButton: NSButton {
    var pixelFace = true
    var raisedLip: CGFloat?
    var raisedFace = 0xFFF6E2
    override var intrinsicContentSize: NSSize {
        guard pixelFace else { return super.intrinsicContentSize }
        let width = ceil((title as NSString).size(withAttributes:[.font:PixelTheme.font()]).width) + 18
        return NSSize(width:max(width,super.intrinsicContentSize.width),height:max(26,super.intrinsicContentSize.height))
    }
    override func sizeToFit() {
        super.sizeToFit()
        if pixelFace { setFrameSize(intrinsicContentSize) }
    }
    override func draw(_ dirtyRect: NSRect) {
        guard pixelFace && image == nil else { super.draw(dirtyRect); return }
        let pressed = cell?.isHighlighted == true
        let active = state == .on || keyEquivalent == "\r"
        if let lip = raisedLip {
            let face = isEnabled ? active ? 0xFFCB4C : raisedFace : 0xE3D8C2
            PixelTheme.raised(bounds,face:face,lip:lip,flipped:isFlipped,sunk:pressed || !isEnabled)
        } else { PixelTheme.button(bounds,active:active,pressed:pressed,enabled:isEnabled) }
        let p = NSMutableParagraphStyle(); p.alignment = .center; p.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key:Any] = [.font:PixelTheme.font(), .foregroundColor:Sprites.color(isEnabled ? 0x4A3426 : 0xA39581), .paragraphStyle:p]
        let text = title as NSString, h = text.size(withAttributes:attrs).height
        let nudge = raisedLip.map { (pressed || !isEnabled ? $0 : -$0) / 2 * (isFlipped ? 1 : -1) } ?? (pressed ? 1 : 0)
        text.draw(in:NSRect(x:4,y:floor((bounds.height-h)/2)+nudge,width:bounds.width-8,height:h+1),withAttributes:attrs)
        if window?.firstResponder === self { NSColor.keyboardFocusIndicatorColor.setStroke(); NSBezierPath(rect:bounds.insetBy(dx:4,dy:4)).stroke() }
    }
}
