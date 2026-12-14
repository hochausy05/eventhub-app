# DEMO-08 implementation plan

**Date** 2026-12-14 · [Acceptance criteria](spec.md)

## Summary

1. Package EventHub Demo v0.1 for Android. Set the launcher label and demo version, keep the application ID and use the existing signing configuration for classroom use.
2. Run format checks on the app and tests, Flutter analysis and the entire test suite. Produce a universal release APK, verify signing, package metadata, assets and native libraries, and install it over the previous demo on the Pixel 10a emulator.
3. Rehearse the organizer and attendee journey in the installed build. Check that tickets survive restarting the app. Review code and documentation for discrepancies, fix defects affecting the demo and rerun affected checks.
4. Deliver a timed Vietnamese script and reproducible setup, build, and run instructions. Record observed results and platform limits.

## Technical context

Flutter 3.47.6, Dart 3.13.5, Android SDK, local repositories and an Android 17 x64 emulator. Keep Pub packages on the project drive on Windows. The build uses the repository's existing debug certificate in release mode.

## Constitution check

The work is scoped to DEMO-08. Demo data stays on the device and the presentation identifies every simulated operation. The acceptance checks follow [RULES.md](../../RULES.md).

## Project structure

- Android identity comes from `pubspec.yaml` and `android/app/src/main/AndroidManifest.xml`.
- The APK is generated under `build/app/outputs/flutter-apk/`.
- [Run instructions](../../README.md), [walkthrough](../../docs/demo_script.md), [scope](../../docs/demo_scope.md), and [verification record](../../CHANGELOG.md) form the handoff.
