# Pelada Manager · implementation record

Project: `PeladaPitch.xcodeproj` · shared scheme: `PeladaPitch`.
App target: `LumePitch`; WidgetKit extension: `ViraBoard`; QA target: `NiloChecks`.
Version 1.2.4 (1427), iOS/iPadOS 17.4+, universal iPhone and iPad. No packages or third-party frameworks.

## Product

- Local teams, team switching, player profiles, positions and shirt numbers; editing, archiving and restoring players.
- Planned matches with opponents or an open-game status, schedule, duration, capacity, venue and notes. Details can be edited before kickoff. Previous opponents can be selected again. Opponents are found by sharing the schedule with friends; there is no public directory or invented availability.
- Per-player RSVP, capacity checks, starters and bench. The organizer manages the roster; invited participants can identify their player and update their own response.
- Organizer-controlled match clock, pause/resume, goals, assists, opponent goals, undo, completion, reopening and deletion. A completed report freezes attendance. Season results, appearances, goals, assists and weekly streaks derive from reports rather than sample counters.
- Private CloudKit record hierarchies, invite creation and management via `UICloudSharingController`, opening/accepting invitations, private/shared database discovery, local outbox, paginated full-zone refresh and per-record conflict handling. Shared scores refresh every 15 seconds while active and on launch. Server throttles honor CloudKit retry-after intervals before further requests. Offline changes persist for later retry. Account changes do not mix team data.
- Chat submissions remain pending until organizer approval. Rejection/removal, immediate local report hiding, report resolution, local blocking and organizer removal of a CloudKit participant are implemented. These are private invited team rooms, not public feeds.
- Optional display name and Sign in with Apple profile. In-app deletion removes owned CloudKit zones or the participant's personal records and share membership, then clears the local profile, cached widget data, reminders, backup and prepared export. Cloud failures retain local data and show retry guidance.
- Three bundled São Paulo venue references with municipal sources, approximate proximity sorting with optional location and local custom venues for any city. No bookings, opening-hours feed or live availability claims.
- Calendar write-only creation, optional local reminders one day before games and when a lineup fills after an update. Denial leaves the match book usable.
- Small/medium/large widgets, accessory inline/circular/rectangular Lock Screen widgets, and an offline ActivityKit kickoff countdown with Dynamic Island presentations. Shared App Group cache, no widget networking. An in-app widget guide previews saved data.
- English, Brazilian Portuguese, Spanish, German, French and Italian; localized UI, privacy usage descriptions and store text. Original tactical-board icon, no ads, purchases, tracking or own backend.

A regular first launch has no team or fictional results. Test fixtures are DEBUG-only and require explicit `-qa-fixture`; they are not a data source or a release feature.

## Technical decisions

The supplied documents require one application target and mandatory WidgetKit support. A WidgetKit extension is therefore included as required by the Apple SDK; the QA bundle is a nonshipping test target. There are six handwritten Swift files in total, including tests.

For iOS 17.4+, calendar insertion uses `requestWriteOnlyAccessToEvents` and `NSCalendarsWriteOnlyAccessUsageDescription` rather than requesting access to unrelated events. The legacy calendar description remains localized as required by the specification.

Live Activities may run for at most eight hours. The app therefore permits starting the countdown only within eight hours of kickoff. It uses the system timer, not network updates. CloudKit shares are private and have Apple's 100-participant limit; private/shared storage uses the owner's iCloud quota. Sync errors, quota errors, revoked invitations and unavailable accounts retain local usability.

`remote-notification` and the Push entitlement are declared as requested. There is no outgoing notification server and no instant background score promise. All app reminders use `UNUserNotificationCenter`. Foreground CloudKit refresh does not depend on remote notifications.

App bundle: `com.peladamanager.app`; widget bundle: `com.peladamanager.app.board`.
Container: `iCloud.com.peladamanager.app`; App Group: `group.com.peladamanager.app`.

## Builds and QA

Build configurations: `Chalk` (debug) and `Field` (release).
Build outputs are isolated under `Artifacts/`, including DerivedData and result bundles. Source delivery excludes these caches.
The simulator build uses ad-hoc signing and `PELADA_CLOUD_PROVISIONED=NO` so that an unregistered CloudKit container cannot crash an otherwise usable offline QA build. A correctly provisioned app build uses the project default `YES`.

- `Artifacts/fieldmark-qa.log`: successful build-for-testing of app, extension and tests.
- `Artifacts/corrected-icon-archive.log`: successful device Release archive; unsigned and not submitted.
- `Artifacts/PeladaManager-Delivery.xcarchive`: device product.
- `QA/host-logic.log`: six model scenarios passed using the same assertions on the host.
- `QA/static-audit.json`: locale completeness, Swift count, source machine-path scan and cross-project UUID comparison.
- `QA/archive-audit.json`: archive machine-path scan and universal device-family check.
- `QA/<device>-<timestamp>/`: pool-managed foreground QA, test log, xcresult, exported attachments and persisted-data evidence.

Simulator runs must use the factory pool with the complete `QA/run.sh` script. The script uses `GF_SIMULATOR_UDID` for every device command and disables parallel testing. Evidence is copied out before the pool releases its disposable device. Existing simulators are never erased or renamed.

## Environment and release boundaries

CloudKit invitation, two-account sync, server conflicts, participant removal and cloud deletion require a developer-owned CloudKit container, deployed record schema, matching provisioning and signed-in iCloud test accounts. Those resources are not provisioned by this task. Source implements these paths; they must not be described as an authenticated end-to-end QA pass until tested with those resources.

The CloudKit schema contains `PitchTeam` and `PitchEntry`, each with a Bytes field named `envelope`; entries have a native `parent` reference to their team root. Enable sharing, register the exact App Group/container, deploy the schema to Production and sign both shipping targets with the publisher's team. Change the Push entitlement to the distribution environment when signing for distribution. No API key or custom server is needed.

The device archive is unsigned. It is a build artifact, not an installable or App Store-ready signed submission. The publisher must supply public privacy/support URLs and their actual support contact before store submission. In-app policy and private organizer reporting are present. Apple sign-in's local profile is deleted in the app; users can separately revoke the system authorization in Apple Account settings. No client secret or fabricated token-revocation server is shipped.

## Primary references checked

- [Apple: CloudKit shared records and invitations](https://developer.apple.com/documentation/cloudkit/shared-records)
- [Apple: CKFetchShareParticipantsOperation — 100 participants](https://developer.apple.com/documentation/cloudkit/ckfetchshareparticipantsoperation)
- [Apple: CKContainer and private storage quota](https://developer.apple.com/documentation/cloudkit/ckcontainer)
- [Apple: calendar access changes](https://developer.apple.com/documentation/technotes/tn3152-migrating-to-the-latest-calendar-access-levels)
- [Apple: Live Activity lifetime and offline timer constraints](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- [Apple: CloudKit throttles and retry-after intervals](https://developer.apple.com/documentation/technotes/tn3162-understanding-cloudkit-throttles)
- [Apple: required UserDefaults reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)

Input SHA-256: individual spec `4c8dc8d1ef0a8fc91f611873852f949b5cca4933d881e821e3ac5ba412421713`; common README `f0134d4bc1eab47d1b8d3e37be06fc510be0744a7dc17b95e258885e08ef7e93`.
