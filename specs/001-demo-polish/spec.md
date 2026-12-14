# EventHub DEMO-07

**Created** 2026-12-10

**Scope** Demo v0.1 UI polish, recovery states, responsiveness, and flow review

## User scenarios and testing

### US1. Discover an event (P1)

An attendee can find an upcoming event and open its details. Featured cards represent upcoming events. An empty catalog, past-only catalog, and filters with no matching upcoming events give different guidance. Search and category filters can be reset together. A failed read offers retry. A direct link to details supports returning to Discovery.

### US2. Book and view a demo ticket (P1)

An attendee can select one ticket type, reserve 1–4 tickets, open the wallet, and view each QR preview. Checkout distinguishes unavailable storage from sold-out inventory and lets the attendee retry. The empty wallet leads to Discovery. A saved ticket can display its QR when related event details are unavailable. Booking and QR screens describe their simulated purpose. Booking URLs opened without the information needed to draw the page lead to a usable screen.

### US3. Manage demo events (P2)

A demo organizer can still create or open events when booking statistics fail. The dashboard makes unavailable statistics clear and offers a retry. The edit form distinguishes an unavailable event from a temporary read failure. Selecting an illustration and using organizer actions works on narrow screens with larger text.

### Edge cases

- A listed event starts before the attendee reaches checkout.
- A ticket or event identifier is missing, or stored data cannot be read.
- A request finishes after the attendee leaves the page.
- Text wraps on small screens, including names entered by organizers.

## Requirements

- **FR-001** Discovery must distinguish loading, failure, no published events, no upcoming events, and filtered results.
- **FR-002** Checkout and wallet must provide actionable recovery. Existing booking quantity, availability, and local persistence rules apply.
- **FR-003** QR details must describe a preview and use stored ticket data when the event record cannot be loaded.
- **FR-004** Organizer event actions must remain usable when only simulated booking statistics are unavailable.
- **FR-005** A user must be able to reach the relevant action on a narrow display with large text.

## Success criteria

- **SC-001** Verify Discovery → details → booking → wallet → QR and organizer create/publish → Discovery → booking → updated dashboard.
- **SC-002** Verify representative empty, missing, and read-failure scenarios, including recovery where retry is offered.
- **SC-003** Exercise changed layouts on a 320 logical-pixel viewport at 1.5× text scale and launch the app on an Android emulator.

## Assumptions

The work is the next unchecked task in `TASK.md`. Demo workflows use fictional data and local storage. Packaging and the lecturer walkthrough are tracked under `DEMO-08`.
