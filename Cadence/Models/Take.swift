import Foundation
import SwiftData

@Model
final class Take {
    var id: UUID = UUID()
    var title: String = ""
    var fileName: String = ""
    var createdAt: Date = Date()
    var duration: Double = 0
    var levelsData: Data = Data()
    var midiData: Data?
    var isFavorite: Bool = false
    var song: Song?

    init(title: String, fileName: String, duration: Double, levels: [Float], song: Song? = nil) {
        self.id = UUID()
        self.title = title
        self.fileName = fileName
        self.createdAt = Date()
        self.duration = duration
        self.levelsData = (try? JSONEncoder().encode(levels)) ?? Data()
        self.song = song
    }

    var url: URL { AudioStorage.url(for: fileName) }

    var levels: [Float] {
        (try? JSONDecoder().decode([Float].self, from: levelsData)) ?? []
    }

    var midiNotes: [DetectedNote]? {
        get { midiData.flatMap { try? JSONDecoder().decode([DetectedNote].self, from: $0) } }
        set { midiData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var displayTitle: String { title.isEmpty ? "Take" : title }
}

enum AudioStorage {
    static var directory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Recordings", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    static func newFileName(ext: String = "m4a") -> String {
        "\(UUID().uuidString).\(ext)"
    }

    static func delete(fileName: String) {
        try? FileManager.default.removeItem(at: url(for: fileName))
    }

    /// Copy an imported file (e.g. a Voice Memo) into the app's storage.
    static func importFile(from source: URL) throws -> String {
        let ext = source.pathExtension.isEmpty ? "m4a" : source.pathExtension
        let name = newFileName(ext: ext)
        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }
        try FileManager.default.copyItem(at: source, to: url(for: name))
        return name
    }
}
