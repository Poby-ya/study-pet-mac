import AppKit

/// Things that last a while (a session, a day, an hour of study), each with its picture and the time it has left (Windows: StarShop.cs).
final class StarShopWindow: NSWindow, NSWindowDelegate {
    private static let heads = ["스페셜 음료  ·  이번 공부 동안", "책상 향  ·  24시간", "교실 연출  ·  공부한 시간으로 60분"]
    private static let lasts = ["이번 공부", "24시간", "60분"]
    private let balance = PixelTheme.label("")
    private var cells: [LookCell] = []
    private let studying: () -> Bool, used: (String) -> Void
    /// What to open once the shop has closed: 한턱 쏘기 ("treat", in the shop since 2.2, user 2026-12-15), or a tab of the two places that sell the rest.
    private(set) var next = ""

    init(studying: @escaping () -> Bool, used: @escaping (String) -> Void) {
        self.studying = studying; self.used = used
        let rect = NSRect(x: 0, y: 0, width: 424, height: 626)
        super.init(contentRect: rect, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "상점 · 공부 친구"; isReleasedWhenClosed = false; delegate = self; dressPixel()
        let page = PixelPage(frame: rect); contentView = page
        balance.alignment = .center; balance.frame = NSRect(x: 0, y: 10, width: rect.width, height: 22); page.addSubview(balance)
        // The wide buttons stand on the same edges as the cards.
        func leave(_ text: String, _ next: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat) {
            let button = ClosureButton(text) { [weak self] in self?.next = next; NSApp.stopModal() }
            button.frame = NSRect(x: x, y: y, width: width, height: 40); page.addSubview(button)
        }
        for (i, to) in [("캐릭터", "character"), ("책상", "desk"), ("교실", "classroom"), ("펫 용품", "dress"), ("펫 간식", "food")].enumerated() { leave(to.0, to.1, 11 + CGFloat(i) * 81, 38, 76) }
        for i in Extras.effects.indices {
            let top = 80 + CGFloat(i / 3) * 154
            if i % 3 == 0 {
                let head = PixelTheme.label(Self.heads[i / 3]); head.setFrameOrigin(NSPoint(x: 14, y: top + 10)); page.addSubview(head)
            }
            let cell = LookCell(frame: NSRect(x: 11 + CGFloat(i % 3) * 135, y: top + 32, width: 130, height: 114))
            cell.wide = true; cell.caption = Extras.effects[i]; cell.make = { Self.picture(i) }
            cell.run = { [weak self] in self?.use(i) }
            page.addSubview(cell); cells.append(cell)
        }
        let head = PixelTheme.label("한턱 쏘기  ·  공부하는 방 친구 모두에게"); head.setFrameOrigin(NSPoint(x: 14, y: 552)); page.addSubview(head)
        leave("간식 한턱 쏘기  ·  한 사람에 \(AnimalShop.star)10", "treat", 11, 576, 400)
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
        balance.attributedStringValue = PetText.starred("내 별  ★ \(PetText.grouped(AnimalShop.balance(Extras.minutes)))", font: PixelTheme.font(), color: PixelTheme.ink, align: .center)
        for (n, cell) in cells.enumerated() {
            let kind = Extras.kind(n)
            cell.worn = Extras.active(kind) == n % 3 + 1
            cell.note = cell.worn ? "✓ " + Extras.left(kind) : (Self.gift(n) ? "받은 선물" : "★\(Extras.cost(n))") + " · " + Self.lasts[n / 3]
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
        guard PixelAlert.ask("상점", words, ["사용", "취소"]) == 0 else { return }
        do { if try Extras.use(n) { used(Extras.effects[n] + " 준비 완료!") } else { PixelAlert.tell("별이 부족해요.") } }
        catch { PixelAlert.tell("저장하지 못했어요.\n" + error.localizedDescription) }
        fill()
    }
    static func picture(_ n: Int, _ size: NSSize = LookCell.widePicture) -> NSImage {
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

/// Where the stars came from and went, line by line; the lines add up to the balance. What happened before v2.0 was
/// not kept apart, so it is one line each way (Windows: StarBookWindow).
enum StarBook {
    static func rows() -> [(title: String, stars: Int)] {
        let e = AnimalShop.extra(), l = Extras.logged
        var looks: [String: Int] = [:]
        for (key, paid) in LookShop.costs() { looks[LookShop.group(key), default: 0] += paid }
        let spent = Extras.map(Extras.get("expenses"))
        func used(_ kind: String) -> Int { spent.filter { $0.key.hasSuffix("-" + kind) }.values.reduce(0, +) }
        let pets = max(0, AnimalShop.spent(Array(AnimalShop.owned()), AnimalShop.treats()) - AnimalShop.start().spentBefore) - AnimalShop.petAdjustment()
        let gains = l("game") + l("homework") + l("draw") + l("betwin") + l("rentback"), losses = l("betloss") + l("betstake") + l("betcard") + l("rent") + l("outfit") + l("sell")
        var out: [(title: String, stars: Int)] = [("공부", Extras.minutes), ("게임", l("game")), ("숙제", l("homework")), ("오늘의 뽑기", l("draw"))]
        out += [("가위바위보로 받은 별", l("betwin")), ("대여료 공제", l("rentback")), ("이전 놀이·환급", e.plus - gains)]
        out += [("캐릭터", -(looks["character"] ?? 0)), ("책상", -(looks["desk"] ?? 0)), ("교실", -(looks["classroom"] ?? 0)), ("펫·간식", -pets), ("친구 선물", -GiftBox.spent)]
        let temporary = ["drink":"특별 음료 · 이번 공부","scent":"책상 분위기 · 24시간","aura":"교실 연출 · 공부 60분","outing":"펫 소풍","cheer":"한턱·특급 응원"]
        var rest = spent.values.reduce(0,+)
        for key in temporary.keys.sorted() {
            let amount = used(key)
            out.append((temporary[key]!, -amount))
            rest -= amount
        }
        out.append(("기타 일회 이용",-rest))
        let passes = Extras.map(Extras.get("passes"))
        rest = passes.values.reduce(0,+)
        for (prefix,title) in [("film","필름"),("receipt","기록 카드"),("run","점프 스킨"),("map","펫 택배 특별판"),("terrace","펫 방 테라스")] {
            let value = passes.filter { $0.key.hasPrefix(prefix) }.values.reduce(0,+)
            out.append((title+" · 영구",-value))
            rest -= value
        }
        out += [("기타 영구 소장",-rest),("가위바위보에 건 별",-l("betstake")),("가위바위보 카드값",-l("betcard"))]
        out += [("이전 판돈·카드값",-l("betloss")),("의상 대여",-l("rent"))]
        out += [("되팔기 (구매가와의 차이)", -l("sell")), ("옷장 칸", -l("outfit")), ("이전 놀이·기타 차감", -(e.minus - losses))]
        return out
    }
    static func recentNet(_ today: Date) -> Int {
        let format = DateFormatter()
        format.locale = Locale(identifier:"en_US_POSIX")
        format.dateFormat = "yyyyMMdd"
        let keys = Set((0..<7).compactMap { Calendar.current.date(byAdding:.day,value:-$0,to:today) }.map { format.string(from:$0) })
        var net = 0
        for row in Settings.get("animalBets").split(separator:"|") {
            let fields = row.split(separator:":")
            if fields.count == 5, keys.contains(String(fields[0])), let paid = Int(fields[2]), let cost = Int(fields[3]) { net += paid - cost }
        }
        return net
    }
    static func window() -> NSWindow {
        let rows = Self.rows().filter { $0.stars != 0 }
        let width: CGFloat = 392, content = 44 + 64 + 12 + 56 + CGFloat(rows.count) * 24, old = rows.contains { $0.title.hasPrefix("이전") }, foot: CGFloat = old ? 72 : 50, height = min(700, content + foot)
        let window = StarBookWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "별 통장 · 공부 친구"; window.isReleasedWhenClosed = false; window.delegate = window; window.dressPixel()
        let page = PixelPage(frame: NSRect(x: 0, y: 0, width: width, height: height)); window.contentView = page
        func place(_ text: String, _ at: NSRect, _ font: NSFont, _ color: NSColor, _ align: NSTextAlignment, in view: NSView) {
            let l = PixelTheme.label(text); l.attributedStringValue = PetText.starred(text, font: font, color: color, align: align); l.frame = at; view.addSubview(l)
        }
        place("현재 잔액  ★ \(PetText.grouped(AnimalShop.balance(Extras.minutes)))", NSRect(x: 0, y: 13, width: width, height: 22), PixelTheme.font(), PixelTheme.ink, .center, in: page)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 44, width: width, height: height - 44 - foot)); scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.drawsBackground = false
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
        // A week of its own, not part of the totals above.
        let net = recentNet(Date()), netSign = net == 0 ? "" : net > 0 ? "+ " : "− "
        place("가위바위보 최근 7일", NSRect(x:18,y:y+9,width:200,height:20), PixelTheme.font(),PixelTheme.ink,.left,in:list)
        place("\(netSign)★ \(PetText.grouped(abs(net)))", NSRect(x:200,y:y+9,width:width-218,height:20),PixelTheme.font(),Sprites.color(net < 0 ? 0xB0463A : 0x2F6E4C),.right,in:list)
        place("딴 별에서 잃은 별을 뺀 값 · 오늘 포함 7일 · 이 기기",NSRect(x:18,y:y+35,width:width-36,height:18),PixelTheme.smallFont(15),PixelTheme.ink,.left,in:list)
        if old { place("‘이전’은 항목을 나눠 적기 전의 거래를 합친 줄이에요.", NSRect(x: 0, y: height - 66, width: width, height: 18), PixelTheme.smallFont(15), Sprites.color(0x756859), .center, in: page) }
        let close = ClosureButton("확인", kind: .primary) { NSApp.stopModal() }; close.keyEquivalent = "\r"
        close.frame = NSRect(x: 12, y: height - 42, width: width - 24, height: 32); page.addSubview(close)
        window.center(); return window
    }
}
private final class StarBookWindow: NSWindow, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.stopModal(); return true }
    override func cancelOperation(_ sender: Any?) { NSApp.stopModal() }
}
