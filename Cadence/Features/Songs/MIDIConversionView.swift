import SwiftUI

struct MIDIConversionView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var take: Take
    let tempo: Int
    let beatsPerBar: Int
    var songKey: MusicalKey?
    var onUseKey: ((MusicalKey) -> Void)?

    @State private var notes: [DetectedNote] = []
    @State private var quantize = true
    @State private var grid = 0.25
    @State private var sensitivity = 0.5
    @State private var transpose = 0
    @State private var working = false
    @State private var errorMessage: String?
    @State private var exportURL: URL?
    @State private var preview = NotePreviewPlayer()

    private var output: [DetectedNote] {
        notes.map { var n = $0; n.pitch = max(0, min(127, n.pitch + transpose)); return n }
    }

    private var detectedKey: MusicalKey? { output.isEmpty ? nil : PitchToMIDI.estimateKey(output) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(take.displayTitle).font(.title2.weight(.semibold))
                        Text("Hum, sing or play one note at a time. Cadence tracks the pitch and writes a MIDI file you can drop into any DAW.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Toggle("Snap to grid (\(tempo) BPM)", isOn: $quantize)
                        if quantize {
                            Picker("Grid", selection: $grid) {
                                Text("1/4").tag(1.0)
                                Text("1/8").tag(0.5)
                                Text("1/16").tag(0.25)
                            }
                            .pickerStyle(.segmented)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Sensitivity")
                                Spacer()
                                Text(sensitivity < 0.34 ? "Loud notes only" : sensitivity < 0.67 ? "Balanced" : "Catch quiet notes")
                                    .foregroundStyle(.secondary)
                            }
                            .font(.subheadline)
                            Slider(value: $sensitivity, in: 0...1)
                        }
                        Button {
                            convert()
                        } label: {
                            HStack {
                                if working { ProgressView().tint(.white) }
                                Text(working ? "Listening…" : notes.isEmpty ? "Convert to MIDI" : "Convert again")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                        .disabled(working)
                    }
                    .card()

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                            .foregroundStyle(TheoryFinding.Severity.warning.color)
                    }

                    if !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("\(output.count) notes").font(.headline)
                                Spacer()
                                Stepper("Transpose \(transpose > 0 ? "+" : "")\(transpose)", value: $transpose, in: -24...24)
                                    .font(.subheadline)
                                    .fixedSize()
                            }
                            PianoRollView(notes: output)
                                .frame(height: 200)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                            if let k = detectedKey {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Sounds like").font(.caption).foregroundStyle(.secondary)
                                        Text(k.name).font(.headline)
                                    }
                                    Spacer()
                                    if let onUseKey, k != songKey {
                                        Button("Use as song key") { onUseKey(k) }
                                            .buttonStyle(SecondaryButtonStyle())
                                    }
                                }
                            }

                            HStack(spacing: 10) {
                                Button {
                                    preview.toggle(output)
                                } label: {
                                    Label(preview.isPlaying ? "Stop" : "Preview", systemImage: preview.isPlaying ? "stop.fill" : "play.fill")
                                }
                                .buttonStyle(SecondaryButtonStyle(fullWidth: true))

                                if let exportURL {
                                    ShareLink(item: exportURL) {
                                        Label("Export .mid", systemImage: "square.and.arrow.up")
                                    }
                                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                                }
                            }
                        }
                        .card()
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .padding(Theme.screenPadding)
                .animation(Theme.spring, value: notes)
            }
            .background(Theme.background)
            .navigationTitle("Voice → MIDI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        preview.stop()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                if let saved = take.midiNotes, !saved.isEmpty {
                    notes = saved
                    makeExport()
                }
            }
            .onChange(of: transpose) { _, _ in makeExport() }
            .onChange(of: quantize) { _, _ in if !notes.isEmpty { convert() } }
            .onChange(of: grid) { _, _ in if !notes.isEmpty { convert() } }
        }
    }

    private func convert() {
        guard !working else { return }
        working = true
        errorMessage = nil
        preview.stop()
        let url = take.url
        let options = MIDIConversionOptions(quantize: quantize, tempo: tempo, grid: grid, sensitivity: sensitivity)
        Task.detached(priority: .userInitiated) {
            do {
                let result = try PitchToMIDI.convert(url: url, options: options)
                await MainActor.run {
                    notes = result
                    take.midiNotes = result
                    working = false
                    makeExport()
                }
            } catch {
                let message = error.localizedDescription
                await MainActor.run {
                    errorMessage = message
                    working = false
                }
            }
        }
    }

    private func makeExport() {
        exportURL = try? MIDIFile.export(notes: output, tempo: tempo, beatsPerBar: beatsPerBar,
                                        name: "\(take.song?.displayTitle ?? "Cadence") - \(take.displayTitle)")
    }
}

struct PianoRollView: View {
    let notes: [DetectedNote]

    var body: some View {
        Canvas { ctx, size in
            guard let lo = notes.map(\.pitch).min(), let hi = notes.map(\.pitch).max(),
                  let end = notes.map(\.end).max(), end > 0 else { return }
            let low = lo - 2, high = hi + 2
            let rows = CGFloat(high - low + 1)
            let rowH = size.height / rows
            let leftPad: CGFloat = 30
            let width = size.width - leftPad - 6

            // Row shading for black keys and labels for C.
            for p in low...high {
                let y = size.height - CGFloat(p - low + 1) * rowH
                if [1, 3, 6, 8, 10].contains(Note.pc(p)) {
                    ctx.fill(Path(CGRect(x: leftPad, y: y, width: width, height: rowH)), with: .color(Color.primary.opacity(0.035)))
                }
                if Note.pc(p) == 0 || p == lo {
                    ctx.draw(Text(Note.midiName(p)).font(.system(size: 9, weight: .medium)).foregroundColor(.secondary),
                             at: CGPoint(x: leftPad / 2, y: y + rowH / 2))
                }
            }
            for n in notes {
                let x = leftPad + CGFloat(n.start / end) * width
                let w = max(3, CGFloat(n.duration / end) * width - 1)
                let y = size.height - CGFloat(n.pitch - low + 1) * rowH
                let rect = CGRect(x: x, y: y + 1, width: w, height: max(3, rowH - 2))
                let alpha = 0.55 + 0.45 * Double(n.velocity) / 127.0
                ctx.fill(Path(roundedRect: rect, cornerRadius: min(4, rowH / 2)), with: .color(Color.accentColor.opacity(alpha)))
            }
        }
        .padding(.vertical, 6)
    }
}
