import Foundation

enum DrinkCollectionSelfTest {
    static func run(_ check: (Bool, String) -> Void) {
        let plain = Look(girl: false, 0, 0, 0, 0, 0, 0)
        check(DrinkCollection.choices(13, owned: []) == [0], "drinks: an old or gifted drink never unlocks paid drinks")
        let owned: Set<String> = ["cup5", "cup13", "cup14", "cup999", "hat1"]
        check(DrinkCollection.choices(-1, owned: owned) == [0, 5, 13, 14], "drinks: default and all valid owned cups form the rotation")
        check(DrinkCollection.choices(13, owned: owned) == [0, 5, 14] && DrinkCollection.choices(0, owned: []) == [0], "drinks: avoid repeats when possible, retain the only free drink")
        let preview = DrinkCollection.withCup(plain, 13)
        check(DrinkCollection.current(preview) == 13 && DrinkCollection.current(plain) == 0 && owned.count == 5, "drinks: preview and rotation preserve the source look and ownership")
        for cup in 11...14 {
            let look = DrinkCollection.withCup(plain, cup), kind = DrinkCollection.kind(cup)
            check(LookShop.price("cup\(cup)") == 300 && Sprites.drinkArt(look, .mug) == Sprites.art("Drink\(kind.rawValue)"), "drinks: original drink is paid and previews in its own colours \(cup)")
        }
        for cup in [2, 3, 4, 5, 6, 8, 9, 11, 12, 13, 14] {
            let look = DrinkCollection.withCup(plain, cup)
            let layers = Sprites.compose(.writeA, look, decor: Sprites.Decor(drink: .mug))
            check(!DrinkCollection.hot(look, .mug) && !layers.contains { $0.grid == Sprites.art("SteamA") || $0.grid == Sprites.art("SteamB") }, "drinks: cold drinks do not steam \(cup)")
        }
        check(DrinkCollection.hot(plain, .mug) && !DrinkCollection.hot(plain, .icedCoffee) && DrinkCollection.hot(DrinkCollection.withCup(plain, 10), .mug), "drinks: hot defaults and cocoa steam; a friend's iced coffee stays cold")
    }
}
