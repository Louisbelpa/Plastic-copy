import SwiftUI
import PhotosUI

/// Ce que la photo propose de chercher sur Discogs.
struct PhotoSearchRequest {
    let text: String
    let catno: String?
}

/// Photo d'une pochette ou d'une étiquette → lecture du texte sur l'iPhone → recherche Discogs.
struct PhotoScanSheet: View {
    let onSearch: (PhotoSearchRequest) -> Void
    let onBarcode: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var image: UIImage?
    @State private var analysis: OCRAnalysis?
    @State private var selectedLines: [String] = []
    @State private var query = ""
    @State private var catno: String?
    @State private var working = false
    @State private var error: String?
    @State private var showCamera = false
    @State private var pickerItem: PhotosPickerItem?

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        NavigationStack {
            Group {
                if let image {
                    resultView(image)
                } else {
                    captureView
                }
            }
            .background(Color.papier.ignoresSafeArea())
            .navigationTitle("Lire une photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { picked in
                    Task { await process(picked) }
                }
                .ignoresSafeArea()
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let picked = UIImage(data: data) {
                        await process(picked)
                    } else {
                        error = "Impossible d'ouvrir cette photo."
                    }
                    pickerItem = nil
                }
            }
        }
    }

    // MARK: - Étape 1 : prise de vue

    private var captureView: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                GroovePattern(opacity: 0.12).frame(width: 150, height: 150).clipShape(Circle())
                Image(systemName: "text.viewfinder")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.bleu)
            }
            VStack(spacing: 8) {
                Text("Photographie la pochette ou l'étiquette").font(.serif(.title3)).foregroundStyle(Color.encre)
                Text("Le texte est lu directement sur ton iPhone, sans connexion ni limite. L'étiquette centrale donne souvent le n° de catalogue, donc l'édition exacte.")
                    .font(.callout)
                    .foregroundStyle(Color.encre2)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal)

            VStack(spacing: 12) {
                if cameraAvailable {
                    Button {
                        showCamera = true
                    } label: {
                        Label("Prendre une photo", systemImage: "camera")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Choisir dans Photos", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(OutlineButtonStyle())
            }
            .padding(.horizontal, 32)

            if let error { Text(error).font(.footnote).foregroundStyle(.red) }

            Text("Conseil : photo bien droite, sans reflet, le texte occupant le cadre.")
                .font(.footnote)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
    }

    // MARK: - Étape 2 : choix du texte à chercher

    private func resultView(_ image: UIImage) -> some View {
        Form {
            Section {
                AnnotatedPhoto(image: image, lines: analysis?.lines ?? [],
                               catalogNumbers: analysis?.catalogNumbers ?? [], scanning: working)
                    .frame(height: 240)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            if working {
                Section {
                    HStack { Spacer(); ProgressView("Lecture du texte…"); Spacer() }
                }
            }

            if let error {
                Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary) }
            }

            if let analysis {
                if let barcode = analysis.barcode {
                    Section("Code-barres lu") {
                        Button {
                            onBarcode(barcode)
                            dismiss()
                        } label: {
                            Label("Chercher \(barcode)", systemImage: "barcode")
                        }
                    }
                }

                if !analysis.catalogNumbers.isEmpty {
                    Section {
                        FlowLayout(spacing: 8) {
                            ForEach(analysis.catalogNumbers, id: \.self) { number in
                                Button {
                                    catno = (catno == number) ? nil : number
                                } label: {
                                    CatalogTicket(text: number, large: true)
                                        .opacity(catno == number ? 1 : 0.45)
                                        .overlay(alignment: .topTrailing) {
                                            if catno == number {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(Color.encre).background(Circle().fill(Color.carte))
                                                    .offset(x: 6, y: -6)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 6)
                    } header: {
                        Text("N° de catalogue détecté")
                    } footer: {
                        Text("C'est le meilleur moyen de trouver l'édition exacte. Touche pour l'activer ou le désactiver.")
                    }
                }

                if !analysis.lines.isEmpty {
                    Section {
                        FlowLayout(spacing: 8) {
                            ForEach(analysis.lines) { line in
                                Chip(text: line.text, selected: selectedLines.contains(line.text), dimmed: line.isNoise) {
                                    toggle(line.text)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("Texte lu")
                    } footer: {
                        Text("Touche les mots à garder (artiste, titre). Les plus gros caractères sont en premier.")
                    }
                }

                Section("Recherche") {
                    TextField("Artiste, titre…", text: $query, axis: .vertical)
                        .lineLimit(1...3)
                    Button {
                        onSearch(PhotoSearchRequest(text: query.trimmingCharacters(in: .whitespaces), catno: catno))
                        dismiss()
                    } label: {
                        Label("Chercher sur Discogs", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty && catno == nil)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }

            Section {
                Button("Reprendre une photo") { reset() }
            }
        }
        .paperBackground()
        .sensoryFeedback(.success, trigger: catno)
    }

    // MARK: - Logique

    private func process(_ picked: UIImage) async {
        image = picked
        analysis = nil
        error = nil
        working = true
        defer { working = false }
        do {
            let result = try await TextRecognizer.analyze(picked)
            analysis = result
            selectedLines = result.suggestedLines
            query = selectedLines.joined(separator: " ")
            catno = result.catalogNumbers.first
            if result.lines.isEmpty {
                error = "Aucun texte lu. Essaie avec plus de lumière ou plus près, ou tape la recherche à la main."
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func toggle(_ text: String) {
        if let index = selectedLines.firstIndex(of: text) {
            selectedLines.remove(at: index)
        } else {
            selectedLines.append(text)
        }
        query = selectedLines.joined(separator: " ")
    }

    private func reset() {
        image = nil
        analysis = nil
        selectedLines = []
        query = ""
        catno = nil
        error = nil
    }
}

/// Pastille de texte sélectionnable.
private struct Chip: View {
    let text: String
    let selected: Bool
    var dimmed = false
    var monospaced = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(monospaced ? .callout.monospaced() : .callout)
                .lineLimit(2)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .foregroundStyle(selected ? Color.papier : (dimmed ? Color.encre3 : Color.encre))
                .background(selected ? Color.encre : Color.creux, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Disposition « retour à la ligne » pour les pastilles.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if x > 0 && x + size.width > maxWidth {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Appareil photo système.
struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

/// Photo avec les zones de texte lues encadrées : bleu pour le n° de catalogue, jaune pour le reste.
struct AnnotatedPhoto: View {
    let image: UIImage
    let lines: [OCRLine]
    let catalogNumbers: [String]
    let scanning: Bool

    var body: some View {
        GeometryReader { geo in
            let fitted = fittedRect(in: geo.size)
            ZStack(alignment: .topLeading) {
                Color.black
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)
                ForEach(lines) { line in
                    let isCode = catalogNumbers.contains { line.text.uppercased().contains($0) }
                    let rect = CGRect(x: fitted.minX + line.box.minX * fitted.width,
                                      y: fitted.minY + (1 - line.box.maxY) * fitted.height,
                                      width: line.box.width * fitted.width,
                                      height: line.box.height * fitted.height)
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(isCode ? Color.bleu : Color.jaune, lineWidth: isCode ? 2.5 : 1.5)
                        .background(RoundedRectangle(cornerRadius: 3).fill((isCode ? Color.bleu : Color.jaune).opacity(0.15)))
                        .frame(width: rect.width + 6, height: rect.height + 6)
                        .offset(x: rect.minX - 3, y: rect.minY - 3)
                        .transition(.opacity)
                }
                if scanning {
                    ScanLine(height: geo.size.height).frame(width: geo.size.width)
                }
            }
            .animation(.easeOut(duration: 0.3), value: lines.count)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// Rectangle occupé par l'image en « aspect fit ».
    private func fittedRect(in size: CGSize) -> CGRect {
        guard image.size.width > 0, image.size.height > 0 else { return CGRect(origin: .zero, size: size) }
        let scale = min(size.width / image.size.width, size.height / image.size.height)
        let w = image.size.width * scale, h = image.size.height * scale
        return CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
    }
}

private struct ScanLine: View {
    let height: CGFloat
    @State private var down = false

    var body: some View {
        LinearGradient(colors: [Color.jaune.opacity(0), Color.jaune.opacity(0.9), Color.jaune.opacity(0)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 24)
            .offset(y: down ? height - 24 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { down = true }
            }
    }
}
