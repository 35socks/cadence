# Cadence

A songwriting app for iPhone. It works in any tuning and any genre, keeps track of your songs, finds chord shapes, and tells you off when you break common-practice theory rules.

## Features

- **Songs library**: search through titles, lyrics and tunings, filter by status (Idea → Writing → Demo → Finished), add favourites, duplicate songs, and give each one a muted colour tag.
- **Project pages**: each song has its own hero header and a pinned tab bar that blurs into the content as you scroll. The tabs are Overview, Lyrics, Chords, Takes and Notes.
- **Any tuning**: 23 presets (guitar, 7-string, bass, ukulele) plus custom tunings with 3 to 8 strings.
- **Chord finder**: works out playable voicings for 23 chord qualities (including slash chords) in any tuning, draws a diagram for each, and plays it back.
- **Hidden Shapes**: searches a tuning for interesting chords (open strings plus one or two fretted notes) and names them automatically.
- **Theory critic**: grades each progression out of 100. It checks:
  - out-of-key chords, modal mixture, secondary dominants and Neapolitan chords
  - whether diminished and dominant 7th chords resolve, and V→IV retrogressions
  - weak minor dominants and parallel fifths and octaves (checked exactly from the voicings you pick)
  - cadences, a key that doesn't match the chords, and "is this even in a key?"
- **Critic settings**: three attitudes, Gentle, Honest and Savage (Savage swears). The critic eases off for genres that break rules on purpose (power chords in rock, 7ths in blues). Strict mode turns that off.
- **Recording**: record takes per song with a live waveform, tap the waveform to seek, rename, share, and import Voice Memos from Files.
- **Voice memo → MIDI**: YIN pitch tracking and note segmentation, with snap-to-grid at the song's tempo, sensitivity, transpose, key detection, a piano roll, a synth preview, and `.mid` export.
- **Capture tab**: record an idea quickly into an inbox and file it into a song later.
- **Daily prompt**: a different prompt each day from 125 prompts in 10 categories. Each prompt has a "Not sure how to start?" guide. Also included: a streak tracker, a category browser, optional daily notifications that show the actual prompt, and a **Spark** generator (title, key, tempo, genre, tuning, progression and a constraint) for when you want a full starting point.

## Building the IPA (no Mac required)

1. Create an empty GitHub repo.
2. Upload the *contents* of this folder (so that `project.yml` and `.github/` sit at the root of the repo) and push.
3. Open the **Actions** tab. The **Build unsigned IPA** workflow runs on every push, or you can start it by hand with *Run workflow*.
4. When it finishes, download the **Cadence-unsigned-ipa** artifact from the run page and sign it the way you normally do.

The workflow installs XcodeGen, generates `Cadence.xcodeproj` from `project.yml`, builds a Release build for device without signing, and packages `Payload/Cadence.app` into an `.ipa`. If a build fails, the full `xcodebuild.log` is attached to the run.

### Things you may want to change

- **Bundle ID**: `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` (currently `com.cadence.songwriter`).
- **Version**: `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`.
- **Accent colour**: `Cadence/Resources/Assets.xcassets/AccentColor.colorset`.

## Project layout

```
Cadence/
  App/          App entry, tab bar, router
  Design/       Theme (concentric radii, springs, muted palette) + reusable components
  Models/       SwiftData models (Song, Take) and value types
  Theory/       Notes, chords, keys, tunings, voicing finder, chord recogniser, theory critic
  Audio/        Recorder, player, synth preview, pitch-to-MIDI, MIDI file writer
  Prompts/      Prompt library, daily rotation, streaks, reminders
  Features/     Today, Songs (detail, lyrics, chords, takes, MIDI), Capture, Shapes, Settings
```

Requires iOS 17 or later. Data is stored locally with SwiftData. Recordings live in the app's Documents folder, which you can also see in the Files app.

## Design notes

- The app uses only the system font (SF Pro). Timers use tabular digits so the numbers don't jitter.
- Corner radii are concentric (inner radius = outer radius minus padding) and every corner uses the continuous style. Buttons are capsules or circles.
- Liquid Glass isn't faked anywhere. The app uses the standard system tab bar, navigation bars and sheets, so when it's built with the iOS 26 SDK those pick up the real Liquid Glass automatically.
- Depth comes from soft material blurs that fade out at their edges, blur and fade effects as content scrolls, and spring animations.
- There is one warm accent colour, used sparingly. Song colours are low-saturation and only appear as soft washes.
