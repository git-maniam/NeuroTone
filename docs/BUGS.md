# NeuroTone — Known Bugs

Status: `open` / `fixed`. Newest first.

## BUG-001 — Audio keeps playing after the window is closed (fix implemented, NOT yet verified by hand)

**Reported:** 2026-12-02 (manual testing, Direct debug build)

**Symptom:** Start a session, close the main window, and the sound continues. With no window and no obvious way to stop it, the user can't tell the app is still running.

**Likely cause (not yet confirmed):**
- The app has a `MenuBarExtra`, so closing the last window doesn't quit the process, and the audio engine keeps running. This is the "background playback" behavior from spec §5.5, but nothing tells the user the session is still active.
- `SessionController` has no teardown on quit. Nothing stops the engine on `applicationWillTerminate`.

**Expected behavior (proposed, confirm with the user):**
1. Closing the window while a session is playing asks: "Keep playing in the menu bar?" (Keep Playing / Stop & Close).
2. Quitting the app (⌘Q, Dock, menu bar Quit) always stops audio, with a short fade.
3. The menu bar icon clearly shows an active session (filled icon plus time remaining).
4. Optional setting: "Stop playback when the window closes".

**Fix sketch:**
- Add an `NSApplicationDelegateAdaptor` with `applicationWillTerminate` calling `session.stopNow()`.
- Add a window-close handler (`NSWindowDelegate.windowShouldClose`) that shows the prompt when `session.isActive`.
- Add a regression test for the stop-on-terminate path.

**Workaround:** use Quit from the menu bar icon, or `pkill -x NeuroTone`.

**Fix implemented (2026-12-02):**
- `AppDelegate`: Quit stops audio first (`applicationShouldTerminate` returns `.terminateLater` until the short stop ramp finishes), and `applicationWillTerminate` is a hard-stop fallback.
- `WindowCloseGuard` + `WindowClosePolicy`: closing the window during a session asks Keep Playing / Stop & Close / Cancel. A new setting "Stop playback when the window closes" skips the prompt.
- Menu bar icon is filled while a session is active and shows minutes remaining (∞ or ⏸). The menu has "Stop Session", and "Open NeuroTone" reopens the window (now a single `Window` scene with id `main`).
- Unit tests cover the close policy, the shutdown paths and the setting. Build and 26 tests pass.

**To verify by hand:** start a session → close the window (expect the prompt) → choose Keep Playing (sound continues, menu bar shows time) → reopen from the menu bar → close again and choose Stop & Close (sound stops) → ⌘Q during playback (sound stops, app quits). Also check that closing and reopening the window doesn't break the prompt, because the window-delegate wrapping is the riskiest part.

---

## BUG-003: Left panel blank on the Now Playing screen

**Status:** Fixed 2026-12-02 (verified by screenshot).

**Symptom:** While a session plays and Now Playing is selected, the sidebar shows no rows.

**Cause:** The Now Playing page was taller than the window (drone, tone layer and Full Screen controls). The split view took that height, so the sidebar's scroll area became 2448 pt tall and started 473 pt above the window, putting every row off screen.

**Fix:** The page now scrolls, so its height no longer drives the layout. The "Now Playing" row is always present and shows a short idle message when nothing plays.
