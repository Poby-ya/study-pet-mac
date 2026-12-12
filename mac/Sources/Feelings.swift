import Foundation

/// One expression: its eyes, the same looking down at the book, the mouth, and rosy cheeks or not.
struct FeltFace {
    let eyes: String, down: String, mouth: String
    let marks: [[Any]]
}

/// How I feel when I sit down to study (user, 2026-12-12): asked after a subject is picked. My face stays my own; twice a
/// minute it changes for six seconds, for friends too, once with a burst of pictures, and every other burst I say a
/// line about it in my own bubble. The art, faces and lines are in Shared/customization.json (Windows: Feelings.cs).
struct Feeling {
    let id: Int
    let title: String
    let lines: [String], icon: [String]
    let faces: [FeltFace]
    let art: [String: Any]
    init(_ art: [String: Any]) {
        self.art = art
        id = art["id"] as! Int; title = art["title"] as! String
        lines = art["lines"] as! [String]; icon = art["icon"] as! [String]
        faces = (art["faces"] as! [[String: Any]]).map { FeltFace(eyes: $0["eyes"] as! String, down: $0["down"] as! String, mouth: $0["mouth"] as! String, marks: $0["marks"] as! [[Any]]) }
    }
}

enum Feelings {
    static let all = (Customization.root["feelings"] as! [[String: Any]]).map(Feeling.init)
    /// 0, or a number only a newer version knows, is nothing.
    static func find(_ id: Int) -> Feeling? { all.first { $0.id == id } }
    static var current: Int { Int(Settings.get("feeling")).flatMap { find($0)?.id } ?? 0 }

    private static func at(_ tick: Int, _ seed: Int) -> Int { tick + seed * 97 }
    /// Six seconds of every minute, on the same clock as Routine.studyMoment and never at the same time.
    static func flaring(_ tick: Int, _ seed: Int) -> Bool { (36..<60).contains(at(tick, seed) % 240) }
    /// Which of the feeling's faces shows (1, 2, …), or 0 for my own: with the burst, and once more half a minute later.
    static func face(_ tick: Int, _ seed: Int) -> Int {
        let now = at(tick, seed)
        return flaring(tick, seed) ? 1 + now / 240 * 2 % 3 : (150..<174).contains(now % 240) ? 1 + (now / 240 * 2 + 1) % 3 : 0
    }
    /// What I say during every other burst, going through the lines in turn.
    static func line(_ id: Int, _ tick: Int, _ seed: Int) -> String {
        let round = at(tick, seed) / 240
        guard let felt = find(id), flaring(tick, seed), round % 2 == 0 else { return "" }
        return felt.lines[round / 2 % felt.lines.count]
    }

    // ---- The diary: feelings.csv beside sessions.csv, on this Mac only: "2026-12-12 14:03:00,수학,신나요". ----
    private static var diaryURL: URL { Records.folder.appendingPathComponent("feelings.csv") }
    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()
    static func write(_ date: Date, _ subject: String, _ id: Int) throws {
        guard let felt = find(id) else { return }
        try FileManager.default.createDirectory(at: Records.folder, withIntermediateDirectories: true)
        let line = "\(stamp.string(from: date)),\(Records.cleanSubject(subject)),\(felt.title)\r\n"
        guard FileManager.default.fileExists(atPath: diaryURL.path) else { try ("\u{FEFF}" + line).write(to: diaryURL, atomically: true, encoding: .utf8); return }
        let file = try FileHandle(forWritingTo: diaryURL)
        defer { try? file.close() }
        try file.seekToEnd(); try file.write(contentsOf: Data(line.utf8))
    }
    /// Newest first; lines that can't be read are skipped.
    static func diary() -> [(at: Date, subject: String, feeling: Feeling)] {
        guard let text = try? String(contentsOf: diaryURL, encoding: .utf8) else { return [] }
        return text.replacingOccurrences(of: "\u{FEFF}", with: "").split(whereSeparator: \.isNewline).compactMap { line -> (at: Date, subject: String, feeling: Feeling)? in
            guard let first = line.firstIndex(of: ","), let last = line.lastIndex(of: ","), first < last,
                  let felt = all.first(where: { $0.title == line[line.index(after: last)...] }), let date = stamp.date(from: String(line[..<first])) else { return nil }
            return (date, String(line[line.index(after: first)..<last]), felt)
        }.reversed()
    }
}
