# RESQNET App (Flutter)

Citizen app for sending emergency SOS reports. Reports are stored in Firebase Firestore and picked up
by the RESQNET Command Centre website, which verifies them and assigns rescue teams.

## Features
- Sign up / sign in (Firebase Authentication, Google sign-in, OTP screen)
- Send an SOS in a few steps: choose emergency type → confirm location (GPS or manual) → add details (severity, people affected, injured/trapped counts, assistance needed) → review and send
- My reports with status, report details and rescue-team tracking
- Disaster map, nearby hospitals, shelters, helplines and emergency-help screens (OpenStreetMap via `flutter_map`)
- Profile with emergency contacts, saved addresses, settings and privacy/permissions
- Notifications screen

## How it connects to the website
```
App ──writes──> Firestore: emergency_reports/{id}  (status: "Pending")
                    │
          website bridge reads Pending reports ──> verification, AI triage, dashboard
                    │
Website ──writes──> same document: status, assignedTeamName, statusHistory, assignment/current
```
Firestore project: `resqnet-fcea1`. The status values the website writes are
`Pending`, `Assigned`, `In Progress`, `Resolved` and `Rejected`.

## Tech stack
Flutter (Dart SDK ^3.12), `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in`,
`geolocator`, `flutter_map`, `latlong2`, `url_launcher`.

## Project structure
```
lib/
  main.dart
  core/theme/        app theme
  models/            emergency, report, user, notification, SOS draft
  services/          auth service
  screens/           auth, home, sos, reports, map, emergency_help, profile, notifications
  widgets/           shared UI components
android/ ios/ web/ windows/ linux/ macos/   platform folders
firebase.json
```

## Run the app
Requirements: Flutter SDK (Dart ^3.12), an Android/iOS device or emulator.

```bash
cd "RESQNET APP"
flutter pub get
flutter run
```

### Firebase setup
The app needs the Firebase config for project `resqnet-fcea1`:
- Android: `android/app/google-services.json`
- iOS: `ios/Runner/GoogleService-Info.plist`

For Google sign-in on Android, add your debug and release SHA-1/SHA-256 fingerprints in the Firebase console.
Location permission is required to attach GPS coordinates to a report.

### Build
```bash
flutter build apk --release
```

## Firestore data
| Collection | Contents |
|---|---|
| `users/{uid}` | profile; subcollections `emergency_contacts` and `saved_addresses` |
| `emergency_reports/{id}` | the SOS (type, severity, description, people affected, injured/trapped counts, required assistance, latitude/longitude, location source and accuracy, address, `status`, `userId`, `createdAt`) |
| `bridge_links/{reportId}` | written by the website bridge only; do not edit |

## Notes
- Do not commit Firebase service-account keys. Only the client config files above belong in the app.
- Make sure Firestore security rules let a signed-in user create and read only their own reports.
