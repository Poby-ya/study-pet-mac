import Foundation
enum Extras {
    static var minutes = 0, held = 0
    static var changed: (() -> Void)?
    static func get(_ key:String) -> String { Settings.get(key) }
    static func set(_ key:String,_ value:String) throws { try Settings.set(key,value); changed?() }
    static let fields = "arcadeStats jumpSkin album tour views wishes passes expenses costs petCosts petGifts scent aura tickets usedTickets".split(separator:" ").map(String.init)
    static func map(_ text:String) -> [String:Int] {
        var m=[String:Int]()
        for row in text.split(separator:",") { let f=row.split(separator:":"); if f.count==2,let n=Int(f[1]),n>=0 { m[String(f[0])]=n } }
        return m
    }
    static func pack(_ m:[String:Int]) -> String { m.keys.sorted().map { $0+":"+String(m[$0]!) }.joined(separator:",") }
    static func merge(_ a:String,_ b:String) -> String { pack(map(a).merging(map(b),uniquingKeysWith:max)) }
    static var total:Int { held + map(get("passes")).values.reduce(0,+) + map(get("expenses")).values.reduce(0,+) }
    static func owns(_ key:String) -> Bool { map(get("passes"))[key] != nil }
    @discardableResult static func buy(_ key:String,_ price:Int,_ minutes:Int) throws -> Bool {
        var m=map(get("passes")); if m[key] != nil { return true }
        guard price>=0, AnimalShop.balance(minutes)>=price else {return false}
        m[key]=AnimalShop.unlimited ? 0 : price; try set("passes",pack(m)); return true
    }
    @discardableResult static func spend(_ category:String,_ price:Int,_ changes:[(String,String)] = []) throws -> Bool {
        guard price>=0, AnimalShop.balance(minutes)>=price else {return false}
        var id=get("shopDevice")
        if id.isEmpty { id=String(UUID().uuidString.replacingOccurrences(of:"-",with:"").prefix(16)) }
        var m=map(get("expenses"));m[id+"-"+category,default:0] += AnimalShop.unlimited ? 0 : price
        try Settings.setMany(changes:changes+[("expenses",pack(m)),("shopDevice",id)])
        changed?();return true
    }
    static func active(_ key:String) -> Int {
        let a=get(key).split(separator:":")
        guard a.count==2,let n=Int(a[0]),let end=Int(a[1]),end > (key=="aura" ? minutes : Wardrobe.now) else {return 0}
        return n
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
