import Foundation

// No activity log is stored or sent. Check only on return from a sustained absence.
struct StudyCheck {
    private var session: Date?, away: Date?
    private var asked = false, pending = false

    static func threshold(_ history: [Segment]) -> Double {
        let recent = history.filter { $0.end.timeIntervalSince($0.start) >= 600 }.sorted { $0.end > $1.end }.prefix(20)
        let minutes = recent.map { $0.end.timeIntervalSince($0.start) / 60 }.sorted()
        return minutes.count < 5 ? 180 : max(120, 2 * minutes[(minutes.count - 1) / 2])
    }

    mutating func due(_ start: Date?, _ end: Date, _ visible: Bool, _ canAsk: Bool, _ threshold: () -> Double) -> Bool {
        if session != start { session = start; away = nil; asked = false; pending = false }
        guard let start, !asked else { return false }
        if !visible { if away == nil { away = end }; return false }
        if let away, end.timeIntervalSince(away) >= 3600, end.timeIntervalSince(start) / 60 >= threshold() { pending = true }
        away = nil
        asked = pending && canAsk
        return asked
    }
}
