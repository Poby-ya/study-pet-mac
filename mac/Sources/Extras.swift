import Foundation
enum Extras {
    static var minutes = 0, held = 0
    static var changed: (() -> Void)?
    static func get(_ key:String) -> String { Settings.get(key) }
    static func set(_ key:String,_ value:String) throws { try Settings.set(key,value); changed?() }
    static let fields = "arcadeStats jumpSkin album tour views wishes passes expenses costs petCosts petGifts scent aura tickets usedTickets ledger".split(separator:" ").map(String.init)
    static func map(_ text:String) -> [String:Int] {
        var m=[String:Int]()
        for row in text.split(separator:",") { let f=row.split(separator:":"); if f.count==2,let n=Int(f[1]),n>=0 { m[String(f[0])]=n } }
        return m
    }
    static func pack(_ m:[String:Int]) -> String { m.keys.sorted().map { $0+":"+String(m[$0]!) }.joined(separator:",") }
    static func merge(_ a:String,_ b:String) -> String { pack(map(a).merging(map(b),uniquingKeysWith:max)) }
    /// One profile value from two devices: receipts and prints keep the larger count, lists keep every entry, the rest is the newer one.
    static func join(_ field:String,_ old:String,_ now:String) -> String {
        if ["passes","expenses","costs","petCosts","album","ledger"].contains(field) { return merge(old,now) }
        // The later picnic and the longer-lasting scent or aura win; a finished picnic stays in the album, so an old one never comes back.
        func last(_ s:String,_ n:Int) -> Int64 { let f=s.split(separator:":",omittingEmptySubsequences:false); return f.count==n ? Int64(f[n-1]) ?? -1 : -1 }
        if field == "tour" { return last(old,4)>last(now,4) ? old : now }
        if field == "scent" || field == "aura" { return last(old,2)>last(now,2) ? old : now }
        if field == "arcadeStats" { return old.isEmpty ? now : now.isEmpty ? old : stats(old,now) }
        guard ["tickets","usedTickets","petGifts"].contains(field) else { return now }
        var seen=Set<String>()
        return (old.split(separator:",")+now.split(separator:",")).map(String.init).filter { seen.insert($0).inserted }.joined(separator:",")
    }
    /// Game records from two devices: today's counts from the later day, the best level of each game, every stamp on the map.
    static func stats(_ a:String,_ b:String) -> String {
        let length = max(a.components(separatedBy:",").count,b.components(separatedBy:",").count)
        let size = length > 24 ? 26 : length > 20 ? 24 : 20
        func ints(_ s:String) -> [Int] { var r=[Int](repeating:0,count:size); for (i,f) in s.split(separator:",",omittingEmptySubsequences:false).prefix(size).enumerated() { r[i]=Int(f) ?? 0 }; return r }
        let x=ints(a), y=ints(b), day=x[0]>y[0] ? x : y
        var merged = day
        for i in 1..<size {
            if i < 4 || i == 20 || i == 21 || i == 24 { merged[i] = x[0] == y[0] ? max(x[i],y[i]) : day[i] }
            else if (12..<20).contains(i) { merged[i] = x[i] | y[i] }
            else { merged[i] = max(x[i],y[i]) }
        }
        return merged.map(String.init).joined(separator:",")
    }
    /// What each kind of trade came to, for the star book alone (the balance never reads it): "device-kind:stars".
    static func log(_ kind:String,_ stars:Int) {
        if stars<=0 || AnimalShop.unlimited { return }
        let id=device();var m=map(get("ledger"));m[id+"-"+kind,default:0] += stars
        try? Settings.setMany(("ledger",pack(m)),("shopDevice",id))
    }
    static func logged(_ kind:String) -> Int { map(get("ledger")).filter { $0.key.hasSuffix("-"+kind) }.values.reduce(0,+) }
    static func device() -> String {
        let id=get("shopDevice")
        return id.isEmpty ? String(UUID().uuidString.replacingOccurrences(of:"-",with:"").lowercased().prefix(16)) : id
    }
    static var total:Int { held + map(get("passes")).values.reduce(0,+) + map(get("expenses")).values.reduce(0,+) }
    static func owns(_ key:String) -> Bool { map(get("passes"))[key] != nil }
    @discardableResult static func buy(_ key:String,_ price:Int,_ minutes:Int) throws -> Bool {
        var m=map(get("passes")); if m[key] != nil { return true }
        guard price>=0, AnimalShop.balance(minutes)>=price else {return false}
        m[key]=AnimalShop.unlimited ? 0 : price; try set("passes",pack(m)); return true
    }
    @discardableResult static func spend(_ category:String,_ price:Int,_ changes:[(String,String)] = []) throws -> Bool {
        guard price>=0, AnimalShop.balance(minutes)>=price else {return false}
        let id=device()
        var m=map(get("expenses"));m[id+"-"+category,default:0] += AnimalShop.unlimited ? 0 : price
        try Settings.setMany(changes:changes+[("expenses",pack(m)),("shopDevice",id)])
        changed?();return true
    }
    static func active(_ key:String) -> Int {
        let a=get(key).split(separator:":")
        guard a.count==2,let n=Int(a[0]),let end=Int(a[1]),end > (key=="aura" ? minutes : Wardrobe.now) else {return 0}
        return n
    }
    /// How long what is in use still lasts. An aura counts studied minutes, so it waits while the timer does.
    static func left(_ key:String) -> String {
        if active(key)==0 { return "" }
        if key=="drink" { return "이번 공부 동안" }
        let until=Int(get(key).split(separator:":")[1]) ?? 0
        if key=="aura" { return "공부 \(until-minutes)분 남음" }
        let left=max(1,(until-Wardrobe.now+59)/60)
        return left>=60 ? "\(left/60):" + String(format:"%02d",left%60) + " 남음" : "\(left)분 남음" // 1:30 남음: the long form ran into the card's edge
    }
    static func kind(_ i:Int) -> String { i<3 ? "drink" : i<6 ? "scent" : "aura" }
    static func cost(_ i:Int) -> Int { i<3 ? 40 : i<6 ? 80 : 30 }
    static func use(_ i:Int) throws -> Bool {
        let k=kind(i), ticket="fx"+String(i+1)
        var used=Set(get("usedTickets").split(separator:",").map(String.init))
        let free=get("tickets").split(separator:",").map(String.init).contains(ticket) && used.insert(ticket).inserted
        let end=k=="aura" ? minutes+60 : k=="drink" ? Int.max : Wardrobe.now+86400
        return try spend(k,free ? 0 : cost(i),[(k,"\(i%3+1):\(end)"),("usedTickets",used.sorted().joined(separator:","))])
    }
    static let views = ["들판","정원","마을","호수","연못","바다 등대","크리스마스","벚꽃길","비 오는 도시","바닷속","오로라","야간 열차","한옥 대청마루","파리 다락방","구름 위 비행선","대나무 숲","해안 마을","불꽃놀이 축제","눈 덮인 온천"]
    static let themes = ["벚꽃 소풍","여름 바다","심해 우체국","한옥 서당","심야 베이커리","마법 도서관","달빛 천문대","우주 비행","비 오는 날","겨울밤","눈꽃 온천","한밤의 기차역","숲속 연구소","레트로 오락실","파자마 캠핑"]
    static let effects = ["크림 파르페","라떼 아트","유자차","향초","인센스","생화","벚꽃비","반딧불","눈꽃"]
}
