# Implementation decisions

- Use the event start cutoff for upcoming and featured results. The app uses device time, and tests control it with a Riverpod override. This keeps the eight fictional event dates stable.
- Preserve the ticket QR when the optional event record fails to load. The stored ticket supplies the payload and can be displayed offline.
- Keep Organizer event management visible during a booking-statistics failure. Event records and booking statistics load independently.
