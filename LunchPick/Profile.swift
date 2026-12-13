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
    @Published var diet: Diet { didSet { defaults.set(diet.rawValue, forKey: "diet") } }
    @Published var glutenFree: Bool { didSet { defaults.set(glutenFree, forKey: "glutenFree") } }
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
    @Published var blockedFoods: Set<String> { didSet { save(blockedFoods, "blockedFoods") } }
    @Published var blockedAllergens: Set<String> { didSet { save(blockedAllergens, "blockedAllergens") } }
    /// The foods normally given.
    @Published var usual: Set<String> { didSet { save(usual, "usual") } }
    /// The hardest dish wanted today: 1 when tired, 3 when happy to cook.
    @Published var effort: Int { didSet { defaults.set(effort, forKey: "effort") } }
    @Published var favorites: Set<String> { didSet { save(favorites, "favorites") } }

    init() {
        let d = UserDefaults.standard
        func load(_ key: String) -> Set<String> { Set(d.stringArray(forKey: key) ?? []) }
        entered = d.bool(forKey: "entered")
        setUp = d.bool(forKey: "setUp")
        diet = Diet(rawValue: d.string(forKey: "diet") ?? "") ?? .everything
        glutenFree = d.bool(forKey: "glutenFree")
        appearance = Appearance(rawValue: d.string(forKey: "appearance") ?? "") ?? .auto
        cuisine = Cuisine(rawValue: d.string(forKey: "cuisine") ?? "") ?? .any
        meal = Meal(rawValue: d.string(forKey: "meal") ?? "") ?? .lunch
        picked = load("picked")
        blockedFoods = load("blockedFoods")
        blockedAllergens = load("blockedAllergens")
        usual = load("usual")
        effort = d.object(forKey: "effort") as? Int ?? 3
        favorites = load("favorites")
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
