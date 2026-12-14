import AppKit
import CryptoKit

/// My desk pet (2026-12-05), as settings, the room and the pet room know it (Windows: Animals.cs).
/// Not the desk window (PetWindow, the app's old "pet"): in code this one is the Animal.
struct Animal {
    var kind = 0
    var design = 0
    var name = ""
    var fedAt: Int64 = 0 // Unix seconds; hunger and the meal everyone sees come from it
    var hat = 0, neck = 0, bed = 0, bowl = 0 // 0: none. What it wears up close (the pet room, a friend's 펫 크게 보기)
    var desk = [0, 0, 0, 0] // and at the desk, slot by slot (user, 2026-12-05: some like the mini bare, or dressed differently)
    var house = 0           // up close only, behind it (user, 2026-12-06): the desk keeps its cushion
    /// The pet room's own look (2026-12-07): wall, floor, window, toy, name tag. The room's, not the pet's: kept in
    /// "animalRoom" beside the pet, on my screens only. It is never part of code or data(), so no friend's room rules see it.
    var room = Array(repeating: 0, count: Animal.decorSlots.count)
    static let decorSlots = ["wall", "floor", "win", "toy", "tag", "furn", "rug", "terrace"]

    static let slots = ["hat", "neck", "bed", "bowl"]
    /// What the pet room dresses up close: the desk's slots and the house.
    static let roomSlots = ["hat", "neck", "bed", "bowl", "house"]
    static let nameLength = 8
    func wear(_ slot: String, desk forDesk: Bool = false) -> Int {
        if forDesk { return Self.slots.firstIndex(of: slot).map { desk[$0] } ?? 0 }
        switch slot { case "hat": return hat; case "neck": return neck; case "bed": return bed; case "bowl": return bowl; case "house": return house; default: return Self.decorSlots.firstIndex(of: slot).map { room[$0] } ?? 0 }
    }
    func with(_ slot: String, _ id: Int, desk forDesk: Bool = false) -> Animal {
        var copy = self
        if forDesk { if let i = Self.slots.firstIndex(of: slot) { copy.desk[i] = id }; return copy }
        if let r = Self.decorSlots.firstIndex(of: slot) { copy.room[r] = id; return copy }
        switch slot { case "hat": copy.hat = id; case "neck": copy.neck = id; case "bed": copy.bed = id; case "bowl": copy.bowl = id; case "house": copy.house = id; default: break }
        return copy
    }
    /// As the desk draws it: in its desk outfit.
    var atDesk: Animal { var copy = self; copy.hat = desk[0]; copy.neck = desk[1]; copy.bed = desk[2]; copy.bowl = desk[3]; return copy }
    mutating func matchDeskOutfit() { desk = [hat, neck, bed, bowl] }
    var art: AnimalArt.Kind { AnimalArt.kinds[kind] }
    var title: String { art.designs[design].title }
    /// "갈색 병아리", not "갈색 병아리 병아리": the design's name already ends with the kind's in most cases.
    var fullTitle: String { title.hasSuffix(art.title) ? title : title + " " + art.title }
    var sound: String { art.sound }

    /// 0 full (fed under 8 hours ago), 1 fine, 2 hungry (a day or more): a lying pet and an empty bowl. Never worse.
    func hunger(_ now: Int64) -> Int { now - fedAt < 8 * 3600 ? 0 : now - fedAt < 24 * 3600 ? 1 : 2 }
    /// How full, 1 just fed to 0 a day later, for the pet room's bar.
    func fullness(_ now: Int64) -> Double { max(0, min(1, 1 - Double(now - fedAt) / (24 * 3600))) }

    // Settings: "kind|design|fedAt|hat,neck,bed,bowl[,house]/the same at the desk|name" (the name last: it may hold anything but a line break).
    // The house is a fifth value only when there is one; versions before it read the first four.
    var code: String {
        [String(kind), String(design), String(fedAt), ([hat, neck, bed, bowl] + (house != 0 ? [house] : [])).map(String.init).joined(separator: ",") + "/" + desk.map(String.init).joined(separator: ","), name].joined(separator: "|")
    }
    static func parse(_ code: String) -> Animal? {
        let parts = code.split(separator: "|", maxSplits: 4, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 5, let kind = Int(parts[0]), let design = Int(parts[1]), let fed = Int64(parts[2]) else { return nil }
        func outfit(_ text: String, _ n: Int) -> [Int] { Array((text.split(separator: ",", omittingEmptySubsequences: false).map { Int($0) ?? 0 } + Array(repeating: 0, count: n)).prefix(n)) }
        let outfits = parts[3].split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        let wear = outfit(outfits[0], 5)
        return valid(Animal(kind: kind, design: design, name: parts[4], fedAt: fed, hat: wear[0], neck: wear[1], bed: wear[2], bowl: wear[3],
                            desk: outfits.count > 1 ? outfit(outfits[1], 4) : Array(wear.prefix(4)), house: wear[4]))
    }

    /// rooms/<room>/pets/<uid>, what friends draw. `house` only when there is one (rooms whose rules predate it refuse it).
    func data() -> [String: Any] {
        var wear: [String: Any] = ["hat": hat, "neck": neck, "bed": bed, "bowl": bowl]
        if house != 0 { wear["house"] = house }
        return ["v": 1, "kind": kind, "design": design, "name": name, "fedAt": fedAt, "wear": wear,
                "desk": Dictionary(uniqueKeysWithValues: zip(Self.slots, desk))]
    }
    static func fromData(_ data: Any?) -> Animal? {
        guard let d = data as? [String: Any] else { return nil }
        func num(_ m: [String: Any], _ key: String) -> Int64 { (m[key] as? NSNumber)?.int64Value ?? 0 }
        let wear = d["wear"] as? [String: Any] ?? [:]
        let desk = d["desk"] as? [String: Any] ?? wear
        return valid(Animal(kind: Int(num(d, "kind")), design: Int(num(d, "design")), name: d["name"] as? String ?? "", fedAt: num(d, "fedAt"),
                            hat: Int(num(wear, "hat")), neck: Int(num(wear, "neck")), bed: Int(num(wear, "bed")), bowl: Int(num(wear, "bowl")),
                            desk: slots.map { Int(num(desk, $0)) }, house: Int(num(wear, "house"))))
    }
    /// A pet from someone else (a newer version, a hand-edited file) that this version can't draw is dropped, or the unknown piece is.
    private static func valid(_ given: Animal) -> Animal? {
        guard given.kind >= 0, given.kind < AnimalArt.kinds.count, given.design >= 0, given.design < AnimalArt.kinds[given.kind].designs.count else { return nil }
        var a = given
        for slot in slots { for forDesk in [false, true] where a.wear(slot, desk: forDesk) != 0 && AnimalArt.item(slot, a.wear(slot, desk: forDesk)) == nil { a = a.with(slot, 0, desk: forDesk) } }
        if a.house != 0 && AnimalArt.item("house", a.house) == nil { a.house = 0 }
        a.name = a.name.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: "")
        if a.name.utf16.count > nameLength { a.name = String(decoding: Array(a.name.utf16.prefix(nameLength)), as: UTF16.self) } // as Windows counts
        return a
    }

    // ---- At the desk ------------------------------------------------------------------------

    /// The pet's frame at Unix time t (the same on every screen; quarter seconds, as the desk draws).
    /// mode 0 at the desk while I study, 1 asleep beside me while I rest, 2 walking with me.
    static func frame(_ t: Double, seed: Int, mode: Int, sinceFed: Double, sincePat: Double, hungry: Bool, focus: Bool) -> String {
        let q = Int64((t * 4).rounded(.down))
        if mode == 2 { return q % 2 == 0 ? "walkA" : "walkB" }
        if sinceFed >= 0 && sinceFed < 4 { return q % 2 == 0 ? "eatA" : "eatB" }
        if sincePat >= 0 && sincePat < 1.5 { return "happy" }
        if mode == 1 { return q / 4 % 2 == 0 ? "sleepA" : "sleepB" }
        if hungry { return "lie" }
        let s = Double(q) / 4
        if (s + Double(seed) * 1.7).truncatingRemainder(dividingBy: 4.5) < 0.25 { return "blink" }
        if !focus && (s + Double(seed) * 7.3).truncatingRemainder(dividingBy: 55) < 2.5 { return q / 2 % 2 == 0 ? "actA" : "actB" }
        return "sit"
    }
    /// Where it is too: now and then (every 80 s) it walks a few steps left, sits a moment facing me and walks
    /// back (user, 2026-12-05). Not asleep, hungry, eating or in focus mode. dx in desk units (≤ 0); left: mirrored.
    static func pose(_ t: Double, seed: Int, mode: Int, sinceFed: Double, sincePat: Double, hungry: Bool, focus: Bool) -> (frame: String, dx: Int, left: Bool) {
        let shown = Animal.frame(t, seed: seed, mode: mode, sinceFed: sinceFed, sincePat: sincePat, hungry: hungry, focus: focus)
        if mode != 0 || focus || hungry || shown.hasPrefix("eat") { return (shown, 0, false) }
        let walk = stroll(t, seed: seed)
        let q = Int64((t * 4).rounded(.down))
        let walking = walk.walking && shown != "happy"
        return (walking ? (q % 2 == 0 ? "walkA" : "walkB") : shown, walk.dx, walking && walk.left)
    }
    /// A pat's hearts, `since` seconds after it (gone at 1.5 s), as centres in desk pixels from over its head: the big
    /// one pops (small for a blink) and rises a pixel at a time, and a small one floats off each side. Windows matches.
    static func patHearts(_ since: Double) -> [(x: Int, y: Int, big: Bool)] {
        guard since >= 0 && since < 1.5 else { return [] }
        var hearts = [(x: 0, y: -Int((since * 3).rounded(.down)), big: since >= 0.12)]
        for (start, side) in [(0.2, -1), (0.45, 1)] {
            let s = since - start
            if s >= 0 && s < 0.9 { hearts.append((side * (5 + Int((s * 3).rounded(.down))), 2 - Int((s * 8).rounded(.down)), false)) }
        }
        return hearts
    }
    /// Pats in a row (each within 2 s of the last) that make it do its trick, for 2 s.
    static let trickPats = 3
    /// 4 s out at 3 units a second, 1 s there, 4 s back. floor(x + 0.5), as Windows and the web round.
    static func stroll(_ t: Double, seed: Int) -> (dx: Int, walking: Bool, left: Bool) {
        let u = ((t + Double(seed) * 13.7).truncatingRemainder(dividingBy: 80) + 80).truncatingRemainder(dividingBy: 80)
        if u < 4 { return (-Int((u * 3 + 0.5).rounded(.down)), true, true) }
        if u < 5 { return (-12, false, false) }
        if u < 9 { return (-Int(((9 - u) * 3 + 0.5).rounded(.down)), true, false) }
        return (0, false, false)
    }
    /// The dearest things twinkle now and then: 0 not now, else the twinkle's frame (1 big, 2 small).
    /// Neighbouring desk pets meet now and then (user, 2026-12-09; my screen only, never in focus mode). Pair p (the left
    /// pet's column) starts every 150 s, 50 s after pair p − 1: 3 s toward each other (left +27, right −12), 2.5 s
    /// greeting, 3 s back. Kind 0 nose to nose with a heart, 1 both hop. Frame "" outside a meeting (Windows: Meet).
    static let meetEvery = 150.0, meetWalk = 3.0, meetGreet = 2.5
    static func meet(_ t: Double, pair: Int) -> (leftDx: Int, rightDx: Int, frame: String, kind: Int, back: Bool) {
        let at = t + Double(pair) * 50, cycle = (at / meetEvery).rounded(.down), u = at - cycle * meetEvery
        let kind = (Int(cycle) % 6 + 6) % 6, q = Int64((t * 4).rounded(.down))
        let reach: Double, frame: String
        var back = false
        if u < meetWalk { reach = u / meetWalk; frame = q % 2 == 0 ? "walkA" : "walkB" }
        else if u < meetWalk + meetGreet { reach = 1; frame = kind == 0 ? (q / 2 % 2 == 0 ? "actA" : "actB") : "happy" }
        else if u < meetWalk * 2 + meetGreet { reach = (meetWalk * 2 + meetGreet - u) / meetWalk; frame = q % 2 == 0 ? "walkA" : "walkB"; back = true }
        else { return (0, 0, "", 0, false) }
        return (Int((reach * 27 + 0.5).rounded(.down)), -Int((reach * 12 + 0.5).rounded(.down)), frame, kind, back)
    }
    static func twinkle(_ t: Double, seed: Int) -> Int {
        let q = Int64((t * 4).rounded(.down))
        return (Double(q) / 4 + Double(seed) * 0.9).truncatingRemainder(dividingBy: 6) < 0.5 ? (q % 2 == 0 ? 1 : 2) : 0
    }
    var sparkles: Bool { Self.slots.contains { wear($0) != 0 && AnimalArt.item($0, wear($0))?.sparkle == true } }

    // ---- Context-aware pet lines (up close & desk feedback, matching Animals.cs) ------------
    private static let hungryLines = [
        "배고파아… 밥 줘…",
        "꼬르륵… 밥 언제 와?",
        "{sound}… 기운이 없어…",
    ]
    private static let fullLines = [
        "배 빵빵해 ! 헤헤",
        "{sound} ! 잘 먹었습니다 !",
        "배부르니까 졸려…",
        "밥 먹었으니까 놀자 !",
        "{sound} ! 기분 좋아 !",
    ]
    private static let idleLines = [
        "{sound} ! 불렀어?",
        "오늘도 같이 공부하자 !",
        "나 여기 있어 !",
        "{sound} ! 쓰다듬어 줘 !",
        "심심해… 놀아 줘 !",
    ]
    private static let patLines = [
        "헤헤, 좋아 !",
        "{sound} ! 더 해 줘, 더 !",
        "기분 좋아…",
        "거기 거기 !",
    ]
    private static let trickLines = [
        "짠 ! 나 잘했지?",
        "{sound} ! 봤어? 봤어?",
        "한 번 더 할까?",
    ]
    private static let mealLines = [
        "냠냠, 잘 먹었습니다 !",
        "{sound} ! 맛있다 !",
        "다 먹었어 ! 배 빵빵 !",
    ]
    private func withSound(_ text: String) -> String { text.replacingOccurrences(of: "{sound}", with: sound) }
    func pokeLine(_ now: Int64, _ turn: Int) -> String {
        let pool = hunger(now) == 2 ? Self.hungryLines : now - fedAt < 1800 ? Self.fullLines : Self.idleLines
        return withSound(pool[abs(turn) % pool.count])
    }
    func patLine(_ turn: Int) -> String { withSound(Self.patLines[abs(turn) % Self.patLines.count]) }
    func trickLine(_ turn: Int) -> String { withSound(Self.trickLines[abs(turn) % Self.trickLines.count]) }
    func mealLine(_ turn: Int) -> String { withSound(Self.mealLines[abs(turn) % Self.mealLines.count]) }
    func hungerLabel(_ now: Int64) -> String {
        switch hunger(now) { case 0: return "든든해요"; case 1: return "출출해요"; default: return "배고파요!" }
    }
}

/// The pets' art from Shared/customization.json ("pets"): pixel frames for the desk, smooth drawings up close.
enum AnimalArt {
    struct Design { let rare: Bool; let title: String; let colors: [Character: Character]; let spots: [(x: Int, y: Int, c: Character)] }
    struct Kind {
        let key: String, title: String, sound: String
        let frames: [String: [String]]
        let head: [String: (x: Int, y: Int)], neck: [String: (x: Int, y: Int)]
        let gait: [String: (x: Int, y: Int)] // a walking frame's [right, up]
        let designs: [Design]
    }
    struct Item { let slot: String, id: Int, title: String, price: Int, legacyPrice: Int, collection: Int, grid: [String], dx: Int, dy: Int, sparkle: Bool, front: Bool, style: [String: String] }
    struct Treat {
        let id: Int, title: String, price: Int, grid: [String], desc: String, reaction: String, fx: String
        let favorites: [String], lines: [String], favLine: String
        func isFavorite(_ kind: Int) -> Bool { kind >= 0 && kind < AnimalArt.kinds.count && favorites.contains(AnimalArt.kinds[kind].key) }
        func line(for a: Animal, turn: Int) -> String {
            let raw = isFavorite(a.kind) && turn % 2 == 0 && !favLine.isEmpty ? favLine : (lines.isEmpty ? "{sound} ! 맛있다 !" : lines[abs(turn) % lines.count])
            return raw.replacingOccurrences(of: "{sound}", with: a.sound)
        }
    }
    typealias Layer = Sprites.Layer

    static let node = Customization.root["pets"] as! [String: Any]
    static func int(_ v: Any?) -> Int { (v as? NSNumber)?.intValue ?? 0 }
    private static func pair(_ v: Any) -> (x: Int, y: Int) { let a = v as? [Any] ?? [0, 0]; return (x: AnimalArt.int(a[0]), y: AnimalArt.int(a[1])) }
    private static func designOf(_ d: [String: Any]) -> Design {
        var colors: [Character: Character] = [:]
        for (key, value) in d["colors"] as? [String: String] ?? [:] { if let k = key.first, let v = value.first { colors[k] = v } }
        let spots: [(x: Int, y: Int, c: Character)] = (d["spots"] as? [[Any]] ?? []).map { s in (x: AnimalArt.int(s[0]), y: AnimalArt.int(s[1]), c: (s[2] as? String)?.first ?? "@") }
        return Design(rare: d["rare"] != nil, title: d["title"] as? String ?? "", colors: colors, spots: spots)
    }
    private static func kindOf(_ k: [String: Any]) -> Kind {
        Kind(key: k["key"] as! String, title: k["title"] as! String, sound: k["sound"] as! String,
             frames: k["frames"] as! [String: [String]],
             head: (k["head"] as! [String: Any]).mapValues(AnimalArt.pair), neck: (k["neck"] as! [String: Any]).mapValues(AnimalArt.pair),
             gait: (k["gait"] as? [String: Any] ?? [:]).mapValues(AnimalArt.pair),
             designs: (k["designs"] as! [[String: Any]]).map(AnimalArt.designOf))
    }
    private static func itemOf(_ i: [String: Any]) -> Item {
        Item(slot: i["slot"] as! String, id: AnimalArt.int(i["id"]), title: i["title"] as! String, price: AnimalArt.int(i["price"]), legacyPrice: (i["legacyPrice"] as? Int) ?? AnimalArt.int(i["price"]), collection: i["collection"] as? Int ?? 0, grid: i["grid"] as! [String],
             dx: AnimalArt.int(i["dx"]), dy: AnimalArt.int(i["dy"]), sparkle: i["sparkle"] as? Bool ?? false, front: i["front"] as? Bool ?? false,
             style: i["style"] as? [String: String] ?? [:])
    }
    private static func treatOf(_ t: [String: Any]) -> Treat {
        Treat(id: AnimalArt.int(t["id"]), title: t["title"] as? String ?? "", price: AnimalArt.int(t["price"]),
              grid: t["grid"] as? [String] ?? [], desc: t["desc"] as? String ?? "",
              reaction: t["reaction"] as? String ?? "bounce", fx: t["fx"] as? String ?? "heart",
              favorites: t["favorites"] as? [String] ?? [], lines: t["lines"] as? [String] ?? [], favLine: t["favLine"] as? String ?? "")
    }

    static let width = AnimalArt.int(node["width"]), height = AnimalArt.int(node["height"])
    static let kinds: [Kind] = (node["kinds"] as! [[String: Any]]).map(AnimalArt.kindOf)
    static let items: [Item] = (node["items"] as! [[String: Any]]).map(AnimalArt.itemOf)
    static let treats: [Treat] = (node["treats"] as! [[String: Any]]).map(AnimalArt.treatOf)
    static func treat(_ id: Int) -> Treat? { treats.first { $0.id == id } }
    private static let bowlGrid = node["bowl"] as! [String], food = node["food"] as! [String]
    /// Before a pet is chosen: an egg at its spot, rocking now and then. Clicking it opens the pet room.
    static let egg = node["egg"] as! [String]
    static func eggLayers(_ t: Double) -> [Layer] {
        let q = Int64((t * 4).rounded(.down)) % 24 // a little rock every six seconds
        let dx = q == 0 || q == 2 ? 1 : q == 1 || q == 3 ? -1 : 0
        return [Layer(egg, (width - egg[0].count) / 2 + dx, height - egg.count)]
    }
    /// 가위바위보's hands, 0 rock, 1 paper, 2 scissors; flipped for the one on the right, which faces mine.
    private static let hands = node["hands"] as! [[String]]
    private static let handsFlipped = hands.map { $0.map { String($0.reversed()) } }
    static func hand(_ which: Int, flipped: Bool = false) -> [String] { (flipped ? handsFlipped : hands)[which] }
    private static let twinkles = node["twinkle"] as! [[String]]
    static func item(_ slot: String, _ id: Int) -> Item? { items.first { $0.slot == slot && $0.id == id } }

    private static var coats: [String: [String]] = [:]
    /// A frame in a design's colours: placeholders recoloured, patches over the coat.
    static func coat(_ kind: Int, _ design: Int, _ frame: String) -> [String] {
        let key = "\(kind)|\(design)|\(frame)"
        if let done = coats[key] { return done }
        let d = kinds[kind].designs[design]
        let grid = (kinds[kind].frames[frame] ?? []).enumerated().map { (y, row) -> String in
            String(row.enumerated().map { (x, c) -> Character in
                if "@#+".contains(c), let spot = d.spots.first(where: { $0.x == x && $0.y == y }) { return spot.c }
                return d.colors[c] ?? c
            })
        }
        coats[key] = grid
        return grid
    }

    /// The pet in its 17 x 12 box, back to front: cushion, pet (two rows up on a cushion), collar, hat, basket front,
    /// bowl (when out, in front), one twinkle. Facing left (walking that way) mirrors everything. Nothing goes below the floor.
    static func layers(_ a: Animal, _ frame: String, bowl: Bool = false, food: Bool = false, twinkle: Int = 0, left: Bool = false, body: Bool = true) -> [Layer] {
        let art = kinds[a.kind]
        var layers: [Layer] = []
        var glints: [(x: Int, y: Int)] = [] // where each dear thing would twinkle, clear of the face: hat, collar, bowl, cushion
        let bed = item("bed", a.bed)
        let step = art.gait[frame] ?? (x: 0, y: 0) // a walking frame's step (the rabbit's leap, a trot), with what it wears
        let lift = (bed == nil ? 0 : 2) + step.y
        let bx = bed.map { (width - $0.grid[0].count) / 2 } ?? 0, by = bed.map { height - $0.grid.count } ?? 0
        if let bed, !bed.front { layers.append(Layer(bed.grid, bx, by)) }
        if body { layers.append(Layer(coat(a.kind, a.design, frame), step.x, -lift)) }
        let head = art.head[frame] ?? (x: 8, y: 0), neckAt = art.neck[frame] ?? (x: 8, y: 6)
        let hx = head.x + step.x, hy = head.y - lift, nx = neckAt.x + step.x, ny = neckAt.y - lift
        func addNeck(_ neck: Item) {
            let x = nx - neck.grid[0].count / 2 + neck.dx, y = ny + neck.dy
            layers.append(Layer(neck.grid, x, y))
            if neck.sparkle { glints.append((x: x + neck.grid[0].count + 3, y: y + 2)) }
        }
        if body, let hat = item("hat", a.hat) {
            let x = hx - hat.grid[0].count / 2 + hat.dx, y = hy - hat.grid.count + 1 + hat.dy
            if hat.sparkle { glints.append((x: x + hat.grid[0].count, y: y)) }
            if let neck = item("neck", a.neck) { addNeck(neck) } // the collar under the hat's brim
            layers.append(Layer(hat.grid, x, y))
        } else if body, let neck = item("neck", a.neck) { addNeck(neck) }
        if let bed, bed.front { layers.append(Layer(bed.grid, bx, by)) }
        if bowl {
            let own = item("bowl", a.bowl)
            let b = own?.grid ?? bowlGrid
            let x = hx - b[0].count / 2, y = height - b.count // in front of the pet: it eats from it, or waits by it hungry
            if food { layers.append(Layer(AnimalArt.food, x + (b[0].count - AnimalArt.food[0].count) / 2, y - AnimalArt.food.count + 1)) }
            layers.append(Layer(b, x, y))
            if own?.sparkle == true { glints.append((x: x + b[0].count + 2, y: y + 1)) }
        }
        if bed?.sparkle == true { glints.append((x: bx + bed!.grid[0].count, y: by)) }
        if twinkle > 0, let first = glints.first { layers.append(Layer(twinkles[twinkle - 1], first.x - 3, first.y - 3)) }
        return layers.map { layer in
            var grid = layer.grid, x = layer.x
            if layer.y + grid.count > height { grid = Array(grid.prefix(max(0, height - layer.y))) }
            if left { grid = grid.map { String($0.reversed()) }; x = width - x - (grid.first?.count ?? 0) }
            return Layer(grid, x, layer.y)
        }
    }

    /// The pet's box at the desk: left of the bag on its hook, in front of the desk's right half (desk units).
    static let deskX = 31, deskY = 29
    /// Soft ambient shadow against the wooden desk drawers + grounded contact shadow under its paws (strictly inside [left+1.4*scale..left+15.6*scale]).
    static func drawBackdrop(left: CGFloat, top: CGFloat, scale: CGFloat, hasBed: Bool = false) {
        NSColor(srgbRed: 0x1E / 255.0, green: 0x11 / 255.0, blue: 0x0A / 255.0, alpha: 42 / 255.0).setFill()
        NSBezierPath(ovalIn: NSRect(x: left + 1.4 * scale, y: top + 0.8 * scale, width: 14.2 * scale, height: 10.6 * scale)).fill()
        NSColor(srgbRed: 0x1E / 255.0, green: 0x11 / 255.0, blue: 0x0A / 255.0, alpha: 64 / 255.0).setFill()
        NSBezierPath(ovalIn: NSRect(x: left + 2.6 * scale, y: top + 2.0 * scale, width: 11.8 * scale, height: 8.8 * scale)).fill()
        NSColor(srgbRed: 0x24 / 255.0, green: 0x15 / 255.0, blue: 0x0E / 255.0, alpha: (hasBed ? 86 : 105) / 255.0).setFill()
        NSBezierPath(ovalIn: NSRect(x: left + (hasBed ? 1.0 : 2.2) * scale, y: top + 9.4 * scale, width: (hasBed ? 15.0 : 12.6) * scale, height: 2.8 * scale)).fill()
    }
    static func drawDesk(_ a: Animal, _ frame: String, left: CGFloat, top: CGFloat, scale: CGFloat, bowl: Bool = false, food: Bool = false, twinkle: Int = 0, facingLeft: Bool = false, backdrop: Bool = true) {
        if backdrop { drawBackdrop(left: left, top: top, scale: scale, hasBed: a.bed != 0) }
        Sprites.drawPlain(layers(a, frame, bowl: bowl, food: food, twinkle: twinkle, left: facingLeft), left: left, top: top, scale: scale)
    }
    /// Whether (px, py), in desk units from the box's top left, lands on the pet or what it wears.
    static func hit(_ a: Animal, _ frame: String, _ px: Int, _ py: Int, bowl: Bool = false, left: Bool = false) -> Bool {
        layers(a, frame, bowl: bowl, left: left).contains { l in
            guard py >= l.y, py < l.y + l.grid.count, px >= l.x else { return false }
            let row = Array(l.grid[py - l.y])
            return px - l.x < row.count && row[px - l.x] != "."
        }
    }
}

/// Points and purchases. 1 minute of study = 1 point; what's spent comes from what's owned, so nothing
/// is stored as a balance and linked devices can't disagree about it.
enum AnimalShop {
    static let star = "★"
    static func owned() -> Set<String> { Set((Settings.get("animalOwn")+","+Settings.get("petGifts")).split(separator: ",").map(String.init)) }
    static func owns(_ slot: String, _ id: Int) -> Bool { owned().contains(slot + String(id)) }
    /// Treats: id → (bought, eaten). Both only grow.
    static func treats() -> [Int: (bought: Int, eaten: Int)] {
        var out: [Int: (bought: Int, eaten: Int)] = [:]
        for part in Settings.get("animalTreats").split(separator: ",") {
            let f = part.split(separator: ":", omittingEmptySubsequences: false)
            guard f.count == 3, let id = Int(f[0]), let b = Int(f[1]), let e = Int(f[2]) else { continue }
            out[id] = out[id].map { (bought: max($0.bought, b), eaten: max($0.eaten, e)) } ?? (bought: b, eaten: e)
        }
        return out
    }
    static func treatsLeft(_ id: Int) -> Int { treats()[id].map { max(0, $0.bought - $0.eaten) } ?? 0 }
    static func spent(_ owned: [String], _ treats: [Int: (bought: Int, eaten: Int)]) -> Int {
        owned.reduce(0) { sum, o in sum + (AnimalArt.items.first { $0.slot + String($0.id) == o }?.price ?? 0) }
            + treats.reduce(0) { sum, t in sum + t.value.bought * (AnimalArt.treat(t.key)?.price ?? 0) }
    }
    /// Shortened records can leave less than was spent: it shows as 0, and nothing bought is taken back.
    /// extra: what play gave less what a lost bet took (extra()).
    static func balance(_ minutes: Int, _ owned: [String], _ treats: [Int: (bought: Int, eaten: Int)], spentBefore: Int = 0, extra: Int = 0) -> Int {
        max(0, minutes + extra - max(0, spent(owned, treats) - spentBefore))
    }
    /// 포비's own account has stars without end (user, 2026-12-09). Only the uid's SHA-256 is here: this repository is
    /// public. Set by AppController whenever my room id is known; bets then neither add nor take. Windows matches.
    static let ownerHash = "a7e74f1733c47c6c6d4f095582fa86a48d0ccca4eb54e94f95a74c8e37461f5e"
    static let unlimitedStars = 9_999_999
    static var unlimited = false
    static func isOwner(_ uid: String) -> Bool {
        !uid.isEmpty && SHA256.hash(data: Data(uid.utf8)).map { String(format: "%02x", $0) }.joined() == ownerHash
    }
    static func charge(_ key:String,_ price:Int) -> (String,String) {
        var m=Extras.map(Settings.get("petCosts"));m[key]=price;return ("petCosts",Extras.pack(m))
    }
    static func petAdjustment() -> Int {
        let m=Extras.map(Settings.get("petCosts")), gifts=Set(Settings.get("petGifts").split(separator:",").map(String.init)), have=owned()
        var change=0
        for i in AnimalArt.items {let k=i.slot+String(i.id); if have.contains(k) {change += i.price - (gifts.contains(k) ? 0 : (m[k] ?? i.legacyPrice))}}
        return change
    }
    static func balance(_ minutes: Int) -> Int {
        if unlimited { return unlimitedStars }
        let e = extra()
        return balance(minutes, Array(owned()), treats(), spentBefore: start().spentBefore, extra: e.plus - e.minus - LookShop.spent() - GiftBox.spent - Extras.total + petAdjustment()) // the character's looks share the wallet
    }

    // ---- Stars beyond study (2026-12-07): the daily draw, games, homework, a bet, the lucky box (Windows: AnimalShop) ----
    /// "plus:minus", both only ever growing: what play has given and what lost bets took. The balance stays computed
    /// (minutes + plus − minus − spent), so linked devices still can't disagree about it.
    static func extra() -> (plus: Int, minus: Int) {
        let p = Settings.get("animalExtra").split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2, let plus = Int(p[0]), let minus = Int(p[1]) else { return (0, 0) }
        return (max(0, plus), max(0, minus))
    }
    static func extraWith(_ plus: Int, _ minus: Int) -> (String, String) {
        let e = extra()
        return ("animalExtra", String(e.plus + plus) + ":" + String(e.minus + minus))
    }
    static func earn(_ stars: Int) throws { if !unlimited { try Settings.setMany(extraWith(stars, 0)) } }
    static func lose(_ stars: Int) throws { if !unlimited { try Settings.setMany(extraWith(0, stars)) } }

    /// Games are free. Only the daily draw and homework have study requirements.
    static let drawAfter = 30, homeworkStars = 10, homeworkStudy = 120
    static let drew = 1, said = 2, paidStudy = 4, paidSaid = 8, paidFed = 16
    /// Today's play: "yyyyMMdd:stars given:games won (place):flags". Another day's is a fresh one.
    static func play() -> (day: String, earned: Int, used: Int, flags: Int) {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd"
        let day = f.string(from: Date())
        let p = Settings.get("animalPlay").split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard p.count == 4, p[0] == day, let earned = Int(p[1]), let used = Int(p[2]), let flags = Int(p[3]) else { return (day, 0, 0, 0) }
        return (day, earned, used, flags)
    }
    private static func playWith(earned: Int = 0, used: Int = 0, flags: Int = 0) -> (String, String) {
        let p = play()
        return ("animalPlay", [p.day, String(p.earned + earned), String(p.used + used), String(p.flags | flags)].joined(separator: ":"))
    }
    private static func place(_ game: String) -> Int { ["catch": 1, "shell": 100, "pairs": 10_000][game] ?? 0 }
    // Two extra 7-bit counters above the original daily flags. Old clients preserve those bits.
    private static func shift(_ game: String) -> Int { game == "memory" ? 11 : game == "jump" ? 18 : 0 }
    static func wins(_ game: String) -> Int {
        if ["delivery","spot","cafe"].contains(game) { return ArcadeStats().daily(game) }
        let bit = shift(game)
        if bit > 0 { return (play().flags >> bit) & 127 }
        return place(game) == 0 ? 0 : play().used / place(game) % 100
    }
    static func bonus(_ stars: Int, flags: Int = 0, game: String = "") throws {
        let won = stars > 0 && wins(game) < 99, bit = shift(game)
        var change = playWith(earned: stars, used: won ? place(game) : 0, flags: flags)
        if won && bit > 0 {
            let p = play(), newFlags = (p.flags | flags) + (1 << bit)
            change = ("animalPlay", "\(p.day):\(p.earned + stars):\(p.used):\(newFlags)")
        }
        if !game.isEmpty && stars > 0 {
            try Settings.setMany(change,extraWith(stars,0),ArcadeStats().win(game,wins(game)+1))
        } else { try Settings.setMany(change,extraWith(stars,0)) }
    }
    /// Whether it was news.
    @discardableResult static func mark(_ flags: Int) throws -> Bool {
        if (play().flags & flags) == flags { return false }
        try Settings.setMany(playWith(flags: flags))
        return true
    }

    // What each game pays (Windows matches).
    /// The daily draw from a roll of 0–99: ★5, 10, 20, 30, or 0 for a treat instead.
    static func drawPrize(_ roll: Int) -> Int { roll < 40 ? 5 : roll < 70 ? 10 : roll < 80 ? 20 : roll < 85 ? 30 : 0 }
    static let catchGoal = 9
    static func catchStars(_ caught: Int) -> Int { caught >= catchGoal ? caught / 3 : 0 }
    /// Ten stars up to two tries more than there are pairs, one less for each try beyond, never under five.
    static func pairStars(_ tries: Int, pairs: Int = 6) -> Int { max(5, min(10, pairs + 12 - tries)) }
    // The next round after `wins` today (Windows matches).
    /// Catching: how long a snack falls and how big the pet is (both times the first round's), and how quickly it follows the mouse: it is getting full.
    static func catchAt(_ wins: Int) -> (fall: Double, size: Double, speed: Double) { (max(0.1, pow(0.82, Double(wins))), max(0.4, pow(0.93, Double(wins))), max(1, 14 * pow(0.72, Double(wins)))) }
    static func shellAt(_ wins: Int) -> (boxes: Int, swaps: Int, seconds: Double) { (min(20, 3 + wins + wins * wins / 8), min(40, 7 + 3 * wins), max(0.06, 0.42 * pow(0.82, Double(wins)))) }
    /// Matching: columns and rows of cards, and the seconds to clear them in (0: no limit).
    static func pairsAt(_ wins: Int) -> (columns: Int, rows: Int, seconds: Double) {
        let rounds: [(columns: Int, rows: Int, seconds: Double)] = [(4, 3, 0), (4, 4, 45), (5, 4, 42), (6, 4, 38), (6, 5, 34), (6, 6, 30)]
        return wins < rounds.count ? rounds[wins] : (8, 5, max(5, 26 * pow(0.8, Double(wins - 6))))
    }
    static let shellStars = 10
    /// 0 rock, 1 paper, 2 scissors → 0 a draw, 1 I win, 2 I lose.
    static func rps(_ mine: Int, _ theirs: Int) -> Int { (mine - theirs + 3) % 3 }
    // One card lasts one throw. Only a normal draw is replayed.
    static let betJackpot = 5, bonusOdds = 5
    static func bonusRound(_ roll: Int) -> Bool { roll == 0 }
    static func betPot(_ pot: Int, _ result: Int) -> Int {
        min(1_000_000_000, result == 1 ? 2 * pot : result == 0 ? pot : 0)
    }
    static func betTimes(_ wins: Int) -> String { String(wins) + "승" }
    // Growing the fist, like the sword-forging games (user, 2026-12-12); Windows matches.
    static let fists = ["맨주먹", "돌주먹", "무쇠 주먹", "황금 주먹", "다이아 주먹", "전설의 주먹"]
    static let fistColors = ["s", "X", "M", "p", "S", "V"]
    static let betItemNames = ["방패","황금 장갑","투시 안경","구명조끼","협상 깃발","펫 찬스"]
    static func itemPrice(_ pot: Int) -> Int { (pot + 4) / 5 }
    // 0 replay, 1 win, 2 loss, 3 partial settlement, 4 pet takes over
    static func resolve(_ raw: Int, _ item: Int, _ roll: Int, _ pot: Int, pet: Bool = false) -> (Int,Int) {
        if pet { return raw == 1 ? (3,pot) : (raw,raw == 0 ? pot : 0) }
        if item == 0 && raw == 2 && roll == 0 { return (0,pot) }
        if item == 1 && raw == 0 && roll == 0 { return (1,betPot(pot,1)) }
        if item == 3 && raw == 2 { return pot < 2 ? (2,0) : (3,pot/2) }
        if item == 4 && raw == 0 { return (3,min(1_000_000_000,pot+pot/2)) }
        if item == 5 && raw == 2 { return (4,pot) }
        return (raw,betPot(pot,raw))
    }

    static func betChange(_ credit: Int, _ debit: Int, start: Bool = false) throws {
        if unlimited { return }
        let p = play()
        let rows = Settings.get("animalBets").split(separator: "|").map(String.init)
        let today = rows.first { $0.hasPrefix(p.day + ":") } ?? ""
        let values = today.split(separator: ":")
        func n(_ i: Int) -> Int { values.count == 5 ? Int(values[i]) ?? 0 : 0 }
        let row = "\(p.day):\(n(1) + (start ? 1 : 0)):\(n(2) + credit):\(n(3) + debit):\(max(n(4), credit))"
        let history = ("animalBets", ([row] + rows.filter { $0 != today }.prefix(6)).joined(separator: "|"))
        try Settings.setMany(history, extraWith(credit, debit))
    }

    static let boxPrice = 200
    /// 뽑기 상자: something not owned yet among the 300s and 600s.
    static func boxPool() -> [AnimalArt.Item] {
        let own = owned()
        return AnimalArt.items.filter { $0.price <= 600 && $0.slot != "coat" && $0.slot != "spot" && !own.contains($0.slot + String($0.id)) }
    }
    /// It is owned at its own price and the difference given back, so the box costs boxPrice whatever came out.
    static func openBox(_ won: AnimalArt.Item) throws {
        var list = Settings.get("animalOwn").split(separator: ",").map(String.init)
        if !list.contains(won.slot + String(won.id)) { list.append(won.slot + String(won.id)) }
        try Settings.setMany(("animalOwn", list.joined(separator: ",")), extraWith(won.price - boxPrice, 0),charge(won.slot+String(won.id),won.price))
    }

    /// The pet room's wall, floor, window, toy, name tag and furniture ("animalRoom"; v0.13 and older read the first five);
    /// what this version can't draw is none.
    static func room() -> [Int] {
        let saved = Settings.get("animalRoom").split(separator: ",", omittingEmptySubsequences: false).map { Int($0) ?? 0 }
        return Animal.decorSlots.enumerated().map { i, slot in i < saved.count && AnimalArt.item(slot, saved[i]) != nil ? saved[i] : 0 }
    }
    /// My pet as the pet room knows it: with the room's look.
    static func mine(_ key: String = "animal") -> Animal? {
        guard var a = Animal.parse(Settings.get(key)) else { return nil }
        a.room = room()
        a.matchDeskOutfit()
        return a
    }
    static func write(_ a: Animal, key: String = "animal") throws {
        var dressed = a
        dressed.matchDeskOutfit()
        try Settings.setMany((key, dressed.code), ("animalRoom", dressed.room.map(String.init).joined(separator: ",")))
    }

    /// The stars count from the first run of v0.10 (user, 2026-12-06: "포인트는 이제부터 시작"), not from every
    /// record: "unix seconds:stars spent by then" (what was bought before keeps, and costs nothing now). Linked
    /// devices share it with the profile. Empty until startNow; until then everything counts, as before.
    static func start() -> (since: Int64, spentBefore: Int) {
        let p = Settings.get("animalSince").split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2, let since = Int64(p[0]), let spent = Int(p[1]) else { return (0, 0) }
        return (since, spent)
    }
    static func startNow(_ now: Int64) throws {
        if Settings.get("animalSince").isEmpty { try Settings.set("animalSince", "\(now):\(spent(Array(owned()), treats()))") }
    }

    static func buy(_ slot: String, _ id: Int) throws {
        var list = Settings.get("animalOwn").split(separator: ",").map(String.init)
        if !list.contains(slot + String(id)) { list.append(slot + String(id)) }
        try Settings.setMany(("animalOwn", list.joined(separator: ",")),charge(slot+String(id),AnimalArt.item(slot,id)?.price ?? 0))
    }
    static func buyTreat(_ id: Int) throws { try changeTreat(id, 1, 0) }
    static func eatTreat(_ id: Int) throws { try changeTreat(id, 0, 1) }
    private static func changeTreat(_ id: Int, _ bought: Int, _ eaten: Int) throws {
        var all = treats()
        let old = all[id] ?? (bought: 0, eaten: 0)
        all[id] = (bought: old.bought + bought, eaten: old.eaten + eaten)
        try Settings.set("animalTreats", all.keys.sorted().map { "\($0):\(all[$0]!.bought):\(all[$0]!.eaten)" }.joined(separator: ","))
    }
}

/// The pets up close (the pet room, a friend's pet): smooth drawings, moving all the time (Windows: AnimalPortrait).
enum AnimalPortrait {
    struct Shape { var d = "", fill = "", stroke = ""; var w: CGFloat = 0, alpha: CGFloat = 1, tube: CGFloat = 0; var line = true, base = false, rim = false }
    struct Part { let id: String, follow: String, cel: String; let pivot: CGPoint?; let shapes: [Shape] }
    struct Design { let paint: [String: String]; let marks: [String: [Shape]]; let variant: String }
    struct Kind {
        let parts: [Part]
        let faces: [String: [Shape]], mouths: [String: [Shape]]
        let variants: [String: [String: [Shape]]], orders: [String: [String]]
        let hat: (x: CGFloat, y: CGFloat, s: CGFloat), neck: (x: CGFloat, y: CGFloat, s: CGFloat)
        let designs: [Design]
    }

    private static let node = AnimalArt.node["portrait"] as! [String: Any]
    private static func f(_ v: Any?) -> CGFloat { CGFloat((v as? NSNumber)?.doubleValue ?? 0) }
    private static func shapes(_ v: Any?) -> [Shape] {
        (v as? [[String: Any]] ?? []).map { s in
            Shape(d: s["d"] as? String ?? "", fill: s["fill"] as? String ?? "", stroke: s["stroke"] as? String ?? "",
                  w: AnimalPortrait.f(s["w"]), alpha: s["alpha"] == nil ? 1 : AnimalPortrait.f(s["alpha"]), tube: AnimalPortrait.f(s["tube"]),
                  line: (s["line"] as? NSNumber)?.intValue != 0, base: s["base"] != nil, rim: s["rim"] != nil)
        }
    }
    private static func table(_ v: Any?) -> [String: [Shape]] { (v as? [String: Any] ?? [:]).mapValues { AnimalPortrait.shapes($0) } }
    private static func ids(_ v: Any?) -> [Int: [Shape]] {
        var out: [Int: [Shape]] = [:]
        for (key, value) in v as? [String: Any] ?? [:] { if let id = Int(key) { out[id] = AnimalPortrait.shapes(value) } }
        return out
    }
    private static func anchor(_ v: Any?) -> (x: CGFloat, y: CGFloat, s: CGFloat) {
        let a = v as? [Any] ?? [0, 0, 1]
        return (x: AnimalPortrait.f(a[0]), y: AnimalPortrait.f(a[1]), s: AnimalPortrait.f(a[2]))
    }
    private static func kindOf(_ k: [String: Any]) -> Kind {
        let anchors = k["anchors"] as? [String: Any] ?? [:]
        let parts = (k["parts"] as? [[String: Any]] ?? []).map { p -> Part in
            let pivot = (p["pivot"] as? [Any]).map { CGPoint(x: AnimalPortrait.f($0[0]), y: AnimalPortrait.f($0[1])) }
            return Part(id: p["id"] as? String ?? "", follow: p["follow"] as? String ?? "", cel: p["cel"] as? String ?? "",
                        pivot: pivot, shapes: AnimalPortrait.shapes(p["shapes"]))
        }
        var variants: [String: [String: [Shape]]] = [:], orders: [String: [String]] = [:]
        for (name, value) in k["variants"] as? [String: [String: Any]] ?? [:] {
            variants[name] = value.filter { $0.key != "order" }.mapValues { AnimalPortrait.shapes($0) }
            if let order = value["order"] as? [String] { orders[name] = order }
        }
        let designs = (k["designs"] as? [[String: Any]] ?? []).map { d in
            Design(paint: d["paint"] as? [String: String] ?? [:], marks: AnimalPortrait.table(d["marks"]), variant: d["variant"] as? String ?? "")
        }
        return Kind(parts: parts, faces: AnimalPortrait.table(k["faces"]), mouths: AnimalPortrait.table(k["mouths"]), variants: variants, orders: orders,
                    hat: AnimalPortrait.anchor(anchors["hat"]), neck: AnimalPortrait.anchor(anchors["neck"]), designs: designs)
    }

    static let floor = AnimalPortrait.f(node["floor"]), outline = AnimalPortrait.f(node["outline"])
    private static let named = node["named"] as? [String: String] ?? [:]
    static let kinds: [Kind] = AnimalArt.kinds.map { AnimalPortrait.kindOf((AnimalPortrait.node["kinds"] as! [String: Any])[$0.key] as! [String: Any]) }
    private static let itemShapes: [String: [Int: [Shape]]] = (node["items"] as? [String: Any] ?? [:]).mapValues { AnimalPortrait.ids($0) }
    private static let bedFronts = AnimalPortrait.ids((node["front"] as? [String: Any])?["bed"])
    private static let foodShapes = AnimalPortrait.shapes(node["food"]), twinkleShapes = AnimalPortrait.shapes(node["twinkle"])
    private static let treatShapes = AnimalPortrait.ids(node["treats"])

    // ---- Paths: absolute M L C Q Z, as the art build checks.
    private static let token = try! NSRegularExpression(pattern: "[MLCQZ]|-?\\d+(?:\\.\\d+)?")
    private static var paths: [String: CGPath] = [:]
    static func pathOf(_ d: String) -> CGPath {
        if let done = paths[d] { return done }
        let text = d as NSString
        let tokens = token.matches(in: d, range: NSRange(location: 0, length: text.length)).map { text.substring(with: $0.range) }
        let path = CGMutablePath()
        var i = 0, cmd: Character = " "
        func n() -> CGFloat { defer { i += 1 }; return i < tokens.count ? CGFloat(Double(tokens[i]) ?? 0) : 0 }
        func p() -> CGPoint { let x = n(); return CGPoint(x: x, y: n()) }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter { cmd = c; i += 1 }
            switch cmd {
            case "M": path.move(to: p()); cmd = "L"
            case "L": path.addLine(to: p())
            case "C": let a = p(), b = p(), to = p(); path.addCurve(to: to, control1: a, control2: b)
            case "Q": let c = p(), to = p(); path.addQuadCurve(to: to, control: c)
            case "Z": path.closeSubpath(); cmd = " "
            default: i += 1
            }
        }
        paths[d] = path
        return path
    }

    static func shadowScale(_ mood: String, _ since: Double) -> CGFloat {
        if mood == "happy" && since >= 0.10 && since <= 1.54 {
            let u = (since - 0.10) / 1.44
            return CGFloat(1 - 0.28 * abs(sin(u * .pi * 3)) * (1 - 0.55 * u))
        }
        if mood == "trick" && since >= 0.12 && since <= 1.90 {
            let u = (since - 0.12) / 1.78
            return CGFloat(1 - 0.36 * abs(sin(u * .pi * 2)) * (1 - 0.3 * u))
        }
        if mood.hasPrefix("treat:") && since >= 1.4 && since <= 4.0 {
            let r = String(mood.dropFirst(6))
            if ["bounce", "ears", "hot", "refresh", "starburst"].contains(r) {
                return CGFloat(1 - 0.24 * abs(sin((since - 1.4) / 2.6 * .pi * 4)))
            }
        }
        return 1
    }

    struct Move { var dx: CGFloat = 0, dy: CGFloat = 0, rot: CGFloat = 0, sx: CGFloat = 1, sy: CGFloat = 1 }
    static func motion(_ mood: String, _ t: Double, _ since: Double, look: CGPoint = .zero) -> (moves: [String: Move], face: String, mouth: String) {
        let b = sin(t * 2.2)
        let lag = sin(t * 2.2 - 0.55)
        var m: [String: Move] = [
            "body": Move(sx: CGFloat(1 - 0.013 * b), sy: CGFloat(1 + 0.020 * b)),
            "head": Move(dy: CGFloat(-0.9 * lag), rot: CGFloat(2.2 * sin(t * 0.9) + 0.7 * lag)),
            "tail": Move(rot: CGFloat(13 * sin(t * 2.5) + 4 * sin(t * 5.0))),
            "earL": Move(rot: CGFloat(-3.2 * sin(t * 1.8 - 0.4))),
            "earR": Move(rot: CGFloat(3.2 * sin(t * 1.8 + 0.7))),
            "wingL": Move(rot: CGFloat(-3.5 * lag)),
            "wingR": Move(rot: CGFloat(3.5 * lag)),
            "all": Move(),
        ]
        func update(_ id: String, _ fn: (inout Move) -> Void) { var cur = m[id] ?? Move(); fn(&cur); m[id] = cur }
        let blinkCycle = t.truncatingRemainder(dividingBy: 4.2)
        let dbl = t.truncatingRemainder(dividingBy: 12.6)
        var face = blinkCycle < 0.14 || (dbl > 4.32 && dbl < 4.46) ? "blink" : "open"
        var mouth = "idle"
        let earPhase = (t + 1.3).truncatingRemainder(dividingBy: 5.6)
        if earPhase < 0.44 {
            let env = sin(earPhase / 0.44 * .pi)
            let flutter = abs(sin(earPhase / 0.44 * .pi * 2))
            update("earR") { $0.rot += CGFloat(13 * env * (0.35 + 0.65 * flutter)) }
        }
        let smilePhase = (t + 3.1).truncatingRemainder(dividingBy: 11.0)
        if mood == "idle" && smilePhase < 1.2 {
            let env = sin(smilePhase / 1.2 * .pi)
            if smilePhase > 0.15 && smilePhase < 1.05 { face = "happy"; mouth = "open" }
            update("head") { $0.rot += CGFloat(3.5 * env); $0.dy -= CGFloat(1.5 * env) }
            update("tail") { $0.rot += CGFloat(10 * sin(t * 10) * env) }
        }
        if mood != "eat" && mood != "sleep" && !mood.hasPrefix("treat:") {
            update("head") { $0.dx += look.x * 3.5; $0.dy += look.y * 2.2; $0.rot += look.x * 6 }
            update("earL") { $0.dx -= look.x * 2.0; $0.dy -= look.y * 1.1 }
            update("earR") { $0.dx -= look.x * 2.0; $0.dy -= look.y * 1.1 }
            m["face"] = Move(dx: look.x * 3.0, dy: look.y * 2.0)
            m["nose"] = Move(dx: look.x * 4.0, dy: look.y * 2.4)
            m["mouth"] = Move(dx: look.x * 4.0, dy: look.y * 2.4)
        }
        if mood.hasPrefix("treat:") {
            let reaction = String(mood.dropFirst(6))
            if since < 1.4 {
                face = "happy"; mouth = Int((t * 5.5).rounded(.down)) % 2 == 1 ? "open" : "idle"
                let chew = sin(t * 15)
                update("head") { $0.dy += CGFloat(8 + 2.8 * chew); $0.rot = CGFloat(2.5 * sin(t * 7.5)) }
                update("body") { $0.sx = CGFloat(1 + 0.025 * chew); $0.sy = CGFloat(1 - 0.025 * chew) }
                update("tail") { $0.rot = CGFloat(22 * sin(t * 12)) }
            } else {
                let u = max(0, min(1, (since - 1.4) / 2.6))
                let fade = sin(u * .pi)
                face = ["cozy", "bliss", "wiggle"].contains(reaction) ? "pat" : "happy"
                mouth = ["cozy", "chew"].contains(reaction) ? "idle" : "open"
                switch reaction {
                case "zoom":
                    m["all"] = Move(dx: CGFloat(14 * sin(u * .pi * 6) * fade), dy: CGFloat(-6 * abs(sin(u * .pi * 6)) * fade))
                    update("tail") { $0.rot = CGFloat(32 * sin(t * 20)) }
                case "ears":
                    let leap = abs(sin(u * .pi * 3)) * fade
                    m["all"] = Move(dy: CGFloat(-18 * leap), sx: CGFloat(1 - 0.05 * leap), sy: CGFloat(1 + 0.07 * leap))
                    update("earL") { $0.rot = CGFloat(-18 * sin(t * 16) * fade) }
                    update("earR") { $0.rot = CGFloat(18 * sin(t * 16) * fade) }
                case "wiggle":
                    m["all"] = Move(dx: CGFloat(6 * sin(u * .pi * 5) * fade), rot: CGFloat(6 * sin(u * .pi * 5) * fade))
                    update("tail") { $0.rot = CGFloat(24 * sin(t * 10)) }
                case "twirl":
                    let spin = sin(u * .pi * 4)
                    m["all"] = Move(dy: CGFloat(-10 * abs(spin) * fade), sx: CGFloat(1 - 0.22 * abs(spin) * fade), sy: CGFloat(1 + 0.05 * abs(spin) * fade))
                    update("head") { $0.rot = CGFloat(10 * spin * fade) }
                case "cozy":
                    m["all"] = Move(sx: CGFloat(1 + 0.045 * fade), sy: CGFloat(1 - 0.045 * fade))
                    update("head") { $0.dy += CGFloat(4 * fade); $0.rot = CGFloat(5 * sin(u * .pi * 2) * fade) }
                case "bliss":
                    m["all"] = Move(dy: CGFloat(-6 * fade), sx: CGFloat(1 + 0.02 * sin(t * 6)), sy: CGFloat(1 - 0.02 * sin(t * 6)))
                    update("head") { $0.rot = CGFloat(6 * sin(u * .pi * 3) * fade) }
                case "hot":
                    let tip = abs(sin(u * .pi * 7)) * fade
                    m["all"] = Move(dy: CGFloat(-9 * tip), sx: CGFloat(1 - 0.03 * tip), sy: CGFloat(1 + 0.04 * tip))
                    update("wingL") { $0.rot = CGFloat(-28 * tip) }; update("wingR") { $0.rot = CGFloat(28 * tip) }
                case "jelly":
                    let jig = sin(u * .pi * 9) * fade
                    m["all"] = Move(sx: CGFloat(1 + 0.095 * jig), sy: CGFloat(1 - 0.085 * jig))
                    update("head") { $0.rot = CGFloat(6 * jig) }
                case "chew":
                    let puff = abs(sin(u * .pi * 8) * fade)
                    mouth = Int((t * 5).rounded(.down)) % 2 == 0 ? "open" : "idle"
                    update("head") { $0.sx = CGFloat(1 + 0.06 * puff); $0.sy = CGFloat(1 - 0.04 * puff) }
                case "cake":
                    update("head") { $0.rot = CGFloat(17 * sin(4 * .pi * u) * fade) }
                    update("pawL") { $0.dy = CGFloat(-20 * fade) }
                case "seeds":
                    update("head") { $0.dx = CGFloat(7 * sin(6 * .pi * u) * fade) }
                    mouth = (u * 3).truncatingRemainder(dividingBy: 1) < 0.48 ? "open" : "idle"
                case "starburst":
                    let burst = abs(sin(u * .pi * 4)) * fade
                    m["all"] = Move(dy: CGFloat(-20 * burst), rot: CGFloat(7 * sin(u * .pi * 4) * fade), sx: CGFloat(1 - 0.06 * burst), sy: CGFloat(1 + 0.08 * burst))
                    update("wingL") { $0.rot = CGFloat(-32 * burst) }; update("wingR") { $0.rot = CGFloat(32 * burst) }
                    update("tail") { $0.rot = CGFloat(30 * sin(t * 18)) }
                default:
                    let hop = abs(sin(u * .pi * 4)) * fade
                    m["all"] = Move(dy: CGFloat(-14 * hop), sx: CGFloat(1 - 0.05 * hop), sy: CGFloat(1 + 0.06 * hop))
                    update("tail") { $0.rot = CGFloat(24 * sin(t * 14)) }
                }
            }
            return (m, face, mouth)
        }
        switch mood {
        case "pat":
            face = "pat"; mouth = "idle"
            let purr = 0.5 + 0.5 * sin(t * 4.8)
            update("pawL") { $0.dy = CGFloat(-4*purr) }; update("pawR") { $0.dy = CGFloat(-4*(1-purr)) }
            update("head") { $0.dy += CGFloat(3.5 + 1.2 * purr); $0.rot += look.x * 6 + CGFloat(3.5 * sin(t * 3.2)) }
            update("earL") { $0.rot = -11 }; update("earR") { $0.rot = 11 }
            update("tail") { $0.rot = CGFloat(20 * sin(t * 3.4)) }
            update("body") { $0.sx = CGFloat(1 + 0.028 * purr); $0.sy = CGFloat(1 - 0.032 * purr) }
        case "wave", "pawsUp":
            face = "happy"; mouth = "open"
            let lift = CGFloat(sin(.pi * min(1,max(0,since/2)))), wave = mood == "wave"
            for id in wave ? ["pawR","wingR"] : ["pawL","pawR","wingL","wingR"] {
                update(id) { $0.dy = -17*lift; $0.rot = (id.hasSuffix("L") ? -1 : 1)*lift*(wave ? CGFloat(25+18*sin(t*13)) : 18) }
            }
            update("head") { $0.rot += lift*(wave ? 8 : CGFloat(4*sin(t*9))) }
            update("body") { $0.sy += lift*0.06 }
        case "trick":
            face = "happy"; mouth = "open"
            let tc = max(0, min(2.0, since))
            if tc < 0.14 {
                let c = sin(tc / 0.14 * .pi * 0.5)
                m["all"] = Move(sx: CGFloat(1 + 0.10 * c), sy: CGFloat(1 - 0.11 * c))
            } else if tc < 1.90 {
                let u = (tc - 0.14) / 1.76
                let air = abs(sin(u * .pi * 2))
                let tilt = sin(u * .pi * 4) * (1 - u)
                m["all"] = Move(dy: CGFloat(-22 * air * (1 - 0.25 * u)), rot: CGFloat(11 * tilt), sx: CGFloat(1 - 0.06 * air), sy: CGFloat(1 + 0.08 * air))
            }
            update("tail") { $0.rot = CGFloat(30 * sin(t * 18)) }
            update("wingL") { $0.rot = CGFloat(-30 * abs(sin(t * 14))) }
            update("wingR") { $0.rot = CGFloat(30 * abs(sin(t * 14))) }
        case "happy":
            face = "happy"; mouth = "open"
            let clamped = max(0, min(1.6, since))
            if clamped < 0.10 {
                let c = sin(clamped / 0.10 * .pi * 0.5)
                m["all"] = Move(sx: CGFloat(1 + 0.08 * c), sy: CGFloat(1 - 0.09 * c))
            } else if clamped < 1.54 {
                let u = (clamped - 0.10) / 1.44
                let air = abs(sin(u * .pi * 3))
                let decay = 1 - 0.55 * u
                let squash = (1 - air) * sin(u * .pi)
                m["all"] = Move(dy: CGFloat(-16 * air * decay), sx: CGFloat(1 - 0.055 * air * decay + 0.055 * squash), sy: CGFloat(1 + 0.070 * air * decay - 0.060 * squash))
            }
            update("tail") { $0.rot = CGFloat(26 * sin(t * 15)) }
            update("earL") { $0.rot -= CGFloat(8 * abs(sin(t * 11))) }
            update("earR") { $0.rot += CGFloat(8 * abs(sin(t * 11))) }
            update("wingL") { $0.rot = CGFloat(-26 * abs(sin(t * 13))) }
            update("wingR") { $0.rot = CGFloat(26 * abs(sin(t * 13))) }
        case "sad":
            face = "sad"; mouth = "sad"
            update("earL") { $0.rot = -15 }; update("earR") { $0.rot = 15 }
            update("head") { $0.dy += 4 }; update("tail") { $0.rot = 16 }
        case "eat":
            face = "happy"; mouth = Int((t * 4.5).rounded(.down)) % 2 == 1 ? "open" : "idle"
            let chew = sin(t * 13)
            update("head") { $0.dy += CGFloat(16 + 3 * chew); $0.rot = CGFloat(1.8 * sin(t * 6.5)) }
            update("body") { $0.sx = CGFloat(1 + 0.02 * chew); $0.sy = CGFloat(1 - 0.02 * chew) }
            update("tail") { $0.rot = CGFloat(18 * sin(t * 9)) }
        case "sleep":
            face = "sleep"; mouth = "idle"
            update("head") { $0.dy += 9; $0.rot = 5 }
            update("body") { $0.sx = CGFloat(1 - 0.02 * b); $0.sy = CGFloat(1 + 0.028 * b) }
            update("tail") { $0.rot = 0 }
        default: break
        }
        return (m, face, mouth)
    }

    private static func apply(_ c: CGContext, _ pivot: CGPoint, _ move: Move) {
        c.translateBy(x: move.dx, y: move.dy)
        c.translateBy(x: pivot.x, y: pivot.y)
        c.rotate(by: move.rot * .pi / 180)
        c.scaleBy(x: move.sx == 0 ? 1 : move.sx, y: move.sy == 0 ? 1 : move.sy)
        c.translateBy(x: -pivot.x, y: -pivot.y)
    }

    private static func color(_ name: String, _ paint: [String: String]?, _ alpha: CGFloat = 1) -> CGColor {
        let hex = paint?[name] ?? named[name] ?? name
        let v = Int(hex.dropFirst(), radix: 16) ?? 0
        return CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: alpha)
    }

    private static func drawRim(_ c: CGContext, _ s: Shape, _ paint: [String: String]?) {
        guard s.rim else { return }
        c.setLineCap(.round); c.setLineJoin(.round)
        c.addPath(pathOf(s.d))
        c.setStrokeColor(color("ink", paint))
        c.setLineWidth(2 * (s.w > 0 ? s.w : outline))
        c.strokePath()
    }

    private static func drawShapeBody(_ c: CGContext, _ s: Shape, _ paint: [String: String]?, _ marks: [Shape]? = nil) {
        let path = pathOf(s.d)
        c.setLineCap(.round); c.setLineJoin(.round)
        if s.tube > 0 {
            c.addPath(path); c.setStrokeColor(color("ink", paint)); c.setLineWidth(s.tube + 2 * outline); c.strokePath()
            c.addPath(path); c.setStrokeColor(color(s.fill, paint)); c.setLineWidth(s.tube); c.strokePath()
            return
        }
        if !s.fill.isEmpty { c.addPath(path); c.setFillColor(color(s.fill, paint, s.alpha)); c.fillPath() }
        if s.base, let marks, !marks.isEmpty {
            c.saveGState(); c.addPath(path); c.clip()
            drawShapes(c, marks, paint)
            c.restoreGState()
        }
        if !s.stroke.isEmpty { c.addPath(path); c.setStrokeColor(color(s.stroke, paint, s.alpha)); c.setLineWidth(s.w > 0 ? s.w : 2); c.strokePath() }
        else if s.line && !s.rim { c.addPath(path); c.setStrokeColor(color("ink", paint)); c.setLineWidth(s.w > 0 ? s.w : outline); c.strokePath() }
    }

    private static func drawShapes(_ c: CGContext, _ shapes: [Shape], _ paint: [String: String]?, _ marks: [Shape]? = nil) {
        for s in shapes { drawRim(c, s, paint) }
        for s in shapes { drawShapeBody(c, s, paint, marks) }
    }

    static func draw(_ a: Animal, mood: String, t: Double, since: Double, box: CGRect, bowlOut: Bool = false, twinkle: Bool = true, look: CGPoint = .zero, treatId: Int = 0, petOffset: CGPoint = .zero) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let k = kinds[a.kind], d = k.designs[a.design]
        let (motionMoves, rawFace, mouth) = motion(mood, t, since, look: look)
        let face = k.faces[rawFace] != nil ? rawFace : "happy"
        var moves = motionMoves
        let variant = d.variant.isEmpty ? nil : k.variants[d.variant]
        let order = d.variant.isEmpty ? k.parts : k.orders[d.variant].map { list in list.compactMap { id in k.parts.first { $0.id == id } } } ?? k.parts
        guard let head = k.parts.first(where: { $0.id == "head" }) else { return }
        let headPivot = head.pivot ?? CGPoint(x: 100, y: 100)
        moves["head"]!.dy += (headPivot.y - 186) * (moves["body"]!.sy - 1)
        c.saveGState()
        c.setShouldAntialias(true)
        c.translateBy(x: box.minX, y: box.minY)
        c.scaleBy(x: box.width / 200, y: box.height / 200)
        let base = c.ctm
        var glints: [CGPoint] = []
        func item(_ slot: String, _ id: Int, _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat, _ withHead: Bool) {
            guard id != 0, let shapes = itemShapes[slot]?[id] else { return }
            c.saveGState()
            if withHead { apply(c, headPivot, moves["head"]!) }
            c.translateBy(x: x, y: y); c.scaleBy(x: scale, y: scale)
            drawShapes(c, shapes, nil)
            if twinkle && AnimalArt.item(slot, id)?.sparkle == true {
                let corner = slot == "hat" ? CGPoint(x: 28, y: -34) : slot == "neck" ? CGPoint(x: 30, y: 4) : slot == "bed" ? CGPoint(x: 70, y: -24) : slot == "house" ? CGPoint(x: 62, y: -128) : CGPoint(x: 24, y: -20)
                glints.append(corner.applying(c.ctm).applying(base.inverted()))
            }
            c.restoreGState()
        }
        func shapesOf(_ part: Part) -> [Shape] {
            part.id == "face" ? (k.faces[face] ?? []) : part.id == "mouth" ? (k.mouths[mouth] ?? []) : variant?[part.id] ?? part.shapes
        }
        func withPartTransform(_ part: Part, _ run: () -> Void) {
            c.saveGState()
            if part.id == "head" || part.follow == "head" { apply(c, headPivot, moves["head"]!) }
            else if part.follow == "body" { apply(c, CGPoint(x: 100, y: 186), moves["body"]!) }
            if part.id != "head", let pivot = part.pivot, let own = moves[part.id] { apply(c, pivot, own) }
            else if part.pivot == nil, let shift = moves[part.id] { c.translateBy(x: shift.dx, y: shift.dy) }
            run()
            c.restoreGState()
        }

        item("house", a.house, 100, floor, 1, false)
        item("bed", a.bed, 100, floor, 1, false)
        c.saveGState()
        c.translateBy(x:200 * petOffset.x / box.width,y:200 * petOffset.y / box.height)
        apply(c, CGPoint(x: 100, y: floor), moves["all"]!)
        var idx = 0
        while idx < order.count {
            let cel = order[idx].cel
            var end = idx + 1
            if !cel.isEmpty { while end < order.count && order[end].cel == cel { end += 1 } }
            for p in idx..<end {
                let part = order[p], list = shapesOf(part)
                withPartTransform(part) { for s in list { drawRim(c, s, d.paint) } }
            }
            for p in idx..<end {
                let part = order[p], list = shapesOf(part)
                withPartTransform(part) { for s in list { drawShapeBody(c, s, d.paint, d.marks[part.id]) } }
                if part.id == "mouth" {
                    item("neck", a.neck, k.neck.x, k.neck.y, k.neck.s, true)
                    item("hat", a.hat, k.hat.x, k.hat.y, k.hat.s, true)
                }
            }
            idx = end
        }
        c.restoreGState()
        if let front = bedFronts[a.bed] { c.saveGState(); c.translateBy(x: 100, y: floor); drawShapes(c, front, nil); c.restoreGState() }
        if since >= 1.4 && since < 4 {
            c.saveGState()
            if mood == "treat:cake" {
                c.setFillColor(NSColor.white.cgColor)
                c.fillEllipse(in: CGRect(x:96,y:106,width:10,height:7))
                c.fillEllipse(in: CGRect(x:93,y:108,width:6,height:6))
            } else if mood == "treat:seeds" {
                c.setFillColor(Sprites.color(0x8B4513).cgColor)
                for i in 0..<3 {
                    let u = CGFloat((since - 1.4) * 3 / 2.6 - Double(i))
                    if u >= 0 && u < 1 { c.fillEllipse(in: CGRect(x:101 + (i == 1 ? -85 : 85)*u,y:112 + u*(195*u - 126),width:6,height:4)) }
                }
            }
            c.restoreGState()
        }
        let eating = mood == "eat"
        let munchingTreat = mood.hasPrefix("treat:") && since >= 0 && since < 1.4 && treatShapes[treatId] != nil
        if munchingTreat, let ts = treatShapes[treatId] {
            let shrink = CGFloat(max(0.35, 1 - since / 1.6))
            c.saveGState()
            c.translateBy(x: 100, y: 128 + CGFloat(4 * sin(t * 14)))
            c.scaleBy(x: 0.95 * shrink, y: 0.95 * shrink)
            drawShapes(c, ts, nil)
            c.restoreGState()
        }
        if eating || (bowlOut && !munchingTreat) {
            let (bx, by): (CGFloat, CGFloat) = eating ? (100, 194) : (170, 192)
            if eating { c.saveGState(); c.translateBy(x: bx, y: by); drawShapes(c, foodShapes, nil); c.restoreGState() }
            item("bowl", a.bowl, bx, by, 1, false)
            if a.bowl == 0, let plain = itemShapes["bowl"]?[0] { c.saveGState(); c.translateBy(x: bx, y: by); drawShapes(c, plain, nil); c.restoreGState() }
        }
        for (i, g) in glints.enumerated() {
            let pulse = sin(t * 2.2 + Double(i) * 2.1)
            if pulse < 0.5 { continue }
            c.saveGState()
            c.translateBy(x: g.x, y: g.y)
            c.scaleBy(x: CGFloat((pulse - 0.5) * 2), y: CGFloat((pulse - 0.5) * 2))
            c.rotate(by: CGFloat((t * 40).truncatingRemainder(dividingBy: 90)) * .pi / 180)
            drawShapes(c, twinkleShapes, nil)
            c.restoreGState()
        }
        c.restoreGState()
    }

    /// One thing to wear or a treat on its own, fitted into `box`, for the shop's and wardrobe's cells.
    /// `stand`: sits on the box's bottom edge (furniture on the floor; flipped views, as the pet room is) instead of in its middle.
    static func drawIcon(_ slot: String, _ id: Int, box: CGRect, stand: Bool = false) {
        let shapes: [Shape]? = slot == "treat" ? treatShapes[id] : id == 0 && slot == "bowl" ? itemShapes["bowl"]?[0] : itemShapes[slot]?[id]
        guard let shapes, !shapes.isEmpty, let c = NSGraphicsContext.current?.cgContext else { return }
        let bounds = shapes.map { pathOf($0.d).boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -4, dy: -4)
        let scale = min(box.width / bounds.width, box.height / bounds.height)
        c.saveGState()
        c.setShouldAntialias(true)
        c.translateBy(x: box.midX, y: stand ? box.maxY : box.midY)
        c.scaleBy(x: scale, y: scale)
        c.translateBy(x: -bounds.midX, y: -(stand ? bounds.maxY : bounds.midY))
        drawShapes(c, shapes, nil)
        c.restoreGState()
    }
}
