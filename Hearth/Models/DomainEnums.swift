import Foundation

enum GroceryAisle: String, CaseIterable, Identifiable, Codable, Sendable {
    case produce
    case meatAndSeafood
    case dairyAndEggs
    case bakery
    case pantry
    case cannedAndJarred
    case spicesAndOils
    case frozen
    case beverages
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .produce: return "Produce"
        case .meatAndSeafood: return "Meat & Seafood"
        case .dairyAndEggs: return "Dairy & Eggs"
        case .bakery: return "Bakery & Bread"
        case .pantry: return "Pantry & Grains"
        case .cannedAndJarred: return "Canned & Jarred"
        case .spicesAndOils: return "Spices & Oils"
        case .frozen: return "Frozen"
        case .beverages: return "Beverages"
        case .other: return "Other"
        }
    }

    var sfSymbol: String {
        switch self {
        case .produce: return "leaf"
        case .meatAndSeafood: return "fish"
        case .dairyAndEggs: return "drop"
        case .bakery: return "birthday.cake"
        case .pantry: return "bag"
        case .cannedAndJarred: return "cylinder"
        case .spicesAndOils: return "flask"
        case .frozen: return "snowflake"
        case .beverages: return "cup.and.saucer"
        case .other: return "basket"
        }
    }

    var sortOrder: Int {
        switch self {
        case .produce: return 0
        case .meatAndSeafood: return 1
        case .dairyAndEggs: return 2
        case .bakery: return 3
        case .pantry: return 4
        case .cannedAndJarred: return 5
        case .spicesAndOils: return 6
        case .frozen: return 7
        case .beverages: return 8
        case .other: return 9
        }
    }
}

enum MealSlot: String, CaseIterable, Identifiable, Codable, Sendable {
    case breakfast
    case lunch
    case dinner
    case snack

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .lunch: return "Lunch"
        case .dinner: return "Dinner"
        case .snack: return "Snack"
        }
    }

    var sfSymbol: String {
        switch self {
        case .breakfast: return "sunrise"
        case .lunch: return "sun.max"
        case .dinner: return "moon.stars"
        case .snack: return "carrot"
        }
    }

    var sortOrder: Int {
        switch self {
        case .breakfast: return 0
        case .lunch: return 1
        case .dinner: return 2
        case .snack: return 3
        }
    }
}

enum MeasurementPreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case original
    case us
    case metric

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .original: return "Original"
        case .us: return "US"
        case .metric: return "Metric"
        }
    }
}

enum RecipeSortOption: String, CaseIterable, Identifiable, Codable, Sendable {
    case newest
    case alphabetical
    case quickest
    case favoritesFirst

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .newest: return "Newest"
        case .alphabetical: return "A–Z"
        case .quickest: return "Quickest"
        case .favoritesFirst: return "Favorites First"
        }
    }

    var sfSymbol: String {
        switch self {
        case .newest: return "clock"
        case .alphabetical: return "textformat.abc"
        case .quickest: return "bolt"
        case .favoritesFirst: return "heart"
        }
    }
}

enum ImportSource: String, CaseIterable, Identifiable, Codable, Sendable {
    case manual
    case webURL
    case cookbookScan
    case pastedText
    case sample

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .manual: return "Manual Entry"
        case .webURL: return "Web Clipper"
        case .cookbookScan: return "Cookbook Scan"
        case .pastedText: return "Pasted Text"
        case .sample: return "Hearth Starter"
        }
    }
}
