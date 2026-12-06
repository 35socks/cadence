import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Fast idea capture: record first, file it into a song later.
struct CaptureView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \Take.createdAt, order: .reverse) private var allTakes: [Take]
    @Query(sort: \Song.updatedAt, order: .reverse) private var songs: [Song]
    @AppStorage("captureTempo") private var tempo = 100
    @State private var autoStart = false
    @State private var importing = false

    private var inbox: [Take] { allTakes.filter { $0.song == nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Catch it before it's gone.")
                            .font(.title2.weight(.semibold))
                        Text("Hum the melody, mumble the words, play the riff. Sort it out later.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .blurFadeIn()

                    RecorderPanel(autoStart: $autoStart) { fileName, duration, levels in
                        let n = inbox.count + 1
                        let take = Take(title: "Idea \(n)", fileName: fileName, duration: duration, levels: levels)
                        context.insert(take)
                    }
                    .blurFadeIn(delay: 0.05)

                    HStack {
                        SectionHeader(title: "Inbox", subtitle: inbox.isEmpty ? "Empty" : "\(inbox.count) unfiled idea\(inbox.count == 1 ? "" : "s")")
                        Button {
                            importing = true
                        } label: {
                            Label("Voice Memo", systemImage: "square.and.arrow.down")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .frame(minHeight: 36)
                                .background(Color.primary.opacity(0.07), in: Capsule())
                        }
                        .buttonStyle(PressableStyle())
                    }

                    if inbox.isEmpty {
                        Text("Ideas you record here wait in the inbox until you move them into a song. Imported Voice Memos land here too.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .card()
                    }

                    ForEach(inbox) { take in
                        VStack(alignment: .leading, spacing: 8) {
                            TakeRow(take: take, tempo: tempo, beatsPerBar: 4)
                            Menu {
                                Button {
                                    let song = Song(title: take.displayTitle, tempo: tempo)
                                    context.insert(song)
                                    take.song = song
                                    router.open(song)
                                } label: { Label("New song from this", systemImage: "plus") }
                                if !songs.isEmpty {
                                    Divider()
                                    ForEach(songs.prefix(15)) { song in
                                        Button(song.displayTitle) {
                                            withAnimation(Theme.spring) {
                                                take.song = song
                                                song.touch()
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Label("Move to song", systemImage: "arrow.turn.down.right")
                                    .font(.subheadline.weight(.medium))
                                    .padding(.leading, 6)
                            }
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("MIDI tempo for inbox ideas").font(.caption).foregroundStyle(.secondary)
                        Stepper("\(tempo) BPM", value: $tempo, in: 40...240)
                    }
                    .card()
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.bottom, 32)
                .animation(Theme.spring, value: inbox.map(\.id))
            }
            .background(Theme.background)
            .navigationTitle("Capture")
            .fileImporter(isPresented: $importing, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                for url in urls {
                    guard let name = try? AudioStorage.importFile(from: url) else { continue }
                    let info = AudioAnalysis.overview(url: AudioStorage.url(for: name))
                    let take = Take(title: url.deletingPathExtension().lastPathComponent, fileName: name, duration: info.duration, levels: info.levels)
                    context.insert(take)
                }
            }
        }
    }
}
