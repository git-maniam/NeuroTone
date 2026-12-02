# NeuroTone: restart bookmark

**Updated:** 2026-12-02 · **Branch:** main · Spec: `binaural-beats-macos-spec.md` · Board: GitHub Project #9 (git-maniam).

## Decisions made (don't re-ask)
- Bundle all lossless masters (ALAC `.m4a`, 24-bit/48 kHz stereo). Masters are git-ignored in `Resources/Masters/`, built into the app at build time. Rebuild the app after rendering.
- The UI never says "unverified" or "contested". Use **"Experimental"** (a test enforces it). The spec file still has the old wording.
- Theme: System / Light / Dark, default Dark.
- Steady tones (Solfeggio, planetary) are a real-time sine, not pre-rendered files, so any Hz is exact and loops without a seam.
- Mozart K.448 and the Vedic chants are synthesized placeholders until the user supplies rights-cleared recordings.
- Power Nap 9-minute progression, the wake-swell shape and Memory's 5-minute progression were confirmed by the user.

## State
| Area | State |
|---|---|
| Binaural modes | All 11 rendered and verified. Power Nap is a fixed 20 minutes with a wake swell |
| Visuals | Metal fractal, FFT-driven, full-screen overlay, never flashes at the beat |
| OM drone | Optional deep drone, softened (16 harmonics, steep roll-off) |
| Tone layer | Solfeggio (9) and planetary (12) under any binaural mode, level and fade independent |
| Experimental category | Sidebar section with evidence badges and a one-time explainer |
| Standalone tracks | Mozart K.448 and six Vedic sounds (`StandaloneTrack`). Optional quiet sea layer, separate level |
| Vedic voice | Mac speech voice (Rishi) stretched into a deep choir pad: `make-voice-chants`. Processed synthetic speech, not a person |
| Real recordings | `import-recording <track-id> <file>` turns any audio file into a seamless loop. Output in `~/Library/Application Support/NeuroTone/Recordings` wins over bundled masters |
| App icon | From `Resources/Icon/neurotone-app-icon.svg` into `App/Shared/Assets.xcassets` |
| Bugs | BUG-001 (audio after close) fixed, hand test pending. BUG-003 (blank sidebar) fixed |

## How to run
```
cd NeuroToneCore && swift test
swift build -c release --product render-masters   # build each tool on its own; a multi-product build can leave a stale binary
.build/release/render-masters --out ../Resources/Masters          # presets, drone, sea, Mozart, Vedic
.build/release/make-voice-chants --out ../Resources/Masters       # replaces the six Vedic masters with the voice version
.build/release/verify-masters ../Resources/Masters
cd .. && xcodegen generate && xcodebuild -scheme NeuroTone-MAS -configuration Debug -destination 'platform=macOS' build
```
Stop stray audio: `pkill -x NeuroTone`.

## Start here tomorrow
1. Open the app (`NeuroTone-MAS`), play Lam from Experimental → Vedic sounds and say what is wrong. The user disliked the first two versions. If the voice pad is still not right, the decision is real recordings: drop six files into `import-recording` (the user said "use real human recordings", then asked me to create them, which I can't).
2. Listen to the softened OM drone and the sea layer level.
3. Then pick from the board: breathing pacer (#33), Vedic as a layer under binaural modes, M5 distribution.

## Open
1. User verdict on the voice-based Vedic chants, the softened OM drone and the sea level.
2. Real chant recordings for the six Vedic sounds and K.448 (#52).
3. Sleep/Focus progression restarts every 10-minute loop (#34).
4. BUG-001 hand test, themes, fractal full screen.
5. M5 distribution: size audit, notarization, Homebrew cask, App Store listing. The Vedic masters are about 130 MB each.
