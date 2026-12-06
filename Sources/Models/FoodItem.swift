import Foundation

enum FoodCategory: String, CaseIterable, Identifiable {
    case meals = "Meals"
    case snacks = "Snacks"
    case desserts = "Desserts"

    var id: String { rawValue }

    // How many of this category Mochi can have per day.
    var dailyLimit: Int {
        switch self {
        case .meals: return 3
        case .snacks: return 5
        case .desserts: return 1
        }
    }
}

struct FoodItem: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let emoji: String
    let energyPoints: Int
    let category: FoodCategory
}

enum FoodCatalog {
    static let meals: [FoodItem] = [
        FoodItem(name: "Cheeseburger", emoji: "🍔", energyPoints: 18, category: .meals),
        FoodItem(name: "Taco", emoji: "🌮", energyPoints: 14, category: .meals),
        FoodItem(name: "Pizza Slice", emoji: "🍕", energyPoints: 16, category: .meals),
        FoodItem(name: "Rice Bowl", emoji: "🍚", energyPoints: 12, category: .meals),
    ]

    static let snacks: [FoodItem] = [
        FoodItem(name: "Chips", emoji: "🍟", energyPoints: 3, category: .snacks),
        FoodItem(name: "Cookie", emoji: "🍪", energyPoints: 4, category: .snacks),
        FoodItem(name: "Apple", emoji: "🍎", energyPoints: 2, category: .snacks),
        FoodItem(name: "Popcorn", emoji: "🍿", energyPoints: 3, category: .snacks),
        FoodItem(name: "Pretzel", emoji: "🥨", energyPoints: 2, category: .snacks),
    ]

    static let desserts: [FoodItem] = [
        FoodItem(name: "Cake Slice", emoji: "🍰", energyPoints: 10, category: .desserts),
        FoodItem(name: "Ice Cream", emoji: "🍦", energyPoints: 8, category: .desserts),
    ]

    static func items(for category: FoodCategory) -> [FoodItem] {
        switch category {
        case .meals: return meals
        case .snacks: return snacks
        case .desserts: return desserts
        }
    }
}
