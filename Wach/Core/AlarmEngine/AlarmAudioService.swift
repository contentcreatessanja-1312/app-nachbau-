import AVFoundation
import AudioToolbox
import UIKit
import WachCore

/// Spielt den Weckton im Vordergrund (Weckscreen) und steuert die Vibration.
///
/// Kategorie `.playback`: der Ton spielt auch, wenn der Stumm-Schalter aktiv ist.
@MainActor
final class AlarmAudioService: ObservableObject {
    @Published private(set) var isActive = false
    /// Wie der laufende Alarm ausgegeben wird (nach Auflösung der Partner-Fallback-Kette).
    @Published private(set) var route: PartnerRoute = .speaker

    private var player: AVAudioPlayer?
    private var hapticTimer: Timer?
    private var isEscalated = false

    func start(for alarm: Alarm) {
        stop()

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)

        route = PartnerRoute.resolve(mode: alarm.partnerMode,
                                     watchAvailable: WatchStatus.shared.isPaired,
                                     headphonesConnected: Self.headphonesConnected)

        if route.playsSound, let url = AlarmSound.named(alarm.soundName).url,
           let player = try? AVAudioPlayer(contentsOf: url) {
            player.numberOfLoops = -1
            let (startVolume, fade) = Self.ramp(for: alarm, route: route)
            player.volume = startVolume
            player.play()
            if fade > 0 { player.setVolume(1, fadeDuration: fade) }
            self.player = player
        }

        // Vibration läuft immer mit. Auch im Watch-Modus: Ist die App im Vordergrund, spiegelt
        // iOS nichts an die Watch, dann ist die iPhone-Vibration das einzige stille Signal.
        hapticTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        isActive = true
    }

    /// Startlautstärke und Dauer bis zur vollen Lautstärke.
    private static func ramp(for alarm: Alarm, route: PartnerRoute) -> (Float, TimeInterval) {
        if route == .quietTone { return (0.08, 0) }
        switch alarm.wakeLevel {
        case .gentle: return (0.15, alarm.gentleWakeEnabled ? 60 : 30)
        case .normal: return (alarm.gentleWakeEnabled ? 0.2 : 0.5, alarm.gentleWakeEnabled ? 30 : 10)
        case .hard: return (1, 0)
        }
    }

    /// Nach Fehlversuchen: sofort volle Lautstärke, und sie bleibt so.
    func escalate() {
        isEscalated = true
        player?.setVolume(1, fadeDuration: 1)
    }

    /// Feste Lautstärke (Wach-Bestätigung: erst leise, dann laut). Wird nicht mehr abgesenkt.
    func setVolume(_ volume: Float) {
        isEscalated = volume >= 1
        player?.setVolume(volume, fadeDuration: 1)
    }

    /// Während der Nutzer die Mission löst, wird der Ton leiser, aber nie still.
    func duck() {
        guard !isEscalated, let player, player.volume > 0.35 else { return }
        player.setVolume(0.35, fadeDuration: 0.4)
    }

    /// Keine Eingabe mehr (Mission abgelaufen): wieder volle Lautstärke.
    func restore() {
        player?.setVolume(1, fadeDuration: 2)
    }

    func stop() {
        isEscalated = false
        hapticTimer?.invalidate()
        hapticTimer = nil
        player?.stop()
        player = nil
        if isActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        isActive = false
    }

    static var headphonesConnected: Bool {
        let headphoneTypes: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .airPlay, .usbAudio]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { headphoneTypes.contains($0.portType) }
    }
}
