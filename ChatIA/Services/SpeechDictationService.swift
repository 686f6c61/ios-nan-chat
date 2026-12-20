import AVFoundation
import Foundation
import Observation
import Speech

@MainActor
@Observable
final class SpeechDictationService {
    var isRecording = false
    var lastError: String?

    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var prefix = ""
    private var onText: ((String) -> Void)?

    func start(
        existingText: String,
        onText: @escaping (String) -> Void,
        onError: @escaping (String) -> Void
    ) {
        stop()
        lastError = nil
        prefix = existingText
        self.onText = onText

        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor in
                guard let self else { return }
                switch status {
                case .authorized:
                    self.requestMicrophone(onError: onError)
                case .denied, .restricted:
                    let message = "El dictado necesita permiso de reconocimiento de voz. Actívalo en Ajustes de iOS."
                    self.lastError = message
                    onError(message)
                case .notDetermined:
                    let message = "No se concedió el permiso de reconocimiento de voz."
                    self.lastError = message
                    onError(message)
                @unknown default:
                    let message = "No se pudo iniciar el dictado."
                    self.lastError = message
                    onError(message)
                }
            }
        }
    }

    func stop() {
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        if let engine = audioEngine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        audioEngine = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func requestMicrophone(onError: @escaping (String) -> Void) {
        AVAudioApplication.requestRecordPermission { [weak self] granted in
            Task { @MainActor in
                guard let self else { return }
                if granted {
                    self.beginRecording(onError: onError)
                } else {
                    let message = "El dictado necesita acceso al micrófono. Actívalo en Ajustes de iOS."
                    self.lastError = message
                    onError(message)
                }
            }
        }
    }

    private func beginRecording(onError: @escaping (String) -> Void) {
        let locale = preferredLocale()
        guard let recognizer = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer(locale: Locale(identifier: "es-ES")) ?? SFSpeechRecognizer(),
              recognizer.isAvailable else {
            let message = "El reconocimiento de voz no está disponible en este dispositivo."
            lastError = message
            onError(message)
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            let message = "No se pudo activar el micrófono."
            lastError = message
            onError(message)
            return
        }

        let engine = AVAudioEngine()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request
        audioEngine = engine

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    let spoken = result.bestTranscription.formattedString
                    let combined: String
                    if self.prefix.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        combined = spoken
                    } else if spoken.isEmpty {
                        combined = self.prefix
                    } else {
                        combined = self.prefix.trimmingCharacters(in: .whitespacesAndNewlines) + " " + spoken
                    }
                    self.onText?(combined)
                    if result.isFinal {
                        self.stop()
                    }
                }
                if error != nil, self.isRecording {
                    self.stop()
                }
            }
        }

        do {
            engine.prepare()
            try engine.start()
            isRecording = true
        } catch {
            stop()
            let message = "No se pudo empezar a grabar el dictado."
            lastError = message
            onError(message)
        }
    }

    private func preferredLocale() -> Locale {
        let current = Locale.current
        if current.language.languageCode?.identifier == "es" {
            return Locale(identifier: "es-ES")
        }
        if SFSpeechRecognizer(locale: current) != nil {
            return current
        }
        return Locale(identifier: "es-ES")
    }
}
