import Foundation

/// The default mug and owned cups rotate; old desk drinks and friends' gifts never grant ownership.
enum DrinkCollection {
    static func current(_ look: Look) -> Int { guard let c = look.customization, c.on("cup") else { return 0 }; return c.value("cup") }
    static func choices(_ current: Int, owned: Set<String>) -> [Int] {
        let all = [0] + Customization.categories.first(where: { $0.key == "cup" })!.art.compactMap { $0["id"] as? Int }.sorted().filter { owned.contains("cup\($0)") }
        return all.count > 1 ? all.filter { $0 != current } : all
    }
    static func withCup(_ look: Look, _ value: Int) -> Look {
        let c = (look.customization ?? Customization.legacy(look)).copy()
        c.slots["cup"]!.enabled = value != 0
        c.slots["cup"]!.value = value
        return look.withCustomization(c)
    }
    static func kind(_ value: Int) -> Sprites.Drink {
        switch value { case 11: return .icedCoffee; case 12: return .can; case 13: return .beer; case 14: return .soju; default: return .mug }
    }
    static func hot(_ look: Look, _ drink: Sprites.Drink) -> Bool {
        let cup = current(look)
        return cup == 0 ? drink == .mug : [1, 7, 10].contains(cup)
    }
}
