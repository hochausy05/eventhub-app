# DEMO-07 implementation plan

**Date** 2026-12-10 · [Specification](spec.md)

## Summary

Polish Discovery, simulated checkout and ticket viewing, and the Organizer dashboard and edit form. Use the existing Flutter presentation, routing, and repository boundaries.

## Technical context

- Flutter 3.47.6 and Dart 3.13.5 or a compatible SDK, Material 3, Riverpod, and go_router.
- Local storage and fictional seed events. Android is the demo target.
- Use an overridable clock for deterministic widget tests. Preserve the stored event, booking, and ticket formats.

## Constitution check

The work is limited to DEMO-07. Vietnamese copy identifies simulated behavior. Verification covers formatting, static analysis, automated tests, and an Android launch. [Project rules](../../RULES.md)

## Implementation and ownership

| Area | Code | Verification |
| --- | --- | --- |
| Discovery and routing | `lib/features/discovery/presentation/`, `lib/app/router/app_router.dart`, shared clock and affected widgets | Filter reset, past-only and failed reads, standalone route recovery |
| Checkout and wallet | `lib/features/tickets/presentation/` | Availability loading/retry, successful booking, offline QR and empty wallet |
| Organizer | `lib/features/organizer/presentation/pages/` | Create or edit, booking statistics recovery, narrow layout |

Run the three workstreams in parallel once the clock interface is agreed. Integrate and run the full suite, launch on Android, and review the diff independently before recording completion. [Validation steps](quickstart.md) · [Tasks](tasks.md)
