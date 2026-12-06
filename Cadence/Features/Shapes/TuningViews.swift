import SwiftUI

struct TuningPickerView: View {
    @Binding var selection: Tuning
    @Environment(\.dismiss) private var dismiss
    @State private var store = TuningStore.shared
    @State private var editing: Tuning?

    private struct TuningGroup: Identifiable {
        let id: String
        let tunings: [Tuning]
    }

    private var grouped: [TuningGroup] {
        let order = ["Guitar", "7-String", "Bass", "Ukulele"]
        return order.compactMap { inst -> TuningGroup? in
            let list = Tuning.presets.filter { $0.instrument == inst }
            return list.isEmpty ? nil : TuningGroup(id: inst, tunings: list)
        }
    }

    var body: some View {
        List {
            if !store.custom.isEmpty {
                Section("Your tunings") {
                    ForEach(store.custom) { t in row(t) }
                        .onDelete { idx in idx.map { store.custom[$0] }.forEach(store.delete) }
                }
            }
            ForEach(grouped) { group in
                Section(group.id) {
                    ForEach(group.tunings) { t in row(t) }
                }
            }
            Section {
                Button {
                    editing = Tuning(id: UUID().uuidString, name: "My Tuning", strings: selection.strings, instrument: selection.instrument, isCustom: true)
                } label: {
                    Label("Create custom tuning", systemImage: "plus")
                }
            }
        }
        .navigationTitle("Tuning")
        .sheet(item: $editing) { t in
            TuningEditorView(tuning: t) { saved in
                store.upsert(saved)
                selection = saved
            }
        }
    }

    private func row(_ t: Tuning) -> some View {
        Button {
            selection = t
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(t.name).foregroundStyle(.primary)
                    Text(t.noteNames).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if t.strings == selection.strings && t.name == selection.name {
                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                }
            }
        }
        .swipeActions(edge: .leading) {
            if t.isCustom {
                Button("Edit") { editing = t }.tint(.gray)
            }
        }
    }
}

struct TuningEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State var tuning: Tuning
    let onSave: (Tuning) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $tuning.name)
                    Stepper("Strings: \(tuning.strings.count)", onIncrement: {
                        guard tuning.strings.count < 8 else { return }
                        tuning.strings.insert((tuning.strings.first ?? 40) - 5, at: 0)
                    }, onDecrement: {
                        guard tuning.strings.count > 3 else { return }
                        tuning.strings.removeFirst()
                    })
                }
                Section {
                    ForEach(Array(tuning.strings.indices.reversed()), id: \.self) { i in
                        let midi = tuning.strings[i]
                        Stepper {
                            HStack {
                                Text("String \(tuning.strings.count - i)").foregroundStyle(.secondary)
                                Spacer()
                                Text(Note.midiName(midi)).font(.body.weight(.semibold))
                            }
                        } onIncrement: {
                            if tuning.strings[i] < 84 { tuning.strings[i] += 1 }
                        } onDecrement: {
                            if tuning.strings[i] > 16 { tuning.strings[i] -= 1 }
                        }
                    }
                } header: {
                    Text("Highest string at the top")
                } footer: {
                    Text(tuning.noteNames)
                }
            }
            .navigationTitle("Custom Tuning")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var t = tuning
                        t.isCustom = true
                        onSave(t)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
