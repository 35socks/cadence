import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(AppRouter.self) private var router
    @Query(sort: \Song.updatedAt, order: .reverse) private var songs: [Song]
    @State private var service = DailyPromptService.shared
    @State private var prompt: SongPrompt = PromptLibrary.prompt(for: Date())
    @State private var showHint = false
    @State private var draftBox: DraftBox?
    @State private var spark: SongSpark = SongSpark.random()

    private var isToday: Bool { prompt.id == service.today.id }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header.blurFadeIn()
                    promptCard.blurFadeIn(delay: 0.05)
                    streakCard.blurFadeIn(delay: 0.1)
                    if !songs.isEmpty { continueSection.blurFadeIn(delay: 0.15) }
                    sparkCard.blurFadeIn(delay: 0.2)
                    browseSection.blurFadeIn(delay: 0.25)
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.bottom, 32)
            }
            .background(Theme.background)
            .topEdgeFade()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $draftBox) { box in
                NewSongSheet(draft: box.draft) { song in
                    router.open(song)
                }
            }
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date(), format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Text(greeting)
                .font(.largeTitle.weight(.bold))
        }
        .padding(.top, 12)
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<12: return "Morning. Write something."
        case 12..<17: return "Afternoon session."
        case 17..<22: return "Evening. Pick it up."
        default: return "Late night ideas."
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Pill(text: prompt.category.displayName, symbol: prompt.category.symbol)
                Spacer()
                Text(isToday ? "Today's prompt" : "Shuffled")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Text(prompt.text)
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
                .id(prompt.id)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))

            Button {
                withAnimation(Theme.spring) { showHint.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "questionmark.circle")
                    Text(showHint ? "Hide the approach" : "Not sure how to start?")
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(showHint ? 180 : 0))
                }
                .font(.subheadline.weight(.medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.accentColor)

            if showHint {
                Text(prompt.hint)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: Theme.innerRadius + 4, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .top)).combined(with: .scale(scale: 0.98, anchor: .top)))
            }

            HStack(spacing: 10) {
                Button {
                    var d = SongDraft()
                    d.promptText = prompt.text
                    draftBox = DraftBox(draft: d)
                    if isToday { service.markCompleted() }
                } label: {
                    Label("Start a song", systemImage: "square.and.pencil")
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: true))

                CircleIconButton(symbol: "shuffle", size: 50) {
                    withAnimation(Theme.spring) {
                        prompt = PromptLibrary.random(excluding: prompt.id)
                        showHint = false
                    }
                }
                .accessibilityLabel("Another prompt")

                if !isToday {
                    CircleIconButton(symbol: "arrow.uturn.backward", size: 50) {
                        withAnimation(Theme.spring) { prompt = service.today; showHint = false }
                    }
                    .accessibilityLabel("Back to today's prompt")
                }
            }
        }
        .card(padding: 20)
        .sensoryFeedback(.selection, trigger: prompt.id)
    }

    private var streakCard: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(service.streak)")
                    .font(.system(size: 34, weight: .bold))
                    .contentTransition(.numericText())
                Text("day streak")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 8) {
                ForEach(service.lastWeek, id: \.date) { day in
                    VStack(spacing: 6) {
                        Circle()
                            .fill(day.done ? Color.accentColor : Color.primary.opacity(0.1))
                            .frame(width: 14, height: 14)
                        Text(day.date, format: .dateTime.weekday(.narrow))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !service.isCompleted() {
                Button {
                    withAnimation(Theme.spring) { service.markCompleted() }
                } label: {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 36, height: 36)
                        .background(Color.primary.opacity(0.07), in: Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("I wrote something today")
            }
        }
        .card()
    }

    private var continueSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Pick up where you left off")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(songs.prefix(8)) { song in
                        Button { router.open(song) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Circle().fill(song.tint.color).frame(width: 10, height: 10)
                                Text(song.displayTitle).font(.headline).foregroundStyle(.primary).lineLimit(2)
                                Spacer(minLength: 0)
                                Text(song.status.displayName).font(.caption).foregroundStyle(.secondary)
                                Text(song.updatedAt, format: .relative(presentation: .named))
                                    .font(.caption2).foregroundStyle(.tertiary)
                            }
                            .frame(width: 150, height: 130, alignment: .topLeading)
                            .padding(14)
                            .background(
                                LinearGradient(colors: [song.tint.color.opacity(0.22), Theme.surface], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                            )
                            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.5))
                        }
                        .buttonStyle(PressableStyle())
                        .scrollTransition(axis: .horizontal) { content, phase in
                            content.opacity(phase.isIdentity ? 1 : 0.5).blur(radius: phase.isIdentity ? 0 : 3)
                        }
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
            }
            .padding(.horizontal, -Theme.screenPadding)
            .scrollClipDisabled()
        }
    }

    private var sparkCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeader(title: "Spark", subtitle: "A complete starting point, ready to go.")
                CircleIconButton(symbol: "arrow.clockwise") {
                    withAnimation(Theme.spring) { spark = SongSpark.random() }
                }
                .accessibilityLabel("New spark")
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("“\(spark.titleIdea)”").font(.title3.weight(.semibold))
                FlowRow(items: [
                    spark.key.name, "\(spark.tempo) BPM", spark.genre.displayName, spark.tuning.name
                ])
                Text(spark.progression.map { $0.name(flats: spark.key.prefersFlats) }.joined(separator: "  →  "))
                    .font(.body.weight(.medium))
                Text(spark.progression.map { spark.key.numeral(for: $0) }.joined(separator: "  "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label(spark.constraint, systemImage: "square.dashed")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .id(spark)
            .transition(.opacity.combined(with: .scale(scale: 0.98)))

            Button {
                var d = SongDraft()
                d.title = spark.titleIdea
                d.genre = spark.genre
                d.keyTonic = spark.key.tonic
                d.keyMode = spark.key.mode
                d.tempo = spark.tempo
                d.tuning = spark.tuning
                d.promptText = spark.constraint
                d.progression = spark.progression
                draftBox = DraftBox(draft: d)
            } label: {
                Label("Use this spark", systemImage: "bolt")
            }
            .buttonStyle(SecondaryButtonStyle(fullWidth: true))
        }
        .card(padding: 20)
    }

    private var browseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Browse prompts", subtitle: "\(PromptLibrary.all.count) ideas across \(PromptCategory.allCases.count) categories")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(PromptCategory.allCases) { cat in
                    NavigationLink {
                        PromptBrowserView(category: cat) { p in
                            var d = SongDraft()
                            d.promptText = p.text
                            draftBox = DraftBox(draft: d)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: cat.symbol)
                                .font(.body)
                                .frame(width: 22)
                                .foregroundStyle(.secondary)
                            Text(cat.displayName)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .frame(minHeight: 52)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }
}

private struct DraftBox: Identifiable {
    let id = UUID()
    let draft: SongDraft
}

/// Wrapping row of pills.
struct FlowRow: View {
    let items: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { ForEach(items, id: \.self) { Pill(text: $0) } }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) { ForEach(items.prefix(2), id: \.self) { Pill(text: $0) } }
                HStack(spacing: 6) { ForEach(items.dropFirst(2), id: \.self) { Pill(text: $0) } }
            }
        }
    }
}

struct PromptBrowserView: View {
    let category: PromptCategory
    let onUse: (SongPrompt) -> Void
    @State private var expanded: Int?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(PromptLibrary.all.filter { $0.category == category }) { p in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(p.text).font(.headline)
                        if expanded == p.id {
                            Text(p.hint).font(.subheadline).foregroundStyle(.secondary)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            Button("Start a song from this") { onUse(p) }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                    .card()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(Theme.spring) { expanded = expanded == p.id ? nil : p.id }
                    }
                    .scrollBlurFade()
                }
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.bottom, 32)
        }
        .background(Theme.background)
        .navigationTitle(category.displayName)
    }
}
