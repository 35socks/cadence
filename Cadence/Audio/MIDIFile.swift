import Foundation

/// Writes a Standard MIDI File (format 0).
enum MIDIFile {
    static let ticksPerQuarter = 480

    static func data(notes: [DetectedNote], tempo: Int, beatsPerBar: Int = 4, trackName: String = "Cadence", program: UInt8 = 0) -> Data {
        var track = Data()
        let bpm = Double(max(20, tempo))
        func ticks(_ seconds: Double) -> Int { Int((seconds * bpm / 60.0 * Double(ticksPerQuarter)).rounded()) }

        func append(_ bytes: [UInt8]) { track.append(contentsOf: bytes) }

        // Meta: track name
        let nameBytes: [UInt8] = Array(trackName.utf8.prefix(120))
        append(vlq(0)); append([0xFF, 0x03]); append(vlq(nameBytes.count)); append(nameBytes)
        // Meta: tempo (microseconds per quarter)
        let mpq = Int(60_000_000 / bpm)
        let tempoBytes: [UInt8] = [UInt8((mpq >> 16) & 0xFF), UInt8((mpq >> 8) & 0xFF), UInt8(mpq & 0xFF)]
        append(vlq(0)); append([0xFF, 0x51, 0x03]); append(tempoBytes)
        // Meta: time signature
        let numerator = UInt8(max(1, min(16, beatsPerBar)))
        append(vlq(0)); append([0xFF, 0x58, 0x04, numerator, 0x02, 0x18, 0x08])
        // Program change
        append(vlq(0)); append([0xC0, program & 0x7F])

        struct Event { let tick: Int; let isOn: Bool; let pitch: UInt8; let velocity: UInt8 }
        var events: [Event] = []
        for n in notes {
            let p = UInt8(max(0, min(127, n.pitch)))
            let start = ticks(n.start)
            let end = max(start + 1, ticks(n.end))
            events.append(Event(tick: start, isOn: true, pitch: p, velocity: UInt8(max(1, min(127, n.velocity)))))
            events.append(Event(tick: end, isOn: false, pitch: p, velocity: 0))
        }
        // Note-offs before note-ons at the same tick.
        events.sort { a, b in a.tick == b.tick ? (!a.isOn && b.isOn) : a.tick < b.tick }

        var last = 0
        for e in events {
            append(vlq(e.tick - last))
            let status: UInt8 = e.isOn ? 0x90 : 0x80
            let velocity: UInt8 = e.isOn ? e.velocity : 0x40
            append([status, e.pitch, velocity])
            last = e.tick
        }
        append(vlq(0)); append([0xFF, 0x2F, 0x00])

        var file = Data()
        file.append(contentsOf: Array("MThd".utf8))
        file.append(contentsOf: be32(6))
        file.append(contentsOf: be16(0))      // format 0
        file.append(contentsOf: be16(1))      // one track
        file.append(contentsOf: be16(ticksPerQuarter))
        file.append(contentsOf: Array("MTrk".utf8))
        file.append(contentsOf: be32(track.count))
        file.append(track)
        return file
    }

    /// Writes to a temporary file and returns its URL (for sharing).
    static func export(notes: [DetectedNote], tempo: Int, beatsPerBar: Int, name: String) throws -> URL {
        let safe = name.components(separatedBy: CharacterSet.alphanumerics.union(.whitespaces).inverted).joined()
        let fileName = (safe.trimmingCharacters(in: .whitespaces).isEmpty ? "Cadence" : safe) + ".mid"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try data(notes: notes, tempo: tempo, beatsPerBar: beatsPerBar, trackName: name).write(to: url, options: .atomic)
        return url
    }

    private static func vlq(_ value: Int) -> [UInt8] {
        var v = max(0, value)
        var bytes: [UInt8] = [UInt8(v & 0x7F)]
        v >>= 7
        while v > 0 {
            bytes.insert(UInt8((v & 0x7F) | 0x80), at: 0)
            v >>= 7
        }
        return bytes
    }

    private static func be32(_ v: Int) -> [UInt8] {
        [UInt8((v >> 24) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)]
    }

    private static func be16(_ v: Int) -> [UInt8] {
        [UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)]
    }
}
