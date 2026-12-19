import Foundation

/// The receipt and the gift are immutable halves of the same atomic update. See GiftBox.cs.
final class GiftBox {
    static let petNames=["hat":"모자","neck":"목 장식","bed":"방석","bowl":"밥그릇","house":"집","wall":"벽지","floor":"바닥","win":"창문","toy":"장난감","tag":"팻말","furn":"가구","coat":"털","spot":"자리","rug":"러그","terrace":"야외 가구"]
    static let slots: [String] = { // in steps: Xcode 16 gives up on it as one expression
        let looks: [String] = Customization.categories.map { $0.key }.filter { $0 != "top" }
        let parts: [String] = LookShop.parts.map { $0.key }, pets: [String] = petNames.keys.sorted().map { "pet_" + $0 }
        let all: [String] = ["top"] + looks + parts + ["view", "fx", "garden"] + pets
        return all.filter { slot in items.values.contains { $0.slot == slot } }
    }()
    static func category(_ slot:String)->String {
        if slot.hasPrefix("pet_") {return "펫 "+(petNames[String(slot.dropFirst(4))] ?? "가구")}
        if let name=["view":"창밖","fx":"상점","garden":"테라스"][slot] {return name}
        return Customization.categories.first{$0.key==slot}?.title ?? LookShop.parts.first{$0.key==slot}?.title ?? slot
    }
    static func lookGift(_ k:String)->Bool { !k.hasPrefix("pet_") && !k.hasPrefix("fx") && k != "garden1" }
    static func have()->Set<String> {
        var h=LookShop.owned();h.formUnion(AnimalShop.owned().map{"pet_"+$0});h.formUnion(Settings.get("tickets").components(separatedBy:","))
        if Extras.owns("terrace"){h.insert("garden1")};return h
    }
    private var receipts=[String:[String:String]]()
    func sent(_ id:String)->Set<String>{Set((receipts[id] ?? [:]).keys)}
    struct Item {
        let slot: String, value: Int, title: String
        var key: String { slot + String(value) }
        var cost=0
        var price: Int { cost>0 ? cost : LookShop.price(key) }
        var caption: String { "\(title)   ★\(price)" }
    }
    static let items: [String:Item] = {
        var all = [String:Item]()
        for s in Customization.categories {
            for v in s.values where v > 0 {
                let name = s.art.first { $0["id"] as? Int == v }?["title"] as? String ?? Customization.baseTitle(s.key,v,girl:false)
                let item = Item(slot:s.key,value:v,title:name); all[item.key] = item
            }
        }
        for p in LookShop.parts {for v in 1..<p.count {
            all[p.key+String(v)]=Item(slot:p.key,value:v,title:Customization.baseTitle(p.key,v,girl:false))
        }}
        for i in 11..<Extras.views.count {all["view"+String(i)]=Item(slot:"view",value:i,title:Extras.views[i])}
        for p in AnimalArt.items {all["pet_"+p.slot+String(p.id)]=Item(slot:"pet_"+p.slot,value:p.id,title:p.title,cost:p.price)}
        for (i,title) in Extras.effects.enumerated(){all["fx"+String(i+1)]=Item(slot:"fx",value:i+1,title:title,cost:Extras.cost(i))}
        all["garden1"]=Item(slot:"garden",value:1,title:"펫 방 테라스",cost:5000)
        return all.filter{$0.value.price>0}
    }()
    private let channel: Room, me: String, changed: (String) -> Void
    private var watcher: Room?, shared = Set<String>(), sending = false, sharing = false, disposed = false, pending = ""
    private var revision = 0
    private static var held = 0
    private static var paid: Int { Int(Settings.get("giftSpent")) ?? 0 }
    static var spent: Int { paid + held }
    private(set) var receivedNames=[String:String]()
    private(set) var history: [String] = []
    private(set) var ready = false
    private(set) var playAward = ""
    private(set) var receivedKeys: [String] = []
    init(_ channel: Room, _ me: String, _ changed: @escaping (String) -> Void) {
        self.channel = channel; self.me = me; self.changed = changed
        watcher = channel.watchTree("giftBoxes/"+me) { [weak self] in self?.receive($0) }
    }
    func dispose() { disposed = true; watcher?.dispose() }
    static func total(_ sent: [String:[String:String]]) -> Int {
        var sum=0
        for batch in sent.values {for (key,box) in batch {if let it=items[key] {sum += box.hasPrefix("P19V") ? it.price : LookShop.legacyPrice(key)}}}
        return sum
    }
    private func receive(_ tree: [String:Any]) {
        if disposed { return }
        revision = tree["revision"] as? Int ?? 0
        let sent = tree["sent"] as? [String:[String:String]] ?? [:]
        receipts=sent
        let received = tree["received"] as? [String:[String:String]] ?? [:]
        let keys = received.keys.filter { Self.items[$0] != nil }
        receivedNames=Dictionary(uniqueKeysWithValues:keys.map{($0,received[$0]?["name"] ?? "")})
        history = Dictionary(grouping:keys) { received[$0]?["box"] ?? "" }.values.map { group in
            let name = received[group[0]]?["name"] ?? ""
            return name + "  ·  " + group.compactMap { Self.items[$0]?.title }.joined(separator:", ")
        }
        let have = Self.have(), added = keys.filter { !have.contains($0) }
        let paid = max(Self.paid,Self.total(sent))
        var refresh = paid != Self.paid || !added.isEmpty
        let own = LookShop.merge(Settings.get("lookOwn"),added.filter(Self.lookGift).map { "~"+$0 }.joined(separator:","))
        var pets=Set(Settings.get("petGifts").split(separator:",").map(String.init)), tickets=Set(Settings.get("tickets").split(separator:",").map(String.init))
        var passes=Extras.map(Settings.get("passes"))
        for k in added { if k.hasPrefix("pet_") {pets.insert(String(k.dropFirst(4)))} else if k.hasPrefix("fx"){tickets.insert(k)} else if k=="garden1"{passes["terrace"]=0} }
        do { if try Delivery.recover(tree["deliveries"] as? [String:Any] ?? [:]) { refresh = true }; try Settings.setMany(("giftSpent",String(paid)),("lookOwn",own),("petGifts",pets.sorted().joined(separator:",")),("tickets",tickets.sorted().joined(separator:",")),("passes",Extras.pack(passes))) }
        catch { ready = false; return }
        if !pending.isEmpty && sent.values.contains(where:{ $0.values.contains(pending) }) { Self.held = 0 }
        let award = tree["play1213"] as? String ?? "", newAward = award != playAward
        playAward = award; receivedKeys = keys
        shared = Set((tree["owned"] as? [String:Any] ?? [:]).keys)
        ready = true; shareOwned()
        if refresh || newAward { changed(added.first.flatMap { received[$0]?["name"] } ?? "") }
    }
    func shareOwned() {
        guard ready, !sharing, !disposed else { return }
        let add = Self.have().filter { Self.items[$0] != nil && !shared.contains($0) }
        let prune = !Settings.get("soldLooks").isEmpty || playAward == "reset2000" && Settings.get("playReceipt") == PlayRecovery.key(me, playAward)
        let remove = prune ? shared.subtracting(Self.have()).subtracting(receivedKeys) : Set<String>()
        if add.isEmpty && remove.isEmpty { return }
        sharing = true
        Task { @MainActor in
            defer { sharing = false }
            var patch = [String:Any]()
            for k in add { patch["giftBoxes/\(me)/owned/\(k)"] = true }
            for k in remove { patch["giftBoxes/\(me)/owned/\(k)"] = NSNull() }
            do { try await channel.patchTree(patch); shared.formUnion(add); shared.subtract(remove) } catch { /* retry on next presence */ }
        }
    }
    static func pack(_ room: String, _ me: String, _ to: String, _ name: String, _ box: String, _ keys: [String], _ revision: Int) -> [String:Any] {
        var patch: [String:Any] = ["giftBoxes/\(me)/revision":revision+1]
        for key in keys {
            patch["giftBoxes/\(me)/sent/\(to)/\(key)"] = box
            patch["giftBoxes/\(to)/received/\(key)"] = ["from":me,"name":name,"room":room,"box":box]
        }
        return patch
    }
    @MainActor func send(_ room: Room, _ to: String, _ name: String, _ keys: [String], _ minutes: Int) async -> String {
        guard ready, !disposed, !sending, Self.held == 0, to != me, !keys.isEmpty, Set(keys).count == keys.count,
              keys.allSatisfy({ Self.items[$0] != nil }) else { return "선물 상자를 다시 확인해 주세요." }
        let price = keys.reduce(0) { $0 + (Self.items[$1]?.price ?? 0) }, before = Self.paid
        if price > AnimalShop.balance(minutes) { return "별이 부족해요." }
        sending = true; pending = "P19V"+Room.randomId(16); Self.held = price
        defer { Self.held = 0; pending = ""; sending = false; if !disposed { changed("") } }
        do {
            let prior = revision
            try await room.patchTree(Self.pack(room.channelId,me,to,name,pending,keys,prior))
            revision = max(revision,prior+1)
            if Self.paid < before+price { try Settings.set("giftSpent",String(before+price)) }
            return ""
        } catch { return Self.held == 0 ? "" : "전송을 확인하지 못했어요. 이미 가진 물건이 있거나 연결이 끊겼을 수 있어요." }
    }
}
