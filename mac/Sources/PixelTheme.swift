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
    static func appMenu(_ source: NSMenu) -> NSMenu {
        // Build a fresh menu for the app's canvas. The status bar keeps its system font.
        source.delegate?.menuNeedsUpdate?(source)
        let menu = NSMenu(title: source.title)
        menu.font = font(13); menu.autoenablesItems = source.autoenablesItems
        for original in source.items {
            if original.isSeparatorItem { menu.addItem(.separator()); continue }
            guard let item = original.copy() as? NSMenuItem else { continue }
            if let child = original.submenu { item.submenu = appMenu(child) }
            menu.addItem(item)
        }
        return menu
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

class PixelButton: NSButton {
    var pixelFace = true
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
        PixelTheme.button(bounds,active: state == .on || keyEquivalent == "\r",pressed:pressed,enabled:isEnabled)
        let p = NSMutableParagraphStyle(); p.alignment = .center; p.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key:Any] = [.font:PixelTheme.font(), .foregroundColor:Sprites.color(isEnabled ? 0x4A3426 : 0xA39581), .paragraphStyle:p]
        let text = title as NSString, h = text.size(withAttributes:attrs).height
        text.draw(in:NSRect(x:4,y:floor((bounds.height-h)/2)+(pressed ? 1 : 0),width:bounds.width-8,height:h+1),withAttributes:attrs)
        if window?.firstResponder === self { NSColor.keyboardFocusIndicatorColor.setStroke(); NSBezierPath(rect:bounds.insetBy(dx:4,dy:4)).stroke() }
    }
}
