import Foundation
enum SocialProfile {
 static let fields=[("left","seatmate"),("right","seatmateRight"),("viewRoom","viewRoom"),
  // The classroom (2026-12-07): layout and who sits where; left/right above stay for older versions.
  ("classroom","classroom"),
  // The desk pet (2026-12-05): what it is, what was bought, its put-away switch, the wardrobe's locks. The balance is never stored.
  ("pet","animal"),("petOwn","animalOwn"),("petTreats","animalTreats"),("petOff","animalOff"),("petLocks","animalLocks"),
  // When the stars began (v0.10): every device counts from the same moment.
  ("petSince","animalSince"),
  // Stars from play and lost bets, today's play, the pet room's look, the second pet (2026-12-07).
  ("petExtra","animalExtra"),("petPlay","animalPlay"),("petBets","animalBets"),("playReceipt","playReceipt"),("petRoom","animalRoom"),("pet2","animal2"),
  // Today's feeling, picked with the subject (v0.16).
  ("feeling","feeling"),
  // The character's bought looks (2026-12-09): merged, never replaced, so no device loses what it was given.
  ("rentals","rentals"),("soldLooks","soldLooks"),("outfits","outfits"),("lookOwn","lookOwn")] + Extras.fields.map{($0,$0)}
 static func capture() -> [String:Any] {Dictionary(uniqueKeysWithValues:fields.map{($0.0,Settings.get($0.1) as Any)})}
 // 4096: what the pet owns outgrew 128 characters with v0.10, and every look on sale passed 1024 with v0.14 (older apps skip a longer value).
 static func apply(_ profile: [String:Any]) throws {
     var changes: [(String, String)] = []
     // Bought here and not sent yet: receipts, tickets and prints are joined, so a pull never takes them back. A reset wallet replaces everything once.
     let receipt = DeviceSync.str(profile, "playReceipt"), reset = receipt.hasPrefix("reset2000-") && receipt != Settings.get("playReceipt")
     let corrected = !DeviceSync.str(profile,"soldLooks").isEmpty || receipt.hasPrefix("reset2000-")
     for (key, setting) in fields {
         guard let value = profile[key] as? String, value.count <= 16384 else { continue }
         changes.append((setting, setting == "lookOwn" && !corrected ? LookShop.merge(Settings.get("lookOwn"), value) : reset ? value : Extras.join(setting, Settings.get(setting), value)))
     }
     let left = DeviceSync.str(profile, "left")
     if !left.isEmpty && left == DeviceSync.str(profile, "right") { changes.append(("seatmateRight", "")) }
     if !changes.isEmpty { try Settings.setMany(changes: changes) }
 }
 static func missing(_ remote: [String:Any],_ local: [String:Any]) -> [String:Any] {local.filter { item in remote[item.key] == nil && (item.key == "invite" || fields.contains(where:{$0.0 == item.key})) }}
}
