import Foundation

/// Buying the character's looks with the pet's stars (user, 2026-12-09); see Windows LookShop. Keys: a customization slot
/// and its value (`hat12`) or `hc` hair colour, `tc` top colour, `bt` bottom, `rb` ribbon colour, `sl` sleeve, `bg` bag.
/// Setting `lookOwn`: `~key` given free (what was worn when buying began, `lookGranted` per device), `key` bought.
enum LookShop {
    static let parts: [(key: String, title: String, count: Int)] =
        [("hc", "머리색", Look.hairColors), ("tc", "상의 색", Look.topColors), ("bt", "하의", Look.bottoms), ("rb", "리본", Look.ribbons), ("sl", "소매", 4), ("bg", "가방 색", 4)]
    static func price(_ key: String) -> Int {
        guard let at = key.firstIndex(where: { $0.isNumber }), at != key.startIndex, let value = Int(key[at...]), value != 0 else { return 0 }
        let slot = String(key[..<at])
        if slot == "hair" || slot == "desk", !Customization.categories.first(where: { $0.key == slot })!.values.contains(value) { return 0 }
        return slot == "desk" || slot == "theme" ? 600 : ["hair", "top", "fabric", "bottom", "bottomDye", "shoes"].contains(slot) || parts.contains(where: { $0.key == slot }) ? 100 : 300
    }
    private static func entries(_ text: String) -> [String] { text.split(separator: ",").map(String.init) }
    private static func bare(_ e: String) -> String { e.hasPrefix("~") ? String(e.dropFirst()) : e }
    static func owned() -> Set<String> { Set(entries(Settings.get("lookOwn")).map(bare)) }
    static func spent() -> Int { spent(Settings.get("lookOwn")) }
    static func spent(_ own: String) -> Int { Set(entries(own).filter { !$0.hasPrefix("~") }).reduce(0) { $0 + price($1) } }
    static func worn(_ c: Customization, _ look: Look) -> [String] {
        var keys = Customization.categories.filter { c.on($0.key) }.map { $0.key + String(c.value($0.key)) }
        keys.append("hc\(look.hairColor)")
        if !c.on("bottom") { keys.append("bt\(look.bottom)") }
        if !c.on("fabric") || c.value("fabric") == 0 { keys.append("tc\(look.topColor)") }
        if look.additions & 1 != 0 { keys.append("rb\(look.ribbon)") }
        keys += ["sl\(look.sleeve)", "bg\(look.bag)"]
        return keys
    }
    /// Once per device: what is worn now becomes owned for free.
    static func grant(_ c: Customization, _ look: Look) {
        if Settings.get("lookGranted") == "1" { return }
        var own = entries(Settings.get("lookOwn")); var have = Set(own.map(bare))
        let temporary = Set(Wardrobe.rows.map{$0[0]}).union(Wardrobe.sold)
        for k in worn(c, look) where price(k) > 0 && !temporary.contains(k) && have.insert(k).inserted { own.append("~" + k) }
        try? Settings.setMany(("lookOwn", own.joined(separator: ",")), ("lookGranted", "1"))
    }
    /// Buys everything in keys not yet owned, if the stars cover all of it.
    static func buy(_ keys: [String], minutes: Int) -> Bool {
        let have = owned(); var add: [String] = []
        for k in keys where price(k) > 0 && !have.contains(k) && !add.contains(k) { add.append(k) }
        if add.reduce(0, { $0 + price($1) }) > AnimalShop.balance(minutes) { return false }
        if !add.isEmpty { try? Settings.set("lookOwn", (entries(Settings.get("lookOwn")) + add).joined(separator: ",")) }
        return true
    }
    /// Two devices' lists together: nothing either owns is lost (device sync).
    static func merge(_ a: String, _ b: String) -> String {
        let all = entries(a) + entries(b); let bought = Set(all.filter { !$0.hasPrefix("~") })
        var seen = Set<String>(); var out: [String] = []
        for e in all where (!e.hasPrefix("~") || !bought.contains(bare(e))) && seen.insert(e).inserted { out.append(e) }
        return out.joined(separator: ",")
    }
}

enum Wardrobe {
    static var now: Int { Int(Date().timeIntervalSince1970) }
    static var rows: [[String]] { Settings.get("rentals").components(separatedBy:"|").map{$0.components(separatedBy:":")}.filter{$0.count == 3} }
    static func pack(_ rows:[[String]]) -> String { rows.map{$0.joined(separator:":")}.joined(separator:"|") }
    static var sold: Set<String> { Set(Settings.get("soldLooks").split(separator:",").map(String.init)) }
    static var active: Set<String> { Set(rows.filter{(Int($0[1]) ?? 0) > now}.map{$0[0]}).subtracting(LookShop.owned()) }
    static func costume(_ k:String) -> Bool {
        let slot = String(k.prefix { !$0.isNumber })
        return Customization.categories.contains { $0.group == "character" && $0.key == slot }
    }
    static func title(_ key:String) -> String {
        if let item = GiftBox.items[key] { return item.title }
        let slot = String(key.prefix { !$0.isNumber })
        return (Customization.categories.first{$0.key==slot}?.title ?? LookShop.parts.first{$0.key==slot}?.title ?? slot) + " " + String(key.dropFirst(slot.count))
    }
    static func clean(_ look:Look) -> Look? {
        let unavailable = sold.union(rows.map{$0[0]}).subtracting(active).subtracting(LookShop.owned())
        if unavailable.isEmpty { return nil }
        let c = (look.customization ?? Customization.legacy(look)).copy()
        let bad = unavailable.intersection(LookShop.worn(c,look))
        if bad.isEmpty { return nil }
        for cat in Customization.categories where bad.contains(cat.key+String(c.value(cat.key))) {
            c.slots[cat.key] = Customization.Choice(enabled: !cat.optional,value:0)
        }
        func kept(_ key:String,_ v:Int) -> Int { bad.contains(key+String(v)) ? 0 : v }
        let extra = "0\(look.skin)0\(kept("sl",look.sleeve))\(look.leftHanded ? 1 : 0)0\(kept("bg",look.bag))\(look.additions & 1)"
        let base = Look(girl:look.girl,look.hair,kept("hc",look.hairColor),look.top,kept("tc",look.topColor),kept("bt",look.bottom),kept("rb",look.ribbon))
        return c.legacyLook(base.withExtras(extra))
    }
}
