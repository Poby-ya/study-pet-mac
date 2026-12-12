import AppKit
import UniformTypeIdentifiers

private final class PhotoPreview: NSImageView {
    var pick: (Int) -> Void = { _ in }
    override var isFlipped: Bool { true }
    override func resetCursorRects() {
        for i in 0..<4 { addCursorRect(NSRect(x:13.5,y:13.5+118.5*CGFloat(i),width:189,height:108),cursor:.pointingHand) }
    }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from:nil)
        if let row = PhotoBooth.cutAt(p.x*4,p.y*4) { pick(row) }
    }
}

final class PhotoBooth: NSWindow {
    private var selections = [[0,1,4,2],[8,9,10,11]], borders = [0,0], mode = 0
    private var modes = [ClosureButton]()
    private let extra: Int
    private var scale: CGFloat { CGFloat(min(16,432/(26+extra))) }
    var poses: [Int] { selections[mode] }
    var frameIndex: Int { borders[mode] == 2 ? 2 : borders[mode] + mode*3 }
    struct Detail: Decodable { let art: String, x: Int, y: Int }
    struct Actor: Decodable {
        let eyes: String, mouth: String, arms: [[Int]], tilt: Int, offset: Int, details: [Detail]
    }
    private struct Pose: Decodable { let name: String, gap: CGFloat, actors: [Actor] }
    private struct Catalog: Decodable { let poses: [Pose], choices: [[Int]] }
    private static let book: Catalog = {
        let data = try! JSONSerialization.data(withJSONObject:Customization.root["booth"]!)
        return try! JSONDecoder().decode(Catalog.self,from:data)
    }()
    private static var choices: [[Int]] { book.choices }
    private var picker: PixelPage?
    private static let colors: [(paper:Int,ink:Int,sky:Int,light:Int)] = [
        (0xFFDF8B,0x553B30,0xA7C9E8,0xE6F3FF), (0xA8DECE,0x234F52,0xBAB9E0,0xEFEAFE), (0x263451,0xFFF3CD,0xCFB99D,0xF9EAD3),
        (0xFFCADA,0x7A3E56,0xB6C5E2,0xF1EBFF), (0xCEBFFD,0x473565,0xE7B4BE,0xFFF2DE)]
    private let people: [CloseUpPerson], pets: [Animal]
    private let preview = PhotoPreview(frame:NSRect(x:16,y:16,width:216,height:540))
    private var poseButtons = [ClosureButton]()
    private(set) var printImage: NSBitmapImageRep?
    static func cutAt(_ x: CGFloat, _ y: CGFloat) -> Int? {
        guard (54..<810).contains(x), (54..<1950).contains(y), (y-54).truncatingRemainder(dividingBy:474) < 432 else { return nil }
        return Int((y-54)/474)
    }
    init(_ people: [CloseUpPerson]) {
        self.people = people; pets = people.flatMap(\.pets).map { $0.atDesk.with("bed",0) }
        extra = max(0,people.map { -Sprites.extent(Sprites.portrait($0.look,Self.book.poses[0].actors[0])).y }.max() ?? 0)
        let rect = NSRect(x:0,y:0,width:442,height:572)
        super.init(contentRect:rect,styleMask:[.titled,.closable],backing:.buffered,defer:false)
        title = "인생네컷 · 공부 친구"; isReleasedWhenClosed = false; dressPixel()
        let page = PixelPage(frame:rect); contentView = page
        preview.imageScaling = .scaleAxesIndependently
        preview.pick = { [weak self] i in self?.changePose(i) }
        page.addSubview(preview)
        func place(_ view: NSView, _ y: CGFloat, _ height: CGFloat = 39) {
            view.frame = NSRect(x:248,y:16+y,width:178,height:height); page.addSubview(view)
        }
        let heading = NSTextField(labelWithString:"포즈 고르기"), hint = NSTextField(labelWithString:"이름을 눌러 골라요")
        for label in [heading,hint] { label.alignment = .center; label.textColor = PixelTheme.ink }
        heading.font = PixelTheme.font(18); hint.font = PixelTheme.smallFont()
        for (index,title) in ["친구 모드","커플 모드"].enumerated() {
            let button = ClosureButton(title,kind:.tab) { [weak self] in self?.selectMode(index) }
            button.frame = NSRect(x:248+92*index,y:16,width:86,height:44)
            page.addSubview(button); modes.append(button)
        }
        place(heading,78,30); place(hint,114,24)
        for row in 0..<4 {
            let button = ClosureButton("") { [weak self] in self?.openPicker(row) }
            place(button,146+CGFloat(row)*44); poseButtons.append(button)
        }
        place(ClosureButton("다시 찍기") { [weak self] in
            guard let self else { return }
            self.selections[self.mode] = Array(Self.choices[self.mode].shuffled().prefix(4)); self.refreshPrint()
        },408)
        place(ClosureButton("프레임 바꾸기") { [weak self] in
            self?.nextFrame()
        },452)
        place(ClosureButton("사진 저장",kind:.primary) { [weak self] in self?.savePrint() },496,44)
        refreshPrint(); center()
    }
    func selectMode(_ index: Int) { mode = index; refreshPrint() }
    func nextFrame() { borders[mode] = (borders[mode]+1)%3; refreshPrint() }
    func changePose(_ i: Int) {
        let choices = Self.choices[mode], current = choices.firstIndex(of:poses[i])!
        selections[mode][i] = choices[(current+1)%choices.count]; refreshPrint()
    }
    @discardableResult func openPicker(_ row: Int) -> [ClosureButton] {
        guard let page = contentView else { return [] }
        let choices = Self.choices[mode], columns = mode == 0 ? 4 : 2
        let grid = PixelPage(frame:page.bounds)
        picker = grid; page.addSubview(grid)
        let heading = PixelTheme.label("\(row+1)번째 컷 · 포즈 \(choices.count)개")
        heading.frame = NSRect(x:16,y:20,width:290,height:24); grid.addSubview(heading)
        let back = ClosureButton("돌아가기") { [weak self] in self?.hidePicker() }
        back.frame = NSRect(x:342,y:8,width:92,height:38); grid.addSubview(back)
        let width = 434/columns, height = 518/(choices.count/columns)
        var buttons = [ClosureButton]()
        for (i,pose) in choices.enumerated() {
            let tile = ClosureButton(Self.book.poses[pose].name,kind:pose == poses[row] ? .primary : .normal) { [weak self] in
                guard let self else { return }
                self.selections[self.mode][row] = pose; self.hidePicker(); self.refreshPrint()
            }
            tile.frame = NSRect(x:8+i%columns*width,y:54+i/columns*height,width:width-8,height:height-6)
            tile.picture = thumbnail(pose,CGFloat(height-39)); grid.addSubview(tile); buttons.append(tile)
        }
        return buttons
    }
    private func hidePicker() { picker?.removeFromSuperview(); picker = nil }
    private func thumbnail(_ pose: Int, _ h: CGFloat) -> NSImage? {
        let cg = CGContext(data:nil,width:189,height:108,bitsPerComponent:8,bytesPerRow:0,
                           space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        cg.translateBy(x:0,y:108); cg.scaleBy(x:0.25,y:-0.25); cg.translateBy(x:-54,y:0)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:cg,flipped:true)
        shot(cg,pose,0)
        NSGraphicsContext.restoreGraphicsState()
        guard let image = cg.makeImage() else { return nil }
        return NSImage(cgImage:image,size:NSSize(width:h*7/4,height:h))
    }
    private func portrait(_ cg: CGContext, _ pose: Int, _ who: Int) {
        let look = people[who].look, pair = Self.book.poses[pose], actor = pair.actors[who]
        let layers = Sprites.portrait(look,actor)
        cg.saveGState()
        cg.translateBy(x:432 + (who == 1 ? pair.gap : -pair.gap)*scale,y:CGFloat(12+actor.offset+extra)*scale)
        cg.rotate(by:CGFloat(actor.tilt) * .pi / 180)
        Sprites.draw(layers:layers,look,left:-16*scale,top:-10*scale,scale:scale)
        let details = actor.details.map { Sprites.Layer(Sprites.art($0.art),$0.x,$0.y) }
        Sprites.draw(layers:details,look,left:-16*scale,top:-10*scale,scale:scale/2)
        cg.restoreGState()
    }
    private func shot(_ cg: CGContext, _ pose: Int, _ top: CGFloat) {
        let c = Self.colors[frameIndex], frame = NSRect(x:54,y:0,width:756,height:432)
        cg.saveGState(); cg.translateBy(x:0,y:top)
        NSColor.white.setFill(); frame.insetBy(dx:-7,dy:-7).fill(); cg.clip(to:frame)
        NSGradient(starting:Sprites.color(c.sky),ending:Sprites.color(c.light))?.draw(in:frame,angle:90)
        portrait(cg,pose,0); portrait(cg,pose,1)
        if pose == 11 { Sprites.drawHeart(left:369,top:CGFloat(21+extra)*scale-50,scale:18) }
        if [8,10,12].contains(pose) { Sprites.drawHeart(left:397,top:30,scale:10) }
        if [2,14,28].contains(pose) {
            Sprites.drawArt("Sparkle",left:402,top:100,scale:12)
            Sprites.drawArt("Sparkle",left:448,top:56,scale:7)
        }
        if [1,6,23].contains(pose) {
            Sprites.drawArt("Sparkle",left:112,top:74,scale:9); Sprites.drawArt("Sparkle",left:701,top:47,scale:8)
        }
        cg.restoreGState()
    }
    private func sticker(_ row: Int, _ bottom: CGFloat) {
        let right = row%2 == 0, x: CGFloat = right ? 759 : 105
        if !pets.isEmpty {
            let pet = pets[row%pets.count], frame = ["happy","sit","actA","blink"][row]
            let layers = AnimalArt.layers(pet,frame,left:right), b = Sprites.extent(layers)
            let unit = CGFloat(min(12,min(176/b.width,162/b.height)))
            let left = x - (CGFloat(2*b.x+b.width)*unit/2).rounded(.down), top = bottom+21-CGFloat(b.y+b.height)*unit
            NSColor.white.setFill()
            for layer in layers {
                for (r,line) in layer.grid.enumerated() {
                    for (col,ch) in line.enumerated() where ch != "." {
                        NSRect(x:left+CGFloat(layer.x+col)*unit-7,y:top+CGFloat(layer.y+r)*unit-7,width:unit+14,height:unit+14).fill()
                    }
                }
            }
            Sprites.drawPlain(layers,left:left,top:top,scale:unit)
        } else if mode == 1 { Sprites.drawHeart(left:x-35,top:bottom-61,scale:10) }
        else { Sprites.drawArt("Sparkle",left:x-35,top:bottom-66,scale:14) }
        Sprites.drawArt("Sparkle",left:right ? 639 : 181,top:bottom-40,scale:9)
    }
    private func refreshPrint() {
        for (i,button) in modes.enumerated() { button.state = i == mode ? .on : .off; button.needsDisplay = true }
        let cg = CGContext(data:nil,width:864,height:2160,bitsPerComponent:8,bytesPerRow:0,
                           space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        cg.translateBy(x:0,y:2160); cg.scaleBy(x:1,y:-1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:cg,flipped:true)
        let c = Self.colors[frameIndex]
        Sprites.color(c.paper).setFill(); NSRect(x:0,y:0,width:864,height:2160).fill()
        NSColor.white.withAlphaComponent(frameIndex == 2 ? 10/255.0 : 46/255.0).setFill()
        for x in stride(from:0,to:864,by:48) { NSRect(x:x,y:0,width:24,height:2160).fill() }
        for y in stride(from:0,to:2160,by:48) { NSRect(x:0,y:y,width:864,height:24).fill() }
        for i in poses.indices {
            poseButtons[i].title = "\(i+1)   " + Self.book.poses[poses[i]].name
            let top = CGFloat(54+474*i)
            shot(cg,poses[i],top); sticker(i,top+432)
        }
        let longest = people.map { $0.name.count }.max() ?? 1
        let size = min(48, CGFloat(324/max(1,longest)/6*6))
        for i in 0..<2 {
            drawLine(people[i].name,font:PixelTheme.font(size),color:Sprites.color(c.ink),
                     in:NSRect(x:i == 0 ? 40 : 488,y:1950,width:336,height:92),align:i == 0 ? .right : .left)
        }
        if mode == 1 { Sprites.drawHeart(left:397,top:1966,scale:10) }
        else { Sprites.drawArt("Sparkle",left:402,top:1966,scale:12) }
        let date = DateFormatter(); date.dateFormat = "yyyy . MM . dd"
        drawLine(date.string(from:Date()),font:PixelTheme.font(30),color:Sprites.color(c.ink),in:NSRect(x:0,y:2038,width:864,height:60))
        NSGraphicsContext.restoreGraphicsState()
        guard let image = cg.makeImage() else { return }
        printImage = NSBitmapImageRep(cgImage:image); preview.image = NSImage(cgImage:image,size:preview.bounds.size)
    }
    private func savePrint() {
        let file = NSSavePanel(), date = DateFormatter(); date.dateFormat = "yyyyMMdd-HHmmss"
        file.allowedContentTypes = [.png]; file.nameFieldStringValue = "인생네컷-" + (mode == 0 ? "친구-" : "커플-") + date.string(from:Date()) + ".png"
        guard file.runModal() == .OK, let url = file.url, let data = printImage?.representation(using:.png,properties:[:]) else { return }
        do { try data.write(to:url,options:.atomic) } catch { NSAlert(error:error).runModal() }
    }
}
