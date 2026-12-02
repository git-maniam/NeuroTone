# NeuroTone — Functional & Technical Specification

**App Name:** NeuroTone
**Version:** 0.2 (Draft for initial development)
**Target platform:** macOS 13 (Ventura) and later
**Intended audience:** Claude Code / developer implementing v1
**Distribution:** Mac App Store and Homebrew (see §8)
**Status:** Draft — scope and defaults below are assumptions; confirm before or during build

---

## 1. Purpose

**NeuroTone** is a native macOS application that generates scientifically-grounded binaural beat audio to help the user shift into specific mental/physiological states — sleep, focus, mood, relaxation, and more — by playing two slightly different pure tones to the left and right ears (requires stereo headphones).

---

## 2. Core Scientific Model

A binaural beat is produced by playing a **carrier frequency** (e.g., 200 Hz) in one ear and the same frequency plus/minus a small **beat frequency offset** (e.g., 210 Hz) in the other ear. The brain perceives a phantom "beat" at the *difference* between the two tones (here, 10 Hz), and entrainment research associates different beat-frequency ranges with different brainwave states.

The app must support the following brainwave bands as the scientific basis for all presets:

| Band | Frequency Range | Associated State |
|---|---|---|
| **Delta** | 0.5–4 Hz | Deep sleep, physical recovery, pain modulation |
| **Theta** | 4–8 Hz | Deep meditation, drowsiness, creativity, memory consolidation |
| **Alpha** | 8–12 Hz | Calm alertness, light relaxation, anxiety relief, light learning |
| **Beta (low)** | 12–20 Hz | Active thinking, focus, deep work |
| **Beta (high)** | 20–30 Hz | Energy, motivation, heightened alertness |
| **Gamma** | 30–100 Hz (v1 uses 30–45 Hz) | Peak cognitive processing, insight/"aha" moments, high-level focus beyond normal Beta |

The app should store the brainwave band, carrier frequency, and beat frequency as explicit metadata on every preset so the scientific rationale is traceable and future presets can be added consistently.

> **Note:** Gamma is included for completeness as the sixth and highest band. Evidence for sustained Gamma entrainment is thinner than for the other five bands, so any Gamma preset (e.g., a "Peak Focus / Gamma Boost" mode) should be labeled in the UI as experimental/advanced rather than presented with the same confidence as the Delta–Beta presets in §3.

---

## 3. Preset / Mode Library

All modes below must be implemented in v1. Each mode defines a carrier frequency, a beat-frequency range (start → target, to support progression), a recommended session length, and whether fade-in/out or progression is used.

### 3.1 Sleep
- **Band:** Delta (0.5–4 Hz)
- **Carrier:** ~100–150 Hz (low carrier for comfort during rest)
- **Beat progression:** Start ~6 Hz (Theta, drowsy) → settle to ~2 Hz (Delta) over first 10–15 min
- **Session length default:** 45–60 min, with auto-fade-out at end
- **Notes:** Should support "continue playing until manually stopped" for overnight use, with a very long slow fade rather than a hard stop.

### 3.2 Power Nap
- **Band:** Theta → Delta
- **Carrier:** ~150 Hz
- **Beat progression:** ~6 Hz → ~3 Hz
- **Session length default:** 10–20 min fixed, with a gentle rising fade-out "wake" cue at the end (not an alarm beep — a soft volume swell works better than silence-to-alert jump)
- **Notes:** Distinct from full Sleep mode — shorter, with a deliberate "exit ramp."

### 3.3 Deep Relaxation / Stress Relief
- **Band:** Theta/Delta border (2–6 Hz)
- **Carrier:** ~150–200 Hz
- **Beat:** Fixed ~5 Hz
- **Session length default:** 15–30 min
- **Notes:** For daytime use while awake — do not use the sleep-oriented low carrier; keep it slightly higher so the user doesn't feel sedated enough to fall asleep at a desk.

### 3.4 Meditation / Mindfulness
- **Band:** Theta (4–8 Hz)
- **Carrier:** ~200 Hz
- **Beat:** Fixed ~6 Hz
- **Session length default:** 10–30 min, user-adjustable
- **Notes:** Should pair well with (but not require) guided breathing visuals — see §5.7.

### 3.5 Creativity / Flow State
- **Band:** Theta–Alpha border (~7–8 Hz)
- **Carrier:** ~220 Hz
- **Beat:** Fixed ~7.5 Hz
- **Session length default:** 20–45 min

### 3.6 Calm Alertness / Light Study
- **Band:** Alpha (8–12 Hz)
- **Carrier:** ~250 Hz
- **Beat:** Fixed ~10 Hz
- **Session length default:** 25–45 min (Pomodoro-friendly)

### 3.7 Anxiety Relief
- **Band:** Alpha (~10 Hz)
- **Carrier:** ~200 Hz
- **Beat:** Fixed ~10 Hz
- **Session length default:** 10–20 min
- **Notes:** Consider pairing with an optional slow breathing pacer (e.g., 4-7-8 or box breathing) as a visual cue — see §5.7. This is cosmetically similar to Calm Alertness but positioned/labeled differently in the UI since the user's intent differs.

### 3.8 Focus / Deep Work
- **Band:** Beta (low), 15–20 Hz
- **Carrier:** ~300 Hz
- **Beat progression:** Start ~14 Hz → rise to ~18 Hz over 5 min, then hold
- **Session length default:** 45–90 min (supports long work sessions)

### 3.9 Energy / Motivation Boost
- **Band:** Beta (high) / Gamma, 20–30 Hz
- **Carrier:** ~300–350 Hz
- **Beat:** Fixed ~25 Hz
- **Session length default:** 10–20 min
- **Notes:** Short by design — intended as a jolt, not a long session.

### 3.10 Cheerfulness
- **Band:** Alpha–Theta blend, ~8–10 Hz with a brighter carrier
- **Carrier:** ~250–280 Hz (slightly higher/brighter timbre than relaxation modes)
- **Beat:** Fixed ~9 Hz
- **Session length default:** 15–30 min
- **Notes:** This is the most "subjective" preset — tune carrier/timbre for a brighter perceived tone rather than relying on beat frequency alone.

### 3.11 Memory Consolidation / Post-Study Review
- **Band:** Alpha → Theta, ~10 Hz → ~6 Hz
- **Carrier:** ~200 Hz
- **Session length default:** 15–20 min
- **Notes:** Intended for use immediately after a study session, ideally before sleep or a break.

> **Implementation note:** Store all of the above as structured data (see §6.1) rather than hardcoding — this makes it trivial to add new modes later and keeps the "scientific metadata" (band name, Hz range, citation/rationale) attached to each preset for transparency in the UI.

---

## 3A. "Lack of Conclusive Scientific Proof" Category (Solfeggio + Mozart K.448 + Planetary/Cosmic Octave Tones + Vedic Sounds)

### 3A.0 What this category is and how it differs from §2–§3

This is a dedicated, clearly-separated category in the app for features whose effects are either unverified/traditional (Solfeggio, planetary/Cosmic Octave tones, Vedic sounds) or real-but-overstated/weakly-replicated (Mozart K.448) — as opposed to the binaural beat presets in §3, which rest on the comparatively more established brainwave-entrainment model from §2. Everything in this category must be visually and textually distinguished from §3 so users don't mistake folklore or contested findings for settled science.

**Implementation requirement:** The app must never present anything in this category with the same evidentiary framing as the binaural beat presets in §3. The mode picker must group these under a header literally labeled **"Lack of Conclusive Scientific Proof"** (or a shortened UI-friendly variant such as "Unverified / Contested Science" with the full phrase available on hover/tap), and the first time a user selects anything from this category, show a one-time explainer modal (reuse the disclaimer pattern from §9) clarifying that these are either traditional/wellness claims, scientific findings that failed to robustly replicate, or math-based-but-unverified-meaning claims.

**Sub-labeling requirement:** The three sub-categories are not evidentially identical to each other and must carry distinct secondary labels within the shared "Lack of Conclusive Scientific Proof" header, so users can tell *why* each item is unverified:

| Sub-category | Secondary UI label | What's actually true vs. unverified |
|---|---|---|
| Solfeggio (§3A.1) | "Traditional / Unverified" | Both the frequency values *and* their claimed effects come from wellness tradition — no physical or scientific derivation at all. |
| Mozart K.448 (§3A.2) | "Real Finding, Weakly Replicated / Overstated" | A genuine, published, peer-reviewed study exists; the narrow effect it found did not robustly replicate and was widely overstated by media. |
| Planetary / Cosmic Octave (§3A.3) | "Math-Based, Unverified Meaning" | The Hz values are legitimately calculated from real orbital/rotational data; the symbolic "energy" meanings attached to them are astrological tradition, not science. |
| Vedic Sounds (§3A.4) | "Traditional Chant / Unverified" | These are authentic devotional/meditative sounds from Vedic and later Tantric/Yogic tradition; their claimed energetic effects (e.g., chakra activation) are not scientifically validated, though general chanting/humming has some documented physiological effect on relaxation (see §3A.4 note). |

### 3A.1 Sub-category: Solfeggio Frequency "Boost" Layer

Solfeggio frequencies are a set of specific **absolute pitches** (not frequency *differences*, unlike binaural beats) drawn from a reconstructed historical musical scale and popularized in sound-healing/wellness circles. Claims attached to each frequency (e.g., "528 Hz repairs DNA") come from alternative-wellness tradition, **not** peer-reviewed neuroscience.

#### 3A.1.1 Mechanism (how it's offered as a "boost")

Solfeggio tones are implemented as an **optional secondary carrier/drone layer**, mixed at a lower volume underneath the primary binaural beat from §3. The user picks a base mode (e.g., Focus) and may optionally toggle on a Solfeggio tone to play alongside it. This keeps the binaural beat as the scientific core and the Solfeggio tone as a clearly-separated, user-optional flavor layer — it must not replace or alter the carrier/beat values defined in §3.

#### 3A.1.2 Solfeggio Frequency Table

| Frequency | Traditional / Claimed Purpose |
|---|---|
| **174 Hz** | Said to ease pain and provide a subtle sense of security/safety; lowest tone in the set. |
| **285 Hz** | Said to support tissue/cellular "healing" and a sense of bodily restoration. |
| **396 Hz** | Said to help release feelings of fear, guilt, and negative beliefs ("liberating"). |
| **417 Hz** | Said to help clear negative patterns/situations and facilitate change. |
| **528 Hz** | The most popularized tone; said to promote transformation, positivity, and (unsupported) "DNA repair" — often marketed as the "love frequency." |
| **639 Hz** | Said to support harmonious relationships and connection with others. |
| **741 Hz** | Said to support "cleansing"/detoxification and problem-solving clarity. |
| **852 Hz** | Said to support spiritual awakening and returning to a sense of inner order. |
| **963 Hz** | Said to support a sense of unity/"higher consciousness"; highest tone commonly included in the set. |

#### 3A.1.3 Suggested pairing with binaural modes (optional, user-toggled — not forced)

These are *suggested* default pairings surfaced in the UI as a starting point; the user should be free to pair any Solfeggio tone with any mode.

- Sleep → 174 Hz or 396 Hz (gentle, low tones)
- Deep Relaxation / Anxiety Relief → 396 Hz or 528 Hz
- Meditation / Mindfulness → 963 Hz or 852 Hz
- Creativity / Flow → 417 Hz
- Cheerfulness → 528 Hz
- Focus / Deep Work → 741 Hz
- Memory Consolidation → 639 Hz

#### 3A.1.4 Implementation requirements

- Solfeggio layer is a simple steady sine (or soft pad/harmonic-enriched tone, if time allows) at the exact target Hz, mixed at a lower default level (e.g., 20–30% relative to the primary binaural layer), independently adjustable.
- Toggle on/off per session without interrupting the primary binaural playback.
- No beat/progression logic needed for this layer — it is a static pitch, not a binaural pair.
- Must be clearly labeled "Solfeggio Boost — Traditional / Unverified" everywhere it appears in the UI (mode picker, now-playing screen, settings), nested under the "Lack of Conclusive Scientific Proof" category header from §3A.0, using the secondary label defined in §3A.0's sub-labeling table.

### 3A.2 Sub-category: Mozart K.448 ("Mozart Effect")

Mozart's Sonata for Two Pianos in D major, K. 448, was the subject of a 1993 study (Rauscher, Shaw, and Ky) reporting a temporary improvement in spatial-temporal reasoning (not general intelligence) after ~10 minutes of listening. The finding is real but was heavily overstated by popular media into broad "makes you smarter" claims, and subsequent studies largely failed to robustly replicate a Mozart-specific effect — meta-analyses attribute most of the observed boost to general arousal/mood/enjoyment from engaging music rather than anything unique to this piece. A separate, more narrowly studied line of research on K.448 and reduction of epileptiform EEG discharges in some epilepsy patients is more targeted but still not conclusive for general use. For these reasons, K.448 belongs in this category rather than §3.

#### 3A.2.1 Implementation requirements

- Offer K.448 as a standalone, selectable playback option (a looped or full-length recording/synthesized rendition) — distinct from the binaural/Solfeggio tone-generation pipeline, since this is an actual musical piece, not a generated tone.
- Default session length: ~10–15 minutes (matching the duration used in the original study), with an option to loop longer.
- Framed in the UI as "may offer a brief, narrow boost to spatial-reasoning tasks for some listeners; broader 'makes you smarter' claims are not supported by research," nested under the "Lack of Conclusive Scientific Proof" category header from §3A.0, using the secondary label "Real Finding, Weakly Replicated / Overstated" from §3A.0's sub-labeling table.
- Not mixed with binaural beats or Solfeggio tones in v1 — treat as its own standalone session type, since layering actual music under a binaural tone would mask the binaural effect and the K.448 study protocol used it as the sole stimulus.
- Audio source: must use a licensed or public-domain recording (K.448 is public domain as a composition, but any specific *recording* used must be rights-cleared — flag as an asset-sourcing task, not a design question).

### 3A.3 Sub-category: Planetary / "Cosmic Octave" Frequencies (Sun, Moon, Mars, Saturn, etc.)

These originate from the "Cosmic Octave" concept developed by Swiss musicologist Hans Cousto (1978). Unlike Solfeggio, the *frequency values themselves* are derived from a real, defined calculation: each planet's (or the Sun's/Moon's) orbital or rotational period is octave-transposed upward — repeatedly doubled — until it lands in the audible human hearing range. The math is legitimate; what is **not** scientifically validated is the symbolic "energy"/meaning attached to each resulting tone (e.g., "Saturn governs discipline and karma"), which comes from astrological tradition, not physics or neuroscience. Note: exact published Hz values vary slightly by source depending on which orbital parameter (sidereal year, synodic period, rotation/day) was chosen as the basis — the table below reflects the most commonly cited values.

Excluded from this spec per product decision: Orion and other constellation-based "frequencies." Constellations have no orbital or rotational period, so there is no defensible calculation behind any number attributed to them — unlike the planetary tones below, which at least start from real astronomical data before the interpretive meaning is layered on. These must not be added without a documented derivation.

#### 3A.3.1 Planetary / Solar / Lunar Frequency Table

| Body | Approx. Frequency | Traditional "Energy" / Associated Theme |
|---|---|---|
| **Sun** | ~126.22 Hz | Vitality, life force, self-expression, core identity |
| **Moon** | ~210.42 Hz | Emotions, intuition, cycles, nurturing, inner rhythm |
| **Mercury** | ~141.27 Hz | Communication, mental agility, intellect, quick thinking |
| **Venus** | ~221.23 Hz | Love, harmony, beauty, relationships, connection |
| **Earth** | ~136.1 Hz ("year" tone); ~194.18 Hz ("day" tone) | Grounding, balance, stability, connection to nature/body |
| **Mars** | ~144.72 Hz | Energy, action, drive, willpower, motivation |
| **Jupiter** | ~183.58 Hz | Expansion, abundance, growth, optimism, confidence |
| **Saturn** | ~147.85 Hz | Karmic connections, discipline, structure, life lessons, responsibility |
| **Uranus** | ~207.36 Hz | Innovation, sudden change, awakening, breaking old patterns |
| **Neptune** | ~211.44 Hz | Spirituality, dreams, intuition, transcendence |
| **Pluto** | ~140.25 Hz | Deep transformation, rebirth, release and renewal |

#### 3A.3.2 Mechanism (how it's offered)

Implemented the same way as Solfeggio (§3A.1.1): a static-pitch secondary tone layer, optionally mixed at a lower level underneath a primary binaural mode from §3, or played standalone. No beat/progression logic is needed — each is a single steady pitch, not a binaural pair.

#### 3A.3.3 Implementation requirements

- Reuse the Solfeggio playback pipeline (steady sine/pad tone generator) rather than building a separate audio path — these are mechanically identical features with a different frequency table and label set.
- Must be clearly labeled "Planetary Frequency — Math-Based, Unverified Meaning" everywhere it appears in the UI, nested under the "Lack of Conclusive Scientific Proof" category header from §3A.0, using the secondary label defined in §3A.0's sub-labeling table (distinct from Solfeggio's "Traditional / Unverified" label, since the Hz values here do have a real calculated basis).
- Each tone's UI card must show both the Hz value and its associated traditional theme from §3A.3.1, so users understand it is a symbolic association, not a clinical claim.
- Orion and all other constellation-based "frequencies" are explicitly out of scope — do not add without a documented orbital/rotational derivation, per product decision.

### 3A.4 Sub-category: Vedic Sounds (Bija Seed Sounds)

This sub-category covers six single-syllable "seed" sounds (bija mantras), each traditionally associated with one of the body's six primary chakras in Tantric/Yogic tradition. **Sourcing note:** these specific chakra-bija associations originate from medieval Tantric/Yogic texts rather than the four Vedas themselves (the Vedas' own core sacred-sound concept is Om/pranava and precise Vedic chant recitation) — label this honestly in any future expansion, but the six sounds below are grouped here as "Vedic Sounds" per product decision since that is the common/recognizable framing for users. A seventh chakra (Sahasrara, crown) is traditionally represented by silence rather than an audible sound and is therefore not included as a playable item.

**Physiological note:** chanting and humming sounds (including these) have some documented effect on vagus-nerve stimulation and parasympathetic (calming) activity — a real, measurable mechanism distinct from the specific chakra-activation claims, which remain unverified.

#### 3A.4.1 Vedic Sounds Table

Each `purpose` string below is the exact user-facing copy to display in the app (mode picker, now-playing screen) — already written at 3 sentences or fewer per sound, per product requirement.

| Sound | Chakra | Purpose (user-facing, ≤3 sentences) |
|---|---|---|
| **Lam** | Muladhara (Root) | Lam is traditionally chanted for the root chakra, linked to grounding, physical safety, and a sense of stability. It is used to cultivate a felt sense of security and connection to the body. This association comes from Tantric/Yogic tradition rather than scientific research. |
| **Vam** | Svadhishthana (Sacral) | Vam is traditionally chanted for the sacral chakra, linked to emotion, creativity, and sensuality. It is used to encourage emotional flow and creative expression. This association comes from Tantric/Yogic tradition rather than scientific research. |
| **Ram** | Manipura (Solar Plexus) | Ram is traditionally chanted for the solar plexus chakra, linked to personal power, willpower, and confidence. It is used to support a sense of inner strength and motivation. This association comes from Tantric/Yogic tradition rather than scientific research. |
| **Yam** | Anahata (Heart) | Yam is traditionally chanted for the heart chakra, linked to love, compassion, and connection. It is used to support emotional balance and openness toward others. This association comes from Tantric/Yogic tradition rather than scientific research. |
| **Ham** | Vishuddha (Throat) | Ham is traditionally chanted for the throat chakra, linked to communication and self-expression. It is used to support clear, confident speaking of one's truth. This association comes from Tantric/Yogic tradition rather than scientific research. |
| **Om** | Ajna (Third Eye) | In this context, Om is traditionally chanted for the third-eye chakra, linked to intuition and inner insight. It is used to support clarity, perception, and reflective focus. This association comes from Tantric/Yogic tradition rather than scientific research. |

#### 3A.4.2 Mechanism (how it's offered)

Implemented as either a looped vocal chant recording (preferred, for authenticity of timbre) or a synthesized vowel-formant drone approximating the syllable, playable standalone or as an optional secondary layer under a binaural mode from §3 — same mixing architecture as Solfeggio (§3A.1.1) and planetary tones (§3A.3.2).

#### 3A.4.3 Implementation requirements

- Each sound's `purpose` text (§3A.4.1) must be shown verbatim to the user wherever the sound is selectable — it is pre-written to satisfy the ≤3-sentence display requirement and should not be edited to exceed that length.
- Must be clearly labeled "Vedic Sound — Traditional Chant / Unverified" everywhere it appears in the UI, nested under the "Lack of Conclusive Scientific Proof" category header from §3A.0, using the secondary label from §3A.0's sub-labeling table.
- Audio source: if using recorded chant (preferred), must be a licensed or royalty-cleared recording — flag as an asset-sourcing task, same as the Mozart K.448 recording requirement in §3A.2.1.
- Reuses the same mixing pipeline as Solfeggio/planetary tones; no beat/progression logic needed.

---

## 4. Non-Goals for v1

- No claim of medical treatment; app must include a disclaimer (see §9).
- No multi-track ambient/nature-sound mixing layer in v1 (flag as a possible v2 feature).
- No mobile (iOS) version in this spec — macOS only.
- No cloud sync / account system in v1 — fully local, single-user.

---

## 5. Functional Requirements

### 5.1 Audio Asset Generation Requirement (applies to every line item in every category)

**Claude Code must generate the actual audio for every single line item across §3 (all 11 binaural modes) and §3A (all Solfeggio tones, the Mozart K.448 session, all planetary/Cosmic Octave tones, and all 6 Vedic sounds).** This is a build-time/asset-generation responsibility, not something left to the user or a third party, except where §3A.2.1 and §3A.4.3 already flag a specific recording as needing a rights-cleared source (Mozart K.448 performance recording; Vedic chant vocal recording if a real voice is used instead of a synthesized approximation).

- **Master recording length:** Every line item's audio is generated/rendered as a single continuous **10-minute master recording**, regardless of category (binaural tone, Solfeggio tone, planetary tone, Vedic sound, or Mozart K.448 excerpt where licensing allows).
- **Lossless quality requirement:** Every master recording must be generated and stored in a **lossless audio format** (e.g., WAV, AIFF, ALAC, or FLAC — no MP3/AAC/lossy codec anywhere in the pipeline). Minimum spec: 24-bit depth at 48 kHz sample rate (44.1 kHz/16-bit is not acceptable as a final asset; those rates are the real-time synthesis floor, not the shipped quality bar). This ensures the sound is impeccable on higher-end headphones and DACs, not just adequate on built-in laptop speakers.
- **Seamless loop point:** Each 10-minute master must be engineered so it loops back-to-back with **no audible break, click, or phase discontinuity** at the seam — for pure generated tones (binaural, Solfeggio, planetary) this means the master must end on a zero-crossing/phase-aligned sample that matches its starting phase; for recorded content (Mozart K.448, vocal Vedic chant) this means a short crossfade (e.g., 1–3 sec) engineered into the loop point so the seam is inaudible.
- Binaural presets with a frequency **progression** (e.g., Sleep, Focus — see §3) must have their progression curve fully baked into the single 10-minute master; the loop then repeats that same 10-minute arc rather than re-running the progression from scratch on every loop (document this behavior to the user if it matters for a given mode, e.g., Sleep's progression settles within the first loop and then holds steady on subsequent loops).

### 5.2 Looping & Session Duration

- Every session is built from the relevant 10-minute lossless master (§5.1) seamlessly repeated to fill the user's selected duration.
- **Available loop durations (user-selectable):** 30 minutes, 1 hour, 90 minutes, 2 hours, and **Infinite** (loops until manually stopped).
- Non-infinite durations must **automatically stop playback** the moment the selected duration elapses — this should align to a loop boundary where practical so the session doesn't cut off mid-phrase (e.g., if 30 minutes doesn't land exactly on a 10-minute loop boundary, round up to the next full loop and fade out during the final loop rather than hard-cutting mid-loop).
- Mode-specific defaults from §3 (e.g., Sleep's 45–60 min, Power Nap's 10–20 min) map onto the nearest of the five standard durations above, or the custom/infinite option where noted (Sleep's "continue until stopped" maps to Infinite).
- Auto-fade-out (per §3's mode-specific fade settings) still applies in the final loop before auto-stop.

### 5.3 Audio Playback Controls

The now-playing screen must expose, at minimum:
- **Progress bar** showing position within the current session (reflecting total selected duration, not just the current 10-minute loop — e.g., a progress bar spanning the full 2-hour session, not resetting every 10 minutes).
- **Volume Up / Volume Down** controls (in addition to a draggable volume slider), each step adjustable independently of system volume.
- **Play / Pause / Stop** — Pause suspends playback in place (resumable from the same position); Stop ends the session entirely and resets progress.
- These controls must remain accessible and functional in both the main window and the full-screen fractal visualization mode (§5.7), e.g., via an auto-hiding overlay.

### 5.4 Audio Engine (technical implementation)

- Master audio files (§5.1) are generated via sample-accurate sine-wave synthesis (and, for recorded content, studio-quality capture/mastering) using `AVAudioEngine`/offline rendering (`AVAudioEngine` offline render mode or equivalent), then exported to the lossless format defined in §5.1 as build-time assets.
- Playback uses `AVAudioEngine` + `AVAudioPlayerNode` scheduling the lossless master buffer with seamless, gapless looping (e.g., via `AVAudioPlayerNode.scheduleBuffer(_:at:options:.loops,...)` or manual buffer rescheduling timed to the exact sample count) — no re-synthesis at playback time, so playback fidelity is bounded only by the master asset's lossless quality and the output hardware.
- Must support independent left/right channel frequency content for all binaural items (true stereo separation baked into the master file, not a pre-mixed/summed mono file).
- Must support fade-in on start and fade-out on stop/session-end (configurable duration, default 5–10 sec; longer for Sleep mode, e.g., 60–120 sec), applied at playback time as a gain envelope on top of the master buffer.
- Master volume control (0–100%), persisted between launches.
- Must detect and warn if output is not stereo/headphones are not likely in use (binaural beats do not work correctly over speakers or mono output) — best-effort detection via `AVAudioSession`/`CoreAudio` output route info; show a non-blocking banner, not a hard block.

### 5.5 Session / Playback Controls (behavioral summary)
- Play / Pause / Stop (see §5.3 for the control surface).
- Session timer: user-selectable from the five standard durations in §5.2, with visible countdown, built from the 10-minute lossless master per mode.
- "Infinite" option available for every mode, not just Sleep, though Sleep's default experience leans on it.
- Auto-fade-out triggers in the final loop of a timed session (configurable, mode-dependent default), followed by automatic stop.
- Background playback: audio must continue when the app window is not focused (standard macOS background audio behavior); consider optional menu-bar-only "mini mode."

### 5.6 Preset / Mode Selection UI
- Primary screen presents all modes from §3 grouped logically (e.g., "Rest," "Mind," "Energy") with the brainwave band and short description shown per mode.
- Selecting a mode shows: band name, Hz range, recommended session length, and a one-line scientific rationale (pulled from the preset's metadata).
- Favorites / recently used list.

### 5.7 Full-Screen Fractal Visualization (required v1 feature)

While any sound is playing — binaural mode, Solfeggio/planetary/Vedic layer, or Mozart K.448 — the app must offer a **full-screen mode that renders fractal visuals synced to the audio**, not just an optional ambient nicety.

- Entering full-screen switches to a fractal renderer (e.g., Julia set, Mandelbrot zoom, or similar iterative fractal) whose parameters (zoom rate, color palette shift, rotation/distortion amount) react in real time to the audio — driven by the beat frequency for binaural modes, and by amplitude/spectral analysis of the lossless master buffer for all categories, so the "sync" is audible-to-visual, not decorative/random.
- Must run smoothly (target 60fps) on typical MacBook integrated GPUs without audio glitching — fractal rendering runs on a separate thread/Metal pipeline from audio playback so visual load never competes with or delays the audio render path.
- Playback controls (§5.3) remain reachable via an auto-hiding overlay while in full-screen fractal mode; moving the mouse or pressing a key reveals them, then they fade out again.
- Exiting full-screen (Esc or a visible control) returns to the normal windowed UI without interrupting playback.
- A basic non-reactive breathing-pacer overlay (expand/contract shape on a timed cycle) remains an optional secondary layer for Meditation and Anxiety Relief modes, toggleable independently of the fractal visualization — this stays a nice-to-have, distinct from the now-required fractal mode.

### 5.8 Settings
- Master volume, default session length, fade durations, default loop duration (§5.2).
- Fractal visualization settings: default color palette, reactivity intensity, and an option to disable fractals entirely in favor of a plain dark screen (for users who find it distracting, especially for Sleep).
- Option to show/hide the headphone-detection warning.
- Launch-at-login toggle (optional, low priority).

### 5.9 Menu Bar Presence
- App should offer a menu bar icon with quick access to: play/pause, current mode, remaining time, and quick-switch to a different mode — allows use without the main window open.

---

## 6. Data Model

### 6.1 Preset structure (suggested)

```swift
struct BinauralPreset: Identifiable, Codable {
    let id: UUID
    let name: String                  // "Focus / Deep Work"
    let category: String              // "Mind", "Rest", "Energy"
    let band: BrainwaveBand           // enum: delta, theta, alpha, betaLow, betaHigh
    let carrierFrequencyHz: Double    // e.g., 300.0
    let beatStartHz: Double           // e.g., 14.0
    let beatTargetHz: Double          // e.g., 18.0 (equal to beatStartHz if no progression)
    let progressionDurationSec: Double // time to ramp from start to target; 0 = instant
    let defaultSessionLengthSec: Double
    let fadeInSec: Double
    let fadeOutSec: Double
    let rationale: String             // short user-facing scientific description
    let masterAudioAsset: AudioMasterAsset // the generated 10-min lossless master, per §5.1
}

enum BrainwaveBand: String, Codable {
    case delta, theta, alpha, betaLow, betaHigh, gamma
}

// Shared by every playable item in §3 and §3A — represents the single
// generated 10-minute lossless master recording that gets seamlessly looped.
struct AudioMasterAsset: Codable {
    let filePath: String           // bundled lossless file, e.g. .aiff/.wav/.flac/.alac
    let durationSec: Double        // must equal 600 (10 min) per §5.1
    let sampleRateHz: Int          // minimum 48000
    let bitDepth: Int              // minimum 24
    let loopCrossfadeMs: Double    // 0 for phase-aligned generated tones; >0 (e.g., 1000-3000) for recorded content
}

enum LoopDuration: String, Codable {
    case thirtyMinutes, oneHour, ninetyMinutes, twoHours, infinite
}

struct SolfeggioTone: Identifiable, Codable {
    let id: UUID
    let frequencyHz: Double        // e.g., 528.0
    let label: String              // "528 Hz"
    let claimedPurpose: String     // short traditional-claim text, from §3A.1.2
    let suggestedPresetIds: [UUID] // optional suggested pairings, from §3A.1.3
    let category: UnprovenCategory // .lackOfConclusiveProof
    let evidenceBasis: EvidenceBasis // .traditionalUnverified
    let masterAudioAsset: AudioMasterAsset // 10-min lossless master, per §5.1
}

struct MozartK448Session: Identifiable, Codable {
    let id: UUID
    let title: String               // "Mozart K.448 (Sonata for Two Pianos in D major)"
    let defaultSessionLengthSec: Double // ~600-900 (10-15 min)
    let loopEnabled: Bool
    let rationale: String           // short "real but overstated / narrow effect" text, from §3A.2
    let category: UnprovenCategory  // .lackOfConclusiveProof
    let evidenceBasis: EvidenceBasis // .weaklyReplicatedScience
    let masterAudioAsset: AudioMasterAsset // 10-min lossless master (rights-cleared recording), per §5.1/§3A.2.1
}

struct PlanetaryTone: Identifiable, Codable {
    let id: UUID
    let bodyName: String           // "Saturn"
    let frequencyHz: Double        // e.g., 147.85
    let associatedTheme: String    // short traditional-theme text, from §3A.3.1
    let category: UnprovenCategory // .lackOfConclusiveProof
    let evidenceBasis: EvidenceBasis // .mathBasedUnverifiedMeaning
    let masterAudioAsset: AudioMasterAsset // 10-min lossless master, per §5.1
}

struct VedicSound: Identifiable, Codable {
    let id: UUID
    let syllable: String            // "Lam"
    let chakra: String              // "Muladhara (Root)"
    let purpose: String             // EXACT user-facing copy, <=3 sentences, from §3A.4.1 — display verbatim
    let category: UnprovenCategory  // .lackOfConclusiveProof
    let evidenceBasis: EvidenceBasis // .traditionalUnverified
    let masterAudioAsset: AudioMasterAsset // 10-min lossless master, per §5.1/§3A.4.3
}

// Shared top-level marker for anything in the §3A category, so the UI can
// group and label these consistently and distinctly from BrainwaveBand-based presets.
enum UnprovenCategory: String, Codable {
    case lackOfConclusiveProof
}

// Secondary marker distinguishing *why* each §3A item is unverified — these
// are NOT evidentially equivalent to each other (see §3A.0 sub-labeling table),
// so the UI must render a different secondary label per case, not one blanket tag.
enum EvidenceBasis: String, Codable {
    case traditionalUnverified      // Solfeggio, Vedic Sounds: no physical/scientific derivation for the specific claimed effect
    case weaklyReplicatedScience    // Mozart K.448: real study, narrow effect, poorly replicated/overstated
    case mathBasedUnverifiedMeaning // Planetary/Cosmic Octave: real orbital-data calculation, unverified symbolic meaning
}
```

### 6.2 Persisted user data
- Last used mode, volume, favorites list, custom session-length overrides per mode.
- Last selected loop duration (§5.2: 30 min / 1 hr / 90 min / 2 hr / Infinite), globally and optionally per mode.
- Last used Solfeggio tone (if any) and its relative mix level per session.
- Last used Mozart K.448 session settings (loop on/off, custom length if overridden).
- Last used planetary tone (if any) and its relative mix level per session.
- Last used Vedic sound (if any) and its relative mix level per session.
- Fractal visualization preferences: enabled/disabled, color palette, reactivity intensity (§5.8).
- Use `UserDefaults` or a small local JSON/SQLite store — no backend required for v1.

---

## 7. Non-Functional Requirements

- **Performance:** Audio playback must have no audible glitches, clicks, or dropouts, including at every loop boundary (§5.1); CPU/GPU usage should remain low enough for the app to run for hours (e.g., overnight Sleep mode, including full-screen fractal rendering) without battery/thermal issues on a MacBook.
- **Lossless audio quality:** Every shipped master asset (§5.1) must be lossless — minimum 24-bit/48kHz, stored in WAV/AIFF/ALAC/FLAC — verified by checksum/format inspection as part of the build pipeline so no asset is accidentally re-encoded to a lossy format at any stage (export, packaging, or playback).
- **Seamless looping:** Every master's loop point must be verified to have no audible seam — tested both by ear and, where feasible, by automated waveform/phase continuity analysis at the loop boundary (zero-crossing alignment for generated tones; crossfade verification for recorded content).
- **Accuracy:** Generated frequencies must be verifiably accurate (test with a spectrum analyzer or unit test comparing FFT of output buffer against target Hz, tolerance ±0.1 Hz).
- **Reliability:** App must handle audio route changes gracefully (e.g., headphones unplugged mid-session) — pause or alert rather than crash.
- **Accessibility:** Standard macOS accessibility support (VoiceOver labels on controls, Dynamic Type where applicable); fractal visualization must be fully disableable for users sensitive to visual stimulation (see §5.8), consistent with the epilepsy caution in §9.

---

## 8. Technology Recommendation

- **Language/UI:** Swift + SwiftUI (native macOS, best audio-latency support via AVFoundation/AVAudioEngine, smallest footprint, best for background/menu-bar behavior).
- **Audio asset generation (build-time):** `AVAudioEngine` offline rendering (or a standalone Swift/Python synthesis script run once during development) to produce each 10-minute lossless master per §5.1 — sine-wave synthesis for binaural/Solfeggio/planetary tones, and licensed/recorded capture for Mozart K.448 and (if used) vocal Vedic chants.
- **Audio playback (runtime):** `AVAudioEngine` + `AVAudioPlayerNode` scheduling the pre-rendered lossless buffer with gapless looping — no real-time synthesis at playback time.
- **Fractal visualization:** Metal (preferred, for GPU-accelerated real-time fractal rendering at 60fps) or Core Image as a fallback, driven by an audio-analysis tap (amplitude/FFT) on the playback engine so visual parameters react to the actual audio in real time; rendered on a separate thread/pipeline from the audio render path per §7.
- **Minimum deployment target:** macOS 13.0 (Ventura) — enables modern SwiftUI + AVAudioEngine + Metal APIs; adjust down if broader compatibility is required.
- **Distribution:** NeuroTone ships through two channels:
  1. **Mac App Store** — requires an Apple Developer Program account, App Sandbox entitlements enabled from the start (not retrofitted later), App Store Connect listing (name: "NeuroTone"), screenshots, privacy manifest, and compliance with Apple's binaural/wellness-app content and disclaimer guidelines (tie into §9's disclaimer requirement). All lossless audio assets (§5.1) and the app binary must stay within App Store size/entitlement constraints — verify bundled asset size (10-minute lossless masters × ~38 line items) against App Store package limits during build.
  2. **Homebrew** — distributed as a Homebrew Cask (`brew install --cask neurotone`) pointing at a notarized, Developer ID–signed `.dmg`/`.app` build hosted on a release page (e.g., GitHub Releases). This build is independent of the App Store sandboxed build and does not require App Sandbox entitlements, but must still be notarized by Apple to run without Gatekeeper warnings. Maintain a Homebrew Cask formula (`neurotone.rb`) alongside the main repo, updated on each release with the new version and SHA-256 checksum.
  - Because the two channels have different entitlement/sandboxing requirements, structure the Xcode project with a shared core target (audio engine, fractal renderer, data model) and two thin app targets (App Store build vs. direct-distribution/Homebrew build) rather than maintaining two divergent codebases.

---

## 9. Required Disclaimer

The app must display a disclaimer (first-launch modal + accessible from Settings) stating that binaural beats are not a medical treatment, that the app does not diagnose or treat any condition, and that users with epilepsy, seizure disorders, or similar conditions should consult a doctor before use (some audio entrainment techniques are contraindicated for photosensitive/audio-sensitive epilepsy). The disclaimer must additionally state that everything grouped under "Lack of Conclusive Scientific Proof" (§3A) — Solfeggio frequencies, the Mozart K.448 ("Mozart Effect") session, planetary/Cosmic Octave tones, and Vedic sounds — is offered as either an unverified traditional/wellness/astrological/devotional feature or a scientific finding that has not robustly replicated, distinct from the binaural beat science described elsewhere in the app.

---

## 10. Acceptance Criteria (v1)

1. All 11 modes in §3 are selectable, each generating audibly distinct, correctly-pitched binaural output verified against target Hz values.
2. Play/Pause/Stop and session timer work reliably across at least a 60-minute continuous session with no audio artifacts.
3. Fade-in/out is smooth and audible as intended (no clicks).
4. Volume control and last-used settings persist across app relaunch.
5. Menu bar quick controls function independently of the main window.
6. Disclaimer is shown on first launch and accessible later, and includes the "Lack of Conclusive Scientific Proof" notice covering Solfeggio, Mozart K.448, planetary/Cosmic Octave tones, and Vedic sounds.
7. App correctly warns (non-blocking) when stereo/headphone output cannot be confirmed.
8. All 9 Solfeggio tones in §3A.1.2 are selectable as an optional secondary layer on top of any binaural mode, mix independently, and are grouped under the "Lack of Conclusive Scientific Proof" category in the UI.
9. Mozart K.448 is selectable as its own standalone session type (not mixed with binaural/Solfeggio layers), defaults to a 10–15 min session, and is grouped under the same "Lack of Conclusive Scientific Proof" category with its narrow/overstated-effect framing visible to the user.
10. All 11 planetary/solar/lunar tones in §3A.3.1 are selectable as an optional secondary layer (reusing the Solfeggio mixing pipeline), each displaying its Hz value and traditional theme, grouped under the same "Lack of Conclusive Scientific Proof" category and tagged with the distinct "Math-Based, Unverified Meaning" secondary label (not the same label used for Solfeggio). Orion and other constellation-based tones are confirmed absent from the build.
11. Solfeggio, Mozart K.448, planetary tones, and Vedic sounds each display their own distinct secondary evidence label per the §3A.0 sub-labeling table ("Traditional / Unverified," "Real Finding, Weakly Replicated / Overstated," "Math-Based, Unverified Meaning," and "Traditional Chant / Unverified," respectively) — no two sub-categories may share an identical secondary label.
12. All 6 Vedic bija sounds in §3A.4.1 are selectable (standalone or as an optional secondary layer), each displaying its exact pre-written `purpose` text verbatim, and each purpose string is independently verified to be 3 sentences or fewer.
13. Every line item across §3 and §3A (all 11 binaural modes, 9 Solfeggio tones, Mozart K.448, 11 planetary tones, 6 Vedic sounds) has a generated 10-minute master audio recording, stored losslessly (minimum 24-bit/48kHz, WAV/AIFF/ALAC/FLAC), verified by format/bit-depth inspection in the build pipeline.
14. Every master recording loops seamlessly with no audible click, gap, or phase discontinuity at the seam, confirmed by ear and, where feasible, by automated loop-boundary waveform analysis.
15. All five loop durations (30 min, 1 hr, 90 min, 2 hr, Infinite) are selectable for every mode, and non-infinite sessions automatically stop playback at (or just after, aligned to a loop boundary with fade-out) the selected duration.
16. The now-playing screen exposes a working progress bar (spanning the full selected session length, not resetting every 10-minute loop), Volume Up/Down controls, and Play/Pause/Stop — all functional both in the main window and in full-screen fractal mode via the auto-hiding overlay.
17. Full-screen fractal visualization is available for every playable item, renders at a smooth frame rate without introducing audio glitches, visibly reacts to the audio (beat frequency for binaural modes; amplitude/spectral content for all categories), and can be fully disabled in Settings.
18. NeuroTone builds successfully as both a sandboxed Mac App Store submission and a notarized, Developer ID–signed direct-distribution build installable via a Homebrew Cask (`brew install --cask neurotone`), from a shared core codebase per §8 — confirming the dual-distribution architecture doesn't require maintaining divergent audio/fractal/data-model code between the two targets.

---

## 11. Open Questions for Confirmation Before/During Build

- Should v1 ship with all 11 modes, or a reduced initial set (e.g., Sleep, Focus, Cheerfulness, Relaxation, Energy) with the rest added incrementally?
- App icon/branding for "NeuroTone" — not yet designed; needed for both the App Store listing and the Homebrew Cask build before either distribution channel can ship.
- Fractal visualization is now a required v1 feature (§5.7) rather than optional — confirm this doesn't push the timeline out more than acceptable, since Metal-based real-time audio-reactive rendering is non-trivial scope alongside the lossless asset-generation pipeline (§5.1).
- For recorded content requiring a human performance (Mozart K.448 per §3A.2.1, and optionally vocal Vedic chants per §3A.4.3) — confirm the specific source/licensing plan for each 10-minute master, since "Claude Code generates the audio" is straightforward for synthesized tones but needs a defined rights-cleared source or synthesized-approximation decision for these two items specifically.
- Given dual distribution (§8), confirm whether Mozart K.448's licensed recording (if a third-party performance is used rather than an original/public-domain rendition) carries terms compatible with **both** App Store redistribution and open redistribution via the Homebrew/GitHub Releases channel — a license cleared for one channel may not automatically cover the other.
- "NeuroTone" should be checked for trademark conflicts and Mac App Store name availability before the App Store Connect listing is created.
