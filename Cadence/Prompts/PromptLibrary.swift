import Foundation

enum PromptCategory: String, CaseIterable, Identifiable, Codable {
    case story, lyric, title, constraint, music, tuning, rhythm, emotion, object, perspective

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .story: return "Story"
        case .lyric: return "Lyric"
        case .title: return "Title"
        case .constraint: return "Constraint"
        case .music: return "Harmony"
        case .tuning: return "Tuning"
        case .rhythm: return "Rhythm"
        case .emotion: return "Feeling"
        case .object: return "Object"
        case .perspective: return "Point of View"
        }
    }

    var symbol: String {
        switch self {
        case .story: return "book"
        case .lyric: return "text.quote"
        case .title: return "textformat"
        case .constraint: return "square.dashed"
        case .music: return "pianokeys"
        case .tuning: return "tuningfork"
        case .rhythm: return "metronome"
        case .emotion: return "heart"
        case .object: return "cube"
        case .perspective: return "eye"
        }
    }
}

struct SongPrompt: Identifiable, Hashable {
    let id: Int
    let category: PromptCategory
    let text: String
    /// "How to approach it" for anyone who doesn't quite get the prompt.
    let hint: String
}

enum PromptLibrary {
    private static let raw: [(PromptCategory, String, String)] = [
        // Story
        (.story, "Write about the last time you saw someone, without knowing it was the last time.",
         "Start with a tiny detail from that day (what they were wearing, the weather). Verse 1 is the ordinary moment, the chorus is the realisation, verse 2 is now."),
        (.story, "A song about a town you left, told by the town.",
         "Personify the place: it misses you, it's changed, it gossips. Give it a voice that's a little bitter and a little proud."),
        (.story, "Two people stuck in a lift for an hour.",
         "Tell it in real time. Each verse is twenty minutes. Let something unspoken come out by the bridge."),
        (.story, "The night shift.",
         "Pick a job that runs while everyone sleeps — nurse, baker, security guard. Write what they see that nobody else does."),
        (.story, "Write the song that plays at the end of the film of your life — but it's only halfway through.",
         "It's not a finale, it's an interval. Hopeful but unresolved. End the chorus on a question or a chord that isn't the tonic."),
        (.story, "Someone finds a box of letters in a charity shop.",
         "Who wrote them? Who were they for? Each verse can quote a 'letter' line. The chorus is the finder's reaction."),
        (.story, "A road trip where nobody says what they're really thinking.",
         "Write the small talk in the verses, the inner monologue in the chorus. Contrast is the whole trick."),
        (.story, "The first night in a new flat.",
         "Empty rooms, echoes, unfamiliar sounds. Is it freedom or loneliness? Let the song change its mind halfway."),
        (.story, "A wedding from the point of view of the ex who wasn't invited.",
         "Keep it dignified, not petty. The sting is in what they don't say."),
        (.story, "Write about a lie that got out of hand.",
         "Verse 1: the small lie. Verse 2: it grows. Bridge: the moment it almost comes out. Make the chorus the lie itself, repeated."),
        (.story, "The last day of summer when you were twelve.",
         "Sensory overload: smells, sounds, the temperature of the evening. Nostalgia lands harder when it's specific."),
        (.story, "Someone who keeps the same voicemail just to hear a voice.",
         "Don't explain why. Let the listener work it out from the details."),
        (.story, "A busker who's been playing the same corner for twenty years.",
         "What songs do they play? Who stops? Who used to stop and doesn't any more?"),
        (.story, "Running into an old friend and pretending you're doing better than you are.",
         "The verses are the conversation. The chorus is the truth you swallow."),

        // Lyric
        (.lyric, "Start your song with the line: \"I kept the porch light on.\"",
         "Ask why. Who's coming home? Did they? The first line is a promise — the rest of the song pays it off."),
        (.lyric, "Use the line \"we were never good at goodbyes\" somewhere — but not in the chorus.",
         "Burying a strong line in a verse makes the listener lean in. Build the chorus around what that line implies."),
        (.lyric, "Write a chorus that is only four words, repeated.",
         "Pick four words with strong vowels you can hold. The verses do the storytelling; the chorus just has to hit."),
        (.lyric, "Finish this line: \"If the rain could talk, it'd say…\"",
         "Brainstorm ten endings before choosing one. The weirdest one is usually the song."),
        (.lyric, "Write a verse where every line starts with \"Maybe\".",
         "Anaphora (repeating an opening word) builds tension. Break the pattern on the last line for impact."),
        (.lyric, "Write a song that uses the word \"gravity\" without talking about space.",
         "Gravity as a person, a habit, a home town, a bad decision. Metaphor is just a word wearing someone else's coat."),
        (.lyric, "Write a lyric made entirely of instructions.",
         "\"Take the second left. Don't call her. Water the plants.\" Instructions reveal a whole relationship."),
        (.lyric, "Write a chorus that answers a question asked in verse one.",
         "Plant the question early, make them wait, then pay it off. That's structure doing emotional work."),
        (.lyric, "Use three colours in your lyric, each meaning something different.",
         "Blue isn't just sad. Give each colour a job: a memory, a person, a warning."),
        (.lyric, "Rhyme \"orange\" with something. Anything. Make it work.",
         "Slant rhyme is your friend: 'door hinge', 'four inch', 'porridge'. Commit and make it charming."),
        (.lyric, "Write a lyric that only uses one-syllable words.",
         "It forces clarity. Some of the best choruses ever written are entirely monosyllabic."),
        (.lyric, "Open with dialogue — someone else's words, in quotes.",
         "Starting mid-conversation drops the listener straight into a scene."),
        (.lyric, "Write a verse that's a list of things in someone's pockets.",
         "Objects tell stories. A ticket stub, a hair tie, a key to a house they don't live in any more."),
        (.lyric, "Write a love song without using the word \"love\".",
         "Show it in actions: making the tea the way they like it, saving them the last bite."),
        (.lyric, "End every line of your verse with a place name.",
         "Real or imaginary. Places carry atmosphere and rhyme in surprising ways."),

        // Title
        (.title, "Title: \"Borrowed Weather\".",
         "Whose weather? Living in someone else's mood, another city's climate, a forecast that isn't yours. Pick one meaning and go."),
        (.title, "Title: \"Paper Teeth\".",
         "Something that looks dangerous but isn't — or someone who acts tough. Write the chorus around the title first."),
        (.title, "Title: \"The Long Way Home\".",
         "Literal or figurative? Choosing the scenic route to avoid an argument, or a year of detours. Choose the less obvious meaning."),
        (.title, "Title: \"Static\".",
         "Radio noise, a stuck relationship, electricity between two people. Let the music feel restless too."),
        (.title, "Title: \"Kitchen Light\".",
         "The only light on in the house at 2am. Who's awake? Why?"),
        (.title, "Title: \"Second Best\".",
         "Being someone's backup plan — or being grateful to be the backup. Flip the expected emotion."),
        (.title, "Title: \"Salt\".",
         "Tears, the sea, wounds, preserving something. One-word titles let you layer meanings."),
        (.title, "Title: \"Ghost Town Saturday\".",
         "The emptiness after everyone's left. Could be a party, a relationship, a high street."),
        (.title, "Title: \"Nobody Dances Here\".",
         "Write it as an upbeat song with a sad lyric, or the other way round."),
        (.title, "Title: \"Hold Music\".",
         "Waiting on hold, waiting for someone to decide. Bonus points if the melody sounds like actual hold music."),
        (.title, "Title: \"Glass Half Gone\".",
         "Twist a cliché. Clever titles make people want to hear the song."),
        (.title, "Title: \"Lighthouse Keeper\".",
         "Someone who guides others but is always alone. Or a person who's always there for you."),
        (.title, "Title: \"Fast Car, Slow Town\".",
         "Ambition versus where you came from. A contrast title practically writes the verses and chorus for you."),
        (.title, "Title: \"Postcard from Nowhere\".",
         "Write the lyric as the postcard text. Short lines, fragments, 'wish you were here'."),

        // Constraint
        (.constraint, "Write a full song in under 20 minutes. No editing.",
         "Set a timer. First thought, best thought. You're training speed, not perfection — you can fix it tomorrow."),
        (.constraint, "Write a song with no chorus.",
         "Use a refrain instead — a repeating line at the end of each verse. Think of folk ballads and Dylan."),
        (.constraint, "Use only two chords for the whole song.",
         "Melody and rhythm have to carry everything. Try I and IV, or i and ♭VII for a modal feel."),
        (.constraint, "Write a song that's exactly 90 seconds long.",
         "Verse, chorus, verse, chorus, done. No intro. Short songs force you to cut every weak line."),
        (.constraint, "Write the chorus first, then the verses.",
         "Most hits start with the hook. Find the one line that sums the song up, then write verses that earn it."),
        (.constraint, "The melody can only use five notes.",
         "Use a pentatonic scale. It's impossible to hit a wrong note, so focus on rhythm and phrasing."),
        (.constraint, "Write a song you'd be embarrassed to show anyone.",
         "Remove the pressure of being good. Often the 'embarrassing' song is the honest one."),
        (.constraint, "No rhymes allowed.",
         "Use rhythm, repetition and internal sound (assonance) to make lines feel connected instead."),
        (.constraint, "Every line must be under six words.",
         "Short lines give a breathless, urgent feeling. Great for anxious or excited songs."),
        (.constraint, "The bridge must be in a different key.",
         "Try moving to the relative minor/major or up a whole step, then find your way back. Plan the pivot chord."),
        (.constraint, "Write a song with no guitar or piano — voice and percussion only.",
         "Clap, stomp, tap a table. Without harmony, the melody has to imply the chords."),
        (.constraint, "Write a song in one take — melody and words improvised into the recorder.",
         "Hit record and don't stop for three minutes. Then listen back and steal the best 20 seconds."),
        (.constraint, "Rewrite yesterday's idea in a completely different genre.",
         "A ballad as punk, a pop song as a folk tune. The bones of a good song survive any style."),
        (.constraint, "Write a song where the verse and chorus use the same chords — only the melody changes.",
         "Lift the chorus melody higher, or change its rhythm from busy to long notes. Contrast without new chords."),

        // Harmony / music
        (.music, "Build a song around the chord progression I – V – vi – IV, but start on the vi.",
         "vi – IV – I – V is the 'sad' rotation of the most famous progression. Same chords, totally different mood."),
        (.music, "Use a borrowed ♭VI chord at the emotional peak.",
         "In C major, that's A♭. It's the cinematic 'lift' chord — save it for the moment that matters."),
        (.music, "Write a song in a minor key with a major-key chorus.",
         "Switch to the relative major (A minor → C major) for the chorus. Darkness to light, no new notes needed."),
        (.music, "Start your verse on the IV chord instead of I.",
         "Starting away from home creates instant forward motion. The listener waits for the tonic."),
        (.music, "Use a key change for the final chorus — up a whole step.",
         "The 'truck driver's gear change'. Cheesy if done badly, euphoric if earned. Use the V of the new key to get there."),
        (.music, "Write over a pedal note: keep one bass note while the chords change above it.",
         "Hold a low D while playing D, C/D, G/D, A/D. Tension and drone at the same time."),
        (.music, "Write a progression using only sus2 and sus4 chords.",
         "Suspended chords never quite settle, which gives you an airy, open, floating feel."),
        (.music, "Use a secondary dominant: V/V.",
         "In C, play D major (or D7) before G. It's the chord that makes everything sound like it's going somewhere."),
        (.music, "Write in Mixolydian mode: a major key with a flat 7.",
         "In G, use F major instead of F♯ diminished. Instant rock, Celtic and classic-soul vibe."),
        (.music, "Write in Dorian mode: minor with a bright 6th.",
         "In D Dorian, use G major instead of G minor. Think 'Scarborough Fair' or Santana."),
        (.music, "Make the melody move against the chords: when the chords go up, the melody goes down.",
         "Contrary motion is the oldest trick in the book for making parts sound independent."),
        (.music, "Write a chorus that never lands on the I chord.",
         "End on IV or V and loop it. The constant unresolved tension keeps people listening."),
        (.music, "Use a chromatic descending bass line.",
         "Am – Am/G♯ – Am/G – Am/F♯ – F. It's the 'Stairway' and 'Michelle' move. Melancholy built in."),
        (.music, "Write a song around a single riff that never changes.",
         "Let the vocals, dynamics and arrangement build around a hypnotic loop."),

        // Tuning
        (.tuning, "Write in DADGAD.",
         "Strum the open strings — it's already a Dsus4. Move simple one- and two-finger shapes around and let the drones ring."),
        (.tuning, "Write in Open G and use only one finger.",
         "Barre straight across at frets 0, 5 and 7 for I, IV and V. Slide between them. Keith Richards built a career on this."),
        (.tuning, "Detune your low string to D and write a riff that lives on it.",
         "Drop D gives you one-finger power chords and a huge low end. Great for heavy or droney songs."),
        (.tuning, "Invent your own tuning, then write a song before you 'learn' it.",
         "Not knowing the shapes forces you to use your ears. Check the Shapes tab to see what chords are hiding in it."),
        (.tuning, "Write in Open D minor and keep the top string ringing throughout.",
         "D A D F A D. The open strings are already a sad chord — every shape you add rings against them."),
        (.tuning, "Use C6 tuning (C A C G C E) and write something gentle.",
         "Open strings give a lush major 6th chord. Folk players and lap steel players love it."),
        (.tuning, "Write a song in a tuning you've never used, from the Shapes tab.",
         "Open the tuning list, pick one at random, and explore 'Hidden shapes' for something you'd never find in standard."),
        (.tuning, "Capo high (7th fret or above) and write something bright.",
         "High capos sound like a mandolin or a twelve-string. Perfect for a light, sparkling song."),
        (.tuning, "Write a song in Nashville tuning or with a partial capo.",
         "Changing which strings ring open completely changes familiar shapes. Instant new sounds."),
        (.tuning, "Tune everything down a whole step and write a slow, heavy ballad.",
         "Lower tension, darker tone, easier bends. Your voice may sit differently too — explore lower melodies."),

        // Rhythm
        (.rhythm, "Write a song in 3/4 time.",
         "Waltz feel: strong-weak-weak. It makes everything sound romantic or a little off-kilter."),
        (.rhythm, "Write a song in 6/8 with a strong backbeat.",
         "Think rolling, swaying grooves. Count ONE-two-three-FOUR-five-six."),
        (.rhythm, "Write a song at exactly 70 BPM.",
         "Slow tempos give lyrics space. Every word gets weight — make them count."),
        (.rhythm, "Write a song at 160 BPM or faster.",
         "Energy first. Short lines, punchy words, shout-along chorus."),
        (.rhythm, "Make the chorus melody start on the 'and' of beat one.",
         "Syncopated entries feel modern and urgent. Clap the rhythm before you sing it."),
        (.rhythm, "Write a song where the verse is half-time and the chorus is full-time.",
         "Same tempo, different feel. The chorus will feel like it suddenly lifts off."),
        (.rhythm, "Use a bar of 2/4 somewhere unexpected.",
         "Dropping two beats creates a stumble that grabs attention. Great right before a chorus."),
        (.rhythm, "Write a song whose groove comes from a voice memo of you tapping on a table.",
         "Record the rhythm first, then build chords and melody on top. Rhythm is a great starting point."),
        (.rhythm, "Write a verse where the words are rapid-fire and a chorus with long held notes.",
         "Rhythmic contrast is one of the fastest ways to make a chorus feel like a chorus."),
        (.rhythm, "Write a song with a shuffle feel.",
         "Swing the eighth notes: long-short, long-short. Blues, country and old-school pop all live here."),

        // Emotion
        (.emotion, "Write about relief.",
         "Not happiness — relief. The exhale after holding your breath. Let the music release tension too."),
        (.emotion, "Write about being jealous of a stranger.",
         "Someone on a train, someone online. Jealousy is uncomfortable — that's what makes it interesting."),
        (.emotion, "Write about the feeling of Sunday evening.",
         "That low-key dread mixed with comfort. Specific and universal at the same time."),
        (.emotion, "Write a happy song that's secretly sad.",
         "Major key, upbeat tempo, devastating lyric. A classic pop move."),
        (.emotion, "Write about pride — in yourself, for once.",
         "No irony, no self-deprecation. Uncomfortable at first, which is why it's worth trying."),
        (.emotion, "Write about forgiving someone who never apologised.",
         "Forgiveness for your own sake. Complicated, quiet, powerful."),
        (.emotion, "Write about boredom and make it interesting.",
         "Repetition in the music can mirror the feeling. Then break it at the perfect moment."),
        (.emotion, "Write about the calm right before something big.",
         "Exams, a wedding, a storm, a first gig. Keep the arrangement sparse and expectant."),
        (.emotion, "Write about missing something you never actually had.",
         "A life you didn't live, a city you never moved to. The Portuguese call it saudade."),
        (.emotion, "Write about laughing at the worst possible moment.",
         "Funerals, arguments, exams. Joy and grief in the same breath make for honest songs."),
        (.emotion, "Write about feeling homesick while at home.",
         "Change, growing up, people moving on. The place is the same but it isn't."),
        (.emotion, "Write about anger, but keep the music soft.",
         "Quiet rage is often scarier than shouting. Let the lyric carry the heat."),

        // Object
        (.object, "Write about a jacket that used to belong to someone else.",
         "Objects hold people. What's in the pockets? Does it still smell like them?"),
        (.object, "Write about a broken clock.",
         "Right twice a day. Stuck at a moment. Time not moving after something happened."),
        (.object, "Write about a key you've kept for a door you can't open any more.",
         "Why keep it? What's behind that door now? Let the key stand for a whole chapter of life."),
        (.object, "Write about your first instrument.",
         "Where did it come from? What happened to it? Songwriting about songwriting, done honestly."),
        (.object, "Write about a photograph where someone is looking away from the camera.",
         "What were they looking at? Build the song around that unseen thing."),
        (.object, "Write about a car that won't start.",
         "Stuck, broken down, needing a push. A great metaphor that's also a fun literal story."),
        (.object, "Write about a mug with a chip in it that you refuse to throw away.",
         "Small objects, big feelings. Specificity makes it universal."),
        (.object, "Write about a mixtape or playlist someone made you.",
         "Name the tracks (real or made up). Each song can be a memory in a verse."),
        (.object, "Write about a candle burning down.",
         "Time running out, a vigil, a romantic night, a power cut. Choose one and commit."),
        (.object, "Write about an umbrella left on a train.",
         "Who left it? Will they miss it? Tiny losses can stand in for big ones."),

        // Perspective
        (.perspective, "Write from the point of view of a houseplant.",
         "It watches everything in the room. It knows things. Comedy or tragedy — your choice."),
        (.perspective, "Write a song addressed to your future self.",
         "What do you hope they've done? What do you hope they've forgiven you for?"),
        (.perspective, "Write a song to your younger self, but they get the last word.",
         "Let the final verse be their reply. It might be wiser than you expect."),
        (.perspective, "Write from the perspective of the villain in your favourite story.",
         "Everyone's the hero of their own song. Make the villain sympathetic."),
        (.perspective, "Write a song in the second person: \"you\" for the whole thing.",
         "'You' can be a lover, a friend, the listener, or yourself. Ambiguity is a feature."),
        (.perspective, "Write from the point of view of the last person to leave a party.",
         "Empty cups, quiet music, the walk home. Celebration and loneliness in one."),
        (.perspective, "Write a song as a letter from a soldier, sailor or astronaut far from home.",
         "Distance raises the stakes of every small memory."),
        (.perspective, "Write from the point of view of an old song on the radio.",
         "It's been played at weddings and funerals. It's seen it all."),
        (.perspective, "Write a duet where both singers remember the same event differently.",
         "Two verses, two truths. The chorus is where they almost agree."),
        (.perspective, "Write from the point of view of the city at 4am.",
         "Street lights, foxes, delivery vans, insomniacs. The city has a quiet voice."),
        (.perspective, "Write about yourself in the third person.",
         "Distance lets you be more honest — or more mythic. 'She left the town at seventeen…'"),
        (.perspective, "Write from the point of view of the person who got away — about you.",
         "Turn the story around. How did you look from the other side?"),
    ]

    static let all: [SongPrompt] = raw.enumerated().map { i, item in
        SongPrompt(id: i, category: item.0, text: item.1, hint: item.2)
    }

    /// Deterministic order so every day gets a different prompt, cycling through categories.
    private static let dailyOrder: [Int] = {
        var rng = SeededGenerator(seed: 0xC0FFEE)
        return Array(all.indices).shuffled(using: &rng)
    }()

    static func prompt(for date: Date) -> SongPrompt {
        let cal = Calendar.current
        let ref = cal.date(from: DateComponents(year: 2025, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 0)
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: ref), to: cal.startOfDay(for: date)).day ?? 0
        let idx = ((days % all.count) + all.count) % all.count
        return all[dailyOrder[idx]]
    }

    static func random(excluding id: Int? = nil, category: PromptCategory? = nil) -> SongPrompt {
        let pool = all.filter { $0.id != id && (category == nil || $0.category == category) }
        return pool.randomElement() ?? all[0]
    }
}

/// Spark generator: a fully specified starting point for people who want more than a prompt.
struct SongSpark: Hashable {
    let key: MusicalKey
    let tempo: Int
    let tuning: Tuning
    let genre: Genre
    let progression: [Chord]
    let titleIdea: String
    let constraint: String

    static func random() -> SongSpark {
        let key = MusicalKey(tonic: Int.random(in: 0..<12), mode: Bool.random() ? .major : .minor)
        let diatonic = key.diatonicChords()
        let patterns: [[Int]] = key.mode == .major
            ? [[0, 4, 5, 3], [5, 3, 0, 4], [0, 3, 4, 3], [0, 5, 1, 4], [3, 0, 4, 5], [0, 2, 3, 4], [1, 4, 0, 0]]
            : [[0, 5, 2, 6], [0, 3, 4, 0], [0, 6, 5, 6], [5, 6, 0, 0], [0, 3, 6, 2], [0, 2, 3, 5]]
        let chords = (patterns.randomElement() ?? [0, 3, 4, 0]).map { diatonic[$0] }
        let titles = ["Lantern", "Small Hours", "Undertow", "Paper Planes", "Copper Sky", "Afterglow", "Northbound",
                      "Quiet Riot", "Satellite Heart", "Velvet Alarm", "Low Tide", "Brick by Brick", "Wildfire Season",
                      "Neon Chapel", "Slow Burn", "Open Window", "Echo Park", "Tin Roof", "Mercury", "Holding Pattern",
                      "Cold Coffee", "Gold Rush", "Driftwood", "Heavy Heart, Light Feet", "Vacancy", "Signal Fire"]
        let constraints = ["Chorus must be under 8 words.", "Start the song with the chorus.", "No more than 3 chords in the verse.",
                           "Include a spoken-word line.", "Bridge drops to just voice.", "Mention a specific street name.",
                           "End on a chord that isn't the tonic.", "The first word of the song is the title.",
                           "Use a call-and-response chorus.", "Every verse ends with the same line."]
        let tunings = Tuning.presets.filter { $0.instrument == "Guitar" }
        return SongSpark(key: key,
                         tempo: [68, 76, 84, 92, 100, 108, 116, 124, 132, 140].randomElement() ?? 100,
                         tuning: Bool.random() ? .standard : (tunings.randomElement() ?? .standard),
                         genre: Genre.allCases.filter { $0 != .other }.randomElement() ?? .pop,
                         progression: chords,
                         titleIdea: titles.randomElement() ?? "Lantern",
                         constraint: constraints.randomElement() ?? "")
    }
}

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
