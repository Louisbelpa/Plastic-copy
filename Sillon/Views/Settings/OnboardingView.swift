import SwiftUI

struct OnboardingView: View {
    @AppStorage("username") private var username = ""
    @State private var token = ""
    @State private var isChecking = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SpinningRecord(label: "Sillon", speed: isChecking ? 2 : 8)
                    .frame(width: 210, height: 210)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 36)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Ta discothèque,\nsillon par sillon.")
                        .font(.serif(size: 34))
                        .foregroundStyle(Color.encre)
                    Text("Vinyles et CD synchronisés avec Discogs. Gratuit, sans abonnement, sans limite de scans.")
                        .foregroundStyle(Color.encre2)
                }

                VStack(alignment: .leading, spacing: 0) {
                    step(1, "Connecte-toi sur discogs.com")
                    Divider().overlay(Color.filet)
                    step(2, "Paramètres › Developers › Generate new token")
                    Divider().overlay(Color.filet)
                    HStack {
                        stepNumber(3)
                        Text("Colle le token ci-dessous").font(.subheadline).foregroundStyle(Color.encre)
                        Spacer()
                        Link(destination: URL(string: "https://www.discogs.com/settings/developers")!) {
                            Label("Ouvrir", systemImage: "arrow.up.right.square").font(.subheadline.weight(.semibold))
                        }
                    }
                    .padding(.vertical, 10)
                }
                .card(padding: 14)

                HStack(spacing: 10) {
                    Image(systemName: "lock").foregroundStyle(Color.encre3)
                    SecureField("Token personnel Discogs", text: $token)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                .padding(14)
                .background(Color.carte, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.filet))

                if let error {
                    Text(error).font(.footnote).foregroundStyle(Color.cire)
                }

                Button {
                    Task { await connect() }
                } label: {
                    if isChecking { ProgressView().tint(.white) } else { Text("Se connecter") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(token.trimmingCharacters(in: .whitespaces).isEmpty || isChecking)

                Text("Le token reste dans le trousseau de ton iPhone et sert uniquement à parler à l'API Discogs.")
                    .font(.footnote)
                    .foregroundStyle(Color.encre3)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
        }
        .background(Color.papier.ignoresSafeArea())
    }

    private func stepNumber(_ n: Int) -> some View {
        Text("\(n)")
            .font(.chiffre(12))
            .foregroundStyle(Color.bleu)
            .frame(width: 22, height: 22)
            .background(Color.bleuTeinte, in: Circle())
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack {
            stepNumber(n)
            Text(text).font(.subheadline).foregroundStyle(Color.encre)
            Spacer()
        }
        .padding(.vertical, 10)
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

/// Disque vinyle qui tourne : sillons, reflet et étiquette (texte ou pochette).
struct SpinningRecord: View {
    var label: String = ""
    var artworkURL: String?
    /// Secondes par tour (33 tr/min ≈ 1,8 s). 0 = arrêté.
    var speed: Double = 8

    var body: some View {
        TimelineView(.animation(paused: speed <= 0)) { timeline in
            let angle = speed > 0 ? timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: speed) / speed * 360 : 0
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                ZStack {
                    Circle().fill(Color(hex: "121110"))
                    GroovePattern(color: .white, opacity: 0.08, spacing: max(2.5, side / 90))
                        .clipShape(Circle())
                    // Étiquette centrale
                    ZStack {
                        if let artworkURL {
                            CoverView(url: artworkURL, cornerRadius: 0, gloss: false)
                        } else {
                            Color.bleu
                            Text(label).font(.serif(size: side * 0.075)).foregroundStyle(.white)
                                .offset(y: -side * 0.06)
                        }
                        Circle().fill(Color.papier).frame(width: side * 0.03)
                    }
                    .frame(width: side * 0.36, height: side * 0.36)
                    .clipShape(Circle())
                    .rotationEffect(.degrees(angle))
                    // Reflet fixe : c'est lui qui donne l'impression de rotation sur les sillons.
                    AngularGradient(colors: [.white.opacity(0), .white.opacity(0.10), .white.opacity(0), .white.opacity(0.07), .white.opacity(0)],
                                    center: .center)
                        .clipShape(Circle())
                        .allowsHitTesting(false)
                }
                .frame(width: side, height: side)
                .shadow(color: .black.opacity(0.3), radius: 18, y: 12)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }
}
