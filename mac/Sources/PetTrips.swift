import AppKit
import UniformTypeIdentifiers

/// Same compact tour and album records as Sources/PetTrips.cs. Photos keep the coat at departure.
enum PetTrips {
    static let places = ["벚꽃 공원","바닷가","눈꽃 온천","놀이공원","동네 빵집","야간 열차","한옥 마을","우주 정거장"]
    static let weather = ["맑음","비","눈","반딧불"]
    // Every one of the twelve feelings opens one of the four special columns; the first four keep their own (Windows: Column).
    static let moods = ["들뜬 기분","불타는 기분","차분한 기분","몽글한 기분"]
    static let column = [0,1,2,3,2,3,2,0,1,3,1,0] // feeling id-1 → column
    static let poses = ["기념사진","재롱","신나는 날","낮잠"]
    static let views = [7,16,18,17,2,11,12,10,0,8,6,15]
    static let hats = [49,50,57,54,53,58,52,55,49,56,57,54]
    static let necks = [25,26,30,31,28,32,27,29,25,26,30,29]
    static let beds = [19,20,23,22,21,25,24,22,24,19,23,22]
    static let seasons = [0,1,3,1,2,2,0,3,0,1,3,2]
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
        scene(g,rect,i)
        figures(g,rect,a,i)
    }
    private static func scene(_ g:CGContext,_ rect:NSRect,_ i:Int) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        rect.clip()
        g.translateBy(x:rect.minX,y:rect.minY)
        g.scaleBy(x:rect.width/96,y:rect.height/64)
        let d=i/4,k=i%4
        let sky = [3,5,7,11].contains(d) ? 0 : [2,1,3,0][k]
        Sprites.drawWindow(96,64,sky:sky,season:seasons[d],left:0,top:0,scale:1,scene:views[d],drift:i*3)
        if d>=8 { Sprites.drawWeather(96,64,weather:d-8,kind:0,phase:0,t:1,left:0,top:0,scale:1) }
        if d==10 { Sprites.drawParticles(96,64,sky:sky,season:3,t:1,left:0,top:0,scale:1) }
    }
    private static func figures(_ g:CGContext,_ rect:NSRect,_ a:Animal,_ i:Int) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        rect.clip()
        g.translateBy(x:rect.minX,y:rect.minY)
        g.scaleBy(x:rect.width/96,y:rect.height/64)
        let d=i/4,k=i%4
        var pet=Animal(kind:a.kind,design:a.design,hat:hats[d],neck:necks[d],bed:beds[d])
        if d==4 { pet.house=16 }
        if d==7 { pet.house=18 }
        let pose=["idle","trick","happy","sleep"][k]
        AnimalPortrait.draw(pet,mood:pose,t:1.2+Double(k)*0.6,since:0.4,box:NSRect(x:k%2==0 ? 15 : 36,y:12,width:48,height:48),twinkle:false)
        let slot=d==1 ? "toy" : d==5 ? "bowl" : "furn"
        let id=[5,9,12,14,8,19,7,10,13,11,12,10][d]
        AnimalPortrait.drawIcon(slot,id,box:NSRect(x:k%2==0 ? 62 : 13,y:32,width:21,height:24),stand:true)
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
        Sprites.color(night ? 0x2E3A66 : sunset ? 0xFFDAB9 : 0xC4E4F3).setFill()
        NSRect(x:0,y:0,width:w,height:h).fill()
        Sprites.color(night ? 0xFFFFF0 : 0xFFD700).setFill()
        NSBezierPath(ovalIn:NSRect(x:w*0.73,y:h*0.12,width:h*0.09,height:h*0.09)).fill()
        Sprites.color(night ? 0x008080 : 0x569F72).setFill()
        for j in 0..<18 {
            let x=CGFloat(j)*w/17-w*0.08,y=floor-h*(0.3+0.03*CGFloat(j%3))
            NSBezierPath(ovalIn:NSRect(x:x,y:y,width:w*0.17,height:h*0.42)).fill()
        }
        Sprites.color(night ? 0x2F4F4F : sunset ? 0x8FBC8F : 0x9CD391).setFill()
        NSRect(x:0,y:floor,width:w,height:h-floor).fill()
        Sprites.color(0xFFE4C4).setFill()
        for j in 0..<27 { NSRect(x:CGFloat(j)*w/26,y:floor-h*0.21,width:w*0.018,height:h*0.23).fill() }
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
