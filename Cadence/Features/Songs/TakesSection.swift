import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import AVFoundation

struct TakesSection: View {
    @Environment(\.modelContext) private var context
    @Bindable var song: Song
    @Binding var autoStart: Bool
    @State private var importing = false
    @State private var importError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RecorderPanel(autoStart: $autoStart) { fileName, duration, levels in
                let take = Take(title: "Take \(song.takes.count + 1)", fileName: fileName, duration: duration, levels: levels, song: song)
                context.insert(take)
                song.touch()
                if song.status == .idea { song.status = .writing }
            }

            HStack {
                SectionHeader(title: "Takes", subtitle: song.takes.isEmpty ? nil : "\(song.takes.count) recorded")
                Button {
                    importing = true
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(Color.primary.opacity(0.07), in: Capsule())
                }
                .buttonStyle(PressableStyle())
            }

            if song.takes.isEmpty {
                Text("Record an idea, or import a Voice Memo — then turn it into MIDI.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
            } else {
                ForEach(song.sortedTakes) { take in
                    TakeRow(take: take, tempo: song.tempo, beatsPerBar: song.beatsPerBar, songKey: song.key) { key in
                        song.key = key
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
        }
        .animation(Theme.spring, value: song.takes.count)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                for url in urls { importAudio(url) }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .alert("Import failed", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }

    private func importAudio(_ url: URL) {
        do {
            let name = try AudioStorage.importFile(from: url)
            let stored = AudioStorage.url(for: name)
            let info = AudioAnalysis.overview(url: stored)
            let title = url.deletingPathExtension().lastPathComponent
            let take = Take(title: title, fileName: name, duration: info.duration, levels: info.levels, song: song)
            context.insert(take)
            song.touch()
        } catch {
            importError = error.localizedDescription
        }
    }
}

enum AudioAnalysis {
    /// Duration plus a coarse peak envelope for drawing a waveform.
    static func overview(url: URL, buckets: Int = 90) -> (duration: Double, levels: [Float]) {
        guard let file = try? AVAudioFile(forReading: url) else { return (0, []) }
        let format = file.processingFormat
        let duration = Double(file.length) / format.sampleRate
        let frames = AVAudioFrameCount(min(file.length, AVAudioFramePosition(format.sampleRate * 600)))
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return (duration, []) }
        do { try file.read(into: buffer, frameCount: frames) } catch { return (duration, []) }
        guard let data = buffer.floatChannelData?[0] else { return (duration, []) }
        let count = Int(buffer.frameLength)
        let size = max(1, count / buckets)
        var levels: [Float] = []
        var i = 0
        while i < count {
            var peak: Float = 0
            let end = min(count, i + size)
            var j = i
            while j < end { peak = max(peak, abs(data[j])); j += 4 }
            levels.append(peak)
            i += size
        }
        let maxLevel = levels.max() ?? 1
        if maxLevel > 0 { levels = levels.map { pow($0 / maxLevel, 0.7) } }
        return (duration, levels)
    }
}

// MARK: - Recorder panel

struct RecorderPanel: View {
    @Binding var autoStart: Bool
    let onFinish: (String, Double, [Float]) -> Void
    @State private var recorder = AudioRecorder()

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                if recorder.isRecording {
                    LiveWaveform(levels: recorder.levels)
                        .frame(height: 56)
                        .transition(.opacity)
                } else {
                    Text("Tap to record")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(height: 56)
                        .transition(.opacity)
                }
            }
            HStack(spacing: 24) {
                if recorder.isRecording {
                    Button {
                        withAnimation(Theme.spring) { recorder.cancel() }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .frame(width: 48, height: 48)
                            .background(Color.primary.opacity(0.07), in: Circle())
                    }
                    .buttonStyle(PressableStyle())
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("Discard recording")
                }

                Button {
                    toggle()
                } label: {
                    ZStack {
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.15), lineWidth: 3)
                            .frame(width: 76, height: 76)
                        RoundedRectangle(cornerRadius: recorder.isRecording ? 8 : 30, style: .continuous)
                            .fill(Color.accentColor)
                            .frame(width: recorder.isRecording ? 28 : 60, height: recorder.isRecording ? 28 : 60)
                    }
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(recorder.isRecording ? "Stop recording" : "Start recording")
                .sensoryFeedback(.impact(weight: .medium), trigger: recorder.isRecording)

                if recorder.isRecording {
                    Text(recorder.elapsed.clock)
                        .font(.title3.weight(.medium))
                        .monospacedDigit()
                        .frame(width: 48)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            if recorder.permissionDenied {
                Text("Microphone access is off. Turn it on in Settings › Cadence.")
                    .font(.footnote)
                    .foregroundStyle(TheoryFinding.Severity.warning.color)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .animation(Theme.spring, value: recorder.isRecording)
        .onAppear {
            if autoStart {
                autoStart = false
                toggle()
            }
        }
        .onDisappear {
            if recorder.isRecording, let r = recorder.stop() { onFinish(r.fileName, r.duration, r.levels) }
        }
    }

    private func toggle() {
        if recorder.isRecording {
            if let r = recorder.stop() { onFinish(r.fileName, r.duration, r.levels) }
        } else {
            Task { await recorder.start() }
        }
    }
}

// MARK: - Take row

struct TakeRow: View {
    @Environment(\.modelContext) private var context
    @Bindable var take: Take
    let tempo: Int
    let beatsPerBar: Int
    var songKey: MusicalKey? = nil
    var compact = false
    var onUseKey: ((MusicalKey) -> Void)? = nil

    @State private var player = AudioPlayer.shared
    @State private var renaming = false
    @State private var newName = ""
    @State private var showingMIDI = false

    private var isCurrent: Bool { player.currentURL == take.url }

    init(take: Take, tempo: Int, beatsPerBar: Int, songKey: MusicalKey? = nil, compact: Bool = false, onUseKey: ((MusicalKey) -> Void)? = nil) {
        self.take = take
        self.tempo = tempo
        self.beatsPerBar = beatsPerBar
        self.songKey = songKey
        self.compact = compact
        self.onUseKey = onUseKey
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    player.toggle(take.url)
                } label: {
                    Image(systemName: isCurrent && player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(Color.accentColor, in: Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(isCurrent && player.isPlaying ? "Pause" : "Play")

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(take.displayTitle).font(.headline).lineLimit(1)
                        if take.midiData != nil {
                            Image(systemName: "pianokeys").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Text("\(take.duration.clock) · \(take.createdAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !compact {
                    Menu {
                        Button { showingMIDI = true } label: { Label("Convert to MIDI", systemImage: "pianokeys") }
                        Button { newName = take.title; renaming = true } label: { Label("Rename", systemImage: "pencil") }
                        ShareLink(item: take.url) { Label("Share audio", systemImage: "square.and.arrow.up") }
                        Divider()
                        Button(role: .destructive) { delete() } label: { Label("Delete", systemImage: "trash") }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, height: 36)
                            .contentShape(Rectangle())
                    }
                }
            }

            WaveformView(levels: take.levels, progress: isCurrent ? player.progress : 0)
                .frame(height: 38)
                .overlay {
                    GeometryReader { geo in
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { location in
                                if !isCurrent { player.play(take.url) }
                                player.seek(to: location.x / max(1, geo.size.width))
                            }
                    }
                }

            if !compact {
                Button {
                    showingMIDI = true
                } label: {
                    Label(take.midiData == nil ? "Voice memo → MIDI" : "Open MIDI", systemImage: "pianokeys")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
        }
        .card()
        .alert("Rename take", isPresented: $renaming) {
            TextField("Name", text: $newName)
            Button("Save") { take.title = newName }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showingMIDI) {
            MIDIConversionView(take: take, tempo: tempo, beatsPerBar: beatsPerBar, songKey: songKey, onUseKey: onUseKey)
                .presentationCornerRadius(28)
        }
    }

    private func delete() {
        if isCurrent { player.stop() }
        AudioStorage.delete(fileName: take.fileName)
        withAnimation(Theme.spring) { context.delete(take) }
    }
}
