import Foundation
import Observation

struct Tuning: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    /// MIDI note numbers, lowest-pitched string first (as you look at a chord chart, left to right).
    var strings: [Int]
    var instrument: String = "Guitar"
    var isCustom: Bool = false

    var noteNames: String {
        strings.map { Note.name($0) }.joined(separator: " ")
    }

    var compactNotes: String {
        strings.map { Note.name($0).replacingOccurrences(of: "♯", with: "#").replacingOccurrences(of: "♭", with: "b") }.joined()
    }

    static let standard = Tuning(id: "std", name: "Standard", strings: [40, 45, 50, 55, 59, 64])

    static let presets: [Tuning] = [
        standard,
        Tuning(id: "dropd", name: "Drop D", strings: [38, 45, 50, 55, 59, 64]),
        Tuning(id: "halfdown", name: "Half Step Down", strings: [39, 44, 49, 54, 58, 63]),
        Tuning(id: "dstd", name: "D Standard", strings: [38, 43, 48, 53, 57, 62]),
        Tuning(id: "dropc", name: "Drop C", strings: [36, 43, 48, 53, 57, 62]),
        Tuning(id: "dropb", name: "Drop B", strings: [35, 42, 47, 52, 56, 61]),
        Tuning(id: "ddropd", name: "Double Drop D", strings: [38, 45, 50, 55, 59, 62]),
        Tuning(id: "dadgad", name: "DADGAD", strings: [38, 45, 50, 55, 57, 62]),
        Tuning(id: "opend", name: "Open D", strings: [38, 45, 50, 54, 57, 62]),
        Tuning(id: "opendm", name: "Open D Minor", strings: [38, 45, 50, 53, 57, 62]),
        Tuning(id: "openg", name: "Open G", strings: [38, 43, 50, 55, 59, 62]),
        Tuning(id: "opene", name: "Open E", strings: [40, 47, 52, 56, 59, 64]),
        Tuning(id: "opena", name: "Open A", strings: [40, 45, 52, 57, 61, 64]),
        Tuning(id: "openc", name: "Open C", strings: [36, 43, 48, 55, 60, 64]),
        Tuning(id: "c6", name: "C6", strings: [36, 45, 48, 55, 60, 64]),
        Tuning(id: "cgcfce", name: "CGCFCE", strings: [36, 43, 48, 53, 60, 64]),
        Tuning(id: "fourths", name: "All Fourths", strings: [40, 45, 50, 55, 60, 65]),
        Tuning(id: "nashville", name: "Nashville (High-Strung)", strings: [52, 57, 62, 67, 59, 64]),
        Tuning(id: "7std", name: "7-String Standard", strings: [35, 40, 45, 50, 55, 59, 64], instrument: "7-String"),
        Tuning(id: "bass4", name: "Bass Standard", strings: [28, 33, 38, 43], instrument: "Bass"),
        Tuning(id: "bass5", name: "5-String Bass", strings: [23, 28, 33, 38, 43], instrument: "Bass"),
        Tuning(id: "uke", name: "Ukulele (GCEA)", strings: [67, 60, 64, 69], instrument: "Ukulele"),
        Tuning(id: "baritoneuke", name: "Baritone Ukulele", strings: [50, 55, 59, 64], instrument: "Ukulele"),
    ]
}

/// User-made tunings, kept in UserDefaults.
@Observable
final class TuningStore {
    static let shared = TuningStore()
    private let key = "customTunings.v1"

    var custom: [Tuning] = []

    var all: [Tuning] { Tuning.presets + custom }

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([Tuning].self, from: data) {
            custom = list
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(custom) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func tuning(id: String) -> Tuning? { all.first { $0.id == id } }

    func upsert(_ tuning: Tuning) {
        if let i = custom.firstIndex(where: { $0.id == tuning.id }) { custom[i] = tuning } else { custom.append(tuning) }
        save()
    }

    func delete(_ tuning: Tuning) {
        custom.removeAll { $0.id == tuning.id }
        save()
    }
}
