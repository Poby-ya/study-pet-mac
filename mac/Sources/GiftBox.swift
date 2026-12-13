import Foundation

/// The receipt and the gift are immutable halves of the same atomic update. See GiftBox.cs.
final class GiftBox {
    static let slots = ["top","bottom","shoes","hat","head","ear","neck","badge","glasses","lamp","prop","cup","theme","wall"]
    struct Item {
        let slot: String, value: Int, title: String
        var key: String { slot + String(value) }
        var price: Int { LookShop.price(key) }
        var caption: String { "\(title)   ★\(price)" }
    }
    static let items: [String:Item] = {
        var all = [String:Item]()
        for s in Customization.categories where slots.contains(s.key) {
            for v in s.values where v > 0 {
                let name = s.art.first { $0["id"] as? Int == v }?["title"] as? String ?? Customization.baseTitle(s.key,v,girl:false)
                let item = Item(slot:s.key,value:v,title:name); all[item.key] = item
            }
        }
        return all
    }()
    private let channel: Room, me: String, changed: (String) -> Void
    private var watcher: Room?, shared = Set<String>(), sending = false, sharing = false, disposed = false, pending = ""
    private var revision = 0
    private static var held = 0
    private static var paid: Int { Int(Settings.get("giftSpent")) ?? 0 }
    static var spent: Int { paid + held }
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
        sent.values.reduce(0) { sum, purchases in sum + purchases.keys.reduce(0) { $0 + (items[$1]?.price ?? 0) } }
    }
    private func receive(_ tree: [String:Any]) {
        if disposed { return }
        revision = tree["revision"] as? Int ?? 0
        let sent = tree["sent"] as? [String:[String:String]] ?? [:]
        let received = tree["received"] as? [String:[String:String]] ?? [:]
        let keys = received.keys.filter { Self.items[$0] != nil }
        history = Dictionary(grouping:keys) { received[$0]?["box"] ?? "" }.values.map { group in
            let name = received[group[0]]?["name"] ?? ""
            return name + "  ·  " + group.compactMap { Self.items[$0]?.title }.joined(separator:", ")
        }
        let have = LookShop.owned(), added = keys.filter { !have.contains($0) }
        let paid = max(Self.paid,Self.total(sent)), refresh = paid != Self.paid || !added.isEmpty
        let own = LookShop.merge(Settings.get("lookOwn"),added.map { "~"+$0 }.joined(separator:","))
        do { try Settings.setMany(("giftSpent",String(paid)),("lookOwn",own)) }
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
        let add = LookShop.owned().filter { Self.items[$0] != nil && !shared.contains($0) }
        let prune = !Settings.get("soldLooks").isEmpty || playAward == "reset2000" && Settings.get("playReceipt") == PlayRecovery.key(me, playAward)
        let remove = prune ? shared.subtracting(LookShop.owned()).subtracting(receivedKeys) : Set<String>()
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
        let price = keys.reduce(0) { $0 + LookShop.price($1) }, before = Self.paid
        if price > AnimalShop.balance(minutes) { return "별이 부족해요." }
        sending = true; pending = Room.randomId(20); Self.held = price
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
