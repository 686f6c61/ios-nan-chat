import AVFoundation
import Foundation
import Observation
import Speech
import SwiftData

@MainActor
@Observable
final class VoiceConversationController {
    enum State: Equatable {
        case idle
        case listening
        case thinking
        case speaking

        var label: String {
            switch self {
            case .idle: return "Listo"
            case .listening: return "Escuchando…"
            case .thinking: return "Pensando…"
            case .speaking: return "Hablando…"
            }
        }
    }

    var state: State = .idle
    var liveTranscript: String = ""
    var assistantTranscript: String = ""
    var activeToolStatus: String?
    var autoListen: Bool = true
    var isMuted: Bool = false
    var errorMessage: String?
    var audioLevel: Double = 0

    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var silenceTask: Task<Void, Never>?
    private var streamTask: Task<Void, Never>?
    private var pendingUtterances: Int = 0
    private var streamFinished: Bool = true
    private var isActiveSession: Bool = false

    private let synthesizer = AVSpeechSynthesizer()
    private let synthDelegate = VoiceConversationSynthDelegate()
    private let client: ChatAPIClient

    private weak var currentConversation: Conversation?
    private weak var currentSettings: SettingsStore?
    private var currentContext: ModelContext?

    init(client: ChatAPIClient = ChatAPIClient()) {
        self.client = client
        synthDelegate.owner = self
        synthesizer.delegate = synthDelegate
    }

    func startSession(conversation: Conversation, settings: SettingsStore, context: ModelContext) {
        currentConversation = conversation
        currentSettings = settings
        currentContext = context
        autoListen = settings.voiceAutoListen
        isActiveSession = true
        errorMessage = nil
        requestPermissionsAndListen()
    }

    func stopAll() {
        isActiveSession = false
        silenceTask?.cancel()
        silenceTask = nil
        streamTask?.cancel()
        streamTask = nil
        stopRecordingOnly()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        pendingUtterances = 0
        streamFinished = true
        activeToolStatus = nil
        audioLevel = 0
        state = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func toggleMute() {
        isMuted.toggle()
        if isMuted {
            stopRecordingOnly()
            silenceTask?.cancel()
            silenceTask = nil
            if state == .listening {
                state = .idle
            }
        } else if state == .idle && isActiveSession {
            beginListening()
        }
    }

    func interrupt() {
        silenceTask?.cancel()
        silenceTask = nil
        streamTask?.cancel()
        streamTask = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        pendingUtterances = 0
        streamFinished = true
        activeToolStatus = nil
        if isMuted {
            state = .idle
        } else if isActiveSession {
            beginListening()
        }
    }

    func startListeningManually() {
        guard isActiveSession else { return }
        if isMuted { isMuted = false }
        errorMessage = nil
        beginListening()
    }

    func sendNow() {
        silenceTask?.cancel()
        silenceTask = nil
        let text = liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        sendCurrentTranscript(text)
    }

    // MARK: - Permissions & Audio Session

    private func requestPermissionsAndListen() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor in
                guard let self, self.isActiveSession else { return }
                guard status == .authorized else {
                    self.errorMessage = "Necesitas activar el permiso de reconocimiento de voz en Ajustes de iOS."
                    self.state = .idle
                    return
                }
                AVAudioApplication.requestRecordPermission { [weak self] granted in
                    Task { @MainActor in
                        guard let self, self.isActiveSession else { return }
                        guard granted else {
                            self.errorMessage = "Necesitas activar el acceso al micrófono en Ajustes de iOS."
                            self.state = .idle
                            return
                        }
                        if !self.isMuted {
                            self.beginListening()
                        }
                    }
                }
            }
        }
    }

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .default,
            options: [.defaultToSpeaker, .allowBluetoothHFP, .allowBluetoothA2DP]
        )
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    private func beginListening() {
        stopRecordingOnly()
        silenceTask?.cancel()
        silenceTask = nil
        liveTranscript = ""
        errorMessage = nil

        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES")) ?? SFSpeechRecognizer(),
              recognizer.isAvailable else {
            errorMessage = "El reconocimiento de voz en español no está disponible ahora mismo."
            state = .idle
            return
        }

        do {
            try configureAudioSession()
        } catch {
            errorMessage = "No se pudo iniciar la sesión de audio."
            state = .idle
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
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            let rms = Self.computeRMS(buffer: buffer)
            Task { @MainActor in
                self?.audioLevel = rms
            }
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self, self.state == .listening else { return }
                if let result {
                    let spoken = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !spoken.isEmpty {
                        self.liveTranscript = spoken
                        self.resetSilenceTimer()
                    }
                    if result.isFinal && !spoken.isEmpty {
                        self.sendNow()
                    }
                }
                if error != nil, self.state == .listening {
                    let pending = self.liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !pending.isEmpty {
                        self.sendCurrentTranscript(pending)
                    } else {
                        self.stopRecordingOnly()
                        self.state = .idle
                    }
                }
            }
        }

        do {
            engine.prepare()
            try engine.start()
            state = .listening
        } catch {
            stopRecordingOnly()
            errorMessage = "No se pudo activar el micrófono."
            state = .idle
        }
    }

    private func stopRecordingOnly() {
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        if let engine = audioEngine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        audioEngine = nil
        audioLevel = 0
    }

    private func resetSilenceTimer() {
        silenceTask?.cancel()
        let delay = currentSettings?.voiceSilenceDelay ?? 1.6
        silenceTask = Task { [weak self] in
            let nanos = UInt64(max(0.8, delay) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.state == .listening else { return }
                let text = self.liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    self.sendCurrentTranscript(text)
                }
            }
        }
    }

    // MARK: - Streaming & Sentence-by-Sentence TTS

    private func sendCurrentTranscript(_ text: String) {
        guard let conversation = currentConversation,
              let settings = currentSettings,
              let context = currentContext else { return }

        stopRecordingOnly()
        silenceTask?.cancel()
        silenceTask = nil

        if settings.requiresAPIKey(for: conversation) &&
            settings.resolvedAPIKey(for: conversation).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMessage = APIClientError.missingAPIKey.errorDescription
            state = .idle
            return
        }

        let isFirstUser = conversation.orderedMessages.allSatisfy { $0.role != .user }
        let userMessage = ChatMessage(role: .user, content: text, conversation: conversation)
        context.insert(userMessage)
        conversation.messages.append(userMessage)
        if isFirstUser {
            conversation.title = ChatTitle.make(from: text, hasImages: false, hasDocuments: false)
        }

        let assistant = ChatMessage(role: .assistant, content: "", isStreaming: true, conversation: conversation)
        context.insert(assistant)
        conversation.messages.append(assistant)
        conversation.touch()
        try? context.save()

        assistantTranscript = ""
        activeToolStatus = nil
        state = .thinking
        streamFinished = false
        pendingUtterances = 0

        let turns: [ChatTurn] = conversation.orderedMessages.compactMap { msg in
            if msg.isStreaming { return nil }
            if msg.role == .assistant && msg.content.isEmpty && msg.errorText != nil { return nil }
            return ChatTurn(
                role: ChatTurn.Role(rawValue: msg.role.rawValue) ?? .user,
                text: msg.content,
                imageJPEGBase64: msg.orderedAttachments.map { $0.jpegData.base64EncodedString() },
                documentBlocks: msg.orderedDocuments.map(\.promptBlock)
            )
        }

        let profile = settings.resolvedProvider(for: conversation)
        let model = settings.resolvedModel(for: conversation)
        let project: ProjectFolder? = {
            guard let pid = conversation.projectID else { return nil }
            let desc = FetchDescriptor<ProjectFolder>(predicate: #Predicate { $0.id == pid })
            return try? context.fetch(desc).first
        }()
        let memories: [MemoryItem] = (try? context.fetch(FetchDescriptor<MemoryItem>())) ?? []
        let systemPrompt = settings.resolvedSystemPrompt(
            for: conversation,
            project: project,
            memories: memories,
            includeMemory: true
        )
        let temperature = settings.resolvedTemperature(for: conversation)
        let baseURL = settings.resolvedBaseURL(for: conversation)
        let apiKey = settings.resolvedAPIKey(for: conversation)
        let webSearch = settings.webSearchConfig(for: conversation)
        let speechRate = Float(settings.voiceSpeechRate)
        let promptCharEstimate = systemPrompt.count + turns.reduce(0) { $0 + $1.composedText.count }

        streamTask = Task { [weak self] in
            guard let self else { return }
            var rawText = ""
            var streamedReasoning = ""
            var spokenBuffer = ""
            var lastVisibleLength = 0
            var capturedPromptTokens = 0
            var capturedCompletionTokens = 0
            var sawRealUsage = false
            var collectedSources: [WebSource] = []
            var seenURLs = Set<String>()

            do {
                let stream = self.client.streamChat(
                    profile: profile,
                    baseURL: baseURL,
                    apiKey: apiKey,
                    model: model,
                    systemPrompt: systemPrompt,
                    temperature: temperature,
                    turns: turns,
                    webSearch: webSearch
                )
                for try await event in stream {
                    if Task.isCancelled { break }
                    switch event {
                    case .text(let delta):
                        self.activeToolStatus = nil
                        rawText += delta
                    case .reasoning(let delta):
                        streamedReasoning += delta
                    case .toolStatus(let status):
                        self.activeToolStatus = status
                    case .webSources(let sources):
                        var added = false
                        for src in sources where seenURLs.insert(src.url).inserted {
                            collectedSources.append(src)
                            added = true
                        }
                        if added {
                            assistant.webSources = collectedSources
                        }
                    case .usage(let u):
                        capturedPromptTokens += u.promptTokens
                        capturedCompletionTokens += u.completionTokens
                        sawRealUsage = true
                    case .resetContent:
                        rawText = ""
                        spokenBuffer = ""
                        lastVisibleLength = 0
                        assistant.content = ""
                        self.assistantTranscript = ""
                        if self.synthesizer.isSpeaking {
                            self.synthesizer.stopSpeaking(at: .immediate)
                            self.pendingUtterances = 0
                        }
                    }

                    let split = ThinkTagSplitter.split(rawText)
                    assistant.content = split.visible
                    if !streamedReasoning.isEmpty || !split.reasoning.isEmpty {
                        assistant.reasoningContent = [streamedReasoning, split.reasoning]
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                            .joined(separator: "\n\n")
                    }
                    self.assistantTranscript = MarkdownSpeechStripper.cleanForSpeech(split.visible)

                    if split.visible.count > lastVisibleLength {
                        let startIdx = split.visible.index(split.visible.startIndex, offsetBy: lastVisibleLength)
                        let newPart = String(split.visible[startIdx...])
                        lastVisibleLength = split.visible.count
                        spokenBuffer += newPart
                        let extracted = MarkdownSpeechStripper.splitIntoSentences(spokenBuffer)
                        spokenBuffer = extracted.remainder
                        for sentence in extracted.sentences {
                            self.enqueueSpeech(sentence, rate: speechRate)
                        }
                    }
                }

                // Flush remaining text
                let finalRemainder = MarkdownSpeechStripper.cleanForSpeech(spokenBuffer)
                if !finalRemainder.isEmpty && !Task.isCancelled {
                    self.enqueueSpeech(finalRemainder, rate: speechRate)
                }

                assistant.isStreaming = false
                if !Task.isCancelled && !assistant.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let finalUsage: TokenUsage
                    if sawRealUsage && (capturedPromptTokens > 0 || capturedCompletionTokens > 0) {
                        finalUsage = TokenUsage(promptTokens: capturedPromptTokens, completionTokens: capturedCompletionTokens, isEstimated: false)
                    } else {
                        finalUsage = TokenUsage.estimate(promptChars: promptCharEstimate, completionChars: rawText.count + streamedReasoning.count)
                    }
                    assistant.promptTokens = finalUsage.promptTokens
                    assistant.completionTokens = finalUsage.completionTokens
                    context.insert(TokenUsageRecord(
                        providerID: profile.id.rawValue,
                        providerName: profile.displayName,
                        model: model,
                        promptTokens: finalUsage.promptTokens,
                        completionTokens: finalUsage.completionTokens,
                        totalTokens: finalUsage.totalTokens,
                        isEstimated: finalUsage.isEstimated,
                        conversationID: conversation.id
                    ))
                }
                conversation.touch()
                try? context.save()
            } catch {
                assistant.isStreaming = false
                if !Task.isCancelled {
                    let msg = UserFacingError.message(for: error)
                    assistant.errorText = msg
                    self.errorMessage = msg
                }
                try? context.save()
            }

            self.activeToolStatus = nil
            self.streamFinished = true
            self.streamTask = nil
            self.checkIfTurnCompleted()
        }
    }

    private func enqueueSpeech(_ sentence: String, rate: Float) {
        let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try? configureAudioSession()
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = Self.preferredSpanishVoice()
        utterance.rate = rate
        pendingUtterances += 1
        state = .speaking
        synthesizer.speak(utterance)
    }

    fileprivate func utteranceDidComplete() {
        pendingUtterances = max(0, pendingUtterances - 1)
        checkIfTurnCompleted()
    }

    private func checkIfTurnCompleted() {
        guard streamFinished && pendingUtterances == 0 && !synthesizer.isSpeaking else { return }
        guard isActiveSession else {
            state = .idle
            return
        }
        if autoListen && !isMuted && errorMessage == nil {
            beginListening()
        } else {
            state = .idle
        }
    }

    static func preferredSpanishVoice() -> AVSpeechSynthesisVoice? {
        let spanish = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.lowercased().hasPrefix("es") }
        if let premiumES = spanish.first(where: { $0.language == "es-ES" && $0.quality == .premium }) {
            return premiumES
        }
        if let enhancedES = spanish.first(where: { $0.language == "es-ES" && $0.quality == .enhanced }) {
            return enhancedES
        }
        if let anyPremium = spanish.first(where: { $0.quality == .premium }) {
            return anyPremium
        }
        if let anyEnhanced = spanish.first(where: { $0.quality == .enhanced }) {
            return anyEnhanced
        }
        return AVSpeechSynthesisVoice(language: "es-ES") ?? spanish.first
    }

    private nonisolated static func computeRMS(buffer: AVAudioPCMBuffer) -> Double {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<count {
            let sample = channelData[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(count))
        return min(1.0, Double(rms) * 8.0)
    }
}

private final class VoiceConversationSynthDelegate: NSObject, AVSpeechSynthesizerDelegate {
    weak var owner: VoiceConversationController?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            owner?.utteranceDidComplete()
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            owner?.utteranceDidComplete()
        }
    }
}
