import SwiftUI

struct OnboardingView: View {
    @AppStorage("username") private var username = ""
    @State private var token = ""
    @State private var isChecking = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    CoverView(url: nil, cornerRadius: 28)
                        .frame(width: 120, height: 120)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Sillon").font(.largeTitle.bold())
                        Text("Ta collection de vinyles et de CD, synchronisée avec Discogs. Gratuit, sans abonnement, sans limite de scans.")
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Label("Connecte-toi sur discogs.com", systemImage: "1.circle.fill")
                        Label("Paramètres › Développeurs › « Generate new token »", systemImage: "2.circle.fill")
                        Label("Colle le token ci-dessous", systemImage: "3.circle.fill")
                        Link(destination: URL(string: "https://www.discogs.com/settings/developers")!) {
                            Label("Ouvrir la page Développeurs de Discogs", systemImage: "arrow.up.right.square")
                        }
                        .padding(.top, 4)
                    }
                    .font(.callout)

                    SecureField("Token personnel Discogs", text: $token)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .padding()
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                    if let error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }

                    Button {
                        Task { await connect() }
                    } label: {
                        Group {
                            if isChecking { ProgressView() } else { Text("Se connecter") }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(token.trimmingCharacters(in: .whitespaces).isEmpty || isChecking)

                    Text("Le token reste sur ton iPhone (trousseau iOS) et sert uniquement à parler à l'API Discogs.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
        }
    }

    private func connect() async {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        isChecking = true
        error = nil
        defer { isChecking = false }
        do {
            let identity = try await DiscogsClient.shared.identity(token: clean)
            Keychain.save(clean)
            username = identity.username
        } catch {
            self.error = error.localizedDescription
        }
    }
}
