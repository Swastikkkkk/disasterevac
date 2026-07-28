import Foundation
import AVFoundation

/// Spoken + (optionally) haptic guidance — critical when smoke makes the screen useless.
/// Works fully offline; AVSpeechSynthesizer is on-device.
final class AudioGuide {
    static let shared = AudioGuide()
    private let synth = AVSpeechSynthesizer()
    private var lastSpoken = ""

    func speak(_ text: String) {
        guard text != lastSpoken else { return } // don't repeat the same instruction
        lastSpoken = text
        let utter = AVSpeechUtterance(string: text)
        utter.rate = 0.5
        utter.voice = AVSpeechSynthesisVoice(language: "en-US")
        synth.speak(utter)
    }
}
