import AVFoundation
import Foundation
import Observation

@MainActor
@Observable
final class SpeechPlaybackService {
    var speakingMessageID: UUID?

    private let synthesizer = AVSpeechSynthesizer()
    private let delegateProxy = SpeechPlaybackDelegate()

    init() {
        delegateProxy.owner = self
        synthesizer.delegate = delegateProxy
    }

    func toggle(messageID: UUID, text: String) {
        if speakingMessageID == messageID {
            stop()
            return
        }
        stop()
        let spoken = MarkdownSpeechStripper.strip(text)
        guard !spoken.isEmpty else { return }

        let utterance = AVSpeechUtterance(string: spoken)
        utterance.voice = preferredVoice()
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        speakingMessageID = messageID
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        speakingMessageID = nil
    }

    fileprivate func playbackDidEnd() {
        speakingMessageID = nil
    }

    private func preferredVoice() -> AVSpeechSynthesisVoice? {
        if let voice = AVSpeechSynthesisVoice(language: "es-ES") {
            return voice
        }
        return AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix("es") }
            ?? AVSpeechSynthesisVoice(language: Locale.current.identifier)
    }
}

private final class SpeechPlaybackDelegate: NSObject, AVSpeechSynthesizerDelegate {
    weak var owner: SpeechPlaybackService?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            owner?.playbackDidEnd()
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            owner?.playbackDidEnd()
        }
    }
}
