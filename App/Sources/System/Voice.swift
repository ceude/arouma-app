import AroumaCore
import AVFoundation
import Foundation
import Observation
import Speech

/// Hands the sound from the microphone to the recogniser. The sound arrives on a thread of its own.
private final class Feed: @unchecked Sendable {
    private let lock = NSLock(); private var request: SFSpeechAudioBufferRecognitionRequest?
    func set(_ r: SFSpeechAudioBufferRecognitionRequest?) { lock.lock(); let old = request; request = r; lock.unlock(); old?.endAudio() }
    func take(_ b: AVAudioPCMBuffer) { lock.lock(); let r = request; lock.unlock(); r?.append(b) }
    func connect(_ n: AVAudioInputNode, _ f: AVAudioFormat) { n.removeTap(onBus: 0); n.installTap(onBus: 0, bufferSize: 1024, format: f) { [weak self] b, _ in self?.take(b) } }
    static func mayListen() async -> Bool { await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } } }
    static func recognise(_ r: SFSpeechRecognizer, _ q: SFSpeechAudioBufferRecognitionRequest, _ heard: @escaping @Sendable ([Dictation.Word], Bool) -> Void) -> SFSpeechRecognitionTask {
        r.recognitionTask(with: q) { result, error in
            heard(result?.bestTranscription.segments.map { Dictation.Word(text: $0.substring, start: $0.timestamp, length: $0.duration) } ?? [], (result?.isFinal ?? false) || error != nil)
        }
    }
}

/// Listens to names and writes them down. Only the recognition on the phone itself is used; nothing that is said leaves it.
@MainActor @Observable final class Voice {
    enum State: Equatable { case off, asking, listening, noAccess, notHere }
    private(set) var state = State.off
    private(set) var names: [String] = []
    /// Names from earlier pieces; the recogniser begins anew after a long silence.
    @ObservationIgnored private var kept: [String] = []
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let feed = Feed()
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var round = 0
    @ObservationIgnored private var connected = false

    private static func locales(_ l: Language) -> [String] { switch l { case .ar: return ["ar-SA", "ar-AE", "ar"]; case .tr: return ["tr-TR"]; case .en: return ["en-US", "en-GB"] } }

    func start(_ l: Language) async {
        guard state != .listening, state != .asking else { return }
        state = .asking; names = []; kept = []
        let may: Bool; if await Feed.mayListen() { may = await AVAudioApplication.requestRecordPermission() } else { may = false }
        guard state == .asking, !Task.isCancelled else { return }                    // closed while the phone was asking: the microphone stays off
        guard may else { state = .noAccess; return }
        guard let r = Voice.locales(l).lazy.compactMap({ SFSpeechRecognizer(locale: Locale(identifier: $0)) }).first(where: { $0.supportsOnDeviceRecognition && $0.isAvailable }) else { state = .notHere; return }
        do {
            let s = AVAudioSession.sharedInstance(); try s.setCategory(.record, mode: .measurement, options: .duckOthers); try s.setActive(true, options: .notifyOthersOnDeactivation)
            let input = engine.inputNode, format = input.outputFormat(forBus: 0); guard format.sampleRate > 0, format.channelCount > 0 else { stop(); state = .notHere; return }
            feed.connect(input, format); connected = true; engine.prepare(); try engine.start(); state = .listening; listen(r)
        } catch { stop(); state = .notHere }
    }
    private func listen(_ r: SFSpeechRecognizer) {
        let q = SFSpeechAudioBufferRecognitionRequest(); q.requiresOnDeviceRecognition = true; q.shouldReportPartialResults = true; q.taskHint = .dictation
        feed.set(q); round += 1; let mine = round
        task = Feed.recognise(r, q) { [weak self] words, ended in
            Task { @MainActor in
                guard let self, self.round == mine, self.state == .listening else { return }
                if !words.isEmpty { self.names = self.kept + Dictation.names(words) }
                if ended {
                    self.kept = self.names
                    // a short breath, so that a recogniser that fails at once is not asked without end
                    try? await Task.sleep(nanoseconds: 300_000_000); if self.round == mine, self.state == .listening { self.listen(r) }
                }
            }
        }
    }
    func stop() {
        round += 1
        if engine.isRunning { engine.stop() }
        if connected { engine.inputNode.removeTap(onBus: 0); connected = false }
        feed.set(nil); task?.cancel(); task = nil
        guard state == .listening || state == .asking else { return }
        state = .off
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    /// Takes one wrong name out, after listening has ended.
    func remove(_ i: Int) { if names.indices.contains(i) { names.remove(at: i) } }
}
