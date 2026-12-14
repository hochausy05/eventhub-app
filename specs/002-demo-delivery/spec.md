# EventHub DEMO-08 delivery

**Created** 2026-12-14 · **Audience** Lecturer and student presenters

## User scenarios and testing

### US1. Install and review the demo (P1)

A reviewer opens the supplied Android package, launches EventHub, and can move between Discovery, My Tickets, and Organizer. An in-place update on a compatible installation preserves existing local tickets.

### US2. Demonstrate the complete journey (P1)

The presenter can follow a Vietnamese script lasting three to four minutes. They edit and publish an organizer draft, find it as an attendee, book two simulated tickets, compare QR previews, and explain the change in the organizer's totals.

### Edge cases

The eight sample events have fixed dates. The script must work after those dates, on repeated runs, and with a wallet that already contains tickets.

## Requirements

- **FR-001** Deliver one installable Android demo package with a recognizable launcher name, install instructions and a documented test target.
- **FR-002** Provide setup, presenter actions, narration, timing, expected totals and an alternative if the prepared event is unavailable.
- **FR-003** Explain local storage, demo roles, simulated booking, illustrative QR codes and the limits of verification.
- **FR-004** Review the delivered flows, run automated checks and record observed outcomes.

## Success criteria

- **SC-001** The supplied package installs and launches on the available Android emulator. Its signature and supported architectures are verified.
- **SC-002** Two 120,000 VND tickets yield two individual QR previews and a 240,000 VND increase in simulated revenue for the organizer.
- **SC-003** The script assigns 180–240 seconds to the live presentation and separates preparation from the talk.
- **SC-004** Static analysis, format checks and the full test suite pass. Any remaining limitations are documented.

## Assumptions

The package is for classroom review. All event changes, orders, and tickets belong to the current device. The next development phase depends on lecturer feedback.
