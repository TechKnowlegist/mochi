import Foundation

enum GiftType {
    case wearable
    case toy
}

enum GiftRarity: String {
    case common = "Common"
    case rare = "Rare"
    case superRare = "Super Rare"
}

struct GiftItem: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let emoji: String
    let type: GiftType
    let rarity: GiftRarity
}

enum GiftCatalog {
    static let all: [GiftItem] = [
        GiftItem(name: "Tiny Party Hat", emoji: "🎉", type: .wearable, rarity: .common),
        GiftItem(name: "Bandana", emoji: "🧣", type: .wearable, rarity: .common),
        GiftItem(name: "Bow Tie", emoji: "🎀", type: .wearable, rarity: .common),
        GiftItem(name: "Bouncy Ball", emoji: "🎾", type: .toy, rarity: .common),
        GiftItem(name: "Little Crown", emoji: "👑", type: .wearable, rarity: .rare),
        GiftItem(name: "Sunglasses", emoji: "🕶️", type: .wearable, rarity: .rare),
        GiftItem(name: "Shooting Star", emoji: "🌠", type: .toy, rarity: .superRare),
        GiftItem(name: "Tiny Wizard Hat", emoji: "🪄", type: .wearable, rarity: .superRare),
    ]

    // Weighted so common items show up far more often than the super rares —
    // keeps the rare ones feeling like an actual event when they land.
    static func rollRandomGift() -> GiftItem {
        let weight: (GiftItem) -> Double = { item in
            switch item.rarity {
            case .common: return 5
            case .rare: return 2
            case .superRare: return 0.5
            }
        }
        let total = all.reduce(0) { $0 + weight($1) }
        var roll = Double.random(in: 0..<total)
        for item in all {
            let w = weight(item)
            if roll < w { return item }
            roll -= w
        }
        return all[0]
    }
}
