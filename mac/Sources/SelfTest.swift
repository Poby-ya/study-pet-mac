import AppKit
import Carbon.HIToolbox

/// `StudyPet --selftest <folder> [invite]`: checks the record keeping, the room logic and
/// the sprite grids, and writes selftest.txt (PASS or the failures) plus pictures of the
/// art, the pet window, the planner and the stats window into the folder, like
/// SelfTest.cs. With an invite (the local test server's) it also takes a friend through
/// asking to join, being let in, poking the owner and leaving, playing the owner (whose
/// side lives in the Windows app) with plain requests, and saves the room as the Mac app
/// wrote it to room.json, for reading back with the Windows app's code.
enum SelfTest {
    private static var failures: [String] = []

    private static func check(_ ok: Bool, _ what: String) {
        if !ok { failures.append(what) }
    }
    /// 교실 배치 (2026-12-07): the seat rules as Windows' ClassroomSelfTest checks them, and pictures of 5×1 and 3×2.
    private static func classroom(_ out: URL) {
        let trayActions = [NSMenuItem(title: "부르기…", action: NSSelectorFromString("callMember:"), keyEquivalent: ""),
                           NSMenuItem(title: "쪽지 남기기…", action: NSSelectorFromString("leaveNote:"), keyEquivalent: ""),
                           NSMenuItem(title: "3분 채팅 신청", action: NSSelectorFromString("inviteChat:"), keyEquivalent: "")]
        let cheer = NSMenuItem(title:"응원하기",action:nil,keyEquivalent:"")
        check(AppController.deskFriendActions([cheer]+trayActions).map(\.title) == ["3분 채팅 신청","응원하기"],"desk: chat precedes study actions")
        check(AppController.deskFriendActions(trayActions).map(\.title) == ["3분 채팅 신청"] &&
              AppController.deskFriendActions(Array(trayActions.prefix(2))).isEmpty && trayActions.count == 3,
              "friend desk: hover messages stay off the right-click menu, menu bar actions remain")
        check(Classroom.parse("", left: "a", right: "b") == ("3x1", ["a", "@", "b"]), "classroom: without one, the old pair sits beside me")
        check(Classroom.parse("5x1|a,b,@,c,", left: "b", right: "c") == ("5x1", ["a", "b", "@", "c", ""]), "classroom: a saved 5×1 reads back")
        check(Classroom.parse("5x1|a,,@,c,", left: "b", right: "c").cells == ["a", "b", "@", "c", ""], "classroom: an older linked device's left seat takes the desk beside me")
        check(Classroom.parse("3x2|a,a,,,@,", left: "", right: "").cells == ["a", "", "", "", "@", ""], "classroom: nobody sits twice")
        check(Classroom.parse("3x2|a,b", left: "", right: "").cells == ["a", "b", "", "", "@", ""], "classroom: I'm always somewhere, front middle by default")
        check(Classroom.parse("3x2|@,a,,,b,", left: "", right: "a").cells == ["@", "a", "", "", "b", ""], "classroom: I may sit in the back row")
        let row2 = ["a", "b", "", "c", "@", ""]
        check(Classroom.place(row2, 1, "@") == ["a", "@", "", "c", "b", ""] && Classroom.place(row2, 4, "a") == ["@", "b", "", "c", "a", ""] && Classroom.place(row2, 2, "@") == ["a", "b", "@", "c", "", ""],
              "classroom: in 3×2 I may move to either row")
        check(Classroom.place(["a", "@", "b"], 0, "@") == ["@", "a", "b"] && Classroom.place(["a", "@", "b"], 0, "x") == ["x", "@", "b"]
              && Classroom.place(["a", "@", "b"], 1, "x") == ["a", "@", "b"] && Classroom.place(["a", "@", "b"], 2, "") == ["a", "@", ""], "classroom: placing swaps, and my desk is never taken")
        check(Classroom.nearest("3x2", ["", "", "", "a", "@", ""]) == 5 && Classroom.nearest("3x1", ["a", "@", "b"]) == -1, "classroom: the nearest free desk is in my row first")
        check(Classroom.switchLayout("5x1", ["a", "b", "@", "c", "d"], to: "3x1") == ["b", "@", "c"] && Classroom.switchLayout("3x1", ["a", "@", "b"], to: "3x2") == ["", "", "", "a", "@", "b"]
              && Classroom.switchLayout("3x2", ["a", "b", "c", "d", "@", "e"], to: "5x1") == ["b", "d", "@", "e", "a"], "classroom: another layout keeps my neighbours beside me")
        check(Classroom.neighbours("5x1", ["a", "", "@", "", "d"]) == ("a", "d") && Classroom.neighbours("3x2", ["a", "b", "c", "", "@", ""]) == ("", ""), "classroom: the old keys get my row's nearest friends")

        let me = Member(id: "self", name: "지우"), a = Member(id: "a", name: "가"), b = Member(id: "b", name: "나")
        let classmates = (1...28).map { Member(id: "friend\($0)", name: String(format: "친구 %02d", $0)) }
        var pickedSeats: [String] = []
        let seats = AppController.buildSeatChoices("b", myId: me.id, members: [me, a, b] + classmates,
            byRoom: [("교과 21", [b, me, a]), ("빈 방", [me]), ("HCS 공부소모임", classmates)]) { pickedSeats.append($0) }
        let entries = seats.items.filter { !$0.isSeparatorItem }
        check(seats is SeatChoiceMenu && entries.count == classmates.count + 6 &&
              entries.prefix(5).map(\.title) == ["교과 21", "가 (자리 비움)", "나 (자리 비움)", "HCS 공부소모임", "친구 01 (자리 비움)"] &&
              entries.allSatisfy { $0.submenu == nil } && entries.filter { $0.state == .on }.map(\.title) == ["나 (자리 비움)"] &&
              entries.filter { !$0.isEnabled }.map(\.title) == ["교과 21", "HCS 공부소모임"],
              "seat menu: one list with room headings and the current friend checked")
        for entry in entries.suffix(3) { seats.performActionForItem(at: seats.index(of: entry)) }
        check(pickedSeats == ["friend28", Classroom.me, ""], "seat menu: last friend, my seat, and clear keep their actions")

        let friends = [("민지", "g213402", true), ("준혁", "b120310", false), ("서연", "g302114", true), ("도윤", "b231022", false), ("하린", "g120231", true)]
        let texts = ["수학\n32분째 공부 중", "국어 · 5분\n잠깐 쉬는 중", "영어\n1시간째 공부 중", "자리 비움", "과학\n12분째 공부 중"]
        let pet = PetWindow()
        pet.myName = { "지우" }
        pet.bubbleText = { "영어\n23분째 공부 중" }
        pet.clock = { Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 14, minute: 10))! }
        pet.board = { ("공부 중 4 · 쉬는 중 1", ["민지 · 수학 · 32분", "서연 · 영어 · 1시간", "하린 · 과학 · 12분", "준혁 · 국어 · 5분"]) }
        func seat(_ columns: Int, _ rows: Int, _ who: [Int]) { // who[cell]: a friend's index, -1 empty, 9 me
            pet.arrangement = { (columns, rows, who.firstIndex(of: 9) ?? 0) }
            pet.cells = (0..<PetWindow.maxCells).map { cell -> () -> PetWindow.Seat? in
                {
                    guard cell < who.count, who[cell] >= 0, who[cell] < 9 else { return nil }
                    let f = who[cell]
                    var seat = PetWindow.Seat(name: friends[f].0, look: Look.parse(friends[f].1, girl: friends[f].2), here: f != 3, dozing: f == 1, text: texts[f])
                    seat.id = "f\(f)"
                    return seat
                }
            }
        }
        seat(3, 1, [0, 9, 1])
        pet.preview(.studying, frame: 0)
        let oneRow = pet.canvasSize.height
        seat(5, 1, [0, 1, 9, 2, 4])
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "classroom-5x1.png")
        check(pet.canvasSize.height == oneRow && pet.frame.width <= (NSScreen.main?.visibleFrame.width ?? 10000) + 1, "classroom: 5×1 is one row and fits the screen")
        do { // the second frame on copies the bubbles and nameplates instead of painting them again (Windows: "a copied frame")
            func frame() -> NSBitmapImageRep { pet.preview(.studying, frame: 4000); return render(pet.canvasSize) { pet.paint() } }
            let first = frame(), second = frame(), third = frame()
            var worst = 0
            let a = first.bitmapData!, b = third.bitmapData!, c = second.bitmapData!
            for i in 0..<first.bytesPerRow * first.pixelsHigh { worst = max(worst, abs(Int(a[i]) - Int(b[i])), abs(Int(a[i]) - Int(c[i]))) }
            check(worst <= 6, "classroom: a copied frame looks like a painted one (off by \(worst))")
            if worst > 6 { save(first, out, "copied-1.png"); save(third, out, "copied-3.png") }
        }
        seat(3, 2, [0, 1, 2, 3, 9, 4])
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "classroom-3x2.png")
        check(pet.canvasSize.height > oneRow && pet.frame.height <= (NSScreen.main?.visibleFrame.height ?? 10000) + 1, "classroom: 3×2 is taller and fits the screen")
        pet.newsText = { "민지 · 수학\n공부 시작!" }
        pet.preview(.studying, frame: 20)
        save(render(pet.canvasSize) { pet.paint() }, out, "classroom-3x2-news.png")
        pet.newsText = { "" }
        pet.preview(.studying, frame: 30, visitTick: 12, friend: Look.parse("g302114", girl: true), friendText: "서연 : 파이팅 !", incomingDirection: 2)
        save(render(pet.canvasSize) { pet.paint() }, out, "classroom-3x2-visit.png")
        seat(3, 2, [0, 9, 1, 2, 3, 4]) // me in the back row (2026-12-07 user decision: free seating)
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "classroom-3x2-back.png")
        let names = ["f0": "민지\n공부 중", "f1": "준혁\n쉬는 중", "f3": "도윤\n자리 비움"]
        let window = ClassroomWindow.preview("3x2|f0,f1,,f3,@,", names: names)
        if let content = window.contentView { content.layoutSubtreeIfNeeded(); save(capture(content), out, "classroom-window-3x2.png") }
    }
    /// The 3×1 classroom's desks as the older tests name them: -1 left, 1 right, 0 from outside.
    private static func cell(_ side: Int) -> Int { side < 0 ? 0 : side > 0 ? 2 : -1 }


    private static func checkCustomization(_ out: URL) {
        let basic=Look(girl:true,2,1,1,2,4,0).withExtras("00000000"),legacy=Customization.legacy(Look(girl:true,2,1,1,2,4,0).withExtras("00000000"))
        let entries=Customization.categories.flatMap { s in s.art.map { (s,$0) } }
        check(entries.count==620,"customization: exactly 620 wardrobe and room designs")
        let folding = legacy.copy()
        folding.slots["desk"]!.value = 7
        folding.slots["theme"]!.value = 11
        let restored = Customization.parse(folding.json, basic)
        check(restored.value("desk") == 0 && restored.value("theme") == 11 && LookShop.spent("desk7,desk8,theme11") == 1200,
              "design: a retired folding desk returns its stars and leaves the classroom unchanged")
        let calendar=Calendar(identifier:.gregorian),date=calendar.date(from:DateComponents(year:2026,month:11,day:5,hour:20,minute:10))!
        var fixtures: [[String:Any]]=[]
        func flatten(_ layers: [Sprites.Layer]) -> [String] {var rows=Array(repeating:Array(repeating:Character("."),count:64),count:64);for l in layers {for (y,line) in l.grid.enumerated(){for (x,c) in line.enumerated() where c != "." {let xx=x+l.x,yy=y+l.y;if xx>=0 && xx<64 && yy>=0 && yy<64 {rows[yy][xx]=c}}}};return rows.map{String($0)}}
        let classroom = PetWindow(); classroom.clock = { date }
        let image=render(NSSize(width:1100,height:CGFloat((entries.count+4)/5*240))) {
            Sprites.color(0xF6EEDF).setFill();NSRect(x:0,y:0,width:1100,height:CGFloat((entries.count+4)/5*240)).fill()
            for (i,entry) in entries.enumerated() {let s=entry.0,art=entry.1,c=legacy.copy();c.slots[s.key]!.enabled=true;c.slots[s.key]!.value=art["id"] as! Int;let look=c.legacyLook(basic),grid=art["grid"] as! [String];check(grid.allSatisfy{$0.count==grid[0].count && $0.allSatisfy{Sprites.isKnownColor($0)}},"customization: rectangular known pixels "+s.key)
                let x=CGFloat(i%5*220),y=CGFloat(i/5*240)
                if s.group == "classroom" {classroom.drawClassroomPreview(look, in: NSRect(x:x+20,y:y+4,width:175,height:120))}else{Sprites.draw(.writeA,look,left:x+10,top:y+10,scale:4,decor:Sprites.Decor(drink:.mug,seed:7,lit:true,clock:date))}
                (art["title"] as! String).draw(in:NSRect(x:x+8,y:y+196,width:208,height:42),withAttributes:[.font:NSFont.systemFont(ofSize:12),.foregroundColor:NSColor.black])
                for (name,pose) in [("WriteA",Sprites.Pose.writeA),("DozeA",.dozeA),("WaveA",.waveA),("Empty",.empty)] {for laptop in [false,true] {let n=fixtures.count,d=Sprites.Decor(laptop:laptop,seed:7,away:pose == .empty,clock:date,tick:n,feeling:n%13,face:n%4,flare:n%4==1);fixtures.append(["style":look.code,"extras":look.extra,"customization":c.data(),"pose":name,"decor":["drink":0,"laptop":laptop,"seed":7,"lit":false,"away":pose == .empty,"clock":"2026-11-05T20:10:00","tick":n,"feeling":n%13,"face":n%4,"flare":n%4==1],"pixels":flatten(Sprites.compose(pose,look,decor:d))])}}
            }
        }
        for i in 0..<48 {
            let c=legacy.copy()
            for (index,s) in Customization.categories.enumerated() {
                let valid = Array(s.values.dropFirst(s.optional && s.key != "lamp" ? 1 : 0))
                c.slots[s.key]!.enabled = true
                c.slots[s.key]!.value = valid[(i*7 + index*3) % valid.count]
            }
            let look=c.legacyLook(Look(girl:i%2==0,2,1,1,2,i%2==0 ? 4 : 0,0).withExtras("00000007"))
            for (name,pose) in [("WriteA",Sprites.Pose.writeA),("DozeA",.dozeA),("WaveA",.waveA),("Empty",.empty)] {for laptop in [false,true] {
                let n=fixtures.count,d=Sprites.Decor(laptop:laptop,seed:7,away:pose == .empty,clock:date,tick:n,feeling:n%13,face:n%4,flare:n%4==1)
                fixtures.append(["style":look.code,"extras":look.extra,"customization":c.data(),"pose":name,"decor":["drink":0,"laptop":laptop,"seed":7,"lit":false,"away":pose == .empty,"clock":"2026-11-05T20:10:00","tick":n,"feeling":n%13,"face":n%4,"flare":n%4==1],"pixels":flatten(Sprites.compose(pose,look,decor:d)),"visitor":flatten(Sprites.visitor(look,.walk,alt:true))])
            }}
        }
        save(image,out,"customization.png")
        check(!Customization.categories.contains { $0.key.lowercased().contains("sticker") },"customization: stickers are gone")
        let shared=legacy.data(shared:true)["slots"] as! [String:Any];check(shared["floor"] == nil && (shared["hat"] as! [String:Any])["locked"] == nil,"customization: shared state excludes classroom and locks")
        let dressed=legacy.copy();dressed.slots["outer"]=Customization.Choice(enabled:true,value:1);let sent=dressed.data(shared:true)["slots"] as! [String:Any]
        check(["outer","charm"].allSatisfy { shared[$0] == nil } && sent["outer"] != nil && sent["charm"] == nil,"customization: an outer layer and a charm are sent only while worn")
        // The study effect: about as much of it on each side of the head's middle (x 16 of the sitter), and still in focus mode.
        for v in Customization.categories.first(where: { $0.key == "aura" })!.values.dropFirst() {
            let c = Customization.legacy(basic); c.slots["aura"] = Customization.Choice(enabled: true, value: v); let look = c.legacyLook(basic)
            let art = c.worn("aura")!, x0 = art["x"] as! Int
            let columns = Customization.grid(art).flatMap { row in row.enumerated().filter { $0.element != "." }.map { $0.offset + x0 } }
            check(abs(columns.filter { $0 < 16 }.count * 2 - columns.count) <= 20, "study effect \(v): balanced around the head")
            func at(_ tick: Int, _ still: Bool) -> [String] {
                Sprites.compose(.writeA, look, decor: Sprites.Decor(seed: 7, clock: date, still: still, tick: tick)).map { "\($0.x),\($0.y),\($0.grid.joined())" }
            }
            check((1..<24).contains { at($0, false) != at(0, false) } && at(0, true) == at(4, true), "study effect \(v): moves while studying, holds still in focus mode")
        }
        check(Sprites.compose(.empty,basic).first!.grid[0].count==Sprites.width,"desk: visible art matches layout width")
        check(Departure.bag(0) == (50, 28) && Departure.bag(7) == (36, 17) && Departure.bag(12) == (50, 28) && Departure.signLift(16)==0,"packing: the bag goes back on its hook and the sign ends at its resting position")
        for t in stride(from:0.0,to:16.0,by:0.02) {let a=Departure.hand(t),b=Departure.hand(t+0.02);check(abs(a.0-b.0)<1 && abs(a.1-b.1)<1,"packing: upright head and continuous hand path")}
        do {try JSONSerialization.data(withJSONObject:fixtures).write(to:out.appendingPathComponent("customization-fixtures.json"))}catch{check(false,"customization fixture export failed")}
    }

    private static func checkRevision(_ out: URL) {
        let legacyLook = Look.parse("g001040", girl: false).withExtras("0020030")
        check(legacyLook.additions == 7 && legacyLook.withAdditions(0).additions == 0, "appearance: legacy defaults and all-off flags")
        func signature(_ look: Look) -> String {
            Sprites.compose(.writeA, look, decor: Sprites.Decor(drink: .beer, seed: 7)).map { "\($0.x),\($0.y):" + $0.grid.joined(separator: "/") }.joined(separator: "|")
        }
        check(signature(legacyLook) == signature(legacyLook.withAdditions(7)), "appearance: explicit legacy mask preserves existing pixels")
        check(signature(legacyLook) != signature(legacyLook.withAdditions(0)), "appearance: unchecked additions change rendered pixels")
        for mask in 0..<8 {
            check(Sprites.grids(legacyLook.withAdditions(mask)).allSatisfy { $0.allSatisfy { $0.allSatisfy(Sprites.isKnownColor) } }, "appearance: optional combinations use known pixel colours")
        }
        let displayKeys = ["largeText", "boardTextSize", "bubbleTextSize", "nameTextSize"]
        let displayBefore = displayKeys.map { ($0, Settings.get($0)) }
        do {
            try Settings.setMany(("largeText", "1"), ("boardTextSize", "200"), ("bubbleTextSize", "150"), ("nameTextSize", "75"))
            check(DisplayPreferences.percent("boardTextSize") == 200 && DisplayPreferences.percent("bubbleTextSize") == 150 && DisplayPreferences.percent("nameTextSize") == 75, "sizes: board, bubble and nickname stay independent")
            try Settings.set("nameTextSize", "")
            check(DisplayPreferences.percent("nameTextSize") == 125 && DisplayPreferences.percent("boardTextSize") == 200, "sizes: legacy fallback respects explicit sizes")
        } catch { check(false, "sizes: settings test could not save") }
        for (key, value) in displayBefore { try? Settings.set(key, value) }
        let interactions = FriendInteractions()
        var friend = Member(id: "friend", state: "off", version: "0.5.0", updated: 1000)
        interactions.observe([friend]); friend.state = "studying"; interactions.observe([friend])
        check(interactions.message(friend, here: true, current: "0.5.1") == FriendInteractions.updateNotice, "friend: newer app offers update before greeting")
        friend.version = "0.5.1"; check(interactions.message(friend, here: true, current: "0.5.1") == "드디어 왔구나 !", "friend: return greeting")
        friend.state = "paused"; interactions.observe([friend]); friend.state = "studying"; interactions.observe([friend])
        check(interactions.message(friend, here: true, current: "0.5.1") == "드디어 깼구나 !", "friend: rest greeting")
        var last = ""
        for _ in 0..<100 { let message = interactions.message(friend, here: true, current: "0.5.1"); check(message != last && message.count <= 20, "friend: no repeated cheer, legacy length"); last = message }
        let calls = (0..<100).map { _ in interactions.message(friend, here: false, current: "0.5.1") }
        check(calls.allSatisfy(FriendInteractions.calls.contains) && zip(calls, calls.dropFirst()).allSatisfy { $0 != $1 } && Set(calls).count > 5
              && FriendInteractions.calls == ["같이 공부하자 !", "나랑 같이 공부할래 ?", "쉬엄쉬엄 같이 공부하자 !", "오늘 하루도 같이 공부하자 !", "어디 있어 ? 같이 공부하자 !", "여기 있나~ 같이 공부하자 !", "똑똑 ! 같이 공부할 사람 ~", "그만 놀고 같이 공부하자 !", "노는 거 다 보여 ! 같이 공부하자", "얼른 와 ! 같이 공부하자 !", "놀 만큼 놀았잖아 ! 같이 공부하자", "쉬는 시간 끝 ! 같이 공부하자 !", "딱 30분만 같이 공부하자 !", "자리 맡아 놨어 ! 같이 공부하자"]
              && FriendInteractions.calls.allSatisfy { $0.count <= 20 && $0.contains("같이 공부") && !FriendInteractions.thankable($0) && FriendInteractions.wakeLevel($0) == 0 && FriendInteractions.touch($0) == 0 && !FriendInteractions.noFlames($0) && FriendInteractions.retort($0, couple: false).isEmpty },
              "friend: calls to someone not studying vary, never twice in a row, the same list as Windows, and every version reads them as an invitation")
        let sweet = FriendInteractions(); var gumi = Member(id: "g", name: "능이", subject: "", state: "studying", minutes: 0, updated: 1); gumi.version = "0.5.1"
        let said = (0..<200).map { _ in sweet.message(gumi, here: true, current: "0.5.1", me: "포비") }
        check(said.allSatisfy(FriendInteractions.noFlames) && said.allSatisfy { $0.count <= 20 } && said.contains { FriendInteractions.touch($0) == 2 } && said.contains(where: FriendInteractions.isPat) && said.contains(where: FriendInteractions.isTreat) && FriendInteractions.touch("능이 : 머리 쓰담쓰담") == 1 && FriendInteractions.treatDrink("능이 : 커피 사 왔어 !") == .icedCoffee, "couple: 능이 and 포비 get their own interactions, within the message limit")
        check(FriendInteractions.retort("파이팅 !", couple: false) == "너도 얼른 내 옆에 앉아 !" && FriendInteractions.retort("일어나 !", couple: false).isEmpty && FriendInteractions.retort("같이 공부하자 !", couple: false).isEmpty && FriendInteractions.retort(FriendInteractions.updateNotice, couple: false).isEmpty && FriendInteractions.retort("커피 사 왔어 !", couple: false).hasPrefix("고마워"), "retort: a cheer from someone not studying gets an answer, the same one on both platforms")
        let plain = FriendInteractions(); let others = (0..<200).map { _ in plain.message(gumi, here: true, current: "0.5.1", me: "민지") }
        check(!others.contains(where: FriendInteractions.isLove) && others.contains(where: FriendInteractions.isTreat) && others.allSatisfy { $0.count <= 20 }, "couple: others get no love lines, but anyone can bring a drink")
        friend.version = ""; check(interactions.message(friend, here: true, current: "0.5.1") == FriendInteractions.updateNotice, "friend: unknown legacy version receives notice")
        let plainLook = Look(girl: false, 0, 0, 0, 0, 0, 0)
        let onLaptop = Sprites.compose(.writeA, plainLook, decor: Sprites.Decor(drink: .mug, laptop: true))
        check(onLaptop.firstIndex { $0.grid == Sprites.art("LaptopOpen") }! > onLaptop.firstIndex { $0.grid == Sprites.art("Desk") }! + 1, "laptop: the lid is drawn over the hands on its keyboard")
        let sip = Sprites.compose(.teaSip, plainLook, decor: Sprites.Decor(drink: .mug)).filter { $0.grid == Sprites.art("Drink2") }
        check(sip.count == 1 && sip[0].y == 14, "tea: the raised cup covers the mouth, and the desk no longer holds a second one")
        func places(_ layers: [Sprites.Layer]) -> [String] { layers.map { "\($0.x),\($0.y)" } }
        let halfway = places(Sprites.compose(.stretchUp, plainLook, from: .restHands, blend: 0.5))
        check(halfway != places(Sprites.compose(.stretchUp, plainLook)) && halfway != places(Sprites.compose(.restHands, plainLook)), "motion: halfway between two poses is neither of them")
        let blend = PoseBlend()
        _ = blend.track(.restHands, 0)
        let blendStart = blend.track(.stretchUp, 10), blendMid = blend.track(.stretchUp, 10 + Sprites.blendTicks(.stretchUp) / 2), blendEnd = blend.track(.stretchUp, 30)
        check(blendStart.from == .restHands && blendStart.blend == 0 && blendMid.blend > 0 && blendMid.blend < 1 && blendEnd.blend == 1, "motion: a new pose eases in from the old one")
        check(Set(Sprites.Pose.allCases.filter { $0 != .empty }.map { $0.rawValue }) == Sprites.rigNames, "poses: the code and the shared data name the same poses")
        save(render(NSSize(width: 480, height: Sprites.windowScenes * 102)) {
            for scene in 0..<Sprites.windowScenes { for season in 0..<4 {
                let grid = Sprites.windowGrid(40,34,sky: 2,season: season,scene: scene)
                check(grid.count == 34 && grid.allSatisfy { $0.count == 40 }, "window: valid variant")
                for sky in 0..<4 { for (w, h) in [(40, 34), (98, 55), (68, 55), (180, 100)] {
                    let any = Sprites.windowGrid(w, h, sky: sky, season: season, scene: scene, drift: 7)
                    check(any.count == h && any.allSatisfy { $0.count == w && $0.allSatisfy { Sprites.isWindowColor($0, sky: sky, season: season) } }, "window: every view, sky and size paints in known colours")
                } }
                if scene > 0 { check(grid != Sprites.windowGrid(40,34,sky: 2,season: season), "window: different scene") }
                Sprites.drawWindow(40,34,sky: 2,season: season,left: CGFloat(season*120),top: CGFloat(scene*102),scale: 3,scene: scene)
            } }
        }, out, "window-variants.png")
        // Weather and passers-by, compared pixel for pixel with the Windows sheet.
        save(render(NSSize(width: 4 * 196, height: 2 * 110)) {
            let cases: [(Int, Int, Int, Int, Double, Double)] = [(2, 0, 1, 0, 0, 3.3), (0, 3, 0, 0, 0, 0), (0, 1, 3, 0, 0, 5.1), (2, 2, 0, 1, 0.45, 1), (2, 0, 0, 2, 0.5, 2), (3, 2, 0, 3, 0.4, 1), (2, 1, 1, 4, 0.3, 4), (0, 2, 0, 5, 0.5, 1)]
            for (i, c) in cases.enumerated() {
                Sprites.drawWindow(98, 55, sky: c.0, season: c.1, left: CGFloat(i % 4 * 196), top: CGFloat(i / 4 * 110), scale: 2, frame: i % 4)
                Sprites.drawWeather(98, 55, weather: c.2, kind: c.3, phase: c.4, t: c.5, left: CGFloat(i % 4 * 196), top: CGFloat(i / 4 * 110), scale: 2, frame: i % 4)
            }
        }, out, "weather.png")
        // A friend who called peeks over the screen's edge: fists up, head up, looking left and right, waving, holding, ducking, gone.
        let peekLine = "민지 : 같이 공부하자 !", peekSize = PeekWindow.measure(peekLine), peekTimes: [Double] = [0, 0.2, 0.6, 1.2, 2.2, 3.2, 4.4, 6.5, PeekWindow.duration - 0.5, PeekWindow.duration - 0.1, PeekWindow.duration]
        save(render(NSSize(width: peekSize.width * CGFloat(peekTimes.count), height: peekSize.height)) {
            for (i, t) in peekTimes.enumerated() {
                NSGraphicsContext.saveGraphicsState()
                let shift = NSAffineTransform()
                shift.translateX(by: peekSize.width * CGFloat(i), yBy: 0)
                shift.concat()
                PeekWindow.paint(Look.parse("g213402", girl: true), peekLine, t: t, size: peekSize)
                NSGraphicsContext.restoreGraphicsState()
            }
        }, out, "peek.png")
        // A friend who started studying while I'm idle: a click starts me too. And the menu bar face with friends studying.
        let startedLine = Room.startedText(["민지"]), startedSize = PeekWindow.measure(startedLine)
        save(render(startedSize) { PeekWindow.paint(Look.parse("g213402", girl: true), startedLine, t: 6.5, size: startedSize) }, out, "peek-started.png")
        save(render(NSSize(width: 120, height: 40)) {
            for (i, (dot, count)) in [(false, 0), (false, 3), (true, 12)].enumerated() { Sprites.face(Look.parse("b120310", girl: false), dot: dot, studying: count).draw(in: NSRect(x: CGFloat(i) * 40 + 2, y: 2, width: 36, height: 36)) }
        }, out, "tray-badge.png")
        save(render(NSSize(width: 624,height: 630)) {
            for drink in 1...5 { for f in 0..<4 { Sprites.draw([Sprites.Pose.teaReach,.teaHold,.teaLift,.teaSip][f], Look(girl: true,1,0,2,2,0,0), left: CGFloat(f*156),top: CGFloat((drink-1)*126),scale: 3,decor: Sprites.Decor(drink: Sprites.Drink(rawValue: drink)!,laptop: true,seed: 7)) } }
        }, out, "tea.png")
        save(render(NSSize(width: 936,height: 252)) {
            let poses: [Sprites.Pose] = [.writeA,.writeB,.readA,.readB,.bookmark,.turnPage,.restHands,.foldArms,.spinA,.idea,.dozeA,.cheer]
            for (i,pose) in poses.enumerated() { Sprites.draw(pose,Look(girl: true,1,0,2,2,0,0),left: CGFloat(i%6*156),top: CGFloat(i/6*126),scale: 3,decor: Sprites.Decor(laptop: true,seed: 7)) }
        }, out, "laptop.png")
        // Buying looks (2026-12-09): the same prices and rules as Windows.
        DrinkCollectionSelfTest.run(check)
        check(LookShop.price("hat0") == 0 && LookShop.price("hat5") == 300 && LookShop.price("desk2") == 400 && LookShop.price("theme1") == 600
              && LookShop.price("tc3") == 50 && LookShop.price("hair8") == 100 && LookShop.spent("hair9,hair11,hair12,hair13,hair19") == 0 && LookShop.price("clock1") == 300, "looks: prices")
        let allLooks = Customization.categories.flatMap { c in c.values.dropFirst().map { c.key + String($0) } } + LookShop.parts.flatMap { p in (1..<p.count).map { p.key + String($0) } }
        check(allLooks.joined(separator: ",").count <= 16384, "looks: everything bought fits a synced profile value")
        let merged = Set(LookShop.merge("~hat3,tc2", "~desk1,hat3").split(separator: ",").map(String.init))
        check(merged == ["tc2", "hat3", "~desk1"] && LookShop.spent("hat3,~desk1,desk1,hat3") == 900, "looks: merging keeps both lists, bought wins over given")
        let savedLooks = (Settings.get("lookOwn"), Settings.get("lookGranted"))
        try? Settings.setMany(("lookOwn", ""), ("lookGranted", ""))
        let rich = 100000, before = AnimalShop.balance(rich)
        let classroom = PetWindow()
        let appearance = AppearanceWindow(Look(girl: true,2,0,3,2,0,1), classroom: classroom, minutes: rich)
        check(LookShop.owned().contains("tc2") && LookShop.spent() == 0 && AnimalShop.balance(rich) == before, "looks: what is worn is given free")
        func snap(_ name: String, _ window: NSWindow? = nil) { if let content = (window ?? appearance).contentView { save(capture(content),out,"appearance\(name).png") } }
        func chip(_ group: String, _ title: String, display: Int = 0) { appearance.testGroup(group, part: appearance.testPartTitles().firstIndex(of: title) ?? 0, display: display) }
        func cell(_ caption: String) -> LookCell? { appearance.testCells.first { $0.caption == caption } }
        snap("-themes")
        appearance.testGroup("character")
        snap("")
        check(appearance.testPartTitles() == ["머리","옷","하의","겉옷","신발","모자","장식","표시","기본"], "looks: compact character chips")
        for (caption, display, file) in [("벚꽃잎",0,"-effects"),("구름 말풍선",1,"-bubbles"),("꽃 명패",2,"-nameplates")] {
            chip("character", "표시", display: display)
            check(cell(caption)?.image != nil, "looks: the display cards render their own styles (\(caption))")
            cell(caption)?.run()
            if let picked = cell(caption) { picked.scrollToVisible(picked.bounds); check(picked.worn, "looks: a display card can be tried on") }
            snap(file)
        }
        appearance.testReset()
        chip("character", "옷"); snap("-clothes")
        let dyes = appearance.testCells.filter(\.compact)
        check(dyes.count == 36 && dyes.first { $0.caption == "딸기우유" }?.worn == true, "looks: all 36 named colours share one shelf")
        cell("딥그린")?.run()
        check(appearance.testCells.filter { $0.compact && $0.worn }.count == 1 && appearance.testApply.title == AnimalShop.star + "50에 사서 적용",
              "looks: a new dye replaces the old colour and charges only for itself")
        snap("-colours")
        let cart = appearance.cartWindow(); snap("-cart", cart)
        appearance.testReset()
        for (group, title, file) in [("desk","책상 모양","-desk-tab"),("classroom","교실","-room-tab"),("classroom","벽","-room-wall"),("classroom","창밖","-room-views")] {
            appearance.testGroup(group); chip(group, title); snap(file)
        }
        check(appearance.testCells.count == Extras.views.count && appearance.testCells.contains(where: \.worn), "looks: every view has a card")
        appearance.testGroup("closet"); snap("-closet")
        appearance.testGroup("character")
        for (title, file, pick) in [("하의","-bottoms","치마바지"),("신발","-shoes","")] { chip("character", title); cell(pick)?.run(); snap(file) }
        appearance.testReset()
        func chooseRibbon() {
            chip("character", "장식"); cell("빨간 리본")?.run()
        }
        func accessoryPictures() -> [Data] {
            let pictures = [appearance.testPreview] + ["얹은 선글라스", "꽃 머리핀", "빨간 리본", "겨울 귀마개"].map { caption in
                appearance.testCells.first { $0.caption == caption }?.image
            }
            return pictures.compactMap { image in
                guard let image else { return nil }
                return render(image.size) {
                    image.draw(in: NSRect(origin: .zero, size: image.size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                }.representation(using: .png, properties: [:])
            }
        }
        chooseRibbon()
        let bareAccessories = accessoryPictures()
        chip("character", "모자")
        if let hat = appearance.testCells.first(where: { $0.note == AnimalShop.star + "300" }) { hat.run() }
        check(appearance.testApply.title == AnimalShop.star + "300에 사서 적용" && appearance.testApply.isEnabled && appearance.testCells.filter(\.trying).count == 1, "looks: trying on shows the price to pay")
        snap("-try")
        chooseRibbon()
        let hatted = accessoryPictures(), changed = zip(bareAccessories, hatted).enumerated().filter { $0.element.0 != $0.element.1 }.map(\.offset)
        for i in changed { save(NSBitmapImageRep(data: bareAccessories[i])!, out, "accessory-\(i)-bare.png"); save(NSBitmapImageRep(data: hatted[i])!, out, "accessory-\(i)-hat.png") }
        check(bareAccessories.count == 5 && hatted.count == 5 && changed.isEmpty,
              "looks: accessory previews and cards show the complete accessories with a hat selected (\(bareAccessories.count)/\(hatted.count), \(changed))")
        snap("-head-accessories")
        appearance.testApplyNow()
        check(LookShop.spent() == 300 && AnimalShop.balance(rich) == before - 300 && appearance.testSelected.customization?.on("hat") == true, "looks: buying takes the stars and wears it")
        check(LookShop.buy(LookShop.worn(appearance.testSelected.customization!, appearance.testSelected), minutes: rich) && LookShop.spent() == 300, "looks: what is owned is never paid twice")
        let closetOwn = Settings.get("lookOwn"), closetExtra = Settings.get("animalExtra")
        let hatKey = "hat" + String(appearance.testSelected.customization!.value("hat"))
        let afterSale = closetOwn.components(separatedBy:",").filter{$0 != hatKey}.joined(separator:",")
        try? Settings.setMany(("lookOwn",afterSale),("soldLooks",hatKey),AnimalShop.extraWith(0,180))
        check(AnimalShop.balance(rich) == before - 180 && Wardrobe.clean(appearance.testSelected)?.customization?.on("hat") == false,"closet: 40 percent resale and unequip")
        try? Settings.set("rentals",hatKey+":\(Wardrobe.now+600):30")
        check(Wardrobe.active.contains(hatKey) && Wardrobe.clean(appearance.testSelected) == nil,"closet: rental access")
        try? Settings.set("rentals",hatKey+":1:30")
        check(Wardrobe.clean(appearance.testSelected)?.customization?.on("hat") == false,"closet: expired rental")
        try? Settings.setMany(("lookOwn",closetOwn),("animalExtra",closetExtra),("rentals",""),("soldLooks",""))
        appearance.testGroup("desk"); snap("-desk")
        chip("desk", "가방")
        check(appearance.testCells.allSatisfy { $0.image != nil } && cell("빨간 가방") != nil, "looks: bag shape and colour thumbnails render together"); snap("-bags")
        chip("desk", "음료")
        check(cell("레몬 에이드") != nil && cell("마시멜로 코코아") != nil, "looks: new drinks appear in the cup gallery"); snap("-drinks")
        appearance.testOwned(true)
        check(appearance.testCells.map(\.caption) == ["기본 음료"], "looks: the owned filter shows only drinks in the rotation")
        appearance.testOwned(false)
        appearance.testGroup("classroom"); snap("-classroom")
        chip("classroom", "벽"); for title in ["코르크 게시판","별밤 칠판"] { cell(title)?.run() }; snap("-board")
        var overlap = false, freebies = false
        for n in 1...Extras.themes.count {
            appearance.testReset(); appearance.testTheme(n)
            overlap = overlap || !Set(appearance.testUnowned).isDisjoint(with: appearance.testIncluded); freebies = freebies || !appearance.testIncluded.isEmpty
        }
        check(!overlap && freebies, "looks: a theme's own decorations come with it and are never charged again")
        let themeCart = appearance.testCart(); snap("-cart-theme", themeCart); themeCart.orderOut(nil)
        appearance.testReset(); appearance.testTheme(1); snap("-set")
        check(appearance.testApply.title.contains("사서 적용"), "looks: a theme's set is tried on together")
        let borrowed = AppearanceWindow(Look(girl: true,2,0,3,2,0,1), classroom: classroom, minutes: rich, friend: Look(girl: false,1,1,1,1,1,0))
        check(!borrowed.testCells.isEmpty && !borrowed.testApply.title.contains("사서 적용"), "looks: a friend's outfit is listed, not put on at once")
        snap("-friend", borrowed)
        borrowed.testWearFriend()
        check(borrowed.testApply.title.contains("사서 적용"), "looks: a friend's clothes are tried on, not given"); borrowed.orderOut(nil)
        appearance.orderOut(nil)
        try? Settings.set("lookGranted", "")
        let poor = AppearanceWindow(Look(girl: false,1,1,1,1,1,0), classroom: classroom, minutes: -AnimalShop.balance(0) - 1000)
        poor.testGroup("desk")
        if let desk = poor.testCells.first(where: { $0.note == AnimalShop.star + "600" }) { desk.run() }
        check(!poor.testApply.isEnabled && poor.testStatus.contains("모자라요"), "looks: without the stars nothing unowned can be applied")
        poor.testReset()
        check(poor.testApply.title == "적용" && poor.testApply.isEnabled, "looks: back to the old clothes can be applied")
        poor.orderOut(nil)
        checkSkinMenu(classroom)
        try? Settings.setMany(("lookOwn", savedLooks.0), ("lookGranted", savedLooks.1))
    }

    /// Real clicks while 캐릭터 꾸미기 runs modally, as it does in the app (user, 2026-12-12: the skin would not change on a Mac):
    /// the skin's card, then a drop-down. Each step waits for its button: opening a tab took an emulated Intel Mac over 0.4 s.
    private static func checkSkinMenu(_ classroom: PetWindow) {
        let window = AppearanceWindow(Look(girl: true,2,0,3,2,0,1), classroom: classroom)
        func find(_ view: NSView?, _ label: String) -> NSView? {
            guard let view else { return nil }
            if view.accessibilityLabel()?.hasPrefix(label) == true || (view as? NSButton)?.title == label { return view }
            for child in view.subviews { if let found = find(child, label) { return found } }
            return nil
        }
        func click(_ view: NSView) {
            guard let home = view.window else { return }
            let at = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let event = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                  windowNumber: home.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(event, atStart: false) }
            }
        }
        var step = 1, ticks = 0, trail = "", filter: String?
        let timer = Timer(timeInterval: 0.4, repeats: true) { _ in
            ticks += 1
            let menu = NSApp.windows.filter { $0.isVisible && $0.level == .popUpMenu }
            func press(_ view: NSView?, _ name: String) { if let view { trail += "\(name) \(ticks) "; click(view); step += 1 } }
            switch step {
            case _ where ticks > 60: NSApp.stopModal()
            case 1: press(find(window.contentView, "캐릭터"), "tab") // 2.1.0 opens on 테마 first
            case 2: press(find(window.contentView, "기본"), "chip")
            case 3: press(find(window.contentView, "밤색, "), "card")
            case 4: press(find(window.contentView, "조건"), "button")
            case 5: press(menu.compactMap { find($0.contentView, "신상품") }.first, "row")
            case 6:
                guard menu.isEmpty else { return }
                filter = (find(window.contentView, "조건") as? NSPopUpButton)?.titleOfSelectedItem
                press(window.testApply, "apply"); print("skin menu: \(trail)")
            default: NSApp.stopModal()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        NSApp.activate(ignoringOtherApps: true); NSApp.runModal(for: window)
        timer.invalidate(); window.orderOut(nil)
        check(window.testSelected.skin == 3 && filter == "신상품", "looks: a skin card and a drop-down work by mouse in the modal window (skin \(window.testSelected.skin), \(filter ?? "-"); \(trail))")
    }

    /// Left on all day (2.7): five desks drawn 800 times must leave no memory behind, which is what would bring an 8 GB Mac to its knees.
    /// long.txt has that, and what the desks cost in real time, here and in the system's own drawing.
    private static func checkLong(_ out: URL) {
        #if arch(arm64)
        func memory() -> Double { // MB, as Activity Monitor counts it
            var info = task_vm_info_data_t()
            var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
            let read = withUnsafeMutablePointer(to: &info) { p in
                p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
            }
            return read == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
        }
        func mine() -> Double { // seconds of processor
            var u = rusage(); getrusage(RUSAGE_SELF, &u)
            let whole = Double(u.ru_utime.tv_sec) + Double(u.ru_stime.tv_sec)
            return whole + (Double(u.ru_utime.tv_usec) + Double(u.ru_stime.tv_usec)) / 1_000_000
        }
        func server() -> Double {
            let ps = Process(), pipe = Pipe()
            ps.executableURL = URL(fileURLWithPath: "/bin/ps"); ps.arguments = ["-Axo", "time=,comm="]; ps.standardOutput = pipe
            guard (try? ps.run()) != nil else { return 0 }
            let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            guard let line = text.split(separator: "\n").first(where: { $0.hasSuffix("/WindowServer") }), let time = line.split(separator: " ").first else { return 0 }
            return time.split(separator: ":").reduce(0.0) { $0 * 60 + (Double($1) ?? 0) }
        }
        let friends = [("민지", "g213402", true), ("준혁", "b120310", false), ("서연", "g302114", true), ("도윤", "b231022", false)]
        var minute = 0
        let pet = PetWindow()
        pet.myName = { "지우" }
        pet.bubbleText = { "영어\n\(minute)분째 공부 중" }
        pet.board = { ("공부 중 5", ["민지 · 수학 · \(minute)분"]) }
        pet.arrangement = { (5, 1, 2) }
        pet.cells = (0..<PetWindow.maxCells).map { cell -> () -> PetWindow.Seat? in
            {
                guard cell < 5, cell != 2 else { return nil }
                let f = friends[cell < 2 ? cell : cell - 1]
                var seat = PetWindow.Seat(name: f.0, look: Look.parse(f.1, girl: f.2), here: true, dozing: cell == 1, text: "수학\n\(minute)분째 공부 중")
                seat.id = "long\(cell)"
                return seat
            }
        }
        pet.appear(.studying)
        func frames(_ n: Int) {
            for i in 0..<n {
                autoreleasepool {
                    minute = i / 5
                    pet.advanceAnimation(1); pet.redraw(); pet.displayIfNeeded(); CATransaction.flush()
                    _ = render(pet.canvasSize) { pet.paint() }
                }
            }
        }
        frames(200); let before = memory()
        frames(800); let after = memory()
        let sampler = Process() // where the time goes, for a look afterwards
        sampler.executableURL = URL(fileURLWithPath: "/usr/bin/sample")
        sampler.arguments = ["\(getpid())", "8", "-file", out.appendingPathComponent("long-sample.txt").path]
        RunLoop.main.run(until: Date().addingTimeInterval(3)) // past the fade-in
        let from = Date(), cpu = mine(), drawing = server(), shown = pet.painted
        RunLoop.main.run(until: Date().addingTimeInterval(40))
        let seconds = Date().timeIntervalSince(from)
        let app = (mine() - cpu) / seconds * 100, system = (server() - drawing) / seconds * 100
        let rate = Double(pet.painted - shown) / seconds
        try? sampler.run(); RunLoop.main.run(until: Date().addingTimeInterval(11))
        pet.minimizeScene()
        let told = String(format: "memory %.1f MB, after 800 more frames %.1f MB; in real time %.1f frames a second, the app %.1f%%, WindowServer %.1f%% of one core\n", before, after, rate, app, system)
        try? told.write(to: out.appendingPathComponent("long.txt"), atomically: true, encoding: .utf8)
        check(after - before < 20, "long: the desks keep no memory: " + told)
        check(app < 40, "long: the desks are light: " + told)
        #endif
    }

    /// The three shortcuts, really pressed where this process may press keys (2.7): registered, heard, each its own.
    private static func checkHotkeys(_ out: URL) {
        let keys = Hotkeys(), codes: [(UInt32, Int)] = [(1, kVK_ANSI_S), (2, kVK_ANSI_X), (4, kVK_ANSI_F)]
        var heard: [UInt32] = []; let before = Hotkeys.pressed; Hotkeys.pressed = { heard.append($0) }
        let on = codes.map { keys.register($0.0, keyCode: $0.1) }
        check(on == [true, true, true], "hotkeys: ⌃⌥S, ⌃⌥X and ⌃⌥F are registered \(on)")
        for (_, code) in codes {
            for down in [true, false] { let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: down); e?.flags = [.maskControl, .maskAlternate]; e?.post(tap: .cghidEventTap) }
            let until = Date().addingTimeInterval(0.7); while Date() < until { if let e = NSApp.nextEvent(matching: .any, until: until, inMode: .default, dequeue: true) { NSApp.sendEvent(e) } }
        }
        let may = AXIsProcessTrusted(); Hotkeys.pressed = before
        check(!may || heard == [1, 2, 4], "hotkeys: pressed, each does its own \(heard)")
        try? "registered \(on), may press \(may), heard \(heard)\n".write(to: out.appendingPathComponent("hotkeys.txt"), atomically: true, encoding: .utf8)
    }

    static func run(outDir: String?, invite: String?) -> Int32 {
        let out = URL(fileURLWithPath: outDir ?? NSTemporaryDirectory() + "StudyPet-selftest")
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        Records.folder = out.appendingPathComponent("data")
        try? FileManager.default.removeItem(at: Records.folder)

        // By itself, in a program that has done nothing else: what the desks alone cost.
        if ProcessInfo.processInfo.environment["STUDYPET_ONLY"] == "long" { checkLong(out); return report(out) }
        let helpSections = HelpWindow.sections()
        check(helpSections.count == 12 && helpSections.contains { $0.0 == "교실 놀러가기" && $0.1.contains("인생네컷") && $0.1.contains("선물하기") },
              "help: all twelve sections including classroom visits, photos and gifts are bundled")
        checkHotkeys(out)
        checkCustomization(out)
        checkRevision(out)
        checkRecords()
        checkRecovery()
        checkDeviceTransitions()
        checkUpdater()
        checkPetControls(out)
        checkPresentation(out)
        checkRoom()
        checkSprites()
        checkAnimals(out)
        save(render(NSSize(width: 3 * Sprites.width * 4, height: Sprites.height * 4)) {
            for (i, pose) in [Sprites.Pose.writeA, .content, .found].enumerated() { Sprites.draw(pose, Look(girl: true, 1, 0, 2, 2, 0, 0), left: CGFloat(i * Sprites.width * 4), top: 0, scale: 4) }
        }, out, "expressions.png")
        save(render(NSSize(width: 4 * Sprites.width * 3, height: 3 * Sprites.height * 3)) {
            for i in 0..<12 {
                let look = Look(girl: i % 2 == 0, i % 8, 0, i % 9, i % 10, 0, 1).withExtras("\(i % 4)\(i % 4)\(i % 3)\(i % 4)\(i % 2)\(i % 4)\(i % 4)")
                Sprites.draw(.writeA, look, left: CGFloat(i % 4 * Sprites.width * 3), top: CGFloat(i / 4 * Sprites.height * 3), scale: 3, decor: Sprites.Decor(drink: .mug, laptop: i % 2 == 0, seed: i, clock: Sprites.sheetClock))
            }
        }, out, "wardrobe.png")
        save(render(NSSize(width: 8 * Sprites.width * 2, height: Routine.moments * Sprites.height * 2)) {
            for moment in 1...Routine.moments {
                for f in stride(from: 0, to: 24, by: 3) { Sprites.draw(Routine.momentPose(moment, f), Look(girl: true, 0, 0, 0, 0, 0, 0), left: CGFloat(f / 3 * Sprites.width * 2), top: CGFloat((moment - 1) * Sprites.height * 2), scale: 2) }
            }
        }, out, "motion.png")
        checkDuel(out)
        if let invite { checkNetwork(invite, out); checkManyRooms(invite); checkDuelOnline(invite, out) }

        save(render(Sprites.sheetSize(scale: 4)) { Sprites.drawSheet(scale: 4) }, out, "sprites.png")
        save(scenes(), out, "scenes.png")
        let planner = Planner(ranking: [Records.Rank(subject: "영어", month: 270, total: 123 * 60),
                                        Records.Rank(subject: "수학", month: 95, total: 20 * 60),
                                        Records.Rank(subject: "알고리즘 문제풀이 백준", month: 30, total: 30)],
                              anchor: NSRect(x: 0, y: 0, width: 10, height: 10))
        let area = NSScreen.main!.visibleFrame
        check(abs(planner.frame.maxX - (area.maxX - 12)) < 1 && abs(planner.frame.minY - (area.minY + 12)) < 1, "planner: floats just inside the bottom-right corner")
        save(capture(planner.contentView!), out, "planner.png")
        let help = HelpWindow()
        help.orderFront(nil)
        help.contentView?.layoutSubtreeIfNeeded()
        save(capture(help.contentView!), out, "help.png")
        help.close()
        let settings = SettingsWindow(updater: Updater(), apply: {}, login: {}, resize: { _ in })
        settings.orderFront(nil)
        settings.contentView?.layoutSubtreeIfNeeded()
        save(capture(settings.contentView!), out, "settings.png")
        let sizeSample = PetWindow(); sizeSample.myName = { "지우" }; sizeSample.newsText = { "말풍선 미리보기" }
        settings.showPreview(sizeSample)
        save(capture(settings.contentView!), out, "settings-preview.png")
        settings.close()
        // The install guide's pictures: the invite and join windows as a friend first sees them.
        let (invite, _) = AppController.askAlert("친구에게 받은 초대 코드를 붙여 넣어 주세요.", title: "초대 코드 넣기", value: "")
        invite.layout()
        save(capture(invite.window.contentView!), out, "guide-invite.png")
        let (note, noteField) = AppController.askAlert("민지에게 남길 쪽지를 적어 주세요. (16자까지)\n친구 책상에 포스트잇으로 보여요.", title: "쪽지 남기기", value: "", maxLength: 16)
        note.layout()
        if let input = note.accessoryView as? LimitedInput {
            check(input.counter.stringValue == "0/16" && input.counter.frame.maxX == noteField.frame.maxX &&
                  input.counter.frame.minY >= noteField.frame.maxY, "input: the note count sits above the right edge of the field")
            noteField.stringValue = "가나다라마바사아자차카타파하가나다"
            input.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: noteField))
            check(noteField.stringValue.count == 16 && input.counter.stringValue == "16/16", "input: note count reflects clipped text")
            save(capture(note.window.contentView!), out, "input-note-full.png")
        } else { check(false, "input: a limited note shows its count") }
        func window(_ window: NSWindow, _ name: String) { window.contentView?.layoutSubtreeIfNeeded(); save(capture(window.contentView!), out, name) }
        func alert(_ alert: PixelAlert, _ name: String) { alert.layout(); window(alert.window, name) }
        let notes: [FriendInteractions.Received] = [(1000, "민지", "내일 같이 하자", true, "a"), (2000, "준혁", "화이팅 !", false, "b"), (3000, "민지", "다음에 또 봐", false, "a")]
        let (inbox, list) = AppController.inboxAlert(notes)
        check(list.sender == nil && list.selected?.at == 3000, "inbox: everyone's notes first, the newest on top")
        alert(inbox, "received-notes.png")
        let question = PixelAlert(); question.messageText = "민지 : 같이 공부하자 !"
        for title in ["답장하기", "공부 시작", FriendInteractions.playMore] { question.addButton(withTitle: title) }
        question.buttons[0].keyEquivalent = ""; question.buttons[1].keyEquivalent = "\r"
        alert(question, "input-answer.png")
        window(DeviceLinkWindow(connected: {}, finishForLink: { false }), "pixel-device-link.png")
        let linked = DeviceLinkWindow(connected: {}, finishForLink: { false }), minutesAgo: (Int64) -> Int64 = { DeviceSync.now - $0 * 60_000 }
        linked.showDevices([(id: "firstpc00001", kind: "Windows", seen: minutesAgo(3)), (id: "thismac00002", kind: "Mac", seen: minutesAgo(60)), (id: "myphone00003", kind: "Android", seen: minutesAgo(1500))], account: "firstpc00001", mine: "thismac00002")
        window(linked, "owner-devices.png")
        // The owner's windows (Windows: OwnerSelfTest). Two friends of one nickname, told apart by account.
        let mine: [(id: String, name: String)] = [(id: "ownedroom0000000001", name: "내 방"), (id: "ownedroom0000000002", name: "둘째 방")], lines = Self.ownerLines
        let log = RoomLogWindow(me: "me0000000000") { id in id == "ownedroom0000000001" ? lines : [] }
        log.allow(mine); check(log.rows.isEmpty && log.room.isEmpty, "log window: with several rooms it waits to be told which")
        log.allow(mine, "ownedroom0000000001"); check(waitFor { log.rows.count == 2 } && log.names.filter { $0.hasPrefix("민지 (") }.count == 2, "log window: two people called 민지 are told apart")
        check(RoomLogWindow.nameDot("Xk29fQbbbbVt7Lm01PzR") == 4 && RoomLogWindow.nameDot("me0000000000") == 0, "log window: a person has the same colour as on Windows")
        log.choose(person: "민지 (bbbb)"); check(log.rows.map { $0[2] } == ["스무아흐레"], "log window: one of them alone")
        window(log, "owner-log.png")
        log.go("ownedroom0000000002"); check(log.rows.isEmpty && log.names.isEmpty, "log window: another room keeps nothing of the last one")
        log.lock(); log.allow([]); check(log.room.isEmpty, "log window: closes with the last right to it")
        let undecided = RoomLogWindow(me: "me0000000000") { _ in lines }; undecided.allow(mine); undecided.allow([mine[1]])
        check(undecided.room == mine[1].id, "log window: with one room left and none chosen it opens that one"); undecided.close()
        let manager = RoomManagerWindow(Invite(database: "http://127.0.0.1:1", roomId: "ownedroom0000000001", key: ""), me: "me0000000000") { "" }
        manager.waiting = { $0 == "ownedroom0000000001" ? 1 : 0 }
        manager.show([Room.Info(id: "ownedroom0000000001", name: "내 방", entry: true, people: [(uid: "me0000000000", name: "나"), (uid: "friendaaaa", name: "민지")]), Room.Info(id: "ownedroom0000000002", name: "둘째 방", people: [(uid: "me0000000000", name: "나")])])
        window(manager, "owner-manager.png")
        window(RequestCard(JoinRequest(uid: "new", room: "ownedroom0000000001", name: "새 친구", realName: "가상", referrer: "민지", at: 1), room: "내 방", near: .zero), "owner-request.png")
        if let nowhere = Invite.parse("http://127.0.0.1:9/rooms/selftest00000000") {
            let room = Room(invite: nowhere, me: "me", token: { "" }, followSeat: false, listenToRoom: false)
            let chat = ChatWindow(room, "me", "me", "friend", "민지", "sid", Int64(Date().timeIntervalSince1970 * 1000), nickname: "지우")
            chat.receive(["meta": ["sid": "sid", "start": NSNumber(value: Int64(Date().timeIntervalSince1970 * 1000))], "mail": ["friend": ["a": ["sid": "sid", "text": "오늘 몇 시까지 해 ?", "at": 1] as [String: Any]]]])
            chat.line(mine: true, "10시까지 !"); chat.line(mine: false, "그럼 나도 그때까지 같이 있을게. 끝나고 편의점 가자")
            window(chat, "pixel-chat.png")
            room.dispose()
        } else { check(false, "chat: the self-test's own address reads") }
        let (join, _) = AppController.joinAlert(["공부왕", "홍길동", "포비"])
        join.layout()
        save(capture(join.window.contentView!), out, "guide-join.png")
        for count in [0, 1, 8] {
            let page = Planner(ranking: (0..<count).map { _ in Records.Rank(subject: "아주 긴 한글 과목 이름", month: 1234, total: 12345) }, anchor: NSRect(x: 0, y: 0, width: 10, height: 10))
            save(capture(page.contentView!), out, "planner-\(count).png")
            let list = page.contentView!.subviews.compactMap { $0 as? NSScrollView }.first
            check(list != nil && list!.documentView!.frame.width <= list!.contentSize.width, "planner: the scroll bar covers no ✕ with \(count) subjects")
        }
        let today = Calendar.current.startOfDay(for: Date())
        func at(_ day: Int, _ hours: Double) -> Date { Calendar.current.date(byAdding: .day, value: day, to: today)!.addingTimeInterval(hours * 3600) }
        let sample = [
            Segment(start: at(0, 9), end: at(0, 10.5), subject: "영어"),
            Segment(start: at(0, 13), end: at(0, 13.75), subject: "국어"),
            Segment(start: at(-1, 20), end: at(-1, 22), subject: "수학"),
            Segment(start: at(-60, 20), end: at(-60, 23), subject: "수학"),
            Segment(start: at(-2, 19.2), end: at(-1, 16.9), subject: "HCS"), // left running overnight
        ]
        let stats = StatsWindow(segments: sample, closed: { sample }, edit: { _, _ in })
        check(Records.streak(Records.daily(sample), today: today) == 3, "stats: the streak counts days in a row up to today")
        let base: [String: Any] = ["segments": ["row": ["start": NSNumber(value: 1000), "end": NSNumber(value: 61000), "subject": "수학"]]]
        let trimmed = try? DeviceSync.transition(base, ["id": "t", "type": "trim", "at": NSNumber(value: 5), "device": "pc", "segment": "row", "end": NSNumber(value: 31000)])
        let dropped = try? DeviceSync.transition(base, ["id": "d", "type": "drop", "at": NSNumber(value: 6), "device": "pc", "segment": "row"])
        let longer = try? DeviceSync.transition(base, ["id": "x", "type": "trim", "at": NSNumber(value: 7), "device": "pc", "segment": "row", "end": NSNumber(value: 90000)])
        check(DeviceSync.num(DeviceSync.obj(DeviceSync.obj(trimmed ?? [:], "segments"), "row"), "end") == 31000 && DeviceSync.obj(dropped ?? ["segments": ["x": 1]], "segments").isEmpty && longer == nil,
              "sync: a record can be shortened or removed, never lengthened")
        // The subjects tab last: the very first off-screen capture comes out with blank tab labels.
        for (i, name) in [(1, "stats-daily.png"), (2, "stats-monthly.png"), (3, "stats-recent.png"), (0, "stats-subjects.png")] {
            stats.tabs.selectTabViewItem(at: i)
            let page = capture(stats.contentView!), board = page.colorAt(x: 60, y: 60)
            check((board?.greenComponent ?? 0) > (board?.redComponent ?? 1) + 0.1, "stats: the board still shows on \(name)") // macOS 26's table wiped it
            save(page, out, name)
        }
        checkFeelings(out)
        wholeMenu(out)

        classroom(out)

        return report(out)
    }
    private static func report(_ out: URL) -> Int32 {
        let report = failures.isEmpty ? "PASS" : "FAIL\n" + failures.joined(separator: "\n")
        try? report.write(to: out.appendingPathComponent("selftest.txt"), atomically: true, encoding: .utf8)
        print(report)
        return failures.isEmpty ? 0 : 1
    }

    private static func checkPetControls(_ out: URL) {
        check(StudyCheer.text(1800).hasPrefix("30분 달성!") && StudyCheer.text(3605).hasPrefix("60분 달성!"), "cheer: half-hour milestones use accumulated study time")
        check(StudyCheer.text(1799).isEmpty && StudyCheer.text(1810).isEmpty && !StudyCheer.text(150).isEmpty && StudyCheer.text(158).isEmpty, "cheer: brief messages return to normal time display")
        check([95, 96, 119, 120, 216, 336, 360].map { Routine.studyMoment($0) } == [0, 1, 1, 0, 2, 3, 0], "moments: stretch, pencil and butterfly briefly rotate")
        check([456, 576, 696, 816, 1296, 1416, 1896].map { Routine.studyMoment($0) } == [4, 5, 6, 7, 11, 12, 16], "moments: all of them play before the cycle repeats")
        func playRound(_ r: Int, _ seed: Int) -> [Int] { (0..<Routine.moments).map { Routine.studyMoment((r * Routine.moments + $0 - seed) * 120 + 96 - seed * 97, seed: seed) } }
        check((3..<9).allSatisfy { r in [0, 37].allSatisfy { playRound(r, $0).sorted() == Array(1...Routine.moments) } } && Set((3..<9).map { playRound($0, 0) }).count > 3 && playRound(3, 0) != playRound(3, 37),
              "moments: later rounds play every moment once, in an order of their own")
        check((0..<3600).filter { Routine.studyMoment($0, seed: 37) > 0 }.count == 720 && !(0..<3600).allSatisfy { Routine.studyMoment($0, seed: 37) == Routine.studyMoment($0) },
              "moments: a seatmate acts as often as me, on their own schedule")
        check((1...Routine.moments).allSatisfy { m in !Routine.line(m, 0, laptop: false).isEmpty }, "moments: every moment has a line")
        save(render(NSSize(width: 136, height: 64)) {
            Sprites.color(0xFFFDF4).setFill(); NSRect(x: 0, y: 0, width: 136, height: 64).fill()
            Sprites.drawButterfly(left: 10, top: 8, scale: 4, folded: false)
            Sprites.drawButterfly(left: 78, top: 8, scale: 3, folded: true)
        }, out, "butterfly.png")
        check([0.0, 2.5, 5, 19, 21.5, 24].map(Travel.progress) == [0, 0.5, 1, 1, 0.5, 0], "visit: walk out, greet and return")
        let motion = (0...30).map { Travel.progress(Double($0) * 4 / 30) }
        check(Set(motion).count == 31 && zip(motion, motion.dropFirst()).allSatisfy { $1 > $0 && $1 - $0 < 0.06 }, "motion: thirty smooth monotonic positions per second")
        let mixed = (0..<100).map { _ in Look.random(girl: Bool.random()) }
        check(mixed.contains(where: \.girl) && mixed.contains(where: { !$0.girl }), "look: random decoration includes all genders")
        let pet = PetWindow()
        pet.myName = { "지우" }
        pet.bubbleText = { "영어\n23분째 공부 중" }
        pet.seatmate = { PetWindow.Seat(name: "민지", look: Look.parse("g213402", girl: true), here: true, dozing: false, text: "수학\n32분째 공부 중") }
        pet.rightSeatmate = { PetWindow.Seat(name: "준혁", look: Look.parse("b120310", girl: false), here: true, dozing: true, text: "국어 · 5분\n잠깐 쉬는 중") }
        for percent in PetWindow.displaySizes {
            pet.setDisplaySize(percent)
            pet.preview(.studying, frame: 0)
            pet.orderFrontRegardless()
            save(capture(pet.contentView!), out, "three-seats-\(percent).png")
            check(pet.sizePercent == percent && pet.frame.width <= (NSScreen.main?.visibleFrame.width ?? 10000) && pet.frame.height <= (NSScreen.main?.visibleFrame.height ?? 10000), "size: three seats fit screen at \(percent)")
        }
        let threeWidth = pet.frame.width
        let area = NSScreen.main!.visibleFrame
        pet.setFrameOrigin(NSPoint(x: area.maxX - pet.frame.width, y: area.minY))
        pet.rightSeatmate = { nil }
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "two-seats-left.png")
        let twoWidth = pet.frame.width
        check(twoWidth < threeWidth && abs(pet.frame.maxX - area.maxX) < 1, "layout: removing right desk shrinks window at right screen edge")
        pet.seatmate = { nil }
        pet.board = { ("공부방 · 1/2 ↻", ["지우 · 영어 23분"]) }
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "one-seat-board.png")
        check(pet.frame.width < twoWidth && abs(pet.frame.maxX - area.maxX) < 1, "layout: one desk uses its own width")
        check((0..<Int(pet.canvasSize.height)).contains { pet.hitBoard(NSPoint(x: pet.canvasSize.width / 2, y: CGFloat($0))) } && !pet.hitBoard(.zero), "board: visible chalkboard responds to clicks")
        pet.board = { nil }
        check(!(0..<Int(pet.canvasSize.height)).contains { pet.hitBoard(NSPoint(x: pet.canvasSize.width / 2, y: CGFloat($0))) }, "board: hidden background cannot switch rooms")
        pet.rightSeatmate = { PetWindow.Seat(name: "준혁", look: mixed[0], here: false, dozing: false, text: "자리 비움") }
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "two-seats-right-away.png")
        check(abs(pet.frame.width - twoWidth) < 1, "layout: two desks have equal width on either side")
        // A friend whose app is on: their bag stays on its hook, and the board gives them a green dot; lines start together.
        pet.rightSeatmate = { PetWindow.Seat(name: "준혁", look: mixed[0], here: false, dozing: false, text: "3시간째 노는 중", standby: true) }
        pet.seatmate = { PetWindow.Seat(name: "민지", look: Look.parse("g213402", girl: true), here: false, dozing: false, text: "200시간째 노는 중") }
        pet.board = { ("공부 중 1 / 쉬는 중 1 / 노는 중 4", ["지우 · 영어 1시간 20분", "다온 · 쉬는 중", Room.standbyMark + "준혁 · 3시간째 노는 중", Room.standbyMark + "도윤 · 12분째 노는 중", "민지 · 200시간째 노는 중", "하늘 · 2시간째 노는 중"]) }
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "board-standby.png")
        pet.board = { nil }
        pet.seatmate = { nil }
        pet.rightSeatmate = { PetWindow.Seat(name: "준혁", look: mixed[0], here: false, dozing: false, text: "자리 비움") }
        // A few frames of each moment, with both seatmates mid-moment too.
        pet.seatmate = { PetWindow.Seat(name: "민지", look: Look.parse("g213402", girl: true), here: true, dozing: false, text: "수학\n32분째 공부 중") }
        for at in (0..<Routine.moments).flatMap({ m in [4, 14].map { m * 120 + 96 + $0 } }) {
            pet.preview(.studying, frame: at)
            save(render(pet.canvasSize) { pet.paint() }, out, "moment-\(at).png")
        }
        pet.preview(.studying,frame:0)
        for _ in 0..<8 {pet.advanceAnimation(25);pet.setMood(.studying)}
        pet.advanceAnimation(5)
        let syncedTick=Mirror(reflecting:pet).children.first(where:{$0.label=="tick"})?.value as? Int
        check(syncedTick==820 && Routine.momentPose(7,4) == .yawn,"sync: repeated studying updates preserve animation until the yawn plays")
        let quietPoses: [Sprites.Pose] = [.writeA, .writeB, .writeC, .writeD, .writePause, .readA, .readB, .pageLift, .turnPage, .pageSettle]
        check((0..<1920).allSatisfy { quietPoses.contains(Routine.focusPose($0)) && quietPoses.contains(Routine.focusPose($0, seed: 7)) },"focus: only writing, reading and turning a page")
        check(PetWindow.cheeredSeat(10, 0, "민지에게\n파이팅 !") == 0 && PetWindow.cheeredSeat(2, 0, "민지에게\n파이팅 !") == -1 && PetWindow.cheeredSeat(10, 2, "민지에게\n일어나 !") == -1 && PetWindow.cheeredSeat(-1, 2, "") == -1 && PetWindow.cheeredSeat(10, 2, "능이에게\n사랑해 !") == 2, "cheer: a friend's eyes light up only once my pet has arrived with a cheer")
        check(Sprites.windowFrames == 4, "window: the dense lattice and arched frames stay removed")
        let colon = Customization.digital(Array(repeating: String(repeating: "1", count: 31), count: 18), Date())
        check(Array(colon[7])[15] == "Y" && Array(colon[9])[15] == "Y" && Array(colon[8])[15] == "1", "clock: the digital face shows its colon")
        for f in 0..<Sprites.windowFrames { check(Sprites.windowGrid(98, 52, sky: 2, season: 1, scene: 0, drift: 0, frame: f).count == 52,"window: every frame style draws") }
        check(Sprites.windowScenes == 19 && (0..<Sprites.windowScenes).allSatisfy { Sprites.sceneSeason($0, 1) == 1 } && Sprites.sceneCalm(9), "window: all views support season changes")
        pet.setMood(.dozing)
        check(Mirror(reflecting:pet).children.first(where:{$0.label=="animating"})?.value as? Bool == true,"idle: a mood change wakes the timer at once")
        check((Mirror(reflecting:pet).children.first(where:{$0.label=="tick"})?.value as? Int)==0,"sync: a real mood change still starts its transition")
        pet.appear(.studying)
        pet.minimizeScene()
        pet.visit(mixed[0], text: "화이팅!", seat: -1)
        check(pet.minimized && !pet.isVisible, "minimize: incoming visitor does not uncover the scene")
        pet.restoreScene()
        check(!pet.minimized && pet.isVisible, "minimize: scene can be restored")
        pet.orderOut(nil)
        for direction in [-1, 1, 0] {
            for tick in [2, 8, 21] {
                pet.preview(.studying, frame: tick, outgoingTick: Double(tick), outgoingDirection: cell(direction))
                save(render(pet.canvasSize) { pet.paint() }, out, "outgoing-\(direction)-\(tick).png")
            }
        }
        pet.preview(.leaving, frame: 4)
        save(render(pet.canvasSize) { pet.paint() }, out, "farewell.png")
        for laptop in [false, true] {
            pet.laptop = laptop
            for phase in [0, 4, 6, 7, 8, 10, 12, 16, 20, 24, 26] {
                pet.preview(.leaving, frame: phase)
                let kind = laptop ? "laptop" : "book"
                save(render(pet.canvasSize) { pet.paint() }, out, "departure-\(kind)-\(phase).png")
            }
            let actor = Look.parse("b120310", girl: false)
            let onDesk = Sprites.compose(.stand, actor, decor: Sprites.Decor(laptop: laptop, away: true))
            let packed = Sprites.compose(.stand, actor, decor: Sprites.Decor(laptop: laptop, away: true, packed: true))
            let desk = Sprites.compose(.empty, actor)[0].grid
            check(onDesk.count > packed.count && packed.contains { $0.grid == desk }, "packing: work item leaves the desk while the desk stays visible")
            let item = Sprites.packingItemGrid(laptop)
            check(item.count == 14 && item.allSatisfy { $0.count == 3 }, "packing: book and closed laptop fit upright into the bag")
            for phase in [2, 6, 9, 12, 15, 17] {
                pet.preview(.studying, frame: 40, arrivalTick: Double(phase))
                save(render(pet.canvasSize) { pet.paint() }, out, "arrival-\(laptop ? "laptop" : "book")-\(phase).png")
            }
        }
        pet.laptop = false
        let walkIn = (0..<180).map { Departure.arrival(Double($0) / 10) }
        check(walkIn[0] == 26 && walkIn[179] < 0.2 && Departure.arrival(Departure.arrivalTicks) == 0 && walkIn.allSatisfy { $0 < 12 || $0 >= 18 } && zip(walkIn, walkIn.dropFirst()).allSatisfy { $1 <= $0 },
              "arrival: leaving played backwards, never through the sign or the wave")
        func arrivalTick() -> Double? { Mirror(reflecting: pet).children.first { $0.label == "arrivalTick" }?.value as? Double }
        pet.appear(.studying, arrive: true)
        check(arrivalTick() == 0, "arrival: starting to study walks in from outside")
        pet.advanceAnimation(Departure.arrivalTicks / 4 + 0.05)
        check(arrivalTick() == -1, "arrival: over within five seconds")
        pet.appear(.studying)
        check(arrivalTick() == -1, "arrival: reopening already studying just appears")
        pet.appear(.studying, arrive: true); pet.setMood(.dozing)
        check(arrivalTick() == -1, "arrival: pausing stops it")
        pet.orderOut(nil)
        let hour: Int64 = 1_794_315_600 // 2026-11-10 13:00 UTC
        let ways = Set((1...30).map { Routine.restPose(0, seed: $0, restSeconds: 0, unixSeconds: hour) })
        check(ways == [.dozeA], "rest: everyone sleeps head on the arms (no leaning back, no cheek on an arm)")
        check((0..<40).allSatisfy { Routine.restPose($0, seed: 5, restSeconds: 60, unixSeconds: hour) == Routine.restPose(0, seed: 5, restSeconds: 60, unixSeconds: hour + 600) }, "rest: still for the first three minutes")
        func turns(_ rest: Double) -> Int { (0..<96).filter { Routine.restPose($0, seed: 5, restSeconds: rest, unixSeconds: hour) != Routine.restPose($0 + 1, seed: 5, restSeconds: rest, unixSeconds: hour) }.count }
        check(turns(300) > turns(900) && turns(900) > 0, "rest: breathing slows after ten minutes")
        check((0..<2000).allSatisfy { Routine.sleepTalk($0, seed: 5, restSeconds: 120).isEmpty } && ["5분만…", "음냐…", "다 외웠는데…"].allSatisfy { line in (0..<2000).contains { Routine.sleepTalk($0, seed: 5, restSeconds: 400) == line } }, "rest: sleep talk once a rest has gone on a while")
        pet.preview(.dozing, frame: 800)
        save(render(pet.canvasSize) { pet.paint() }, out, "rest-scene.png")
        let minji = Look.parse("g213402", girl: true)
        pet.seatmate = { PetWindow.Seat(name: "민지", look: minji, here: false, dozing: false, text: "자리 비움") }
        pet.preview(.studying, frame: 40); _ = render(pet.canvasSize) { pet.paint() }
        pet.seatmate = { PetWindow.Seat(name: "민지", look: minji, here: true, dozing: false, text: "수학\n공부 시작!") }
        pet.preview(.studying, frame: 40); _ = render(pet.canvasSize) { pet.paint() }
        pet.advanceAnimation(1.5)
        pet.preview(.studying, frame: 40); save(render(pet.canvasSize) { pet.paint() }, out, "seat-arrival.png")
        pet.advanceAnimation(4)
        pet.seatmate = { PetWindow.Seat(name: "민지", look: minji, here: false, dozing: false, text: "자리 비움") }
        pet.preview(.studying, frame: 40); _ = render(pet.canvasSize) { pet.paint() }
        pet.advanceAnimation(4.25)
        pet.preview(.studying, frame: 40); save(render(pet.canvasSize) { pet.paint() }, out, "send-off.png")

        // Stage 5: the chalkboard's corner, the same as Windows.
        let nov11 = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 9))!
        check(PetWindow.boardDate(nov11) == "11/11 수", "board: the corner shows the date")
        // Stage 2 words, the same as Windows: within 20 characters, recognised for what they are.
        let lines = FriendInteractions.snacks + FriendInteractions.notes + [FriendInteractions.whatStudy, FriendInteractions.thanks, FriendInteractions.celebration(12)]
        check(lines.allSatisfy { $0.count <= 20 }, "words: every new message fits the room's 20 characters")
        check(FriendInteractions.snacks.allSatisfy { !FriendInteractions.carriedArt("민지 : " + $0).isEmpty } && FriendInteractions.carriedArt("커피 사 왔어 !") == "Drink1" && FriendInteractions.carriedArt("파이팅 !").isEmpty, "snack: carried to the desk, as drinks are")
        check(FriendInteractions.isThanks("민지 : 고마워 !") && !FriendInteractions.isThanks("민지 : 오늘도 고마워 !") && FriendInteractions.thankable("귤 까 왔어 !") && !FriendInteractions.thankable("고마워 !") && !FriendInteractions.thankable("내일 봐 !"), "thanks: never for a thank-you")
        check(FriendInteractions.answer("수학", 32) == "수학 32분째 !" && FriendInteractions.answer("HCS", 95) == "HCS 1시간 35분째 !" && FriendInteractions.retort("사탕 받아 !", couple: false) == "고마워 ! 너도 공부해 !" && FriendInteractions.retort("뭐 공부해 ?", couple: false).isEmpty, "what-study: the answer reads naturally")
        let watch = FriendInteractions()
        func friend(_ minutes: Int) -> Member { Member(id: "f1", name: "민지", state: "studying", minutes: minutes, updated: Int64(Date().timeIntervalSince1970 * 1000)) }
        let first = watch.observe([friend(130)]), crossed = watch.observe([friend(181)])
        check(first.isEmpty && crossed == ["f1"] && watch.message(friend(182), here: true, current: "", me: "지우") == "3시간 달성 축하해 !", "celebrate: an hour passed after the first look, congratulated on the next cheer")
        check(Routine.momentId(Routine.momentIndex("yawn")) == "yawn" && Routine.momentIndex("munch") > 0, "moments: named moments can be asked for")
        func forcedMoment() -> Int { Mirror(reflecting: pet).children.first { $0.label == "forcedMoment" }?.value as? Int ?? -1 }
        pet.seatmate = { PetWindow.Seat(name: "민지", look: minji, here: true, dozing: false, text: "수학\n32분째 공부 중") }
        pet.preview(.studying, frame: 0); _ = render(pet.canvasSize) { pet.paint() }
        let mimickedBefore = Mirror(reflecting: pet).children.first { $0.label == "mimicked" }?.value as? Int ?? 0
        if mimickedBefore % 2 == 1 { pet.mimic(0, "yawn") } // line up on an odd count, as Windows starts
        pet.mimic(0, "yawn")
        let caught = forcedMoment() == Routine.momentIndex("yawn")
        pet.preview(.studying, frame: 40); pet.setMood(.dozing); pet.setMood(.studying)
        pet.mimic(0, "yawn")
        check(caught && forcedMoment() == 0, "mimic: a yawn is caught every other time")
        pet.preview(.studying, frame: 0); _ = render(pet.canvasSize) { pet.paint() }
        pet.advanceAnimation(Departure.arrivalTicks / 4 + 0.05) // 민지 was still on the way in
        pet.preview(.studying, frame: 0); pet.celebrate(0); pet.advanceAnimation(0.5)
        save(render(pet.canvasSize) { pet.paint() }, out, "celebrate.png")
        pet.rightSeatmate = { PetWindow.Seat(name: "준혁", look: Look.parse("b120310", girl: false), here: false, dozing: false, text: "자리 비움", note: true) }
        pet.preview(.studying, frame: 20); save(render(pet.canvasSize) { pet.paint() }, out, "note.png")
        pet.preview(.studying, frame: 30, visitTick: 14, friend: minji, friendText: "민지 : 뭐 공부해 ?")
        save(render(pet.canvasSize) { pet.paint() }, out, "what-study.png")

        // Stage 3: louder wake-ups, the eraser, the seat invitation, a folded note between neighbours.
        let waker = FriendInteractions()
        func sleeper(_ state: String = "paused") -> Member { Member(id: "s1", name: "준혁", state: state, updated: Int64(Date().timeIntervalSince1970 * 1000)) }
        waker.observe([sleeper()])
        let wakes = (0..<4).map { _ in waker.message(sleeper(), here: true, current: "", me: "지우") }
        waker.observe([sleeper("studying")]); waker.observe([sleeper()])
        check(wakes == ["일어나 !", "일어나 ! 따르릉 !", "일어나 !! 땡땡땡 !", "일어나 !! 땡땡땡 !"] && waker.message(sleeper(), here: true, current: "", me: "지우") == "일어나 !", "wake: louder each time, back to a tap once they've been up")
        check(FriendInteractions.carriedArt("준혁에게\n일어나 ! 따르릉 !", back: true) == "AlarmClock" && FriendInteractions.carriedArt(FriendInteractions.borrow, back: true) == "Eraser" && FriendInteractions.carriedArt(FriendInteractions.borrow).isEmpty && FriendInteractions.carriedArt(FriendInteractions.giveBack) == "Eraser", "eraser and wake props are carried the right way")
        check(FriendInteractions.isSeatInvite("민지 : 내 옆에 앉아 !") && !FriendInteractions.isSeatInvite("너도 얼른 내 옆에 앉아 !") && FriendInteractions.retort(FriendInteractions.borrow, couple: false) == FriendInteractions.handOver, "invite and eraser words")
        let passed = FriendInteractions.cheers.filter(FriendInteractions.passesNote)
        check(!passed.isEmpty && passed.count < FriendInteractions.cheers.count && !FriendInteractions.passesNote("사탕 받아 !"), "note: some cheers are passed over, decided by their words")
        pet.seatmate = { PetWindow.Seat(name: "민지", look: minji, here: true, dozing: false, text: "수학\n32분째 공부 중") }
        pet.preview(.studying, frame: 30, visitTick: 3, friend: minji, friendText: "민지 : " + passed[0])
        save(render(pet.canvasSize) { pet.paint() }, out, "note-pass.png")
        pet.preview(.dozing, frame: 30, visitTick: 10, friend: minji, friendText: "민지 : " + FriendInteractions.wake(2, couple: false))
        save(render(pet.canvasSize) { pet.paint() }, out, "wake-alarm.png")
        // A note written by hand, the same words as Windows, stuck up over my desk in pen (last: it stays up).
        let written = FriendInteractions.noteMark + "내일은 꼭 같이 공부하자 !"
        do {
            let m0 = Animal.meet(1504, pair: 0), mb = Animal.meet(1507, pair: 0)
            check(m0.leftDx == 27 && m0.rightDx == -12 && !m0.frame.isEmpty && !m0.frame.hasPrefix("walk") && Animal.meet(1504, pair: 1).frame.isEmpty
                  && mb.back && mb.leftDx > 0 && mb.leftDx < 27 && Animal.meet(1509, pair: 0).frame.isEmpty, "pets: neighbours meet now and then, one pair at a time")
        }
        var timerCheck = StudyCheck()
        let initial = Date()
        let prior = [60,62,72,75,660].map { Segment(start: initial.addingTimeInterval(-Double($0) * 60), end: initial, subject: "test") }
        check(StudyCheck.threshold(prior) == 144 && StudyCheck.threshold([]) == 180, "timer: an outlier does not inflate usual time")
        func askTime(_ m: Double, _ active: Bool, _ ready: Bool = true) -> Bool { timerCheck.due(initial, initial.addingTimeInterval(m * 60), active, ready) { 144 } }
        check(!askTime(180,true) && !askTime(200,false) && !askTime(220,true) && !askTime(230,false) && !askTime(300,true,false) && askTime(301,true) && !askTime(302,true), "timer: personal and once on return")
        check(!AppController.screenInUse(inputAge: 400, displayHeldByFront: false) && AppController.screenInUse(inputAge: 400, displayHeldByFront: true) && AppController.screenInUse(inputAge: 10, displayHeldByFront: false), "viewing: idle 5 minutes is away unless the app in front keeps the screen awake")
        check(LimitedInput.clip("가나다라마바사아자차카타파하가나다", 16) == "가나다라마바사아자차카타파하가나" && LimitedInput.clip("짧은 쪽지", 16) == "짧은 쪽지", "note: the box stops at the limit")
        check(written.utf16.count <= 20 && FriendInteractions.noteLength + FriendInteractions.noteMark.utf16.count == 20 && FriendInteractions.isNote(written) && FriendInteractions.isNote("민지 : " + written) && FriendInteractions.isNote("민지에게\n" + written) && FriendInteractions.isNote("내일 봐 !")
              && !FriendInteractions.isNote("파이팅 !") && !FriendInteractions.isNote(FriendInteractions.noteArrived) && FriendInteractions.noteText(written) == "내일은 꼭 같이 공부하자 !" && FriendInteractions.retort(written, couple: false).isEmpty, "note: written by hand after its mark within 20 characters; v0.7.0's fixed notes still count")
        check(FriendInteractions.reaction("반응: ♥") == "♥" && FriendInteractions.isReaction("반응: 최고 !") && !FriendInteractions.isReaction("반응: 안녕") && !FriendInteractions.isNote("반응: ㅋㅋㅋ"), "note: a Windows friend's reaction (♥ / 최고 ! / ㅋㅋㅋ) is read as a reaction, not a note")
        do {
            let plain = Customization.legacy(Look(girl:true,2,1,1,2,4,0).withExtras("00000000")), dyed = Customization.legacy(Look(girl:true,2,1,1,2,4,0).withExtras("00000000"))
            dyed.slots["dye"] = Customization.Choice(enabled: true, value: 1)
            check(dyed.dye == "#ff8fb1" && plain.dye == nil, "customization: a point dye recolours the hair's shine")
        }
        check(PixelTheme.font(12).fontName == "Galmuri11-Bold" && PixelTheme.smallFont(11).fontName == "Galmuri9-Regular","menu and card fonts load from the bundle")
        check(PetWindow.noteFont(20).fontName == "NanumYeonJiCe", "note: the handwriting font is bundled and loads")
        // Thrown or carried, from the words alone: the same answers as Windows (sums of UTF-16 units).
        check(["내일 봐 !", "오늘도 수고했어 !", "내일은 같이 하자 !", "먼저 갈게, 파이팅 !", "기다리고 있을게 !"].map { FriendInteractions.throwsNote(FriendInteractions.noteMark + $0) } == [false, false, true, true, false]
              && !FriendInteractions.throwsNote("파이팅 !!"), "note: thrown or carried, decided by the words the same as Windows")
        var inbox = FriendInteractions.inbox("")
        for i in 0..<22 { inbox.append((1000 + Int64(i), "민지", "a=b 내일 봐 \(i)", i % 2 == 0, "id\(i)")) }
        let kept = FriendInteractions.inbox(FriendInteractions.inbox(inbox))
        let old = FriendInteractions.inbox("5\t민지\t옛 쪽지\t1")
        check(kept.count == 20 && kept[0].at == 1002 && kept[0].text == "a=b 내일 봐 2" && kept[0].read && kept[0].id == "id2" && kept[19].at == 1021 && !kept[19].read && FriendInteractions.inbox("").isEmpty && FriendInteractions.inbox("x\ty").isEmpty
              && old.count == 1 && old[0].read && old[0].id.isEmpty, "note: the inbox keeps the last 20 received, read or not, and reads the ones kept before ids")
        // 답장하기 goes to the sender's id, not the first friend with that name; an old note without an id only to a name no one else has.
        var twinA = Member(), twinB = Member(), other = Member()
        (twinA.id, twinA.name, twinB.id, twinB.name, other.id, other.name) = ("a", "민지", "b", "민지", "c", "준혁")
        let twins = [twinA, twinB, other]
        check(FriendInteractions.replyTarget(twins, fromId: "b", fromName: "민지", me: "me")?.id == "b" && FriendInteractions.replyTarget(twins, fromId: "b", fromName: "새이름", me: "me")?.id == "b"
              && FriendInteractions.replyTarget(twins, fromId: "", fromName: "민지", me: "me") == nil && FriendInteractions.replyTarget(twins, fromId: "", fromName: "준혁", me: "me")?.id == "c"
              && FriendInteractions.replyTarget(twins, fromId: "gone", fromName: "준혁", me: "me") == nil, "note: a reply finds its sender by id, and an old note only by a name no one else has")
        // Two notes in: the friend says it, then 쪽지 2장이 왔어요 ! waits over the empty desk until clicked open.
        pet.unreadNotes = 2
        pet.preview(.away, frame: 0, visitTick: 10, friend: minji, friendText: FriendInteractions.noteArrived); save(render(pet.canvasSize) { pet.paint() }, out, "note-arrive.png")
        pet.preview(.away, frame: 0); save(render(pet.canvasSize) { pet.paint() }, out, "note-bell.png")
        pet.unreadNotes = 0
        pet.showNote(to: "지우", body: "다음 주 월요일 도서관에서 봐", from: "민지") // two lines, broken between words set close
        pet.preview(.studying, frame: 0); save(render(pet.canvasSize) { pet.paint() }, out, "note-card-rows.png")
        pet.showNote(to: "지우", body: "내일은 꼭 같이 공부하자 !", from: "민지")
        pet.preview(.studying, frame: 0); save(render(pet.canvasSize) { pet.paint() }, out, "note-card.png")
        func noteHit(_ name: String) -> NSRect { Mirror(reflecting: pet).children.first { $0.label == name }?.value as? NSRect ?? .zero }
        check(noteHit("nextHit").isEmpty && !noteHit("replyHit").isEmpty, "note: the last note has no 다음 쪽지")
        pet.showNote(to: "지우", body: "첫 쪽지야 !", from: "민지", more: true)
        pet.preview(.studying, frame: 0); save(render(pet.canvasSize) { pet.paint() }, out, "note-card-next.png")
        check(!noteHit("nextHit").isEmpty, "note: one with a later note after it has 다음 쪽지")
        pet.close()
    }

    private static func checkDeviceTransitions() {
        let minute: Int64 = 60000
        func operation(_ type: String, _ id: String, _ at: Int64, _ device: String, _ source: [String: Any], _ subject: String = "수학") -> [String: Any] {
            ["type":type,"id":id,"at":at,"device":device,"observed":DeviceSync.obj(source,"active"),"subject":subject]
        }
        func total(_ source: [String: Any]) -> Int64 {
            DeviceSync.obj(source,"segments").values.compactMap { $0 as? [String:Any] }.reduce(Int64(0)) { $0 + DeviceSync.num($1,"end") - DeviceSync.num($1,"start") }
        }
        do {
            let empty = DeviceSync.empty()
            let pc = try DeviceSync.transition(empty, operation("start","test-start",1000,"test-pc",empty))
            let phone = try DeviceSync.transition(pc, operation("takeover","test-transfer",1000+20*minute,"test-phone",pc))
            check(DeviceSync.str(DeviceSync.obj(phone,"active"),"device") == "test-phone" && total(phone) == 20*minute,"sync: phone takes over the PC timer at one boundary")
            let late = operation("stop","test-late-stop",1000+35*minute,"test-pc",pc)
            let reconciled = try DeviceSync.transition(phone,late)
            check(DeviceSync.str(DeviceSync.obj(reconciled,"active"),"device") == "test-phone" && total(reconciled) == 20*minute,"sync: a late offline stop cannot stop or extend a phone timer")
            let finished = try DeviceSync.transition(reconciled,operation("stop","test-phone-stop",1000+30*minute,"test-phone",reconciled))
            check(DeviceSync.obj(finished,"active").isEmpty && total(finished) == 30*minute,"sync: twenty PC minutes plus ten phone minutes equals thirty")
            let replay = try DeviceSync.transition(finished,late)
            check(total(replay) == total(finished) && DeviceSync.num(replay,"revision") == DeviceSync.num(finished,"revision"),"sync: acknowledged operations are idempotent")
            var aged = DeviceSync.empty()
            aged["operations"] = ["legacy": true, "stale": DeviceSync.now - Int64(DeviceSync.operationDays + 1) * 86_400_000, "recent": DeviceSync.now - 3_600_000] as [String: Any]
            let kept = DeviceSync.obj(try DeviceSync.transition(aged, operation("start","test-prune",1000,"test-pc",aged)), "operations")
            check(Set(kept.keys) == ["recent","test-prune"],"sync: a write keeps the last days' operation ids and drops older ones")
            let early = try DeviceSync.transition(phone,operation("pause","test-early-pause",1000+15*minute,"test-pc",pc))
            check(total(early) == 15*minute && DeviceSync.str(DeviceSync.obj(early,"active"),"device") == "test-phone","sync: an early offline pause only shortens its old segment")
            let paused = try DeviceSync.transition(pc,operation("pause","test-pause",1000+20*minute,"test-pc",pc))
            let transferredPause = try DeviceSync.transition(paused,operation("takeover","test-paused-transfer",1000+50*minute,"test-phone",paused))
            check(DeviceSync.str(DeviceSync.obj(transferredPause,"active"),"state") == "paused" && total(transferredPause) == 20*minute,"sync: transferring a paused session excludes rest time")
            do { _ = try DeviceSync.transition(pc,operation("stop","test-foreign-stop",1000+minute,"test-phone",pc)); check(false,"sync: foreign stop was accepted") } catch { }
            var imported: [String:Any] = ["id":"test-import","type":"import","at":1000,"device":"test-pc","importId":"test-legacy","segments":["test-row":["start":1000,"end":1000+minute,"subject":"수학"]]]
            let migrated = try DeviceSync.transition(empty,imported)
            let deleted = try DeviceSync.transition(migrated,operation("delete","test-delete",1000+2*minute,"test-pc",migrated))
            imported["id"] = "test-import-retry"
            let retried = try DeviceSync.transition(deleted,imported)
            check(total(retried) == 0,"sync: import retry cannot revive a deleted subject")
        } catch { check(false,"sync: pure transitions failed: \(error)") }
    }

    private static func checkPresentation(_ out: URL) {
        let area = NSRect(x: 0, y: 0, width: 1920, height: 1080)
        let high = PetWindow.clampDesk(NSPoint(x: 100, y: 2000), area: area, size: NSSize(width: 600, height: 600), deskTop: 540)
        check(high.y == 1020, "position: the desk reaches the top edge with the transparent area off screen")
        check(PetWindow.clampDesk(NSPoint(x: 100, y: 200), area: area, size: NSSize(width: 600, height: 600), deskTop: 540).y == 200, "position: an ordinary saved position is preserved")
        let pet = PetWindow()
        pet.myName = { "지우" }
        pet.bubbleText = { "영어\n23분째 공부 중" }
        pet.seatmate = { PetWindow.Seat(name: "민지", look: Look.parse("g213402", girl: true), here: true, dozing: false, text: "수학\n32분째 공부 중") }
        pet.rightSeatmate = { PetWindow.Seat(name: "준혁", look: Look.parse("b120310", girl: false), here: true, dozing: false, text: "영어\n공부 시작!") }
        pet.setDisplaySize(100)
        pet.preview(.away, frame: 2)
        check(pet.menuHit == .zero, "desk menu: no button until the mouse is on my desk"); pet.menuShown = true
        let empty = render(pet.canvasSize) { pet.paint() }
        let feet = Int(pet.menuHit.minY) - 4 // 메뉴 stands one of the picture's pixels under the desks
        func lowerPixels(_ rep: NSBitmapImageRep) -> [UInt8] {
            var pixels: [UInt8] = []
            for y in (feet-28)..<feet {
                for x in 0..<empty.pixelsWide where empty.bitmapData![y * empty.bytesPerRow + x * 4 + 3] > 0 {
                    let start = rep.bitmapData!.advanced(by: y * rep.bytesPerRow + x * 4)
                    pixels.append(contentsOf: UnsafeBufferPointer(start: start, count: 4))
                }
            }
            return pixels
        }
        func feetVisible(_ rep: NSBitmapImageRep) -> Bool {
            for y in (feet-44)..<feet {
                for x in 0..<empty.pixelsWide {
                    if empty.bitmapData![y * empty.bytesPerRow + x * 4 + 3] == 0 && rep.bitmapData![y * rep.bytesPerRow + x * 4 + 3] > 0 { return true }
                }
            }
            return false
        }
        var sawFeet = false
        for side in [-1, 1, 0] {
            for time in [2.0, 8, 21] {
                pet.preview(.away, frame: 2, visitTick: time, friend: Look.parse("g213402", girl: true), friendText: "민지 : 화이팅!", incomingDirection: cell(side))
                let incoming = render(pet.canvasSize) { pet.paint() }
                save(incoming, out, "behind-incoming-\(side)-\(Int(time)).png")
                sawFeet = sawFeet || feetVisible(incoming)
                pet.preview(.away, frame: 2, outgoingTick: time, outgoingDirection: cell(side))
                let outgoing = render(pet.canvasSize) { pet.paint() }
                check(lowerPixels(empty) == lowerPixels(incoming) && lowerPixels(empty) == lowerPixels(outgoing), "visit: bodies stay behind all desks at \(side)/\(time)")
            }
        }
        check(sawFeet, "visit: walking feet remain visible below desk height in open space")
        pet.setUpdateAvailable(true)
        pet.advanceAnimation(3600)
        check(pet.updateText.isEmpty, "update: speech returns to study after eight seconds")
        pet.preview(.studying, frame: 0)
        save(render(pet.canvasSize) { pet.paint() }, out, "update-bubble.png")
        pet.minimizeScene()
        pet.setUpdateAvailable(false)
        pet.setUpdateAvailable(true)
        check(pet.minimized && !pet.isVisible, "update: hidden classroom stays hidden")
        pet.restoreScene()
        check(pet.updateText == PetWindow.updateMessage, "update: announcement returns on restore")
        pet.setUpdateAvailable(false)
        check(pet.updateText.isEmpty, "update: current version clears announcement")
        pet.close()
    }

    private static func checkManyRooms(_ code: String) {
        guard let base = Invite.parse(code), base.key.isEmpty else { return }
        let invite = base.withRoom(Room.randomId(20)), second = Room.randomId(20)
        let owner = Room.randomId(12), friend = Room.randomId(12), other = Room.randomId(12)
        func patch(_ body: [String: Any]) {
            let data = Room.json(body)
            _ = finish { try await Room.call("PATCH", invite.url("", ""), data) }
        }
        patch(["rooms/\(invite.roomId)/owner": owner, "rooms/\(invite.roomId)/name": "첫 방", "rooms/\(second)/owner": owner, "rooms/\(second)/name": "둘째 방",
               "rooms/\(invite.roomId)/approved/\(owner)": true, "rooms/\(second)/approved/\(owner)": true,
               "rooms/\(invite.roomId)/approved/\(friend)": true, "rooms/\(second)/approved/\(friend)": true, "rooms/\(second)/approved/\(other)": true,
               "access/\(owner)/\(invite.roomId)": true, "access/\(owner)/\(second)": true,
               "access/\(friend)/\(invite.roomId)": true, "access/\(friend)/\(second)": true, "access/\(other)/\(second)": true])
        let a = StudyRooms(invite: invite, me: owner, token: { "" })
        let b = StudyRooms(invite: invite, me: friend, token: { "" })
        let c = StudyRooms(invite: invite, me: other, token: { "" })
        var seen: [Member] = [], received = false, ready = false
        b.changed = { seen = $0 }
        c.changed = { _ in ready = true }
        c.poked = { received = $0.from == friend }
        func status(_ name: String, _ minutes: Int) -> [String: Any] {
            ["name": name, "look": "boy", "style": "b120310", "state": "studying", "subject": "수학", "minutes": minutes, "updated": Room.serverTime]
        }
        a.publish(status("방장", 5)); b.publish(status("친구", 17)); c.publish(status("다른 친구", 2))
        check(waitFor { a.choices.count == 2 && b.choices.count == 2 && seen.count == 3 && ready }, "multi-room: all allowed rooms and cross-room friends are visible")
        for id in [invite.roomId, second] {
            try? b.select(id)
            check(waitFor { b.boardMembers.contains { $0.id == friend && $0.minutes == 17 } }, "multi-room: one elapsed time is mirrored to every allowed room")
            check(waitFor { b.boardMembers.contains { $0.id == owner } }, "multi-room: the owner appears in all rooms") // waits: the owner's presence can arrive after the friend's
        }
        check(Set(seen.map(\.id)).count == seen.count, "multi-room: shared members are deduplicated")
        // The first optional desk write fails; an identical heartbeat must repair it.
        let deskProbe = Room(invite: invite, me: friend, token: { "" }, followSeat: false)
        _ = finish { try await Room.call("POST", invite.database + "/__test/fail-next", Data("PUT".utf8)) }
        var decorated = status("친구", 17); decorated["desk"] = 15
        deskProbe.publish(decorated); deskProbe.flush()
        deskProbe.publish(decorated)
        check(waitFor { a.boardMembers.contains { $0.id == friend && $0.drink == .soju && $0.laptop } }, "desk: identical heartbeat retries a failed drink/laptop write")
        deskProbe.flush(); deskProbe.dispose()
        let recovery = Room(invite: invite, me: friend, token: { "" }, followSeat: false, listenToRoom: false)
        _ = finish { try await Room.call("POST", invite.database + "/__test/fail-next", Data("PATCH:401".utf8)) }
        recovery.publish(status("친구", 17)); recovery.flush()
        check(waitFor { !recovery.error.isEmpty }, "presence: a refused write is reported")
        recovery.publish(status("친구", 17)); recovery.flush()
        check(waitFor { recovery.error.isEmpty }, "presence: successful retry clears refusal without a stream reconnect")
        recovery.dispose()

        let selected = b.selected
        try? b.next()
        check(b.selected != selected && b.boardMembers.contains { $0.id == friend && $0.minutes == 17 }, "board: cycling retains elapsed minutes")
        try? b.next()
        check(b.selected == selected, "board: last room wraps to first")
        try? b.select(invite.roomId)
        b.poke(other, ["from": friend, "name": "친구", "look": "boy", "message": "같이 공부하자 !", "at": Room.serverTime])
        check(waitFor { received }, "multi-room: poke reaches another room's member while viewing the first board")
        // My mailbox (2.6): what comes in is kept for my phone, the friend's bell rings, and rules from before still take the words.
        let home = StudyRooms(invite: invite, me: other, token: { "" }, shares: { true })
        var come: [Poke] = [], mail: [Letter] = []
        home.poked = { come.append($0) }; home.mailRead = { mail = $0 }
        func look() { mail = []; Task { @MainActor in await home.readMail() } }
        check(waitFor { home.boardMembers.contains { $0.id == friend } }, "mail: my other device is in the room")
        b.leaveNote(other, ["from": friend, "name": "친구", "look": "boy", "message": "쪽지: 저녁에 봐", "at": Room.serverTime]); b.flush()
        check(waitFor { come.contains { $0.message == "쪽지: 저녁에 봐" && !$0.letter.isEmpty } }, "mail: a note comes with its number"); home.flush(); look()
        check(waitFor { mail.contains { $0.text == "쪽지: 저녁에 봐" && $0.who == friend && $0.name == "친구" && !$0.mine && !$0.seen } }, "mail: and is kept, unread, for my phone")
        check(finish { () -> Bool in try await Room.call("GET", invite.url("bells/\(other)/\(second)", ""), nil) != "null" } == true, "mail: the bell a phone listens to rang")
        // Sitting down to study rings it too (2.7); a break, coming back and another subject do not.
        func rang(_ state: String, _ subject: String = "수학") -> Bool { patch(["bells/\(other)": NSNull()]); var s = status("친구", 0); s["state"] = state; s["subject"] = subject; b.publish(s); b.flush(); return finish { () -> Bool in try await Room.call("GET", invite.url("bells/\(other)/\(second)", ""), nil) != "null" } == true }
        _ = rang("off"); let rings = [rang("studying"), rang("paused"), rang("studying"), rang("studying", "영어"), rang("off"), rang("studying")]
        check(rings == [true, false, false, false, false, true], "mail: a friend's phone hears when I begin to study, and only then \(rings)"); _ = rang("off")
        if let note = mail.first(where: { $0.text == "쪽지: 저녁에 봐" }) { home.seen(note); home.flush(); look(); check(waitFor { mail.contains { $0.id == note.id && $0.seen } }, "mail: read here, it is read there") }
        patch(["rooms/\(second)/oldRules": true]); b.poke(other, ["from": friend, "name": "친구", "look": "boy", "message": "옛 규칙", "at": Room.serverTime])
        check(waitFor { come.contains { $0.message == "옛 규칙" } }, "mail: rules from before 2.6 still take a call"); patch(["rooms/\(second)/oldRules": NSNull()]); home.dispose()
        patch(["access/\(friend)/\(invite.roomId)": NSNull(), "rooms/\(invite.roomId)/approved/\(friend)": NSNull(), "rooms/\(invite.roomId)/members/\(friend)": NSNull(), "rooms/\(invite.roomId)/names/\(friend)": NSNull()])
        check(waitFor { b.choices.count == 1 && b.selected == second }, "multi-room: revoked room disappears and selection falls back")
        try? b.next()
        check(b.selected == second, "board: single room keeps its selection")
        a.leave(); b.leave(); c.leave(); a.flush(); b.flush(); c.flush()
        a.dispose(); b.dispose(); c.dispose()
    }

    private static func checkUpdater() {
        let hash = String(repeating: "a", count: 64)
        let json = "{\"version\":\"1.2.3\",\"macBuildRun\":1,\"assets\":[{\"name\":\"StudyPet.exe\",\"size\":456,\"sha256\":\"\(String(repeating: "b", count: 64))\"},{\"name\":\"StudyPet-mac.zip\",\"size\":123,\"sha256\":\"\(hash)\"}]}" // as tools/release.mjs writes it
        let parsed = try? UpdateRelease.parse(Data(json.utf8))
        check(parsed?.version == [1, 2, 3] && parsed?.hash == hash && parsed?.size == 123 && parsed?.tag == "v1.2.3" && parsed?.url.absoluteString == UpdateRelease.root + "download/v1.2.3/StudyPet-mac.zip", "update: stable release metadata is read")
        for bad in ["null", "{}", "{", json.replacingOccurrences(of: "1.2.3", with: "1.2.3-beta"),
                    json.replacingOccurrences(of: "1.2.3", with: "../1.2.3"), json.replacingOccurrences(of: "StudyPet-mac.zip", with: "Other.zip"),
                    json.replacingOccurrences(of: "StudyPet.exe", with: "StudyPet-mac.zip"), json.replacingOccurrences(of: "123,", with: "0,"),
                    json.replacingOccurrences(of: "123,", with: "100000001,"), json.replacingOccurrences(of: hash, with: "bad")] {
            check((try? UpdateRelease.parse(Data(bad.utf8))) == nil, "update: invalid release was accepted")
        }
        if ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] != nil { // online there: the real way to the latest release, redirects and all
            final class Answer { var text = "" }
            let answer = Answer()
            Task { @MainActor in do { answer.text = String(decoding: try await Updater.latest("StudyPet-phone.json"), as: UTF8.self) } catch { answer.text = "\(error)" } }
            check(waitFor { !answer.text.isEmpty } && answer.text.contains("\"sha256\""), "update: a file of the latest release is read: \(answer.text)")
        }
        let payload = Records.folder.appendingPathComponent("hash-fixture.txt")
        try? Data("abc".utf8).write(to: payload)
        check((try? Updater.hash(payload)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "update: SHA256 matches known bytes")
        for mode in ["studying", "paused"] {
            let raw = try? UpdateSession(state: mode, subject: "수학", seconds: 1234.567).encode()
            let saved = raw.flatMap(UpdateSession.parse)
            check(saved?.state == mode && saved?.subject == "수학" && saved?.seconds == 1234.567, "update: study/paused state retains elapsed time")
        }
        for bad in ["null", "{}", "{", "{\"state\":\"studying\",\"subject\":\"수학\",\"seconds\":-1}"] {
            check(UpdateSession.parse(bad) == nil, "update: invalid resume state is ignored")
        }
        check(UpdateRedirects.allowed(URL(string: "https://release-assets.githubusercontent.com/file")!) &&
              !UpdateRedirects.allowed(URL(string: "http://github.com/file")!) &&
              !UpdateRedirects.allowed(URL(string: "https://github.com.evil.example/file")!), "update: redirects stay on HTTPS GitHub release hosts")
    }

    // ---- Records --------------------------------------------------------------------

    private static func checkRecords() {
        let calendar = Calendar.current
        func day(_ y: Int, _ m: Int, _ d: Int) -> Date { calendar.date(from: DateComponents(year: y, month: m, day: d))! }
        func plus(_ date: Date, days: Int = 0, hours: Double = 0) -> Date {
            calendar.date(byAdding: .day, value: days, to: date)!.addingTimeInterval(hours * 3600)
        }

        // A segment across midnight is split between the two days.
        let nov2 = day(2026, 11, 2)
        let segments = [
            Segment(start: plus(nov2, hours: 23.5), end: plus(nov2, days: 1, hours: 0.5), subject: "영어"),
            Segment(start: plus(nov2, hours: 9), end: plus(nov2, hours: 10), subject: "수학"),
        ]
        let daily = Records.daily(segments)
        check(daily[nov2]?["영어"] == 30 && daily[nov2]?["수학"] == 60, "daily: Nov 2 should be 영어 30 + 수학 60")
        check(daily[plus(nov2, days: 1)]?["영어"] == 30, "daily: the half hour after midnight belongs to Nov 3")
        check(Records.minutes(daily, from: nov2, to: plus(nov2, days: 2)) == 120, "minutes: Nov 2-3 should total 120")

        // The planner's ranking: this month first, then all time; hidden subjects left out.
        let nov1 = day(2026, 11, 1)
        let ranking = Records.ranking([
            Segment(start: plus(nov1, days: 1, hours: 9), end: plus(nov1, days: 1, hours: 10), subject: "영어"),
            Segment(start: plus(nov1, days: -3, hours: 9), end: plus(nov1, days: -3, hours: 14), subject: "수학"),
            Segment(start: plus(nov1, days: 2, hours: 9), end: plus(nov1, days: 2, hours: 11), subject: "수학"),
            Segment(start: plus(nov1, days: -40), end: plus(nov1, days: -40, hours: 1), subject: "국어"),
            Segment(start: plus(nov1, days: 3), end: plus(nov1, days: 3, hours: 3), subject: "과학"),
        ], hidden: ["과학"], monthStart: nov1, count: 8)
        check(ranking.map(\.subject) == ["수학", "영어", "국어"] && ranking[0].month == 120 && ranking[0].total == 420,
              "ranking: this month first, totals alongside: \(ranking.map(\.subject))")
        check(Records.short(30) == "30m" && Records.short(270) == "4h 30m" && Records.short(123 * 60) == "5d 3h" &&
              Records.short(20 * 60) == "20h" && Records.short(120 * 60) == "5d", "short: 30m / 4h 30m / 5d 3h / 20h / 5d")
        check(Records.duration(59.9) == "59분" && Records.duration(65) == "1시간 5분" && Records.duration(120) == "2시간", "duration")
        check(Records.cleanSubject("  a,b\"c\t ") == "a b c", "clean: commas, quotes and tabs become spaces")
        check(Records.cleanSubject(String(repeating: "가", count: 30)).count == 16, "clean: subjects are cut to 16 characters")

        // CSV round trip, recovery of a segment left open by a crash, hiding and deleting.
        do {
            try Records.append(segments[0])
            try Records.saveOpen(start: plus(nov2, days: 2, hours: 8), lastSeen: plus(nov2, days: 2, hours: 8.5), subject: "수학")
            try Records.recoverOpen()
            let loaded = try Records.load()
            check(loaded.count == 2, "csv: expected 2 segments after recovery, got \(loaded.count)")
            check(loaded.count == 2 && loaded[0].start == segments[0].start && loaded[0].end == segments[0].end && loaded[0].subject == "영어",
                  "csv: first segment should round-trip unchanged")
            check(loaded.count == 2 && loaded[1].subject == "수학" && loaded[1].end.timeIntervalSince(loaded[1].start) == 1800,
                  "csv: recovered segment should run to the last heartbeat")
            try Records.hide("수학")
            try check(Records.ranking(loaded, hidden: Records.hidden(), monthStart: .distantPast, count: 8).map(\.subject) == ["영어"],
                      "hide: a removed subject leaves the list")
            try check(Records.load().count == 2, "hide: removing a subject keeps its study time")
            try Records.unhide("수학")
            try check(Records.hidden().isEmpty, "hide: starting the subject again brings it back")
            try Records.deleteSubject("수학")
            try check(Records.load().map(\.subject) == ["영어"], "delete: only the other subject's records are left")
            check(FileManager.default.fileExists(atPath: Records.backupURL.path), "delete: the old file is kept as a backup")

            // A file the Windows app wrote: BOM, CRLF, its own time zone.
            let windows = "\u{FEFF}start,end,subject\r\n2026-11-02T09:00:00+09:00,2026-11-02T10:30:00+09:00,영어\r\n"
            try windows.write(to: Records.folder.appendingPathComponent("sessions.csv"), atomically: true, encoding: .utf8)
            let read = try Records.load()
            check(read.count == 1 && read[0].subject == "영어" && read[0].end.timeIntervalSince(read[0].start) == 5400,
                  "csv: a Windows sessions.csv reads back")
        } catch {
            check(false, "csv: \(error)")
        }
    }

    // ---- Room -----------------------------------------------------------------------

    private static func json(_ text: String) -> Any? {
        Room.nonNull(try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]))
    }

    private static func checkRecovery() {
        let original = Records.folder
        Records.folder = original.appendingPathComponent("recovery-" + UUID().uuidString)
        defer { Records.folder = original }
        let start = Date(timeIntervalSince1970: 1793581200)
        do {
            try Records.saveOpen(start: start, lastSeen: start.addingTimeInterval(900), subject: "복구")
            try Records.append(Segment(start: start, end: start.addingTimeInterval(1200), subject: "복구"))
            try Records.recoverOpen(); try Records.recoverOpen()
            let rows = try Records.load()
            check(rows.count == 1 && rows.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } == 1200, "recovery: 20 minutes stays 20")
        } catch { check(false, "recovery: " + describe(error)) }
    }

    private static func checkRoom() {
        var tree = Room.applyEvent([:], "put", "/",
                                   json(#"{"members":{"aaa":{"name":"민지","state":"studying","look":"girl","style":"g213402","minutes":32,"updated":1000}}}"#))
        var only = Room.members(tree)
        check(only.count == 1 && only[0].name == "민지" && only[0].look == Look(girl: true, 2, 1, 3, 4, 0, 2) && only[0].minutes == 32 && only[0].updated == 1000,
              "room: put / loads members with their look")
        tree = Room.applyEvent(tree, "put", "/versions/aaa", "0.5.0")
        check(Room.members(tree).first?.version == "0.5.0", "room: optional peer version parsed")
        tree = Room.applyEvent(tree, "patch", "/members/aaa", json(#"{"state":"paused"}"#))
        only = Room.members(tree)
        check(only.first?.state == "paused" && only.first?.name == "민지", "room: patch changes one field and keeps the rest")
        tree = Room.applyEvent(tree, "put", "/pokes/me", json(#"{"from":"aaa","name":"준혁","message":"일어나 !","look":"boy","at":5}"#))
        let poke = Room.pokeFor(tree, "me")
        check(poke?.from == "aaa" && poke?.name == "준혁" && poke?.message == "일어나 !" && poke?.girl == false && poke?.at == 5,
              "room: a poke for me is found")
        check(poke?.look == Look.parse("", girl: false), "look: no style means the plain look of that gender")
        check(Room.pokeFor(tree, "someone") == nil, "room: someone else's poke isn't mine")
        tree = Room.applyEvent(tree, "put", "/pokes/me", nil)
        check(Room.pokeFor(tree, "me") == nil, "room: put null removes")
        tree = Room.applyEvent(tree, "put", "/members/bbb", json(#"{"name":5,"minutes":"lots","updated":true,"style":"x9"}"#))
        let kept = Room.keepLog(["logentry00000000001": ["at": DeviceSync.now - 6 * 86_400_000, "message": "쪽지: 엿새"], "logentry00000000002": ["at": DeviceSync.now - 8 * 86_400_000, "message": "쪽지: 여드레"],
                                 "logentry00000000003": ["at": DeviceSync.now - 29 * 86_400_000, "message": "스무아흐레"], "logentry00000000004": ["at": DeviceSync.now - 31 * 86_400_000, "message": "서른하루"]], now: DeviceSync.now)
        check(kept.lines.map(\.message) == ["스무아흐레", "쪽지: 엿새"] && Set(kept.old) == ["logentry00000000002", "logentry00000000004"], "owner: notes are kept 7 days, the rest 30")
        check(Room.requests(["b": ["name": "나중", "at": 5], "a": ["name": "먼저", "at": 2], "c": true], in: "r").map(\.uid) == ["a", "b"], "owner: join requests, the oldest first")
        check(Room.members(tree).count == 2 && Room.members(tree).contains { $0.id == "bbb" && $0.name == "" && $0.minutes == 0 && $0.updated == 0 },
              "room: wrong types read as empty instead of throwing")
        check(Room.members(Room.applyEvent(tree, "put", "/", nil)).isEmpty, "room: put / null empties the room")

        // Who's here, and how it reads.
        let now: Int64 = 10_000_000
        func m(_ id: String, _ name: String, _ state: String, _ age: Int64, _ minutes: Int = 0, _ subject: String = "") -> Member {
            Member(id: id, name: name, subject: subject, state: state, minutes: minutes, updated: now - age)
        }
        var members = [m("me", "나", "studying", 0), m("a", "민지", "studying", 30_000, 32, "수학"), m("b", "준혁", "paused", 60_000, 65),
                       m("c", "서연", "off", 0), m("d", "하늘", "studying", Room.staleMs + 1)]
        members.append(m("h", "도윤", "off", 480_000))
        members[3].viewingAt = now
        members[5].viewingAt = now - Room.standbyMs - 1
        var board = Room.board(members, now: now)
        check(board.title == "공부 중 2 / 쉬는 중 1 / 노는 중 3" && board.lines == ["민지 · 수학 32분", "나 · 방금 시작", "준혁 · 쉬는 중 1시간 5분", Room.standbyMark + "서연 · 1분째 노는 중", "하늘 · 3분째 노는 중", "도윤 · 8분째 노는 중"],
              "board: study, rest and absent people keep individual rows, a dot for those using a screen: \(board.lines)")
        check(Room.onStandby(members[3], now: now) && !Room.onStandby(members[5], now: now) && !Room.onStandby(members[4], now: now) && !Room.onStandby(members[1], now: now),
              "standby: only a fresh screen signal on an off member")
        check(!Room.board([members[3]], now: now + Room.standbyMs + 1).lines.contains { $0.hasPrefix(Room.standbyMark) },
              "standby: expires on the wall clock even if the room goes silent")
        let phoned = Int64(Date().timeIntervalSince1970 * 1000)
        let phone = Member(id: "p", name: "휴대폰", subject: "수학", state: "studying", version: Room.phoneVersion + "1", minutes: 10, updated: phoned - 25 * 60_000)
        check(Room.isHere(phone, phoned) && phone.shownMinutes == 35 && !Room.isHere(phone, phone.updated + Room.phoneMs + 1),
              "phone: a locked phone keeps studying, its minutes run on, and six hours without a word is away")
        members.removeLast()
        members += [m("e", "가람", "studying", 0), m("f", "다온", "studying", 0, 0, "국어")]
        board = Room.board(members, now: now)
        check(board.title == "공부 중 4 / 쉬는 중 1 / 노는 중 2" && board.lines.count == 7 && board.lines.contains("다온 · 국어 방금 시작"), "board: a line per person")
        check(Room.board([]).title == "공부 중 0 / 쉬는 중 0 / 노는 중 0", "board: empty room counts are explicit")
        check(Room.board((0..<9).map { m("x\($0)", "친구\($0)", "studying", 0, $0) }).lines.count == 9,
              "board: nine active people fit in five rows")

        let before = Array(members.prefix(4))
        let after = [m("me", "나", "studying", 0), m("a", "민지", "studying", 0, 33, "수학"), m("b", "준혁", "studying", 0, 65),
                     m("c", "서연", "studying", 0), m("g", "하준", "studying", 0)]
        let started = Room.newlyStarted(before: before, after: after, me: "me")
        check(started == ["서연", "하준"], "news: only people who weren't here before: \(started)")
        check(Room.startedText(started) == "서연, 하준이 공부를 시작했어요 !", "news: 이 after 준")
        check(Room.startedText(["민지"]) == "민지가 공부를 시작했어요 !", "news: 가 after 지")
        check(Room.withSubjectMarker("Amy") == "Amy가", "particle: 가 after a non-Hangul name")
        check(Room.companyText(Array(after.prefix(4)), me: "me") == "민지, 서연, 준혁도 같이 공부하고 있어요 !", "company: everyone else studying")
        check(Room.companyText(after, me: "me") == "민지, 서연 외 2명도 같이 공부하고 있어요 !", "company: more than three are counted")
        check(Room.companyText(Array(members.prefix(4)), me: "me") == "민지도 같이 공부하고 있어요 !", "company: paused and off left out")
        check(Room.companyText([m("me", "나", "studying", 0)], me: "me") == "", "company: nothing when alone")

        let hour: Int64 = 3_600_000
        var missed = Poke(at: now - 2 * hour)
        check(Room.deliverPoke(&missed, lastPokeAt: -1, now: now) && missed.missed, "missed poke: one waiting from two hours ago is shown, marked missed")
        let month = 30 * 24 * hour // a clock far enough in for a week back
        var yesterday = Poke(at: month - 30 * hour), old = Poke(at: month - 8 * 24 * hour)
        check(Room.deliverPoke(&yesterday, lastPokeAt: -1, now: month) && yesterday.missed && !Room.deliverPoke(&old, lastPokeAt: -1, now: month), "missed poke: a week's are shown, older ones dropped")
        var undated = Poke(at: 0)
        check(!Room.deliverPoke(&undated, lastPokeAt: -1, now: now), "missed poke: no time is dropped")
        var live = Poke(at: now)
        check(Room.deliverPoke(&live, lastPokeAt: 5, now: now) && !live.missed, "poke: a new one while connected is live")
        var offline = Poke(at: now - hour)
        check(Room.deliverPoke(&offline, lastPokeAt: 5, now: now) && offline.missed, "poke: one that waited out a dropped connection is marked missed")
        var again = Poke(at: 5)
        check(!Room.deliverPoke(&again, lastPokeAt: 5, now: now), "poke: the same one twice is shown once")
        // The same words as Windows (Room.MissedNote), in the Mac's own time zone.
        var parts = DateComponents(); parts.year = 2026; parts.month = 11; parts.day = 19; parts.hour = 10
        let morning = Calendar.current.date(from: parts)!
        let offsets: [TimeInterval] = [-1200, -10800, -45000, -259200] // 20 minutes, 3 hours, 12½ hours, 3 days before
        let whens = offsets.map { Room.missedNote(Int64(morning.addingTimeInterval($0).timeIntervalSince1970 * 1000), now: morning) }
        check(whens == ["20분 전에 왔었어요", "3시간 전에 왔었어요", "어제 21:30에 왔었어요", "11/16 10:00에 왔었어요"], "missed poke: says when it came (\(whens.joined(separator: ", ")))")

        let latest = Room.latest(members)
        check(Room.seatText(members[1], here: Room.isHere(members[1], latest)) == "수학\n32분째 공부 중", "seat: studying text")
        check(Room.seatText(members[2], here: Room.isHere(members[2], latest)) == "공부 · 1시간 5분\n잠깐 쉬는 중", "seat: paused text")
        check(Room.seatText(members[4], here: Room.isHere(members[4], latest), now: now) == "3분째 노는 중", "seat: gone quiet reads as away")
        check(Room.awayText(Member(id: "x", name: "x", subject: "", state: "off", minutes: 5 * 60, updated: 1), now: 1 + 3 * 3_600_000) == "8시간째 노는 중" && Room.awayText(Member(id: "x", name: "x", subject: "", state: "off", minutes: 0, updated: 1), now: 1 + 200 * 3_600_000) == "200시간째 노는 중" && Room.awayText(m("x", "x", "off", 59 * 60_000), now: now) == "59분째 노는 중", "away: minutes under an hour, then always hours, counting time before the app was reopened")
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let studied = [Segment(start: day, end: day.addingTimeInterval(3600), subject: "a"), Segment(start: day.addingTimeInterval(7200), end: day.addingTimeInterval(10800), subject: "b")]
        check(Records.minutesSinceLast(studied, now: day.addingTimeInterval(10800 + 5400)) == 90 && Records.minutesSinceLast([], now: day) == 0 && Records.minutesSinceLast(studied, now: day.addingTimeInterval(30 * 86400)) == 10080, "away: counted from the end of the last session, up to the room's limit")
        check(Room.pokeMessage(members[1], here: true) == "화이팅 !" && Room.pokeMessage(members[2], here: true) == "일어나 !" &&
              Room.pokeMessage(members[3], here: Room.isHere(members[3], latest)) == "같이 공부하자 !", "poke: message follows their state")

        // Invites, looks and names.
        let key = "AIza" + String(repeating: "x", count: 35)
        let pasted = Invite.parse(" https://pet-1-default-rtdb.asia-southeast1.firebasedatabase.app/rooms/abcdefghij0123456789?key=\(key) ")
        check(pasted?.code == "https://pet-1-default-rtdb.asia-southeast1.firebasedatabase.app/rooms/abcdefghij0123456789?key=\(key)",
              "invite: a pasted invite is accepted")
        check(Invite.parse("https://pet-1.firebaseio.com/rooms/abcdefghij0123456789") == nil, "invite: a real database needs a key")
        check(Invite.parse("http://127.0.0.1:8790/rooms/abcdefghij0123456789")?.code == "http://127.0.0.1:8790/rooms/abcdefghij0123456789",
              "invite: plain http on this machine needs no key")
        check(Invite.parse("http://example.com/rooms/abcdefghij0123456789?key=\(key)") == nil, "invite: plain http elsewhere is refused")
        check(Invite.parse("https://example.com/rooms/short?key=\(key)") == nil, "invite: a short room id is refused")
        check(Invite.parse("https://example.com/rooms/ABCDEFGHIJ0123456789?key=\(key)") == nil, "invite: uppercase room id is refused")
        check(Invite.parse("https://example.com/rooms/abcdefghij0123456789?key=nope") == nil, "invite: a malformed key is refused")
        check(pasted?.url("rooms/x", "a+b/c") == "https://pet-1-default-rtdb.asia-southeast1.firebasedatabase.app/rooms/x.json?auth=a%2Bb%2Fc",
              "invite: the token is escaped in the URL")
        let id = Room.randomId(12)
        check(id.count == 12 && id.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber) }, "id: 12 lowercase letters and digits")
        check(Room.cleanName(" 민\t지 ") == "민지" && Room.cleanName(String(repeating: "가", count: 20)).count == Room.maxNameLength, "name: cleaned and cut")
        check(Room.cleanName("다른\u{3000}사람한테\u{3000}넣을거냐고？ ｈｉ！", max: 20) == "다른 사람한테 넣을거냐고? hi!" && Room.cleanName("ㅋㅋ 고마워～", max: 20) == "ㅋㅋ 고마워~", "text: the IME's full-width spaces and signs are sent as plain ones, Hangul as it is")
        check(Look.parse("g213402", girl: false).code == "g213402" && Look.parse("b219999", girl: false).code == "b210913",
              "look: codes round-trip; boys' bottoms fold to trousers")
        check(Look.parse("nonsense", girl: true) == Look(girl: true, 0, 0, 2, 2, 0, 0), "look: a bad code is the plain look")
    }

    private static func checkSprites() {
        for i in 0..<24 {
            let look = Look(girl: i % 2 == 1, i / 2 % Look.hairStyles, i % Look.hairColors, i % Look.tops, (i * 3) % 10, i % 8, i % 6).withExtras("\(i % 4)\(i % 4)\(i % 3)\(i % 4)\(i % 2)\(i % 4)\(i % 4)")
            for grid in Sprites.grids(look) {
                check(grid.allSatisfy { $0.count == grid[0].count }, "sprite: ragged grid starting \(grid[0])")
                check(grid.allSatisfy { $0.allSatisfy(Sprites.isKnownColor) }, "sprite: unknown colour in grid starting \(grid[0])")
            }
            for pose in Sprites.Pose.allCases {
                // Moments stop while a visitor taps, so only writing and dozing pets jump.
                let tapped = [Sprites.Pose.writeA, .writeB, .dozeA, .dozeB].contains(pose)
                for layer in Sprites.compose(pose, look, alert: tapped, lift: tapped ? 1 : 0) + Sprites.compose(pose, look) {
                    check(layer.x >= 0 && layer.y >= 0 && layer.x + layer.grid[0].count <= Sprites.width && layer.y + layer.grid.count <= Sprites.height,
                          "sprite: \(pose) (\(look.code)) has a layer off the canvas at \(layer.x),\(layer.y)")
                }
            }
        }
    }

    // ---- Network --------------------------------------------------------------------

    /// Runs async work to the end while keeping the main run loop (and so room events) going.
    private final class Outcome<T>: @unchecked Sendable {
        var value: T?
        var error: Error?
        var done = false
    }

    private static func finish<T>(_ work: @escaping @Sendable () async throws -> T) -> T? {
        let outcome = Outcome<T>()
        Task.detached {
            do { outcome.value = try await work() } catch { outcome.error = error }
            outcome.done = true
        }
        _ = waitFor { outcome.done }
        if let error = outcome.error { check(false, "network: \(describe(error))") }
        return outcome.value
    }

    /// Two friends of one nickname, told apart only by their accounts.
    /// The whole menu (Windows: MenuSelfTest): the catalogue, finding, favourites, and that looking around opens nothing.
    private static func wholeMenu(_ out: URL) {
        let front = (0..<Features.groups.count).map { g in Features.all.filter { $0.group == g }.prefix(Features.front) }
        check(Features.groups.count == 6 && front.allSatisfy { $0.count == 3 && $0.allSatisfy { $0.when.isEmpty && !$0.owner && !$0.isSwitch } }, "menu: six groups, three shortcuts each that never hide")
        check(Set(Features.all.map { $0.id }).count == Features.all.count && Features.all.filter { $0.game >= 0 }.count == DuelGame.GAMES, "menu: every destination once, all the games among them")
        func hits(_ words: String, owner: Bool = true) -> [String] { Features.search(words) { owner || !$0.owner }.map { $0.id } }
        for (words, ids) in [("자리", ["classroom", "seats"]), ("모자", ["look", "petdress"]), ("백업", ["link", "csv"]), ("이름 바꾸기", ["name", "petname"]), ("전적", ["scores"]), ("코드", ["join", "code", "link"]), ("사진", ["selfphoto", "friendphoto", "album"])] {
            let found = hits(words); check(ids.allSatisfy { found.contains($0) }, "search: \(words) finds \(ids) (\(found))")
        }
        for i in 0..<DuelGame.GAMES {
            let name = DuelGame.TITLES[i]
            check(hits(name).first == "game\(i)" && hits(name.replacingOccurrences(of: " ", with: "")).first == "game\(i)", "search: \(name) by name, with or without spaces")
        }
        check(hits("메시지 내역").contains("log") && !hits("메시지 내역", owner: false).contains("log") && hits("없는기능이름").isEmpty, "search: the owner's rooms only for owners, nothing for nonsense")

        let keys = ["menuPins.local", "menuPins.acc-a", "menuPins.acc-b"]
        defer { for key in keys { try? Settings.set(key, "") } }
        for key in keys { try? Settings.set(key, "") }
        try? Features.pin("", "log", true); try? Features.pin("", "duel", true)
        check(Features.pins("acc-a") == ["log", "duel"] && Features.pins("").isEmpty && Features.pins("acc-b").isEmpty, "pins: what was pinned before joining goes to the first account only")
        try? Features.pin("acc-a", "duel", false); try? Features.pin("acc-a", "log", false); try? Features.pin("", "stats", true)
        check(Features.pins("acc-a").isEmpty && Features.pins("") == ["stats"], "pins: emptied stays empty")

        var opened: [String] = [], owner = true, host = MenuHost()
        host.status = { "수학 공부 중 · 42분" }; host.account = { "acc-b" }
        host.shown = { (!$0.owner || owner) && ["", "room", "pet"].contains($0.when) }
        host.state = { ["quiet": "꺼짐", "focus": "켜짐", "notes": "2장 안 읽음"][$0] ?? "" }
        host.open = { opened.append($0) }
        host.friends = { [(id: "a", name: "가람", status: "공부 중"), (id: "b", name: "이름이 아주 긴 친구 다온", status: "3시간째 노는 중")] }
        host.friend = { id in [MenuRow(id: "x", title: "3분 채팅 신청", run: { opened.append("chat:" + id) })] }
        host.friendPhoto = { opened.append("photo:" + $0) }
        let menu = MenuWindow(host)
        func shot(_ name: String) { menu.contentView?.layoutSubtreeIfNeeded(); save(capture(menu.contentView!), out, name) }
        func has(_ id: String) -> Bool { menu.buttons.contains { $0.identifier?.rawValue == id } }
        menu.home(); shot("menu-front.png")
        for id in ["manager", "duel", "game8", "notes"] { try? Features.pin("acc-b", id, true) }
        menu.refresh(); shot("menu-pins.png")
        check(has("pin:manager") && has("pin:duel"), "menu: favourites stand on the front")
        owner = false; menu.refresh(); check(!has("pin:manager"), "menu: an owner's favourite hides with the right")
        if let log = Features.find("log") { menu.press(log); check(opened.isEmpty, "menu: an owner's place no longer opens") }
        if let photo = Features.find("friendphoto") { menu.press(photo) }
        check(menu.page == "friendphoto" && menu.rows.count == 2, "menu: 친구와 사진 찍기 asks who first"); shot("menu-friendphoto.png")
        menu.goBack(); check(menu.page == "", "menu: back to where it was")
        if let alarm = Features.find("alarm") { menu.press(alarm) }
        check(menu.page == "alarm" && menu.rows.count == 2, "menu: 알림 holds both switches"); shot("menu-alarm.png")
        check(opened.isEmpty, "menu: looking around opened nothing (\(opened))")
        for (width, name) in [(500, "menu-500.png"), (320, "menu-320.png")] as [(CGFloat, String)] {
            menu.home(); menu.setContentSize(NSSize(width: width, height: 560)); shot(name)
            check(menu.buttons.allSatisfy { b in b.superview.map { b.frame.maxX <= $0.bounds.width + 1 } ?? true }, "menu: nothing sticks out at \(Int(width))")
        }
        menu.close()
        check(HelpWindow.sections().flatMap { HelpWindow.doors($0.1) }.allSatisfy { Features.find($0.id) != nil } && !HelpWindow.sections().flatMap { HelpWindow.doors($0.1) }.isEmpty, "help: every door leads somewhere")
    }

    private static var ownerLines: [Room.LogEntry] {
        let now = Int64(Date().timeIntervalSince1970 * 1000), day: Int64 = 86_400_000
        return [Room.LogEntry(at: now - 29 * day, from: "friendaabbbb", name: "민지", to: "me0000000000", toName: "나", message: "스무아흐레", typed: true),
                Room.LogEntry(at: now - day, from: "friendaaaaaa", name: "민지", to: "me0000000000", toName: "나", message: "안녕", typed: true)]
    }
    private static func waitFor(_ condition: () -> Bool) -> Bool {
        let until = Date().addingTimeInterval(15)
        while Date() < until {
            if condition() { return true }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        return condition()
    }

    /// A friend asks to join, waits, is let in, and pokes the owner; the owner leaves.
    private static func checkNetwork(_ code: String, _ out: URL) {
        guard let base = Invite.parse(code), base.key.isEmpty else {
            check(false, "network: needs a local test server invite, got \(code)")
            return
        }
        let invite = Invite(database: base.database, roomId: Room.randomId(20), key: "")
        let owner = Room.randomId(12), friend = Room.randomId(12)
        func ownerWrites(_ method: String, _ path: String, _ body: Any?) {
            let data = body.flatMap(Room.json)
            _ = finish { try await Room.call(method, invite.url(path, ""), data) }
        }
        // What the Windows owner does on creating the room.
        ownerWrites("PUT", "rooms/\(invite.roomId)/owner", owner)
        ownerWrites("PUT", "rooms/\(invite.roomId)/approved/\(owner)", true)

        _ = finish { try await Room.request(invite, me: friend, token: "", ["name": "다라", "realName": "김다라", "referrer": "가나",
                                                                         "look": "boy", "style": "b120310", "at": Room.serverTime]) }
        check(finish { try await Room.check(invite, me: friend, token: "") } == .waiting, "network: the friend waits for approval")
        let request = finish { try await Room.call("GET", invite.url("requests/\(invite.roomId)/\(friend)", ""), nil) } ?? ""
        check(request.contains("\"realName\":\"김다라\"") && request.contains("\"referrer\":\"가나\"") && request.contains("\"at\":"),
              "network: the request carries what the owner's card shows: \(request)")
        _ = finish { try await Room.cancelRequest(invite, me: friend, token: "") }
        check(finish { try await Room.check(invite, me: friend, token: "") } == .rejected, "network: a withdrawn request reads as not waiting")
        _ = finish { try await Room.request(invite, me: friend, token: "", ["name": "다라", "realName": "김다라", "referrer": "가나",
                                                                         "look": "boy", "style": "b120310", "at": Room.serverTime]) }
        // What the Windows owner does on 승인.
        ownerWrites("PUT", "rooms/\(invite.roomId)/approved/\(friend)", true)
        ownerWrites("DELETE", "requests/\(invite.roomId)/\(friend)", nil)
        check(finish { try await Room.check(invite, me: friend, token: "") } == .approved, "network: the friend is let in")

        let a = Room(invite: invite, me: owner, token: { "" })
        let b = Room(invite: invite, me: friend, token: { "" })
        var seenByB: [Member]?
        var aReady = false
        var pokeAtA: Poke?
        a.changed = { _ in aReady = true }
        a.poked = { pokeAtA = $0 }
        b.changed = { seenByB = $0 }
        let deskPet = Animal(kind: 2, design: 1, name: "콩이", fedAt: Int64(Date().timeIntervalSince1970) - 60, hat: 1, desk: [0, 0, 0, 0])
        a.publish(["name": "가나", "look": "girl", "style": "g213402", "state": "studying", "subject": "영어", "minutes": 5, "updated": Room.serverTime, "desk": 15, "pet": deskPet.data()])
        b.publish(["name": "다라", "look": "boy", "style": "b120310", "state": "paused", "subject": "수학", "minutes": 12, "updated": Room.serverTime])
        check(waitFor { seenByB?.contains { $0.id == owner && $0.name == "가나" && $0.state == "studying" && $0.look.code == "g213402" && $0.updated > 0 } == true },
              "network: B should see A studying (A: \(a.error) B: \(b.error))")
        check(waitFor { seenByB?.contains { $0.id == owner && $0.drink == .soju && $0.laptop } == true },
              "network: B should see A's soju and laptop, which needs the rules allowing desks/ (A: \(a.error))")
        check(waitFor { seenByB?.first { $0.id == owner }?.animal?.code == deskPet.code }, "network: B should see A's desk pet, dressed only up close (A: \(a.error))")
        check(seenByB?.first { $0.id == friend }?.animal == nil, "network: no pet published, none drawn")
        check(waitFor { aReady }, "network: A should get its first snapshot")
        b.poke(owner, ["from": friend, "name": "다라", "look": "boy", "style": "b120310", "message": "일어나 !", "at": Room.serverTime])
        check(waitFor { pokeAtA != nil }, "network: A should be poked (B: \(b.error))")
        check(pokeAtA?.from == friend && pokeAtA?.message == "일어나 !" && pokeAtA?.look.code == "b120310", "network: the poke arrives intact")
        // Notes each get their own entry: two in a row both reach A, once each. The owner's D-day for the room arrives too.
        var notesAtA: [Poke] = []
        a.poked = { poke in if FriendInteractions.isNote(poke.message) { notesAtA.append(poke) } else { pokeAtA = poke } }
        for line in ["첫 쪽지", "둘째 쪽지"] { b.leaveNote(owner, ["from": friend, "name": "다라", "look": "boy", "style": "b120310", "message": FriendInteractions.noteMark + line, "at": Room.serverTime]) }
        b.flush()
        check(waitFor { notesAtA.count >= 2 } && Set(notesAtA.map { FriendInteractions.noteText($0.message) }) == ["첫 쪽지", "둘째 쪽지"] && notesAtA.count == 2, "notes: two notes in a row both arrive, once each (\(notesAtA.map { $0.message }))")

        // What the Windows owner does on naming the room and moving the friend to another one.
        ownerWrites("PUT", "rooms/\(invite.roomId)/name", "1반")
        check(waitFor { b.name == "1반" }, "network: the room's name arrives (\(b.name))")
        var movedTo: [String] = []
        b.moved = { movedTo.append($0) }
        let other = Room.randomId(20)
        ownerWrites("PUT", "seats/\(friend)", invite.roomId) // seated where I already am: stay
        ownerWrites("PUT", "seats/\(friend)", other)
        check(waitFor { movedTo == [other] }, "network: being seated in another room is noticed, once: \(movedTo)")
        check(Invite.parse(invite.code)?.withRoom(other).code == "\(invite.database)/rooms/\(other)", "invite: same database, other room")

        // The room as the Mac app wrote it, with one poke left waiting, for the Windows app to read.
        b.poke("macselftest0", ["from": friend, "name": "다라", "look": "boy", "style": "b120310", "message": "화이팅 !", "at": Room.serverTime])
        b.flush()
        a.flush()
        if let text = finish({ try await Room.call("GET", invite.url("rooms/\(invite.roomId)", ""), nil) }) {
            try? text.write(to: out.appendingPathComponent("room.json"), atomically: true, encoding: .utf8)
        }

        a.leave()
        a.flush()
        check(waitFor { seenByB != nil && !seenByB!.contains { $0.id == owner && $0.state != "off" } }, "network: B should see A leave")
        b.leave()
        b.flush()
        a.dispose()
        b.dispose()
    }

    // ---- Pictures -------------------------------------------------------------------

    /// Draws into an sRGB bitmap one pixel per point, top-left origin, so the pixel art can
    /// be compared with the Windows app's pictures pixel for pixel.
    static func render(_ size: NSSize, _ draw: () -> Void) -> NSBitmapImageRep {
        let cg = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        cg.translateBy(x: 0, y: size.height)
        cg.scaleBy(x: 1, y: -1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
        draw()
        NSGraphicsContext.restoreGraphicsState()
        return NSBitmapImageRep(cgImage: cg.makeImage()!)
    }

    private static func capture(_ view: NSView, background: NSColor = PixelTheme.paper) -> NSBitmapImageRep {
        view.layoutSubtreeIfNeeded()
        // Twice the points, as a Retina screen shows it: the runner's own screen is not one.
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width) * 2, pixelsHigh: Int(view.bounds.height) * 2, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: rep)
        // A content view may be clear; include the window's backing colour.
        let cg = CGContext(data: nil, width: rep.pixelsWide, height: rep.pixelsHigh, bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let rect = CGRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh)
        cg.setFillColor(background.usingColorSpace(.deviceRGB)!.cgColor)
        cg.fill(rect)
        cg.draw(rep.cgImage!, in: rect)
        return NSBitmapImageRep(cgImage: cg.makeImage()!)
    }

    private static func save(_ rep: NSBitmapImageRep, _ out: URL, _ name: String) {
        try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name))
    }

    private static func checkCloseUp(_ crowd: [CloseUpPerson], _ out: URL) {
        let c = Customization.legacy(crowd[1].look)
        c.slots["theme"]!.value = 3; c.slots["lights"] = Customization.Choice(enabled:true,value:1)
        let bg = CloseUpPerson.background(crowd[1].look.withCustomization(c),6,2)
        let mate = Member(name:"민지",backdrop:bg,feeling:6)
        var host = CloseUpPerson.host(mate); host.pets = crowd[1].pets
        check(host.look.customization?.value("theme") == 3 && host.scene == 6 && host.frame == 2 && bg["hair"] == nil && bg["wall"] == nil &&
              CloseUpPerson.host(Member()).look.customization?.value("theme") == 0,"visit: separate backdrop and legacy default")
        check(CloseUp.person(0.6,0,0).pose == .wave && CloseUp.person(0.6,1,0).pose == .stand &&
              CloseUp.person(5.5,1,3).x == 0.61 && CloseUp.pet(4.25,1,3,0.4).frame == "actA" &&
              CloseUp.pet(22.7,0,1,0.11).frame == "happy" && CloseUp.pet(36,1,3,0.4).frame == "sleepA","visit: greeting, pets and walking together")
        let window = CloseUpWindow(crowd[0],host) {}, stage = window.stage
        func shoot(_ window: NSWindow, _ name: String) { window.orderFront(nil); save(capture(window.contentView!), out, name); window.orderOut(nil) }
        for (t, name) in [(2.0,"stand"),(4.5,"meet"),(5.6,"greet"),(15.0,"chase"),(22.0,"call")] { stage.skip(t - stage.seconds); shoot(window,"close-up-\(name).png") }
        if let friend = stage.find(1) { stage.press(friend) }
        check(stage.said == "민지 : 왔어?" && window.owner == 1, "visit: first greeting at the friend's")
        if let pet = stage.find(2) { stage.press(pet) }
        stage.skip(0.6); shoot(window,"close-up-press.png")
        check(stage.said.hasSuffix(crowd[0].pets[0].sound), "visit: a pet answers a pat")
        window.switchRoom(); stage.skip(5); shoot(window,"close-up-home.png")
        check(window.owner == 0 && stage.find(1) != nil,"visit: switch rooms and keep the friend")
        window.switchRoom(); check(window.owner == 1,"visit: switch back")
        let booth = PhotoBooth([crowd[0],host])
        shoot(booth,"visit-booth.png")
        if let image = booth.printImage { save(image,out,"visit-print.png") }
        check(booth.printImage?.pixelsWide == 864 && booth.printImage?.pixelsHigh == 2160 &&
              (0..<4).allSatisfy { PhotoBooth.cutAt(432,CGFloat(270+$0*474)) == $0 } &&
              PhotoBooth.cutAt(432,500) == nil && PhotoBooth.cutAt(432,2000) == nil, "booth: four selectable portraits, gaps and names outside")
        let options = booth.openPicker(2)
        shoot(booth,"visit-poses.png")
        check(options.count == 24, "booth: 24 friend poses")
        options.first { $0.title == "선글라스" }?.performClick(nil)
        check(booth.poses == [0,1,23,2], "booth: pick one pose by name")
        booth.openPicker(2).first { $0.title == "장난꾸러기" }?.performClick(nil)
        booth.changePose(2); booth.nextFrame()
        let picked = booth.poses
        booth.selectMode(1)
        shoot(booth,"visit-couple-booth.png")
        if let image = booth.printImage { save(image,out,"visit-couple.png") }
        check(booth.poses == [8,9,10,11] && booth.frameIndex == 3, "booth: couple starts with its own portraits and frame")
        booth.changePose(0); booth.selectMode(0)
        check(picked == [0,1,5,2] && picked == booth.poses && booth.frameIndex == 1, "booth: switching modes preserves edits")
        // 꾸미기 ▸ 사진 찍기 (2.2): four cuts alone, a 3:4 profile photo, and pets in or out (Windows: the same checks).
        let solo = PhotoBooth([crowd[0]])
        shoot(solo,"booth-solo.png")
        if let image = solo.printImage { save(image,out,"booth-solo-print.png") }
        check(solo.printImage?.pixelsWide == 864 && solo.printImage?.pixelsHigh == 2160 && solo.poses.count == 4 && !solo.profile, "booth: alone, four cuts")
        solo.selectMode(1)
        shoot(solo,"booth-profile.png")
        let withPet = solo.printImage
        if let withPet { save(withPet,out,"booth-profile-print.png") }
        solo.showPets(false)
        if let plain = solo.printImage { save(plain,out,"booth-profile-nopet.png") }
        var differ = 0
        if let a = withPet, let b = solo.printImage {
            for y in stride(from:0,to:1152,by:6) { for x in stride(from:0,to:864,by:6) where a.colorAt(x:x,y:y) != b.colorAt(x:x,y:y) { differ += 1 } }
        }
        check(solo.printImage?.pixelsHigh == PhotoBooth.profileHeight && solo.profile && solo.poses.count == 1 && differ > 100, "booth: a profile photo, pets can be left out (\(differ))")
        solo.changePose(0); solo.selectMode(0)
        check(solo.poses == [0,1,13,15], "booth: alone, the profile pose is its own")
        solo.openPicker(0); shoot(solo,"booth-solo-poses.png")
        let santa = Customization.legacy(crowd[0].look)
        santa.slots["hat"] = Customization.Choice(enabled:true,value:13)
        santa.slots["top"] = Customization.Choice(enabled:true,value:16)
        let santaBooth = PhotoBooth([CloseUpPerson(name:"포비",look:santa.legacyLook(crowd[0].look),pets:crowd[0].pets)])
        santaBooth.selectMode(1)
        if let pic = santaBooth.printImage {
            save(pic,out,"booth-profile-santa.png")
            let c = pic.colorAt(x:432,y:PhotoBooth.profileHeight-36)?.usingColorSpace(.sRGB)
            check((c?.redComponent ?? 1) < 0.96 || (c?.greenComponent ?? 1) < 0.96 || (c?.blueComponent ?? 1) < 0.96, "booth: santa hem doesn't stretch white to the bottom")
        }
        let tall = Customization.legacy(host.look)
        tall.slots["hat"] = Customization.Choice(enabled:true,value:40)
        let tallBooth = PhotoBooth([CloseUpPerson(name:"가나다라마바사아자차카타",look:tall.legacyLook(host.look)),
                                    CloseUpPerson(name:"민지",look:host.look)])
        tallBooth.changePose(0); tallBooth.nextFrame()
        if let image = tallBooth.printImage { save(image,out,"visit-hat.png") }
        let classroom = PetWindow(), gift = GiftWindow(classroom,mate,balance:{500}) { _ in "" }; shoot(gift,"visit-gift.png")
        // A card shows the thing it sells: no two of a kind look the same.
        var pictures = [String: [Data: String]](), same = [String]()
        for item in GiftBox.items.values.sorted(by: { $0.key < $1.key }) {
            let image = GiftWindow.picture(item, mate.look, mate.animal, classroom)
            let png = render(image.size) { image.draw(in: NSRect(origin: .zero, size: image.size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil) }.representation(using: .png, properties: [:])!
            if let other = pictures[item.slot]?[png] { same.append(other + "=" + item.title) }
            pictures[item.slot, default: [:]][png] = item.title
        }
        check(same.isEmpty, "gift: every card's picture is its own (\(same.joined(separator: "; ")))")
        for part in ["pet_hat","pet_bowl","pet_furn","outer","fx"] { gift.browse(part); shoot(gift,"visit-gift-\(part).png") }
        let parcel = GiftBox.pack("room","a","b","민지","box",["top1","hat2"],0)
        check(parcel.count == 5 && parcel["giftBoxes/b/received/top1"] != nil && GiftBox.total(["b":["top1":"box","hat2":"box"]]) == 400 &&
              LookShop.spent(LookShop.merge("~top1","~top1,~hat2")) == 0,"gifts: paired receipts, only sender spends")
    }

    /// The feelings: their timing beside the study moments, the diary, the window that asks, and the records page (Windows: CheckFeelings).
    private static func checkFeelings(_ out: URL) {
        let clock = Array(0..<4800)
        check(Feelings.all.count == 12 && Feelings.all.enumerated().allSatisfy { i, f in f.id == i + 1 && f.lines.count == 6 && f.faces.count == 3 && f.lines.allSatisfy { $0.count <= 20 } } && Feelings.find(0) == nil && Feelings.find(99) == nil,
              "feelings: twelve, each with lines and faces")
        check(clock.filter { Feelings.face($0, 7) > 0 }.count == 960 && !clock.contains { Feelings.face($0, 7) > 0 && Routine.studyMoment($0, seed: 7) > 0 }, "feelings: my own face four fifths of the time, never over a study moment")
        check(clock.allSatisfy { Feelings.flaring($0, 7) ? Feelings.face($0, 7) > 0 : Feelings.line(3, $0, 7).isEmpty } && Set(clock.map { Feelings.face($0, 7) }).count == 4 && Set(clock.map { Feelings.line(3, $0, 7) }).count == 7,
              "feelings: all faces and all lines take turns, lines only with the burst")
        let file = Records.folder.appendingPathComponent("feelings.csv"), now = Date()
        try? FileManager.default.removeItem(at: file)
        for (ago, subject, id) in [(7200.0, "수학, 문제", 1), (3600, "영어", 6), (0, "영어", 6), (0, "영어", 0)] { try? Feelings.write(now.addingTimeInterval(-ago), subject, id) }
        if let text = try? String(contentsOf: file, encoding: .utf8) { try? (text + "엉뚱한 줄\r\n").write(to: file, atomically: true, encoding: .utf8) }
        let diary = Feelings.diary()
        check(diary.count == 3 && diary.first?.feeling.id == 6 && diary.last?.subject == "수학  문제" && diary.last?.feeling.id == 1, "feelings: the diary reads back newest first, skipping what it can't read")
        for i in 1...12 { for _ in stride(from: i, to: 14, by: 3) { try? Feelings.write(now.addingTimeInterval(Double(-i * 60)), "행정법", i) } }
        let stats = StatsWindow(segments: [], closed: { [] }, edit: { _, _ in })
        stats.tabs.selectTabViewItem(at: 4); save(capture(stats.contentView!), out, "stats-feelings.png")
        for (look, name) in [(Look(girl: true, 2, 0, 3, 2, 0, 1), "feeling-window.png"), (Look.parse("", girl: false), "feeling-window-boy.png")] {
            let ask = FeelingWindow(look, subject: "수학")
            save(capture(ask.contentView!), out, name)
            check(ask.contentView!.subviews.filter { $0 is FeelingCard }.count == 12 && ask.contentView!.subviews.contains { ($0 as? ClosureButton)?.title == "건너뛰기" }, "feelings: twelve cards and a way past them")
        }
        let bubbles = Array(Customization.categories.first { $0.key == "bubble" }!.values), plain = Look(girl: true, 2, 0, 3, 2, 0, 1)
        save(render(NSSize(width: 6 * 190, height: CGFloat((bubbles.count + 5) / 6 * 120))) { // every bubble, big enough to judge its edge
            for (at, value) in bubbles.enumerated() {
                let c = Customization.legacy(plain); c.slots["bubble"] = Customization.Choice(enabled: value > 0, value: value)
                PetWindow.drawDisplayStyle("bubble", look: c.legacyLook(plain), in: NSRect(x: CGFloat(at % 6 * 190), y: CGFloat(at / 6 * 120), width: 190, height: 120))
            }
        }, out, "bubbles.png")
        try? FileManager.default.removeItem(at: file)
    }

    /// The desk pets (2026-12-05), as AnimalSelfTest.cs: the frame rules every platform shares, hunger, stars,
    /// what the room carries, and pictures of the desk and the pet room to look at.
    private static func checkAnimals(_ out: URL) {
        func frame(_ t: Double, seed: Int = 0, mode: Int = 0, fed: Double = 999, pat: Double = 999, hungry: Bool = false, focus: Bool = false) -> String {
            Animal.frame(t, seed: seed, mode: mode, sinceFed: fed, sincePat: pat, hungry: hungry, focus: focus)
        }
        func pose(_ t: Double, mode: Int = 0, fed: Double = 999, pat: Double = 999, hungry: Bool = false, focus: Bool = false) -> (frame: String, dx: Int, left: Bool) {
            Animal.pose(t, seed: 0, mode: mode, sinceFed: fed, sincePat: pat, hungry: hungry, focus: focus)
        }
        check(["walkA", "walkB"].contains(frame(100, mode: 2)), "pet: walks along with me")
        check(frame(100, fed: 1, hungry: true).hasPrefix("eat"), "pet: eats right after a meal, even if it was hungry")
        check(frame(100, pat: 0.5) == "happy", "pet: a pat makes it happy")
        check(frame(100, mode: 1, hungry: true).hasPrefix("sleep"), "pet: sleeps while I rest")
        check(frame(100, hungry: true) == "lie", "pet: lies down when hungry")
        let quarters = (0..<4 * 120).map { Double($0) / 4 }
        check(quarters.allSatisfy { ["sit", "blink"].contains(frame($0, seed: 3, focus: true)) }, "pet: no tricks in focus mode")
        check(quarters.contains { frame($0, seed: 3).hasPrefix("act") }, "pet: does its trick within two minutes")
        // Strolls: out 4 s, a second there facing me, back 4 s, every 80 s; never asleep, hungry, eating or in focus mode.
        func stroll(_ t: Double) -> [Int] { let s = Animal.stroll(t, seed: 0); return [s.dx, s.walking ? 1 : 0, s.left ? 1 : 0] }
        check(stroll(0) == [0, 1, 1] && stroll(2) == [-6, 1, 1] && stroll(4.5) == [-12, 0, 0] && stroll(7) == [-6, 1, 0] && stroll(20) == [0, 0, 0] && stroll(-78) == [-6, 1, 1], "pet: strolls the same on every screen")
        let day = (0..<4 * 80).map { Double($0) / 4 }
        check(day.contains { pose($0).frame.hasPrefix("walk") && pose($0).left } && day.contains { pose($0).frame.hasPrefix("walk") && !pose($0).left }, "pet: walks off and back")
        check(day.allSatisfy { pose($0, focus: true).dx == 0 && pose($0, hungry: true).dx == 0 && pose($0, mode: 1).dx == 0 && pose($0, fed: 1).dx == 0 }, "pet: no strolls in focus mode, hungry, asleep or eating")
        let patted = pose(2, pat: 0.5)
        check(patted.frame == "happy" && patted.dx == -6 && !patted.left, "pet: a pat stops it where it is")
        // A pat's hearts (Windows matches): the big one pops from small, two small ones float off its sides, all gone at 1.5 s.
        func hearts(_ s: Double) -> [[Int]] { Animal.patHearts(s).map { [$0.x, $0.y, $0.big ? 1 : 0] } }
        check(hearts(0) == [[0, 0, 0]] && hearts(0.6) == [[0, -1, 1], [-6, -1, 0], [5, 1, 0]] && hearts(1.5).isEmpty && hearts(-0.1).isEmpty, "pet: a pat sends up its hearts the same on every screen")
        // Each kind walks its own way (2026-12-06): a rabbit leaps, a chick and a duck bob; a cat glides.
        let rabbit = AnimalArt.kinds.firstIndex { $0.key == "rabbit" } ?? 0
        check(AnimalArt.kinds[rabbit].gait["walkB"].map { [$0.x, $0.y] } == [1, 3] && AnimalArt.kinds.first { $0.key == "cat" }?.gait.isEmpty == true
              && AnimalArt.layers(Animal(kind: rabbit), "walkB").first?.y == -3, "pet: a rabbit hops as it walks")
        let names = ["sit", "blink", "actA", "actB", "happy", "lie", "sleepA", "sleepB", "walkA", "walkB", "eatA", "eatB"]
        check(AnimalArt.kinds.allSatisfy { k in names.allSatisfy { k.frames[$0] != nil && k.head[$0] != nil && k.neck[$0] != nil } }, "pet: every kind has every frame and its anchors")
        check(AnimalArt.kinds.count == 9 && AnimalArt.kinds.allSatisfy { $0.designs.count >= 3 } && AnimalArt.kinds[0].designs.count == 6 && AnimalPortrait.kinds.count == 9, "pet: nine kinds (six cat coats incl. odd-eye and the rare one), all drawn up close")
        check(AnimalArt.items.count >= 241 && AnimalArt.treats.count >= 14 && AnimalArt.treats.allSatisfy { !$0.lines.isEmpty && !$0.reaction.isEmpty }, "pet: expanded wardrobe (241+ items) and fourteen expressive treats")
        check(AnimalArt.items.filter { $0.slot == "house" }.allSatisfy { $0.grid.isEmpty } && AnimalArt.items.contains { $0.slot == "house" }, "pet: houses, up close only")

        // Hunger: full under 8 hours, fine to a day, hungry after.
        let fed = Animal()
        check(fed.hunger(7 * 3600) == 0 && fed.hunger(9 * 3600) == 1 && fed.hunger(25 * 3600) == 2 && fed.fullness(48 * 3600) == 0, "pet: hunger by hours since the last meal")

        // Settings and the room carry the same pet; what this version can't draw is dropped.
        let a = Animal(kind: 1, design: 1, name: "뽀|삐", fedAt: 1_765_000_000, hat: 3, neck: 1, bed: 2, bowl: 3, desk: [0, 2, 0, 1])
        func parsed(_ text: String) -> Any? { try? JSONSerialization.jsonObject(with: Data(text.utf8)) }
        func json(_ value: Any) -> Any? { (try? JSONSerialization.data(withJSONObject: value)).flatMap { try? JSONSerialization.jsonObject(with: $0) } }
        let back = Animal.parse(a.code), room = Animal.fromData(json(a.data()))
        check(back?.code == a.code, "pet: settings round trip (a | in the name too)")
        check(room?.code == a.code, "pet: room data round trip")
        check(back?.atDesk.hat == 0 && back?.atDesk.neck == 2 && back?.hat == 3 && room?.desk == a.desk, "pet: the desk outfit is its own")
        check(Animal.parse("1|1|0|3,1,2,3|x")?.desk == [3, 1, 2, 3] && Animal.fromData(parsed(#"{"v":1,"kind":0,"design":0,"wear":{"hat":2}}"#))?.desk[0] == 2,
              "pet: with no desk outfit it wears the same at the desk")
        // The house (v0.10): a fifth value up close only, left out of the code and the room while there is none.
        let housed = a.with("house", 3)
        check(Animal.parse(housed.code)?.house == 3 && Animal.fromData(json(housed.data()))?.house == 3 && housed.atDesk.desk == a.desk, "pet: a house round trip, not at the desk")
        check(a.code.split(separator: "|")[3].split(separator: "/")[0].split(separator: ",").count == 4 && (a.data()["wear"] as? [String: Any])?["house"] == nil, "pet: no house, the code and room data as v0.9 wrote them")
        check(Animal.parse("1|1|0|3,1,2,3,99/0,0,0,0|x")?.house == 0 && Animal.parse("1|1|0|3,1,2,3,1/0,0,0,0|x")?.bowl == 3, "pet: an unknown house is left out; v0.9 reads the first four")
        check(Animal.fromData(parsed(#"{"v":1,"kind":99,"design":0}"#)) == nil, "pet: an unknown kind isn't drawn")
        let odd = Animal.fromData(parsed(#"{"v":1,"kind":0,"design":0,"name":"아주아주긴이름입니다","wear":{"hat":999,"neck":2}}"#))
        check(odd?.hat == 0 && odd?.neck == 2 && odd?.name.utf16.count == Animal.nameLength, "pet: an unknown hat comes off, a long name is cut")
        let members = Room.members(["members": ["a": ["name": "민지"], "b": ["name": "준혁"]], "pets": ["a": json(a.data()) as Any]])
        check(members.first { $0.id == "a" }?.animal?.code == a.code && members.first { $0.id == "b" }?.animal == nil, "pet: a friend's pet from the room; an older friend has none")

        // Stars: every minute studied, less what was bought; never below zero, nothing taken back.
        let treats: [Int: (bought: Int, eaten: Int)] = [1: (2, 1)]
        check(AnimalShop.balance(2000, ["hat3", "neck1"], treats) == 2000 - 600 - 300 - 60, "pet: stars are minutes less purchases")
        check(AnimalShop.balance(100, ["hat3"], treats) == 0, "pet: shortened records show 0 stars, not less")
        check(AnimalShop.balance(500, ["hat3", "neck1"], treats, spentBefore: 960) == 500 && AnimalShop.balance(1000, ["hat3", "neck1", "hat5"], treats, spentBefore: 960) == 1000 - 600,
              "pet: stars from their start: what was bought before costs nothing now")
        try? Settings.set("animalOwn", ""); try? Settings.set("animalTreats", "")
        try? AnimalShop.buy("hat", 3); try? AnimalShop.buy("hat", 3); try? AnimalShop.buyTreat(1); try? AnimalShop.buyTreat(1); try? AnimalShop.eatTreat(1)
        check(Settings.get("animalOwn") == "hat3" && AnimalShop.treatsLeft(1) == 1 && AnimalShop.treatsLeft(2) == 0, "pet: buying twice keeps one; treats bought less eaten")
        let savedSince = Settings.get("animalSince")
        try? Settings.set("animalSince", ""); try? Settings.set("animalOwn", "hat3"); try? Settings.set("animalTreats", "")
        try? AnimalShop.startNow(1_765_000_000); try? AnimalShop.startNow(1_766_000_000)
        let begun = AnimalShop.start()
        check(begun.since == 1_765_000_000 && begun.spentBefore == 600 && AnimalShop.balance(30) == 30, "pet: the stars start once, counting what was already bought as spent")

        do {
            var source = DeviceSync.empty()
            let a = "20261215,3,0,0,5,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0", b = "20261215,1,2,0,7,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0"
            check(Extras.join("arcadeStats",a,b) == "20261215,3,2,0,7,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0" &&
                  Extras.join("arcadeStats","20261214,9,9,9,1,0,0,0,0,0,0,0,4,0,0,0,0,0,0,0",b) == "20261215,1,2,0,7,0,0,0,0,0,0,0,6,0,0,0,0,0,0,0" &&
                  Extras.join("tour","0:1:3:500","") == "0:1:3:500" && Extras.join("tour","0:1:3:500","1:0:5:900") == "1:0:5:900" && Extras.join("scent","2:900","1:500") == "2:900",
                  "profile: a linked device keeps the best game level, every map stamp, the later picnic and the longer scent")
            let old: [String:Any] = ["lookOwn":"~hair1,desk1,top2","petExtra":"6000:500","petOwn":"hat3","pet":"0|0|12|3,0,0,0/3,0,0,0|달이"]
            source["profile"] = old
            let op: [String:Any] = ["type":"play1213","id":"once","account":"sample","at":Int64(1700000000000),
                                    "award":"reset2000","spent":300,"received":["top2":true]]
            let changed = try DeviceSync.transition(source, op)
            let wallet = DeviceSync.obj(changed,"profile")
            check(DeviceSync.str(wallet,"lookOwn") == "~hair1,~top2" && DeviceSync.str(wallet,"petOwn").isEmpty &&
                  DeviceSync.str(wallet,"petExtra") == "2300:0" && DeviceSync.str(wallet,"petSince") == "1700000000:0" &&
                  DeviceSync.str(DeviceSync.obj(changed,"playBackup"),"petExtra") == "6000:500", "award: preserve gifts, back up and reset")
            let again = try DeviceSync.transition(changed,op)
            let grant = try PlayRecovery.patch(old, "member", "grant400", 0, 0, [])
            let retry = try PlayRecovery.patch(grant, "member", "grant400", 0, 0, [])
            check(DeviceSync.num(again,"revision") == 1 && DeviceSync.str(grant,"petExtra") == "6400:500" && retry.isEmpty, "award: once per member")
        } catch { check(false, "award: unexpected error") }
        // Stars beyond study (2026-12-07): play gives without a daily cap, a lost bet takes (Windows: AnimalSelfTest).
        check(AnimalShop.balance(1000, ["hat5"], [:], extra: 40) == 440 && AnimalShop.balance(100, ["hat5"], [:], extra: -300) == 0, "play: the balance counts what play gave and bets took, never below zero")
        for key in ["animalExtra", "animalPlay", "animalOwn", "animalTreats", "animalSince"] { try? Settings.set(key, "") }
        for (stars, game) in [(20, ""), (20, "shell"), (5, "shell"), (0, "catch"), (5, "pairs")] { try? AnimalShop.bonus(stars, game: game) }
        var extra = AnimalShop.extra()
        check(extra.plus == 50 && extra.minus == 0 && AnimalShop.play().earned == 50 && ["catch", "shell", "pairs"].map(AnimalShop.wins) == [0, 2, 1], "play: no daily cap, and each game counts its own wins")
        try? Settings.set("animalExtra", "30:0")
        try? AnimalShop.earn(7); try? AnimalShop.lose(12)
        extra = AnimalShop.extra()
        check(extra.plus == 37 && extra.minus == 12 && AnimalShop.balance(100) == 125, "play: a bet's win and loss are outside the cap")
        try? Settings.set("animalPlay", "\(AnimalShop.play().day):30:3:1")
        let marks = [0, 1].map { _ in (try? AnimalShop.mark(AnimalShop.said)) ?? false }
        let legacyPlay = AnimalShop.play()
        check(marks == [true, false] && legacyPlay.earned == 30 && legacyPlay.used == 3 && legacyPlay.flags == 3, "play: updating flags preserves today's wins")
        try? Settings.set("animalPlay", "20200101:30:3:31")
        let fresh = AnimalShop.play()
        check(fresh.earned == 0 && fresh.used == 0 && fresh.flags == 0, "play: another day starts fresh")
        check([0, 39, 40, 69, 70, 79, 80, 84, 85, 99].map(AnimalShop.drawPrize) == [5, 5, 10, 10, 20, 20, 30, 30, 0, 0], "play: the daily draw's prizes")
        check([1, 8, 9, 29, 36].map(AnimalShop.catchStars) == [0, 0, 3, 9, 12] && [6, 8, 11, 40].map { AnimalShop.pairStars($0) } == [10, 10, 7, 5] && [16, 18].map { AnimalShop.pairStars($0, pairs: 14) } == [10, 8], "play: what catching and matching pay")
        // Harder with every win, to the absurd; Windows pins the same numbers.
        func hard(_ wins: Int) -> String {
            let c = AnimalShop.catchAt(wins), s = AnimalShop.shellAt(wins), p = AnimalShop.pairsAt(wins)
            return String(format: "%.2f %.2f %.1f %d %d %.2f %dx%d %.1f", c.fall, c.size, c.speed, s.boxes, s.swaps, s.seconds, p.columns, p.rows, p.seconds)
        }
        check([0, 3, 8, 40].map(hard) == ["1.00 1.00 14.0 3 7 0.42 4x3 0.0", "0.55 0.80 5.2 7 16 0.23 6x4 38.0", "0.20 0.56 1.0 19 31 0.09 8x5 16.6", "0.10 0.40 1.0 20 40 0.06 8x5 5.0"],
              "play: how hard each win makes it (\([0, 3, 8, 40].map(hard)))")
        check(AnimalArt.items.filter { ["hat", "neck", "bowl", "toy"].contains($0.slot) }.count >= 20, "play: enough different pictures for forty cards")
        check(AnimalRoomWindow.ending("놀이", 3, 0).contains("내일이면 다시 쉬워져요") && AnimalRoomWindow.ending("놀이", 0, 4).contains("난이도 5") && !AnimalRoomWindow.ending("놀이", 0, 0).contains("내일"), "play: the ending says tomorrow is easy again")
        let challenge = AnimalGame("catch", a, seed: 7)
        let plan = challenge.drops
        let spaced = zip(plan, plan.dropFirst()).allSatisfy { first, next in
            let gap = abs(next.target - first.target)
            return next.arrival - first.arrival >= 0.4 && gap > 0.21 && gap < 0.45
        }
        check(plan.count == 36 && plan[35].arrival < 20 && plan[35].duration < plan[0].duration && spaced,
              "play: the 36 snacks accelerate but allow time to cross each gap")
        var previousArrival = 0.0
        for drop in plan {
            challenge.aim(drop.target * challenge.bounds.width)
            challenge.skip(drop.arrival - previousArrival)
            previousArrival = drop.arrival
        }
        check(challenge.caught == 36, "play: every snack can be caught with accurate aim")
        check([[0, 2], [1, 0], [2, 1], [2, 0], [1, 1]].map { AnimalShop.rps($0[0], $0[1]) } == [1, 1, 1, 2, 0], "play: rock beats scissors, paper rock, scissors paper")
        check(AnimalShop.betPot(1000, 1) == 2000 && AnimalShop.betPot(2000, 0) == 2000 && AnimalShop.betPot(5, 0) == 5 && AnimalShop.betPot(2200, 2) == 0
              && AnimalShop.betTimes(3) == "3승" && (0..<AnimalShop.betJackpot).reduce(100) { p, _ in AnimalShop.betPot(p, 1) } == 3200
              && AnimalShop.betPot(900_000_000, 1) == 1_000_000_000,
              "bet: a win doubles the pot, a draw keeps the pot, a loss takes it; five wins are ×32")
        check(BetBoard.shown(2, 0.5) == 0 && BetBoard.shown(2, 0.7) == 2, "play: both fists through 가위 ! 바위 !, both hands open on 보 !")
        // 포비's own account (2026-12-09): stars without end, and bets neither add nor take.
        try? Settings.set("animalExtra", "")
        AnimalShop.unlimited = true; try? AnimalShop.earn(100); try? AnimalShop.lose(30)
        check(AnimalShop.balance(0) == AnimalShop.unlimitedStars && AnimalShop.extra().plus == 0 && AnimalShop.extra().minus == 0 && !AnimalShop.isOwner("someone") && !AnimalShop.isOwner(""),
              "stars: the owner's account has stars without end, nothing else does")
        AnimalShop.unlimited = false
        // The lucky box: something of 300 or 600 not owned yet, for 200 whatever it was.
        try? Settings.set("animalExtra", "")
        let pool = AnimalShop.boxPool()
        if let lucky = pool.first(where: { $0.price == 600 }) {
            try? AnimalShop.openBox(lucky)
            check(pool.allSatisfy { $0.price <= 600 && $0.slot != "coat" && $0.slot != "spot" } && AnimalShop.owns(lucky.slot, lucky.id) && AnimalShop.balance(1000) == 800 && AnimalShop.boxPool().count == pool.count - 1,
                  "shop: the lucky box costs 200 and never gives the same thing twice")
        } else { check(false, "shop: the lucky box holds something of 600") }
        // The room's look is its own setting: not in the pet's code, not in what a friend's room gets.
        try? Settings.set("animal", a.code); try? Settings.set("animalRoom", "")
        if let bare = AnimalShop.mine() {
            let dressed = bare.with("wall", 6).with("floor", 2).with("win", 4).with("toy", 5).with("tag", 1)
            try? AnimalShop.write(dressed)
            let sent = String(data: (try? JSONSerialization.data(withJSONObject: dressed.data())) ?? Data(), encoding: .utf8) ?? "wall"
            check(Settings.get("animalRoom") == "6,2,4,5,1,0,0,0" && Settings.get("animal") == dressed.code && AnimalShop.mine()?.room == [6, 2, 4, 5, 1, 0, 0, 0] && dressed.wear("toy") == 5 && !sent.contains("wall"),
                  "room: its look is kept beside the pet, never sent to a room")
        } else { check(false, "room: my pet is read back with its room") }
        try? Settings.set("animalRoom", "99,2,x")
        check(AnimalShop.room() == [0, 2, 0, 0, 0, 0, 0, 0], "room: an unknown wallpaper is the default one")
        let outdoors = Animal()
        check(!outdoors.wears("terrace", 3) && outdoors.with("terrace", 2).with("terrace", 5).room[7] == 36 && outdoors.with("terrace", 2).with("terrace", 2).room[7] == 0 && outdoors.with("terrace", 1).with("terrace", 0).wears("terrace", 0), "terrace: things stand together, a second press puts one away")
        for key in ["animal", "animalRoom", "animalExtra", "animalPlay", "animalOwn"] { try? Settings.set(key, "") }
        // A rare coat for each kind (its last, bought as coat<kind + 1>) and the second pet's place.
        check(AnimalArt.kinds.enumerated().allSatisfy { i, k in
            let coat = AnimalArt.item("coat", i + 1)
            return k.designs.filter(\.rare).count == 1 && k.designs.last?.rare == true && coat?.title == k.designs.last?.title && coat?.price == 1200
        } && AnimalArt.item("spot", 1)?.price == 3000, "shop: a rare coat for every kind and a second pet's place")
        check((0..<3).allSatisfy { AnimalArt.hand($0).count == 26 && AnimalArt.hand($0, flipped: true).allSatisfy { $0.count == 24 } }, "play: three pixel hands, mirrored for the pet's side")
        try? Settings.set("animalSince", savedSince)

        // Pictures: the desk with pets dressed up, hungry, the egg, away; the pet room's tabs; a friend's pet.
        let unix: Int64 = 1_796_446_802 // 2026-12-05 14:00:02 in Seoul, as the Windows pictures: the same strolls
        let mine = Animal(kind: 0, design: 0, name: "치즈", fedAt: unix - 3600, hat: 3, neck: 4, bed: 3, bowl: 3, desk: [3, 4, 3, 3])
        let left = Animal(kind: 1, design: 1, fedAt: unix - 3600, hat: 5, neck: 2, desk: [0, 2, 1, 0]) // 민지's walks without its hat
        let right = Animal(kind: 2, design: 0, fedAt: unix - 3600, hat: 4, neck: 3, bed: 2, desk: [4, 3, 2, 0])
        let pet = PetWindow()
        pet.clock = { Date(timeIntervalSince1970: TimeInterval(unix)) }
        pet.myName = { "지우" }
        pet.bubbleText = { "영어\n23분째 공부 중" }
        pet.seatmate = { PetWindow.Seat(name: "민지", look: Look.parse("g213402", girl: true), here: true, dozing: false, text: "수학\n32분째 공부 중", animal: left) }
        pet.rightSeatmate = { PetWindow.Seat(name: "준혁", look: Look.parse("b120310", girl: false), here: true, dozing: true, text: "국어 · 5분\n잠깐 쉬는 중", animal: right) }
        func shot(_ mood: PetWindow.Mood, _ name: String) { pet.preview(mood, frame: 0); save(render(pet.canvasSize) { pet.paint() }, out, name) }
        pet.myAnimal = mine; shot(.studying, "pets-desk.png")
        var hungry = mine.with("hat", 0, desk: true); hungry.fedAt = unix - 2 * 86400
        pet.myAnimal = hungry; shot(.studying, "pets-hungry.png")
        hungry.fedAt = unix - 1
        pet.myAnimal = hungry; shot(.studying, "pets-eating.png")
        pet.myAnimal = mine; shot(.away, "pets-away.png")
        // Out with me and back in with me: on the floor left of its spot, where nothing is without it.
        func walks(_ mood: PetWindow.Mood, _ frame: Int, arrival: Double = -1) -> Bool {
            pet.preview(mood, frame: frame, arrivalTick: arrival); let with = render(pet.canvasSize) { pet.paint() }
            pet.myAnimal = nil; pet.preview(mood, frame: frame, arrivalTick: arrival); let without = render(pet.canvasSize) { pet.paint() }; pet.myAnimal = mine
            let top = Int(pet.floorY) + AnimalArt.deskY * 4, right = Int(pet.myX) + AnimalArt.deskX * 4 // the scene's 4 points a pixel
            for y in top..<min(top + 48, with.pixelsHigh) {
                for x in 0..<right where (0..<4).contains(where: { with.bitmapData![y * with.bytesPerRow + x * 4 + $0] != without.bitmapData![y * without.bytesPerRow + x * 4 + $0] }) { return true }
            }
            return false
        }
        pet.preview(.leaving, frame: 22); save(render(pet.canvasSize) { pet.paint() }, out, "pets-leaving.png")
        pet.preview(.studying, frame: 0, arrivalTick: 4); save(render(pet.canvasSize) { pet.paint() }, out, "pets-arriving.png")
        check(walks(.leaving, 22), "pet: it walks out with me")
        check(walks(.studying, 0, arrival: 4), "pet: it walks back in with me")
        check(!walks(.leaving, 10), "pet: it waits at its spot while I pack")
        pet.myAnimal = nil; pet.eggShown = true; shot(.studying, "pets-egg.png")
        func spot(_ dy: Int) -> NSPoint { NSPoint(x: pet.myX + CGFloat(AnimalArt.deskX + 8) * 4, y: pet.floorY + CGFloat(AnimalArt.deskY + dy) * 4) } // the scene's 4 points a pixel
        check(pet.animalUnder(spot(7)) == PetWindow.myEgg, "pet: the egg can be clicked")
        pet.myAnimal = mine; pet.eggShown = false
        check(pet.animalUnder(spot(8)) == PetWindow.minePet, "pet: my pet can be patted")
        pet.orderOut(nil)

        func shoot(_ window: NSWindow, _ name: String) {
            window.orderFront(nil)
            save(capture(window.contentView!, background: window.backgroundColor), out, name)
            window.orderOut(nil)
        }
        let liveUnix = Int64(Date().timeIntervalSince1970)
        var liveMine = mine; liveMine.fedAt = liveUnix - 3600
        var liveLeft = left; liveLeft.fedAt = liveUnix - 5400
        try? Settings.set("animal", liveMine.code); try? Settings.set("animalOwn", "hat1,hat3,hat15,hat22,neck2,neck4,neck12,neck18,bed3,bed9,bowl3,bowl8,house3,house6"); try? Settings.set("animalTreats", "1:3:1,4:2:0,12:1:0")
        for tab in ["home", "dress", "food", "pets"] {
            let window = AnimalRoomWindow(minutes: { 5000 }, start: tab)
            if tab == "food" { window.trying = ("treat", 4); window.build() }
            shoot(window, "pet-room-\(tab).png")
        }
        let reacted = AnimalRoomWindow(minutes: { 5000 }, start: "food")
        if let salmon = AnimalArt.treat(4) { reacted.stage.celebrateTreat(salmon) }
        shoot(reacted, "pet-room-treat-react.png")
        let trying = AnimalRoomWindow(minutes: { 5000 }, start: "dress")
        trying.trying = ("hat", 5); trying.build()
        shoot(trying, "pet-room-try.png")
        let fitted = AnimalRoomWindow(minutes: { 20000 }, start: "dress")
        let beforePreview = fitted.stars
        fitted.trying = ("hat", 5); fitted.build()
        fitted.openPage("home"); fitted.build()
        fitted.openPage("dress"); fitted.build()
        check(fitted.stage.animal?.hat == 5 && fitted.stars == beforePreview, "pet room: the shelf restores a preview without spending stars")
        shoot(fitted, "pet-room-fitting.png")
        fitted.trying = nil; fitted.build()
        check(fitted.stage.animal?.hat == liveMine.hat && fitted.stars == beforePreview, "pet room: cancellation restores the equipped hat")
        let desk = AnimalRoomWindow(minutes: { 5000 }, start: "dress")
        desk.trying = ("hat",5); desk.build()
        check(desk.stage.outfitPreview && desk.stage.animal?.atDesk.hat == 5,"pet room: trying one hat updates both views")
        shoot(desk, "pet-room-dress-desk.png")
        // A click up close: a hop, hearts from where it was clicked, and its voice.
        let poked = AnimalRoomWindow(minutes: { 5000 })
        poked.stage.poke(NSPoint(x: poked.stage.bounds.midX, y: poked.stage.bounds.midY), age: 0.35)
        shoot(poked, "pet-room-poke.png")
        try? Settings.set("animal", liveMine.with("house", 3).code)
        let houses = AnimalRoomWindow(minutes: { 5000 }, start: "dress")
        houses.show("house")
        shoot(houses, "pet-room-house.png")
        let picker = AnimalRoomWindow(minutes: { 5000 }, start: "pets")
        picker.pick(5)
        shoot(picker, "pet-room-pets-bear.png")
        try? Settings.set("animal", liveMine.code)
        shoot(AnimalViewWindow(owner: "민지", liveLeft.with("bed", 1).with("bowl", 2).with("house", 5)), "pet-friend.png")
        // Stroking a friend's pet: eyes shut, leaning into the hand, hearts trailing.
        let stroked = AnimalViewWindow(owner: "민지", liveLeft.with("bed", 1).with("bowl", 2))
        stroked.stage.stroke(NSPoint(x: stroked.stage.bounds.width * 2 / 3, y: stroked.stage.bounds.height * 2 / 5), age: 0.1)
        shoot(stroked, "pet-friend-stroke.png")

        // 2026-12-07: the 놀이 tab's parts, a bet in its own window, each game's board, the room dressed up, a rare coat
        // looked at and the second pet resting (Windows: AnimalSelfTest).
        for key in ["animalPlay", "animalExtra", "animal2"] { try? Settings.set(key, "") }
        let playRoom = AnimalRoomWindow(minutes: { 20000 }, start: "play", today: { 95 })
        shoot(playRoom, "pet-room-play.png")
        let gameCards = buttons(playRoom.contentView!).filter { $0.title.contains("\n") }
        check(playRoom.stage.isHidden && gameCards.count == 12 && gameCards.allSatisfy { $0.isEnabled } && Set(gameCards.map { $0.frame.minY }).count == 4
              && gameCards.contains { $0.title.hasPrefix("가위바위보 내기") }, "play: twelve enabled game cards in four rows")
        for part in ["themes", "draw", "homework"] { playRoom.show(section: part); shoot(playRoom, "pet-room-play-\(part).png") }
        // A linked account syncs every 10 s and reloads the room: the play shelf stays put unless what it shows moved (user, 2026-12-16).
        for part in ["games", "draw"] {
            playRoom.show(section: part)
            let playBuilds = playRoom.builds, shown = buttons(playRoom.contentView!).first
            for _ in 0..<3 { playRoom.reload(); RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
            check(playRoom.builds == playBuilds && shown?.superview != nil, "play: a sync with nothing changed leaves the \(part) shelf alone (\(playRoom.builds - playBuilds))")
        }
        let keptPlay = Settings.get("animalPlay"); try? Settings.set("animalPlay", "\(AnimalShop.play().day):7:0:0")
        let builtBefore = playRoom.builds; playRoom.reload(); RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        check(playRoom.builds == builtBefore + 1, "play: a sync that changed the play record rebuilds it once")
        try? Settings.set("animalPlay", keptPlay); playRoom.show(section: "games")
        if let betting = AnimalShop.mine() {
            try? Settings.set("animalPlay", ""); try? Settings.set("animalBets", "")
            for award in ["notice", "grant400", "reset2000"] {
                let note = PixelAlert()
                note.messageText = award == "reset2000" ? "별과 구매품 조정 안내" : "크리스마스 선물"
                note.informativeText = PlayRecovery.message(award)
                note.layout(); shoot(note.window, "award-\(award).png")
            }
            let all = AnimalBetWindow(room: playRoom, pet: betting)
            all.add(1); check(all.stake == 1, "bet: one star")
            all.add(playRoom.stars - 1); all.add(1); all.toggle(0)
            check(all.stake == playRoom.stars && all.stake > 500 && all.item < 0, "bet: full wallet without overdraft")
            all.close()
            let bet = AnimalBetWindow(room: playRoom, pet: betting)
            func table(_ file: String) { bet.build(); shoot(bet, file) }
            func won() -> [Int] { let e = AnimalShop.extra(); return [e.plus, e.minus] }
            bet.add(100); table("pet-room-bet-start.png")
            check(bet.stake == 100, "bet: stake selection")
            bet.throwHand(0, 2); bet.board.skip(0.7); table("pet-room-bet-roll.png")
            check(won() == [0,100], "bet: stake reserved once before outcome")
            bet.board.skip(1); table("pet-room-bet-win.png")
            bet.go(roll: 1); bet.throwHand(1, 1); bet.board.skip(2); bet.stop()
            check(!bet.deciding && !bet.bonus && bet.pot == 200 && won() == [0,100], "bet: ordinary draw requires replay")
            bet.throwHand(0, 2); bet.board.skip(2); bet.stop(); bet.stop()
            check(won() == [400,100], "bet: stop only once")
            bet.toggle(0); bet.toggle(1); check(bet.item == 1, "bet: exactly one card")
            table("pet-room-bet-items.png")
            bet.throwHand(0, 2); bet.board.skip(2); bet.go(roll: 0); bet.toggle(2)
            check(bet.item == -1 && bet.bonus && bet.pot == 200, "bet: no cards on special hand")
            table("pet-room-bet-special.png")
            bet.throwHand(0,0); bet.board.skip(2)
            check(bet.pot == 200 && !bet.deciding && !bet.bonus, "bet: draw restores cards")
            table("pet-room-bet-draw.png")
            bet.throwHand(0,1); bet.board.skip(2)
            check(won() == [400,220] && Settings.get("animalBets") == AnimalShop.play().day + ":2:400:220:400", "bet: journal matches")
            bet.throwHand(0,2); bet.board.skip(2); bet.go(roll:0)
            bet.throwHand(1,0); bet.board.skip(2); bet.stop()
            check(won() == [800,320], "bet: locked win doubles")
            for _ in 0..<5 { bet.throwHand(0,2); bet.board.skip(2); bet.go(roll:1) }
            check(bet.pot == 0 && won() == [4000,420], "bet: five wins")
            bet.board.skip(0.6); table("pet-room-bet-jackpot.png")
            bet.toggle(5); bet.throwHand(0,1); bet.board.skip(2)
            check(bet.board.rolling && bet.board.petTurn, "bet: pet takes over")
            table("pet-room-bet-pet.png")
            while bet.board.rolling { bet.board.skip(2) }
            check(bet.pot == 0 && [4000,4100].contains(won()[0]), "bet: pet can only recover stake")
            bet.toggle(2); bet.toggle(1)
            check(bet.board.busy && bet.item == 2, "bet: wheel locks purchase")
            table("pet-room-bet-wheel.png"); bet.board.skip(2); bet.close()
            check(bet.pot == 0 && won()[1] == 660, "bet: paid once even on close")
            check((0..<5).filter { AnimalShop.bonusRound($0) }.count == 1, "bet: 20 percent")
            check(AnimalShop.resolve(0,-1,0,100,pet:true).0 == 0 && AnimalShop.resolve(1,-1,0,100,pet:true).1 == 100, "pet: replay and recovery")
            check(AnimalShop.resolve(2,3,0,1).0 == 2 && AnimalShop.itemPrice(101) == 21 && AnimalShop.resolve(2,3,0,100).1 == 50 && AnimalShop.resolve(0,4,0,100).1 == 150, "bet: price and settlements")
        } else { check(false, "play: my pet is there to bet with") }
        var jumpRandom = Dice(11), clearable = true
        for run in 0..<100000 {
            let n = run%100, air = JumpObstacle.travelAt(run%100)*0.6
            var last = 0.0, fast = false, slow = false
            for box in JumpObstacle.course(n,&jumpRandom) {
                let tolerance = air*sqrt(1-box.contactHeight/0.39)-2*box.overlap
                if box.at-last < air+0.1 || tolerance < 0.115 || abs(box.x(box.at)-0.22)>1e-7 { clearable = false }
                if box.switchX > 0 {
                    if box.slow { slow = true } else { fast = true }
                    if abs(box.x(box.switchAt-1e-7)-box.switchX)>1e-6 || box.at-box.switchAt <= air/2+0.24 { clearable = false }
                }
                last = box.at
            }
            if slow != (n >= 2) || fast != (n >= 3) { clearable = false }
        }
        check(clearable,"jump: 100 stages, continuous motion, 115ms window and 100ms to re-launch")
        do {
            var reachable = true, early = 0, late = 0
            for n in 0..<100 {
                let shower = NoteRain(123,n)
                var result = 0
                for j in 1...600 {
                    let now = Double(j)/30, p = shower.safe(Double(j)/30)
                    shower.aim(p.x,p.y); result = shower.step(now)
                }
                if result != 1 { reachable = false }
                if n == 0 { early = shower.launched }
                if n == 99 { late = shower.launched }
            }
            check(reachable && late > early && NoteRain(123,0).step(3) == -1,"rain: every level has a playable way out and idle pets are hit")
            do { // 틀린 그림 찾기 (user, 2026-12-16): a new room each round, five real changes anywhere, smaller higher up (Windows: AnimalSelfTest).
                let actor = Look.parse("",girl:false); var fair = true, centres = Set<Int>(), rooms = Set<Int>(), easy = 0, hard = 0
                for step in [0,9] { for s in 1...8 {
                    let spot = DeskSpot(wins:step,seed:s,look:actor), l = spot.sides[0], r = spot.sides[1]
                    var hit = [Int](repeating:0,count:spot.count)
                    for i in 0..<l.count where l[i] != r[i] {
                        let u = (Double(i%168)+0.5)/2, v = (Double(i/168)+0.5)/2
                        if let k = spot.changes.firstIndex(where:{ (u-$0.x)*(u-$0.x)+(v-$0.y)*(v-$0.y) <= $0.r*$0.r }) { hit[k] += 1 } else { fair = false }
                    }
                    if spot.count != DeskSpot.differences || hit.contains(0) { fair = false }
                    for c in spot.changes where c.pixels < (step == 0 ? 12 : 8) || c.r > 10 { fair = false } // never a single dot, nor a ring over half the room
                    if s <= 2 { for shown in ["puzzle","answers"] {
                        if shown == "answers" { spot.tick(999) }
                        save(render(NSSize(width:900,height:600)) { _ = spot.draw(NSSize(width:900,height:600),999) },out,"spot-step\(step+1)-\(s)-\(shown).png")
                    } }
                    if step == 0 {
                        for c in spot.changes { centres.insert(Int(c.x)*1000+Int(c.y)) }
                        var h = 0; for (i,p) in l.enumerated() { h = h &* 31 &+ Int(p) &+ i }; rooms.insert(h)
                        easy += spot.changes.reduce(0) { $0+$1.pixels }
                    } else { hard += spot.changes.reduce(0) { $0+$1.pixels } }
                } }
                check(fair && centres.count >= 30 && rooms.count >= 7 && hard < easy,"spot: five marked changes anywhere, a new room each round, smaller at step 10 (\(centres.count) places, \(rooms.count) rooms, \(easy)→\(hard) px)")
            }
            // The sitting cat's left ear tip is pixel (3, 0) of its 17 x 12 box, and (0, 0) is empty (user, 2026-12-16; Windows: AnimalSelfTest).
            let cat = NoteRain(1,0); func off(_ cells: Double) -> Double { cells*NoteRain.cell }
            check(cat.touches(off(3.5-8.5),off(0.5-6),0.001) && !cat.touches(off(0.5-8.5),off(0.5-6),0.001) && !cat.touches(off(-8.5),off(-6)-0.035,0.034),
                  "rain: a note on any pet pixel counts, one beside it does not")
            let old = "20261215,1,2,3,4,5,6,7,8,9,10,11,1,2,4,8,16,32,64,128"
            let fresh = "20261216,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,2,3,4,8"
            check(Extras.join("arcadeStats",old+",7,1,5,1",fresh) == "20261216,0,0,0,4,5,6,7,8,9,10,11,3,2,4,8,16,32,64,128,2,3,5,8" && Extras.join("arcadeStats",old,fresh).hasSuffix(",128,2,3,4,8"),"arcade: keep maps, lunch and new games independent")
        }
        for area in 0..<8 { for level in 0..<12 {
            let r = ArcadeRound("delivery",0,level,area)
            var result = 0
            for i in 1..<24 {
                for _ in 0..<4 {
                    if result != 0 || (r.cells[i] == r.solution[i] && r.oneWay[i] == r.direction[i]) { break }
                    result = r.press(i)
                }
            }
            check(result == 1,"delivery: guaranteed route \(area)/\(level)")
            check(r.cells.contains(15) == (level >= 3),"delivery: crossroads from the fourth round \(area)/\(level)")
        } }
        for seed in 0..<600 {
            let r = ArcadeRound("delivery",UInt64(seed),seed%12,-1)
            var result = 0
            for i in 1..<24 {
                for _ in 0..<4 {
                    if result != 0 || (r.cells[i] == r.solution[i] && r.oneWay[i] == r.direction[i]) { break }
                    result = r.press(i)
                }
            }
            check(result == 1 && r.stops.count == r.count,"delivery: random route \(seed)")
        }
        // 2.2 (user, 2026-12-15: still too easy): the cafe's steps, the same table as Windows
        let table = (0..<10).map { n -> String in let c = ArcadeRound("cafe",11,n,-1); return "\(c.group),\(c.count),\(c.seconds),\(c.reversed.count/c.count)" }.joined(separator:" ")
        check(table == "4,5,16,0 5,6,21,0 5,6,19,1 6,6,21,1 6,7,23,1 6,7,21,2 7,7,23,2 7,8,24,2 7,8,23,3 7,8,22,3","cafe: longer orders, less time and black arrows by step (\(table))")
        let hard = ArcadeRound("cafe",11,5,-1), flip = (0..<hard.group).first { hard.reversed.contains($0) } ?? 0
        for i in 0..<flip { hard.cafePress(hard.want(i),0) }
        hard.cafePress(hard.order[flip],0)
        check(hard.reversed.contains(flip) && hard.progress == 0 && hard.penalty == 1 && hard.want(flip) == 3-hard.order[flip],"cafe: a black arrow wants the other key, and a slip starts the order again")
        // 급식실 균형 잡기 took the place of 이상한 교실 찾기 (2.2); the numbers match Windows and the simulation that set them
        // 급식실 균형 잡기 (2.2.1: hold on while it shakes), the same numbers as Windows.
        let steps = (0..<10).map { n -> String in let l = LunchRound(wins:n,seed:1); return "\(l.seconds),\(Int((l.fall*1000).rounded())),\(Int(l.shove)),\(Int((l.period*1000).rounded()))" }.joined(separator:" ")
        check(steps == "15,500,21,980 16,535,23,955 17,570,25,930 18,605,27,905 19,640,29,880 20,675,31,855 21,710,33,830 22,745,35,805 23,780,37,780 24,815,39,755","lunch: seconds, fall, shove and period by step (\(steps))")
        let tray = LunchRound(wins:7,seed:987654); tray.tick(1); let leaned = tray.angle; tray.tick(3)
        check(abs(leaned-23.987264) < 1e-5 && abs(tray.angle-45.001873) < 1e-5 && tray.spilled && abs(tray.held-146.0/60) < 1e-9,"lunch: left alone the tray leans faster and spills the same as Windows (\(leaned), \(tray.angle), \(tray.held))")
        for (key, level) in [("delivery",5),("cafe",5),("lunch",6)] {
            let late = AnimalRoomWindow(minutes:{20000},start:"play")
            late.startGame(key,seed:7,region:2,level:level); late.build(); late.testGame?.skip(1.3); shoot(late,"pet-room-late-\(key).png")
        }
        for key in ["delivery","lunch","cafe"] {
            let window = AnimalRoomWindow(minutes:{20000},start:"play")
            window.startGame(key,seed:7); window.build(); shoot(window,"pet-room-game-\(key).png")
            var result = 0
            if key == "lunch", let board = window.testGame, let tray = board.testLunch {
                check(board.title == "급식실 균형 잡기" && board.testRound == nil,"lunch: its own board in the cafe's old neighbour's place")
                board.skip(0.5); let leaning = tray.angle; board.lunchInput(0); board.lunchInput(4)
                check(abs(tray.angle-(leaning-8)) < 1.5 && LunchRound.at(0.2,0.9) == 0 && LunchRound.at(0.8,0.1) == 3,"lunch: ← tips the tray back 8°, serve does nothing, each half of the board is a side")
                var n = 0
                while n < 200 && !board.over { board.skip(0.25); tray.angle = 0; n += 1 }
                check(tray.success && board.over,"lunch: keeping the tray level to the end pays (\(tray.held)/\(tray.seconds))")
                shoot(window,"pet-room-game-lunch-served.png"); result = 1
            }
            if key == "cafe" {
                let r = ArcadeRound(key,7,2,-1)
                r.cafePress(4,0); r.cafePress(r.want(0),0); r.cafePress((r.want(1)+1)%4,0)
                check(r.penalty == 1 && r.progress == 0 && r.orders == 0,"cafe: early serve ignored, a wrong arrow costs one second and starts the order again")
                for k in 0..<r.order.count { r.cafePress(r.want(k),0); if r.ready { result = r.cafePress(4,0) ? 1 : 0 } }
                check(r.orders == r.count && !r.cafePress(4,0),"cafe: single payout")
            }
            if key != "delivery" { check(result == 1,"\(key): correct round is accepted") }
        }
        let places = ["animal","album","tour","passes","animalRoom"].map { ($0, Settings.get($0)) }, kind = liveMine.kind
        // Every photo at once, to look over beside the Windows sheet (2.2: outdoor scenes instead of the classroom window).
        save(render(NSSize(width:8*240,height:6*160)) { for n in 0..<48 { PetTrips.draw(NSRect(x:n%8*240,y:n/8*160,width:240,height:160),liveMine,n) } }, out, "pet-album-sheet.png")
        try? Settings.setMany(("animal",liveMine.code),("album","\(kind)-0:1,\(kind)-1:1,\(kind)-8:2,\(kind)-33:1"),("tour","\(kind):\(liveMine.design):9:20023"),("passes","terrace:0"),("animalRoom","0,0,0,0,0,0,0,62"))
        let outside = AnimalRoomWindow(minutes:{20000},start:"dress")
        for page in ["album","terrace"] { outside.openPage(page); outside.build(); shoot(outside,"pet-room-\(page).png") }
        for (key, value) in places { try? Settings.set(key, value) }
        // Picnics end by themselves after their hour, and every feeling opens a special photo (Windows: the same checks).
        let trips = ["tour","album","feeling","windowWeather"].map { ($0, Settings.get($0)) }
        try? Settings.setMany(("tour","\(liveMine.kind):\(liveMine.design):0:100"),("album",""),("feeling",""),("windowWeather","1"))
        let early = (try? PetTrips.collect(liveMine,99,0)) ?? "x", done = (try? PetTrips.collect(liveMine,100,0)) ?? ""
        check(early.isEmpty && done.contains(PetTrips.places[0]) && Settings.get("tour").isEmpty && Extras.map(Extras.get("album"))[PetTrips.key(liveMine.kind,0)] != nil,
              "trips: a picnic ends by itself once its hour is studied")
        try? Settings.set("feeling","6") // 졸려요, in the fourth column: rain, an hour today
        let under = (try? PetTrips.collect(liveMine,0,59)) ?? "x", enough = (try? PetTrips.collect(liveMine,0,60)) ?? ""
        check(under.isEmpty && !enough.isEmpty && Extras.map(Extras.get("album"))[PetTrips.key(liveMine.kind,39)] != nil && Feelings.all.allSatisfy { (0..<4).contains(PetTrips.column[$0.id-1]) }
              && PetTrips.hint(39).contains("졸려요") && PetTrips.hint(39).contains("60분"), "trips: every feeling opens a special photo, and a missing one says how")
        for (key, value) in trips { try? Settings.set(key, value) }
        // The star shop and the star book, whose lines add up to what I have (Windows: the same checks).
        let keptScent = Settings.get("scent"), keptMinutes = Extras.minutes
        try? Settings.set("scent","2:\(Wardrobe.now + 5400)"); Extras.minutes = 20000
        check(Extras.left("scent") == "1:30 남음","star shop: what is in use says the time left (\(Extras.left("scent")))")
        shoot(StarShopWindow(studying: { true }, used: { _ in }),"star-shop.png")
        try? Settings.set("scent",keptScent)
        do { // a paid cheer: one hour from when it first came, counted once; a lost answer is paid from the server's counter
            let kept = ["seenDelivery","cheer","expenses"].map { ($0, Settings.get($0)) }
            try? Settings.setMany(("seenDelivery",""),("cheer",""))
            let paid = Poke(from:"friend",name:"민지",message:"꽃다발을 보냈어요!",delivery:"c1",receipt:"abcdef0123456789-50")
            let first = Delivery.accept(paid), cheer = Settings.get("cheer"), again = Delivery.accept(paid)
            check(first && cheer.hasPrefix("1:") && !again && Settings.get("cheer") == cheer && Extras.active("cheer") == 1, "cheer: a paid cheer counts once, for an hour from when it first came")
            let before = Extras.total
            _ = try? Delivery.recover(["abcdef0123456789":70]); let paidOnce = Extras.total - before
            _ = try? Delivery.recover(["abcdef0123456789":50]); _ = try? Delivery.recover(["abcdef0123456789":70])
            check(paidOnce == 70 && Extras.total - before == 70 && Delivery.food("f2") == "Tangerine", "cheer: what the server counted is paid once, never twice or backwards")
            for (key, value) in kept { try? Settings.set(key, value) }
        }
        let savedBook = ["ledger","animalExtra","animalPlay","animalBets","arcadeStats"].map { ($0, Settings.get($0)) }
        try? AnimalShop.bonus(10,flags:AnimalShop.paidStudy); try? AnimalShop.betChange(0,120,start:true); try? AnimalShop.betChange(240,0)
        let book = StarBook.rows()
        check(book.reduce(0) { $0 + $1.stars } == AnimalShop.balance(Extras.minutes) && (book.first { $0.title == "숙제" }?.stars ?? 0) >= 10
              && (book.first { $0.title == "가위바위보에 건 별" }?.stars ?? 0) <= -120,"star book: the lines add up to the balance")
        shoot(StarBook.window(),"star-book.png")
        for (key, value) in savedBook { try? Settings.set(key, value) }
        Extras.minutes = keptMinutes
        for n in 0..<100 {
            let batch = BakeRound(n,17)
            for i in batch.ready.indices {
                for tap in 0..<batch.hits[i] { batch.press(batch.lanes[i],batch.ready[i]+0.05+Double(tap)*0.12) }
            }
            check(batch.success && batch.misses == 0,"bake: all orders playable")
        }
        do {
            let bakery = AnimalRoomWindow(minutes:{ 20000 },start:"play")
            bakery.startGame("bake",seed:7); bakery.build()
            if let board = bakery.testGame, let batch = board.bake {
                board.skip(1.75); shoot(bakery,"pet-room-game-bake.png")
                for i in batch.ready.indices {
                    if i > 0 { board.skip(batch.ready[i]+0.1-board.elapsed) }
                    let x = (CGFloat(batch.lanes[i])+0.5)*board.bounds.width/3
                    for _ in 0..<batch.hits[i] { board.press(CGPoint(x:x,y:board.bounds.midY)) }
                }
                board.skip(1); board.skip(1)
                check(batch.success && AnimalShop.wins("bake") == 1,"bake: only one payout")
            } else { check(false,"bake: no board") }
        }
        for key in ["rain","spot"] {
            let window = AnimalRoomWindow(minutes:{ 20000 },start:"play")
            let before = AnimalShop.wins(key)
            window.startGame(key,seed:7); window.build()
            guard let board = window.testGame else { check(false,"new game missing"); continue }
            if let shower = board.rain {
                for j in 1...601 {
                    let t = Double(j)/30, p = shower.safe(Double(j)/30)
                    shower.aim(p.x,p.y); board.skip(t-board.elapsed)
                    if j == 250 { shoot(window,"pet-room-game-rain.png") }
                }
            } else if let puzzle = board.spot {
                board.skip(1); shoot(window,"pet-room-game-spot.png")
                for i in 0..<puzzle.count {
                    let p = puzzle.target(i)
                    board.press(CGPoint(x:(p.x+CGFloat(i%2)*0.5)*board.bounds.width,y:p.y*board.bounds.height))
                }
                check(puzzle.success,"spot: click either side")
            }
            board.skip(1); board.skip(1)
            check(board.over && AnimalShop.wins(key) == before+1 && ArcadeStats().best(key) >= before+1,"new games pay once")
        }
        for kind in ["memory","jump"] {
            let window = AnimalRoomWindow(minutes: { 20000 }, start: "play")
            let before = AnimalShop.wins(kind)
            window.startGame(kind, seed: 7); window.build()
            guard let board = window.playing else { check(false, "missing game"); continue }
            if kind == "memory" {
                board.skip(1); shoot(window, "pet-room-game-memory.png")
                board.skip(board.recallAt)
                for i in board.sequence { let r = board.tile(i); board.press(NSPoint(x: r.midX,y: r.midY)) }
            } else {
                for at in board.crossings {
                    board.skip(at - board.airTime/2 - board.elapsed); board.jump()
                    if at == 2 { board.skip(0.24); shoot(window, "pet-room-game-jump.png") }
                }
                board.skip(1)
            }
            board.skip(2); board.skip(2)
            check(board.over && AnimalShop.wins(kind) == before + 1 && buttons(board).first?.title == "다음 단계", "arcade: each game pays once")
            shoot(window, "pet-room-next-\(kind).png")
        }
        do {   // Stage 21 just after its first speed change, played perfectly: jump so each obstacle passes under the top of the arc.
            let hard = AnimalGame("jump", a, seed: 7, wins: 20)
            hard.setFrameSize(NSSize(width: 640, height: 400)); hard.pause()
            var won = -1; hard.done = { won = $0 }
            let turn = (hard.obstacles.first { $0.switchX > 0 }?.switchAt ?? 0) + 0.15
            func play(_ which: (Double) -> Bool) { for at in hard.crossings.map({ $0 - hard.airTime/2 }) where which(at) { hard.skip(at - hard.elapsed); hard.jump() } }
            play { $0 < turn }; hard.skip(turn - hard.elapsed)
            save(capture(hard), out, "pet-room-game-jump-switch.png")
            play { $0 >= turn }; hard.skip(1); hard.skip(1)
            check(won == 8 && hard.obstacles.contains { $0.slow } && hard.obstacles.contains { $0.switchX > 0 && !$0.slow }, "jump: stage 21 slows down and speeds up, and a perfect player still clears it")
        }
        try? Settings.set("animalPlay", ""); try? Settings.set("animalExtra", "")
        for kind in ["catch", "shell", "pairs"] {
            let window = AnimalRoomWindow(minutes: { 20000 }, start: "play")
            window.startGame(kind, seed: 7); window.build()
            guard let board = window.playing, board.superview != nil, board.bounds.width > 280 else { check(false, "play: the \(kind) board is on the tab"); continue }
            func press(_ i: Int) { let r = board.card(i); board.press(NSPoint(x: r.midX, y: r.midY)) }
            if kind == "catch" { board.aim(board.bounds.width / 2); board.skip(6.2) }
            else if kind == "shell" { board.skip(2.35) }
            else { for i in [0, 5, 1] { press(i) } }
            shoot(window, "pet-room-game-\(kind).png")
            if kind == "catch" {
                check(board.caught == 0, "play: staying at the center does not score")
                let used = AnimalShop.play().used
                window.openPage("food"); window.build()
                check(board.superview == nil && !window.stage.isHidden, "play: a food shortcut pauses the current board")
                window.setContentSize(NSSize(width: 656, height: 500))
                window.openPage("play"); window.build()
                check(window.playing === board && window.stage.isHidden && AnimalShop.play().used == used && window.contentView!.bounds.contains(board.frame),
                      "play: the same board resumes and fits a short screen")
                shoot(window, "pet-room-game-compact.png")
            }
            // To its end: the board reports once, and the window gives the stars and takes the board away.
            if kind == "shell" { board.skip(10); board.press(NSPoint(x: board.bounds.width * 0.5, y: board.bounds.height * 0.6)) }
            if kind == "pairs" {
                for _ in 0..<40 { for i in 0..<12 { for j in (i + 1)..<12 where !board.over { press(i); press(j); board.skip(1) } } }
            }
            board.skip(30); board.skip(3)
            check(board.over && window.playing === board && buttons(board).count == 1, "play: \(kind) stays on result")
            let count = AnimalShop.wins(kind)
            buttons(board).first?.performClick(nil); window.build()
            check(window.playing != nil && window.playing !== board && AnimalShop.wins(kind) == count, "play: continue without duplicate payout")
        }
        let played = AnimalShop.play()
        check(AnimalShop.wins("catch") == 0 && AnimalShop.wins("pairs") == 1 && played.earned >= 5, "play: the games that paid count as today's wins")
        for (kind, at) in [("shell", 1.5), ("pairs", 1.0), ("catch", 4.0)] {
            try? Settings.set("animalPlay", "\(played.day):90:50404:0")
            let window = AnimalRoomWindow(minutes: { 20000 }, start: "play")
            window.startGame(kind, seed: 7); window.build()
            guard let board = window.playing else { check(false, "play: the hard \(kind) board is on the tab"); continue }
            board.skip(at); shoot(window, "pet-room-hard-\(kind).png")
            if kind == "pairs" {
                check(board.bounds.contains(board.card(35)), "play: thirty-six cards fit the board")
                board.skip(30); check(board.over, "play: the time runs out on a hard matching game")
                shoot(window, "pet-room-hard-end.png")
            }
            window.close()
        }
        checkCloseUp([CloseUpPerson(name: "지우", look: Look(girl: true, 2, 0, 3, 2, 0, 1), feeling: 1, pets: [liveMine, Animal(kind: 3, design: 2, name: "토리", fedAt: liveUnix)]),
                      CloseUpPerson(name: "민지", look: Look.parse("", girl: false), feeling: 6, pets: [liveLeft])], out)
        let savedPet = Settings.get("animal")
        try? Settings.set("animal", ""); try? Settings.set("animalPlay", "\(AnimalShop.play().day):30:3:1")
        let guest = AnimalRoomWindow(minutes: { 0 }, start: "play")
        guest.startGame("catch", seed: 7); guest.build()
        check(guest.playing?.superview != nil && Settings.get("animal") == "" && AnimalShop.play().used == 3 && AnimalShop.play().earned == 30,
              "play: guest can play without adopting or changing the record")
        guest.close()
        try? Settings.set("animal", savedPet); try? Settings.set("animalPlay", "")
        try? Settings.set("animalOwn", Settings.get("animalOwn") + ",wall6,floor2,win4,toy5,tag1,spot1,furn4")
        try? Settings.set("animalRoom", "6,2,4,5,1,4")
        check(AnimalShop.room().count == 8 && AnimalShop.room()[5] == 4 && Animal.decorSlots[5] == "furn", "room: furniture is the sixth value (v0.13 reads the first five)")
        for (look, kind, name) in [("6,2,4,5,1,4", "wall", "pet-room-decor.png"), ("1,1,1,4,2,2", "tag", "pet-room-decor-2.png"), ("3,3,2,2,4,3", "toy", "pet-room-decor-3.png")] {
            try? Settings.set("animalRoom", look)
            let decor = AnimalRoomWindow(minutes: { 9000 }, start: "dress")
            decor.show(kind); shoot(decor, name)
        }
        try? Settings.set("animalRoom", ""); try? Settings.set("animal2", liveLeft.code)
        let secondWardrobe = AnimalRoomWindow(minutes: { 9000 }, start: "dress")
        func descendants(_ view: NSView) -> [NSView] {
            view.subviews.flatMap { [$0] + descendants($0) }
        }
        func buttons(_ view: NSView) -> [NSButton] { descendants(view).compactMap { $0 as? NSButton } }
        func wardrobeColumns() -> Int {
            let cards = descendants(secondWardrobe.contentView!).compactMap { $0 as? AnimalCell }
            guard let first = cards.first, Set(cards.map { $0.frame.width }).count == 1 else { return 0 }
            return cards.filter { $0.frame.minY == first.frame.minY }.count
        }
        check(wardrobeColumns() == 6, "pet room: the default wardrobe fits six equal-width cards across")
        secondWardrobe.setContentSize(NSSize(width: secondWardrobe.contentMinSize.width,
                                              height: secondWardrobe.contentView!.bounds.height))
        secondWardrobe.trying = ("hat", 5); secondWardrobe.build()
        check(wardrobeColumns() == 5, "pet room: the narrow wardrobe fits five cards across")
        let titles = ["펫 코디", "방 꾸미기", "코디 도구 ▾", "둘째 펫으로"]
        let controls = buttons(secondWardrobe.contentView!).filter { titles.contains($0.title) }
        check(controls.count == 4 && Set(controls.map { $0.frame.minY }).count == 1 &&
              controls.allSatisfy { $0.superview?.bounds.contains($0.frame) == true }, "pet room: the second-pet switch fits on one row")
        func switchPet(_ title: String) {
            if let button = buttons(secondWardrobe.contentView!).first(where: { $0.title == title }), let action = button.action {
                check(NSApp.sendAction(action, to: button.target, from: button), "pet room: the switch dispatches its action")
                secondWardrobe.build()
            } else { check(false, "pet room: the wardrobe switch is present") }
        }
        switchPet("둘째 펫으로")
        check(secondWardrobe.stage.outfitPreview && secondWardrobe.stage.animal?.kind == liveLeft.kind &&
              secondWardrobe.stage.animal?.atDesk.hat == liveLeft.hat, "pet room: switching updates both previews with the second pet's own outfit")
        shoot(secondWardrobe, "pet-room-dress-second.png")
        switchPet("첫째 펫으로")
        check(secondWardrobe.stage.animal?.kind == liveMine.kind && secondWardrobe.stage.animal?.hat == liveMine.hat,
              "pet room: switching back restores the first pet's outfit without a pending try-on")
        let rareRoom = AnimalRoomWindow(minutes: { 9000 }, start: "pets")
        rareRoom.trying = ("coat", 1); rareRoom.build()
        shoot(rareRoom, "pet-room-rare.png")
        // Each kind's rare coat, at the desk and up close.
        save(render(NSSize(width: 9 * 150, height: 280)) {
            Sprites.color(0xB07A48).setFill(); NSBezierPath(rect: NSRect(x: 0, y: 0, width: 9 * 150, height: 280)).fill()
            for k in 0..<AnimalArt.kinds.count {
                let shown = Animal(kind: k, design: AnimalArt.kinds[k].designs.count - 1, fedAt: liveUnix)
                AnimalArt.drawDesk(shown, "sit", left: CGFloat(k * 150 + 7), top: 8, scale: 8)
                AnimalPortrait.draw(shown, mood: "idle", t: 1.5, since: 99, box: NSRect(x: k * 150, y: 122, width: 150, height: 150), twinkle: false)
            }
        }, out, "pet-rare-coats.png")
        for key in ["animal2", "animalPlay", "animalExtra", "animalRoom"] { try? Settings.set(key, "") }
        try? Settings.set("animal", "")
        shoot(AnimalRoomWindow(minutes: { 0 }), "pet-room-adopt.png")
        try? Settings.set("animalOwn", ""); try? Settings.set("animalTreats", "")
    }

    /// The pet window at a few moments, two to a row on a grey backdrop, like SelfTest.cs.
    private static func scenes() -> NSBitmapImageRep {
        let pet = PetWindow()
        pet.look = Look(girl: false, 0, 0, 0, 0, 0, 0)
        var seat: PetWindow.Seat?
        var mine = ""
        var news = ""
        var board: (title: String, lines: [String])?
        pet.bubbleText = { mine }
        pet.newsText = { news }
        pet.myName = { "지우" }
        pet.seatmate = { seat }
        pet.board = { board }
        let minji = Look(girl: true, 0, 0, 2, 2, 5, 0)
        let junhyuk = Look(girl: false, 2, 1, 1, 6, 1, 0)

        var shots: [NSBitmapImageRep] = []
        func shot(_ mood: PetWindow.Mood, frame: Int = 0, visitTick: Int = -1, friend: Look = minji, friendText: String = "") {
            pet.preview(mood, frame: frame, visitTick: Double(visitTick), friend: friend, friendText: friendText)
            shots.append(render(pet.canvasSize) { pet.paint() })
        }

        // With the classroom: a full board, then a short one with news above my bubble.
        mine = "영어\n23분째 공부 중"
        seat = PetWindow.Seat(name: "민지", look: minji, here: true, dozing: false, text: "수학\n32분째 공부 중")
        board = ("공부 중 4 · 쉬는 중 1", ["민지 · 수학 32분", "준혁 · 영어 1시간 5분", "다온 · 국어 방금 시작", "서연 · 과학 12분", "하준 · 쉬는 중"])
        shot(.studying)
        seat = PetWindow.Seat(name: "준혁", look: junhyuk, here: false, dozing: false, text: "자리 비움")
        mine = "영어\n공부 시작!"
        news = "다온이 공부를 시작했어요 !"
        board = ("지금 공부 중 · 1명", ["다온 · 국어 방금 시작"])
        shot(.studying)
        // Background hidden: dozing, then the seatmate walking over and tapping (hand down).
        news = ""
        mine = "영어 · 23분\n잠깐 쉬는 중"
        seat = PetWindow.Seat(name: "민지", look: minji, here: true, dozing: false, text: "수학\n32분째 공부 중")
        board = nil
        shot(.dozing, frame: 1, visitTick: 2, friendText: "민지 : 일어나 !")
        shot(.dozing, frame: 6, visitTick: 6, friendText: "민지 : 일어나 !")
        // A visit while I'm not studying: the friend waves at my empty desk.
        seat = nil
        board = ("친구를 초대하면 여기에 적혀요", [])
        shot(.away, frame: 2, visitTick: 2, friend: junhyuk, friendText: "준혁 : 같이 공부하자 !")
        shot(.away, frame: 8, visitTick: 8, friend: junhyuk, friendText: "준혁 : 같이 공부하자 !")

        let w = CGFloat(shots.map { $0.pixelsWide }.max()!), h = CGFloat(shots.map { $0.pixelsHigh }.max()!)
        return render(NSSize(width: 2 * w, height: CGFloat((shots.count + 1) / 2) * h)) {
            Sprites.color(0xC9CFC4).setFill()
            NSRect(x: 0, y: 0, width: 2 * w, height: CGFloat((shots.count + 1) / 2) * h).fill()
            for (i, image) in shots.enumerated() {
                let cell = NSRect(x: CGFloat(i % 2) * w, y: CGFloat(i / 2) * h, width: w, height: h)
                let rect = NSRect(x: cell.midX - CGFloat(image.pixelsWide) / 2, y: cell.maxY - CGFloat(image.pixelsHigh), width: CGFloat(image.pixelsWide), height: CGFloat(image.pixelsHigh))
                image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                NSColor.gray.setStroke()
                NSBezierPath(rect: cell.insetBy(dx: 0.5, dy: 0.5)).stroke()
            }
        }
    }
}

// ---- 1대1 대결 (Windows: DuelSelfTest.cs) ------------------------------------------------------------------------------
extension SelfTest {
    /// 규칙과 그림이 원본(tools/duel)과 같은지, 공부 시간 자동 멈춤, 종목마다 화면의 사진.
    private static func checkDuel(_ out: URL) {
        let g = DuelGame()
        g.petPx = (0..<(DuelGame.PETW * DuelGame.PETH * 10)).map { $0 % 3 == 0 ? -1 : $0 * 7919 % 16_777_216 }
        var play: [Int] = [], ink: [Int] = []
        for game in 0..<DuelGame.GAMES { for seed in 1...4 { play.append(g.rehearse(game, seed, 4000, 0)) } }
        for game in 0..<DuelGame.GAMES { for side in 0..<2 { g.rehearse(game, 9, DuelGame.SECONDS[game] * 12, side); g.draw(g.tick); ink.append(g.inkDigest()) } }
        for (i, value) in play.enumerated() { check(value == DuelGame.golden[i], "duel: \(DuelGame.TITLES[i / 4]) seed \(i % 4 + 1) plays \(value), the source plays \(DuelGame.golden[i])") }
        for (i, value) in ink.enumerated() { check(value == DuelGame.goldenInk[i], "duel: \(DuelGame.TITLES[i / 2]) side \(i % 2) draws \(value), the source draws \(DuelGame.goldenInk[i])") }
        let taught = DuelGame(); taught.petPx = g.petPx
        for i in 0..<DuelGame.GAMES {
            let value = taught.lessonDigest(i), early = taught.lessonSeen
            check(value == DuelGame.goldenLesson[i], "duel: \(DuelGame.TITLES[i]) is taught \(value), the source teaches \(DuelGame.goldenLesson[i])")
            taught.lessonScene(16000); check(!early && taught.lessonSeen, "duel: the lesson is over after its three steps")
        }

        var first = Animal(), second = Animal(); first.kind = 2; first.design = 1; second.kind = 8
        g.petPx = DuelPets.pixels(first, second); g.names = ["능이", "민지"]
        for sheet in 0..<((DuelGame.GAMES + 3) / 4) {
            save(render(NSSize(width: 1296, height: 904)) {
                for n in 0..<min(4, DuelGame.GAMES - sheet * 4) {
                    let game = sheet * 4 + n
                    g.rehearse(game, 3, DuelGame.SECONDS[game] * 14, n % 2); g.draw(g.tick)
                    DuelCanvas.paint(g, at: NSPoint(x: CGFloat(n % 2 * 650), y: CGFloat(n / 2 * 456)), zoom: 2)
                }
            }, out, "duel-scenes-\(sheet + 1).png")
        }
        // 조작법 튜토리얼: 한 줄에 한 종목, 세 단계.
        for sheet in 0..<((DuelGame.GAMES + 3) / 4) {
            save(render(NSSize(width: 1944, height: 1824)) {
                for n in 0..<min(4, DuelGame.GAMES - sheet * 4) {
                    g.lessonStart(sheet * 4 + n)
                    for step in 0..<DuelGame.STEPS {
                        g.lessonScene(step * 5200 + 2900)
                        DuelCanvas.paint(g, at: NSPoint(x: CGFloat(step * 650), y: CGFloat(n * 456)), zoom: 2)
                    }
                }
            }, out, "duel-lessons-\(sheet + 1).png")
        }

        // 20분 공부, 2분 대결, 5분 공부 = 25분. 공유 타이머의 규칙(transition)으로 셉니다.
        let minute: Int64 = 60000
        func op(_ type: String, _ at: Int64, _ device: String, _ from: [String: Any]) -> [String: Any] {
            (try? DeviceSync.transition(from, ["type": type, "id": "\(type)\(at)\(device)", "at": at, "device": device, "observed": DeviceSync.obj(from, "active"), "subject": "수학"])) ?? [:]
        }
        func total(_ s: [String: Any]) -> Int64 {
            DeviceSync.obj(s, "segments").values.compactMap { $0 as? [String: Any] }.map { DeviceSync.num($0, "end") - DeviceSync.num($0, "start") }.reduce(0, +) / minute
        }
        let record = op("start", minute, "pc", [:]), id = DeviceSync.str(DeviceSync.obj(record, "active"), "id")
        var mine = AppController.DuelPause(duel: "one", session: id, op: "pause\(21 * minute)pc", from: 21 * minute)
        func step(_ s: [String: Any], over: Bool = false) -> String { var h = mine; h.till = over ? 23 * minute : 0; return AppController.duelStep(h, s, "pc") }
        check(step(record) == "pause" && step(record, over: true) == "pause", "duel timer: the countdown pauses a running study, even once the duel is over: the game is never study")
        let duel = op("pause", 21 * minute, "pc", record)
        check(step(duel) == "wait" && step(duel, over: true) == "resume", "duel timer: its own pause waits for the final result, which resumes it")
        let after = op("resume", 23 * minute, "pc", duel)
        check(step(after, over: true).isEmpty && step(after).isEmpty, "duel timer: a second end signal does nothing")
        check(total(op("stop", 28 * minute, "pc", after)) == 25, "duel timer: 20 + 5 minutes make 25")
        check(step(op("takeover", 22 * minute, "phone", duel), over: true).isEmpty, "duel timer: a phone that took the timer keeps it")
        check(step(op("stop", 22 * minute, "pc", duel), over: true).isEmpty, "duel timer: a study I ended stays ended")
        let own = op("pause", 20 * minute, "pc", record)
        check(step(own).isEmpty && step(own, over: true).isEmpty, "duel timer: a pause of my own before it stays")
        mine.from = 22 * minute
        check(step(duel, over: true).isEmpty, "duel timer: not the pause it asked for")
        mine.banked = 12.5; mine.session = "수학|1"
        check(AppController.DuelPause.parse(mine.encoded).map { $0.encoded } == mine.encoded && AppController.DuelPause.parse("2|math|12") == nil, "duel timer: kept across a restart, an older line is dropped")

        let meta = DuelMeta.parse("x", ["room": "r", "host": "a", "guest": "b", "v": 1, "seed": 5, "best": 5, "order": "0,4,8,12,3", "at": 1] as [String: Any])
        check(meta.map { DuelMeta.length($0.seconds) } == "5분 7초", "duel: the invitation adds the five games up to 5분 7초")
        check(DuelMeta.parse("x", ["room": "r", "host": "a", "guest": "b", "v": 1, "seed": 5, "best": 3, "order": "0,4", "at": 1] as [String: Any]) == nil, "duel: a broken invitation is not read")
        func friend(_ version: String, _ state: String, _ seen: Int64, _ viewing: Int64 = 0, phone: Bool = false) -> Member { var m = Member(); m.version = version; m.state = state; m.updated = seen; m.viewingAt = viewing; m.desktopAt = phone ? 0 : viewing; return m }
        let now: Int64 = 10_000_000
        check(DuelDesk.able(friend("2.8.0", "studying", now), now, now) && DuelDesk.able(friend("2.8.1", "off", 0, now - 60_000), now, now), "duel: a friend at a desk, or at the screen, can be asked")
        check(!DuelDesk.able(friend("2.8.1", "off", 0, now - 60_000, phone: true), now, now), "duel: one who only has the phone open cannot")
        check(!DuelDesk.able(friend("2.7.3", "studying", now), now, now) && !DuelDesk.able(friend("1.0.0", "studying", now), now, now) && !DuelDesk.able(friend("2.8.0", "off", now), now, now), "duel: not one on an older version, on the phone only, or away")
        let played = DuelGame(); played.sg = [0, 0, 0, 0, 1, 0, 0, 0] // 첫 판의 준비(FREADY)가 남아 있는 구간
        check(DuelWindow.readySaid(played, 0, 1) && !DuelWindow.readySaid(played, 1, 1) && !DuelWindow.readySaid(played, 0, 5), "duel: between two games ready is asked anew")
        played.wantReady = true; check(DuelWindow.readySaid(played, 0, 5), "duel: and heard once")
    }

    private static func allButtons(_ view: NSView) -> [NSButton] { view.subviews.flatMap { [$0].compactMap { $0 as? NSButton } + allButtons($0) } }
    private static func allWords(_ view: NSView) -> String { view.subviews.map { (($0 as? NSTextField)?.stringValue ?? "") + " " + allWords($0) }.joined() }
    private static func press(_ window: NSWindow?, _ text: String) {
        guard let window else { check(false, "duel: no window for " + text); return }
        // A game's name is also in "민지에게 포스터 수선 신청".
        func find() -> NSButton? {
            let buttons = window.contentView.map(allButtons) ?? []
            return buttons.first { $0.title == text } ?? buttons.first { $0.title.contains(text) && $0.title.hasSuffix(" 신청") == text.hasSuffix(" 신청") }
        }
        // 준비 lights up with the stage's first frame.
        guard waitFor({ find()?.isEnabled == true }), let b = find() else { check(false, "duel: no button " + text); return }
        b.performClick(nil); RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
    private static func shot(_ window: NSWindow?, _ out: URL, _ name: String) { if let view = window?.contentView { view.layoutSubtreeIfNeeded(); save(capture(view), out, name) } }

    /// 두 사람의 창을 한 방에 놓고 신청·거절·수락·경기·결과·기권까지 갑니다.
    private static func checkDuelOnline(_ code: String, _ out: URL) {
        guard let base = Invite.parse(code), base.key.isEmpty else { return }
        let invite = base.withRoom(Room.randomId(20)), a = Room.randomId(12), b = Room.randomId(12)
        let made = Room.json(["rooms/\(invite.roomId)/owner": a, "rooms/\(invite.roomId)/name": "시험 교실", "rooms/\(invite.roomId)/approved/\(a)": true, "rooms/\(invite.roomId)/approved/\(b)": true,
                              "access/\(a)/\(invite.roomId)": true, "access/\(b)/\(invite.roomId)": true] as [String: Any])
        _ = finish { try await Room.call("PATCH", invite.url("", ""), made) }
        let roomA = StudyRooms(invite: invite, me: a, token: { "" }), roomB = StudyRooms(invite: invite, me: b, token: { "" })
        func status(_ name: String) -> [String: Any] { ["name": name, "look": "boy", "style": "b120310", "state": "studying", "subject": "수학", "minutes": 5, "updated": Room.serverTime] }
        roomA.publish(status("능이")); roomB.publish(status("민지"))
        var begunA = 0, endedA = 0, begunB = 0, endedB = 0, quiet = false
        func desk(_ rooms: StudyRooms, _ me: String, _ name: String, _ kind: Int, _ hush: @escaping () -> Bool, _ begun: @escaping () -> Void, _ ended: @escaping () -> Void) -> DuelDesk {
            var pet = Animal(); pet.kind = kind; let shown = pet
            return DuelDesk(DuelHost(rooms: { rooms }, me: { me }, device: { me }, name: { name }, pet: { shown }, quiet: hush, begun: { _ in begun() }, ended: { _ in ended() }))
        }
        let deskA = desk(roomA, a, "능이", 2, { false }, { begunA += 1 }, { endedA += 1 }), deskB = desk(roomB, b, "민지", 8, { quiet }, { begunB += 1 }, { endedB += 1 })
        roomA.duelInvited = { channel, from, id, at in deskA.invited(channel, from, id, at) }
        roomB.duelInvited = { channel, from, id, at in deskB.invited(channel, from, id, at) }
        defer { deskA.dispose(); deskB.dispose(); roomA.dispose(); roomB.dispose(); try? Settings.set("duelNow", "") }
        guard waitFor({ deskA.friends().count == 1 && deskB.friends().count == 1 }) else { check(false, "duel: the two see each other"); return }
        deskA.open()
        press(deskA.window, "5판 3선승"); press(deskA.window, "전체 랜덤"); shot(deskA.window, out, "duel-setup-5.png")
        press(deskA.window, "한 판"); press(deskA.window, "직접 고르기"); press(deskA.window, "포스터"); shot(deskA.window, out, "duel-setup.png")
        quiet = true; press(deskA.window, " 신청")
        check(waitFor { deskA.window?.at == .setup && deskA.link == nil && allWords(deskA.window?.contentView ?? NSView()).contains(DuelDesk.blocked) }, "duel: a hushed friend turns the invitation down without a word")
        quiet = false
        func card() -> DuelCard? { NSApp.windows.compactMap { $0 as? DuelCard }.first { $0.isVisible } }
        func says(_ text: String) -> Bool { allWords(deskA.window?.contentView ?? NSView()).contains(text) }
        func budget(_ closed: Bool) { _ = finish { try await Room.call("PATCH", invite.url("", ""), Room.json(["duelBudget/closed": closed] as [String: Any])) } }
        // 수락 전에 무료 한도가 닫히면 신청만 거두고 고른 것은 그대로 둡니다. 풀려도 저절로 다시 보내지 않습니다.
        press(deskA.window, " 신청"); check(waitFor { card() != nil }, "duel: an invitation before the limit"); budget(true); deskA.askShut()
        check(waitFor { deskA.window?.at == .setup && deskA.shut && says(DuelDesk.withdrawn) && card() == nil }, "duel: the limit takes back what was not accepted"); shot(deskA.window, out, "duel-shut.png")
        budget(false); deskA.askShut(); check(waitFor { !deskA.shut } && deskA.link == nil, "duel: it opens again, and nothing is sent by itself")
        // 서로 동시에 신청: 하나만 남습니다.
        deskB.open(); press(deskB.window, "포스터"); press(deskA.window, " 신청"); press(deskB.window, " 신청")
        check(waitFor { !deskA.sending && !deskB.sending && (deskA.link != nil) != (deskB.link != nil) && card() != nil }, "duel: two crossing invitations leave one")
        press(card(), "거절"); check(waitFor { deskA.link == nil && deskB.link == nil }, "duel: turning it down ends it"); deskB.window?.forceClose()
        press(deskA.window, " 신청")
        guard waitFor({ card() != nil }) else { check(false, "duel: the invitation shows at the friend's"); return }
        shot(deskA.window, out, "duel-waiting.png"); shot(card(), out, "duel-card.png")
        check(card()?.canBecomeKey == false, "duel: the card takes no key, so no Return accepts it")
        press(card(), "수락")
        check(waitFor { deskA.window?.at == .play && deskB.window?.at == .play }, "duel: both are on the stage")
        check(waitFor { deskA.window?.lesson?.lessonStep == 0 && deskB.window?.lesson != nil }, "duel: both see how to play while they get ready")
        shot(deskA.window, out, "duel-ready.png")
        check(deskA.window?.turn(124) == true && deskA.window?.lesson?.lessonStep == 1, "duel: the arrows turn its steps")
        check(deskA.window?.turn(49) == true && deskA.link?.game.wantReady == false && deskA.window?.turn(36) == false, "duel: the space bar does not skip it by accident, Return may")
        func call(_ w: DuelWindow?) -> NSButton? { (w?.contentView.map(allButtons) ?? []).first { $0.title.hasPrefix("준비") } }
        for words in [DuelWindow.readyWords(false, false, false), DuelWindow.readyWords(false, true, false), DuelWindow.readyWords(false, false, true), DuelWindow.readyWords(true, false, false)] {
            check((words as NSString).size(withAttributes: [.font: PixelTheme.font(24)]).width < 400 - 24 - 24, "duel: ready fits the narrowest window: " + words)
        }
        check(call(deskA.window)?.title == "준비하기 · 눌러야 시작해요" && (call(deskA.window)?.frame.width ?? 0) > (deskA.window?.contentView?.bounds.width ?? 9999) * 0.9 && (call(deskA.window)?.frame.height ?? 0) >= 46, "duel: the ready button cannot be missed")
        press(deskA.window, "준비")
        check(waitFor { call(deskA.window)?.title == "준비 완료 · 상대를 기다려요" && call(deskB.window)?.title == "준비하기 · 상대가 기다려요" }, "duel: ready is answered, and the friend is told that someone waits")
        shot(deskA.window, out, "duel-ready-said.png"); shot(deskB.window, out, "duel-ready-peer.png")
        press(deskB.window, "준비")
        check(waitFor { begunA == 1 && begunB == 1 }, "duel: the countdown tells the study timer, once")
        check(waitFor { deskA.link?.phase == 3 && deskB.link?.phase == 3 }, "duel: both play")
        let until = Date().addingTimeInterval(4)
        while Date() < until {
            for desk in [deskA, deskB] {
                guard let link = desk.link, link.phase == 3, link.game.sealTick(0) < 0, Int.random(in: 0..<3) == 0 else { continue }
                link.game.botSeed = Int.random(in: 1..<1_000_000_000)
                let v = link.game.botInput(link.side, link.game.tick); if v >= 0 { link.game.emit(v, 0) }
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        }
        shot(deskA.window, out, "duel-play.png")
        deskA.leave()
        check(waitFor { deskA.window?.at == .result && deskB.window?.at == .result }, "duel: both see the result")
        check(deskB.link?.game.fn[DuelGame.FW] == 2 && deskB.link?.game.fn[DuelGame.FWHY] == DuelGame.QUIT && endedA == 1 && endedB == 1, "duel: leaving hands it to the other, and the study timer hears it once")
        shot(deskB.window, out, "duel-result.png")
        press(deskA.window, "다른 종목"); press(deskA.window, "한 판"); press(deskA.window, "종이공"); press(deskA.window, "잠깐 연습")
        check(deskA.window?.at == .practice && !deskA.busy, "duel: practice needs no friend")
        check(waitFor { deskA.window?.lesson != nil }, "duel: practice starts with how to play"); RunLoop.main.run(until: Date().addingTimeInterval(1.5)); shot(deskA.window, out, "duel-lesson.png")
        press(deskA.window, "건너뛰고 시작")
        RunLoop.main.run(until: Date().addingTimeInterval(3.6))
        deskA.window?.press(124, true); RunLoop.main.run(until: Date().addingTimeInterval(0.6)); shot(deskA.window, out, "duel-practice.png")
        press(deskA.window, "연습 끝내고"); press(deskA.window, "친구별 전적"); RunLoop.main.run(until: Date().addingTimeInterval(0.5)); shot(deskA.window, out, "duel-scores.png")
        // 기권하며 창을 닫으면 대결 연결도 끝나야 하고, 앱을 다시 켰는데 그 대결이나 방이 이미 없으면 멈춰 둔 공부를 풀어 줍니다.
        deskA.drop(); deskB.drop()
        guard let other = deskA.friends().first else { check(false, "duel: the friend is still there"); return }
        Task { @MainActor in _ = await deskA.invite(other, best: 1, order: [14]) }
        guard waitFor({ card() != nil }) else { check(false, "duel: once more"); return }
        press(card(), "수락"); check(waitFor { deskA.link?.game.wantReady = true; deskB.link?.game.wantReady = true; return deskA.link?.phase == 3 }, "duel: and begun")
        deskA.window?.forceClose(); deskA.leave(); check(waitFor { deskA.link == nil }, "duel: a forfeit with the window closed leaves no connection behind")
        deskA.retry = 20_000_000
        for lost in [invite.roomId, Room.randomId(20)] {
            let before = endedA; try? Settings.set("duelNow", "\(lost)|\(Room.randomId(20))|0"); deskA.restore()
            check(waitFor { endedA == before + 1 } && Settings.get("duelNow").isEmpty, "duel: a duel or a room gone meanwhile lets the study go on")
        }
    }
}
