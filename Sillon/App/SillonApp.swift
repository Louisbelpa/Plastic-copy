import SwiftUI
import SwiftData

@main
struct SillonApp: App {
    @State private var sync = SyncService()
    @State private var listening = ListeningService()
    @State private var router = Router()

    init() {
        // Cache disque généreux pour les pochettes (AsyncImage passe par URLCache.shared).
        URLCache.shared = URLCache(memoryCapacity: 50_000_000, diskCapacity: 400_000_000)
        Theme.applyAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(sync)
                .environment(listening)
                .environment(router)
                .tint(Color.bleu)
        }
        .modelContainer(for: [Record.self, RecordList.self, Play.self, RecentFind.self])
    }
}

enum AppTab: Hashable {
    case collection, wishlist, listening, search, lists
}

@Observable
final class Router {
    var tab: AppTab = .collection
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
    @Environment(ListeningService.self) private var listening
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            LibraryView(kind: .collection)
                .tabItem { Label("Collection", systemImage: "record.circle") }
                .tag(AppTab.collection)
            LibraryView(kind: .wishlist)
                .tabItem { Label("Envies", systemImage: "heart") }
                .tag(AppTab.wishlist)
            ListeningView()
                .tabItem { Label("Écoute", systemImage: listening.state == .listening ? "waveform" : "waveform.circle") }
                .tag(AppTab.listening)
            SearchView()
                .tabItem { Label("Chercher", systemImage: "magnifyingglass") }
                .tag(AppTab.search)
            ListsView()
                .tabItem { Label("Listes", systemImage: "list.bullet.rectangle") }
                .tag(AppTab.lists)
        }
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(Color.papier.opacity(0.92), for: .tabBar)
        .task {
            if !sync.hasSyncedThisLaunch { await sync.syncAll(context: context) }
        }
    }
}
