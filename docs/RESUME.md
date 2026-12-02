# NeuroTone — Restart Bookmark

**Saved:** 2026-12-02 · **Branch:** main · Spec: `binaural-beats-macos-spec.md` · Plan: `~/.claude/plans/calm-soaring-trinket.md`
Work was paused on request so the IDE extensions could be restarted. Nothing is mid-edit.

## Decisions made (don't re-ask)
- Bundle all lossless masters in the app (ALAC `.m4a`, 24-bit/48 kHz stereo, ~97 MB each; all 38 ≈ 3.6 GB, just under the App Store limit).
- Reduced first milestone: Sleep, Deep Relaxation, Focus, Cheerfulness, Energy. Other modes are data-only additions.
- Synthesized placeholders for Mozart K.448 and Vedic chants. The user supplies rights-cleared recordings later.
- Wireframes are HTML plus ASCII (`docs/wireframes/index.html`). The user approved them.
- The UI never uses the words "unverified" or "contested". Use **"Experimental"** (a test enforces this for evidence labels). The spec file itself still has the old wording. The user hasn't asked to change it.
- The user can choose System / Light / Dark theme (default Dark).

## Done (all committed except the last item)
| Milestone | State |
|---|---|
| M0 scaffold | `NeuroToneCore` SwiftPM package; XcodeGen `project.yml` → `NeuroTone-MAS` (sandboxed) and `NeuroTone-Direct` targets; both build |
| M1 audio | Phase-aligned master renderer; gapless looping player; session plan and fades; settings store; headphone detection; 5 masters rendered and verified (`Tools/render-masters`, `Tools/verify-masters`) |
| M1 UI | Library, session setup, now-playing, mini-player, menu bar popover, settings (theme/audio/visuals/about), first-launch disclaimer |
| M2 fractals | Metal Julia renderer, FFT analysis tap, full-screen overlay (auto-hides after 3 s), disable switch. Never flashes at the beat frequency (tested) |
| Extra: OM drone | Optional deep AUM drone (68.05 Hz, A→U→M 12 s cycle, same in both ears), togglable mid-session, own level slider. Off by default |
| Crash fix | `@Published` `didSet` self-assignment recursion (`volume`, `droneMix`) fixed; regression tests added |
| BUG-001 fix | Quit stops audio; window-close prompt; menu bar session indicator; new setting. **Built and unit-tested, uncommitted until this bookmark's commit, not verified by hand** (see `docs/BUGS.md`) |

26 unit tests pass (`cd NeuroToneCore && swift test`).

## How to run
```
cd NeuroToneCore && swift test
swift run -c release render-masters --out "$PWD/../Resources/Masters"   # all 5 modes + om-drone (git-ignored output)
swift run -c release verify-masters "$PWD/../Resources/Masters"
cd .. && xcodegen generate
xcodebuild -project NeuroTone.xcodeproj -scheme NeuroTone-Direct -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
```
Rebuild the app after rendering masters. They are bundled at build time. If the app is missing a master it renders it on first use into `~/Library/Application Support/NeuroTone/Masters`.
Stop stray audio: `pkill -x NeuroTone; pkill -x afplay`.

## Next steps
1. **Hand-verify BUG-001** with the checklist in `docs/BUGS.md`, then mark it fixed. Also hand-check the earlier visual items: themes, fractal preview and full screen, the drone toggle.
2. **User feedback pending:** how the OM drone sounds (level, timbre, buzziness) and how the visuals look.
3. **M3:** add the remaining 6 binaural modes (Power Nap, Meditation, Creativity, Calm Alertness, Anxiety Relief, Memory) to `Presets.json`, then render masters.
4. **M4:** the "Lack of Conclusive Scientific Proof" category: Solfeggio and planetary layers, Vedic (placeholder), K.448 (placeholder), explainer modal, distinct evidence badges. The model enums already exist.
5. **M5:** the size audit (full 38 ≈ 3.6 GB, so consider On-Demand Resources), notarized DMG, Homebrew cask, App Store checklist (icon, privacy manifest, trademark check).

## Known issues and open questions
- Sleep and Focus beats jump back to their start value at each 10-minute loop, because the progression is baked into the master (the spec requires this). Ask the user if they'd rather it settle and hold.
- The multi-hour thermal and CPU check with fractals on hasn't been done.
- The earlier launch smoke check was weak: it only confirmed the app started, with no interaction.
- Menu bar label refreshes at the session's 50 Hz tick. Consider throttling `elapsed` publishing if it costs CPU.
- Spec §5.4 says AVAudioSession, which doesn't exist on macOS. Route detection uses CoreAudio instead.
