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
        for k in worn(c, look) where price(k) > 0 && have.insert(k).inserted { own.append("~" + k) }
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
