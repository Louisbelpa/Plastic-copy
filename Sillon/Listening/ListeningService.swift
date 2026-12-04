import Foundation
import AVFoundation
import ShazamKit
import SwiftData
import UserNotifications
import Observation

/// Ce qui est en train de tourner.
struct NowPlaying: Equatable {
    let title: String
    let artist: String
    let artworkURL: URL?
    let appleMusicURL: URL?
    /// Moment de la reconnaissance et position dans le morceau à cet instant.
    let matchedAt: Date
    let offset: TimeInterval

    func elapsed(at date: Date) -> TimeInterval { max(0, offset + date.timeIntervalSince(matchedAt)) }
}

/// Mode Écoute : reconnaît le morceau joué sur la platine, le rattache à un disque de la collection,
/// suit la face en cours, tient l'historique et scrobble sur Last.fm.
@MainActor
@Observable
final class ListeningService {
    enum State: Equatable { case idle, listening, error(String) }

    var state: State = .idle
    var inputName = "Micro de l'iPhone"
    var isExternalInput = false
    private(set) var passthrough = false

    var nowPlaying: NowPlaying?
    /// Disque de la collection rattaché au morceau.
    var record: Record?
    var trackIndex: Int?
    var lyrics: Lyrics?
    var lastHeard: Date?
    var isMatching = false

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var session: SHSession?
    @ObservationIgnored private var delegate: ShazamDelegate?
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var currentPlay: Play?
    @ObservationIgnored private var playStartedAt: Date?
    @ObservationIgnored private var loggedIndex: Int?
    @ObservationIgnored private var monitor: Task<Void, Never>?
    @ObservationIgnored private var routeObserver: NSObjectProtocol?

    private let sideNotificationID = "sillon.side"

    // MARK: - Démarrer / arrêter

    func start(context: ModelContext) async {
        self.context = context
        guard state != .listening else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .error("Sillon n'a pas accès au micro. Autorise-le dans Réglages › Sillon.")
            return
        }
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])

        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playAndRecord, mode: .default,
                                  options: [.allowAirPlay, .allowBluetoothA2DP, .defaultToSpeaker])
            try audio.setActive(true)
            refreshInput()

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                state = .error("Aucune entrée audio disponible.")
                return
            }

            let delegate = ShazamDelegate()
            delegate.onMatch = { [weak self] match in
                Task { @MainActor in await self?.handle(match) }
            }
            let session = SHSession()
            session.delegate = delegate
            self.delegate = delegate
            self.session = session

            input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, time in
                session.matchStreamingBuffer(buffer, at: time)
            }
            // Entrée → sortie : utilisé seulement pour diffuser la platine (volume 0 sinon).
            engine.connect(input, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0
            engine.prepare()
            try engine.start()
            state = .listening
            startMonitor()

            routeObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.refreshInput() }
            }
        } catch {
            state = .error("Impossible de démarrer l'écoute : \(error.localizedDescription)")
        }
    }

    func stop() {
        if engine.isRunning || state == .listening {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            engine.disconnectNodeOutput(engine.inputNode)
        }
        if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
        routeObserver = nil
        session = nil
        delegate = nil
        passthrough = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        finishCurrentPlay()
        monitor?.cancel()
        monitor = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [sideNotificationID])
        state = .idle
        nowPlaying = nil
        record = nil
        trackIndex = nil
        lyrics = nil
        loggedIndex = nil
    }

    /// Diffuse le son de la platine (entrée USB / ligne) vers la sortie choisie : AirPlay, Bluetooth…
    /// Désactivé avec le micro intégré pour éviter l'effet Larsen.
    func setPassthrough(_ on: Bool) {
        passthrough = on && isExternalInput
        engine.mainMixerNode.outputVolume = passthrough ? 1 : 0
    }

    private func refreshInput() {
        let port = AVAudioSession.sharedInstance().currentRoute.inputs.first
        inputName = port?.portName ?? "Micro de l'iPhone"
        let external: [AVAudioSession.Port] = [.usbAudio, .lineIn, .headsetMic]
        isExternalInput = port.map { external.contains($0.portType) && $0.portType != .headsetMic } ?? false
        if !isExternalInput { setPassthrough(false) }
    }

    // MARK: - Choix manuel (sans reconnaissance)

    /// « Je mets ce disque » : on part du titre choisi et on suit les durées Discogs.
    func manualStart(record: Record, trackIndex: Int, context: ModelContext) async {
        self.context = context
        if record.tracks.isEmpty { await loadTracks(for: record) }
        let tracks = record.tracks
        guard tracks.indices.contains(trackIndex) else { return }
        finishCurrentPlay()
        self.record = record
        self.trackIndex = trackIndex
        nowPlaying = NowPlaying(title: tracks[trackIndex].title, artist: record.artist,
                                artworkURL: record.bestImage.flatMap { URL(string: $0) },
                                appleMusicURL: nil, matchedAt: .now, offset: 0)
        loggedIndex = trackIndex
        startPlay()
        await loadLyrics()
        scheduleSideNotification()
        if monitor == nil { startMonitor() }
    }

    /// « Ce n'est pas ce disque » : on garde le morceau mais on détache le disque.
    func detachRecord() {
        record = nil
        trackIndex = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [sideNotificationID])
    }

    // MARK: - Reconnaissance

    private func handle(_ match: SHMatch) async {
        guard let item = match.mediaItems.first, let title = item.title else { return }
        let artist = item.artist ?? ""
        lastHeard = .now
        let same = nowPlaying.map { TrackMatcher.normalize($0.title) == TrackMatcher.normalize(title) } ?? false
        nowPlaying = NowPlaying(title: title, artist: artist, artworkURL: item.artworkURL,
                                appleMusicURL: item.appleMusicURL, matchedAt: .now,
                                offset: item.predictedCurrentMatchOffset)
        if same {
            scheduleSideNotification()
            return
        }
        guard !isMatching else { return }
        isMatching = true
        defer { isMatching = false }
        finishCurrentPlay()
        await attach(title: title, artist: artist)
        loggedIndex = trackIndex
        startPlay()
        await loadLyrics()
        scheduleSideNotification()
    }

    /// Cherche le disque : d'abord celui qui tourne déjà, puis la collection.
    private func attach(title: String, artist: String) async {
        if let record, let index = TrackMatcher.index(of: title, in: record.tracks) {
            trackIndex = index
            return
        }
        guard let context else { return }
        let owned = (try? context.fetch(FetchDescriptor<Record>(predicate: #Predicate { $0.inCollection }))) ?? []
        let candidates = owned.filter { TrackMatcher.artistMatches(artist, $0.artist) }
        // Les disques dont on connaît déjà les titres d'abord (aucune requête réseau).
        for candidate in candidates where !candidate.tracks.isEmpty {
            if let index = TrackMatcher.index(of: title, in: candidate.tracks) {
                record = candidate
                trackIndex = index
                return
            }
        }
        for candidate in candidates.prefix(8) where candidate.tracks.isEmpty {
            await loadTracks(for: candidate)
            if let index = TrackMatcher.index(of: title, in: candidate.tracks) {
                record = candidate
                trackIndex = index
                return
            }
        }
        record = nil
        trackIndex = nil
    }

    private func loadTracks(for record: Record) async {
        let currency = UserDefaults.standard.string(forKey: "currency") ?? "EUR"
        guard let release = try? await DiscogsClient.shared.release(id: record.releaseId, currency: currency) else { return }
        record.tracks = StoredTrack.from(release.tracklist)
        try? context?.save()
    }

    private func loadLyrics() async {
        lyrics = nil
        guard let nowPlaying else { return }
        let duration = currentTrack?.duration ?? 0
        lyrics = await LyricsService.fetch(title: nowPlaying.title,
                                           artist: TrackMatcher.primaryArtist(nowPlaying.artist),
                                           album: record?.title, duration: duration)
    }

    // MARK: - Face en cours

    var currentTrack: StoredTrack? {
        guard let record, let trackIndex, record.tracks.indices.contains(trackIndex) else { return nil }
        return record.tracks[trackIndex]
    }

    /// Titres de la face en cours.
    var sideTracks: [StoredTrack] {
        guard let record, let current = currentTrack else { return [] }
        return record.tracks.filter { $0.side == current.side }
    }

    /// Estimation du titre en cours et de la position, en avançant avec les durées Discogs
    /// quand la reconnaissance se tait (entre deux morceaux, passage calme…).
    func estimate(at date: Date) -> (index: Int?, elapsed: TimeInterval) {
        guard let nowPlaying else { return (nil, 0) }
        var elapsed = nowPlaying.elapsed(at: date)
        guard let record, var index = trackIndex else { return (nil, elapsed) }
        let tracks = record.tracks
        guard tracks.indices.contains(index) else { return (nil, elapsed) }
        let side = tracks[index].side
        while tracks.indices.contains(index), tracks[index].duration > 0, elapsed > Double(tracks[index].duration) {
            let next = index + 1
            guard tracks.indices.contains(next), tracks[next].side == side else { break }
            elapsed -= Double(tracks[index].duration)
            index = next
        }
        return (index, elapsed)
    }

    /// Temps restant avant la fin de la face, et face suivante.
    func sideRemaining(at date: Date) -> (seconds: TimeInterval, nextSide: String?)? {
        guard let record else { return nil }
        let estimated = estimate(at: date)
        guard let index = estimated.index else { return nil }
        let elapsed = estimated.elapsed
        let tracks = record.tracks
        let side = tracks[index].side
        guard !side.isEmpty else { return nil }
        var remaining = max(0, Double(tracks[index].duration) - elapsed)
        var cursor = index + 1
        while tracks.indices.contains(cursor), tracks[cursor].side == side {
            remaining += Double(tracks[cursor].duration)
            cursor += 1
        }
        let next = tracks.indices.contains(cursor) ? tracks[cursor].side : nil
        return (remaining, next)
    }

    private func scheduleSideNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [sideNotificationID])
        guard let record, let info = sideRemaining(at: .now), info.seconds > 15,
              let side = currentTrack?.side else { return }
        let content = UNMutableNotificationContent()
        if let next = info.nextSide {
            content.title = "Face \(side) terminée"
            content.body = "Retourne « \(record.title) » : place à la face \(next)."
        } else {
            content.title = "Disque terminé"
            content.body = "« \(record.title) » est fini. Un autre ?"
        }
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: info.seconds + 5, repeats: false)
        center.add(UNNotificationRequest(identifier: sideNotificationID, content: content, trigger: trigger))
    }

    /// Toutes les 5 s : enregistre le titre suivant quand l'estimation change de piste.
    private func startMonitor() {
        monitor?.cancel()
        monitor = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard let self else { return }
                let (index, elapsed) = self.estimate(at: .now)
                if let index, index != self.loggedIndex, let record = self.record {
                    self.finishCurrentPlay()
                    self.trackIndex = index
                    self.loggedIndex = index
                    let track = record.tracks[index]
                    self.nowPlaying = NowPlaying(title: track.title, artist: record.artist,
                                                 artworkURL: self.nowPlaying?.artworkURL, appleMusicURL: nil,
                                                 matchedAt: .now, offset: elapsed)
                    self.startPlay()
                    await self.loadLyrics()
                }
            }
        }
    }

    // MARK: - Historique et Last.fm

    private func startPlay() {
        guard let nowPlaying, let context else { return }
        let track = currentTrack
        let album = record?.title ?? ""
        let play = Play(title: nowPlaying.title, artist: record?.artist ?? nowPlaying.artist, album: album,
                        releaseId: record?.releaseId, position: track?.position ?? "",
                        duration: track?.duration ?? 0,
                        artworkURL: record?.bestImage ?? nowPlaying.artworkURL?.absoluteString)
        context.insert(play)
        try? context.save()
        currentPlay = play
        playStartedAt = nowPlaying.matchedAt.addingTimeInterval(-nowPlaying.offset)
        if LastFM.isConfigured {
            Task { await LastFM.updateNowPlaying(artist: play.artist, track: play.title, album: album, duration: play.duration) }
        }
    }

    /// Règle Last.fm : morceau de plus de 30 s, écouté au moins à moitié ou 4 minutes.
    private func finishCurrentPlay() {
        guard let play = currentPlay, let started = playStartedAt else { return }
        currentPlay = nil
        playStartedAt = nil
        let listened = Date.now.timeIntervalSince(started)
        let needed = play.duration > 0 ? min(240, Double(play.duration) / 2) : 60
        guard LastFM.isConfigured, !play.scrobbled, listened >= max(30, needed) else { return }
        Task {
            do {
                try await LastFM.scrobble(artist: play.artist, track: play.title, album: play.album,
                                          startedAt: started, duration: play.duration)
                play.scrobbled = true
                try? context?.save()
            } catch {
                // On réessaiera pas : l'historique local reste la référence.
            }
        }
    }
}

/// Reçoit les résultats ShazamKit (sur une file quelconque).
final class ShazamDelegate: NSObject, SHSessionDelegate {
    var onMatch: ((SHMatch) -> Void)?

    func session(_ session: SHSession, didFind match: SHMatch) {
        onMatch?(match)
    }

    func session(_ session: SHSession, didNotFindMatchFor signature: SHSignature, error: Error?) {}
}
