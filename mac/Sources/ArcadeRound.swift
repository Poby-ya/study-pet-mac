import AppKit

// Keep this layout in sync with ArcadeRound.cs. Appended daily slots 20–21 and personal
// records 22–23 keep the original map bits and game history in place.
final class ArcadeStats {
    // Index 1 was 이상한 교실 찾기 until 2.2 (2026-12-15); 급식실 took its place and its counters.
    static let games = ["delivery","lunch","cafe","catch","shell","pairs","jump","memory","rain","spot","bake"]
    static let regions = ["벚꽃 마을","바다 우체국","달빛 서당","빵집 골목","오로라 해안","우주 항구","숲속 캠프","야간 열차"]
    static let skins = ["나무 책상","벚꽃 산책","은하철도","민트 소다"]
    static var skin: Int {
        guard let n = Int(Settings.get("jumpSkin")), n > 0, n < skins.count, Extras.owns("run\(n)") else { return 0 }
        return n
    }
    private var data = Array(repeating: 0, count: 26)
    init() {
        for (i, bit) in Settings.get("arcadeStats").split(separator: ",", omittingEmptySubsequences: false).prefix(26).enumerated() {
            data[i] = max(0,Int(bit) ?? 0)
        }
        let today = Int(AnimalShop.play().day) ?? 0
        if data[0] != today { data[0] = today; data[1] = 0; data[2] = 0; data[3] = 0; data[20] = 0; data[21] = 0; data[24] = 0 }
    }
    private var code: String { data.map(String.init).joined(separator:",") }
    func cleared(_ region: Int) -> Int { data[12+region] & 4095 }
    func next(_ region: Int) -> Int { (0..<12).first { cleared(region) & (1 << $0) == 0 } ?? 0 }
    func complete(_ region: Int, _ level: Int) throws {
        data[12+region] |= 1 << level
        try Settings.set("arcadeStats",code)
    }
    func daily(_ key: String) -> Int {
        guard let i = Self.games.firstIndex(of:key), i < 3 || i >= 8 else { return 0 }
        return min(99,data[i == 10 ? 24 : i >= 8 ? i+12 : i+1])
    }
    func best(_ key: String) -> Int {
        guard let i = Self.games.firstIndex(of:key) else { return 0 }
        return min(100,data[i == 10 ? 25 : i >= 8 ? i+14 : i+4])
    }
    func win(_ key: String,_ level: Int) -> (String,String) {
        if let i = Self.games.firstIndex(of:key) {
            if i >= 8 { data[i == 10 ? 24 : i+12] = min(99,daily(key)+1) }
            else if i < 3 { data[i+1] = min(99,daily(key)+1) }
            data[i == 10 ? 25 : i >= 8 ? i+14 : i+4] = max(level,best(key))
        }
        return ("arcadeStats",code)
    }
}

final class ArcadeRound {
    let kind: String, seconds: Int
    var cells = [Int](repeating:0,count:25), solution = [Int](repeating:0,count:25)
    var oneWay = [Int](repeating:0,count:25), direction = [Int](repeating:0,count:25)
    var trail = Set<Int>(), stops = Set<Int>()
    var order = [Int](), route = [Int]()
    /// A black arrow asks for the opposite key; a slip starts that order over (2.2, user: the cafe was far too easy).
    var reversed = Set<Int>()
    func want(_ i: Int) -> Int { reversed.contains(i) ? 3-order[i] : order[i] }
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
        if key != want(orders*group+progress) { penalty += 1; streak = 0; missAt = now; progress = 0 }
        else { progress += 1; streak += 1 }
        return false
    }
    func moving(_ now:Double) -> Bool { deliveryAt >= 0 || now-servedAt < 0.25 || now-tapAt < 0.19 || now-missAt < 0.42 }
    var walk: Double { min(2.4, 0.5 + 0.12 * Double(route.count)) }
    var count = 0, moves = 0
    var error = ""
    private let offset = [-5,1,5,-1]
    private var state: UInt32
    private func roll(_ max: Int) -> Int {
        state = state &* 1664525 &+ 1013904223
        return Int(state >> 8) % max
    }
    init(_ kind: String,_ seed: UInt64,_ level: Int,_ region: Int) {
        self.kind = kind
        group = level < 1 ? 4 : level < 3 ? 5 : level < 6 ? 6 : 7
        state = region >= 0 ? UInt32(8003 + 71 * region + 1009 * level) : UInt32(truncatingIfNeeded:seed)
        if kind == "cafe" {
            count = level < 1 ? 5 : level < 4 ? 6 : level < 7 ? 7 : 8
            // Presses a second, serving included: 1.6 at the first step up to 3.0 at the tenth.
            seconds = Int(ceil(Double(count*(group+1))/(1.6+0.155*Double(min(9,level)))))
            for i in 0..<(count*group) {
                var d = roll(4)
                if i%group != 0 && d == order[i-1] { d = (d+1+roll(3))%4 }
                order.append(d)
            }
            let flips = level < 2 ? 0 : level < 5 ? 1 : level < 8 ? 2 : 3
            for o in 0..<count { for _ in 0..<flips { var p = roll(group); while !reversed.insert(o*group+p).inserted { p = (p+1)%group } } }
        } else {
            seconds = kind == "delivery" ? 60 : max(10,28 - 2 * level)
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
        if i == 0 || i == 24 || cells[i] == 15 { return 0 }
        moves += 1; turn(i); return trace() ? 1 : 0
    }
}
