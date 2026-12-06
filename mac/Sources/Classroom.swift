import Foundation

/// The classroom (교실 배치, 2026-12-06): which desks are out and who sits at each. Settings "classroom" is
/// "<layout>|<cell>,<cell>,…", cells left to right with the back row first; "@" is me and "" an empty desk.
/// The old seatmate keys are still written as my row's nearest neighbours, for older versions on linked devices.
/// Windows: Classroom.cs.
enum Classroom {
    static let layouts = ["3x1", "5x1", "3x2"]
    static let me = "@"

    static func size(_ layout: String) -> (columns: Int, rows: Int) { layout == "5x1" ? (5, 1) : layout == "3x2" ? (3, 2) : (3, 1) }
    /// Where I sit in a new layout: the middle, and the front row of two.
    static func home(_ layout: String) -> Int { layout == "5x1" ? 2 : layout == "3x2" ? 4 : 1 }

    /// Without a saved classroom, the old pair of seatmates beside me. `left` and `right` are the old keys, which
    /// saveClassroom keeps equal to my neighbours: when they differ, an older version on a linked device changed them,
    /// and its pick takes the desk right beside me.
    static func parse(_ saved: String, left: String, right: String) -> (layout: String, cells: [String]) {
        let parts = saved.components(separatedBy: "|")
        guard parts.count == 2, layouts.contains(parts[0]) else { return ("3x1", clean([left, me, right], "3x1")) }
        let layout = parts[0], (columns, rows) = size(layout)
        var cells = clean(Array((parts[1].components(separatedBy: ",") + Array(repeating: "", count: columns * rows)).prefix(columns * rows)), layout)
        let mine = cells.firstIndex(of: me)!
        if left != neighbours(layout, cells).left && mine % columns > 0 { cells = place(cells, mine - 1, left) }
        if right != neighbours(layout, cells).right && mine % columns < columns - 1 { cells = place(cells, mine + 1, right) }
        return (layout, cells)
    }

    /// Me exactly once, nobody twice. I may sit at any desk, either row (2026-12-07 user decision: free seating).
    private static func clean(_ given: [String], _ layout: String) -> [String] {
        var cells = given.map { $0.trimmingCharacters(in: .whitespaces) }
        var seen = Set<String>()
        for i in cells.indices where !cells[i].isEmpty && !seen.insert(cells[i]).inserted { cells[i] = "" }
        if !cells.contains(me) { cells[home(layout)] = me }
        return cells
    }

    static func format(_ layout: String, _ cells: [String]) -> String { layout + "|" + cells.joined(separator: ",") }

    private static func distance(_ a: Int, _ b: Int, _ columns: Int) -> Int { abs(a % columns - b % columns) + 10 * abs(a / columns - b / columns) } // my row first

    /// The nearest friend on each side of me in my row: what older versions show as 양옆 자리.
    static func neighbours(_ layout: String, _ cells: [String]) -> (left: String, right: String) {
        let columns = size(layout).columns
        guard let mine = cells.firstIndex(of: me) else { return ("", "") }
        let row = (mine - mine % columns)..<(mine - mine % columns + columns)
        return (row.filter { $0 < mine && !cells[$0].isEmpty }.last.map { cells[$0] } ?? "",
                row.filter { $0 > mine && !cells[$0].isEmpty }.first.map { cells[$0] } ?? "")
    }

    /// `id` (a friend, or me) to `cell`: whoever sat there swaps to where `id` was, or leaves if `id` came from
    /// outside. "" empties the cell. My own desk is never emptied nor taken by someone from outside.
    static func place(_ cells: [String], _ cell: Int, _ id: String) -> [String] {
        var next = cells
        guard cell >= 0 && cell < next.count else { return next }
        let from = id.isEmpty ? -1 : next.firstIndex(of: id) ?? -1
        if from == cell || next[cell] == me && from < 0 { return next }
        if from >= 0 { next[from] = next[cell] }
        next[cell] = id
        return next
    }

    /// The empty desk nearest mine, my row first; -1 when every desk is taken.
    static func nearest(_ layout: String, _ cells: [String]) -> Int {
        let mine = cells.firstIndex(of: me) ?? 0, columns = size(layout).columns
        return cells.indices.filter { cells[$0].isEmpty }.min { (distance($0, mine, columns), $0) < (distance($1, mine, columns), $1) } ?? -1
    }

    /// Another layout: I go to its usual desk and everyone keeps their place beside me where it fits;
    /// the rest take the empty desks nearest mine, nearest people first, and whoever doesn't fit leaves the desks.
    static func switchLayout(_ from: String, _ cells: [String], to: String) -> [String] {
        let (c0, c1) = (size(from).columns, size(to).columns)
        let (me0, me1) = (cells.firstIndex(of: me) ?? 0, home(to))
        let (columns, rows) = size(to)
        var next = Array(repeating: "", count: columns * rows)
        next[me1] = me
        let others = cells.indices.filter { !cells[$0].isEmpty && $0 != me0 }.sorted { (distance($0, me0, c0), $0) < (distance($1, me0, c0), $1) }
        var homeless: [String] = []
        for i in others {
            let col = me1 % c1 + i % c0 - me0 % c0, row = me1 / c1 + i / c0 - me0 / c0
            if col >= 0 && col < columns && row >= 0 && row < rows && next[row * columns + col].isEmpty { next[row * columns + col] = cells[i] }
            else { homeless.append(cells[i]) }
        }
        for id in homeless { let free = nearest(to, next); if free >= 0 { next[free] = id } }
        return next
    }
}
