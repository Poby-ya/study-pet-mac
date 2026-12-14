import AppKit

/// Things that last a while (a session, a day, an hour of study), each with its picture and the time it has left (Windows: StarShop.cs).
final class StarShopWindow: NSWindow, NSWindowDelegate {
    private static let heads = ["스페셜 음료  ·  이번 공부 동안", "책상 향  ·  24시간", "교실 연출  ·  공부한 시간으로 60분"]
    private let balance = PixelTheme.label("")
    private var cells: [LookCell] = []
    private let studying: () -> Bool, used: (String) -> Void

    init(studying: @escaping () -> Bool, used: @escaping (String) -> Void) {
        self.studying = studying; self.used = used
        let rect = NSRect(x: 0, y: 0, width: 424, height: 500)
        super.init(contentRect: rect, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "별 상점 · 공부 친구"; isReleasedWhenClosed = false; delegate = self; dressPixel()
        let page = PixelPage(frame: rect); contentView = page
        balance.alignment = .center; balance.frame = NSRect(x: 0, y: 10, width: rect.width, height: 22); page.addSubview(balance)
        for i in Extras.effects.indices {
            let top = 34 + CGFloat(i / 3) * 154
            if i % 3 == 0 {
                let head = PixelTheme.label(Self.heads[i / 3]); head.setFrameOrigin(NSPoint(x: 14, y: top + 10)); page.addSubview(head)
            }
            let cell = LookCell(frame: NSRect(x: 11 + CGFloat(i % 3) * 135, y: top + 32, width: 130, height: 114))
            cell.wide = true; cell.caption = Extras.effects[i]; cell.make = { Self.picture(i) }
            cell.run = { [weak self] in self?.use(i) }
            page.addSubview(cell); cells.append(cell)
        }
        fill(); center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    override func cancelOperation(_ sender: Any?) { NSApp.stopModal() }

    /// What the friend's gift box brought and is still unused.
    private static func gift(_ n: Int) -> Bool {
        Set(Settings.get("tickets").components(separatedBy: ",")).subtracting(Settings.get("usedTickets").components(separatedBy: ",")).contains("fx\(n + 1)")
    }
    private func fill() {
        balance.attributedStringValue = PetText.starred("내 별  ★ \(PetText.grouped(AnimalShop.balance(Extras.minutes)))", font: PixelTheme.font(), color: PixelTheme.ink)
        balance.alignment = .center
        for (n, cell) in cells.enumerated() {
            let kind = Extras.kind(n)
            cell.worn = Extras.active(kind) == n % 3 + 1
            cell.note = cell.worn ? "✓ " + Extras.left(kind) : Self.gift(n) ? "받은 선물" : "★\(Extras.cost(n))"
            cell.needsDisplay = true
        }
    }
    private func use(_ n: Int) {
        let kind = Extras.kind(n), cost = Self.gift(n) ? 0 : Extras.cost(n), stars = AnimalShop.balance(Extras.minutes)
        if n < 3 && !studying() { PixelAlert.tell("공부를 시작한 뒤 음료를 골라 주세요."); return }
        if stars < cost { PixelAlert.tell("별이 ★ \(PetText.grouped(cost - stars)) 부족해요."); return }
        let now = Extras.active(kind)
        var words = "\(Extras.effects[n])을(를) 사용할까요?"
        if now > 0 { words += "\n지금 쓰는 \(Extras.effects[n / 3 * 3 + now - 1])은(는) 끝나요. (\(Extras.left(kind)))" }
        words += "\n★ \(PetText.grouped(stars)) → ★ \(PetText.grouped(stars - cost))"
        guard PixelAlert.ask("별 상점", words, ["사용", "취소"]) == 0 else { return }
        do { if try Extras.use(n) { used(Extras.effects[n] + " 준비 완료!") } else { PixelAlert.tell("별이 부족해요.") } }
        catch { PixelAlert.tell("저장하지 못했어요.\n" + error.localizedDescription) }
        fill()
    }
    private static func picture(_ n: Int) -> NSImage {
        let size = LookCell.widePicture
        return NSImage(size: size, flipped: true) { rect in
            if n < 6 {
                let grid = n < 3 ? Sprites.specials[n] : PetWindow.deskExtras[n - 3]
                let scale = max(1, min(size.width / CGFloat(grid[0].count), size.height / CGFloat(grid.count)).rounded(.down))
                Sprites.drawSwatch(grid, left: ((size.width - CGFloat(grid[0].count) * scale) / 2).rounded(.down), top: ((size.height - CGFloat(grid.count) * scale) / 2).rounded(.down), scale: scale)
            } else {
                Sprites.color(0x4A5686).setFill(); rect.fill()
                NSBezierPath(rect: rect).addClip()
                PetWindow.drawAura(n - 5, 1.7, rect, max(1, (size.width / 42).rounded(.down)))
            }
            return true
        }
    }
}

/// Where the stars came from and went, line by line; the lines add up to the balance. What happened before v0.19 was
/// not kept apart, so it is one line each way (Windows: StarBookWindow).
enum StarBook {
    static func rows() -> [(title: String, stars: Int)] {
        let e = AnimalShop.extra(), l = Extras.logged
        var looks: [String: Int] = [:]
        for (key, paid) in LookShop.costs() { looks[LookShop.group(key), default: 0] += paid }
        let spent = Extras.map(Extras.get("expenses"))
        func used(_ kind: String) -> Int { spent.filter { $0.key.hasSuffix("-" + kind) }.values.reduce(0, +) }
        let pets = max(0, AnimalShop.spent(Array(AnimalShop.owned()), AnimalShop.treats()) - AnimalShop.start().spentBefore) - AnimalShop.petAdjustment()
        let gains = l("game") + l("homework") + l("draw") + l("betwin") + l("rentback"), losses = l("betloss") + l("rent") + l("outfit") + l("sell")
        var out: [(title: String, stars: Int)] = [("공부", Extras.minutes), ("게임", l("game")), ("숙제", l("homework")), ("오늘의 뽑기", l("draw"))]
        out += [("가위바위보로 받은 별", l("betwin")), ("대여료 공제", l("rentback")), ("이전 놀이·환급", e.plus - gains)]
        out += [("캐릭터", -(looks["character"] ?? 0)), ("책상", -(looks["desk"] ?? 0)), ("교실", -(looks["classroom"] ?? 0)), ("펫·간식", -pets), ("친구 선물", -GiftBox.spent)]
        out += [("음료·향·교실 연출", -used("drink") - used("scent") - used("aura")), ("펫 소풍", -used("outing")), ("한턱·특급 응원", -used("cheer"))]
        out += [("필름·카드·게임 스킨·테라스", -Extras.map(Extras.get("passes")).values.reduce(0, +)), ("가위바위보에 건 별", -l("betloss")), ("의상 대여", -l("rent"))]
        out += [("되팔기 (구매가와의 차이)", -l("sell")), ("옷장 칸", -l("outfit")), ("이전 놀이·기타 차감", -(e.minus - losses))]
        return out
    }
    static func window() -> NSWindow {
        let rows = Self.rows().filter { $0.stars != 0 }
        let width: CGFloat = 392, content = 44 + 64 + 12 + CGFloat(rows.count) * 24, height = min(700, content + 72)
        let window = StarBookWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "별 통장 · 공부 친구"; window.isReleasedWhenClosed = false; window.delegate = window; window.dressPixel()
        let page = PixelPage(frame: NSRect(x: 0, y: 0, width: width, height: height)); window.contentView = page
        func place(_ text: String, _ at: NSRect, _ font: NSFont, _ color: NSColor, _ align: NSTextAlignment, in view: NSView) {
            let l = PixelTheme.label(text); l.attributedStringValue = PetText.starred(text, font: font, color: color); l.alignment = align; l.frame = at; view.addSubview(l)
        }
        place("현재 잔액  ★ \(PetText.grouped(AnimalShop.balance(Extras.minutes)))", NSRect(x: 0, y: 13, width: width, height: 22), PixelTheme.font(), PixelTheme.ink, .center, in: page)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 44, width: width, height: height - 44 - 72)); scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.drawsBackground = false
        let list = PixelPage(frame: NSRect(x: 0, y: 0, width: width, height: max(scroll.frame.height, content - 44))); scroll.documentView = list; page.addSubview(scroll)
        var y: CGFloat = 0
        for plus in [true, false] {
            let side = rows.filter { ($0.stars > 0) == plus }, color = Sprites.color(plus ? 0x2F6E4C : 0xB0463A), sign = plus ? "+" : "−"
            place(plus ? "들어온 별" : "나간 별", NSRect(x: 18, y: y + 9, width: 200, height: 20), PixelTheme.font(), PixelTheme.ink, .left, in: list)
            place("\(sign) ★ \(PetText.grouped(abs(side.reduce(0) { $0 + $1.stars })))", NSRect(x: 200, y: y + 9, width: width - 218, height: 20), PixelTheme.font(), color, .right, in: list); y += 32
            for row in side {
                place(row.title, NSRect(x: 18, y: y + 3, width: 250, height: 18), PixelTheme.smallFont(15), PixelTheme.ink, .left, in: list)
                place("\(sign) \(PetText.grouped(abs(row.stars)))", NSRect(x: 260, y: y + 3, width: width - 278, height: 18), PixelTheme.smallFont(15), color, .right, in: list); y += 24
            }
        }
        place("‘이전’은 항목을 나눠 적기 전의 거래를 합친 줄이에요.", NSRect(x: 0, y: height - 66, width: width, height: 18), PixelTheme.smallFont(15), Sprites.color(0x756859), .center, in: page)
        let close = ClosureButton("확인", kind: .primary) { NSApp.stopModal() }; close.keyEquivalent = "\r"
        close.frame = NSRect(x: 12, y: height - 42, width: width - 24, height: 32); page.addSubview(close)
        window.center(); return window
    }
}
private final class StarBookWindow: NSWindow, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    override func cancelOperation(_ sender: Any?) { NSApp.stopModal() }
}
