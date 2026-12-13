import Foundation

// Only the operator assigns the private inbox entry. The receipt travels with the wallet.
enum PlayRecovery {
    static func key(_ uid: String, _ award: String) -> String {
        guard !uid.isEmpty, ["grant400","reset2000","notice"].contains(award) else { return "" }
        return award + "-" + DeviceSync.hash("play1213/" + uid)
    }
    static func message(_ award: String) -> String {
        let intro = "가위바위보에서 아이템을 함께 쓰면 지지 않는 문제가 있어 규칙을 고쳤어요.\n이제 한 번에 한 장만 쓸 수 있고, 비겨도 판돈은 그대로예요.\n\n"
        if award == "reset2000" { return intro + "구매 시점을 구분할 수 없어 이전에 산 유료 품목도 함께 회수하고 별 잔액을 2,000개로 조정했어요.\n공부 기록과 무료로 받거나 선물 받은 품목은 그대로예요." }
        return intro + (award == "grant400" ? "불편을 드려 죄송해요. 보상으로 별 400개를 더 드렸어요." : "기존 회원에게 보상과 잔액 조정을 적용합니다.")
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
        patch["lookOwn"] = LookShop.merge(free.joined(separator:","), received.map { "~" + $0 }.joined(separator:","))
        let old = Look.parse(get("style"), girl:false).withExtras(get("extra"))
        let plain = Look(girl:old.girl, 0, 0, 0, 0, 0, 0).withExtras("0\(old.skin)00\(old.leftHanded ? 1 : 0)000")
        patch["style"] = plain.code; patch["extra"] = plain.extra; patch["customization"] = Customization.legacy(plain).data()
        return patch
    }
}
