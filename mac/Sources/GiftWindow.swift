import AppKit

final class GiftWindow: NSWindow {
    private let balance: () -> Int
    private let deliver: @MainActor ([String]) async -> String
    private let recipient: String
    private let shop=NSScrollView(),scroll=NSScrollView(),label=PixelTheme.label("")
    /// The friend as they are, with what is in the box put on (Windows: the same card).
    private let model=LookCell(frame:NSRect(x:535,y:110,width:220,height:130))
    private let confirm=ClosureButton("선물 보내기",kind:.primary) {}
    private var packed=[GiftBox.Item](), slot="top", sent=Set<String>()
    private var look:Look, pet:Animal?
    private var chips=[String:ClosureButton]()
    private(set) var busy = false
    init(_ friend:Member,balance:@escaping ()->Int,sent:Set<String> = [],send:@escaping @MainActor ([String]) async->String) {
        self.balance=balance;deliver=send;recipient=friend.name;look=friend.look;pet=friend.animal;self.sent=sent
        let rect=NSRect(x:0,y:0,width:764,height:525)
        super.init(contentRect:rect,styleMask:[.titled,.closable],backing:.buffered,defer:false)
        isReleasedWhenClosed=false;dressPixel();title="선물하기 · 공부 친구"
        let page=PixelPage(frame:rect);contentView=page
        page.addSubview(PixelBoard(friend.name+"에게 선물하기",width:764,note:"담을 물건을 누르세요. 상자에서 다시 누르면 빠져요."))
        let cats=NSScrollView(frame:NSRect(x:10,y:80,width:142,height:420))
        let left=PixelPage(frame:NSRect(x:0,y:0,width:120,height:GiftBox.slots.count*35))
        for (i,key) in GiftBox.slots.enumerated() {
            let b=ClosureButton(GiftBox.category(key),kind:.chip){[weak self] in self?.slot=key; self?.refreshBox()}
            b.frame=NSRect(x:2,y:i*35,width:115,height:31);left.addSubview(b);chips[key]=b
        }
        cats.documentView=left
        shop.frame=NSRect(x:155,y:80,width:370,height:380);scroll.frame=NSRect(x:535,y:246,width:220,height:210)
        model.caption=friend.name+"에게 입혀 보면";page.addSubview(model)
        for sc in [cats,shop,scroll]{sc.hasVerticalScroller=true;sc.autohidesScrollers=true;sc.drawsBackground=false;page.addSubview(sc)}
        let heading=PixelTheme.label("선물 상자");heading.frame=NSRect(x:550,y:80,width:200,height:28);page.addSubview(heading)
        label.frame=NSRect(x:155,y:465,width:370,height:40);page.addSubview(label)
        confirm.frame=NSRect(x:535,y:465,width:210,height:40);page.addSubview(confirm)
        confirm.runFromButton{[weak self] _ in self?.sendBox()}
        refreshBox();center()
    }
    required init?(coder:NSCoder){fatalError("not used")}
    private var total:Int {packed.reduce(0){$0+$1.price}}
    /// The friend's own character or pet with it on; a thing for the pet's room stands beside the pet (Windows: GiftWindow.Picture).
    static func picture(_ item: GiftBox.Item, _ look: Look, _ pet: Animal? = nil) -> NSImage {
        item.slot == "fx" ? StarShopWindow.picture(item.value - 1, LookCell.picture) : NSImage(size: LookCell.picture, flipped: true) { r in
            NSBezierPath(rect: r).addClip()
            draw(item, look, pet, r); return true
        }
    }
    private static func draw(_ item: GiftBox.Item, _ look: Look, _ pet: Animal?, _ r: NSRect) {
        let k = item.slot, v = item.value
        func box() {
            let icon = AnimalRoomWindow.playIcon("draw")
            icon.draw(in: NSRect(x: ((r.width - icon.size.width) / 2).rounded(.down), y: 3, width: icon.size.width, height: icon.size.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        if k == "pet_coat" {
            var a = Animal(); a.kind = v - 1; a.design = AnimalArt.kinds[a.kind].designs.count - 1
            AnimalPortrait.draw(a, mood: "idle", t: 0, since: 0, box: r)
        } else if k == "pet_spot" || k == "garden" { box() }
        else if k.hasPrefix("pet_") {
            let part = String(k.dropFirst(4))
            var friend = Animal(); friend.kind = 1
            if let pet { friend = pet }
            if Animal.roomSlots.contains(part) {
                AnimalPortrait.draw(friend.with(part, v), mood: "happy", t: 0, since: 99, box: NSRect(x: (r.width - r.height) / 2, y: 0, width: r.height, height: r.height), bowlOut: part == "bowl", twinkle: false)
            } else {
                AnimalPortrait.drawIcon(part, v, box: NSRect(x: 0, y: 0, width: r.width * 0.7, height: r.height))
                AnimalPortrait.draw(friend, mood: "happy", t: 0, since: 99, box: NSRect(x: r.width - r.height * 0.6, y: r.height * 0.4, width: r.height * 0.6, height: r.height * 0.6), bowlOut: false, twinkle: false)
            }
        } else if k == "view" { Sprites.drawWindow(88, 56, sky: 2, season: 1, left: 0, top: 0, scale: 1, scene: v) }
        else {
            let c = look.customization?.copy() ?? Customization.legacy(look)
            if c.slots[k] != nil { c.slots[k] = Customization.Choice(enabled: true, value: v) }
            if k == "top" || k == "tc" { c.slots["fabric"]?.enabled = false }
            if k == "bt" { c.slots["bottom"]?.enabled = false }
            func part(_ key: String, _ old: Int) -> Int { k == key ? v : old }
            let base = Look(girl: look.girl, look.hair, part("hc", look.hairColor), look.top, part("tc", look.topColor), part("bt", look.bottom), part("rb", look.ribbon))
            let shown = c.legacyLook(base.withExtras("0\(look.skin)0\(part("sl", look.sleeve))00\(part("bg", look.bag))\(k == "rb" ? 1 : look.additions & 1)"))
            if k == "theme" {
                (c.themeColor("wall") ?? PixelTheme.paper).setFill(); r.fill()
                Customization.drawFloor(NSRect(x: 0, y: r.height * 0.7, width: r.width, height: r.height * 0.3), 1, false, fill: c.themeColor("floor"), seam: c.themeColor("seam"))
            } else if k == "bubble" || k == "plate" { PetWindow.drawDisplayStyle(k, look: shown, in: r) }
            else if Customization.categories.contains(where: { $0.key == k && $0.group != "character" }), let grid = c.layers(k).first?.grid, let top = grid.first, !top.isEmpty {
                let size = max(1, min(r.width / CGFloat(top.count), r.height / CGFloat(grid.count)).rounded(.down))
                Sprites.draw(layers: [Sprites.Layer(grid, 0, 0)], shown, left: ((r.width - CGFloat(top.count) * size) / 2).rounded(.down), top: ((r.height - CGFloat(grid.count) * size) / 2).rounded(.down), scale: size)
            } else if ["desk", "bg", "cup", "lamp"].contains(k) {
                Sprites.draw(.writeA, shown, left: ((r.width - 60) / 2).rounded(.down), top: 5, scale: 1, decor: Sprites.Decor(drink: .mug, seed: 1))
            } else { AppearanceWindow.drawPortrait(r, shown, k) }
        }
    }
    static func grid(_ items:[GiftBox.Item],_ look:Look,_ pet:Animal?,_ note:(GiftBox.Item)->String,_ tap:@escaping(GiftBox.Item)->Void)->NSView {
        let grid=PixelPage(frame:NSRect(x:0,y:0,width:350,height:max(110,((items.count+2)/3)*115)))
        for (i,it) in items.enumerated() {
            let cell=LookCell(frame:NSRect(x:i%3*116,y:i/3*115,width:110,height:108))
            cell.make={picture(it,look,pet)};cell.note=note(it);cell.caption=it.title;cell.toolTip=it.caption
            cell.worn=cell.note=="✓ 담았어요";cell.run={tap(it)}
            grid.addSubview(cell)
        }
        return grid
    }
    private func refreshBox() {
        let options=GiftBox.items.values.filter{$0.slot==slot}.sorted{$0.value<$1.value}
        let old=shop.contentView.bounds.origin
        for (key,chip) in chips { chip.state = key == slot ? .on : .off }
        shop.documentView=Self.grid(options,look,pet,{ it in
            if sent.contains(it.key){return "이미 보냄"}
            return packed.contains(where:{$0.key==it.key}) ? "✓ 담았어요" : "★ \(it.price)"
        }){ [weak self] it in
            guard let self,!busy,!sent.contains(it.key) else{return}
            if let i=packed.firstIndex(where:{$0.key==it.key}) {packed.remove(at:i)} else {packed.append(it)}
            refreshBox();shop.contentView.scroll(to:old)
        }
        label.attributedStringValue=PetText.starred("내 별 ★ \(balance())  ·  \(packed.count)개 ★ \(total)",font:PixelTheme.font(),color:PixelTheme.ink)
        confirm.isEnabled = !busy && total>0 && total<=balance()
        let c=look.customization?.copy() ?? Customization.legacy(look)
        for x in packed where Customization.categories.contains(where:{$0.key==x.slot && $0.group=="character"}) {
            c.slots[x.slot]=Customization.Choice(enabled:true,value:x.value); if x.slot=="top" { c.slots["fabric"]?.enabled=false }
        }
        let shown=look.withCustomization(c)
        model.image=NSImage(size:NSSize(width:200,height:96),flipped:true){ r in AppearanceWindow.drawPortrait(r,shown,""); return true }
        model.note=packed.isEmpty ? "지금 모습" : "담은 것 \(packed.count)개"; model.needsDisplay=true
        let list=PixelPage(frame:NSRect(x:0,y:0,width:195,height:max(206,packed.count*36)))
        for (i,it) in packed.enumerated() {
            let b=ClosureButton("× "+it.caption){[weak self] in self?.packed.remove(at:i);self?.refreshBox()}
            b.frame=NSRect(x:0,y:i*36,width:194,height:32);b.isEnabled = !busy;list.addSubview(b)
        }
        scroll.documentView=list
    }
    func browse(_ key:String) { slot=key;refreshBox() } // the self-test's shelf
    private func sendBox() {
        guard !busy else { return }
        let alert = PixelAlert(); alert.messageText = "\(recipient)에게 \(packed.count)개를 보낼까요?"
        alert.informativeText = packed.prefix(8).map { $0.caption }.joined(separator:"\n") + "\n내 별 ★ \(PetText.grouped(balance())) → ★ \(PetText.grouped(balance()-total))"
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
