import Foundation

// Only the operator assigns the private inbox entry. The receipt travels with the wallet.
enum PlayRecovery {
    static func key(_ uid: String, _ award: String) -> String {
        guard !uid.isEmpty, ["grant400","reset2000","notice"].contains(award) else { return "" }
        return award + "-" + DeviceSync.hash("play1213/" + uid)
    }
    static func message(_ award: String) -> String {
        let intro = "메리 크리스마스!\n올해도 함께 공부해 줘서 고마워요.\n따뜻한 연말 보내세요!\n\n"
        if award == "reset2000" { return "가위바위보 보상 오류로\n이전 유료 구매품을 모두 회수하고\n별 잔액을 2,000개로 조정했어요.\n공부 기록과 무료·선물 품목은 유지됩니다.\n불편을 드려 죄송합니다." }
        return intro + (award == "grant400" ? "크리스마스 선물로\n별 400개를 넣어 뒀어요." : "교실 친구들에게\n크리스마스 선물을 준비했어요.")
    }
    static func patch(_ profile: [String:Any], _ uid: String, _ award: String, _ now: Int64, _ gifts: Int, _ received: [String]) throws -> [String:Any] {
        let stamp = key(uid, award)
        func get(_ field: String) -> String { DeviceSync.str(profile, field) }
        guard !stamp.isEmpty, get("playReceipt") != stamp else { return [:] }
        var patch: [String:Any] = ["playReceipt":stamp]
        if award == "grant400" {
            let parts = (get("petExtra").isEmpty ? "0:0" : get("petExtra")).split(separator: ":", omittingEmptySubsequences:false)
            guard parts.count == 2, let plus = Int(parts[0]), let minus = Int(parts[1]), plus >= 0, minus >= 0, plus <= Int(Int32.max) - 400 else { throw RoomError("별 기록을 확인한 뒤 다시 지급할게요.") }
            patch["petExtra"] = "\(plus + 400):\(minus)"
        }
        guard award == "reset2000" else { return patch }
        patch["petSince"] = "\(now):0"
        patch["petExtra"] = "\(2000 + gifts):0"
        for field in ["petOwn","petRoom","petLocks","petTreats"] { patch[field] = "" }
        for field in ["pet","pet2"] {
            if var pet = Animal.parse(get(field)) {
                pet.hat = 0; pet.neck = 0; pet.bed = 0; pet.bowl = 0; pet.house = 0
                pet.desk = [0,0,0,0]; patch[field] = pet.code
            }
        }
        let free = get("lookOwn").split(separator:",").map(String.init).filter { $0.hasPrefix("~") }
        patch["lookOwn"] = LookShop.merge(free.joined(separator:","), received.filter(GiftBox.lookGift).map { "~" + $0 }.joined(separator:","))
        let old = Look.parse(get("style"), girl:false).withExtras(get("extra"))
        let plain = Look(girl:old.girl, 0, 0, 0, 0, 0, 0).withExtras("0\(old.skin)00\(old.leftHanded ? 1 : 0)000")
        patch["style"] = plain.code; patch["extra"] = plain.extra; patch["customization"] = Customization.legacy(plain).data()
        return patch
    }
}
