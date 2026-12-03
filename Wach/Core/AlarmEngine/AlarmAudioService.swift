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

    private var player: AVAudioPlayer?
    private var hapticTimer: Timer?

    func start(for alarm: Alarm) {
        stop()

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)

        if playsSound(for: alarm), let url = AlarmSound.named(alarm.soundName).url,
           let player = try? AVAudioPlayer(contentsOf: url) {
            player.numberOfLoops = -1
            switch alarm.wakeLevel {
            case .gentle:
                player.volume = 0.15
                player.play()
                player.setVolume(1, fadeDuration: 30)
            case .normal:
                player.volume = 0.5
                player.play()
                player.setVolume(1, fadeDuration: 10)
            case .hard:
                player.volume = 1
                player.play()
            }
            self.player = player
        }

        // Vibration läuft immer mit, im Partner-Modus ist sie das einzige Signal.
        hapticTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        isActive = true
    }

    /// Nach Fehlversuchen: sofort volle Lautstärke.
    func escalate() {
        player?.setVolume(1, fadeDuration: 1)
    }

    func stop() {
        hapticTimer?.invalidate()
        hapticTimer = nil
        player?.stop()
        player = nil
        if isActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        isActive = false
    }

    private func playsSound(for alarm: Alarm) -> Bool {
        switch alarm.partnerMode {
        case .off: return true
        case .vibration: return false
        // Kopfhörer-Modus ohne verbundene Kopfhörer: Fallback auf Vibration.
        case .headphones: return Self.headphonesConnected
        }
    }

    static var headphonesConnected: Bool {
        let headphoneTypes: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .airPlay, .usbAudio]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { headphoneTypes.contains($0.portType) }
    }
}
