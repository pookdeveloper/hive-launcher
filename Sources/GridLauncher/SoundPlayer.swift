import AppKit
import GridCore

/// When move sounds play.
enum SoundMode: String, CaseIterable {
    case off, blindOnly, always
}

/// Plays one system sound per move. Each sound cuts the previous one,
/// so a fast key repeat reads as a crisp tick-tick-tick the user can count.
final class SoundPlayer {
    private var current: NSSound?

    func play(_ feedback: MoveFeedback, volume: Double) {
        current?.stop()
        guard let sound = NSSound(named: Self.soundName(for: feedback)) else { return }
        sound.volume = Float(min(max(volume, 0), 1))
        sound.play()
        current = sound
    }

    private static func soundName(for feedback: MoveFeedback) -> NSSound.Name {
        switch feedback {
        case .step: return "Tink"
        case .wall: return "Funk"
        case .home: return "Glass"
        case .emptySlot: return "Pop"
        }
    }
}
