import Foundation
import AVFoundation
import Observation

enum AudioSession {
    static func configureForRecording() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try session.setActive(true)
    }

    static func configureForPlayback() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    static func requestMicrophone() async -> Bool {
        await withCheckedContinuation { cont in
            AVAudioApplication.requestRecordPermission { granted in
                cont.resume(returning: granted)
            }
        }
    }
}

/// Records takes to m4a with live level metering.
@MainActor
@Observable
final class AudioRecorder {
    var isRecording = false
    var elapsed: TimeInterval = 0
    var levels: [Float] = []
    var permissionDenied = false
    var errorMessage: String?

    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var fileName: String?

    func start() async {
        guard !isRecording else { return }
        let granted = await AudioSession.requestMicrophone()
        guard granted else { permissionDenied = true; return }
        do {
            AudioPlayer.shared.stop()
            try AudioSession.configureForRecording()
            let name = AudioStorage.newFileName()
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
                AVEncoderBitRateKey: 160_000
            ]
            let r = try AVAudioRecorder(url: AudioStorage.url(for: name), settings: settings)
            r.isMeteringEnabled = true
            guard r.record() else { errorMessage = "Recording couldn't start."; return }
            recorder = r
            fileName = name
            levels = []
            elapsed = 0
            isRecording = true
            let t = Timer(timeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tick() }
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func tick() {
        guard let r = recorder, r.isRecording else { return }
        r.updateMeters()
        let db = r.averagePower(forChannel: 0)
        let normalized = max(0, min(1, (db + 55) / 55))
        levels.append(normalized)
        elapsed = r.currentTime
    }

    /// Stops and returns the finished recording info.
    func stop() -> (fileName: String, duration: TimeInterval, levels: [Float])? {
        guard isRecording, let r = recorder, let name = fileName else { return nil }
        let duration = r.currentTime
        r.stop()
        timer?.invalidate()
        timer = nil
        recorder = nil
        isRecording = false
        let summary = Self.downsample(levels, to: 90)
        AudioSession.configureForPlayback()
        guard duration > 0.3 else {
            AudioStorage.delete(fileName: name)
            return nil
        }
        return (name, duration, summary)
    }

    func cancel() {
        guard isRecording, let name = fileName else { return }
        recorder?.stop()
        timer?.invalidate()
        timer = nil
        recorder = nil
        isRecording = false
        AudioStorage.delete(fileName: name)
    }

    static func downsample(_ values: [Float], to count: Int) -> [Float] {
        guard values.count > count, count > 0 else { return values }
        let size = Double(values.count) / Double(count)
        return (0..<count).map { i in
            let lo = Int(Double(i) * size), hi = min(values.count, Int(Double(i + 1) * size))
            let slice = values[lo..<max(lo + 1, hi)]
            return slice.max() ?? 0
        }
    }
}

/// Single shared player for takes.
@MainActor
@Observable
final class AudioPlayer {
    static let shared = AudioPlayer()
    private init() {}

    var currentURL: URL?
    var isPlaying = false
    var progress: Double = 0
    var duration: Double = 0

    private var player: AVAudioPlayer?
    private var timer: Timer?

    func toggle(_ url: URL) {
        if currentURL == url, let p = player {
            if p.isPlaying { p.pause(); isPlaying = false } else { p.play(); isPlaying = true }
            return
        }
        play(url)
    }

    func play(_ url: URL) {
        stop()
        AudioSession.configureForPlayback()
        guard let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.prepareToPlay()
        p.play()
        player = p
        currentURL = url
        duration = p.duration
        isPlaying = true
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let p = self.player, p.duration > 0 else { return }
                if !p.isPlaying && self.isPlaying && p.currentTime == 0 {
                    // Finished naturally (AVAudioPlayer resets currentTime to 0 at the end).
                    self.stop()
                    return
                }
                self.progress = p.currentTime / p.duration
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func seek(to fraction: Double) {
        guard let p = player else { return }
        p.currentTime = max(0, min(1, fraction)) * p.duration
        progress = fraction
    }

    func stop() {
        player?.stop()
        player = nil
        timer?.invalidate()
        timer = nil
        isPlaying = false
        progress = 0
        currentURL = nil
    }
}

/// Plays detected notes with a soft synthesized tone so you can hear the MIDI conversion.
@MainActor
@Observable
final class NotePreviewPlayer {
    var isPlaying = false
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private var configured = false
    private let sampleRate: Double = 44_100

    func toggle(_ notes: [DetectedNote]) {
        if isPlaying { stop() } else { play(notes) }
    }

    func play(_ notes: [DetectedNote]) {
        guard let end = notes.map(\.end).max(), end > 0 else { return }
        AudioPlayer.shared.stop()
        AudioSession.configureForPlayback()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }
        if !configured {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            configured = true
        }
        let total = AVAudioFrameCount((end + 0.4) * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: total),
              let data = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = total
        for i in 0..<Int(total) { data[i] = 0 }

        for n in notes {
            let freq = Note.frequency(midi: Double(n.pitch))
            let start = Int(n.start * sampleRate)
            let length = Int((n.duration + 0.15) * sampleRate)
            let amp = Float(0.12 + 0.18 * Double(n.velocity) / 127.0)
            let attack = Int(0.012 * sampleRate)
            let release = Int(0.15 * sampleRate)
            for k in 0..<length {
                let idx = start + k
                if idx >= Int(total) { break }
                let t = Double(k) / sampleRate
                var env: Float = 1
                if k < attack { env = Float(k) / Float(attack) }
                if k > length - release { env = Float(length - k) / Float(release) }
                env *= Float(exp(-t * 1.6))
                let phase = 2 * Double.pi * freq * t
                let s = sin(phase) + 0.35 * sin(2 * phase) + 0.12 * sin(3 * phase)
                data[idx] += Float(s) * amp * env
            }
        }
        do {
            if !engine.isRunning { try engine.start() }
            node.stop()
            node.scheduleBuffer(buffer, at: nil, options: []) { [weak self] in
                Task { @MainActor in self?.isPlaying = false }
            }
            node.play()
            isPlaying = true
        } catch {
            isPlaying = false
        }
    }

    func stop() {
        if configured { node.stop() }
        isPlaying = false
    }
}
