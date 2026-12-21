import AppKit

/// 사용 설명서: the topics as tabs on a wooden column, each paragraph a card (Windows: HelpWindow.cs).
final class HelpWindow: NSWindow, NSWindowDelegate {
    private let sections = HelpWindow.sections()
    private let topics = PixelWoodBar(), reading = NSScrollView(), document = FlippedView()
    private var tabs: [ClosureButton] = []
    private var shown = 0

    /// `open`: takes the reader to a screen named in the text, by its id in Shared/menu.json.
    private let open: (String) -> Void
    init(_ open: @escaping (String) -> Void = { _ in }) {
        self.open = open
        super.init(contentRect: NSRect(x: 0, y: 0, width: 900, height: 620), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        title = "사용 설명서 · 공부 친구"
        isReleasedWhenClosed = false; delegate = self; dressPixel()
        minSize = NSSize(width: 560, height: CGFloat(sections.count * 38 + 48))
        let page = PixelPage(); contentView = page
        for (i, section) in sections.enumerated() {
            let tab = ClosureButton(section.0, kind: .tab) { [weak self] in self?.show(i) }
            tabs.append(tab); topics.addSubview(tab)
        }
        let wide = (tabs.map(\.frame.width).max() ?? 100) + 12
        for (i, tab) in tabs.enumerated() { tab.frame = NSRect(x: 10, y: 10 + CGFloat(i) * 38, width: wide, height: 32) }
        topics.frame = NSRect(x: 0, y: 0, width: wide + 20, height: 620); page.addSubview(topics)
        reading.hasVerticalScroller = true; reading.scrollerStyle = .overlay; reading.drawsBackground = false; // every topic fits: no empty bar beside it
        reading.documentView = document; page.addSubview(reading)
        arrange(); center()
    }
    override func cancelOperation(_ sender: Any?) { close() }
    func windowDidResize(_ notification: Notification) { arrange() }

    private func arrange() {
        let size = contentLayoutRect.size
        topics.frame.size.height = size.height
        reading.frame = NSRect(x: topics.frame.maxX, y: 0, width: size.width - topics.frame.width, height: size.height)
        show(shown)
    }
    private func show(_ index: Int) {
        guard sections.indices.contains(index) else { return }
        let moved = index != shown; shown = index
        for (i, tab) in tabs.enumerated() { tab.state = i == index ? .on : .off }
        document.subviews.forEach { $0.removeFromSuperview() }
        let width = reading.contentSize.width - 40
        let title = PixelTheme.label(sections[index].0, font: PixelTheme.font(24)); title.setFrameOrigin(NSPoint(x: 20, y: 16)); document.addSubview(title)
        var y = title.frame.maxY + 12
        for paragraph in sections[index].1.components(separatedBy: "\n\n") where !paragraph.isEmpty {
            // "이름 {id}" lines are doors to the real screens (자주 찾는 곳): buttons, two to a row where there is room.
            let doors = Self.doors(paragraph)
            if !doors.isEmpty {
                let plain = paragraph.components(separatedBy: "\n").filter { Self.door($0) == nil }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
                if !plain.isEmpty { let head = PixelTheme.label(plain); head.setFrameOrigin(NSPoint(x: 20, y: y)); document.addSubview(head); y = head.frame.maxY + 8 }
                let across = width >= 440 ? 2 : 1, wide = ((width - CGFloat(across - 1) * 8) / CGFloat(across)).rounded(.down)
                for (i, door) in doors.enumerated() {
                    let b = ClosureButton(door.name) { [weak self] in self?.open(door.id) }; b.setAccessibilityLabel(door.name + " 열기")
                    b.frame = NSRect(x: 20 + CGFloat(i % across) * (wide + 8), y: y + CGFloat(i / across) * 42, width: wide, height: 36); document.addSubview(b)
                }
                y += CGFloat((doors.count + across - 1) / across) * 42 + 8; continue
            }
            let words = NSTextField(wrappingLabelWithString: ""); words.attributedStringValue = Self.styled(paragraph.trimmingCharacters(in: .whitespacesAndNewlines)); words.isSelectable = false
            let tall = ceil(words.sizeThatFits(NSSize(width: width - 28, height: 10000)).height)
            let card = PixelCard(frame: NSRect(x: 20, y: y, width: width, height: tall + 22))
            words.frame = NSRect(x: 14, y: 12, width: width - 28, height: tall); card.addSubview(words)
            document.addSubview(card); y = card.frame.maxY + 12
        }
        document.frame = NSRect(x: 0, y: 0, width: reading.contentSize.width, height: max(y + 4, reading.contentSize.height))
        if moved { reading.contentView.scroll(to: .zero); reading.reflectScrolledClipView(reading.contentView) }
    }
    /// Lines with room between them; a short line among others reads as a small heading.
    private static func styled(_ text: String) -> NSAttributedString {
        let out = NSMutableAttributedString(), lines = text.components(separatedBy: "\n")
        let space = NSMutableParagraphStyle(); space.lineSpacing = 6; space.paragraphSpacing = 1
        for (i, line) in lines.enumerated() {
            let head = lines.count > 1 && line.count <= 24 && !line.hasSuffix(".") && !line.contains(":")
            out.append(NSAttributedString(string: line + (i < lines.count - 1 ? "\n" : ""), attributes: [.font: head ? PixelTheme.font() : PixelTheme.smallFont(15), .foregroundColor: PixelTheme.ink, .paragraphStyle: space]))
        }
        return out
    }

    private static func door(_ line: String) -> (name: String, id: String)? {
        let line = line.trimmingCharacters(in: .whitespaces)
        guard line.hasSuffix("}"), let from = line.range(of: " {", options: .backwards) else { return nil }
        return (String(line[..<from.lowerBound]), String(line[from.upperBound...].dropLast()))
    }
    static func doors(_ text: String) -> [(name: String, id: String)] { text.components(separatedBy: "\n").compactMap { door($0) } }

    static func sections() -> [(String, String)] {
        guard let url = Bundle.main.url(forResource: "help", withExtension: "txt"), let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "## ").filter { !$0.isEmpty }.compactMap { part in
            guard let newline = part.firstIndex(of: "\n") else { return nil }
            return (String(part[..<newline]).trimmingCharacters(in: .whitespacesAndNewlines), String(part[part.index(after: newline)...]).trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
}
