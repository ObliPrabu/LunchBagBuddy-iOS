import Foundation

struct Food: Identifiable {
    let id: String
    let name: String
    let group: String
    let allergens: Set<String>
    let kind: String
    let emoji: String
    /// About how much one kid needs; empty for foods the admin added.
    var amount = ""
    /// The cuisines that bring this food; empty for the ordinary ones every cuisine has.
    var cuisines: Set<String> = []

    var hasGluten: Bool { allergens.contains("Gluten") }

    /// What to call it. Gluten-free families see which things to buy specially.
    func label(glutenFree: Bool) -> String {
        glutenFree && hasGluten ? "Gluten-free \(name.lowercased())" : name
    }
}

struct Dish {
    let name: String
    let needs: [String]
    let meals: Set<String>
    let how: String
    /// 1 no cooking, 2 quick, 3 takes a while.
    var effort: Int = 2
    var cuisines: Set<String> = []

    /// The instructions, one sentence to a step.
    var steps: [String] {
        var found: [String] = []
        how.enumerateSubstrings(in: how.startIndex..<how.endIndex, options: .bySentences) { sentence, _, _, _ in
            let step = sentence?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !step.isEmpty { found.append(step) }
        }
        return found
    }
}

enum Diet: String, CaseIterable, Identifiable {
    case everything, vegetarian, vegan

    var id: String { rawValue }
    var title: String {
        switch self {
        case .everything: return "Eats everything"
        case .vegetarian: return "Vegetarian"
        case .vegan: return "Vegan"
        }
    }
    var detail: String {
        switch self {
        case .everything: return "No food groups left out"
        case .vegetarian: return "No meat or fish"
        case .vegan: return "No meat, fish, dairy or eggs"
        }
    }
    var excluded: Set<String> {
        switch self {
        case .everything: return []
        case .vegetarian: return ["meat", "fish"]
        case .vegan: return ["meat", "fish", "animal"]
        }
    }
}

/// `any` shows everything.
enum Cuisine: String, CaseIterable, Identifiable {
    case any, american, mexican, italian, indian, chinese, japanese, korean, mediterranean, thai, filipino

    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

enum Meal: String, CaseIterable, Identifiable {
    case breakfast, lunch, snack, dinner

    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

/// What this child must not be given.
struct Rules {
    var diet: Diet = .everything
    var blockedFoods: Set<String> = []
    var blockedAllergens: Set<String> = []
}

/// A dish idea, plus the foods it needs that weren't picked.
struct Idea: Identifiable {
    let dish: Dish
    let missing: [String]
    var id: String { dish.name }
}

/// The deciding part of the app. Android has the same rules in
/// LunchPicker.kt - change both together. Gluten-free is not a filter: every
/// food with gluten has a gluten-free version in shops, so the screens relabel
/// those foods instead (see `Food.label`).
enum LunchPicker {
    static let maxMissing = 2

    static func unsafeFoods(_ rules: Rules) -> Set<String> {
        Set(Catalog.foods
            .filter { rules.blockedFoods.contains($0.id) || rules.diet.excluded.contains($0.kind)
                || !$0.allergens.isDisjoint(with: rules.blockedAllergens) }
            .map(\.id))
    }

    static func isSafe(_ dish: Dish, _ rules: Rules) -> Bool {
        unsafeFoods(rules).isDisjoint(with: dish.needs)
    }

    /// Another dish to make when `missing` foods turn out not to be at home: the
    /// best one that needs none of them, or nil if there isn't one.
    static func another(than current: Dish, missing: Set<String>, meal: Meal, have: Set<String>,
                        rules: Rules, maxEffort: Int, cuisine: Cuisine = .any) -> Dish? {
        var without = rules
        without.blockedFoods.formUnion(missing)
        return ideas(meal, picked: have.subtracting(missing), rules: without, maxEffort: maxEffort, cuisine: cuisine)
            .first { $0.dish.name != current.name }?.dish
    }

    /// Dishes for this meal that use at least one picked food, need at most
    /// `maxMissing` others, and contain nothing unsafe. The ones needing the
    /// least extra shopping come first.
    ///
    /// Choosing a cuisine is asking to see its dishes, so those are all listed
    /// however much shopping they need.
    static func ideas(_ meal: Meal, picked: Set<String>, rules: Rules, maxEffort: Int = 3,
                      cuisine: Cuisine = .any) -> [Idea] {
        let unsafe = unsafeFoods(rules)
        let safePicked = picked.subtracting(unsafe)
        return Catalog.dishes
            .filter { $0.meals.contains(meal.id) && $0.effort <= maxEffort && unsafe.isDisjoint(with: $0.needs)
                && (cuisine == .any ? !safePicked.isDisjoint(with: $0.needs) : $0.cuisines.contains(cuisine.id)) }
            .map { dish in Idea(dish: dish, missing: dish.needs.filter { !safePicked.contains($0) }) }
            .filter { cuisine != .any || $0.missing.count <= maxMissing }
            .sorted { a, b in
                if a.missing.count != b.missing.count { return a.missing.count < b.missing.count }
                let usedA = a.dish.needs.count - a.missing.count
                let usedB = b.dish.needs.count - b.missing.count
                if usedA != usedB { return usedA > usedB }
                return a.dish.name < b.dish.name
            }
    }
}
