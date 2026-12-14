import AppKit

private final class GiftPreview: NSView {
    var friend = Look.parse("",girl:false)
    var item: GiftBox.Item? { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.frame(bounds, fill:PixelTheme.cream)
        guard let item else { return }
        let k=item.slot,v=item.value
        if k.hasPrefix("pet_"){
            if k=="pet_coat" {var a=Animal();a.kind=v-1;a.design=AnimalArt.kinds[a.kind].designs.count-1;AnimalPortrait.draw(a,mood:"idle",t:0,since:0,box:bounds)}
            else if k=="pet_spot"{AnimalRoomWindow.playIcon("draw").draw(in:bounds)}
            else{AnimalPortrait.drawIcon(String(k.dropFirst(4)),v,box:bounds)}
            return
        }
        if k=="view" {Sprites.drawWindow(88,56,sky:2,season:1,left:0,top:0,scale:1,scene:v);return}
        if k=="garden" || k=="fx"{AnimalRoomWindow.playIcon("draw").draw(in:bounds);return}
        let c = friend.customization?.copy() ?? Customization.legacy(friend)
        if c.slots[k] != nil {c.slots[k] = Customization.Choice(enabled:true,value:v)}
        if k=="top" || k=="tc" { c.slots["fabric"]?.enabled = false }
        if k=="bt"{c.slots["bottom"]?.enabled=false}
        let base=Look(girl:friend.girl,friend.hair,k=="hc" ? v : friend.hairColor,friend.top,k=="tc" ? v : friend.topColor,k=="bt" ? v : friend.bottom,k=="rb" ? v : friend.ribbon)
        var digits=Array(friend.extra)
        if k=="sl"{digits[3]=Character(String(v))}
        if k=="bg"{digits[6]=Character(String(v))}
        let look=c.legacyLook(base.withExtras(String(digits)).withAdditions(k=="rb" ? 1 : friend.additions)),scale:CGFloat=1.5
        if item.slot == "theme" {
            (c.themeColor("wall") ?? PixelTheme.paper).setFill(); bounds.fill()
            Customization.drawFloor(NSRect(x:0,y:bounds.height*0.75,width:bounds.width,height:bounds.height/4),scale,false,fill:c.themeColor("floor"),seam:c.themeColor("seam"))
        }
        if ["lamp","cup","prop","desk","pen","bg","bagShape","charm"].contains(item.slot) {
            Sprites.draw(.writeA,look,left:bounds.midX-30*scale,top:0,scale:scale,decor:Sprites.Decor(drink:.mug,seed:1))
        } else if c.slots[k] != nil, let grid = c.layers(k).first?.grid, !grid.isEmpty {
            Sprites.draw(layers:[Sprites.Layer(grid,0,0)],look,left:bounds.midX-CGFloat(grid[0].count)*scale/2,top:3,scale:scale)
        } else {
            Sprites.draw(layers:Sprites.visitor(look,.stand,alt:false),look,left:bounds.midX-CGFloat(16+Sprites.dx)*scale,top:8,scale:scale)
        }
    }
}

final class GiftWindow: NSWindow {
    private let balance: () -> Int
    private let deliver: @MainActor ([String]) async -> String
    private let recipient: String
    private let shop=NSScrollView(),scroll=NSScrollView(),label=PixelTheme.label("")
    private let confirm=ClosureButton("선물 보내기",kind:.primary) {}
    private var packed=[GiftBox.Item](), slot="top", sent=Set<String>()
    private var look:Look
    private(set) var busy = false
    init(_ friend:Member,balance:@escaping ()->Int,sent:Set<String> = [],send:@escaping @MainActor ([String]) async->String) {
        self.balance=balance;deliver=send;recipient=friend.name;look=friend.look;self.sent=sent
        let rect=NSRect(x:0,y:0,width:764,height:525)
        super.init(contentRect:rect,styleMask:[.titled,.closable],backing:.buffered,defer:false)
        isReleasedWhenClosed=false;dressPixel();title="선물하기 · 공부 친구"
        let page=PixelPage(frame:rect);contentView=page
        page.addSubview(PixelBoard(friend.name+"에게 선물하기",width:764,note:"담을 물건을 누르세요. 상자에서 다시 누르면 빠져요."))
        let cats=NSScrollView(frame:NSRect(x:10,y:80,width:142,height:420))
        let left=PixelPage(frame:NSRect(x:0,y:0,width:120,height:GiftBox.slots.count*35))
        for (i,key) in GiftBox.slots.enumerated() {
            let b=ClosureButton(GiftBox.category(key),kind:.chip){[weak self] in self?.slot=key; self?.refreshBox()}
            b.frame=NSRect(x:2,y:i*35,width:115,height:31);left.addSubview(b)
        }
        cats.documentView=left
        shop.frame=NSRect(x:155,y:80,width:370,height:380);scroll.frame=NSRect(x:535,y:110,width:220,height:345)
        for sc in [cats,shop,scroll]{sc.hasVerticalScroller=true;sc.drawsBackground=false;page.addSubview(sc)}
        let heading=PixelTheme.label("선물 상자");heading.frame=NSRect(x:550,y:80,width:200,height:28);page.addSubview(heading)
        label.frame=NSRect(x:155,y:465,width:370,height:40);page.addSubview(label)
        confirm.frame=NSRect(x:535,y:465,width:210,height:40);page.addSubview(confirm)
        confirm.runFromButton{[weak self] _ in self?.sendBox()}
        refreshBox();center()
    }
    required init?(coder:NSCoder){fatalError("not used")}
    private var total:Int {packed.reduce(0){$0+$1.price}}
    static func picture(_ it:GiftBox.Item,_ look:Look)->NSImage {
        NSImage(size:LookCell.picture,flipped:true){r in
            let v=GiftPreview(frame:r);v.item=it;v.friend=look;v.draw(r);return true
        }
    }
    static func grid(_ items:[GiftBox.Item],_ look:Look,_ note:(GiftBox.Item)->String,_ tap:@escaping(GiftBox.Item)->Void)->NSView {
        let grid=PixelPage(frame:NSRect(x:0,y:0,width:350,height:max(110,((items.count+2)/3)*115)))
        for (i,it) in items.enumerated() {
            let cell=LookCell(frame:NSRect(x:i%3*116,y:i/3*115,width:110,height:108))
            cell.image=picture(it,look);cell.note=note(it);cell.caption=it.title;cell.toolTip=it.caption
            cell.worn=cell.note=="✓ 담았어요";cell.run={tap(it)}
            grid.addSubview(cell)
        }
        return grid
    }
    private func refreshBox() {
        let options=GiftBox.items.values.filter{$0.slot==slot}.sorted{$0.value<$1.value}
        let old=shop.contentView.bounds.origin
        shop.documentView=Self.grid(options,look,{ it in
            if sent.contains(it.key){return "이미 보냄"}
            return packed.contains(where:{$0.key==it.key}) ? "✓ 담았어요" : "★ \(it.price)"
        }){ [weak self] it in
            guard let self,!busy,!sent.contains(it.key) else{return}
            if let i=packed.firstIndex(where:{$0.key==it.key}) {packed.remove(at:i)} else {packed.append(it)}
            refreshBox();shop.contentView.scroll(to:old)
        }
        label.attributedStringValue=PetText.starred("내 별 ★ \(balance())  ·  \(packed.count)개 ★ \(total)",font:PixelTheme.font(),color:PixelTheme.ink)
        confirm.isEnabled = !busy && total>0 && total<=balance()
        let list=PixelPage(frame:NSRect(x:0,y:0,width:195,height:max(220,packed.count*36)))
        for (i,it) in packed.enumerated() {
            let b=ClosureButton("× "+it.caption){[weak self] in self?.packed.remove(at:i);self?.refreshBox()}
            b.frame=NSRect(x:0,y:i*36,width:194,height:32);b.isEnabled = !busy;list.addSubview(b)
        }
        scroll.documentView=list
    }
    private func sendBox() {
        guard !busy else { return }
        let alert = PixelAlert(); alert.messageText = "\(recipient)에게 \(packed.count)개를 보낼까요?"
        alert.informativeText = packed.prefix(8).map { $0.caption }.joined(separator:"\n") + "\n내 별 ★\(total)이 차감돼요."
        alert.addButton(withTitle:"보내기"); alert.addButton(withTitle:"취소")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        busy = true; refreshBox(); standardWindowButton(.closeButton)?.isEnabled = false
        Task { @MainActor in
            let error = await deliver(packed.map(\.key))
            busy = false; standardWindowButton(.closeButton)?.isEnabled = true
            let result = PixelAlert(); result.messageText = error.isEmpty ? "선물 상자를 보냈어요." : error
            result.addButton(withTitle:"확인"); result.runModal()
            if error.isEmpty { close() } else { refreshBox() }
        }
    }
}
