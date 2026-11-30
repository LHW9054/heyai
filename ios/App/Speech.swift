import AVFAudio
import Foundation
import Observation
import Speech

/// 말 → 글자. 말을 멈추면(2.5초) 알아서 끝나고 onFinish 로 글자를 넘긴다.
@MainActor @Observable
final class Speech {
    var text = ""
    var listening = false
    var error: String?
    @ObservationIgnored var onFinish: ((String) -> Void)?

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ko-KR"))
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var silence: Task<Void, Never>?
    @ObservationIgnored private var stopping = false

    func toggle() {
        if listening { stop() } else { Task { await start() } }
    }

    func start() async {
        guard !listening else { return }
        error = nil
        guard await Self.authorize() else {
            error = "설정 → hey ai 에서 마이크·음성 인식을 켜주세요"
            return
        }
        guard let recognizer, recognizer.isAvailable else {
            error = "지금은 음성 인식을 쓸 수 없어요"
            return
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            self.error = "마이크를 켤 수 없어요"
            return
        }

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.addsPunctuation = true
        request = req
        text = ""
        stopping = false

        Self.installTap(on: engine.inputNode, feeding: req)
        engine.prepare()
        do { try engine.start() } catch {
            engine.inputNode.removeTap(onBus: 0)
            self.error = "마이크를 켤 수 없어요"
            return
        }
        listening = true
        task = Self.recognize(recognizer, req) { [weak self] said, ended in
            guard let self, self.listening else { return }
            if let said, !said.isEmpty {
                self.text = said
                self.waitForSilence(2.5)
            }
            if ended { self.finish() }
        }
        waitForSilence(8) // 아무 말도 안 하면 8초 뒤 끝
    }

    func stop() {
        guard listening, !stopping else { return }
        stopping = true
        silence?.cancel()
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        // 마지막 결과가 안 오면 잠깐 뒤 그냥 끝낸다
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            self.finish()
        }
    }

    private func waitForSilence(_ seconds: Double) {
        silence?.cancel()
        silence = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    private func finish() {
        guard listening else { return }
        listening = false
        silence?.cancel()
        if engine.isRunning {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        task?.cancel()
        task = nil
        request = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = ""
        if !said.isEmpty { onFinish?(said) }
    }

    // 오디오 스레드에서 도는 부분은 메인 스레드와 분리
    nonisolated private static func installTap(on input: AVAudioInputNode, feeding req: SFSpeechAudioBufferRecognitionRequest) {
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in req.append(buffer) }
    }

    nonisolated private static func recognize(
        _ recognizer: SFSpeechRecognizer, _ req: SFSpeechAudioBufferRecognitionRequest,
        _ handler: @escaping @MainActor (String?, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: req) { result, error in
            let said = result?.bestTranscription.formattedString
            let ended = error != nil || (result?.isFinal ?? false)
            DispatchQueue.main.async { MainActor.assumeIsolated { handler(said, ended) } }
        }
    }

    nonisolated private static func authorize() async -> Bool {
        let status = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) }
        }
        guard status == .authorized else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}
