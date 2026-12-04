import SwiftUI
import SwiftData

@main
struct SillonApp: App {
    @State private var sync = SyncService()

    init() {
        // Cache disque généreux pour les pochettes (AsyncImage passe par URLCache.shared).
        URLCache.shared = URLCache(memoryCapacity: 50_000_000, diskCapacity: 400_000_000)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(sync)
        }
        .modelContainer(for: [Record.self, RecordList.self])
    }
}

struct RootView: View {
    @AppStorage("username") private var username = ""

    var body: some View {
        if username.isEmpty {
            OnboardingView()
        } else {
            MainTabView()
        }
    }
}

struct MainTabView: View {
    @Environment(SyncService.self) private var sync
    @Environment(\.modelContext) private var context

    var body: some View {
        TabView {
            LibraryView(kind: .collection)
                .tabItem { Label("Collection", systemImage: "square.stack") }
            LibraryView(kind: .wishlist)
                .tabItem { Label("Envies", systemImage: "heart") }
            SearchView()
                .tabItem { Label("Chercher", systemImage: "barcode.viewfinder") }
            ListsView()
                .tabItem { Label("Listes", systemImage: "list.bullet.rectangle") }
            SettingsView()
                .tabItem { Label("Réglages", systemImage: "gearshape") }
        }
        .task {
            if !sync.hasSyncedThisLaunch { await sync.syncAll(context: context) }
        }
    }
}
