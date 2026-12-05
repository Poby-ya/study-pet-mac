import AppKit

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

    static let slots = ["hat", "neck", "bed", "bowl"]
    /// What the pet room dresses up close: the desk's slots and the house.
    static let roomSlots = ["hat", "neck", "bed", "bowl", "house"]
    static let nameLength = 8
    func wear(_ slot: String, desk forDesk: Bool = false) -> Int {
        if forDesk { return Self.slots.firstIndex(of: slot).map { desk[$0] } ?? 0 }
        switch slot { case "hat": return hat; case "neck": return neck; case "bed": return bed; case "bowl": return bowl; case "house": return house; default: return 0 }
    }
    func with(_ slot: String, _ id: Int, desk forDesk: Bool = false) -> Animal {
        var copy = self
        if forDesk { if let i = Self.slots.firstIndex(of: slot) { copy.desk[i] = id }; return copy }
        switch slot { case "hat": copy.hat = id; case "neck": copy.neck = id; case "bed": copy.bed = id; case "bowl": copy.bowl = id; case "house": copy.house = id; default: break }
        return copy
    }
    /// As the desk draws it: in its desk outfit.
    var atDesk: Animal { var copy = self; copy.hat = desk[0]; copy.neck = desk[1]; copy.bed = desk[2]; copy.bowl = desk[3]; return copy }
    var sameOutfits: Bool { Self.slots.allSatisfy { wear($0) == wear($0, desk: true) } }
    var art: AnimalArt.Kind { AnimalArt.kinds[kind] }
    var title: String { art.designs[design].title }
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
    static func twinkle(_ t: Double, seed: Int) -> Int {
        let q = Int64((t * 4).rounded(.down))
        return (Double(q) / 4 + Double(seed) * 0.9).truncatingRemainder(dividingBy: 6) < 0.5 ? (q % 2 == 0 ? 1 : 2) : 0
    }
    var sparkles: Bool { Self.slots.contains { wear($0) != 0 && AnimalArt.item($0, wear($0))?.sparkle == true } }
}

/// The pets' art from Shared/customization.json ("pets"): pixel frames for the desk, smooth drawings up close.
enum AnimalArt {
    struct Design { let title: String; let colors: [Character: Character]; let spots: [(x: Int, y: Int, c: Character)] }
    struct Kind {
        let key: String, title: String, sound: String
        let frames: [String: [String]]
        let head: [String: (x: Int, y: Int)], neck: [String: (x: Int, y: Int)]
        let gait: [String: (x: Int, y: Int)] // a walking frame's [right, up]
        let designs: [Design]
    }
    struct Item { let slot: String, id: Int, title: String, price: Int, grid: [String], dx: Int, dy: Int, sparkle: Bool, front: Bool }
    typealias Layer = Sprites.Layer

    static let node = Customization.root["pets"] as! [String: Any]
    static func int(_ v: Any?) -> Int { (v as? NSNumber)?.intValue ?? 0 }
    private static func pair(_ v: Any) -> (x: Int, y: Int) { let a = v as? [Any] ?? [0, 0]; return (x: AnimalArt.int(a[0]), y: AnimalArt.int(a[1])) }
    private static func designOf(_ d: [String: Any]) -> Design {
        var colors: [Character: Character] = [:]
        for (key, value) in d["colors"] as? [String: String] ?? [:] { if let k = key.first, let v = value.first { colors[k] = v } }
        let spots: [(x: Int, y: Int, c: Character)] = (d["spots"] as? [[Any]] ?? []).map { s in (x: AnimalArt.int(s[0]), y: AnimalArt.int(s[1]), c: (s[2] as? String)?.first ?? "@") }
        return Design(title: d["title"] as? String ?? "", colors: colors, spots: spots)
    }
    private static func kindOf(_ k: [String: Any]) -> Kind {
        Kind(key: k["key"] as! String, title: k["title"] as! String, sound: k["sound"] as! String,
             frames: k["frames"] as! [String: [String]],
             head: (k["head"] as! [String: Any]).mapValues(AnimalArt.pair), neck: (k["neck"] as! [String: Any]).mapValues(AnimalArt.pair),
             gait: (k["gait"] as? [String: Any] ?? [:]).mapValues(AnimalArt.pair),
             designs: (k["designs"] as! [[String: Any]]).map(AnimalArt.designOf))
    }
    private static func itemOf(_ i: [String: Any]) -> Item {
        Item(slot: i["slot"] as! String, id: AnimalArt.int(i["id"]), title: i["title"] as! String, price: AnimalArt.int(i["price"]), grid: i["grid"] as! [String],
             dx: AnimalArt.int(i["dx"]), dy: AnimalArt.int(i["dy"]), sparkle: i["sparkle"] as? Bool ?? false, front: i["front"] as? Bool ?? false)
    }

    static let width = AnimalArt.int(node["width"]), height = AnimalArt.int(node["height"])
    static let kinds: [Kind] = (node["kinds"] as! [[String: Any]]).map(AnimalArt.kindOf)
    static let items: [Item] = (node["items"] as! [[String: Any]]).map(AnimalArt.itemOf)
    static let treats: [(id: Int, title: String, price: Int, grid: [String])] = (node["treats"] as! [[String: Any]]).map { t in
        (id: AnimalArt.int(t["id"]), title: t["title"] as? String ?? "", price: AnimalArt.int(t["price"]), grid: t["grid"] as? [String] ?? [])
    }
    private static let bowlGrid = node["bowl"] as! [String], food = node["food"] as! [String]
    /// Before a pet is chosen: an egg at its spot, rocking now and then. Clicking it opens the pet room.
    static let egg = node["egg"] as! [String]
    static func eggLayers(_ t: Double) -> [Layer] {
        let q = Int64((t * 4).rounded(.down)) % 24 // a little rock every six seconds
        let dx = q == 0 || q == 2 ? 1 : q == 1 || q == 3 ? -1 : 0
        return [Layer(egg, (width - egg[0].count) / 2 + dx, height - egg.count)]
    }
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
    static func drawDesk(_ a: Animal, _ frame: String, left: CGFloat, top: CGFloat, scale: CGFloat, bowl: Bool = false, food: Bool = false, twinkle: Int = 0, facingLeft: Bool = false) {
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
    static func owned() -> Set<String> { Set(Settings.get("animalOwn").split(separator: ",").map(String.init)) }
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
            + treats.reduce(0) { sum, t in sum + t.value.bought * (AnimalArt.treats.first { $0.id == t.key }?.price ?? 0) }
    }
    /// Shortened records can leave less than was spent: it shows as 0, and nothing bought is taken back.
    static func balance(_ minutes: Int, _ owned: [String], _ treats: [Int: (bought: Int, eaten: Int)], spentBefore: Int = 0) -> Int {
        max(0, minutes - max(0, spent(owned, treats) - spentBefore))
    }
    static func balance(_ minutes: Int) -> Int { balance(minutes, Array(owned()), treats(), spentBefore: start().spentBefore) }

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
        try Settings.set("animalOwn", list.joined(separator: ","))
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
    struct Shape { var d = "", fill = "", stroke = ""; var w: CGFloat = 0, alpha: CGFloat = 1, tube: CGFloat = 0; var line = true, base = false }
    struct Part { let id: String, follow: String; let pivot: CGPoint?; let shapes: [Shape] }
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
                  line: (s["line"] as? NSNumber)?.intValue != 0, base: s["base"] != nil)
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
            return Part(id: p["id"] as? String ?? "", follow: p["follow"] as? String ?? "", pivot: pivot, shapes: AnimalPortrait.shapes(p["shapes"]))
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

    /// How the pet moves at time t (seconds), in a mood: idle, happy (for `since` seconds), sad, eat, sleep, or pat
    /// (being stroked: eyes shut, leaning into the hand). `look` (-1..1 each way) is where the pointer is from its
    /// head: it turns and glances that way (2026-12-06). Windows matches.
    /// Each part: a shift, a turn in degrees about its pivot, a stretch upward (breathing).
    struct Move { var dx: CGFloat = 0, dy: CGFloat = 0, rot: CGFloat = 0, sy: CGFloat = 1 }
    static func motion(_ mood: String, _ t: Double, _ since: Double, look: CGPoint = .zero) -> (moves: [String: Move], face: String, mouth: String) {
        let b = sin(t * 2.4)
        var m: [String: Move] = [
            "body": Move(sy: CGFloat(1 + 0.018 * b)),
            // The head has no breath of its own: draw lets it ride the chest (user, 2026-12-06: the neck heaved).
            "head": Move(rot: CGFloat(2.5 * sin(t * 0.8))),
            "tail": Move(rot: CGFloat(12 * sin(t * 2.6))),
            "earL": Move(rot: CGFloat(-3 * sin(t * 1.7))),
            "earR": Move(rot: CGFloat(3 * sin(t * 1.7 + 1))),
            "wingL": Move(), "wingR": Move(),
            "all": Move(), // the whole pet, about its feet
        ]
        var face = t.truncatingRemainder(dividingBy: 3.9) < 0.13 ? "blink" : "open"
        var mouth = t.truncatingRemainder(dividingBy: 9) < 0.8 ? "open" : "idle"
        if (t + 1.3).truncatingRemainder(dividingBy: 5.3) < 0.2 { m["earR"]!.rot += 14 }
        if mood != "eat" && mood != "sleep" {
            m["head"]!.dx += look.x * 3; m["head"]!.dy += look.y * 2; m["head"]!.rot += look.x * 6
            m["face"] = Move(dx: look.x * 3, dy: look.y * 2)
        }
        switch mood {
        case "pat":
            face = "happy"; mouth = "idle"
            m["head"]!.dy += 3; m["head"]!.rot += look.x * 6 + CGFloat(3 * sin(t * 3))
            m["earL"]!.rot = -12; m["earR"]!.rot = 12
            m["tail"]!.rot = CGFloat(20 * sin(t * 3))
            m["body"]!.sy = CGFloat(1 + 0.03 * sin(t * 3))
        case "happy":
            face = "happy"; mouth = "open"
            // The whole pet hops, not the head alone (which stretched the neck): three hops that land as the
            // mood ends, a little taller in the air and squashed on landing.
            let hop = abs(sin(since * .pi * 3 / 1.6))
            m["all"] = Move(dy: CGFloat(-12 * hop), sy: CGFloat(1 + 0.05 * hop - 0.05 * (1 - hop) * sin(.pi * min(1, max(0, since / 1.6)))))
            m["tail"]!.rot = CGFloat(24 * sin(t * 14))
            m["wingL"]!.rot = CGFloat(-25 * abs(sin(t * 12)))
            m["wingR"]!.rot = CGFloat(25 * abs(sin(t * 12)))
        case "sad":
            face = "sad"; mouth = "sad"
            m["earL"]!.rot = -16; m["earR"]!.rot = 16
            m["head"]!.dy += 4; m["tail"]!.rot = 18
        case "eat":
            face = "happy"; mouth = (t * 4).rounded(.down).truncatingRemainder(dividingBy: 2) == 1 ? "open" : "idle"
            m["head"]!.dy += CGFloat(20 + 2 * sin(t * 12)); m["head"]!.rot = 0
        case "sleep":
            face = "sleep"; mouth = "idle"
            m["head"]!.dy += 10; m["head"]!.rot = 6
            m["body"]!.sy = CGFloat(1 + 0.03 * b); m["tail"]!.rot = 0
        default: break
        }
        return (m, face, mouth)
    }

    private static func apply(_ c: CGContext, _ pivot: CGPoint, _ move: Move) {
        c.translateBy(x: move.dx, y: move.dy)
        c.translateBy(x: pivot.x, y: pivot.y)
        c.rotate(by: move.rot * .pi / 180) // y runs down here: positive turns clockwise, as on Windows
        c.scaleBy(x: 1, y: move.sy == 0 ? 1 : move.sy)
        c.translateBy(x: -pivot.x, y: -pivot.y)
    }

    private static func color(_ name: String, _ paint: [String: String]?, _ alpha: CGFloat = 1) -> CGColor {
        let hex = paint?[name] ?? named[name] ?? name
        let v = Int(hex.dropFirst(), radix: 16) ?? 0
        return CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: alpha)
    }

    private static func drawShape(_ c: CGContext, _ s: Shape, _ paint: [String: String]?, _ marks: [Shape]? = nil) {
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
            for mark in marks { drawShape(c, mark, paint) }
            c.restoreGState()
        }
        if !s.stroke.isEmpty { c.addPath(path); c.setStrokeColor(color(s.stroke, paint, s.alpha)); c.setLineWidth(s.w > 0 ? s.w : 2); c.strokePath() }
        else if s.line { c.addPath(path); c.setStrokeColor(color("ink", paint)); c.setLineWidth(s.w > 0 ? s.w : outline); c.strokePath() }
    }
    private static func drawShapes(_ c: CGContext, _ shapes: [Shape], _ paint: [String: String]?, _ marks: [Shape]? = nil) { for s in shapes { drawShape(c, s, paint, marks) } }

    /// The pet in a 200 x 200 box at `box` (scaled to fit), in a flipped context. `bowlOut` puts its bowl beside it;
    /// eating brings it in front, filled. The dearest things twinkle when `twinkle`.
    static func draw(_ a: Animal, mood: String, t: Double, since: Double, box: CGRect, bowlOut: Bool = false, twinkle: Bool = true, look: CGPoint = .zero) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let k = kinds[a.kind], d = k.designs[a.design]
        let (motionMoves, face, mouth) = motion(mood, t, since, look: look)
        var moves = motionMoves
        let variant = d.variant.isEmpty ? nil : k.variants[d.variant]
        let order = d.variant.isEmpty ? k.parts : k.orders[d.variant].map { list in list.compactMap { id in k.parts.first { $0.id == id } } } ?? k.parts
        guard let head = k.parts.first(where: { $0.id == "head" }) else { return }
        let headPivot = head.pivot ?? CGPoint(x: 100, y: 100)
        moves["head"]!.dy += (headPivot.y - 186) * (moves["body"]!.sy - 1) // where the breath carries the chin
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
                glints.append(corner.applying(c.ctm).applying(base.inverted())) // in the box's 200 x 200
            }
            c.restoreGState()
        }
        item("house", a.house, 100, floor, 1, false) // behind everything, the cushion in front of its door
        item("bed", a.bed, 100, floor, 1, false)
        c.saveGState()
        apply(c, CGPoint(x: 100, y: floor), moves["all"]!)
        for part in order {
            c.saveGState()
            if part.id == "head" || part.follow == "head" { apply(c, headPivot, moves["head"]!) }
            else if part.follow == "body" { apply(c, CGPoint(x: 100, y: 186), moves["body"]!) }
            if part.id != "head", let pivot = part.pivot, let own = moves[part.id] { apply(c, pivot, own) }
            else if part.id == "face", let glance = moves["face"] { c.translateBy(x: glance.dx, y: glance.dy) } // the eyes, a little further
            let shapes = part.id == "face" ? (k.faces[face] ?? []) : part.id == "mouth" ? (k.mouths[mouth] ?? []) : variant?[part.id] ?? part.shapes
            drawShapes(c, shapes, d.paint, d.marks[part.id])
            c.restoreGState()
            if part.id == "mouth" {
                item("neck", a.neck, k.neck.x, k.neck.y, k.neck.s, true)
                item("hat", a.hat, k.hat.x, k.hat.y, k.hat.s, true)
            }
        }
        c.restoreGState()
        if let front = bedFronts[a.bed] { c.saveGState(); c.translateBy(x: 100, y: floor); drawShapes(c, front, nil); c.restoreGState() }
        let eating = mood == "eat"
        if eating || bowlOut {
            let (bx, by): (CGFloat, CGFloat) = eating ? (100, 194) : (170, 192)
            if eating { c.saveGState(); c.translateBy(x: bx, y: by); drawShapes(c, foodShapes, nil); c.restoreGState() }
            item("bowl", a.bowl, bx, by, 1, false)
            if a.bowl == 0, let plain = itemShapes["bowl"]?[0] { c.saveGState(); c.translateBy(x: bx, y: by); drawShapes(c, plain, nil); c.restoreGState() }
        }
        // A twinkle on each of the dearest things, coming and going.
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
    static func drawIcon(_ slot: String, _ id: Int, box: CGRect) {
        let shapes: [Shape]? = slot == "treat" ? treatShapes[id] : id == 0 && slot == "bowl" ? itemShapes["bowl"]?[0] : itemShapes[slot]?[id]
        guard let shapes, !shapes.isEmpty, let c = NSGraphicsContext.current?.cgContext else { return }
        let bounds = shapes.map { pathOf($0.d).boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -4, dy: -4)
        let scale = min(box.width / bounds.width, box.height / bounds.height)
        c.saveGState()
        c.setShouldAntialias(true)
        c.translateBy(x: box.midX, y: box.midY)
        c.scaleBy(x: scale, y: scale)
        c.translateBy(x: -bounds.midX, y: -bounds.midY)
        drawShapes(c, shapes, nil)
        c.restoreGState()
    }
}
