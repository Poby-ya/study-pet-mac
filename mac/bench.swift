import AppKit

/// How much processor time five studying desks take (build.yml's "Compare CPU" builds this into the last release and into this one).
enum Bench {
    /// What a view on this window draws into: pixels a point, and whether it is a plain bitmap.
    private final class Probe: NSView {
        var told = false
        override func draw(_ dirtyRect: NSRect) {
            if told { return }
            told = true
            let cg = NSGraphicsContext.current!.cgContext, to = cg.userSpaceToDeviceSpaceTransform
            print("context: bits \(cg.bitsPerPixel), to device \(to), backing \(convertToBacking(NSSize(width: 1, height: 1))), window space \(window?.colorSpace?.localizedName ?? "-")")
        }
    }
    private static func cpu() -> Double {
        var u = rusage(); getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
    }
    static func run() -> Int32 {
        Records.folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("studypet-bench-\(getpid())")
        try? FileManager.default.createDirectory(at: Records.folder, withIntermediateDirectories: true)
        let pet = PetWindow()
        var sim = 0.0
        let start = Date(timeIntervalSince1970: 1_796_620_200)
        let live = CommandLine.arguments.contains("--live")
        if !live { pet.clock = { start.addingTimeInterval(sim) } }
        pet.myName = { "지우" }
        pet.bubbleText = { "영어\n23분째 공부 중" }
        pet.board = { ("공부 중 4 · 쉬는 중 1", ["민지 · 수학 · 32분", "서연 · 영어 · 1시간", "하린 · 과학 · 12분", "준혁 · 국어 · 5분"]) }
        pet.arrangement = { (5, 1, 2) }
        let seats: [(Int, String, Look, Bool, String)] = [
            (0, "민지", Look.parse("g213402", girl: true), false, "수학\n32분째 공부 중"), (1, "준혁", Look.parse("b120310", girl: false), true, "국어 · 5분\n잠깐 쉬는 중"),
            (3, "서연", Look.parse("g302114", girl: true), false, "영어\n1시간째 공부 중"), (4, "하린", Look.parse("g120231", girl: true), false, "과학\n12분째 공부 중")]
        for (cell, name, look, dozing, text) in seats {
            var seat = PetWindow.Seat(name: name, look: look, here: true, dozing: dozing, text: text)
            seat.id = "f\(cell)"
            pet.cells[cell] = { seat }
        }
        if live { // the real window with its own timer
            NSApp.finishLaunching()
            pet.setMood(.studying)
            pet.contentView!.addSubview(Probe(frame: NSRect(x: 0, y: 0, width: 1, height: 1)))
            pet.setDisplaySize(130)
            var before = 0.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { before = cpu() }
            for round in 1...2 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 8 + 50 * Double(round)) {
                    print(String(format: "live %d: %.2f%% of a core over 50 s, visible %d", round, (cpu() - before) * 2, pet.occlusionState.contains(.visible) ? 1 : 0))
                    before = cpu()
                    if round < 2 { return }
                    let shot = Process(); shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                    shot.arguments = ["-x", "-o", "-l\(pet.windowNumber)", CommandLine.arguments[2]]
                    try? shot.run(); shot.waitUntilExit()
                    exit(0)
                }
            }
            NSApp.run()
        }
        pet.preview(.studying, frame: 8)
        let size = pet.canvasSize
        // Twice the points, as a Retina screen has.
        let cg = CGContext(data: nil, width: Int(size.width * 2), height: Int(size.height * 2), bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)! // as a window's
        cg.translateBy(x: 0, y: size.height * 2); cg.scaleBy(x: 2, y: -2)
        #if LAYERED // the classroom is a layer of its own, painted when it changes
        var shown = -1
        func paint() {
            pet.prepareRoom()
            if pet.roomSerial != shown { shown = pet.roomSerial; pet.roomPaint(); cg.clear(CGRect(origin: .zero, size: size)) }
            pet.paint(room: false)
        }
        #else
        func paint() { pet.paint() }
        #endif
        for round in 0..<4 {
            sim = 0
            var frames = 0
            let before = cpu()
            while sim < 120 {
                autoreleasepool {
                    let step = max(0.015, pet.nextStep)
                    sim += step
                    pet.advanceAnimation(step)
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
                    cg.clear(CGRect(origin: .zero, size: size))
                    paint()
                    NSGraphicsContext.restoreGraphicsState()
                    frames += 1
                }
            }
            let used = cpu() - before
            print(String(format: "round %d: %d frames, %.0f ms = %.2f%% of a core over 120 s", round, frames, used * 1000, used / 1.2))
        }
        if CommandLine.arguments.count > 2 { try? NSBitmapImageRep(cgImage: cg.makeImage()!).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[2])) }
        return 0
    }
}
