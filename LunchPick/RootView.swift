import SwiftUI

/// Sign in first, then the setup questions, then the three tabs.
struct RootView: View {
    @StateObject private var profile = Profile()

    var body: some View {
        Group {
            if !profile.entered {
                SignInView()
            } else if !profile.setUp {
                SetupView()
            } else {
                TabView {
                    MealsView().tabItem { Label("Meals", systemImage: "fork.knife") }
                    WeekView().tabItem { Label("Week", systemImage: "calendar") }
                    ShoppingView().tabItem { Label("Shopping", systemImage: "cart.fill") }
                    FavoritesView().tabItem { Label("Favorites", systemImage: "heart.fill") }
                    ProfileView().tabItem { Label("Profile", systemImage: "person.fill") }
                }
            }
        }
        .environmentObject(profile)
        .tint(.brand)
        .onAppear {
            profile.appearance.apply()
            Online.checkIn()
            Sync.shared.start(profile)
            profile.reloadCatalog()
        }
        .onChange(of: profile.entered) { entered in
            if entered {
                Online.checkIn()
                Sync.shared.start(profile)
            } else {
                Sync.shared.stop()
            }
        }
    }
}
