# Demo UI behavior

| Entry point | Expected recovery |
| --- | --- |
| Discovery | Retry failed reads, clear empty filters, and explain when there are no upcoming events |
| Event details | Show missing or failed states and provide a way back to Discovery |
| Standalone checkout or confirmation URL | Recover to Discovery or the ticket wallet if route arguments are absent |
| Ticket wallet and details | Offer an entry to Discovery from an empty wallet. Distinguish missing tickets from a failed read |
| Organizer | Keep the event list and create action usable when booking statistics fail |
