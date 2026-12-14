# DEMO-07 tasks

## Setup and foundation

- [x] T001 Install the Codex integration under `.agents/skills/` and configure Spec Kit under `.specify/`.
- [x] T002 Write `spec.md`, `plan.md`, and the demo verification guide `quickstart.md`.
- [x] T003 Expose the demo clock in `lib/core/providers/current_time_provider.dart`.

## US1. Discover an event

- [x] T004 [US1] Improve Discovery, event details and recoverable routes in `lib/features/discovery/presentation/` and `lib/app/router/app_router.dart`. Verify flow and recovery in `test/discovery_flow_test.dart`.

## US2. Book and view a demo ticket

- [x] T005 [P] [US2] Improve checkout, confirmation, wallet and QR in `lib/features/tickets/presentation/pages/`. Verify storage retry and QR fallback in `test/booking_flow_test.dart`.

## US3. Manage demo events

- [x] T006 [P] [US3] Keep organizer event actions usable during a booking-statistics failure and improve the edit form under `lib/features/organizer/presentation/pages/`. Verify recovery in `test/organizer_flow_test.dart`.

## Verification and review

- [x] T007 Run format, analysis, tests, and Android validation using `quickstart.md`.
- [x] T008 Review the combined diff and record verified outcomes in `TASK.md` and `CHANGELOG.md`.

T004 and T005 share the clock interface from T003. T006 is independent. T007 and T008 evaluate the combined build.
