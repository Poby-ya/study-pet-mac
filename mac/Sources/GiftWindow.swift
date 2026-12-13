import AppKit

private final class GiftPreview: NSView {
    var friend = Look.parse("",girl:false)
    var item: GiftBox.Item? { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        PixelTheme.frame(bounds, fill:PixelTheme.cream)
        guard let item else { return }
        let c = friend.customization?.copy() ?? Customization.legacy(friend)
        c.slots[item.slot] = Customization.Choice(enabled:true,value:item.value)
        if item.slot == "top" { c.slots["fabric"]?.enabled = false }
        let look = c.legacyLook(friend), scale: CGFloat = 3
        if item.slot == "theme" {
            (c.themeColor("wall") ?? PixelTheme.paper).setFill(); bounds.fill()
            Customization.drawFloor(NSRect(x:0,y:bounds.height*0.75,width:bounds.width,height:bounds.height/4),scale,false,fill:c.themeColor("floor"),seam:c.themeColor("seam"))
        }
        if ["lamp","cup","prop"].contains(item.slot) {
            Sprites.draw(.writeA,look,left:bounds.midX-30*scale,top:0,scale:scale,decor:Sprites.Decor(drink:.mug,seed:1))
        } else if item.slot == "wall", let grid = c.layers("wall").first?.grid {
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
    private let category = PixelPopUp(frame:.zero,pullsDown:false), shop = PixelPopUp(frame:.zero,pullsDown:false)
    private let preview = GiftPreview(frame:.zero)
    private let add = ClosureButton("상자에 담기") {}, confirm = ClosureButton("선물 보내기",kind:.primary) {}
    private let label = NSTextField(labelWithString:""), scroll = NSScrollView()
    private var options: [GiftBox.Item] = [], packed: [GiftBox.Item] = []
    private(set) var busy = false
    init(_ friend: Member, balance: @escaping () -> Int, send: @escaping @MainActor ([String]) async -> String) {
        self.balance = balance; deliver = send; recipient = friend.name
        let rect = NSRect(x:0,y:0,width:528,height:414)
        super.init(contentRect:rect,styleMask:[.titled,.closable],backing:.buffered,defer:false)
        title = "선물하기 · 공부 친구"; isReleasedWhenClosed = false; dressPixel()
        let page = PixelPage(frame:rect); contentView = page
        page.addSubview(PixelBoard(friend.name+"에게 선물하기",width:528,note:"물건을 골라 상자에 담아 보세요. 보내는 사람의 별로 구매해요."))
        func place(_ v: NSView, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            v.frame = NSRect(x:x,y:y,width:w,height:h); page.addSubview(v)
        }
        place(category,16,84,236,32); place(shop,16,124,236,32)
        place(preview,16,166,236,134); preview.friend = friend.look
        place(add,16,308,236,34); place(confirm,346,360,166,38)
        let heading = NSTextField(labelWithString:"선물 상자"); heading.font = PixelTheme.font(); heading.textColor = PixelTheme.ink
        place(NSImageView(image:AnimalRoomWindow.playIcon("draw")),270,84,32,32); place(heading,314,92,190,24)
        place(scroll,270,124,242,218); scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        place(label,16,370,320,26); label.font = PixelTheme.font(); label.textColor = PixelTheme.ink
        for slot in GiftBox.slots { category.addItem(withTitle:Customization.categories.first { $0.key == slot }!.title) }
        category.target = self; category.action = #selector(fillShop); shop.target = self; shop.action = #selector(refreshBox)
        add.runFromButton { [weak self] _ in
            guard let self, let item = self.preview.item else { return }
            self.packed.append(item); self.refreshBox()
        }
        confirm.runFromButton { [weak self] _ in self?.sendBox() }
        fillShop(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    @objc private func fillShop() {
        let slot = GiftBox.slots[category.indexOfSelectedItem]
        options = GiftBox.items.values.filter { $0.slot == slot }.sorted { $0.value < $1.value }
        shop.removeAllItems()
        for (i,item) in options.enumerated() { shop.addItem(withTitle:"\(i+1). " + item.caption) }
        shop.selectItem(at:0); shop.needsDisplay = true; refreshBox()
    }
    private var total: Int { packed.reduce(0) { $0+$1.price } }
    @objc private func refreshBox() {
        let item = options[shop.indexOfSelectedItem]; preview.item = item
        add.isEnabled = !busy && !packed.contains { $0.key == item.key }
        label.stringValue = "내 별 ★\(balance())   ·   합계 ★\(total)"
        confirm.isEnabled = !busy && total > 0 && total <= balance()
        let list = PixelPage(frame:NSRect(x:0,y:0,width:220,height:max(218,packed.count*36)))
        for (i,entry) in packed.enumerated() {
            let remove = ClosureButton(entry.caption+"  ·  빼기") { [weak self] in self?.packed.remove(at:i); self?.refreshBox() }
            let thumb = GiftPreview(frame:NSRect(x:0,y:i*36,width:42,height:32))
            thumb.bounds = NSRect(x:0,y:0,width:144,height:120); thumb.friend = preview.friend; thumb.item = entry; list.addSubview(thumb)
            remove.frame = NSRect(x:44,y:i*36,width:176,height:32); remove.isEnabled = !busy; list.addSubview(remove)
        }
        scroll.documentView = list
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
