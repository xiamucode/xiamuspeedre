# Changelog

## Unreleased — UI and interaction stability

- Made the entire floating control panel draggable while preserving ordinary button taps.
- Kept the floating bubble and control panel positions independent; the bubble remains edge-snapped and the panel remembers its last position.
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
