# Changelog

## Unreleased — UI and interaction stability

- Rewrote the README to document current features, the virtual-clock logic, known limits, an on-device verification checklist, and the roadmap (including the decision not to hook additional time functions for now).
- Hook installation is now validated: if rebinding `gettimeofday` did not actually take effect, start fails with an error state (red status/bubble) instead of showing "running" while the multiplier does nothing, and a later start can retry.
- Fixed the overlay possibly staying hidden forever when the custom-speed alert could not be presented.
- The overlay now migrates to the current key window when it changes (multi-scene apps, popup windows) instead of staying in the first window.
- Speed presets are now 0.5 / 1 / 2 / 5 / 10 for one-tap selection, with the active preset highlighted.
- Double-tapping the bubble resets the speed to 1× (single-tap panel toggle stays instant; the bubble already shows the current multiplier).
- The panel now shows the virtual clock offset against real time (refreshed every second while open) with a "同步时钟" button that resynchronises the clock without stopping the multiplier.
- Bubble and panel positions are now session-only: restarting the game resets them to the default positions instead of restoring the last dragged spot. The saved speed still persists across restarts.
- The floating bubble now stays visible while the control panel is open; tap the bubble again to close the panel. Bubble and panel positions remain independent, and the bubble stays on top so it is always tappable.
- Stopping the speeder now resynchronises the virtual clock to real time, dropping the accumulated offset. Timestamps jump back to real wall-clock time after stopping instead of staying permanently ahead.
- After a long background/suspension gap, the virtual clock advances by the real elapsed time at 1× instead of falling behind; the multiplier then ramps back up.
- Fixed a possible crash when the host app calls `gettimeofday(NULL, &tz)`.
- Speed +/- steps are now symmetric around 1× (0.1 steps up to 2×, then larger steps); 1.1× minus now goes to 1.0× instead of 0.1×. Long-press stepping follows the same ladder.
- Made the entire floating control panel draggable while preserving ordinary button taps.
- Kept the floating bubble and control panel positions independent within a session; the bubble remains edge-snapped.
- Added 0.1× adjustment steps at or below 1×, a reset-to-1× control, and larger adjustment buttons.
- Added haptic feedback when the multiplier changes.
- Improved drag recognition for slow movement and made window-swizzle setup roll back if incomplete.
- Retry overlay installation when the app becomes active.
- Improved background pause and foreground speed restoration handling.
- Updated the README build instructions.

## v0.1.0 — Core Refactor (in progress)

- Added an Xcode project for the existing iOS dynamic-library target.
- Added a SpeedController facade to centralize lifecycle, validation, and UI-facing state.
- Preserved the existing Spade UI and legacy timing implementation while migration proceeds.
- Added a macOS GitHub Actions build workflow.

> A successful CI build does not establish device injection or runtime compatibility. Device and game testing are still required before treating this version as stable.
