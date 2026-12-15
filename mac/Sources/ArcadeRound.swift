import AppKit

// Keep this layout in sync with ArcadeRound.cs. The three day counters expire,
// the eight personal records and eight sets of region bits never do.
final class ArcadeStats {
    static let games = ["delivery","spot","cafe","catch","shell","pairs","jump","memory"]
    static let regions = ["벚꽃 마을","바다 우체국","달빛 서당","빵집 골목","오로라 해안","우주 항구","숲속 캠프","야간 열차"]
    static let skins = ["나무 책상","벚꽃 산책","은하철도","민트 소다"]
    static var skin: Int {
        guard let n = Int(Settings.get("jumpSkin")), n > 0, n < skins.count, Extras.owns("run\(n)") else { return 0 }
        return n
    }
    private var data = Array(repeating: 0, count: 20)
    init() {
        for (i, bit) in Settings.get("arcadeStats").split(separator: ",", omittingEmptySubsequences: false).prefix(20).enumerated() {
            data[i] = max(0,Int(bit) ?? 0)
        }
        let today = Int(AnimalShop.play().day) ?? 0
        if data[0] != today { data[0] = today; data[1] = 0; data[2] = 0; data[3] = 0 }
    }
    private var code: String { data.map(String.init).joined(separator:",") }
    func cleared(_ region: Int) -> Int { data[12+region] & 4095 }
    func next(_ region: Int) -> Int { (0..<12).first { cleared(region) & (1 << $0) == 0 } ?? 0 }
    func complete(_ region: Int, _ level: Int) throws {
        data[12+region] |= 1 << level
        try Settings.set("arcadeStats",code)
    }
    func daily(_ key: String) -> Int {
        guard let i = Self.games.firstIndex(of:key), i < 3 else { return 0 }
        return min(99,data[i+1])
    }
    func best(_ key: String) -> Int {
        guard let i = Self.games.firstIndex(of:key) else { return 0 }
        return min(100,data[i+4])
    }
    func win(_ key: String,_ level: Int) -> (String,String) {
        if let i = Self.games.firstIndex(of:key) {
            if i < 3 { data[i+1] = min(99,daily(key)+1) }
            data[i+4] = max(level,best(key))
        }
        return ("arcadeStats",code)
    }
}

/// The fixtures in 이상한 교실 찾기: the desk's and the room's own designs, one kind to a place (Windows: SpotRoom).
enum SpotRoom {
    private static let places = ["wallLeft","board","wall","hangingPlant","lamp","bagShape","prop","cup","clock"]
    private static let arts: [[(id: Int, grid: [String])]] = places.map { key in
        Customization.categories.first { $0.key == key }!.art.compactMap { art in
            let grid = Customization.grid(art)
            guard let id = art["id"] as? Int, let top = grid.first, !top.isEmpty else { return nil }
            return (id,grid)
        }.sorted { $0.id < $1.id }
    }
    static func size(_ place: Int) -> Int { arts[place].count }
    /// What I have put up myself, -1 where there is nothing of mine.
    static func slot(_ place: Int) -> String { places[place] }
    static func id(_ place: Int,_ design: Int) -> Int { arts[place][design % arts[place].count].id }
    static func mine(_ c: Customization?) -> [Int] {
        let defaults = c?.worn("theme")?["defaults"] as? [String:Int]
        return places.enumerated().map { i,key in
            let id = c?.worn(key) != nil ? c!.value(key) : defaults?[key] ?? 0
            return arts[i].firstIndex { $0.id == id } ?? -1
        }
    }
    /// A code is the design, plus 100 for its main colour changed or 200 for a small part's.
    static func grid(_ place: Int,_ code: Int) -> [String] {
        var grid = arts[place][code % 100].grid
        if places[place] == "bagShape" { grid = grid.map { $0.replacingOccurrences(of:"M",with:"z").replacingOccurrences(of:"H",with:"i") } }
        if places[place] == "clock" { grid = grid.map { $0.replacingOccurrences(of:"h",with:"e") } }
        if code < 100 || code >= 300 { return grid }
        var counts = [UInt8:Int]()
        for row in grid { for c in row.utf8 where c != 46 && c != 107 { counts[c,default:0] += 1 } } // all but "." and the outline "k"
        let inks = counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
        let least = max(4,counts.values.reduce(0,+) / 12)
        let from = code < 200 ? inks[0].key : inks.last { $0.value >= least || $0.key == inks[0].key }!.key
        let to = Array("rpzgtQyw".utf8).max { far(from,$0) < far(from,$1) }!
        return grid.map { String(decoding:$0.utf8.map { $0 == from ? to : $0 },as:UTF8.self) }
    }
    private static func far(_ a: UInt8,_ b: UInt8) -> Int {
        func parts(_ c: UInt8) -> [Int] {
            let ink = Sprites.palette[Character(UnicodeScalar(c))]?.usingColorSpace(.sRGB) ?? .black
            return [ink.redComponent,ink.greenComponent,ink.blueComponent].map { Int(($0*255).rounded()) }
        }
        return zip(parts(a),parts(b)).reduce(0) { $0 + ($1.0-$1.1)*($1.0-$1.1) }
    }
}

final class ArcadeRound {
    let kind: String, seconds: Int
    var cells = [Int](repeating:0,count:25), solution = [Int](repeating:0,count:25)
    var oneWay = [Int](repeating:0,count:25), direction = [Int](repeating:0,count:25)
    var trail = Set<Int>(), stops = Set<Int>(), found = Set<Int>()
    var before = [Int](repeating:0,count:9), after = [Int](repeating:0,count:9)
    var order = [Int](), route = [Int]()
    let group: Int
    var servedAt = -10.0, deliveryAt = -1.0, tapAt = -10.0, missAt = -10.0
    var orders = 0, progress = 0, streak = 0, penalty = 0, lastTap = -1
    var ready: Bool { progress == group && orders < count }
    @discardableResult func cafePress(_ key:Int,_ now:Double) -> Bool {
        guard orders<count, (0...4).contains(key), now+Double(penalty)<Double(seconds) else { return false }
        if key == 4 {
            guard ready else { return false }
            orders += 1; progress = 0; servedAt = now
            return orders == count
        }
        if ready { return false }
        tapAt = now; lastTap = key
        if key != order[orders*group+progress] { penalty += 1; streak = 0; missAt = now }
        else { progress += 1; streak += 1 }
        return false
    }
    func moving(_ now:Double) -> Bool { deliveryAt >= 0 || now-servedAt < 0.25 || now-tapAt < 0.19 || now-missAt < 0.42 }
    var walk: Double { min(2.4, 0.5 + 0.12 * Double(route.count)) }
    var count = 0, moves = 0
    /// 이상한 교실 찾기: my classroom twice, and where each change shows (ArcadeView.swift).
    var zoomed = false, pan = NSPoint.zero
    var spotLeft: NSImage?, spotRight: NSImage?, spotMarks = [NSRect](repeating: .zero, count: 9)
    var error = ""
    private let offset = [-5,1,5,-1]
    private var state: UInt32
    private func roll(_ max: Int) -> Int {
        state = state &* 1664525 &+ 1013904223
        return Int(state >> 8) % max
    }
    init(_ kind: String,_ seed: UInt64,_ level: Int,_ region: Int,_ mine: [Int]? = nil) {
        self.kind = kind
        group = level < 2 ? 3 : level < 4 ? 4 : level == 4 ? 5 : 6
        state = region >= 0 ? UInt32(8003 + 71 * region + 1009 * level) : UInt32(truncatingIfNeeded:seed)
        let cafeTime = level < 2 ? 18 : level < 4 ? 19 : level == 4 ? 20 : max(19,22-max(0,level-6))
        seconds = kind == "delivery" ? 60 : kind == "cafe" ? cafeTime : max(10,28 - 2 * level)
        count = min(6,2+level)
        if kind == "cafe" {
            count = level == 0 ? 3 : level < 3 ? 4 : level < 6 ? 5 : 6
            for i in 0..<(count*group) {
                var d = roll(4)
                if i%group != 0 && d == order[i-1] { d = (d+1+roll(3))%4 }
                order.append(d)
            }
        } else if kind == "spot" {
            // Another design at first, then the same one in another colour, then only a small part of it.
            for i in 0..<9 {
                let n = roll(SpotRoom.size(i))
                before[i] = mine.map { $0[i] >= 0 ? $0[i] : n } ?? n; after[i] = before[i]
            }
            for i in 0..<count {
                var n = roll(9)
                while before[n] != after[n] { n = roll(9) }
                let size = SpotRoom.size(n), other = (before[n] + 1 + roll(size-1)) % size
                let same = SpotRoom.grid(n,before[n]) == SpotRoom.grid(n,other)
                after[n] = level < 2 ? (same || i == 1 ? -1 : other)
                    : before[n] + (i%3 == 1 ? 300 : level < 4 ? 100 : 200)
            }
        } else {
            // From the fourth round the road crosses itself once or more: walk until one that does arrives.
            var path = [Int](), go = 0
            while level >= 3 && go < 400 && !(path.last == 24 && Set(path).count < path.count) { path = crossing(); go += 1 }
            if !(path.last == 24 && Set(path).count < path.count) { path = [0] }
            // A randomized depth-first walk avoids intersections and never strands a parcel.
            var seen: Set<Int> = [0]
            while let i = path.last, i != 24 {
                var choices = [Int]()
                for d in offset {
                    let n = i+d
                    if n >= 0 && n < 25 && abs(n%5-i%5) <= 1 && !seen.contains(n) { choices.append(n) }
                }
                if choices.isEmpty { path.removeLast() }
                else { let next = choices[roll(choices.count)]; seen.insert(next); path.append(next) }
            }
            count = min(3,level)
            for j in 0..<count {
                var at = (j+1)*(path.count-1)/(count+1)
                while stops.contains(path[at]) || path.firstIndex(of:path[at]) != path.lastIndex(of:path[at]) { at += 1 }
                stops.insert(path[at])
            }
            for i in 0..<25 {
                let k = path.firstIndex(of:i) ?? -1
                if k >= 0 && k != path.lastIndex(of:i) { solution[i] = 15; cells[i] = 15; continue }
                let a = k < 0 ? roll(4) : k == 0 ? 3 : offset.firstIndex(of:path[k-1]-i)!
                let b = k < 0 ? (a+1+roll(3))%4 : i == 24 ? 1 : offset.firstIndex(of:path[k+1]-i)!
                solution[i] = (1<<a)|(1<<b); cells[i] = solution[i]
                if k > 0 && i != 24 && level >= 2 && k%3 == 1 && !stops.contains(i) { oneWay[i] = 1<<b }
                direction[i] = oneWay[i]
                if i != 0 && i != 24 { for _ in 0..<roll(4) { turn(i) } }
            }
            if trace() { turn(path[1]); _ = trace() }
        }
    }
    /// A walk that may go straight over its own straight road; it ends at the house or wherever it got stuck.
    private func crossing() -> [Int] {
        var path = [0]
        while let i = path.last, i != 24 {
            var next = [Int]()
            for d in 0..<4 {
                let n = i+offset[d]
                if n < 0 || n > 24 || abs(n%5-i%5) > 1 { continue }
                guard let k = path.firstIndex(of:n) else { next.append(d); continue }
                let over = n+offset[d]
                if k > 0 && k == path.lastIndex(of:n) && k < path.count-1 && path[k+1]-n == n-path[k-1] && abs(path[k+1]-n) != abs(offset[d])
                    && over >= 0 && over < 25 && abs(over%5-n%5) <= 1 && !path.contains(over) { next.append(d) }
            }
            if next.isEmpty { break }
            let go = offset[next[roll(next.count)]], cross = path.contains(i+go)
            path.append(i+go); if cross { path.append(i+2*go) }
        }
        return path
    }
    private func turn(_ i: Int) {
        func rotate(_ b: Int) -> Int { ((b<<1)&15)|(b>>3) }
        cells[i] = rotate(cells[i]); oneWay[i] = rotate(oneWay[i])
    }
    private func trace() -> Bool {
        trail.removeAll(); route.removeAll()
        var next = 0, entry = 3
        // A crossroads is passed once each way, so its two roads count apart.
        var passed = Set<Int>()
        while next >= 0 && next < 25 && passed.insert(cells[next] == 15 ? 25+next+25*(entry%2) : next).inserted {
            let exit = cells[next] == 15 ? 1<<((entry+2)%4) : cells[next] ^ (1<<entry)
            if (cells[next] & (1<<entry)) == 0 || oneWay[next] != 0 && oneWay[next] != exit { break }
            trail.insert(next); route.append(next)
            if next == 24 { return exit == 2 && stops.isSubset(of:trail) }
            guard let d = [1,2,4,8].firstIndex(of:exit) else { break }
            if d == 1 && next%5 == 4 || d == 3 && next%5 == 0 { break }
            next += offset[d]; entry = (d+2)%4
        }
        return false
    }
    func press(_ i: Int) -> Int {
        if kind == "delivery" {
            if i == 0 || i == 24 || cells[i] == 15 { return 0 }
            moves += 1; turn(i); return trace() ? 1 : 0
        }
        if before[i] == after[i] { error = "여기는 그대로예요"; return -1 }
        found.insert(i); return found.count == count ? 1 : 0
    }
}
