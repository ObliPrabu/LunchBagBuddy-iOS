import SwiftUI

/// Light, dark, or whatever the phone is set to.
enum Appearance: String, CaseIterable {
    case auto, light, dark

    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// Set on the window so alerts and Google's screen follow it too.
    func apply() {
        let style: UIUserInterfaceStyle = self == .light ? .light : self == .dark ? .dark : .unspecified
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }
}

/// Everything the app remembers, kept on this phone only.
final class Profile: ObservableObject {
    private let defaults = UserDefaults.standard

    /// True once someone has signed in or chosen to continue without an account.
    @Published var entered: Bool { didSet { defaults.set(entered, forKey: "entered") } }
    @Published var setUp: Bool { didSet { defaults.set(setUp, forKey: "setUp") } }
    @Published var diet: Diet { didSet { defaults.set(diet.rawValue, forKey: key("diet")) } }
    @Published var glutenFree: Bool { didSet { defaults.set(glutenFree, forKey: key("glutenFree")) } }
    @Published var appearance: Appearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: "appearance")
            appearance.apply()
        }
    }
    /// Goes up when the admin's foods and dishes arrive, so screens redraw.
    @Published var catalogVersion = 0

    func reloadCatalog() {
        Online.loadCatalog { self.catalogVersion += 1 }
    }

    @Published var cuisine: Cuisine { didSet { defaults.set(cuisine.rawValue, forKey: "cuisine") } }
    @Published var meal: Meal { didSet { defaults.set(meal.rawValue, forKey: "meal") } }
    @Published var picked: Set<String> { didSet { save(picked, "picked") } }
    @Published var blockedFoods: Set<String> { didSet { save(blockedFoods, key("blockedFoods")) } }
    @Published var blockedAllergens: Set<String> { didSet { save(blockedAllergens, key("blockedAllergens")) } }
    /// The foods normally given.
    @Published var usual: Set<String> { didSet { save(usual, key("usual")) } }
    /// The hardest dish wanted today: 1 when tired, 3 when happy to cook.
    @Published var effort: Int { didSet { defaults.set(effort, forKey: "effort") } }
    @Published var favorites: Set<String> { didSet { save(favorites, key("favorites")) } }

    @Published var liked: Set<String> { didSet { save(liked, key("liked")) } }
    @Published var disliked: Set<String> { didSet { save(disliked, key("disliked")) } }
    /// Day of the week to dish name, for this kid.
    @Published var plan: [String: String] { didSet { defaults.set(plan, forKey: key("plan")) } }
    /// The shopping list is one for the household, as are its ticks.
    @Published var shopping: Set<String> { didSet { save(shopping, "shopping") } }
    @Published var bought: Set<String> { didSet { save(bought, "bought") } }

    // ---- kids ----

    /// The kid whose answers are showing. The first one is number 0.
    @Published private(set) var kid: Int { didSet { defaults.set(kid, forKey: "kid") } }
    @Published private(set) var kids: [Int] { didSet { defaults.set(kids, forKey: "kids") } }
    @Published private var names: [String: String] { didSet { defaults.set(names, forKey: "kidNames") } }

    func name(_ id: Int) -> String { names[String(id)] ?? (id == 0 ? "My kid" : "Kid \(id + 1)") }

    func rename(_ id: Int, _ name: String) { names[String(id)] = name }

    func addKid(_ name: String) {
        let id = (kids.max() ?? 0) + 1
        kids.append(id)
        rename(id, name)
        choose(id)
    }

    /// Forgets a kid and everything about them. The last one can't be removed.
    func removeKid(_ id: Int) {
        guard kids.count > 1 else { return }
        if kid == id { choose(kids.first { $0 != id }!) }
        kids.removeAll { $0 == id }
        names[String(id)] = nil
        for name in ["diet", "glutenFree", "blockedFoods", "blockedAllergens", "usual", "favorites", "liked",
                     "disliked", "plan"] {
            defaults.removeObject(forKey: key(name, id))
        }
    }

    /// Shows another kid's answers.
    func choose(_ id: Int) {
        kid = id
        // The kid is set first, so each value saved while loading goes back under their own name.
        func load(_ name: String) -> Set<String> { Set(defaults.stringArray(forKey: key(name)) ?? []) }
        diet = Diet(rawValue: defaults.string(forKey: key("diet")) ?? "") ?? .everything
        glutenFree = defaults.bool(forKey: key("glutenFree"))
        blockedFoods = load("blockedFoods")
        blockedAllergens = load("blockedAllergens")
        usual = load("usual")
        favorites = load("favorites")
        liked = load("liked")
        disliked = load("disliked")
        plan = defaults.dictionary(forKey: key("plan")) as? [String: String] ?? [:]
    }

    // The first kid keeps the plain names, so nothing saved before kids existed is lost.
    private func key(_ name: String, _ id: Int? = nil) -> String {
        let id = id ?? kid
        return id == 0 ? name : "k\(id)_\(name)"
    }

    /// True for liked, false for turned down, nil for no answer.
    func rating(_ dish: String) -> Bool? {
        liked.contains(dish) ? true : disliked.contains(dish) ? false : nil
    }

    /// Tapping the same answer again clears it.
    func rate(_ dish: String, _ answer: Bool?) {
        let answer = rating(dish) == answer ? nil : answer
        if answer == true { liked.insert(dish) } else { liked.remove(dish) }
        if answer == false { disliked.insert(dish) } else { disliked.remove(dish) }
    }

    init() {
        let d = UserDefaults.standard
        func load(_ key: String) -> Set<String> { Set(d.stringArray(forKey: key) ?? []) }
        entered = d.bool(forKey: "entered")
        setUp = d.bool(forKey: "setUp")
        appearance = Appearance(rawValue: d.string(forKey: "appearance") ?? "") ?? .auto
        cuisine = Cuisine(rawValue: d.string(forKey: "cuisine") ?? "") ?? .any
        meal = Meal(rawValue: d.string(forKey: "meal") ?? "") ?? .lunch
        picked = load("picked")
        effort = d.object(forKey: "effort") as? Int ?? 3
        shopping = load("shopping")
        bought = load("bought")
        let allKids = d.array(forKey: "kids") as? [Int] ?? [0]
        let current = d.integer(forKey: "kid")
        kids = allKids
        kid = allKids.contains(current) ? current : allKids[0]
        names = d.dictionary(forKey: "kidNames") as? [String: String] ?? [:]
        // Filled in properly by choose(), which needs everything set first.
        diet = .everything
        glutenFree = false
        blockedFoods = []
        blockedAllergens = []
        usual = []
        favorites = []
        liked = []
        disliked = []
        plan = [:]
        choose(kid)
    }

    var rules: Rules { Rules(diet: diet, blockedFoods: blockedFoods, blockedAllergens: blockedAllergens) }

    private func save(_ values: Set<String>, _ key: String) {
        defaults.set(values.sorted(), forKey: key)
    }
}

extension Set where Element == String {
    mutating func toggle(_ value: String) {
        if remove(value) == nil { insert(value) }
    }
}
