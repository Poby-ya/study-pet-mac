import Foundation

enum Delivery {
    static var pending = ""
    static func key(_ device:String) -> String { "post"+device+"-cheer" }
    static func next(_ device:String,_ price:Int) -> Int { (Extras.map(Settings.get("expenses"))[key(device)] ?? 0) + price }
    @discardableResult static func recover(_ counters:[String:Any]) throws -> Bool {
        var expenses = Extras.map(Settings.get("expenses")), changed = false
        for (device,raw) in counters {
            guard let total = raw as? Int, total > 0, total <= 100000000 else { continue }
            if pending == device+"-"+String(total) { Extras.held = 0 }
            if total > expenses[key(device),default:0] { expenses[key(device)] = total; changed = true }
        }
        if changed { try Settings.set("expenses",Extras.pack(expenses)) }
        return changed
    }
    static func food(_ kind:String) -> String {
        ["f1":"FishBun","f2":"Tangerine","f3":"Cookie","f4":"Sandwich"][kind] ?? ""
    }
    static func accept(_ p:Poke) -> Bool {
        if p.delivery.isEmpty { return true }
        let now = Wardrobe.now
        var seen = Extras.map(Settings.get("seenDelivery")).filter { $0.value >= now-8*86400 }
        if seen[p.receipt] != nil { return false }
        seen[p.receipt] = now
        var changes = [("seenDelivery",Extras.pack(seen))]
        if ["c1","c2","c3"].contains(p.delivery) { changes.append(("cheer",String(p.delivery.dropFirst())+":"+String(now+3600))) }
        do { try Settings.setMany(changes:changes); return true } catch { return false }
    }
}
