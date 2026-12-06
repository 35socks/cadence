import SwiftUI

/// Chord chart drawn for any number of strings. Lowest string on the left.
struct ChordDiagramView: View {
    let voicing: Voicing
    let tuning: Tuning
    var showNoteNames = true
    var frets = 5

    var body: some View {
        let base = voicing.baseFret
        Canvas { ctx, size in
            let n = voicing.frets.count
            guard n > 1 else { return }
            let topMargin: CGFloat = 18
            let bottomMargin: CGFloat = showNoteNames ? 18 : 4
            let leftMargin: CGFloat = 20
            let rightMargin: CGFloat = 8
            let w = size.width - leftMargin - rightMargin
            let h = size.height - topMargin - bottomMargin
            let stringGap = w / CGFloat(n - 1)
            let fretGap = h / CGFloat(frets)
            let line = GraphicsContext.Shading.color(Color.primary.opacity(0.35))
            let strong = GraphicsContext.Shading.color(Color.primary.opacity(0.85))
            let dotColor = GraphicsContext.Shading.color(Color.accentColor)

            // Nut or top line.
            var nut = Path()
            nut.move(to: CGPoint(x: leftMargin, y: topMargin))
            nut.addLine(to: CGPoint(x: leftMargin + w, y: topMargin))
            ctx.stroke(nut, with: base == 1 ? strong : line, lineWidth: base == 1 ? 3 : 1)

            // Frets.
            for f in 1...frets {
                var p = Path()
                let y = topMargin + CGFloat(f) * fretGap
                p.move(to: CGPoint(x: leftMargin, y: y))
                p.addLine(to: CGPoint(x: leftMargin + w, y: y))
                ctx.stroke(p, with: line, lineWidth: 1)
            }
            // Strings.
            for s in 0..<n {
                var p = Path()
                let x = leftMargin + CGFloat(s) * stringGap
                p.move(to: CGPoint(x: x, y: topMargin))
                p.addLine(to: CGPoint(x: x, y: topMargin + h))
                ctx.stroke(p, with: line, lineWidth: 1)
            }
            // Base fret label.
            if base > 1 {
                ctx.draw(Text("\(base)").font(.system(size: 11, weight: .medium)).foregroundColor(.secondary),
                         at: CGPoint(x: leftMargin / 2 - 2, y: topMargin + fretGap / 2))
            }

            let dotSize = min(stringGap, fretGap) * 0.62

            // Barre.
            if let barre = voicing.barreFret,
               let first = voicing.frets.firstIndex(of: barre),
               let last = voicing.frets.lastIndex(of: barre), last > first {
                let y = topMargin + (CGFloat(barre - base) + 0.5) * fretGap
                let x1 = leftMargin + CGFloat(first) * stringGap
                let x2 = leftMargin + CGFloat(last) * stringGap
                let rect = CGRect(x: x1 - dotSize / 2, y: y - dotSize / 2, width: x2 - x1 + dotSize, height: dotSize)
                ctx.fill(Path(roundedRect: rect, cornerRadius: dotSize / 2), with: dotColor)
            }

            for (s, fret) in voicing.frets.enumerated() {
                let x = leftMargin + CGFloat(s) * stringGap
                if fret < 0 {
                    ctx.draw(Text("×").font(.system(size: 12, weight: .medium)).foregroundColor(.secondary), at: CGPoint(x: x, y: topMargin - 9))
                } else if fret == 0 {
                    let r = CGRect(x: x - 4, y: topMargin - 13, width: 8, height: 8)
                    ctx.stroke(Path(ellipseIn: r), with: strong, lineWidth: 1.2)
                } else {
                    let row = fret - base
                    guard row >= 0 && row < frets else { continue }
                    let y = topMargin + (CGFloat(row) + 0.5) * fretGap
                    let r = CGRect(x: x - dotSize / 2, y: y - dotSize / 2, width: dotSize, height: dotSize)
                    ctx.fill(Path(ellipseIn: r), with: dotColor)
                }
                if showNoteNames && fret >= 0 && s < tuning.strings.count {
                    let name = Note.name(tuning.strings[s] + fret)
                    ctx.draw(Text(name).font(.system(size: 9, weight: .medium)).foregroundColor(.secondary),
                             at: CGPoint(x: x, y: topMargin + h + 10))
                }
            }
        }
        .accessibilityLabel("Chord shape \(voicing.display)")
    }
}

/// Compact card with a diagram and its name.
struct ChordShapeCard: View {
    let title: String
    let voicing: Voicing
    let tuning: Tuning
    var tags: [String] = []
    var selected = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
            }
            ChordDiagramView(voicing: voicing, tuning: tuning)
                .frame(height: 120)
            Text(voicing.display)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let tag = tags.first {
                Text(tag)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.06), in: Capsule())
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(selected ? Color.accentColor : Theme.hairline, lineWidth: selected ? 1.5 : 0.5)
        )
    }
}
