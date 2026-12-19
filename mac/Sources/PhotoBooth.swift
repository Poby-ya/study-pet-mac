import AppKit
import UniformTypeIdentifiers

private final class PhotoPreview: NSImageView {
    var stamp: (NSPoint) -> Bool = { _ in false }
    var pick: (Int) -> Void = { _ in }
    /// A profile photo is one picture: any click changes its pose.
    var single = false
    override var isFlipped: Bool { true }
    override func resetCursorRects() {
        if single { addCursorRect(bounds,cursor:.pointingHand); return }
        for i in 0..<4 { addCursorRect(NSRect(x:13.5,y:13.5+118.5*CGFloat(i),width:189,height:108),cursor:.pointingHand) }
    }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from:nil)
        if stamp(p) { return }
        if single { pick(0); return }
        if let row = PhotoBooth.cutAt(p.x*4,p.y*4) { pick(row) }
    }
}

final class PhotoBooth: NSWindow {
    private var selections = [[0,1,4,2],[8,9,10,11]], borders = [0,0], mode = 0
    /// Alone (꾸미기 ▸ 사진 찍기, 2.2, user 2026-12-15): mode 0 is four cuts of me, mode 1 one profile photo like an ID picture.
    /// The poses are the friend ones whose left half still makes sense without a partner (Windows: Solo).
    private static let soloPoses = [0,1,2,3,5,6,7,10,13,15,17,19,20,23,24,25,26,27,28,29]
    static let profileHeight = 1152
    private let solo: Bool
    var profile: Bool { solo && mode == 1 }
    private var options: [Int] { solo ? Self.soloPoses : Self.choices[mode] }
    private var withPets = true
    private var shownPets: [Animal] { withPets ? pets : [] }
    func showPets(_ on: Bool) { withPets = on; refreshPrint() }
    private var modes = [ClosureButton]()
    private let extra: Int
    private var scale: CGFloat { CGFloat(min(16,432/(26+extra))) }
    var poses: [Int] { selections[mode] }
    private static let films = ["감열 영수증","졸업 앨범","폴라로이드","레트로 스티커","첫눈","벚꽃","영화 필름","네온 오락실"]
    private static let marks = ["왕관","하트","말풍선","별","날짜","완료"]
    private var selectedFilms = [0,0], mark = 5, stampSize = 1
    private var stamps: [[(Int,NSPoint,CGFloat)]] = [[],[]]
    private var film: Int { selectedFilms[mode] }
    private var locked: Bool { film > 0 && !Extras.owns("film\(film)") }
    private var filmButtons = [ClosureButton](), markButtons = [ClosureButton]()
    private var saveButton: ClosureButton!, sizeButton: ClosureButton!
    func previewFilm(_ value: Int) { selectedFilms[mode] = value; refreshPrint() }
    var frameIndex: Int { film > 0 ? film+4 : borders[mode] == 2 ? 2 : borders[mode] + mode*3 }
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
        (0xFFCADA,0x7A3E56,0xB6C5E2,0xF1EBFF), (0xCEBFFD,0x473565,0xE7B4BE,0xFFF2DE),
        (0xF4F3EA,0x222222,0xAAAAAA,0xFFFFFF),(0x263A55,0xFFDB80,0x567392,0xDFE2DF),
        (0xFDF9EE,0x514042,0xC3DBDD,0xFFEBD6),(0xDB417C,0xFFFFEE,0x8CE3F1,0xFCD4FC),
        (0x7AACC9,0xFFFFFF,0x729ABA,0xF0F9FF),(0xFFB7C9,0x7F3457,0xFFCCDA,0xFDEDED),
        (0x1A1A23,0xFFE38E,0x86493C,0xE1D699),(0x271348,0x72FFFA,0x7746A3,0xDBABEB)]
    private let people: [CloseUpPerson], pets: [Animal]
    private let preview = PhotoPreview(frame:NSRect(x:16,y:16,width:216,height:540))
    private var poseButtons = [ClosureButton]()
    private(set) var printImage: NSBitmapImageRep?
    static func cutAt(_ x: CGFloat, _ y: CGFloat) -> Int? {
        guard (54..<810).contains(x), (54..<1950).contains(y), (y-54).truncatingRemainder(dividingBy:474) < 432 else { return nil }
        return Int((y-54)/474)
    }
    init(_ people: [CloseUpPerson]) {
        self.people = people; pets = people.flatMap(\.pets).map { $0.atDesk.with("bed",0) }; solo = people.count == 1
        extra = max(0,people.map { -Sprites.extent(Sprites.portrait($0.look,Self.book.poses[0].actors[0])).y }.max() ?? 0)
        let rect = NSRect(x:0,y:0,width:660,height:572)
        super.init(contentRect:rect,styleMask:[.titled,.closable],backing:.buffered,defer:false)
        self.title = solo ? "인생네컷 · 혼자 찍기" : "인생네컷 · 공부 친구"; isReleasedWhenClosed = false; dressPixel()
        if solo { selections = [[0,1,13,15],[0]] }
        let page = PixelPage(frame:rect); contentView = page
        preview.imageScaling = .scaleAxesIndependently
        preview.pick = { [weak self] i in self?.changePose(i) }
        preview.stamp = { [weak self] p in
            guard let self, self.mark < 5 else { return false }
            self.stamps[self.mode].append((self.mark,NSPoint(x:p.x*4,y:p.y*4),CGFloat(self.stampSize+2)))
            self.refreshPrint(); return true
        }
        page.addSubview(preview)
        func place(_ view: NSView, _ y: CGFloat, _ height: CGFloat = 39) {
            view.frame = NSRect(x:248,y:16+y,width:178,height:height); page.addSubview(view)
        }
        let heading = NSTextField(labelWithString:"포즈 고르기"), hint = NSTextField(labelWithString:"이름을 눌러 골라요")
        for label in [heading,hint] { label.alignment = .center; label.textColor = PixelTheme.ink }
        heading.font = PixelTheme.font(18); hint.font = PixelTheme.smallFont()
        let modeNames: [String] = solo ? ["인생네컷","프로필 사진"] : ["친구 모드","커플 모드"]
        for (index,title) in modeNames.enumerated() {
            let button = ClosureButton(title,kind:.tab) { [weak self] in self?.selectMode(index) }
            if solo { button.font = PixelTheme.smallFont() }
            button.frame = NSRect(x:248+92*index,y:16,width:86,height:44)
            page.addSubview(button); modes.append(button)
        }
        place(heading,78,30); place(hint,114,24)
        for row in 0..<4 {
            let button = ClosureButton("") { [weak self] in self?.openPicker(row) }
            place(button,146+CGFloat(row)*44); poseButtons.append(button)
        }
        if !pets.isEmpty {
            let toggle = ClosureButton("펫과 함께 찍기", checkbox: true, on: true) {}
            toggle.runFromButton { [weak self] b in self?.showPets(b.state == .on) }
            place(toggle,364)
        }
        place(ClosureButton("다시 찍기") { [weak self] in
            guard let self else { return }
            self.selections[self.mode] = Array(self.options.shuffled().prefix(self.poses.count)); self.refreshPrint()
        },408)
        place(ClosureButton("무료 프레임 바꾸기") { [weak self] in
            self?.nextFrame()
        },452)
        saveButton = ClosureButton("사진 저장",kind:.primary) { [weak self] in self?.savePrint() }
        place(saveButton,496,44)
        func put(_ view: NSView,_ row: Int,_ slots: Int = 1,_ index: Int = 0) {
            let w = CGFloat(205)/CGFloat(slots)
            view.frame = NSRect(x:442+w*CGFloat(index),y:16+CGFloat(row)*38.5,width:w-3,height:35)
            page.addSubview(view)
        }
        func title(_ text: String,_ row: Int) {
            let label = PixelTheme.label(text); label.alignment = .center
            label.frame = NSRect(x:442,y:26+CGFloat(row)*38.5,width:202,height:18); page.addSubview(label)
        }
        title("필름 · 영구 소장",0)
        for i in 1...8 {
            let button = ClosureButton("") { [weak self] in
                guard let self else { return }; self.previewFilm(self.film == i ? 0 : i)
            }
            filmButtons.append(button); put(button,i)
        }
        title("스티커 골라 사진에 찍기",9)
        for (i,name) in Self.marks.enumerated() {
            let button = ClosureButton(name) { [weak self] in self?.mark = i; self?.updateTools() }
            markButtons.append(button); put(button,10+i/3,3,i%3)
        }
        sizeButton = ClosureButton("") { [weak self] in
            guard let self else { return }; self.stampSize = (self.stampSize+1)%3; self.updateTools()
        }
        put(sizeButton,12,2,0)
        put(ClosureButton("하나 지우기") { [weak self] in
            guard let self, !self.stamps[self.mode].isEmpty else { return }
            self.stamps[self.mode].removeLast(); self.refreshPrint()
        },12,2,1)
        put(ClosureButton("스티커 모두 지우기") { [weak self] in
            guard let self else { return }; self.stamps[self.mode].removeAll(); self.refreshPrint()
        },13)
        refreshPrint(); center()
    }
    func selectMode(_ index: Int) { mode = index; refreshPrint() }
    func nextFrame() { selectedFilms[mode] = 0; borders[mode] = (borders[mode]+1)%3; refreshPrint() }
    func changePose(_ i: Int) {
        let choices = options, current = choices.firstIndex(of:poses[i]) ?? 0
        selections[mode][i] = choices[(current+1)%choices.count]; refreshPrint()
    }
    @discardableResult func openPicker(_ row: Int) -> [ClosureButton] {
        guard let page = contentView else { return [] }
        let choices = options, columns = solo || mode == 0 ? 4 : 2
        let grid = PixelPage(frame:page.bounds)
        picker = grid; page.addSubview(grid)
        let heading = PixelTheme.label("\(profile ? "프로필 사진" : "\(row+1)번째 컷") · 포즈 \(choices.count)개")
        heading.frame = NSRect(x:16,y:20,width:290,height:24); grid.addSubview(heading)
        let back = ClosureButton("돌아가기") { [weak self] in self?.hidePicker() }
        back.frame = NSRect(x:560,y:8,width:92,height:38); grid.addSubview(back)
        let width = 652/columns, height = 518/((choices.count+columns-1)/columns)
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
    /// Pixel column 16 of the portrait lands on x; its row 10 on y.
    private func portrait(_ cg: CGContext, _ pose: Int, _ who: Int, _ x: CGFloat, _ y: CGFloat, _ unit: CGFloat) {
        let look = people[who].look, actor = Self.book.poses[pose].actors[who]
        let layers = Sprites.portrait(look,actor)
        cg.saveGState()
        cg.translateBy(x:x,y:y)
        cg.rotate(by:CGFloat(actor.tilt) * .pi / 180)
        Sprites.draw(layers:layers,look,left:-16*unit,top:-10*unit,scale:unit)
        let details = actor.details.map { Sprites.Layer(Sprites.art($0.art),$0.x,$0.y) }
        Sprites.draw(layers:details,look,left:-16*unit,top:-10*unit,scale:unit/2)
        cg.restoreGState()
    }
    private func shot(_ cg: CGContext, _ pose: Int, _ top: CGFloat) {
        let c = Self.colors[frameIndex], frame = NSRect(x:54,y:0,width:756,height:432)
        cg.saveGState(); cg.translateBy(x:0,y:top)
        NSColor.white.setFill(); frame.insetBy(dx:-7,dy:-7).fill(); cg.clip(to:frame)
        NSGradient(starting:Sprites.color(c.sky),ending:Sprites.color(c.light))?.draw(in:frame,angle:90)
        let pair = Self.book.poses[pose]
        for who in people.indices {
            portrait(cg,pose,who,432 + (solo ? 0 : (who == 1 ? pair.gap : -pair.gap)*scale),CGFloat(12+pair.actors[who].offset+extra)*scale,scale)
        }
        if pose == 11 { Sprites.drawHeart(left:369,top:CGFloat(21+extra)*scale-50,scale:18) }
        if [8,10,12].contains(pose) {
            if solo { Sprites.drawHeart(left:138,top:56,scale:10); Sprites.drawHeart(left:656,top:56,scale:10) }
            else { Sprites.drawHeart(left:397,top:30,scale:10) }
        }
        if [2,14,28].contains(pose) {
            if solo { Sprites.drawArt("Sparkle",left:142,top:70,scale:11); Sprites.drawArt("Sparkle",left:652,top:54,scale:8) }
            else { Sprites.drawArt("Sparkle",left:402,top:100,scale:12); Sprites.drawArt("Sparkle",left:448,top:56,scale:7) }
        }
        if [1,6,23].contains(pose) {
            Sprites.drawArt("Sparkle",left:112,top:74,scale:9); Sprites.drawArt("Sparkle",left:701,top:47,scale:8)
        }
        cg.restoreGState()
    }
    private func sticker(_ row: Int, _ bottom: CGFloat) {
        let right = row%2 == 0, x: CGFloat = right ? 759 : 105
        if !shownPets.isEmpty {
            Self.drawPet(shownPets[row%shownPets.count],["happy","sit","actA","blink"][row],right,x,bottom+21,176,162,12)
        } else if mode == 1 { Sprites.drawHeart(left:x-35,top:bottom-61,scale:10) }
        else { Sprites.drawArt("Sparkle",left:x-35,top:bottom-66,scale:14) }
        Sprites.drawArt("Sparkle",left:right ? 639 : 181,top:bottom-40,scale:9)
    }
    /// A pixel pet with a white sticker edge, centred on x and standing on baseline.
    private static func drawPet(_ pet: Animal,_ frame: String,_ facingLeft: Bool,_ x: CGFloat,_ baseline: CGFloat,_ width: Int,_ height: Int,_ most: Int) {
        let layers = AnimalArt.layers(pet,frame,left:facingLeft), b = Sprites.extent(layers)
        let unit = CGFloat(max(1,min(most,min(width/b.width,height/b.height)))), edge = max(4,(unit*7/12).rounded(.down))
        let left = x - (CGFloat(2*b.x+b.width)*unit/2).rounded(.down), top = baseline-CGFloat(b.y+b.height)*unit
        NSColor.white.setFill()
        for layer in layers {
            for (r,line) in layer.grid.enumerated() {
                for (col,ch) in line.enumerated() where ch != "." {
                    NSRect(x:left+CGFloat(layer.x+col)*unit-edge,y:top+CGFloat(layer.y+r)*unit-edge,width:unit+2*edge,height:unit+2*edge).fill()
                }
            }
        }
        Sprites.drawPlain(layers,left:left,top:top,scale:unit)
    }
    /// One portrait from the chest up, 3:4 like an ID photo. The backdrop runs to the paper's thin border so the body never ends in white
    /// paper (2.2.0 left a white band under the chest, user 2026-12-16); the name sits in the headroom, pets in the lower corners.
    private func profilePrint() -> CGImage? {
        let height = Self.profileHeight
        guard let cg = CGContext(data:nil,width:864,height:height,bitsPerComponent:8,bytesPerRow:0,
                                 space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        cg.translateBy(x:0,y:CGFloat(height)); cg.scaleBy(x:1,y:-1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:cg,flipped:true)
        let c = Self.colors[frameIndex], frame = NSRect(x:24,y:24,width:816,height:CGFloat(height-48))
        NSColor.white.setFill(); NSRect(x:0,y:0,width:864,height:CGFloat(height)).fill()
        NSGradient(starting:Sprites.color(c.light),ending:Sprites.color(c.sky))?.draw(in:frame,angle:90)
        cg.saveGState(); cg.clip(to:frame)
        // Head and shoulders with headroom for name/date, cropped cleanly at the waist (row 26) like an ID photo (Windows: the same sizes).
        let cropBottom = 26
        let pose = poses[0], actor = Self.book.poses[pose].actors[0], body = Sprites.extent(Sprites.portrait(people[0].look,actor))
        let headTop = min(0, body.y), halfWidth = max(16 - body.x, body.x + body.width - 16)
        let unit = CGFloat(max(8,min((height-48-176)/max(1,cropBottom-headTop),(816-40)/(2*max(1,halfWidth)))))
        portrait(cg,pose,0,432,frame.maxY-CGFloat(cropBottom-10-actor.offset)*unit,unit)
        if shownPets.count > 0 { Self.drawPet(shownPets[0],"sit",true,frame.maxX-126,frame.maxY-22,210,190,16) }
        if shownPets.count > 1 { Self.drawPet(shownPets[1],"happy",false,frame.minX+126,frame.maxY-22,210,190,16) }
        cg.restoreGState()
        let ink = Sprites.color(0x4A3A34), size = max(18,min(54,CGFloat(700/max(1,people[0].name.count)/6*6)))
        drawLine(people[0].name,font:PixelTheme.font(size),color:ink,in:NSRect(x:frame.minX,y:frame.minY+26,width:frame.width,height:76))
        let date = DateFormatter(); date.dateFormat = "yyyy . MM . dd"
        drawLine(date.string(from:Date()),font:PixelTheme.font(26),color:ink,in:NSRect(x:frame.minX,y:frame.minY+100,width:frame.width,height:40))
        decorate(cg,ink)
        NSGraphicsContext.restoreGraphicsState()
        return cg.makeImage()
    }
    private func updateTools() {
        for (i,b) in filmButtons.enumerated() {
            b.title = Self.films[i] + (Extras.owns("film\(i+1)") ? " · 보유" : "  ★300")
            b.state = film == i+1 ? .on : .off; b.isEnabled = !profile; b.needsDisplay = true // the films dress a four-cut strip
        }
        for (i,b) in markButtons.enumerated() { b.state = mark == i ? .on : .off; b.needsDisplay = true }
        sizeButton.title = "크기 · " + ["소","중","대"][stampSize]
        saveButton.title = locked ? "필름 소장 ★300" : "사진 저장"
    }
    private func decorate(_ cg: CGContext,_ ink: NSColor) {
        func fill(_ color: NSColor,_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) {
            color.setFill(); NSRect(x:x,y:y,width:w,height:h).fill()
        }
        for j in 0..<4 {
            let top = CGFloat(54+j*474)
            for x: CGFloat in [10,820] {
                switch film {
                case 1: for k in 0..<16 { fill(ink,x,top+CGFloat(k*28),22,5) }
                case 2: fill(ink,x+10,top,5,432); Sprites.drawArt("Sparkle",left:x-4,top:top+180,scale:8)
                case 3: fill(.white,40,top+439,784,22)
                case 4: Sprites.drawHeart(left:x,top:top+20,scale:6); Sprites.drawArt("Sparkle",left:x-4,top:top+200,scale:8)
                case 5: for k in 0..<4 { Sprites.drawArt("Sparkle",left:x,top:top+CGFloat(k*112),scale:6) }
                case 6:
                    for k in 0..<4 {
                        let y = top+CGFloat(k*112)
                        fill(.white,x+9,y,16,36); fill(.white,x,y+10,34,16); fill(.yellow,x+13,y+14,8,8)
                    }
                case 7: for k in 0..<9 { fill(.white,x,top+CGFloat(k*52),32,26) }
                case 8: for k in 0..<14 { fill(k%2 == 0 ? .cyan : .magenta,x+CGFloat(k%2*16),top+CGFloat(k*30),16,16) }
                default: break
                }
            }
        }
        let edge = Sprites.color(0x3A2E39), gold = Sprites.color(0xFFD14A), shade = Sprites.color(0xF2B23A), gem = Sprites.color(0xE25252)
        for (kind,p,s) in stamps[mode] {
            cg.saveGState(); cg.translateBy(x:p.x,y:p.y); cg.scaleBy(x:s,y:s)
            switch kind {
            case 0:
                fill(edge,-19,-6,38,19)
                for n in -1...1 { fill(edge,CGFloat(n*13-5),-13,10,14) }
                fill(shade,-17,-2,34,13); fill(gold,-17,-4,34,11)
                for n in -1...1 { fill(gold,CGFloat(n*13-3),-11,6,12) }
                fill(.white,-15,-3,4,3); fill(gem,-3,-3,6,6)
            case 1: Sprites.drawHeart(left:-14,top:-12,scale:4)
            case 2:
                fill(edge,-20,-14,40,24); fill(edge,-14,8,11,8)
                fill(.white,-18,-12,36,20); fill(.white,-12,7,7,7)
                for n in -1...1 { fill(edge,CGFloat(n*9-2),-4,4,4) }
            case 3: Sprites.drawArt("Sparkle",left:-15,top:-15,scale:6)
            default:
                fill(edge,-48,-12,96,24); fill(.white,-46,-10,92,20)
                let date = DateFormatter(); date.dateFormat = "yyyy.MM.dd"
                drawLine(date.string(from:Date()),font:PixelTheme.font(12),color:edge,in:NSRect(x:-46,y:-10,width:92,height:20))
            }
            cg.restoreGState()
        }
    }
    private func refreshPrint() {
        updateTools()
        for (i,button) in modes.enumerated() { button.state = i == mode ? .on : .off; button.needsDisplay = true }
        for (i,button) in poseButtons.enumerated() { button.isHidden = profile && i > 0 }
        preview.single = profile
        preview.frame = profile ? NSRect(x:16,y:16+(540-288)/2,width:216,height:288) : NSRect(x:16,y:16,width:216,height:540)
        invalidateCursorRects(for:preview)
        if profile {
            poseButtons[0].title = "포즈   " + Self.book.poses[poses[0]].name
            guard let image = profilePrint() else { return }
            printImage = NSBitmapImageRep(cgImage:image); preview.image = NSImage(cgImage:image,size:preview.bounds.size); return
        }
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
        if solo { drawLine(people[0].name,font:PixelTheme.font(size),color:Sprites.color(c.ink),in:NSRect(x:40,y:1950,width:784,height:92)) }
        else {
            for i in 0..<2 {
                drawLine(people[i].name,font:PixelTheme.font(size),color:Sprites.color(c.ink),
                         in:NSRect(x:i == 0 ? 40 : 488,y:1950,width:336,height:92),align:i == 0 ? .right : .left)
            }
            if mode == 1 { Sprites.drawHeart(left:397,top:1966,scale:10) }
            else { Sprites.drawArt("Sparkle",left:402,top:1966,scale:12) }
        }
        let date = DateFormatter(); date.dateFormat = "yyyy . MM . dd"
        drawLine(date.string(from:Date()),font:PixelTheme.font(30),color:Sprites.color(c.ink),in:NSRect(x:0,y:2038,width:864,height:60))
        decorate(cg,Sprites.color(c.ink))
        NSGraphicsContext.restoreGraphicsState()
        if film == 1, let data = cg.data {
            let p = data.assumingMemoryBound(to:UInt8.self)
            for y in 0..<cg.height {
                for x in 0..<cg.width {
                    let n = y*cg.bytesPerRow+x*4
                    let value = (30*Int(p[n])+59*Int(p[n+1])+11*Int(p[n+2]))/100
                    p[n] = UInt8(value); p[n+1] = UInt8(value); p[n+2] = UInt8(value)
                }
            }
        }
        guard let image = cg.makeImage() else { return }
        printImage = NSBitmapImageRep(cgImage:image); preview.image = NSImage(cgImage:image,size:preview.bounds.size)
    }
    private func savePrint() {
        if locked {
            let alert = PixelAlert(); alert.messageText = "인생네컷"
            alert.informativeText = "\(Self.films[film-1]) 필름을 ★300에 영구 소장할까요?"
            alert.addButton(withTitle:"구매"); alert.addButton(withTitle:"취소")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            do {
                if try !Extras.buy("film\(film)",300,Extras.minutes) {
                    let error = PixelAlert(); error.messageText = "별이 부족해요."; error.runModal()
                }
            } catch { PixelAlert(error:error).runModal() }
            updateTools(); return
        }
        let file = NSSavePanel(), date = DateFormatter(); date.dateFormat = "yyyyMMdd-HHmmss"
        file.allowedContentTypes = [.png]; file.nameFieldStringValue = (profile ? "프로필 사진-" : "인생네컷-") + (solo ? (mode == 0 ? "혼자-" : people[0].name + "-") : mode == 0 ? "친구-" : "커플-") + date.string(from:Date()) + ".png"
        guard file.runModal() == .OK, let url = file.url else { return }
        guard let data = printImage?.representation(using:.png,properties:[:]) else {
            let alert = PixelAlert(); alert.messageText = "사진을 저장하지 못했어요."; alert.runModal(); return
        }
        do {
            try data.write(to:url,options:.atomic)
            let alert = PixelAlert(); alert.messageText = "사진을 저장했어요."
            alert.addButton(withTitle:"확인"); alert.addButton(withTitle:"폴더 열기")
            if alert.runModal() == .alertSecondButtonReturn { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        } catch { PixelAlert(error:error).runModal() }
    }
}
