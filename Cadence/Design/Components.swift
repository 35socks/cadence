import SwiftUI

// MARK: - Surfaces

struct CardModifier: ViewModifier {
    var padding: CGFloat = Theme.cardPadding
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 0.5)
            )
    }
}

extension View {
    func card(padding: CGFloat = Theme.cardPadding) -> some View { modifier(CardModifier(padding: padding)) }

    /// Content softly blurs and fades as it scrolls in and out of view.
    func scrollBlurFade() -> some View {
        scrollTransition(.interactive, axis: .vertical) { content, phase in
            content
                .opacity(phase.isIdentity ? 1 : 0.35)
                .blur(radius: phase.isIdentity ? 0 : 5)
                .scaleEffect(phase.isIdentity ? 1 : 0.97, anchor: phase.value < 0 ? .bottom : .top)
        }
    }

    /// One-time entrance: blur + fade + slight rise.
    func blurFadeIn(delay: Double = 0) -> some View { modifier(BlurFadeIn(delay: delay)) }

    /// A soft material band that dissolves content under the status bar / top edge.
    func topEdgeFade(height: CGFloat = 44) -> some View {
        overlay(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask(LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom))
                .frame(height: height)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }
}

struct BlurFadeIn: ViewModifier {
    let delay: Double
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown ? 0 : 8)
            .offset(y: shown ? 0 : 10)
            .onAppear {
                withAnimation(Theme.spring.delay(delay)) { shown = true }
            }
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var fullWidth = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .frame(minHeight: 50)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(Color.accentColor, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Theme.quick, value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var fullWidth = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(Color.primary.opacity(0.07), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Theme.quick, value: configuration.isPressed)
    }
}

/// Subtle press feedback for tappable cards.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(Theme.quick, value: configuration.isPressed)
    }
}

struct CircleIconButton: View {
    let symbol: String
    var size: CGFloat = 40
    var filled = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(filled ? Color.white : Color.primary)
                .frame(width: size, height: size)
                .background(filled ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.primary.opacity(0.07)), in: Circle())
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - Small pieces

struct Pill: View {
    let text: String
    var symbol: String? = nil
    var tint: Color? = nil
    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.caption2.weight(.semibold)) }
            Text(text).font(.caption.weight(.medium))
        }
        .foregroundStyle(tint ?? .secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background((tint ?? .primary).opacity(0.1), in: Capsule())
    }
}

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.weight(.semibold))
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
            }
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.medium))
            }
        }
    }
}

struct ChipRow<T: Hashable>: View {
    let items: [T]
    @Binding var selection: T
    let label: (T) -> String
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { item in
                    let selected = item == selection
                    Button {
                        withAnimation(Theme.quick) { selection = item }
                    } label: {
                        Text(label(item))
                            .font(.subheadline.weight(selected ? .semibold : .regular))
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 36)
                            .background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.primary.opacity(0.07)), in: Capsule())
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, Theme.screenPadding)
        }
        .scrollClipDisabled()
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 4)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

struct StatTile: View {
    let value: String
    let label: String
    var symbol: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let symbol {
                Image(systemName: symbol).font(.subheadline).foregroundStyle(.secondary)
            }
            Text(value).font(.title2.weight(.semibold)).contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: Theme.innerRadius + 4, style: .continuous))
    }
}

struct ScoreRing: View {
    let score: Int
    var size: CGFloat = 64
    var color: Color {
        switch score {
        case 80...: return TheoryFinding.Severity.praise.color
        case 55..<80: return TheoryFinding.Severity.warning.color
        default: return TheoryFinding.Severity.error.color
        }
    }
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: 6)
            Circle()
                .trim(from: 0, to: CGFloat(score) / 100)
                .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(score)")
                .font(.system(size: size * 0.3, weight: .semibold))
                .contentTransition(.numericText())
        }
        .frame(width: size, height: size)
        .animation(Theme.spring, value: score)
    }
}

// MARK: - Waveform

struct WaveformView: View {
    let levels: [Float]
    var progress: Double = 0
    var activeColor: Color = .accentColor
    var inactiveColor: Color = Color.primary.opacity(0.18)
    var barSpacing: CGFloat = 2

    var body: some View {
        Canvas { ctx, size in
            guard !levels.isEmpty else { return }
            let count = levels.count
            let barWidth = max(1.5, (size.width - CGFloat(count - 1) * barSpacing) / CGFloat(count))
            for (i, level) in levels.enumerated() {
                let h = max(3, CGFloat(level) * size.height)
                let x = CGFloat(i) * (barWidth + barSpacing)
                let rect = CGRect(x: x, y: (size.height - h) / 2, width: barWidth, height: h)
                let played = Double(i) / Double(count) < progress
                ctx.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2), with: .color(played ? activeColor : inactiveColor))
            }
        }
    }
}

/// Live, scrolling meter while recording.
struct LiveWaveform: View {
    let levels: [Float]
    var bars = 48
    var body: some View {
        let recent = Array(levels.suffix(bars))
        let padded = Array(repeating: Float(0), count: max(0, bars - recent.count)) + recent
        WaveformView(levels: padded, progress: 1, activeColor: .accentColor)
            .animation(.linear(duration: 0.05), value: levels.count)
    }
}

extension TimeInterval {
    var clock: String {
        let total = Int(self.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
