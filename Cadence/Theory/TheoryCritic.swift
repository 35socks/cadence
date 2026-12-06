import Foundation

enum CriticAttitude: String, CaseIterable, Identifiable {
    case gentle, honest, savage
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .gentle: return "Gentle"
        case .honest: return "Honest"
        case .savage: return "Savage"
        }
    }
    var blurb: String {
        switch self {
        case .gentle: return "Kind notes, no judgement."
        case .honest: return "Straight talk, a little sass."
        case .savage: return "Your old theory teacher, after three coffees. Swears."
        }
    }
}

struct TheoryFinding: Identifiable, Hashable {
    enum Severity: Int, Comparable {
        case praise = 0, info = 1, warning = 2, error = 3
        static func < (a: Severity, b: Severity) -> Bool { a.rawValue < b.rawValue }

        var symbol: String {
            switch self {
            case .praise: return "hand.thumbsup"
            case .info: return "info.circle"
            case .warning: return "exclamationmark.triangle"
            case .error: return "xmark.octagon"
            }
        }
        var label: String {
            switch self {
            case .praise: return "Nice"
            case .info: return "Note"
            case .warning: return "Questionable"
            case .error: return "Rule broken"
            }
        }
    }

    let id = UUID()
    let severity: Severity
    let title: String
    let detail: String
    let quip: String?
    let chordIndices: [Int]
    let fix: String?
}

struct TheoryReport {
    let findings: [TheoryFinding]
    let score: Int
    let estimatedKey: MusicalKey?

    var verdict: String {
        switch score {
        case 90...: return "Textbook"
        case 75..<90: return "Solid"
        case 55..<75: return "Shaky"
        case 35..<55: return "Messy"
        default: return "Crime scene"
        }
    }
}

/// Checks a progression against common-practice conventions, adjusted for genre.
struct TheoryCritic {
    var key: MusicalKey
    var genre: Genre
    var attitude: CriticAttitude
    var strict: Bool

    func review(_ progression: Progression, tuning: Tuning) -> TheoryReport {
        let entries = progression.chords
        let chords = entries.map(\.chord)
        var f: [TheoryFinding] = []
        guard !chords.isEmpty else {
            return TheoryReport(findings: [], score: 100, estimatedKey: nil)
        }
        let flats = key.prefersFlats
        func n(_ i: Int) -> String { chords[i].name(flats: flats) }
        func rn(_ i: Int) -> String { key.numeral(for: chords[i]) }
        let count = chords.count
        let loops = progression.loops && count >= 2
        func next(_ i: Int) -> Int? { i + 1 < count ? i + 1 : (loops ? 0 : nil) }

        let lenientParallels = !strict && genre.toleratesParallels
        let lenientDominants = !strict && genre.toleratesUnresolvedDominants
        let lenientRetro = !strict && genre.toleratesRetrogression
        let lenientChroma = !strict && genre.toleratesChromaticism

        // 1. Does the progression even live in the stated key?
        let estimated = MusicalKey.estimate(chords: chords)
        if count >= 3, let est = estimated, est != key, est != key.relative {
            let fitsStated = chords.filter { key.containsExtended($0) }.count
            let fitsEstimated = chords.filter { est.containsExtended($0) }.count
            if fitsEstimated > fitsStated {
                f.append(make(.warning,
                              "This sounds like \(est.name), not \(key.name)",
                              "\(fitsEstimated) of \(count) chords fit \(est.name), only \(fitsStated) fit \(key.name). Either change the song's key or own the chromaticism.",
                              [], fix: "Set the song key to \(est.name)."))
            }
        }

        // 2. Chord by chord: diatonic, borrowed, secondary dominant, or a mystery.
        var outsiders = 0
        for i in 0..<count {
            let c = chords[i]
            if key.contains(c) { continue }
            if key.mode == .minor && key.containsExtended(c) {
                // Raised 6th/7th in minor is standard practice.
                continue
            }
            let degree = Note.pc(c.root - key.tonic)
            let target = Note.pc(c.root + 5)  // a fifth below
            let isDominantShape = c.quality == .major || c.quality.isDominantSeventh
            let targetChord = key.diatonicChords().first { $0.root == target }
            if isDominantShape, let tc = targetChord, tc.quality != .dim, target != key.tonic {
                let label = "V\(c.quality.isDominantSeventh ? "7" : "")/\(key.numeral(for: tc))"
                if let j = next(i), chords[j].root == target {
                    f.append(make(.praise, "Secondary dominant \(n(i)) → \(n(j))",
                                  "\(n(i)) is \(label): it borrows the pull of a dominant and resolves exactly where it should.", [i, j]))
                } else {
                    var destination = "nowhere"
                    if let j = next(i) { destination = "to " + n(j) }
                    f.append(make(lenientChroma ? .info : .warning, "\(n(i)) sets up a resolution that never comes",
                                  "\(n(i)) works as \(label), which wants to resolve to \(tc.name(flats: flats)). Instead it goes \(destination).",
                                  [i], fix: "Follow \(n(i)) with \(tc.name(flats: flats))."))
                }
                continue
            }
            if key.mode == .major && key.parallel.contains(c) {
                f.append(make(.info, "\(n(i)) is borrowed from \(key.parallel.name)",
                              "\(rn(i)) is modal mixture. Totally legit — the Beatles, Radiohead and half of film music live here.", [i]))
                continue
            }
            if key.mode == .minor && key.parallel.contains(c) && degree != 4 {
                f.append(make(.info, "\(n(i)) is borrowed from \(key.parallel.name)",
                              "\(rn(i)) brings in major-key brightness. A Picardy third on the final chord is a classic move.", [i]))
                continue
            }
            if degree == 1 && c.quality == .major {
                f.append(make(.info, "Neapolitan chord: \(n(i))",
                              "♭II is a dramatic pre-dominant. Common practice sends it to V next, ideally in first inversion.", [i]))
                continue
            }
            outsiders += 1
            f.append(make(lenientChroma ? .info : .error, "\(n(i)) doesn't belong in \(key.name)",
                          "\(rn(i)) contains notes outside the key and isn't a standard borrowed or secondary chord.",
                          [i], fix: suggestion(for: c)))
        }
        if count >= 4 && outsiders * 2 > count {
            f.append(make(.error, "Is this even in a key?",
                          "More than half the chords sit outside \(key.name). That can be a style — but it should be a choice.", []))
        }

        // 3. Resolution and motion rules.
        for i in 0..<count {
            guard let j = next(i), j != i else { continue }
            let a = chords[i], b = chords[j]
            let degA = Note.pc(a.root - key.tonic), degB = Note.pc(b.root - key.tonic)
            let aIsDominant = degA == 7 && (a.quality == .major || a.quality.isDominantSeventh)

            // Diminished chords resolve up a half step.
            if a.quality.isDiminished && Note.pc(b.root - a.root) != 1 && a.quality != .dim7 {
                f.append(make(.warning, "\(n(i)) doesn't resolve",
                              "Diminished chords are leading-tone chords: they want to step up a half step to \(Note.name(a.root + 1, flats: flats)). Going to \(n(j)) leaves the tension hanging.",
                              [i, j], fix: "Try \(n(i)) → \(Chord(root: a.root + 1, quality: key.mode == .major ? .major : .minor).name(flats: flats))."))
            }

            // Dominant sevenths resolve down a fifth (or deceptively).
            if a.quality.isDominantSeventh {
                let interval = Note.pc(b.root - a.root)
                let resolves = interval == 5
                let deceptive = aIsDominant && (degB == 9 || degB == 8)
                let tritoneSub = interval == 11
                if !resolves && !deceptive && !tritoneSub && a.root != b.root {
                    f.append(make(lenientDominants ? .info : .warning, "Unresolved dominant: \(n(i)) → \(n(j))",
                                  lenientDominants
                                    ? "In \(genre.displayName), dominant 7ths are colour, so this is fine. Strict common practice would want \(n(i)) to fall a fifth to \(Note.name(a.root + 5, flats: flats))."
                                    : "A dominant 7th's tritone wants to collapse inward, landing on \(Note.name(a.root + 5, flats: flats)). Moving to \(n(j)) ignores it.",
                                  [i, j], fix: "Resolve \(n(i)) to \(Note.name(a.root + 5, flats: flats))."))
                }
            }

            // V → IV retrogression.
            if aIsDominant && degB == 5 {
                f.append(make(lenientRetro ? .info : .warning, "Retrogression: \(rn(i)) → \(rn(j))",
                              lenientRetro
                                ? "V → IV runs backwards in common practice, but it's bread and butter in \(genre.displayName). Carry on."
                                : "Common practice flows pre-dominant → dominant → tonic. Going from V back to IV undoes the tension you built.",
                              [i, j], fix: "Swap the order (IV → V) or go V → I."))
            }

            // Minor v used as a dominant.
            if key.mode == .minor && degA == 7 && a.quality.isMinorFamily && degB == 0 {
                f.append(make(strict ? .warning : .info, "Weak dominant: \(rn(i)) → \(rn(j))",
                              "In common practice minor keys raise the 7th so the dominant is major (V), giving a leading tone that pulls hard into i. A minor v sounds modal.",
                              [i, j], fix: "Try \(Chord(root: a.root, quality: .major).name(flats: flats)) instead of \(n(i))."))
            }

            // Parallel fifths and octaves.
            if let va = entries[i].voicing, let vb = entries[j].voicing, va.frets.count == vb.frets.count {
                let parallels = parallelMotion(va, vb, tuning: tuning)
                if parallels.fifths > 0 || parallels.octaves > 0 {
                    var what: [String] = []
                    if parallels.fifths > 0 { what.append("\(parallels.fifths) parallel fifth\(parallels.fifths == 1 ? "" : "s")") }
                    if parallels.octaves > 0 { what.append("\(parallels.octaves) parallel octave\(parallels.octaves == 1 ? "" : "s")") }
                    f.append(make(lenientParallels ? .info : .error, "Parallels between \(n(i)) and \(n(j))",
                                  "Your voicings move in \(what.joined(separator: " and ")). Common practice bans them because the voices lose independence\(lenientParallels ? " — though in \(genre.displayName) nobody's checking" : "").",
                                  [i, j], fix: "Pick a different voicing or an inversion for \(n(j))."))
                }
            } else if a.quality.hasPerfectFifth && b.quality.hasPerfectFifth && a.bass == nil && b.bass == nil {
                let step = Note.pc(b.root - a.root)
                if step == 1 || step == 2 || step == 10 || step == 11 {
                    if a.quality == .power && b.quality == .power {
                        f.append(make(lenientParallels ? .praise : .warning, "Power chords: parallel fifths, deliberately",
                                      lenientParallels
                                        ? "\(n(i)) → \(n(j)) is literally parallel fifths. Bach would faint. \(genre.displayName) says turn it up."
                                        : "Power chords moving by step are pure parallel fifths — the thing common practice forbids most.",
                                      [i, j]))
                    } else if !lenientParallels {
                        f.append(make(.warning, "Watch for parallel fifths: \(n(i)) → \(n(j))",
                                      "Root-position chords a step apart will move root and fifth in parallel if you voice them as blocks.",
                                      [i, j], fix: "Choose voicings for both chords (I'll check them exactly) or invert one."))
                    }
                }
            }
        }

        // 4. Cadences.
        if count >= 3 {
            let last = chords[count - 1], before = chords[count - 2]
            let degLast = Note.pc(last.root - key.tonic), degBefore = Note.pc(before.root - key.tonic)
            let lastIsTonic = degLast == 0 && last.quality != .dim
            let beforeIsDominant = degBefore == 7 && !before.quality.isMinorFamily
            if lastIsTonic && beforeIsDominant {
                f.append(make(.praise, "Authentic cadence", "\(rn(count - 2)) → \(rn(count - 1)). The strongest ending there is.", [count - 2, count - 1]))
            } else if lastIsTonic && degBefore == 5 {
                f.append(make(.praise, "Plagal cadence", "IV → I, the \"Amen\" cadence. Warm and final.", [count - 2, count - 1]))
            } else if degLast == 7 && !progression.loops {
                f.append(make(.info, "Half cadence", "Ending on V leaves a question mark. Great for a verse that hands off to a chorus.", [count - 1]))
            } else if beforeIsDominant && degLast == 9 && key.mode == .major {
                f.append(make(.praise, "Deceptive cadence", "V → vi. The ear expected home and got heartbreak instead.", [count - 2, count - 1]))
            } else if !progression.loops && !lastIsTonic {
                f.append(make(.warning, "No cadence", "The progression stops on \(rn(count - 1)) without arriving anywhere. The listener doesn't know where home is.",
                              [count - 1], fix: "End on \(key.shortName), approached from V or IV."))
            }
        }
        if count >= 4 && !chords.contains(where: { $0.root == key.tonic }) {
            f.append(make(.info, "Home never shows up",
                          "\(key.shortName) never appears. That's a great trick for a pre-chorus — less so for a whole song.", []))
        }

        // 5. Positive reinforcement for clean work.
        if f.filter({ $0.severity >= .warning }).isEmpty && count >= 3 {
            f.append(make(.praise, "Clean", "Nothing a theory teacher could circle in red. \(count) chords, all behaving.", []))
        }

        let penalty = f.reduce(0) { (total: Int, item: TheoryFinding) -> Int in
            switch item.severity {
            case .error: return total + 18
            case .warning: return total + 9
            case .info: return total + 1
            case .praise: return total - 3
            }
        }
        let score = max(0, min(100, 100 - penalty))
        let sorted = f.sorted { $0.severity > $1.severity }
        return TheoryReport(findings: sorted, score: score, estimatedKey: estimated)
    }

    // MARK: Helpers

    private func parallelMotion(_ a: Voicing, _ b: Voicing, tuning: Tuning) -> (fifths: Int, octaves: Int) {
        let na = a.midiNotes(in: tuning), nb = b.midiNotes(in: tuning)
        var fifths = 0, octaves = 0
        let n = min(na.count, nb.count)
        guard n >= 2 else { return (0, 0) }
        for i in 0..<(n - 1) {
            for j in (i + 1)..<n {
                guard let a1 = na[i], let a2 = na[j], let b1 = nb[i], let b2 = nb[j] else { continue }
                let lowA = min(a1, a2), highA = max(a1, a2), lowB = min(b1, b2), highB = max(b1, b2)
                guard lowA != lowB else { continue } // voices must actually move
                let moveLow = lowB - lowA, moveHigh = highB - highA
                guard (moveLow > 0 && moveHigh > 0) || (moveLow < 0 && moveHigh < 0) else { continue }
                let ia = highA - lowA, ib = highB - lowB
                if ia > 0 && ib > 0 {
                    if ia % 12 == 7 && ib % 12 == 7 { fifths += 1 }
                    if ia % 12 == 0 && ib % 12 == 0 { octaves += 1 }
                }
            }
        }
        return (fifths, octaves)
    }

    private func suggestion(for chord: Chord) -> String? {
        let diatonic = key.diatonicChords()
        if let same = diatonic.first(where: { $0.root == chord.root }) {
            return "Did you mean \(same.name(flats: key.prefersFlats))?"
        }
        let neighbours = diatonic.filter { Note.pc($0.root - chord.root) == 1 || Note.pc(chord.root - $0.root) == 1 }
        if let nb = neighbours.first {
            return "\(nb.name(flats: key.prefersFlats)) is a half step away and in key."
        }
        return nil
    }

    private func make(_ severity: TheoryFinding.Severity, _ title: String, _ detail: String, _ indices: [Int], fix: String? = nil) -> TheoryFinding {
        TheoryFinding(severity: severity, title: title, detail: detail, quip: Quips.line(for: severity, attitude: attitude, seed: title), chordIndices: indices, fix: fix)
    }
}

enum Quips {
    static func line(for severity: TheoryFinding.Severity, attitude: CriticAttitude, seed: String) -> String? {
        let pool: [String]
        switch (attitude, severity) {
        case (.gentle, .error): pool = ["Worth a second look.", "This one might trip listeners up.", "Small fix, big difference."]
        case (.gentle, .warning): pool = ["Just something to consider.", "Totally optional, but worth knowing.", "A tiny nudge."]
        case (.gentle, .praise): pool = ["Lovely.", "That works beautifully.", "Nicely done."]
        case (.gentle, .info): return nil

        case (.honest, .error): pool = ["Yeah, no.", "That's a mistake, not a choice. Probably.", "Your ears were on break for this one.", "We need to talk about this chord."]
        case (.honest, .warning): pool = ["Bit sloppy.", "You can get away with it. Should you?", "A theory teacher would raise an eyebrow.", "Hmm."]
        case (.honest, .praise): pool = ["Look at you, knowing things.", "Proper songwriting.", "Okay, that's good."]
        case (.honest, .info): pool = ["FYI.", "Just so you know what you did there."]

        case (.savage, .error): pool = [
            "What the hell was that?",
            "Bach is spinning in his grave. Fast.",
            "Who the f— taught you that?",
            "Delete this before someone hears it.",
            "That's not a choice, that's a crime.",
            "Damn. Bold. Wrong, but bold.",
            "I've heard car alarms with better voice leading."
        ]
        case (.savage, .warning): pool = [
            "Sloppy as hell.",
            "You know better. Or you should.",
            "Lazy. Fix it.",
            "This is how bad demos happen.",
            "Your theory teacher just felt a disturbance."
        ]
        case (.savage, .praise): pool = ["Fine. That's actually good. Don't let it go to your head.", "Huh. Competence. Didn't see that coming.", "Okay, okay. Respect."]
        case (.savage, .info): pool = ["Noted. Barely.", "I'll allow it."]
        }
        guard !pool.isEmpty else { return nil }
        let hash = seed.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fffffff }
        return pool[hash % pool.count]
    }
}
