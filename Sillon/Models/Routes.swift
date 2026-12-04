import SwiftUI

struct ReleaseRoute: Hashable { let id: Int }
struct MasterRoute: Hashable { let id: Int }

extension View {
    /// Destinations de navigation partagées par tous les onglets.
    func withAppRoutes() -> some View {
        self
            .navigationDestination(for: ReleaseRoute.self) { ReleaseDetailView(releaseId: $0.id) }
            .navigationDestination(for: MasterRoute.self) { VersionsView(masterId: $0.id) }
    }
}
