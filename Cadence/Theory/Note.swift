import Foundation

/// Pitch-class helpers. Pitch classes are 0...11 with C = 0.
enum Note {
    static let sharpNames = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
    static let flatNames  = ["C", "D♭", "D", "E♭", "E", "F", "G♭", "G", "A♭", "A", "B♭", "B"]

    static func pc(_ value: Int) -> Int { ((value % 12) + 12) % 12 }

    static func name(_ pitchClass: Int, flats: Bool = false) -> String {
        let i = pc(pitchClass)
        return flats ? flatNames[i] : sharpNames[i]
    }

    /// Name with octave, e.g. 40 -> "E2".
    static func midiName(_ midi: Int, flats: Bool = false) -> String {
        "\(name(midi, flats: flats))\(midi / 12 - 1)"
    }

    static func frequency(midi: Double) -> Double {
        440.0 * pow(2.0, (midi - 69.0) / 12.0)
    }

    static func midi(frequency: Double) -> Double {
        69.0 + 12.0 * log2(frequency / 440.0)
    }

    static func intervalName(_ semitones: Int) -> String {
        switch pc(semitones) {
        case 0: return "unison/octave"
        case 1: return "minor 2nd"
        case 2: return "major 2nd"
        case 3: return "minor 3rd"
        case 4: return "major 3rd"
        case 5: return "perfect 4th"
        case 6: return "tritone"
        case 7: return "perfect 5th"
        case 8: return "minor 6th"
        case 9: return "major 6th"
        case 10: return "minor 7th"
        default: return "major 7th"
        }
    }
}
