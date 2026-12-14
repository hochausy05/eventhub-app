# Validate DEMO-07

Run `flutter pub get`, `flutter analyze`, and `flutter test` with a Flutter SDK that satisfies `pubspec.yaml`. To launch on Android, start an emulator and run `flutter run -d <device-id>`.

1. In **Khám phá**, search for a future event, apply a category filter, and clear the filters from an empty result.
2. Open event details, select a ticket, and confirm a simulated booking. Open **Vé của tôi** and view its QR preview.
3. Open **Ban tổ chức**, create and publish a demo event, book one ticket as an attendee, then check the Organizer totals.
4. At a narrow display size and larger font size, check that the controls and status messages remain reachable by scrolling.

The widget tests exercise local read failures and retry without changing emulator data.
