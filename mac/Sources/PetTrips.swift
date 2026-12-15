import AppKit
import UniformTypeIdentifiers

/// Same compact tour and album records as Sources/PetTrips.cs. Photos keep the coat at departure.
/// The picnic under way, big enough to read at a glance (user 2026-12-15): where, how many minutes left, and a bar (Windows: TripCard).
final class TripCard: NSView {
    private let kind:Int, photo:Int, left:Int
    init(width:CGFloat,kind:Int,photo:Int,left:Int) {
        self.kind=kind;self.photo=photo;self.left=left
        super.init(frame:NSRect(x:0,y:0,width:width,height:92))
        setAccessibilityLabel("\(PetTrips.places[photo/4]) 소풍 · \(left)분 남음")
    }
    required init?(coder:NSCoder) { fatalError("not used") }
    override var isFlipped:Bool { true }
    override func draw(_ dirtyRect:NSRect) {
        let r=bounds.insetBy(dx:2,dy:2), done=60-min(60,left)
        PixelTheme.frame(r,fill:PixelTheme.picked)
        let photo=NSRect(x:r.minX+10,y:r.minY+10,width:105,height:70)
        PetTrips.place(photo,self.photo)
        let x=photo.maxX+14,w=r.maxX-x-14
        PetText.starred("\(AnimalArt.kinds[kind].title) · \(PetTrips.places[self.photo/4]) 소풍 중",font:PixelTheme.font(),color:PixelTheme.ink).draw(at:NSPoint(x:x,y:r.minY+8))
        PetText.starred(left>0 ? "\(left)분 남음" : "곧 도착해요!",font:PixelTheme.font(22),color:Sprites.color(0xC0602A)).draw(at:NSPoint(x:x,y:r.minY+30))
        let count=PetText.starred("공부 \(done)/60분",font:PixelTheme.smallFont(),color:PixelTheme.ink)
        count.draw(at:NSPoint(x:x+w-count.size().width,y:r.minY+40))
        let bar=NSRect(x:x,y:r.maxY-24,width:w,height:14)
        PixelTheme.frame(bar,fill:PixelTheme.cream)
        if done>0 { Sprites.color(0x5DB070).setFill(); NSRect(x:bar.minX+2,y:bar.minY+2,width:(bar.width-4)*CGFloat(done)/60,height:bar.height-4).fill() }
    }
}

enum PetTrips {
    static let places = ["벚꽃 공원","바닷가","눈꽃 온천","놀이공원","동네 빵집","야간 열차","한옥 마을","우주 정거장"]
    static let weather = ["맑음","비","눈","반딧불"]
    // Every one of the twelve feelings opens one of the four special columns; the first four keep their own (Windows: Column).
    static let moods = ["들뜬 기분","불타는 기분","차분한 기분","몽글한 기분"]
    static let column = [0,1,2,3,2,3,2,0,1,3,1,0] // feeling id-1 → column
    static let poses = ["기념사진","재롱","신나는 날","낮잠"]
    static let hats = [49,50,57,54,53,58,52,55,49,56,57,54]
    static let necks = [25,26,30,31,28,32,27,29,25,26,30,29]
    /// Twelve outdoor scenes from tools/art-trips.cjs (2.2: the photos used to be a classroom window, user 2026-12-15). Windows draws the same list.
    private static let scenes = Customization.root["trips"] as! [[String:Any]]
    static func title(_ i:Int) -> String { i<32 ? places[i/4] : weather[i/4-8] }
    static func detail(_ i:Int) -> String { i<32 ? poses[i%4] : "\(moods[i%4]) · \(15*(1+i%4))분" }
    static func key(_ kind:Int,_ i:Int) -> String { "\(kind)-\(i)" }
    /// How a photo not found yet is found (Windows: Hint).
    static func hint(_ i:Int) -> String {
        if i<32 { return "\(places[i/4]) 소풍을 떠나 공부 60분이면 받아요.\n같은 곳의 사진은 \(poses[0])부터 차례로 찍혀요." }
        let names=Feelings.all.filter { (1...12).contains($0.id) && column[$0.id-1]==i%4 }.map(\.title).joined(separator:" · ")
        return "창유리를 눌러 창밖을 '\(weather[i/4-8])'(으)로 두고,\n\(names) 중 한 기분으로\n오늘 \(15*(1+i%4))분 공부하면 받아요."
    }
    /// The photo big; saving it is a button of its own (Windows: Zoom).
    static func zoom(_ a:Animal,_ i:Int) {
        let alert=PixelAlert();alert.messageText="\(a.fullTitle)  ·  \(title(i))  ·  \(detail(i))"
        let photo=NSImageView(frame:NSRect(x:0,y:0,width:480,height:320))
        photo.image=NSImage(size:NSSize(width:480,height:320),flipped:true){ r in draw(r,a,i); return true }
        alert.accessoryView=photo
        alert.addButton(withTitle:"PNG 저장");alert.addButton(withTitle:"닫기")
        if alert.runModal() == .alertFirstButtonReturn { save(a,i) }
    }
    static func pending() -> (kind:Int,design:Int,photo:Int,due:Int)? {
        let f=Extras.get("tour").split(separator:":",omittingEmptySubsequences:false).map { Int($0) ?? -1 }
        guard f.count==4, AnimalArt.kinds.indices.contains(f[0]), AnimalArt.kinds[f[0]].designs.indices.contains(f[1]),
              (0..<32).contains(f[2]), f[3]>=0, Extras.map(Extras.get("album"))[key(f[0],f[2])] == nil else { return nil }
        return (f[0],f[1],f[2],f[3])
    }
    static func missing(_ album:[String:Int],_ kind:Int,_ place:Int) -> Int? {
        (place*4..<(place+1)*4).first { album[key(kind,$0)] == nil }
    }
    static func start(_ a:Animal,_ place:Int,_ minutes:Int) throws -> Bool {
        guard pending()==nil,places.indices.contains(place),
              let i=missing(Extras.map(Extras.get("album")),a.kind,place) else { return false }
        return try Extras.spend("outing",50,[("tour","\(a.kind):\(a.design):\(i):\(minutes+60)")])
    }
    static func collect(_ a:Animal,_ minutes:Int,_ today:Int) throws -> String {
        var album=Extras.map(Extras.get("album"))
        var labels=[String]()
        if let p=pending(),minutes>=p.due {
            album[key(p.kind,p.photo)]=p.design+1
            labels.append(title(p.photo))
        }
        let completed = !labels.isEmpty
        let w=Int(Extras.get("windowWeather")) ?? 0
        let mood=(1...12).contains(Feelings.current) ? column[Feelings.current-1] : -1
        let index=32+4*(weather.indices.contains(w) ? w : 0)+mood
        if mood>=0, today>=15*(mood+1), album[key(a.kind,index)] == nil {
            album[key(a.kind,index)]=a.design+1
            labels.append(title(index)+" 특별")
        }
        guard !labels.isEmpty else { return "" }
        var changes=[("album",Extras.pack(album))]
        if completed { changes.append(("tour","")) }
        try Settings.setMany(changes:changes)
        Extras.changed?()
        return labels.joined(separator:" · ")+" 사진을 받았어요!"
    }
    /// Where the five outdoor things stand, as shares of the stage's width: with one pet, with two.
    static let spots:[[CGFloat]] = [[0.08,0.22,0.79,0.67,0.93],[0.07,0.42,0.57,0.50,0.94]]

    static func draw(_ rect:NSRect,_ a:Animal,_ i:Int,shadow:Bool=false) {
        guard let g=NSGraphicsContext.current?.cgContext else { return }
        // A picture not found yet shows only the shape of what is in it.
        if shadow {
            g.saveGState();g.beginTransparencyLayer(in:rect,auxiliaryInfo:nil)
            figures(g,rect,a,i)
            g.setBlendMode(.sourceAtop);Sprites.color(0xD4C4AB).setFill();g.fill(rect)
            g.endTransparencyLayer();g.restoreGState()
            return
        }
        scene(g,rect,a,i)
    }
    /// Where a picnic went, without the pet: the photo itself waits for the hour (the album's picnic card).
    static func place(_ rect:NSRect,_ i:Int) {
        guard let g=NSGraphicsContext.current?.cgContext else { return }
        scene(g,rect,nil,i)
    }
    private static func variant(_ i:Int) -> [String:Any] { (scenes[i/4]["vars"] as! [[String:Any]])[i%4] }
    private static func num(_ o:Any) -> CGFloat { CGFloat((o as? NSNumber)?.doubleValue ?? 0) }
    private static func hex(_ o:Any) -> CGColor {
        let s=o as? String ?? "#000000", v=Int(s.dropFirst().prefix(6),radix:16) ?? 0
        let a=s.count>7 ? CGFloat(Int(s.dropFirst(7).prefix(2),radix:16) ?? 255)/255 : 1
        return CGColor(srgbRed:CGFloat(v>>16&255)/255,green:CGFloat(v>>8&255)/255,blue:CGFloat(v&255)/255,alpha:a)
    }
    private static func points(_ o:Any) -> [CGPoint] {
        let a=(o as? [Any] ?? []).map(num)
        return stride(from:0,to:a.count-1,by:2).map { CGPoint(x:a[$0],y:a[$0+1]) }
    }
    private static func shape(_ g:CGContext,_ s:[Any]) {
        switch s.first as? String ?? "" {
        case "rect":
            let r=CGRect(x:num(s[1]),y:num(s[2]),width:num(s[3]),height:num(s[4]))
            g.setFillColor(hex(s[5])); g.fill(r)
            if s.count>=8 { g.setStrokeColor(hex(s[6])); g.setLineWidth(num(s[7])); g.setLineJoin(.round); g.stroke(r) }
        case "rrect":
            let r=CGRect(x:num(s[1]),y:num(s[2]),width:num(s[3]),height:num(s[4]))
            let rad=max(0,min(num(s[5]),min(r.width,r.height)/2))
            let path=CGPath(roundedRect:r,cornerWidth:rad,cornerHeight:rad,transform:nil)
            g.setFillColor(hex(s[6])); g.addPath(path); g.fillPath()
            if s.count>=9 { g.setStrokeColor(hex(s[7])); g.setLineWidth(num(s[8])); g.setLineJoin(.round); g.addPath(path); g.strokePath() }
        case "oval":
            let r=CGRect(x:num(s[1]),y:num(s[2]),width:num(s[3]),height:num(s[4]))
            g.setFillColor(hex(s[5])); g.fillEllipse(in:r)
            if s.count>=8 { g.setStrokeColor(hex(s[6])); g.setLineWidth(num(s[7])); g.strokeEllipse(in:r) }
        case "poly":
            let pts=points(s[2])
            g.setFillColor(hex(s[1])); g.addLines(between:pts); g.closePath(); g.fillPath()
            if s.count>=5 { g.setStrokeColor(hex(s[3])); g.setLineWidth(num(s[4])); g.setLineJoin(.round); g.addLines(between:pts); g.closePath(); g.strokePath() }
        case "gpoly":
            let pts=points(s[3])
            let minY=pts.map(\.y).min() ?? 0, maxY=pts.map(\.y).max() ?? 0
            if maxY-minY > 0.5, let grad=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:[hex(s[1]),hex(s[2])] as CFArray,locations:[0,1]) {
                g.saveGState(); g.addLines(between:pts); g.closePath(); g.clip()
                g.drawLinearGradient(grad,start:CGPoint(x:0,y:minY),end:CGPoint(x:0,y:maxY),options:[]); g.restoreGState()
            } else { g.setFillColor(hex(s[1])); g.addLines(between:pts); g.closePath(); g.fillPath() }
            if s.count>=6 { g.setStrokeColor(hex(s[4])); g.setLineWidth(num(s[5])); g.setLineJoin(.round); g.addLines(between:pts); g.closePath(); g.strokePath() }
        case "line":
            g.setStrokeColor(hex(s[1])); g.setLineWidth(num(s[2])); g.setLineJoin(.round); g.setLineCap(.round)
            g.addLines(between:points(s[3])); g.strokePath()
        case "grad":
            let r=CGRect(x:num(s[1]),y:num(s[2]),width:num(s[3]),height:num(s[4]))
            guard let grad=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:[hex(s[5]),hex(s[6])] as CFArray,locations:[0,1]) else { return }
            g.saveGState(); g.clip(to:r); g.drawLinearGradient(grad,start:CGPoint(x:r.minX,y:r.minY),end:CGPoint(x:r.minX,y:r.maxY),options:[]); g.restoreGState()
        case "rad":
            let c=CGPoint(x:num(s[1]),y:num(s[2]))
            guard let grad=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:[hex(s[4]),hex(s[5])] as CFArray,locations:[0,1]) else { return }
            g.drawRadialGradient(grad,startCenter:c,startRadius:0,endCenter:c,endRadius:num(s[3]),options:[])
        default: break
        }
    }
    private static func shapes(_ g:CGContext,_ list:Any?) { for s in list as? [[Any]] ?? [] { shape(g,s) } }
    /// On a 480×320 canvas, y down: sky, back, rug, pet, weather, extras, tint, vignette.
    private static func scene(_ g:CGContext,_ rect:NSRect,_ a:Animal?,_ i:Int) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        rect.clip()
        g.translateBy(x:rect.minX,y:rect.minY)
        g.scaleBy(x:rect.width/480,y:rect.height/320)
        let place=scenes[i/4], v=variant(i), sky=v["sky"] as? [Any] ?? ["#ffffff","#ffffff"]
        shape(g,["grad",0,0,480,320,sky[0],sky[1]])
        shapes(g,place["back"])
        if let a { shapes(g,v["under"]); pet(g,a,i) }
        shapes(g,place["over"])
        if a != nil { shapes(g,v["add"]) }
        if let tint=v["tint"] as? String { shape(g,["rect",0,0,480,320,tint]) }
        shape(g,["rad",240,160,340,"#00000000","#00000022"])
    }
    private static func figures(_ g:CGContext,_ rect:NSRect,_ a:Animal,_ i:Int) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        rect.clip()
        g.translateBy(x:rect.minX,y:rect.minY)
        g.scaleBy(x:rect.width/480,y:rect.height/320)
        pet(g,a,i)
    }
    /// Dressed for the place; the special photos show the feeling (들뜬·불타는·차분한·몽글한).
    private static func pet(_ g:CGContext,_ a:Animal,_ i:Int) {
        let d=i/4,k=i%4,box=(variant(i)["pet"] as? [Any] ?? [150,124,172]).map(num)
        let pet=Animal(kind:a.kind,design:a.design,hat:hats[d],neck:necks[d])
        let mood=(d<8 ? ["idle","trick","happy","sleep"] : ["happy","trick","idle","sleep"])[k]
        AnimalPortrait.draw(pet,mood:mood,t:1.2+Double(k)*0.6,since:0.4,box:NSRect(x:box[0],y:box[1],width:box[2],height:box[2]),twinkle:false)
    }
    static func save(_ a:Animal,_ i:Int) {
        let file=NSSavePanel()
        file.allowedContentTypes=[.png];file.nameFieldStringValue="\(a.fullTitle)-\(title(i))-\(i+1).png"
        guard file.runModal() == .OK, let url=file.url else { return }
        guard let g=CGContext(data:nil,width:1000,height:744,bitsPerComponent:8,bytesPerRow:0,
                               space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        g.translateBy(x:0,y:744);g.scaleBy(x:1,y:-1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(cgContext:g,flipped:true)
        Sprites.color(0xFFF8E9).setFill()
        NSRect(x:0,y:0,width:1000,height:744).fill()
        draw(NSRect(x:20,y:20,width:960,height:640),a,i)
        drawLine("\(a.fullTitle)  ·  \(title(i))  ·  \(detail(i))",font:PixelTheme.font(27),color:PetWindow.ink,in:NSRect(x:20,y:660,width:960,height:84))
        NSGraphicsContext.restoreGraphicsState()
        guard let image=g.makeImage(),let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { return }
        let alert=PixelAlert()
        do {
            try data.write(to:url,options:.atomic)
            alert.messageText="사진을 저장했어요."
            alert.addButton(withTitle:"폴더 열기");alert.addButton(withTitle:"닫기")
            if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        } catch {
            alert.messageText="펫 사진 저장 실패";alert.informativeText=error.localizedDescription;alert.runModal()
        }
    }
    static func paw(_ box:NSRect) {
        let x=box.minX+box.width*0.19,y=box.minY+box.height*0.23,r=min(9,box.width*0.045)
        Sprites.color(0xFFFAF0).setFill()
        NSBezierPath(ovalIn:NSRect(x:x-2*r,y:y-2.4*r,width:4*r,height:4*r)).fill()
        Sprites.color(0xB64E53).setFill()
        NSBezierPath(ovalIn:NSRect(x:x-r,y:y-0.4*r,width:2*r,height:1.4*r)).fill()
        for j in -1...1 {
            let dx=(CGFloat(j)*1.05-0.42)*r,dy=(j==0 ? -1.8 : -1.45)*r
            NSBezierPath(ovalIn:NSRect(x:x+dx,y:y+dy,width:0.84*r,height:0.92*r)).fill()
        }
    }
    static func garden(_ w:CGFloat,_ h:CGFloat,_ floor:CGFloat,_ t:Double,_ pet:Animal?,_ sibling:Animal?) -> Bool {
        let hour=Calendar.current.component(.hour,from:Date())
        let night=hour<6 || hour>=20,sunset=hour>=17 && hour<20
        let topSky=Sprites.color(night ? 0x1C264C : sunset ? 0xF2A282 : 0x94D0F2)
        let botSky=Sprites.color(night ? 0x3E4E80 : sunset ? 0xFFE4BA : 0xE4F6FF)
        NSGradient(starting:topSky,ending:botSky)?.draw(in:NSRect(x:0,y:0,width:w,height:h),angle:90)
        let r=h*0.09
        if night {
            Sprites.color(0xFFF8D2).withAlphaComponent(0.82).setFill()
            for (sx,sy) in [(0.12,0.14),(0.28,0.22),(0.46,0.11),(0.61,0.24),(0.88,0.17)] {
                NSBezierPath(ovalIn:NSRect(x:w*CGFloat(sx),y:h*CGFloat(sy),width:3.5,height:3.5)).fill()
            }
        } else {
            NSColor.white.withAlphaComponent(0.80).setFill()
            for (cx,cy,cs) in [(0.14,0.17,1.0),(0.44,0.12,0.82)] {
                let x0=w*CGFloat(cx),y0=h*CGFloat(cy),u=h*0.09*CGFloat(cs)
                NSBezierPath(ovalIn:NSRect(x:x0,y:y0+u*0.28,width:u*2.4,height:u*0.72)).fill()
                NSBezierPath(ovalIn:NSRect(x:x0+u*0.35,y:y0,width:u*1.05,height:u*0.92)).fill()
                NSBezierPath(ovalIn:NSRect(x:x0+u*1.0,y:y0-u*0.18,width:u*1.1,height:u*1.05)).fill()
            }
        }
        (night ? Sprites.color(0xFFFFF0) : Sprites.color(0xFFF2A8)).withAlphaComponent(0.28).setFill()
        NSBezierPath(ovalIn:NSRect(x:w*0.73-r*0.38,y:h*0.12-r*0.38,width:r*1.76,height:r*1.76)).fill()
        Sprites.color(night ? 0xFFFFF0 : 0xFFD700).setFill()
        NSBezierPath(ovalIn:NSRect(x:w*0.73,y:h*0.12,width:r,height:r)).fill()
        for j in 0..<18 {
            let x=CGFloat(j)*w/17-w*0.08,y=floor-h*(0.3+0.03*CGFloat(j%3))
            Sprites.color(night ? 0x247272 : 0x569F72).setFill()
            NSBezierPath(ovalIn:NSRect(x:x,y:y,width:w*0.17,height:h*0.42)).fill()
            Sprites.color(night ? 0x348A84 : 0x74B884).setFill()
            NSBezierPath(ovalIn:NSRect(x:x+w*0.02,y:y+h*0.02,width:w*0.09,height:h*0.14)).fill()
        }
        let topG=Sprites.color(night ? 0x2C4E4E : sunset ? 0x94C488 : 0xA2DA90)
        let botG=Sprites.color(night ? 0x1E383A : sunset ? 0x76A670 : 0x7CBA70)
        NSGradient(starting:topG,ending:botG)?.draw(in:NSRect(x:0,y:floor,width:w,height:max(1,h-floor)),angle:90)
        for j in 0..<27 {
            Sprites.color(0xE4C6A2).setFill(); NSRect(x:CGFloat(j)*w/26+1.5,y:floor-h*0.21,width:w*0.018,height:h*0.23).fill()
            Sprites.color(0xFFE4C4).setFill(); NSRect(x:CGFloat(j)*w/26,y:floor-h*0.21,width:w*0.018,height:h*0.23).fill()
        }
        Sprites.color(0xFFE4C4).setFill()
        NSRect(x:0,y:floor-h*0.15,width:w,height:h*0.037).fill()
        if let pet, Settings.get("focusMode") != "1" {
            let guest=AnimalArt.kinds.indices.filter { $0 != pet.kind && $0 != sibling?.kind }
            let phase=t.truncatingRemainder(dividingBy:45)
            if phase<23 && !guest.isEmpty {
                let x=w*(0.81+0.24*CGFloat(max(0,1-min(phase,23-phase)/3))),d=h*0.28
                let animal=Animal(kind:guest[Int(t/45)%guest.count])
                AnimalPortrait.draw(animal,mood:"happy",t:t,since:phase,box:NSRect(x:x-d/2,y:floor-h*0.13-d,width:d,height:d),twinkle:false)
            }
        }
        return night
    }
}
