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

final class ArcadeRound {
    let kind: String, seconds: Int
    var cells = [Int](repeating:0,count:25), solution = [Int](repeating:0,count:25)
    var oneWay = [Int](repeating:0,count:25), direction = [Int](repeating:0,count:25)
    var trail = Set<Int>(), stops = Set<Int>(), found = Set<Int>()
    var before = [Int](repeating:0,count:9), after = [Int](repeating:0,count:9)
    var order = [Int]()
    let menu = [1,12,5,6,8,9,10,11]
    var count = 0, moves = 0, served = 0
    var error = ""
    private let offset = [-5,1,5,-1]
    private var state: UInt32
    private func roll(_ max: Int) -> Int {
        state = state &* 1664525 &+ 1013904223
        return Int(state >> 8) % max
    }
    init(_ kind: String,_ seed: UInt64,_ level: Int,_ region: Int) {
        self.kind = kind
        state = region >= 0 ? UInt32(8003 + 71 * region + 1009 * level) : UInt32(truncatingIfNeeded:seed)
        seconds = kind == "delivery" ? 0 : max(10,28 - 2 * level)
        count = min(6,2+level)
        if kind == "cafe" {
            for _ in 0..<count {
                order.append(roll(2) == 0 ? 6 : 12)
                order.append([1,5,8,9,10,11][roll(6)])
                if level >= 2 { order.append(menu[roll(menu.count)]) }
            }
        } else if kind == "spot" {
            for i in 0..<9 { before[i] = roll(12)+1; after[i] = before[i] }
            for _ in 0..<count {
                var i = roll(9)
                while before[i] != after[i] { i = roll(9) }
                after[i] = (before[i]+roll(11))%12+1
            }
        } else {
            // Randomized DFS creates a simple, guaranteed-solvable route.
            var path = [0], seen: Set<Int> = [0]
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
            for j in 0..<count { stops.insert(path[(j+1)*(path.count-1)/(count+1)]) }
            for i in 0..<25 {
                let k = path.firstIndex(of:i) ?? -1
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
    private func turn(_ i: Int) {
        func rotate(_ b: Int) -> Int { ((b<<1)&15)|(b>>3) }
        cells[i] = rotate(cells[i]); oneWay[i] = rotate(oneWay[i])
    }
    private func trace() -> Bool {
        trail.removeAll()
        var next = 0, entry = 3
        while next >= 0 && next < 25 && !trail.contains(next) {
            let exit = cells[next] ^ (1<<entry)
            if (cells[next] & (1<<entry)) == 0 || oneWay[next] != 0 && oneWay[next] != exit { break }
            trail.insert(next)
            if next == 24 { return exit == 2 && stops.isSubset(of:trail) }
            guard let d = [1,2,4,8].firstIndex(of:exit) else { break }
            if d == 1 && next%5 == 4 || d == 3 && next%5 == 0 { break }
            next += offset[d]; entry = (d+2)%4
        }
        return false
    }
    func press(_ i: Int) -> Int {
        if kind == "delivery" {
            if i == 0 || i == 24 { return 0 }
            moves += 1; turn(i); return trace() ? 1 : 0
        }
        if kind == "cafe" {
            if menu[i] != order[served] { error = "주문 순서가 달라요"; return -1 }
            served += 1
            return served == order.count ? 1 : 0
        }
        if before[i] == after[i] { error = "여기는 그대로예요"; return -1 }
        found.insert(i); return found.count == count ? 1 : 0
    }
}
