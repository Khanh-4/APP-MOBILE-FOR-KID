# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository status

This is the final-project repo for the university course **CMP177 – Lập trình trên thiết bị di động** (Mobile Programming, Flutter). The Flutter project is scaffolded (package `kidtime`, Android + iOS, Android `minSdk 26`) The parent side runs on Firebase (Auth + Firestore: children, pair codes, rules); the child device reads its rules from Firestore and its home screen shows real minutes left (`ChildTodayProvider`). Current progress, next tasks per owner and known limits are in `docs/STATUS.md`: read it before picking work, and update it in the same PR that finishes a task. Course materials live in `LAP TRINH UNG DUNG DI DONG FLUTTER/` (gitignored: lecture PDFs Bài 1–8, the textbook, and the final-project briefs). **Topic:** an app for parents to manage children's screen time (one Flutter app, two roles: parent and child device; child side is Android-only because iOS Screen Time needs Apple entitlement approval). Team of 3. The full plan (features, module ownership, Firestore schema, timeline, risks, demo script) is in `docs/PLAN.md`. Design docs (drafts): `docs/01-requirements.md` (FR/NFR), `02-architecture.md`, `03-tech-stack.md` (incl. Android permissions), `04-data-model.md` (Firestore + rules), `05-native-bridge.md` (MethodChannel contract), `06-screens.md`, `decisions.md` (ADRs). Team workflow, commit convention and Definition of Done: `CONTRIBUTING.md`. Items marked **[CẦN CHỐT]** are not yet decided; don't treat them as final.

Course materials are in Vietnamese; the team works in Vietnamese. Some PDF filenames use Vietnamese characters that the Read tool may fail to resolve (Unicode normalization). If so, copy the file with a shell glob (e.g. `cp *VIDEO*.pdf <scratchpad>/`) and read the copy. `README.md` holds the run instructions and a feature status table the course requires; keep that table honest when features land.

## Code architecture

Feature-first layout; each folder has one owner (table in `docs/02-architecture.md` §3, enforced for review by `.github/CODEOWNERS`). The pattern every feature follows, shown end-to-end by the dashboard sample:

- `lib/data/repositories/*_repository.dart`: an `abstract interface class` exposing `Stream`s (to mirror Firestore `snapshots()`) and `Future` commands. `Firestore*Repository` is the real implementation (wired in `main.dart`); `Fake*Repository` is the in-memory one for tests (`fake_cloud_firestore` tests the Firestore ones). Fake streams use a `StreamController` with `onListen` and an `onCancel` that returns nothing: returning the `cancel()` Future makes `Stream.first` hang inside `testWidgets`.
- `lib/features/<feature>/*_provider.dart`: a `ChangeNotifier` that subscribes to the repository stream and exposes `isLoading` / `errorMessage` / data. Provider is the only state-management library (ADR-004).
- `lib/app.dart` is the single composition root: it receives repositories from `main.dart` and registers all providers with `MultiProvider`. Pick real or fake repositories only in `main.dart` (or the test).
- Models in `lib/data/models/` are immutable (`copyWith`, value equality) and follow field names in `docs/04-data-model.md`.
- Navigation: `Navigator` named routes in `lib/core/routes.dart` (go_router still [CẦN CHỐT]). Theme: `lib/core/theme/app_theme.dart`.
- Auth (FR-01): `AuthStateProvider` (global, in `app.dart`) wraps `AuthRepository` (`FirebaseAuthRepository` in `main.dart`, `FakeAuthRepository` in tests). Route `/parent` is `ParentGate`: login screen when signed out, otherwise `DashboardScreen` with a `ChildrenProvider` created for the signed-in uid. Anonymous users (child devices) are sent to the login screen too.
- Pairing (FR-03, `lib/features/pairing/`): parent creates `pairCodes/{code}` (`PairingRepository`), the child device signs in anonymously and claims it, the parent finishes with a batch that sets `deviceUid` on the child and deletes the code. `ChildPairingGate` wraps the child home: it stores the paired `childId` in `DeviceStore` (shared_preferences) and provides `PairedChild` to the child screens.
- Rules (FR-07/08, `lib/features/rules/`): `RulesRepository` reads/writes `children/{id}/rules/current` in the same map format as `Rules.fromMap` in `lib/domain/rule_engine.dart` (`ChildRules.toMap`). Security rules are in `firestore.rules` (deploy with `firebase deploy --only firestore:rules`).
- Requests (FR-11/12, `lib/features/requests/`): `RequestRepository` reads/writes `children/{id}/requests`; approving runs one transaction that marks the request and adds the minutes to `rules.bonus` (today, `yyyy-MM-dd`) or the package to `rules.approvedApps`. `RequestsProvider` (created in `ParentGate`) watches every child's pending requests; `RequestsButton` in the dashboard app bar shows the count and a snackbar for new ones. The child side sends through `ChildRequestSender` (registered above `MaterialApp`, gets `childId` from `DeviceStore`), which `ExtraTimeRequestForm` uses when no `onSubmitted` is given.
- Rules on the child device: the Kotlin `MonitorService` listens to `children/{id}` and `rules/current` itself (`FirestoreRules.kt`, merged by `CloudSync.deviceRules`, the Kotlin twin of `deviceRulesFrom`), so Pause works with the app closed. `ChildSync` in Dart still listens while the app is open; both save the same map.
- New apps (FR-12): `NewApps.kt` treats a non-system app missing from `MonitorPrefs.knownApps` (package names snapshotted on the service's first run; not install time, which a changed clock defeats) as new; `RuleEngine.decide(newApps:)` locks it with `new_app` until its package is in `rules.approvedApps`, and the service creates the `new_app` request itself (on `PACKAGE_ADDED`, or when it first locks).
- Permission events (FR-16): `PermissionEvents.kt` sends the incident log in `MonitorPrefs` to `children/{id}/events` as `permission_lost` / `permission_restored` with fixed ids (the device may only create events). On the parent side `ChildrenProvider` watches the events of paired children (`FirestoreParentNotifications`) and `ParentNotifications` shows them.
- PIN and fingerprint (FR-17, `lib/features/settings/`): the parent sets the PIN; `FirestorePinStore` saves only a PBKDF2 hash on `users/{uid}` and copies it to `children/{id}/rules/security`, which the child device reads. `ParentAccessGate` asks for the fingerprint on a new parent session (Android only).
- Location and SOS (FR-13/14, `lib/features/location/`): the child writes `location/current` and `events` (`sos`, `geofence_enter`, `geofence_exit`); the parent owns `geofences`. SOS waits a limited time for the server and throws `TimeoutException` when offline, while the Firestore write stays queued. `ChildSosButton` and `ChildLocationSharing` hold state in the child home, so keep their `ValueKey`s and don't put them in a lazy `ListView`: sharing would stop on Pause or scroll.
- Child home (FR-05): `ChildTodayProvider` (registered with `ChildSync` in `app.dart`) combines `ChildDeviceRepository.watchProfile` (name, `appNames`), the rules `ChildSync` last pushed to the service, and `NativeBridge.getUsageToday` every 30 s. `ChildToday.fromRules` must give the same minutes left as `RuleEngine.decide` (bonus counts toward app limits too).
- Parent usage (FR-06/15): `ChildrenProvider` keeps one `FirestoreDashboardUsage.watchDay` subscription per paired child (`usage/{day}` + `rules/current`; re-subscribes when the day changes). `LiveUsageReportScreen` gets its 14-day stream (`FirestoreUsageReport`) from `ChildrenProvider.reportLoaderFor`. Both turn on only with `FirestoreChildRepository` or when injected in tests.
- Role (FR-02): `DeviceStore` remembers the chosen role; `main.dart` passes it as `KidTimeApp.initialRole`, and `onGenerateInitialRoutes` opens only that screen (no role screen underneath). "Đổi vai trò" (login screen, QR scan screen) clears it. Google sign-in uses `google_sign_in` 7 + `signInWithCredential`; it needs the Google provider and each machine's SHA-1 in Firebase (README).
- The SDK constraint is `^3.13`, so the code uses newer Dart syntax such as private named initializing formals (`required this._repository`, passed as `repository:`) and `abstract interface class`.
- Empty folders with `.gitkeep` mark modules not started yet. `test/` mirrors `lib/`; mock with `mocktail`.

CI (`.github/workflows/ci.yml`) runs `dart format --set-exit-if-changed`, `flutter analyze` and `flutter test` on every PR; job `analyze-and-test` is a required check on protected `main`.

## Toolchain

Flutter SDK is installed at `/home/khanh/development/flutter` (on PATH). Environment is WSL2 on a Windows drive (`/mnt/d`), so file I/O and `flutter` commands are slower than on the Linux filesystem.

Commands (package name `kidtime`; Git workflow, branch naming and commit format are in `CONTRIBUTING.md`):

```bash
flutter pub get
flutter run
flutter test                                       # all tests
flutter test test/path/to/file_test.dart           # single file
flutter test --plain-name "test description"       # single test by name
flutter test --coverage                            # writes coverage/lcov.info
flutter analyze
dart format .
# Same checks as CI; run before pushing:
dart format --output=none --set-exit-if-changed . && flutter analyze && flutter test
```

## Hard constraints from the course (these affect grading)

Grading: 5 pts demo video, 1 pt Git, 1 pt report, 3 pts offline oral exam (vấn đáp).

- **Flutter is mandatory** for the frontend. Backend is expected to be Firebase or Supabase (the lectures in Bài 6 include sample apps: a Firestore chat and a "Mini Trello" on Supabase). A custom REST API (Spring Boot/.NET) is allowed but not recommended.
- **Use exactly one state-management approach** (Provider, BLoC, or GetX, as taught in Bài 7) consistently across the whole app. Examiners ask about it in the oral exam.
- **Modular by owner:** structure the app as ~4–5 independent feature modules so each team member owns one, commits to it, and can explain it in the oral exam. Avoid cross-module coupling that forces one person to touch everyone's code.
- **Git history is graded:** the repo must be public (or the lecturer must have access), show steady commits from every member over ≥ 3 weeks counted from the last class session, and include a README with run instructions.
- **No secrets in the repo:** API keys, `google-services.json`, `GoogleService-Info.plist`, payment keys, and tokens stay out of Git. Provide `.env.example` and setup instructions instead. Call AI models through a backend proxy (e.g. Firebase AI Logic / `firebase_ai`), never with an API key embedded in the app.
- **Demo-driven scope:** the video is ≤ 10 min (about 7–7.5 min of live demo). It needs 1–2 standout features beyond CRUD/login (realtime, maps, camera, AI, push notifications), real data from the backend, and one complete end-to-end flow. Seed demo accounts and sample data. Never show credentials on screen.
- **Report needs 8–15 features**, each with a screenshot and description, and each marked done or unfinished honestly. Don't present unfinished features as working.

The full requirements are in `LAP TRINH UNG DUNG DI DONG FLUTTER/`: `Gợi ý đề tài đồ án CMP177.pdf` (topic options with suggested packages and module splits), `YÊU CẦU NỘP BÁO CÁO ĐỒ ÁN CUỐI KỲ.pdf` (report format), and `HƯỚNG DẪN QUAY VIDEO BÁO CÁO ĐỒ ÁN.pdf` (video and Git rules).
