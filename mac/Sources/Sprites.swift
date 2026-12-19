import AppKit

/// One pet's appearance, the same code as Look in the Windows app's Sprites.cs: gender,
/// then one digit each for hairstyle, hair colour, top, top colour, bottoms and ribbon
/// colour ("g213402"). An older version reads each digit modulo its own, smaller counts.
struct Look: Equatable {
    static let hairStyles = 8
    static let hairColors = 5
    static let tops = 9
    static let topColors = 10
    static let bottoms = 8     // 0-3 trousers, 4-7 skirt (girls only)
    static let ribbons = 6

    var customization: Customization?
    func withCustomization(_ value: Customization?) -> Look {var result=self;result.customization=value;return result}
    var extra = "0000000"
    var accessory: Int { Int(Array(extra)[0].asciiValue! - 48) }
    var skin: Int { Int(Array(extra)[1].asciiValue! - 48) }
    var hat: Int { Int(Array(extra)[2].asciiValue! - 48) }
    var sleeve: Int { Int(Array(extra)[3].asciiValue! - 48) }
    var leftHanded: Bool { Array(extra)[4] == "1" }
    var bag: Int { Int(Array(extra)[6].asciiValue! - 48) }
    // Older seven-digit looks keep all additions visible.
    var additions: Int { extra.count == 8 ? Int(Array(extra)[7].asciiValue! - 48) : 7 }
    func withAdditions(_ value: Int) -> Look { withExtras(String(extra.prefix(7)) + String(value & 7)) }
    func withExtras(_ value: String) -> Look {
        var result = self
        result.extra = value.range(of: "^[0-3][0-3][0-2][0-3][0-1][0-3][0-3][0-7]?$", options: .regularExpression) != nil ? value : "0000000"
        return result
    }
    let girl: Bool
    let hair: Int
    let hairColor: Int
    let top: Int
    let topColor: Int
    let bottom: Int
    let ribbon: Int

    init(girl: Bool, _ hair: Int, _ hairColor: Int, _ top: Int, _ topColor: Int, _ bottom: Int, _ ribbon: Int) {
        self.girl = girl
        self.hair = hair % Look.hairStyles
        self.hairColor = hairColor % Look.hairColors
        self.top = top % Look.tops
        self.topColor = topColor % Look.topColors
        self.bottom = bottom % Look.bottoms
        self.ribbon = ribbon % Look.ribbons
    }

    var skirt: Bool { bottom >= 4 }

    var code: String { "\(girl ? "g" : "b")\(hair)\(hairColor)\(top)\(topColor)\(bottom)\(ribbon)" }

    /// A friend on an older version sends no code; they get a plain look of their gender.
    static func parse(_ code: String, girl: Bool) -> Look {
        guard code.range(of: "^[bg][0-9]{6}$", options: .regularExpression) != nil else {
            return Look(girl: girl, 0, 0, girl ? 2 : 0, girl ? 2 : 0, 0, 0)
        }
        let d = code.unicodeScalars.map { Int($0.value) - 48 }
        return Look(girl: code.hasPrefix("g"), d[1], d[2], d[3], d[4], d[5], d[6])
    }

    static func random(girl: Bool) -> Look {
        Look(girl: girl, .random(in: 0..<hairStyles), .random(in: 0..<hairColors), .random(in: 0..<tops),
             .random(in: 0..<topColors), .random(in: 0..<(girl ? bottoms : 4)), .random(in: 0..<ribbons))
    }
}
/// The pets as pixel art: grids of characters where one character is one pixel ('.' is
/// transparent). All art, colours, poses and routines come from Shared/customization.json (see
/// tools/build-customization.cjs); this composes them, pixel for pixel like Sources/Sprites.cs.
enum Sprites {
    static let width = 52
    static let height = 40
    static let clockSize = 31

    /// The person sits a little right of the desk's middle, leaving the left end of the
    /// desk top free for the nameplate (cols 1..16).
    static let dx = 15

    enum Pose: String, CaseIterable {
        case empty = "Empty", writeA = "WriteA", writeB = "WriteB", writeC = "WriteC", writeD = "WriteD", writePause = "WritePause", ponder = "Ponder", readA = "ReadA", readB = "ReadB", bookNudgeA = "BookNudgeA", bookNudgeB = "BookNudgeB", restHands = "RestHands", content = "Content", glanceLeft = "GlanceLeft", glanceRight = "GlanceRight", lookLeft = "LookLeft", lookRight = "LookRight", lookUp = "LookUp", lookWindow = "LookWindow"
        case pageLift = "PageLift", turnPage = "TurnPage", pageSettle = "PageSettle", bookmark = "Bookmark", stretchHalf = "StretchHalf", stretchUp = "StretchUp", stretchLeft = "StretchLeft", stretchRight = "StretchRight", oops = "Oops", oopsFall = "OopsFall", bend = "Bend", pickUp = "PickUp", recover = "Recover", found = "Found"
        case teaReach = "TeaReach", teaHold = "TeaHold", teaLift = "TeaLift", teaSip = "TeaSip", cheer = "Cheer", yawnStart = "YawnStart", yawn = "Yawn", yawnEnd = "YawnEnd", nodA = "NodA", nodB = "NodB", nodC = "NodC", startle = "Startle", munchA = "MunchA", munchB = "MunchB", cookieSmall = "CookieSmall", crumbs = "Crumbs"
        case think = "Think", idea = "Idea", spinA = "SpinA", spinB = "SpinB", spinC = "SpinC", spinD = "SpinD", chinRest = "ChinRest", chinRestB = "ChinRestB", scratchA = "ScratchA", scratchB = "ScratchB", neckLeft = "NeckLeft", neckRight = "NeckRight", eraseA = "EraseA", eraseB = "EraseB", blowCrumbs = "BlowCrumbs"
        case foldArms = "FoldArms", dozeA = "DozeA", dozeB = "DozeB", stand = "Stand", waveA = "WaveA", waveB = "WaveB", packR = "PackR", packBoth = "PackBoth", packWaveA = "PackWaveA", packWaveB = "PackWaveB"
        case leanBackA = "LeanBackA", leanBackB = "LeanBackB", pillowA = "PillowA", pillowB = "PillowB", sitWaveLeftA = "SitWaveLeftA", sitWaveLeftB = "SitWaveLeftB", sitWaveRightA = "SitWaveRightA", sitWaveRightB = "SitWaveRightB"
    }

    /// A friend on their feet: walking, carrying a bag (their left arm is the one holding it),
    /// waving, cheering, with the right arm held out to tap (the arm itself comes from
    /// `reachLayers`), or just standing.
    enum Visiting: CaseIterable { case walk, carry, wave, reach, cheer, stand }

    /// A drink at the right end of the desk, picked at random for each study session.
    enum Drink: Int { case none, icedCoffee, mug, can, beer, soju }
    static let drinks = 5

    struct Layer {
        let grid: [String]
        let x: Int
        let y: Int
        init(_ grid: [String], _ x: Int, _ y: Int) {
            self.grid = grid
            self.x = x
            self.y = y
        }
    }

    static func color(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
    private static func color(_ hex: String) -> NSColor { color(Int(hex.dropFirst(), radix: 16) ?? 0) }
    private static func colors(_ table: [String: String]) -> [Character: NSColor] {
        var out: [Character: NSColor] = [:]
        for (key, value) in table { out[Character(key)] = color(value) }
        return out
    }
    static func art(_ name: String) -> [String] { Customization.artwork(name) }

    private static let root = Customization.root
    private static let colorData = root["colors"] as! [String: Any]
    static let palette = colors(root["palette"] as! [String: String])
    private static let hairColorSet = (colorData["hair"] as! [[String]]).map { $0.map { color($0) } }
    private static let topColorSet = (colorData["tops"] as! [[String]]).map { $0.map { color($0) } }
    private static let bottomColorSet = (colorData["bottoms"] as! [String]).map { color($0) }
    private static let bottomTones = (colorData["bottomTones"] as! [[String]]).map { $0.map { color($0) } } // shade, accent
    private static let ribbonSet = (colorData["ribbons"] as! [String]).map { color($0) }
    private static let skinSet = (colorData["skins"] as! [String]).map { color($0) }

    private struct ArmRig {
        var elbowX: Int, elbowY: Int, handX: Int, handY: Int, layer: Int
        var flipped: ArmRig { ArmRig(elbowX: 30 - elbowX, elbowY: elbowY, handX: 30 - handX, handY: handY, layer: layer) }
        init?(_ value: Any?) {
            guard let a = value as? [Int], a.count >= 4 else { return nil }
            elbowX = a[0]; elbowY = a[1]; handX = a[2]; handY = a[3]; layer = a.count > 4 ? a[4] : 2
        }
        init(elbowX: Int, elbowY: Int, handX: Int, handY: Int, layer: Int) {
            self.elbowX = elbowX; self.elbowY = elbowY; self.handX = handX; self.handY = handY; self.layer = layer
        }
    }
    private struct Rig {
        var eyes = "Open", mouth = "Small"
        var book: String?, lap: String?, drink: String?, mark: String?, itemArt: String?, itemSide: String?
        var y = 4, b = 20, x = 0, n = 0, z = 0, itemX = 0, itemY = 0
        var front = false, flip = false, lid = false
        var blend = 1.0
        var l: ArmRig?, r: ArmRig?
        var p: [Int]?, q: [Int]?
        init(_ d: [String: Any]) {
            eyes = d["e"] as? String ?? "Open"; mouth = d["m"] as? String ?? "Small"
            book = d["book"] as? String; lap = d["lap"] as? String; drink = d["drink"] as? String; mark = d["mark"] as? String
            y = d["y"] as? Int ?? 4; b = d["b"] as? Int ?? 20; x = d["x"] as? Int ?? 0; n = d["n"] as? Int ?? 0; z = d["z"] as? Int ?? 0
            front = d["front"] != nil; flip = d["flip"] != nil; lid = d["lid"] != nil
            blend = d["blend"] as? Double ?? 1
            l = ArmRig(d["L"]); r = ArmRig(d["R"]); p = d["P"] as? [Int]; q = d["Q"] as? [Int]
            if let item = d["item"] as? [Any] { itemArt = item[0] as? String; itemSide = item[1] as? String; itemX = item[2] as? Int ?? 0; itemY = item[3] as? Int ?? 0 }
        }
        /// For a left-handed pet: arms and pencil swapped, or only the pencil where each hand has its own job.
        var flipped: Rig {
            var copy = self
            if !flip { copy.p = q ?? p; return copy }
            copy.l = r?.flipped; copy.r = l?.flipped
            if let p { copy.p = [31 - p[0], p[1], 31 - p[2], p[3]] }
            return copy
        }
    }
    private static let rigs: [String: Rig] = (root["rigs"] as! [String: [String: Any]]).mapValues { Rig($0) }
    private static func rigOf(_ pose: Pose, _ look: Look) -> Rig {
        let rig = rigs[pose.rawValue]!
        return look.leftHanded ? rig.flipped : rig
    }
    /// How long, in ticks (four a second), this pose takes to settle from the one before.
    static func blendTicks(_ pose: Pose) -> Double { pose == .empty ? 0 : rigs[pose.rawValue]!.blend }
    static var rigNames: Set<String> { Set(rigs.keys) }

    private static func round(_ value: Double) -> Int { Int((value + 0.5).rounded(.down)) }
    private static func lerp(_ a: Int, _ b: Int, _ t: Double) -> Int { round(Double(a) + Double(b - a) * t) }
    private static func mirror(_ grid: [String]) -> [String] { grid.map { String($0.reversed()) } }

    // ---- Heads ----------------------------------------------------------------------------------

    private static let faceData = root["face"] as! [String: Any]
    private static func face(_ eyes: String, _ mouth: String, marks: [[Any]] = []) -> [String] {
        var rows = (faceData["rows"] as! [String]).map { Array($0) }
        let parts = [marks, (faceData["eyes"] as! [String: [[Any]]])[eyes]!, (faceData["mouths"] as! [String: [[Any]]])[mouth]!]
        for part in parts {
            for mark in part {
                let row = mark[0] as! Int, col = mark[1] as! Int
                for (i, c) in (mark[2] as! String).enumerated() { rows[row][col + i] = c }
            }
        }
        return rows.map { String($0) }
    }

    /// Hair hanging behind the face, then the head itself with anything worn on it.
    private static func headLayers(_ look: Look, _ eyes: String, _ mouth: String, _ x: Int, _ y: Int, lag: Int = 0, marks: [[Any]] = [], chest: Int = 0) -> ([Layer], [Layer]) {
        let custom = look.customization
        let newHair = (custom?.value("hair") ?? 0) >= 8
        let ribbon = look.additions & 1 != 0
        let style = (root["hair"] as! [String: [[String: Any]]])[look.girl ? "girl" : "boy"]![look.hair]
        func place(_ layer: [Any]) -> Layer {
            let name = layer[0] as! String
            return Layer(layer.count > 3 ? mirror(art(name)) : art(name), x + (layer[1] as! Int), y + (layer[2] as! Int))
        }
        let crown = newHair ? Array(repeating: String(repeating: ".", count: 18), count: 10) : art(style["crown"] as! String)
        var back: [Layer] = []
        if !newHair, let backs = style["back"] as? [[Any]] { for layer in backs { let placed = place(layer); back.append(Layer(placed.grid, placed.x + lag, placed.y)) } }
        var front = [Layer(crown + face(eyes, mouth, marks: marks), x, y)]
        if !newHair {
            if let fronts = style["front"] as? [[Any]] { for layer in fronts { front.append(place(layer)) } }
            if ribbon && style["bow"] != nil { front.append(Layer(art("Bow"), x + 11, y + 1)) }
            if ribbon && style["pin"] != nil { front.append(Layer(art("Hairpin"), x + 13, y + 7)) }
        }
        if let custom { front.insert(contentsOf: custom.layers("hair", x, y), at: 1) }
        // A hat pulled down to its `cut` row hides the hair above it, and with it any bun, bow or hairpin.
        if let reach = custom?.worn("dye")?["mask"] as? [String] {
            let mask = reach.map { Array($0) } // the pixels of the hair it colours, from four left of and four above the head
            func dyed(_ layer: Layer) -> Layer {
                let rows = layer.grid.enumerated().map { j, row -> String in
                    var line = Array(row)
                    for k in line.indices where line[k] == "h" || line[k] == "H" {
                        let row = max(0, min(mask.count - 1, layer.y + j - y + 4)), column = max(0, min(mask[0].count - 1, layer.x + k - x + 4))
                        line[k] = mask[row][column] == "#" ? "H" : "h"
                    }
                    return String(line)
                }
                return Layer(rows,layer.x,layer.y)
            }
            back = back.map(dyed); front = front.map(dyed)
        }
        let cut = custom != nil ? custom?.hatCut : look.additions & 4 != 0 && (1...2).contains(look.hat) ? 4 : nil
        if let cut {
            func clipped(_ layer: Layer) -> Layer {
                Layer(layer.grid.enumerated().map { j, row in layer.y+j < y+cut ? String(repeating:".",count:row.count) : row },layer.x,layer.y)
            }
            back = back.map(clipped); front = front.map(clipped)
        }
        // Without a ribbon the ties in the hair fade into it. What is worn over it (a scarf, a bow tie, a headband) keeps the ribbon's colour.
        if !ribbon {
            func plain(_ l: Layer) -> Layer { Layer(l.grid.map { $0.replacingOccurrences(of: "R", with: "h") }, l.x, l.y) }
            back = back.map(plain); front = front.map(plain)
        }
        if cut == nil, custom.map({ $0.on("head") && $0.value("head") == 1 }) ?? (look.accessory == 2) { front.append(Layer(art("StarClip"), x + 12, y + 5)) }
        if custom.map({ $0.on("ear") && $0.value("ear") == 1 }) ?? (look.accessory == 3) {
            back.append(Layer(art("EarBand"), x, y + 4))
            front.append(Layer(art("EarPad"), x - 1, y + 9))
            front.append(Layer(art("EarPad"), x + 16, y + 9))
        }
        if let custom { front += custom.headLayers(x, y, chest: chest) }
        if look.additions & 4 != 0 && look.hat == 1 { front.append(Layer(art("Hat1"), x + 1, y + 1)) }
        if look.additions & 4 != 0 && look.hat == 2 { front.append(Layer(art("Hat2"), x - 1, y + 1)) }
        return (back, front)
    }

    // ---- Bodies ---------------------------------------------------------------------------------

    /// One torso for sitting and standing; seated, only the part the desk doesn't hide is needed.
    private static func body(_ look: Look, seated: Bool = false) -> [String] {
        var rows = (root["bodies"] as! [[String]])[look.top]
        if !seated { rows += look.customization?.worn("bottom").map { Array(Customization.grid($0).prefix(3)) } ?? (root["waist"] as! [String: [String]])[look.skirt ? "skirt" : "pants"]! }
        if let custom = look.customization {
            let mask = rows.map { Array($0) }
            for layer in custom.layers("top") + custom.layers("outer") {
                var cells = rows.map { Array($0) }
                for (y, line) in layer.grid.enumerated() {
                    for (x, c) in line.enumerated() {
                        let xx = x + layer.x, yy = y + layer.y
                        if yy < cells.count && xx < cells[yy].count && "AaCJRw".contains(mask[yy][xx]) && c != "." { cells[yy][xx] = c }
                    }
                }
                rows = cells.map { String($0) }
            }
        }
        return rows
    }

    /// Legs; a walking step lifts one foot by taking a row out of that leg.
    private static func legs(_ look: Look, lifted: Int) -> [String] {
        let wear = look.customization?.worn("bottom"), hem = wear?["hem"] as? Int ?? 0 // a skirt's rows hang still over moving legs
        var rows = wear.map { Array(Customization.grid($0).dropFirst(3)) } ?? art(look.skirt ? "BareLegs" : "Trousers")
        if let shoes = look.customization?.worn("shoes") {
            let pair = Customization.grid(shoes).map { Array($0) }, top = shoes["y"] as! Int
            rows = rows.enumerated().map { i, row in i < top || i < hem ? row : String(row.enumerated().map { x, c in pair[i - top][x] == "." ? c : pair[i - top][x] }) }
        }
        if lifted == 0 { return rows }
        let from = lifted == 1 ? 0 : 10
        return rows.enumerated().map { i, row in
            var cells = Array(row)
            let source = Array(i < max(1, hem) ? row : i + 1 < rows.count ? rows[i + 1] : String(repeating: ".", count: 20))
            for c in from..<(from + 10) { cells[c] = source[c] }
            return String(cells)
        }
    }

    /// An arm or a pencil along a path of joints: every point stamps a size×size block
    /// (the last one `tip`) and the whole gets a one-pixel outline, except next to an
    /// arm's first point, where it grows out of the body.
    private static func stroke(_ path: [(Int, Int)], size: Int, fill: (Int, Int) -> Character, tip: Character, rooted: Bool) -> Layer {
        var points = [path[0]]
        for i in 1..<path.count {
            let (x0, y0) = path[i - 1], (x1, y1) = path[i]
            let n = max(abs(x1 - x0), abs(y1 - y0))
            if n > 0 { for s in 1...n { points.append((x0 + round(Double((x1 - x0) * s) / Double(n)), y0 + round(Double((y1 - y0) * s) / Double(n)))) } }
        }
        struct Cell: Hashable { let x: Int, y: Int }
        var cells: [Cell: Character] = [:]
        for (i, point) in points.enumerated() {
            for dy in 0..<size { for dx in 0..<size { cells[Cell(x: point.0 + dx, y: point.1 + dy)] = i == points.count - 1 ? tip : fill(i, points.count) } }
        }
        let root = points[0]
        for cell in Array(cells.keys) {
            for near in [Cell(x: cell.x - 1, y: cell.y), Cell(x: cell.x + 1, y: cell.y), Cell(x: cell.x, y: cell.y - 1), Cell(x: cell.x, y: cell.y + 1)] {
                let atRoot = rooted && near.x >= root.0 - 1 && near.x <= root.0 + size && near.y >= root.1 - 1 && near.y <= root.1 + size
                if cells[near] == nil && !atRoot { cells[near] = "k" }
            }
        }
        if rooted, let end = points.last {
            for (y, row) in art("Hand").enumerated() {
                for (x, c) in row.enumerated() where c != "." { cells[Cell(x: end.0 - 1 + x, y: end.1 - 1 + y)] = c }
            }
        }
        let left = cells.keys.map { $0.x }.min()!, top = cells.keys.map { $0.y }.min()!
        let right = cells.keys.map { $0.x }.max()!, bottom = cells.keys.map { $0.y }.max()!
        let grid = (top...bottom).map { y in String((left...right).map { x in cells[Cell(x: x, y: y)] ?? "." }) }
        return Layer(grid, left, top)
    }

    /// An arm from the shoulder to a hand, the sleeve patterned like the top.
    private static func arm(_ look: Look, _ path: (Int, Int)...) -> Layer {
        let coat = (look.customization?.worn("outer")?["arm"] as? String).map(Array.init)
        return stroke(path, size: 2, fill: { i, count in
            if let coat { return coat[i >= count - 3 ? 1 : 0] }
            if look.sleeve == 1 && i >= count - 3 { return "C" }
            if look.sleeve == 3 && i >= count - 3 { return "R" }
            switch look.top {
            case 1: return i >= count - 3 ? "a" : "A" // sweater cuff
            case 3: return i % 2 == 0 ? "C" : "A"     // stripes
            default: return "A"
            }
        }, tip: look.sleeve == 2 ? coat?[0] ?? "A" : "s", rooted: true)
    }

    /// A pencil from its eraser to its tip; a chosen pen (`pen` slot) paints its own two letters.
    private static func pencil(_ look: Look, _ path: (Int, Int)...) -> Layer {
        let ink = (look.customization?.worn("pen")?["ink"] as? [String])?.compactMap { $0.first } ?? ["r", "p"]
        return stroke(path, size: 1, fill: { i, _ in i == 0 ? ink[0] : ink[1] }, tip: "k", rooted: false)
    }

    // ---- Composing poses ------------------------------------------------------------------------

    /// Every grid a look can use, for the self-test.
    static func grids(_ look: Look) -> [[String]] {
        var all: [[String]] = []
        for pose in Pose.allCases { all += compose(pose, look, alert: true).map { $0.grid } }
        for name in Customization.baseArtNames { all.append(art(name)) }
        for pose in Visiting.allCases {
            for alt in [false, true] {
                all += visitor(look, pose, alt: alt).map { $0.grid }
                all += visitor(look, pose, alt: alt, leftHand: true).map { $0.grid }
            }
        }
        all += reachLayers(look, down: true).map { $0.grid }
        return all
    }

    static func isKnownColor(_ c: Character) -> Bool { c == "." || palette[c] != nil || "hHAaCJRZ&".contains(c) }

    /// What surrounds a desk. `seed` comes from the owner's name, so everyone sees the same
    /// bag and sticker; `lit` turns on the lamp (its light is drawLampGlow and drawLampPool);
    /// `away` takes the bag and drink too (stepping over to a friend leaves them).
    struct Decor: Equatable {
        var drink: Drink = .none
        var laptop = false
        var seed = 0
        var lit = false
        var away = false
        var packed = false
        var clock = Date()
        /// The desk prop's life: the timer's minutes, a plant's growth (0..2), books in the stack (1..5),
        /// -1 for its usual look (a friend's desk); a vase blooms and a mug steams while `studying`.
        var minutes = -1
        var growth = -1
        var books = -1
        var studying = true
        /// Focus mode: the study effect holds still.
        var still = false
        var cover: Int? = nil
        /// Where the study effect is in its round, in quarters of a second; it never follows the sitter's own moves.
        var tick = 0
        /// How they feel (Feelings.all; 0 none), which of its faces shows now (0 their own), and whether its burst is playing instead of the effect.
        var feeling = 0
        var face = 0
        var flare = false
        var special = 0
    }

    /// The bag on its hook, in the bag colour; a chosen shape (`bagShape`) keeps the backpack's 8x12 box.
    static func bagArt(_ look: Look) -> [String] {
        let tint = String(Array("ztgprV")[look.bag])
        return (look.customization?.worn("bagShape").map { Customization.grid($0) } ?? art("Bag")).map { $0.replacingOccurrences(of: "M", with: tint).replacingOccurrences(of: "H", with: "i") }
    }

    /// On the desk's front and hook: its stickers and bag.
    private static func deskScene(_ d: Decor, _ look: Look) -> [Layer] {
        var layers: [Layer] = []
        if !d.away { layers.append(Layer(bagArt(look), 50, 28)); layers += look.customization?.layers("charm",50,28) ?? [] }
        return layers
    }

    /// A cup's corner and the hand holding it, for each stage of raising it to the lips.
    /// The subject picks the book's cover; a colour too close to the top moves on to the next.
    private static func bookCover(_ look: Look, _ i: Int) -> String {
        let covers = Array("BzgVy"), clash = Array("zgBy-VzyBg")
        return String(covers[covers[i] == clash[look.topColor] ? (i + 1) % 5 : i])
    }

    /// A drink's cup; a chosen cup (`cup`) replaces each drink's own, its `O` taking the drink's colour.
    static let specials = [
            ["....5....", "...BkB...", "..wwwww..", ".wFwwwww.", ".kBBBBBk.", ".krwrwrk.", "..krrrk..", "...kwk...", "..kkkkk.."],
            [".kkkkkk..", "kOwwOwk..", "kOOwwOkk.", "kbwwwxk.k", "kb666xk.k", "kbwwbxkkk", ".kkkkk..."],
            [".....pp..", "....pwpk.", ".kkkppkk.", "kpp0p0kkk", "kbpdp0k.k", "k00pp0kkk", "kbpbp0k..", ".kkkkk..."]
    ]
    static func drinkArt(_ look: Look, _ kind: Drink) -> [String] {
        guard let chosen = look.customization?.worn("cup") else { return art("Drink\(kind.rawValue)") }
        let liquid = String(Array(" Ootyi")[DrinkCollection.kind(DrinkCollection.current(look)).rawValue])
        return Customization.grid(chosen).map { $0.replacingOccurrences(of: "O", with: liquid) }
    }

    private static func drinkPlace(_ state: String, _ cup: [String]) -> (x: Int, y: Int, handX: Int, handY: Int) {
        let w = cup[0].count, h = cup.count
        switch state {
        case "rest": let x = width - 1 - w - dx, y = 29 - h; return (x, y, x - 1, y + h / 2 - 1)
        case "lift": let x = 27 - w / 2, y = 22 - h; return (x, y, x + w - 2, y + h / 2)
        case "near": let x = 23 - w / 2, y = 19 - h * 3 / 4; return (x, y, x + w - 2, y + h / 2)
        default: let x = 16 - w / 2, y = 14; return (x, y, x + w - 2, y + h / 2)
        }
    }

    /// A pet at its desk, part way (`blend` 0...1) from pose `from` to `pose`. `alert` adds the "!"
    /// of a pet being tapped awake; `lift` raises the person (not the desk) for a startled little
    /// jump; `breath` sinks the head a row; `blink` shuts the eyes. `decor` adds the things around a
    /// desk: lamp, stickers and, while someone sits there, their bag and drink. Without it, a bare desk.
    static func compose(_ pose: Pose, _ look: Look, alert: Bool = false, lift: Int = 0, decor: Decor? = nil, from: Pose? = nil, blend: Double = 1, breath: Bool = false, blink: Bool = false) -> [Layer] {
        let d = decor ?? Decor()
        func cupArt(_ which: Drink) -> [String] { (1...3).contains(d.special) ? specials[d.special - 1] : drinkArt(look, which) }
        let custom = look.customization
        var layers: [Layer] = []
        // The desk prop stands at the back, behind the lamp and whoever sits there.
        let prop = decor != nil ? (custom?.layers("prop", clock: d.clock, minutes: d.minutes, growth: d.growth, books: d.books, studying: d.studying) ?? []) : []
        layers += prop
        if decor != nil && (custom?.on("lamp") ?? true) {
            if let custom, custom.value("lamp") > 0 { layers += custom.layers("lamp", lit: d.lit) }
            else { layers.append(Layer(art(d.lit ? "LampOn" : "LampOff"), 1, 10)) }
        }
        let desk = custom?.layers("desk").first ?? Layer(art("Desk"), 0, 26)
        let scene = decor != nil ? deskScene(d, look) : []
        if pose == .empty { return layers + [desk] + scene }

        let to = rigOf(pose, look)
        let moving = from != nil && from != .empty && from != pose
        let start = moving ? rigOf(from!, look) : to
        let t = moving ? max(0, min(1, blend)) : 1
        let now = t >= 0.5 ? to : start
        let sway = lerp(start.x, to.x, t)
        let headX = 7 + sway + lerp(start.n, to.n, t)
        let lag = t < 1 ? (start.x + start.n - to.x - to.n).signum() : 0
        let headY = lerp(start.y, to.y, t) + (breath && !now.front ? 1 : 0) - lift
        let bodyY = lerp(start.b, to.b, t) - lift
        // How the sitter feels shows on a studying face now and then (Feelings.face), one time with its burst.
        let feeling = d.studying && !d.away && now.z == 0 ? Feelings.find(d.feeling) : nil
        let flare = feeling != nil && d.flare && !alert && now.mark == nil
        let felt = d.face > 0 ? feeling.map { $0.faces[(d.face - 1) % $0.faces.count] } : nil
        var eyes = blink && now.eyes != "Happy" ? "Closed" : now.eyes
        if let felt, eyes != "Closed" && eyes != "Happy" { eyes = eyes == "Down" ? felt.down : felt.eyes }
        let mouth = felt != nil && now.mouth == "Small" ? felt!.mouth : now.mouth
        let holding = start.drink != nil && to.drink != nil
        let kind: Drink = d.drink == .none ? .mug : d.drink

        func joints(_ rig: Rig, left: Bool) -> ArmRig? {
            guard var arm = left ? rig.l : rig.r else { return nil }
            if !left, let state = rig.drink { let place = drinkPlace(state, cupArt(kind)); arm.handX = place.handX; arm.handY = place.handY }
            return arm
        }
        var arms: [(left: Bool, layer: Int, handX: Int, handY: Int, grid: Layer)] = []
        for left in [true, false] {
            let a = joints(start, left: left), b = joints(to, left: left)
            let only = t >= 0.5 ? b : a
            if !(a != nil && b != nil) && only == nil { continue }
            var elbowX: Int, elbowY: Int, handX: Int, handY: Int
            if let a, let b { elbowX = lerp(a.elbowX, b.elbowX, t); elbowY = lerp(a.elbowY, b.elbowY, t); handX = lerp(a.handX, b.handX, t); handY = lerp(a.handY, b.handY, t) }
            else { elbowX = only!.elbowX; elbowY = only!.elbowY; handX = only!.handX; handY = only!.handY }
            let layer = d.laptop && now.book != nil ? 2 : (joints(now, left: left) ?? a ?? b)!.layer
            // Typing happens behind the open lid: keep the fists inside its width so none peek out.
            if d.laptop && now.lap == nil && layer == 2 { handX = left ? max(handX, 10) : min(handX, 19); handY = max(handY, 23) }
            elbowX += sway; elbowY -= lift; handX += sway; handY -= lift
            arms.append((left, layer, handX, handY, arm(look, ((left ? 9 : 21) + sway, bodyY + 2), (elbowX, elbowY), (handX, handY))))
        }
        func armsAt(_ layer: Int) -> [Layer] { arms.filter { $0.layer == layer }.map { $0.grid } }
        func shift(_ list: [Layer]) -> [Layer] { list.map { Layer($0.grid, $0.x + dx, $0.y) } }

        let (back, faceLayers) = headLayers(look, eyes, mouth, headX, headY, lag: lag, marks: felt?.marks ?? [])
        var person = [Layer(body(look, seated: bodyY >= 19), 6 + sway, bodyY)]
        if !now.front { person += back + armsAt(0) + faceLayers + armsAt(1) }
        layers += shift(person)
        layers.append(desk)
        layers += scene

        var under: [Layer] = []
        if !d.packed {
            let cover = bookCover(look, d.cover ?? (kind.rawValue - 1))
            let lying = d.laptop ? art(now.lap ?? "LaptopOpen") : art(now.book ?? "Book").map { $0.replacingOccurrences(of: "B", with: cover) }
            under.append(Layer(lying, 16 - lying[0].count / 2, 29 - lying.count))
        }
        // Arms go behind the book so it stays whole and only the hands lie on it, over the props too.
        // An open lid hides the hands as well.
        layers += shift(armsAt(2)) + shift(under)
        layers += shift(arms.filter { $0.layer == 2 && !(d.laptop && now.lap == nil) }.map { Layer(art("Hand"), $0.handX - 1, $0.handY - 1) })
        if now.front { layers += shift(back) + shift(armsAt(0)) + shift(faceLayers) + shift(armsAt(1)) }

        // After the lid and the book: the drink, pencil and whatever else is in hand.
        var top: [Layer] = []
        if decor != nil && !d.away && (d.drink != .none || d.special != 0) && start.drink == nil && to.drink == nil {
            let g = cupArt(d.drink)
            layers.append(Layer(g, width - 1 - g[0].count, 29 - g.count))
            if (d.special > 0 ? d.special != 1 : DrinkCollection.hot(look, d.drink)) && d.studying { layers.append(Layer(art(Calendar.current.component(.second, from: d.clock) % 2 == 0 ? "SteamA" : "SteamB"), width - g[0].count, 25 - g.count)) }
        }
        if start.drink != nil || to.drink != nil {
            let cup = cupArt(kind)
            let a = drinkPlace(holding ? start.drink! : now.drink ?? "rest", cup)
            let b = drinkPlace(holding ? to.drink! : now.drink ?? "rest", cup)
            top.append(Layer(cup, lerp(a.x, b.x, holding ? t : 1), lerp(a.y, b.y, holding ? t : 1)))
        }
        var drawn = now.p
        if let p0 = start.p, let p1 = to.p { drawn = zip(p0, p1).map { lerp($0, $1, t) } }
        if let p = drawn, !d.packed, !d.laptop || now.lid {
            top.append(pencil(look, (p[0] + sway, p[1] - lift), (p[2] + sway, p[3] - lift)))
        }
        if let name = now.itemArt, !d.packed, !(d.laptop && now.itemSide == nil) {
            let anchor = now.itemSide == nil ? nil : arms.first { $0.left == (now.itemSide == "L") }
            top.append(Layer(art(name), (anchor?.handX ?? 0) + now.itemX, (anchor?.handY ?? 0) + now.itemY))
        }
        top += armsAt(3)
        if alert || now.mark != nil { top.append(Layer(art(now.mark == "?" ? "Question" : "Exclaim"), now.mark == "?" ? 28 : 26, 1)) }
        // A study effect round the head while studying, or the feeling's burst in its place; never over a "!", "?" or z.
        else if decor != nil && d.studying && !d.away && now.z == 0, let aura = flare ? feeling!.art : custom?.worn("aura") {
            top += flying(aura, d.tick, still: d.still)
        }
        if !alert && now.z == 1 { top.append(Layer(art("ZBig"), 26, 4)) }
        if !alert && now.z == 2 { top.append(Layer(art("ZSmall"), 24, 7)); top.append(Layer(art("ZBig"), 27, 1)) }
        return layers + shift(top)
    }

    /// An effect's round (or a feeling's burst) at `tick` quarters of a second; its still picture when nothing may move.
    static func flying(_ art: [String: Any], _ tick: Int, still: Bool) -> [Layer] {
        if still, art["grid"] != nil { return [Layer(Customization.grid(art), art["x"] as! Int, art["y"] as! Int)] }
        let parts = art["parts"] as! [[String]], steps = art["steps"] as! [[Int]]
        let step = steps[abs(tick) / (art["beat"] as? Int ?? 1) % steps.count]
        return stride(from: 0, to: step.count, by: 3).map { Layer(parts[step[$0]], step[$0 + 1], step[$0 + 2]) }
    }

    /// The smallest box round everything these layers draw, in art pixels.
    static func extent(_ layers: [Layer]) -> (x: Int, y: Int, width: Int, height: Int) {
        var left = Int.max, top = Int.max, right = Int.min, bottom = Int.min
        for layer in layers {
            for (r, row) in layer.grid.enumerated() {
                for (c, cell) in row.enumerated() where cell != "." { left = min(left, layer.x + c); right = max(right, layer.x + c + 1); top = min(top, layer.y + r); bottom = max(bottom, layer.y + r + 1) }
            }
        }
        return (left, top, right - left, bottom - top)
    }

    /// Only the head, with the whole expression of a feeling (the cards of FeelingWindow).
    static func feelingFace(_ look: Look, _ feeling: Feeling) -> [Layer] {
        let face = feeling.faces[0]
        let (back, head) = headLayers(look, face.eyes, face.mouth, 7, 0, marks: face.marks)
        return (back + head).map { Layer($0.grid, $0.x + dx, $0.y) }
    }

    /// A compact standing pose for the fitting room, with the same head and clothing as at the desk.
    static func fittingPose(_ look: Look, faceOnly: Bool, arms: Bool = true) -> [Layer] {
        let (back,head) = headLayers(look,"Open","Smile",7,0,chest:2) // the chest is two rows lower here than at the desk
        var layers = back
        if !faceOnly {
            let shirt = body(look), leg = legs(look,lifted:0)
            let torso = Array(shirt.prefix(6)) + Array(shirt.dropFirst(5))
            // Four rows longer than at the desk: a pattern repeats its first two rows, a short skirt shows more leg.
            let wear = look.customization?.worn("bottom"), hem = wear?["hem"] as? Int ?? 0
            let standingLegs: [String]
            if wear == nil { standingLegs = Array(repeating:leg[0],count:2) + Array(leg.prefix(2)) + Array(repeating:leg[1],count:2) + Array(leg.dropFirst(2)) }
            else if hem > 0 && hem < 5 { standingLegs = Array(leg.prefix(hem)) + Array(repeating:art("BareLegs")[0],count:4) + Array(leg.dropFirst(hem)) }
            else { standingLegs = Array(leg.prefix(2)) + Array(leg.prefix(2)) + leg }
            layers.append(Layer(standingLegs,6,18+torso.count-1))
            if arms { layers.append(arm(look,(10,20),(8,24),(8,27))); layers.append(arm(look,(21,20),(23,24),(23,27))) }
            layers.append(Layer(torso,6,18)); layers.append(Layer(["kssssk","kssssk",".kssk."],13,17))
        }
        layers += head
        if !faceOnly && look.customization?.on("neck") != true { layers.append(Layer(["ssss"],14,17)) }
        return layers.map { Layer($0.grid,$0.x+dx,$0.y) }
    }

    static func displayDesk(_ look: Look, laptop: Bool) -> [Layer] {
        var layers = compose(.empty,look,decor:Decor(drink:.mug,laptop:laptop,seed:7,lit:true))
        let book = laptop ? art("LaptopOpen") : art("Book").map { $0.replacingOccurrences(of:"B",with:bookCover(look,Drink.mug.rawValue - 1)) }
        layers.append(Layer(book,dx+16-book[0].count/2,29-book.count))
        let cup = drinkArt(look,.mug); layers.append(Layer(cup,width-1-cup[0].count,29-cup.count))
        if !laptop, let p = look.customization?.worn("pen") { let grid = Customization.grid(p); layers.append(Layer(grid,36,26-grid.count)) }
        return layers
    }
    // Chest/waist booth portraits with the hands in front of the cheeks; standing waist fills tilt bleed so a shirt hem never stretches. Windows: Portrait.
    static func portrait(_ look: Look, _ actor: PhotoBooth.Actor) -> [Layer] {
        let (back, head) = headLayers(look, actor.eyes, actor.mouth, 7, 0)
        let full = body(look, seated:false), waist = Array(full.prefix(min(10, full.count)))
        var layers = [Layer(waist + Array(repeating:waist.last!,count:6),6,16)] + back + head
        let l = actor.arms[0], r = actor.arms[1]
        layers.append(arm(look,(9,19),(l[0],l[1]),(l[2],l[3])))
        layers.append(arm(look,(21,19),(30-r[0],r[1]),(30-r[2],r[3])))
        return layers
    }

    static func visitor(_ look: Look, _ pose: Visiting, alt: Bool, leftHand: Bool = false, eyes: String = "Open", mouth: String? = nil) -> [Layer] {
        let walking = pose == .walk || pose == .carry
        let left = leftHand && (pose == .wave || pose == .cheer)
        let (back, head) = headLayers(look, eyes, mouth ?? (walking ? "Small" : "Smile"), 7, 0)
        var layers = [Layer(body(look), 6, 16), Layer(legs(look, lifted: walking ? (alt ? 1 : 2) : 0), 6, 27)] + back
        let shoulderL = (9, 18), shoulderR = (21, 18)
        if walking {
            if pose == .walk { layers.append(arm(look, shoulderL, (alt ? 7 : 10, 22), (alt ? 6 : 11, 25))) }
            layers.append(arm(look, shoulderR, (alt ? 22 : 19, 22), (alt ? 23 : 18, 25)))
        } else {
            if pose == .cheer { layers.append(left ? arm(look, shoulderL, (5, 20), (4, alt ? 15 : 16)) : arm(look, shoulderR, (25, 20), (26, alt ? 15 : 16))) }
            else if pose == .wave { layers.append(left ? arm(look, shoulderL, (5, 15), alt ? (4, 8) : (2, 9)) : arm(look, shoulderR, (25, 15), alt ? (26, 8) : (28, 9))) }
            if !left { layers.append(arm(look, shoulderL, (7, 21), (7, 25))) }
            if left || pose == .stand { layers.append(arm(look, shoulderR, (23, 21), (23, 25))) }
        }
        return (layers + head).map { Layer($0.grid, $0.x + dx, $0.y) }
    }

    /// A friend peeking over the bottom of the screen: fists hooked on its edge (row `edge`) beside the chin,
    /// the arms behind it; `right` false while that hand has let go to wave. Windows: HookedHands.
    static func hookedHands(_ look: Look, edge: Int, right: Bool = true) -> [Layer] {
        (right ? [3, 26] : [3]).map { x in let hand = arm(look, (x, edge + 6), (x, edge - 4)); return Layer(hand.grid, hand.x + dx, hand.y) }
    }

    /// The visitor's arm reaching right to a shoulder; drawn after the pet it taps.
    /// `down` is the tap, the other frame the hand lifted.
    /// `touch`: 0 a tap on the shoulder, 1 stroking the top of the head, 2 an arm round them.
    static func reachLayers(_ look: Look, down: Bool, touch: Int = 0) -> [Layer] {
        let reach: Layer
        switch touch {
        case 1: reach = arm(look, (21, 18), (27, 13), (down ? 32 : 35, 8))
        case 2: reach = arm(look, (21, 18), (29, 21), (down ? 38 : 37, 22))
        default: reach = arm(look, (21, 18), (25, down ? 21 : 20), (30, down ? 21 : 20))
        }
        return [Layer(reach.grid, reach.x + dx, reach.y)]
    }

    static func draw(_ pose: Pose, _ look: Look, left: CGFloat, top: CGFloat, scale: CGFloat, alert: Bool = false, lift: Int = 0, decor: Decor? = nil, from: Pose? = nil, blend: Double = 1, breath: Bool = false, blink: Bool = false) {
        draw(layers: compose(pose, look, alert: alert, lift: lift, decor: decor, from: from, blend: blend, breath: breath, blink: blink), look, left: left, top: top, scale: scale)
    }

    private static let plainLook = Look(girl: false, 0, 0, 0, 0, 0, 0)
    static func drawButterfly(left: CGFloat, top: CGFloat, scale: CGFloat, folded: Bool) {
        draw(layers: [Layer(art(folded ? "ButterflyShut" : "ButterflyOpen"), 0, 0)], plainLook, left: left, top: top, scale: scale)
    }
    /// Art with no look of its own (the desk pets), its layers' top-left at left, top.
    static func drawPlain(_ layers: [Layer], left: CGFloat, top: CGFloat, scale: CGFloat) { draw(layers: layers, plainLook, left: left, top: top, scale: scale) }
    static func drawHeart(left: CGFloat, top: CGFloat, scale: CGFloat) {
        draw(layers: [Layer(art("Heart"), 0, 0)], plainLook, left: left, top: top, scale: scale)
    }
    /// A drink carried in the hand on the way to someone's desk.
    static func drawCarried(_ look: Look, drink: Drink, left: CGFloat, top: CGFloat, scale: CGFloat) {
        drawCarried(look, art: "Drink\(drink.rawValue)", left: left, top: top, scale: scale)
    }
    /// A snack, carried the same way; `held` out toward someone's head (an alarm clock, a pot), shaking.
    static func drawCarried(_ look: Look, art name: String, left: CGFloat, top: CGFloat, scale: CGFloat, held: Bool = false, shake: Int = 0) {
        draw(layers: [Layer(art(name), dx + (held ? 24 : 13) + shake, held ? 13 : 19)], look, left: left, top: top, scale: scale)
    }
    /// A loose piece of shared art (a note, a sparkle) with its top-left at left, top.
    static func drawArt(_ name: String, left: CGFloat, top: CGFloat, scale: CGFloat) {
        draw(layers: [Layer(art(name), 0, 0)], plainLook, left: left, top: top, scale: scale)
    }
    static func drawFlameEyes(left: CGFloat, top: CGFloat, scale: CGFloat, alt: Bool) {
        draw(layers: [Layer(art(alt ? "FlameB" : "FlameA"), 25, 10), Layer(art(alt ? "FlameA" : "FlameB"), 33, 10)], plainLook, left: left, top: top, scale: scale)
    }

    // ---- A lit lamp -----------------------------------------------------------------------------

    /// Each lamp's beam: the two ends of its opening at the top, and where its edges land on row 27.
    /// Tilted heads throw it toward the book; round shades spread it straight down and wide.
    private static let lampBeams = [(10, 15, 17, 22, 42), (11, 14, 17, 24, 40), (4, 11, 18, -4, 35), (4, 11, 18, -4, 35), (4, 11, 16, -4, 36), (5, 13, 14, 4, 34), (3, 10, 17, -2, 32), (11, 14, 16, 24, 40), (4, 11, 18, -4, 35), (3, 10, 17, -2, 32)]

    /// The cone of light, drawn before the pet so it never washes over them: it shows on the wall
    /// beside them, and drawLampPool picks it up on the book and the desk top.
    static func drawLampGlow(left: CGFloat, top: CGFloat, scale: CGFloat, lamp: Int = 0, night: Bool = false) {
        let which = max(0, min(lampBeams.count - 1, lamp))
        func strip(_ y: Int, _ from: Int, _ to: Int) {
            NSRect(x: left + CGFloat(from) * scale, y: top + CGFloat(y) * scale, width: CGFloat(to - from + 1) * scale, height: scale).fill(using: .sourceOver)
        }
        func warm(_ alpha: Int) { NSColor(srgbRed: 1, green: 216.0 / 255, blue: 96.0 / 255, alpha: CGFloat(alpha) / 255).setFill() }
        if [6, 8, 9].contains(which) { // A lantern (and the moon, the candle) lights everything around it, like the garland's bulbs.
            for (r, alpha) in night ? [(19, 42), (13, 84), (7, 130)] : [(11, 40), (6, 76)] {
                warm(alpha)
                for y in (20 - r)...min(29, 20 + r) {
                    let half = Int(Double(r * r - (y - 20) * (y - 20)).squareRoot())
                    strip(y, max(-6, 7 - half), 7 + half)
                }
            }
            return
        }
        let (a, b, oy, c, d) = lampBeams[which]
        func cone(_ l: Int, _ r: Int, _ footL: Int, _ footR: Int, _ alpha: Int) {
            warm(alpha)
            for y in oy...28 {
                let t = Double(y - oy) / Double(28 - oy)
                strip(y, max(0, l + round(Double(footL - l) * t)), min(46, r + round(Double(footR - r) * t)))
            }
        }
        cone(a, b, c, d, night ? 84 : 40)
        cone(a + 2, b, c + 4, d - 4, night ? 122 : 60) // a soft edge round a brighter middle
    }

    /// The warm pool where the light lands, drawn over the book or laptop and the desk under it.
    static func drawLampPool(left: CGFloat, top: CGFloat, scale: CGFloat, night: Bool = false) {
        NSColor(srgbRed: 1, green: 226.0 / 255, blue: 130.0 / 255, alpha: (night ? 124 : 58) / 255).setFill()
        // Only the bare desk beside the book or laptop, so white pages and a silver lid keep their colour.
        for (y, from, to) in [(27, 15, 19), (28, 14, 19), (29, 16, 45)] {
            NSRect(x: left + CGFloat(from) * scale, y: top + CGFloat(y) * scale, width: CGFloat(to - from + 1) * scale, height: scale).fill(using: .sourceOver)
        }
    }

    // ---- Packing up -----------------------------------------------------------------------------

    static func packingItemGrid(_ laptop: Bool, turn: Double = 1) -> [String] {
        let source = art(laptop ? "LaptopPacked" : "BookClosed").map { Array($0) }
        let w = source[0].count, h = source.count
        if turn >= 1 { return (0..<w).map { x in String(source.reversed().map { $0[x] }) } }
        let angle = turn * .pi / 2, cosine = cos(angle), sine = sin(angle)
        let wide = Int(ceil(Double(w) * cosine + Double(h) * sine)), tall = Int(ceil(Double(w) * sine + Double(h) * cosine))
        return (0..<tall).map { y in
            String((0..<wide).map { x -> Character in
                let px = Double(x) - Double(wide - 1) / 2, py = Double(y) - Double(tall - 1) / 2
                let xx = round(cosine * px + sine * py + Double(w - 1) / 2), yy = round(-sine * px + cosine * py + Double(h - 1) / 2)
                return xx >= 0 && xx < w && yy >= 0 && yy < h ? source[yy][xx] : "."
            })
        }
    }
    static func drawPackingItem(_ look: Look, laptop: Bool, left: CGFloat, top: CGFloat, scale: CGFloat, turn: Double = 1) {
        draw(layers: [Layer(packingItemGrid(laptop, turn: turn), 0, 0)], look, left: left, top: top, scale: scale)
    }
    static func packingArm(_ look: Look, _ targetX: Int, _ targetY: Int, _ leftHand: Bool = false) -> Layer {
        var tx = targetX, ty = targetY
        let sx = leftHand ? 24 : 36, ox = Double(tx - sx), oy = Double(ty - 18), distance = (ox * ox + oy * oy).squareRoot()
        // A hand follows the prop only within a normal arm's reach.
        if distance > 12 { tx = sx + round(ox * 12 / distance); ty = 18 + round(oy * 12 / distance) }
        return arm(look, (sx, 18), (round(Double(sx + tx) / 2), round(Double(18 + ty) / 2) + 2), (tx, ty))
    }
    static func drawPackingReach(_ look: Look, left: CGFloat, top: CGFloat, scale: CGFloat, targetX: Int, targetY: Int, leftHand: Bool = false) {
        draw(layers: [packingArm(look, targetX, targetY, leftHand)], look, left: left, top: top, scale: scale)
    }
    static func drawBag(_ look: Look, left: CGFloat, top: CGFloat, scale: CGFloat, open: Bool = false) {
        draw(layers: [Layer(bagArt(look), 0, 0)] + (look.customization?.layers("charm") ?? []), look, left: left, top: top, scale: scale)
        if open { draw(layers: [Layer(["kkkkk", "kkkkk"], 1, 3)], look, left: left, top: top, scale: scale) }
    }

    // ---- The window -----------------------------------------------------------------------------

    private static let windowData = root["windowArt"] as! [String: Any]
    private static let panoramaWidth = windowData["width"] as! Int, panoramaHeight = windowData["height"] as! Int
    private static func unpack(_ rows: [String]) -> [[Character]] {
        rows.map { row in
            var out: [Character] = []
            var n = 0
            for c in row {
                if let digit = c.wholeNumberValue, c.isASCII { n = n * 10 + digit }
                else { out.append(contentsOf: repeatElement(c, count: max(1, n))); n = 0 }
            }
            return out
        }
    }
    private static let skies = (windowData["skies"] as! [[String]]).map(unpack)
    private static let views = (windowData["scenes"] as! [[String: [String]]]).map { (leafy: unpack($0["leafy"]!), winter: unpack($0["winter"]!)) }
    private static let glows: [Int: [[Character]]] = {
        var out: [Int: [[Character]]] = [:]
        for (key, value) in windowData["glow"] as! [String: [String]] { out[Int(key)!] = unpack(value) }
        return out
    }()
    private static let clouds = (windowData["clouds"] as! [[String: Any]]).map { (grid: ($0["grid"] as! [String]).map { Array($0) }, x: $0["x"] as! Int, y: $0["y"] as! Int, speed: $0["speed"] as! Int) }
    private static let windowPalettes = (windowData["palettes"] as! [[[String: String]]]).map { $0.map(colors) }

    /// The classroom's window, w×h: the middle of its panorama, anchored at the sill (a taller
    /// window just shows more sky), inside a wooden frame. `drift` is how far the clouds have moved.
    /// Window frames: pane width (0 = none), transom, shutter width, open. One changes with each view.
    private static let frames: [(pane: Int, transom: Bool, shutter: Int, open: Bool)] = [(56, true, 0, false), (90, false, 0, false), (56, false, 9, false), (0, false, 0, true)]
    static var windowFrames: Int { frames.count }
    static var windowScenes: Int { views.count }
    /// What a view keeps whatever the date (`windowArt.fixed`, Windows: Sprites.Fixed).
    private static let fixed: [Int: [String: Any]] = Dictionary(uniqueKeysWithValues: (windowData["fixed"] as! [String: [String: Any]]).map { (Int($0.key)!, $0.value) })
    static func sceneSeason(_ scene: Int, _ season: Int) -> Int { season }
    static func sceneWeather(_ scene: Int, day: Int, season: Int, sky: Int) -> Int { weather(day, season: season, sky: sky) }
    static func sceneCalm(_ scene: Int) -> Bool { fixed[scene]?["calm"] != nil }
    private static let monthly: [Int: [String]] = Dictionary(uniqueKeysWithValues: (windowData["monthly"] as! [String: [String]]).map { (Int($0.key)!, $0.value) })
    /// Hung along the top of the window by the month (Windows: Sprites.DrawMonthDecor): cherry blossoms in April, jack-o'-lanterns in October.
    static func drawMonthDecor(_ w: Int, sky: Int, season: Int, month: Int, left: CGFloat, top: CGFloat, scale: CGFloat) {
        guard let art = monthly[month] else { return }
        let colors = windowPalettes[sky][season], width = art[0].count
        var x = 8, i = 0
        while x + width < w - 6 {
            let drop = 3 + i % 2 * 3
            drawGrid(Array(repeating: "y", count: drop - 2), colors, left: left + CGFloat(x + width / 2) * scale, top: top + 2 * scale, scale: scale)
            drawGrid(art, colors, left: left + CGFloat(x) * scale, top: top + CGFloat(drop) * scale, scale: scale)
            x += 20; i += 1
        }
    }

    static func windowGrid(_ w: Int, _ h: Int, sky: Int, season: Int, scene: Int = 0, drift: Int = 0, frame: Int = 0) -> [String] {
        let view = season == 3 ? views[scene].winter : views[scene].leafy
        let glow = sky == 2 ? nil : glows[scene]
        let skyGrid = skies[sky]
        let ox = Int((Double(panoramaWidth - w) / 2).rounded(.down)), oy = panoramaHeight - h
        // Above the panorama its top six rows go on, each time further along (Windows: Sprites.WindowGrid).
        func at(_ rows: [[Character]], _ x: Int, _ y: Int) -> Character {
            let x = max(0, min(panoramaWidth - 1, x))
            return y < 0 ? rows[(y % 6 + 6) % 6][(x + 61 * ((5 - y) / 6)) % panoramaWidth] : rows[y][x]
        }
        var grid = (0..<h).map { y in (0..<w).map { x in at(skyGrid, x + ox, y + oy) } }
        func put(_ x: Int, _ y: Int, _ c: Character) { if c != "." && x >= 0 && x < w && y >= 0 && y < h { grid[y][x] = c } }
        for cloud in clouds {
            let span = panoramaWidth + 60
            let left = ((cloud.x + drift * cloud.speed) % span + span) % span - 30 - ox
            for (j, row) in cloud.grid.enumerated() { for (i, c) in row.enumerated() { put(left + i, cloud.y - oy + j, c) } }
        }
        for y in max(0, -oy)..<h {
            for x in 0..<w {
                put(x, y, at(view, x + ox, y + oy))
                if let glow { put(x, y, at(glow, x + ox, y + oy)) }
            }
        }
        applyFrame(&grid, w, h, frame)
        return grid.map { String($0) }
    }

    /// The bars, shutters and sashes of a frame over `grid`; the view shows through everything else.
    private static func applyFrame(_ grid: inout [[Character]], _ w: Int, _ h: Int, _ frame: Int) {
        let style = frames[frame], L = style.shutter, R = w - 1 - style.shutter
        if style.pane > 0 {
            let panes = max(1, round(Double(R - L - 1) / Double(style.pane)))
            if panes > 1 { for p in 1..<panes { let m = L + (R - L) * p / panes; for y in 1..<(h - 2) { grid[y][m] = "|"; grid[y][m + 1] = "\"" } } }
        }
        let third = h / 3
        for x in (L + 1)..<R { if style.transom { grid[third][x] = "_"; grid[third + 1][x] = "|" }; grid[h - 3][x] = "_"; grid[1][x] = "\"" }
        for y in 1..<(h - 2) { grid[y][L + 1] = "|"; grid[y][R - 1] = "|" }
        for x in L...R { grid[0][x] = "#"; grid[h - 2][x] = "#" }
        for x in 0..<w { grid[h - 1][x] = "\"" }
        for y in 0..<(h - 1) { grid[y][L] = "#"; grid[y][R] = "#" }
        if style.shutter > 0 {
            for a in [0, w - style.shutter] { for y in 0..<(h - 1) { for x in a..<(a + style.shutter) {
                grid[y][x] = x == a || x == a + style.shutter - 1 || y == 0 || y == h - 2 ? "#" : y % 3 == 0 ? "|" : y % 3 == 1 ? "_" : "\""
            } } }
        }
        if style.open {
            let s = max(8, Int((Double(R - L) * 0.15).rounded(.down))), mid = s / 2
            for side in 0..<2 { for i in 0...s {
                let x = side == 1 ? R - 2 - i : L + 2 + i, k = Double(i) / Double(s)
                let top = 2 + round(k * 4), bottom = h - 4 - round(k * 3)
                grid[top][x] = "\""; grid[bottom][x] = "|"
                if i == 0 || i == s || i == mid { for y in top...bottom { grid[y][x] = i == mid ? "|" : "\"" } }
            } }
        }
    }

    /// Where the glass is (true) under a frame, so weather and passers-by stay behind the bars.
    private static var lastGlass: (key:[Int], pixels:[[Bool]])?
    static func glass(_ w: Int, _ h: Int, frame: Int) -> [[Bool]] {
        let key = [w,h,frame]
        if let lastGlass, lastGlass.key == key { return lastGlass.pixels }
        var grid = Array(repeating: Array(repeating: Character(" "), count: w), count: h)
        applyFrame(&grid, w, h, frame)
        let pixels = grid.map { $0.map { $0 == " " } }
        lastGlass = (key,pixels)
        return pixels
    }

    static func isWindowColor(_ c: Character, sky: Int, season: Int) -> Bool { windowPalettes[sky][season][c] != nil }
    static func drawWindow(_ w: Int, _ h: Int, sky: Int, season: Int, left: CGFloat, top: CGFloat, scale: CGFloat, scene: Int = 0, drift: Int = 0, frame: Int = 0) {
        let season = sceneSeason(scene, season)
        drawGrid(windowGrid(w, h, sky: sky, season: season, scene: scene, drift: drift, frame: frame), windowPalettes[sky][season], left: left, top: top, scale: scale)
    }

    /// Petals, leaves or snow drifting past the glass; `t` in seconds. Summer stays clear.
    static func windowParticles(_ w: Int, _ h: Int, season: Int, t: Double) -> [(x: Int, y: Int)] {
        if season == 1 { return [] }
        let count = w * h / (season == 3 ? 90 : 360), span = w - 4, rows = h - 5
        return (0..<count).map { i in
            let speed = season == 3 ? 2.2 + Double(i * 7 % 5) * 0.5 : 1.6 + Double(i * 3 % 4) * 0.4
            // Hashed, not i*37: at widths like 78 or 115 that fell in two or three columns, lines of snow.
            let x = Int(hash(Int64(i * 2 + 1)) % UInt32(span)) + Int((t * (season == 3 ? 0.6 : 1.2) + sin(t * 0.5 + Double(i)) * 3).rounded(.down))
            return ((x % span + span) % span + 2, Int((Double(hash(Int64(i * 2 + 2)) % UInt32(rows)) + t * speed).rounded(.down)) % rows + 1)
        }
    }
    static func drawParticles(_ w: Int, _ h: Int, sky: Int, season: Int, t: Double, left: CGFloat, top: CGFloat, scale: CGFloat) {
        guard let paint = windowPalettes[sky][season]["`"] else { return }
        paint.setFill()
        for p in windowParticles(w, h, season: season, t: t) {
            NSRect(x: left + CGFloat(p.x) * scale, y: top + CGFloat(p.y) * scale, width: scale, height: scale).fill(using: .sourceOver)
        }
    }

    // ---- Weather and passers-by ---------------------------------------------------------------
    // From the date and the clock, so everyone sees the same rain and the same plane at the same moment.
    // Opaque palette pixels only. Sprites.WeatherPixels (C#) and web/sprites.js match.

    static func hash(_ n: Int64) -> UInt32 { var h = UInt32(truncatingIfNeeded: n) &* 0x9E37_79B1; h ^= h >> 15; h = h &* 0x2C1B_3C6D; h ^= h >> 12; return h }
    /// Days since 1970-01-01 by the local calendar.
    static func dayIndex(_ date: Date) -> Int {
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return Int((utc.date(from: c)!.timeIntervalSince1970 / 86400).rounded(.down))
    }
    static func rainDay(_ day: Int) -> Bool { hash(Int64(day)) % 5 == 0 }
    /// 0 clear, 1 rain (spring to autumn, a day in five), 3 fireflies; 2, the fogged glass, was taken out.
    static func weather(_ day: Int, season: Int, sky: Int) -> Int { season == 3 ? 0 : rainDay(day) ? 1 : season == 1 && sky == 0 ? 3 : 0 }
    /// What crosses the sky now, about once in two hours: 1 plane, 2 birds, 3 balloon, 4 rainbow after rain, 5 shooting star.
    static func skyEvent(_ unixSeconds: Double, sky: Int, rainDay: Bool) -> (kind: Int, phase: Double) {
        let slot = Int64((unixSeconds / 7200).rounded(.down)), h = hash(slot + 977)
        let kind = sky == 0 ? 5 : rainDay ? 4 : 1 + Int(h >> 8) % 3
        let phase = (unixSeconds - Double(slot * 7200 + Int64(h % 7100))) / (kind == 5 ? 4 : 24)
        return phase >= 0 && phase < 1 ? (kind, phase) : (0, 0)
    }
    static func weatherPixels(_ w: Int, _ h: Int, weather: Int, kind: Int, phase: Double, t: Double, frame: Int = -1) -> [(x: Int, y: Int, c: Character)] {
        var dots: [(x: Int, y: Int, c: Character)] = []
        if weather == 0 && kind == 0 { return [] }
        let glass = frame >= 0 ? Self.glass(w, h, frame: frame) : nil
        func dot(_ x: Int, _ y: Int, _ c: Character) { if x >= 1 && x < w - 1 && y >= 1 && y < h - 1 && (glass?[y][x] ?? true) { dots.append((x, y, c)) } }
        func fl(_ v: Double) -> Int { Int(v.rounded(.down)) }
        if weather == 1 { for i in 0..<(w * h / 70) { let x = Int(hash(Int64(i * 2 + 1)) % UInt32(w - 4)) + 2, y = fl(Double(hash(Int64(i * 2 + 2)) % UInt32(h - 4)) + t * Double(9 + i % 3 * 2)) % (h - 4) + 1; dot(x, y, "S"); dot(x, y + 1, "S") } }
        if weather == 3 {
            for i in 0..<max(3, w * h / 300) where fl(t * 1.5 + Double(i * 7)) % 4 != 0 {
                dot(i * 41 % (w - 6) + 3 + fl(sin(t * 0.6 + Double(i)) * 3 + 0.5), h / 2 + i * 17 % max(1, h / 2 - 3) + fl(cos(t * 0.8 + Double(i * 2)) * 2 + 0.5), "Y")
            }
        }
        if kind == 1 {
            let x = fl(-8 + phase * Double(w + 16)), y = h / 4
            for i in 0..<6 { dot(x + i, y, "w") }
            dot(x + 1, y - 1, "w"); dot(x + 3, y + 1, "x"); dot(x + 2, y + 1, "x"); dot(x + 5, y, "x")
            for i in stride(from: 1, to: 14, by: 2) { dot(x - i, y, "w") }
        }
        if kind == 2 {
            for b in 0..<4 {
                let x = fl(Double(w + 6) - phase * Double(w + 24)) + b * 4, y = h / 5 + (b % 2) * 2 + b / 2, up = (fl(t * 4) + b) % 2 == 0
                dot(x, y, "k"); dot(x - 1, y + (up ? -1 : 1), "k"); dot(x + 1, y + (up ? -1 : 1), "k")
            }
        }
        if kind == 3 {
            let x = fl(Double(w) * 0.75 - phase * Double(w) * 0.35), y = fl(Double(h) * 0.75 - phase * Double(h) * 0.5)
            for dy in -3...3 { for dx in -3...3 where dx * dx + dy * dy <= 10 { dot(x + dx, y + dy, dy == 3 || dx * dx + dy * dy > 7 ? "k" : (dx + 3) / 2 % 2 == 0 ? "t" : "Y") } }
            dot(x - 1, y + 4, "k"); dot(x + 1, y + 4, "k"); dot(x - 1, y + 5, "o"); dot(x, y + 5, "o"); dot(x + 1, y + 5, "o")
        }
        if kind == 4 {
            let bands: [Character] = ["t", "p", "Y", "g", "z"], r0 = min(w * 2 / 5, h - 4)
            for x in 1..<(w - 1) { for (b, band) in bands.enumerated() { let r = r0 - b, dx = x - w / 2; if abs(dx) > r { continue }; dot(x, h - 1 - fl(Double(r * r - dx * dx).squareRoot() + 0.5), band) } }
        }
        if kind == 5 {
            let x = fl(Double(w) * 0.85 - phase * Double(w) * 0.6), y = fl(2 + phase * Double(h) * 0.45)
            dot(x, y, "w"); dot(x + 1, y - 1, "Y"); dot(x + 2, y - 1, "Y"); dot(x + 3, y - 2, "p"); dot(x + 4, y - 2, "p")
        }
        return dots
    }
    static func drawWeather(_ w: Int, _ h: Int, weather: Int, kind: Int, phase: Double, t: Double, left: CGFloat, top: CGFloat, scale: CGFloat, frame: Int = -1) {
        for p in weatherPixels(w, h, weather: weather, kind: kind, phase: phase, t: t, frame: frame) {
            palette[p.c]?.setFill()
            NSRect(x: left + CGFloat(p.x) * scale, y: top + CGFloat(p.y) * scale, width: scale, height: scale).fill()
        }
    }

    // ---- The clock ------------------------------------------------------------------------------

    static func clockGrid(_ hour: Int, _ minute: Int) -> [String] {
        let center = 15
        var grid = Array(repeating: Array(repeating: Character("."), count: clockSize), count: clockSize)
        for y in 0..<clockSize {
            for x in 0..<clockSize {
                let radius = (x - center) * (x - center) + (y - center) * (y - center)
                if radius <= 210 { grid[y][x] = radius >= 169 ? "d" : "b" }
            }
        }
        for tick in 0..<12 {
            let angle = Double(tick) * .pi / 6
            for radius in (tick % 3 == 0 ? 10 : 11)...11 {
                grid[center - round(cos(angle) * Double(radius))][center + round(sin(angle) * Double(radius))] = "D"
            }
        }
        func hand(_ angle: Double, _ length: Int) {
            for i in 0...(length * 3) { grid[center - round(cos(angle) * Double(i) / 3)][center + round(sin(angle) * Double(i) / 3)] = "k" }
        }
        hand((Double(hour % 12) + Double(minute) / 60) * .pi / 6, 7)
        hand(Double(minute) * .pi / 30, 9)
        grid[center][center] = "t"
        return grid.map { String($0) }
    }
    static func drawClock(_ hour: Int, _ minute: Int, left: CGFloat, top: CGFloat, scale: CGFloat) {
        draw(layers: [Layer(clockGrid(hour, minute), 0, 0)], plainLook, left: left, top: top, scale: scale)
    }

    // ---- Menu bar icon and contact sheet ---------------------------------------------------------

    /// The face alone, for the menu bar icon.
    /// `dot`: a red dot in the top-right corner, for a friend's call not yet answered.
    /// `studying`: how many friends are studying now, on a green badge in the bottom-right corner (9 at most). Windows: TrayIcon.
    static func face(_ look: Look, dot: Bool = false, studying: Int = 0) -> NSImage {
        let (back, head) = headLayers(look, "Open", "Small", 3, 2)
        return NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            Sprites.draw(layers: back + head, look, left: 0, top: 0, scale: 0.75)
            if dot {
                let circle = NSBezierPath(ovalIn: NSRect(x: 9.5, y: 0.5, width: 8, height: 8))
                Sprites.color(0xE53935).setFill(); circle.fill()
                NSColor.white.setStroke(); circle.lineWidth = 1; circle.stroke()
            }
            if studying > 0 {
                let badge = NSRect(x: 7.5, y: 7.5, width: 10.5, height: 10.5)
                Sprites.color(0x2E9E5B).setFill(); NSBezierPath(ovalIn: badge).fill()
                let style = NSMutableParagraphStyle(); style.alignment = .center
                let digit = NSAttributedString(string: String(min(9, studying)), attributes: [.font: NSFont.boldSystemFont(ofSize: 8.5), .foregroundColor: NSColor.white, .paragraphStyle: style])
                digit.draw(in: NSRect(x: badge.minX, y: badge.midY - digit.size().height / 2, width: badge.width, height: digit.size().height))
            }
            return true
        }
    }

    static let sheetColumns = 12
    private static let poseRows = (Pose.allCases.count + sheetColumns - 1) / sheetColumns

    /// The comparison sheets' fixed moment, so anything that moves with the clock (a mug's steam) matches Windows.
    static let sheetClock = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 20, minute: 10))!

    static func sheetSize(scale: CGFloat) -> NSSize {
        NSSize(width: CGFloat(sheetColumns * width) * scale, height: CGFloat((2 * poseRows + 4) * height) * scale)
    }

    /// For eyeballing the art, laid out exactly like the Windows app's Sheet, twelve to a
    /// row: a boy and a girl through every pose, two dozen looks covering every hairstyle,
    /// colour and top, then visitors and furnished desks.
    static func drawSheet(scale: CGFloat) {
        color(0xF4F5F7).setFill()
        NSRect(origin: .zero, size: sheetSize(scale: scale)).fill()
        let boy = Look(girl: false, 0, 0, 0, 0, 0, 0)
        let girl = Look(girl: true, 0, 0, 3, 2, 5, 0)
        func at(_ cell: Int) -> (CGFloat, CGFloat) {
            (CGFloat(cell % sheetColumns * width) * scale, CGFloat(cell / sheetColumns * height) * scale)
        }
        for (i, pose) in Pose.allCases.enumerated() {
            let (bx, by) = at(i)
            draw(pose, boy, left: bx, top: by, scale: scale)
            let (gx, gy) = at(poseRows * sheetColumns + i)
            draw(pose, girl, left: gx, top: gy, scale: scale)
        }
        for i in 0..<(2 * sheetColumns) {
            let look = Look(girl: i % 2 == 1, i / 2 % Look.hairStyles, i % Look.hairColors, i % Look.tops, (i * 3) % 10, i % 8, i % 6)
            let (x, y) = at(2 * poseRows * sheetColumns + i)
            draw(.writeA, look, left: x, top: y, scale: scale)
        }
        let row = (2 * poseRows + 2) * sheetColumns
        let cells: [([Layer], Look)] = [
            (visitor(boy, .walk, alt: true), boy),
            (visitor(boy, .walk, alt: false), boy),
            (visitor(girl, .wave, alt: true), girl),
            (visitor(girl, .wave, alt: false), girl),
            (visitor(girl, .reach, alt: true) + reachLayers(girl, down: true), girl),
            (compose(.writeA, girl, alert: true, lift: 1), girl),
            (visitor(girl, .wave, alt: true, leftHand: true), girl),
            (visitor(girl, .carry, alt: false), girl),
        ]
        for (i, cell) in cells.enumerated() {
            let (x, y) = at(row + i)
            draw(layers: cell.0, cell.1, left: x, top: y, scale: scale)
        }
        let desks: [(Pose, Look, Decor, Int)] = [
            (.writeA, boy, Decor(drink: .icedCoffee, laptop: false, seed: 0, lit: false, clock: sheetClock), 0),
            (.writeA, girl, Decor(drink: .mug, laptop: false, seed: 7, lit: false, clock: sheetClock), 0),
            (.writeA, boy, Decor(drink: .can, laptop: false, seed: 14, lit: false, clock: sheetClock), 0),
            (.writeA, girl, Decor(drink: .beer, laptop: false, seed: 21, lit: false, clock: sheetClock), 0),
            (.writeA, boy, Decor(drink: .soju, laptop: false, seed: 28, lit: false, clock: sheetClock), 0),
            (.writeA, girl, Decor(drink: .mug, laptop: true, seed: 5, lit: true, clock: sheetClock), 0),
            (.writeB, boy, Decor(drink: .can, laptop: true, seed: 11, lit: false, clock: sheetClock), 0),
            (.dozeA, girl, Decor(drink: .beer, laptop: true, seed: 17, lit: false, clock: sheetClock), 0),
            (.stretchLeft, boy, Decor(drink: .icedCoffee, laptop: false, seed: 23, lit: true, clock: sheetClock), 0),
            (.teaSip, girl, Decor(drink: .soju, laptop: true, seed: 29, lit: true, clock: sheetClock), 0),
            (.writeA, boy, Decor(drink: .can, laptop: false, seed: 2, lit: false, clock: sheetClock), 1),
            (.empty, girl, Decor(drink: .beer, laptop: true, seed: 8, lit: false, away: true, clock: sheetClock), 0),
        ]
        for (i, d) in desks.enumerated() {
            let (x, y) = at(row + sheetColumns + i)
            draw(d.0, d.1, left: x, top: y, scale: scale, alert: d.3 > 0, lift: d.3, decor: d.2)
        }
    }

    static func draw(layers: [Layer], _ look: Look, left: CGFloat, top: CGFloat, scale: CGFloat) {
        let paints = paintsFor(look)
        for layer in layers { drawGrid(layer.grid, paints, left: left + CGFloat(layer.x) * scale, top: top + CGFloat(layer.y) * scale, scale: scale) }
    }
    private static func paintsFor(_ look: Look) -> [Character:NSColor] {
        let hair = hairColorSet[look.hairColor], dress = topColorSet[look.topColor]
        var paints = palette
        paints["s"] = skinSet[look.skin]
        paints["h"] = hair[0]
        paints["H"] = look.customization?.dye.map { color($0) } ?? hair[1]
        let tint = look.customization?.topTint?.map { color($0) }
        paints["A"] = tint?[0] ?? dress[0]
        paints["a"] = tint?[1] ?? dress[1]
        paints["C"] = tint?[2] ?? dress[2]
        let dyed = look.customization?.bottomTint?.map { color($0) }, plain = bottomTones[look.bottom % 4]
        paints["J"] = dyed?[0] ?? bottomColorSet[look.bottom % 4]
        paints["Z"] = dyed?[1] ?? plain[0]
        paints["&"] = dyed?[2] ?? plain[1]
        paints["R"] = ribbonSet[look.ribbon]
        return paints
    }

    // The displayed art doubles as an exact alpha hit mask. Retain only the
    // latest bitmap per seat, at native art resolution even on Retina screens.
    struct SeatImage {
        let image: NSImage
        let pixels: [UInt32]
        let x, y, width, height: Int
        func hit(_ px: Int, _ py: Int) -> Bool {
            let col = px - x, row = py - y
            return col >= 0 && col < width && row >= 0 && row < height && pixels[row * width + col] != 0
        }
        func draw(_ left: CGFloat, _ top: CGFloat, _ scale: CGFloat) {
            let area = NSRect(x:left + CGFloat(x)*scale, y:top + CGFloat(y)*scale,
                              width:CGFloat(width)*scale, height:CGFloat(height)*scale)
            image.draw(in:area,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,
                       hints:[.interpolation:NSImageInterpolation.none.rawValue])
        }
    }
    static func packedPalette(_ look: Look) -> [UInt32] {
        var table = [UInt32](repeating:0,count:256)
        for (letter,paint) in paintsFor(look) {
            guard let byte = letter.asciiValue, byte != 46 else { continue }
            let r = UInt32((paint.redComponent * 255).rounded())
            let g = UInt32((paint.greenComponent * 255).rounded())
            let b = UInt32((paint.blueComponent * 255).rounded())
            table[Int(byte)] = 0xff000000 | (r << 16) | (g << 8) | b
        }
        return table
    }
    static func raster(_ layers: [Layer], _ palette: [UInt32]) -> SeatImage? {
        var left = 0, top = 0, right = width, bottom = height
        for layer in layers {
            left = min(left,layer.x); top = min(top,layer.y)
            right = max(right,layer.x + (layer.grid.map { $0.utf8.count }.max() ?? 0))
            bottom = max(bottom,layer.y + layer.grid.count)
        }
        let w = right - left, h = bottom - top
        var pixels = [UInt32](repeating:0,count:w*h)
        for layer in layers {
            var base = (layer.y - top) * w + layer.x - left
            for row in layer.grid {
                for (col, byte) in row.utf8.enumerated() where byte != 46 {
                    let paint = palette[Int(byte)]
                    if paint != 0 { pixels[base + col] = paint }
                }
                base += w
            }
        }
        let bytes = pixels.withUnsafeBytes { Data($0) }
        let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let provider = CGDataProvider(data:bytes as CFData), let space = CGColorSpace(name:CGColorSpace.sRGB),
              let bitmap = CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,
                space:space,bitmapInfo:CGBitmapInfo(rawValue:flags),provider:provider,decode:nil,
                shouldInterpolate:false,intent:.defaultIntent) else { return nil }
        let image = NSImage(cgImage:bitmap, size:NSSize(width:CGFloat(w),height:CGFloat(h)))
        return SeatImage(image:image,pixels:pixels,x:left,y:top,width:w,height:h)
    }

    /// Palette art that takes no colour from the look (a nameplate's ornament).
    static func drawSwatch(_ grid: [String], left: CGFloat, top: CGFloat, scale: CGFloat) { drawGrid(grid, palette, left: left, top: top, scale: scale) }
    private static func drawGrid(_ grid: [String], _ paints: [Character: NSColor], left: CGFloat, top: CGFloat, scale: CGFloat) {
        // Anti-aliasing would show seams between the pixel squares.
        let context = NSGraphicsContext.current
        let antialias = context?.shouldAntialias ?? true
        context?.shouldAntialias = scale < 1
        for (row, line) in grid.enumerated() {
            // A horizontal run is identical to its pixel squares at integral art scale.
            let bytes = line.utf8
            var i = bytes.startIndex, col = 0
            while i != bytes.endIndex {
                let c = bytes[i], start = col
                repeat { bytes.formIndex(after: &i); col += 1 }
                while scale >= 1 && i != bytes.endIndex && bytes[i] == c
                guard c != 46, let paint = paints[Character(UnicodeScalar(c))] else { continue }
                paint.setFill()
                NSRect(x:left + CGFloat(start)*scale, y:top + CGFloat(row)*scale, width:CGFloat(col-start)*scale, height:scale).fill(using:.sourceOver)
            }
        }
        context?.shouldAntialias = antialias
    }
}
