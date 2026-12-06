import Foundation
import AVFoundation
import Accelerate

struct DetectedNote: Codable, Hashable, Identifiable {
    var id = UUID()
    var pitch: Int
    var start: Double
    var duration: Double
    var velocity: Int

    var end: Double { start + duration }
}

struct MIDIConversionOptions {
    var quantize: Bool = true
    var tempo: Int = 100
    /// Grid in beats (0.25 = sixteenth notes, 0.5 = eighth notes).
    var grid: Double = 0.25
    var minNoteLength: Double = 0.08
    var sensitivity: Double = 0.5   // 0...1, higher picks up quieter notes
}

enum PitchToMIDIError: LocalizedError {
    case unreadable, empty
    var errorDescription: String? {
        switch self {
        case .unreadable: return "Couldn't read that audio file."
        case .empty: return "No sung or played notes were found. Try a cleaner, louder take."
        }
    }
}

/// Monophonic pitch tracking (YIN) + note segmentation. Built for humming, singing and single-note lines.
enum PitchToMIDI {
    static let analysisRate: Double = 11025

    static func convert(url: URL, options: MIDIConversionOptions) throws -> [DetectedNote] {
        let (samples, rate) = try loadMono(url: url)
        guard samples.count > 2048 else { throw PitchToMIDIError.empty }

        let frameSize = 1024
        let hop = 128
        let minFreq = 65.0, maxFreq = 1100.0
        let tauMin = Int(rate / maxFreq)
        let tauMax = min(Int(rate / minFreq), frameSize / 2 - 1)
        let w = frameSize / 2

        var pitches: [Double?] = []
        var energies: [Float] = []
        var d = [Float](repeating: 0, count: tauMax + 1)

        var frameStart = 0
        samples.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return }
            while frameStart + frameSize < samples.count {
                let p = base + frameStart
                var rms: Float = 0
                vDSP_rmsqv(p, 1, &rms, vDSP_Length(frameSize))
                energies.append(rms)

                // Difference function.
                d[0] = 0
                for tau in 1...tauMax {
                    var r: Float = 0
                    vDSP_distancesq(p, 1, p + tau, 1, &r, vDSP_Length(w))
                    d[tau] = r
                }
                // Cumulative mean normalised difference.
                var running: Float = 0
                var cmnd = [Float](repeating: 1, count: tauMax + 1)
                for tau in 1...tauMax {
                    running += d[tau]
                    cmnd[tau] = running > 0 ? d[tau] * Float(tau) / running : 1
                }
                var found: Int?
                var tau = tauMin
                while tau < tauMax {
                    if cmnd[tau] < 0.15 {
                        while tau + 1 < tauMax && cmnd[tau + 1] < cmnd[tau] { tau += 1 }
                        found = tau
                        break
                    }
                    tau += 1
                }
                if let t = found, t > 1, t < tauMax {
                    let s0 = cmnd[t - 1], s1 = cmnd[t], s2 = cmnd[t + 1]
                    let denom = 2 * (2 * s1 - s2 - s0)
                    let shift = denom != 0 ? (s2 - s0) / denom : 0
                    let refined = Double(t) + Double(shift)
                    pitches.append(refined > 0 ? rate / refined : nil)
                } else {
                    pitches.append(nil)
                }
                frameStart += hop
            }
        }

        guard let peak = energies.max(), peak > 0.002 else { throw PitchToMIDIError.empty }
        let gate = peak * Float(0.25 - 0.2 * options.sensitivity)
        let frameDuration = Double(hop) / rate

        // Frame-wise MIDI values, gated by loudness.
        var midi: [Double?] = zip(pitches, energies).map { p, e in
            guard let p, e >= gate else { return nil }
            return Note.midi(frequency: p)
        }
        midi = medianFilter(midi, radius: 2)

        // Segment into notes.
        var notes: [DetectedNote] = []
        var segStart: Int?
        var segValues: [Double] = []
        var segEnergy: [Float] = []
        var pendingChange = 0

        func closeSegment(at end: Int) {
            guard let s = segStart, !segValues.isEmpty else { segStart = nil; segValues = []; segEnergy = []; return }
            let length = Double(end - s) * frameDuration
            if length >= options.minNoteLength {
                let sorted = segValues.sorted()
                let pitch = Int(sorted[sorted.count / 2].rounded())
                let meanE = segEnergy.reduce(0, +) / Float(max(1, segEnergy.count))
                let vel = Int(40 + 87 * min(1, Double(meanE / peak)))
                notes.append(DetectedNote(pitch: pitch, start: Double(s) * frameDuration, duration: length, velocity: min(127, vel)))
            }
            segStart = nil; segValues = []; segEnergy = []
        }

        for i in 0..<midi.count {
            guard let m = midi[i] else {
                closeSegment(at: i)
                pendingChange = 0
                continue
            }
            if segStart == nil {
                segStart = i
                segValues = [m]
                segEnergy = [energies[i]]
                continue
            }
            let current = segValues.sorted()[segValues.count / 2]
            let isRearticulation = i >= 3 && energies[i] > energies[i - 3] * 2.2 && energies[i - 3] < peak * 0.4
            if abs(m - current) > 0.75 {
                pendingChange += 1
                if pendingChange >= 3 {
                    closeSegment(at: i - 2)
                    segStart = i - 2
                    segValues = [m]
                    segEnergy = [energies[i]]
                    pendingChange = 0
                }
            } else if isRearticulation && segValues.count > 6 {
                closeSegment(at: i)
                segStart = i
                segValues = [m]
                segEnergy = [energies[i]]
                pendingChange = 0
            } else {
                pendingChange = 0
                segValues.append(m)
                segEnergy.append(energies[i])
            }
        }
        closeSegment(at: midi.count)

        guard !notes.isEmpty else { throw PitchToMIDIError.empty }
        return options.quantize ? quantize(notes, tempo: options.tempo, grid: options.grid) : notes
    }

    static func quantize(_ notes: [DetectedNote], tempo: Int, grid: Double) -> [DetectedNote] {
        let secondsPerBeat = 60.0 / Double(max(30, tempo))
        let step = secondsPerBeat * grid
        var out: [DetectedNote] = []
        for n in notes {
            let s = (n.start / step).rounded() * step
            var e = (n.end / step).rounded() * step
            if e <= s { e = s + step }
            var q = n
            q.start = s
            q.duration = e - s
            if let last = out.last, last.end > q.start {
                out[out.count - 1].duration = max(step, q.start - last.start)
            }
            out.append(q)
        }
        return out
    }

    static func estimateKey(_ notes: [DetectedNote]) -> MusicalKey? {
        var h = Array(repeating: 0.0, count: 12)
        for n in notes { h[Note.pc(n.pitch)] += n.duration }
        return MusicalKey.estimate(histogram: h)?.key
    }

    // MARK: Audio loading

    private static func loadMono(url: URL) throws -> (samples: [Float], rate: Double) {
        guard let file = try? AVAudioFile(forReading: url) else { throw PitchToMIDIError.unreadable }
        let format = file.processingFormat
        let frames = AVAudioFrameCount(file.length)
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { throw PitchToMIDIError.empty }
        try file.read(into: buffer)
        guard let channels = buffer.floatChannelData else { throw PitchToMIDIError.unreadable }
        let count = Int(buffer.frameLength)
        let channelCount = Int(format.channelCount)

        var mono = [Float](repeating: 0, count: count)
        mono.withUnsafeMutableBufferPointer { dst in
            guard let out = dst.baseAddress else { return }
            for c in 0..<channelCount {
                vDSP_vadd(out, 1, channels[c], 1, out, 1, vDSP_Length(count))
            }
            if channelCount > 1 {
                var scale = 1 / Float(channelCount)
                vDSP_vsmul(out, 1, &scale, out, 1, vDSP_Length(count))
            }
        }

        // Downsample to ~11 kHz with a simple box filter (fine for voice pitch).
        let factor = max(1, Int((format.sampleRate / analysisRate).rounded()))
        guard factor > 1 else { return (mono, format.sampleRate) }
        let outCount = count / factor
        var out = [Float](repeating: 0, count: outCount)
        mono.withUnsafeBufferPointer { src in
            guard let base = src.baseAddress else { return }
            for i in 0..<outCount {
                var sum: Float = 0
                vDSP_sve(base + i * factor, 1, &sum, vDSP_Length(factor))
                out[i] = sum / Float(factor)
            }
        }
        return (out, format.sampleRate / Double(factor))
    }

    private static func medianFilter(_ values: [Double?], radius: Int) -> [Double?] {
        guard values.count > radius * 2 else { return values }
        var out = values
        for i in 0..<values.count {
            guard values[i] != nil else { continue }
            let lo = max(0, i - radius), hi = min(values.count - 1, i + radius)
            let window = values[lo...hi].compactMap { $0 }
            guard window.count >= 2 else { continue }
            let s = window.sorted()
            out[i] = s[s.count / 2]
        }
        return out
    }
}
