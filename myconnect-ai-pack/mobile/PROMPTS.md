# Member A — Flutter prompts (M0 to M16)

How to use: open a **fresh AI session** for each prompt, with `AGENTS.md` loaded. Paste the prompt
text from the box. Check "Done when" before moving on. Commit after each prompt.

Legend: **Human** = something you must do yourself (accounts, phone, keys).

---

## M0 — Environment and scaffold

**Prerequisite:** none. **Human:** install Flutter stable, add it to PATH, connect a physical Android phone with USB debugging.

```text
Read AGENTS.md. Create the Flutter project for MY CONNECT.
1. Run (and tell me to run, if you cannot) `flutter doctor -v`, `flutter doctor --android-licenses`, `flutter devices`, and help me fix any problem.
2. `flutter create --org com.yourorg --project-name myconnect --platforms=android .` (ask me for the real org name first; this becomes the permanent package name).
3. Add dependencies from AGENTS.md section 2 only: go_router, flutter_riverpod, dio, flutter_secure_storage, firebase_core, firebase_messaging, flutter_local_notifications, pusher_channels_flutter, shared_preferences, intl, uuid, mocktail (dev).
4. Create the folder structure from AGENTS.md section 3 with placeholder files.
5. Add `lib/core/env.dart` reading API_MODE (default mock) and API_BASE from String.fromEnvironment.
6. Update .gitignore for key.properties, *.jks, *.keystore, .env, build/.
7. Show a "MY CONNECT" home screen so the app runs.
```

**Done when:** `flutter analyze` is clean and the app runs on the physical phone.

---

## M1 — Signing and first signed APK (do this in week 1)

**Prerequisite:** M0. **Human:** run `keytool` yourself and store passwords in a password manager.

```text
Read AGENTS.md. Set up Android release signing.
1. Give me the exact keytool command to create `upload-keystore.jks` OUTSIDE the repo (I will run it; do not ask for my passwords).
2. Create `android/key.properties.example` with placeholder values and add the real file to .gitignore.
3. Edit android/app/build.gradle(.kts) to read key.properties and define a release signingConfig. Keep a safe fallback so debug builds still work if key.properties is missing.
4. Set applicationId to the package name already chosen. Set versionName 0.1.0 and versionCode 1 in pubspec.yaml.
5. Add `<uses-permission android:name="android.permission.INTERNET"/>` to the main manifest.
6. Explain how to build with `flutter build apk --release` and how to verify the APK is signed (apksigner verify).
```

**Done when:** a signed release APK installs on the phone. **Back up the keystore in two places.**

---

## M2 — Generated API client, repository interfaces, mock mode

**Prerequisite:** M0; `contract/openapi.yaml` present.

```text
Read AGENTS.md, contract/CONVENTIONS.md, contract/openapi.yaml.
1. Generate a Dart Dio client from the OpenAPI file into lib/data/api/generated/ (use openapi-generator with the dart-dio generator; give me the exact command and any build_runner step). Do not hand-edit generated files.
2. Create repository interfaces in lib/data/repositories/: AuthRepository, ProfileRepository, LeadRepository, CustomerRepository, CallRepository, FollowUpRepository, ActivityRepository, DeviceRepository.
3. Create a MockXRepository for each, returning realistic SYNTHETIC data (Indian names, masked phones, 2 branches' worth of leads is not needed — one branch is fine). The mock CallRepository must simulate: connecting -> answered -> ended with disposition_required=true; a 409 DISPOSITION_REQUIRED if a pending call exists; idempotent behaviour for a repeated client_request_id.
4. Create lib/data/dio_client.dart with base URL from env, a bearer-token interceptor (token read from a SessionStore interface), and an interceptor mapping the contract's error envelope to an AppError(code, message, details).
5. Create lib/data/providers.dart that chooses mock or live per API_MODE.
6. Add unit tests for the mock CallRepository (409 rule and request-id idempotency).
```

**Done when:** `flutter test` passes and `API_MODE=mock` compiles. Live implementations can be thin wrappers over the generated client, added as each feature is built.

---

## M3 — Activation, sign-in, session

**Prerequisite:** M2.

```text
Read AGENTS.md. Implement authentication with go_router and Riverpod.
1. Screens: Activation (employee identifier, one-time activation code, new password with confirmation) and Sign-in. Validate inputs client-side; show server VALIDATION_FAILED messages per field.
2. SessionStore backed by flutter_secure_storage (token + minimal profile id). Never log it.
3. An auth state provider with states: unknown (splash), signedOut, signedIn. Restore the session on startup by calling GET /me; on 401 clear the session.
4. go_router redirect guard: signedOut users only reach /activate and /login.
5. Logout calls POST /auth/logout then clears storage (and later removes the FCM token).
6. Widget tests for the login form validation and the redirect guard.
```

**Done when:** you can activate, sign in, kill the app, reopen, and stay signed in (mock mode), and the live repository exists for `/auth/*`.

---

## M4 — App shell and profile

**Prerequisite:** M3.

```text
Read AGENTS.md. Build the app shell.
1. go_router StatefulShellRoute with four tabs: Today, My Leads, Follow-ups, Activity (bottom navigation). Profile opens from a header avatar button.
2. A simple Material 3 theme (light and dark) in app/theme.dart with clear status colors for Connecting/Answered/Busy/Unanswered/Failed.
3. Profile screen: name, branch, team, extension, registered calling number (shown as given), availability toggle (Available/Unavailable) calling PATCH /me/availability. Show "On a call" as read-only when the profile says on_a_call. Include Sign out.
4. Reusable widgets in core/widgets: LoadingView, ErrorView with retry, EmptyView, StatusChip.
```

**Done when:** tabs and profile work in mock mode; availability toggle updates the profile provider.

---

## M5 — Today screen

**Prerequisite:** M4.

```text
Read AGENTS.md. Build the Today tab using GET /me/today.
1. Sections in this order: Pending outcome (prominent banner/card at the top, red/orange, tap opens the outcome form route /calls/:id/outcome), Assigned leads, Callbacks due today, Overdue follow-ups.
2. Each item opens its record (lead detail or follow-up detail).
3. Pull to refresh. Refresh automatically when the app resumes.
4. Empty and error states for each section.
5. Provider tests with the mock repository, including the pending-outcome-first rule.
```

**Done when:** the pending outcome is the most prominent element whenever it exists.

---

## M6 — My Leads, lead detail, customer profile and timeline

**Prerequisite:** M4.

```text
Read AGENTS.md. Build My Leads and the customer context.
1. My Leads: search box (debounced 400 ms) and a status filter (LeadStatus values); cursor pagination with infinite scroll (limit 20). Each row shows customer name, masked phone, status chip, next action and time.
2. Lead detail: current status, next action, source, notes, and a prominent Call button. Show the customer's permitted contact details.
3. Customer profile with a timeline (GET /customers/{id}/interactions, paginated): previous calls (technical status + disposition), notes, status changes and scheduled follow-ups, newest first.
4. Handle 403/404 by showing "This record is not available" with a back button.
5. Tests for pagination and the 403 case in mock mode.
```

**Done when:** you can search, filter, open a lead, and read the full timeline.

---

## M7 — Outbound calling and call status

**Prerequisite:** M6.

```text
Read AGENTS.md, especially section 5.
1. A CallController (Riverpod) with states: idle, requesting, connecting, answered, busy, unanswered, failed, ended(needsOutcome).
2. Tapping Call on a lead (or manual dial from the Activity tab, a phone field validated as E.164 with +91 helper) creates a client_request_id ONCE and calls POST /calls. If the response is lost or times out, retry with the SAME id. 200 means the call already exists; 201 means newly created.
3. Call status screen: big status text, customer name, elapsed timer. Poll GET /calls/{id} every 2 seconds while connecting/answered and stop on a terminal status. (Realtime updates are added later.)
4. When the employee's own phone rings, the native call screen takes over; when they return to the app, resume polling and show the current status.
5. On status ended with disposition_required=true navigate to the outcome form. On busy/unanswered/failed show the result with a "Try again" and "Back" option (no outcome form).
6. On 409 DISPOSITION_REQUIRED open the outcome form for details.pending_call_id. On 409 EMPLOYEE_BUSY show a clear message.
7. Unit tests: request-id reuse on retry, 409 routing, terminal states stop polling.
```

**Done when (mock):** every status path works; a second tap during a pending outcome opens the outcome form.

---

## M8 — Outcome form and pending recovery

**Prerequisite:** M7.

```text
Read AGENTS.md.
1. Outcome form at /calls/:id/outcome: radio list of the five dispositions, notes field (max 2000), and a date-time picker shown and REQUIRED only for callback_requested (must be in the future). Save calls PUT /calls/{id}/disposition.
2. Draft persistence: store the form state (disposition, notes, callback time) in shared_preferences keyed by call id on every change; restore on open; delete only after a successful save.
3. If saving fails because of a connection problem, keep the form open with a "Saved on this phone, will retry" message and a Retry button. Never lose input.
4. Pending recovery: a PendingOutcomeController checks GET /calls?disposition=pending on app start, on resume (WidgetsBindingObserver) and on network reconnect; if found, show the Today banner and, when the app was resumed after a call, open the form.
5. After a successful save: navigate back, refresh Today, My Leads and Follow-ups, and show a confirmation.
6. Tests: callback time required rule, draft restore, no draft deletion on failure.
```

**Done when:** you can kill the app mid-form, reopen it, and find your input and the pending outcome.

---

## M9 — Follow-ups

**Prerequisite:** M6.

```text
Read AGENTS.md. Build the Follow-ups tab and detail.
1. List grouped by Overdue, Today, Upcoming, with the status filter and cursor pagination.
2. Detail screen: reason (callback requested, missed call, scheduled, manual), due time, notes, related lead/customer (open if present), or the callback number for unmatched callers (masked as given).
3. Actions: Call back (POST /calls with follow_up_id and a client_request_id created once per tap; the server resolves the number, so never try to reconstruct a masked phone), Complete (PATCH action=complete), Reschedule (date-time picker, PATCH action=reschedule with due_at).
4. A 409 DISPOSITION_REQUIRED from a call-back opens the outcome form.
5. Tests for complete and reschedule in mock mode.
```

**Done when:** you can open an overdue task, call back, complete it, and reschedule another.

---

## M10 — Push notifications (FCM)

**Prerequisite:** M4. **Human:** create the Firebase project, add the Android app (your package name), download `google-services.json` into `android/app/`. Share the *service account* key only with Member B, privately.

```text
Read AGENTS.md and contract/CONVENTIONS.md section 5.
1. Wire Firebase (google-services plugin in Gradle, firebase_core init in main()).
2. Request POST_NOTIFICATIONS on Android 13+ with a clear explanation screen (not at first launch; after sign-in).
3. Register the FCM token with POST /me/devices after login and on token refresh; remove it on logout (DELETE /me/devices?fcm_token=...).
4. A top-level background handler (@pragma('vm:entry-point')) for data-only messages that shows a local notification with a title chosen by `type`. The payload has ONLY type and id: never expect names or phone numbers in it.
5. Notification taps (foreground, background and terminated) route by type: lead_assigned -> lead detail, follow_up_due and missed_call -> follow-up detail, pending_outcome -> outcome form, inbound_call -> inbound alert. Always re-fetch data via REST after opening.
6. Create an Android notification channel (high importance) for call alerts.
7. Explain how to send a test data message from the Firebase console and how to verify all three app states.
```

**Done when:** a Firebase-console test message opens the right screen from foreground, background and killed states on the physical phone.

---

## M11 — Realtime with Reverb (optional; skip if short on time)

**Prerequisite:** M7 and the backend broadcasting auth endpoint (B10).

```text
Read AGENTS.md and contract/CONVENTIONS.md section 6.
1. A RealtimeService using pusher_channels_flutter pointing to the Reverb host/port from env (API_MODE=live only; a no-op in mock).
2. Subscribe to private-employee.{userId}; authorize via POST /broadcasting/auth with the bearer token.
3. On events call.updated, call.disposition_required, follow_up.changed, lead.assigned, inbound.alert: invalidate the matching providers so data is re-fetched through REST (events carry only an id).
4. Handle reconnects with backoff, and re-sync (refetch Today and pending outcome) after every reconnect.
5. Disconnect on logout and when the app goes to background.
6. Keep REST polling as a fallback; the app must still work if the socket fails.
```

**Done when:** a status change on the server updates the call status screen without waiting for the poll.

---

## M12 — Activity tab

**Prerequisite:** M4.

```text
Read AGENTS.md. Build the Activity tab.
1. Range selector (today / week / month) calling GET /me/activity?range=.
2. Four count cards: outbound calls, answered calls, completed follow-ups, conversions. Show them exactly as returned; do not recompute.
3. Recent call history list with technical status chip and disposition (if any), opening the lead/customer.
4. A "Manual call" floating button that opens a dial dialog (E.164 validated) using the same CallController from M7.
```

**Done when:** counts match the mock data and manual call works.

---

## M13 — Inbound alert screen

**Prerequisite:** M10.

```text
Read AGENTS.md. Build the inbound-call CRM alert.
1. When a push of type inbound_call arrives, show a high-importance notification. Opening it routes to /inbound/:callId.
2. The screen fetches GET /calls/{id}. If a customer is returned (the API only includes one when the employee has access), show name, masked phone, status, last interaction and open-customer button. Otherwise show a large "Unknown caller".
3. The native phone UI handles the audio; this screen only gives context. After the call ends and disposition_required is true, route to the outcome form.
4. Missed inbound calls arrive as missed_call pushes pointing to a follow-up; open the follow-up detail.
5. Tests for matched and unknown caller rendering in mock mode.
```

**Done when:** matched and unknown caller cases both render correctly.

---

## M14 — Switch to the live backend

**Prerequisite:** Sync point 1 reached (backend staging up). **Human:** do this together with Member B.

```text
Read AGENTS.md. Implement the live repositories using the generated client for every repository interface, and run the app with API_MODE=live against the staging URL I give you.
1. Handle each contract error code (401 -> sign out, 403/404 -> "not available", 409 -> outcome form or busy message, 422 -> field errors, 429 -> retry-after message, 5xx and network errors -> retry UI).
2. Add a debug-only banner showing the API base URL and mode.
3. Report any difference between the live responses and openapi.yaml as a list I can send to Member B or turn into a contract PR. Do not change the contract yourself.
4. Do not weaken validation to work around a backend bug.
```

**Done when:** the lead -> call -> outcome -> follow-up flow works end to end on staging.

---

## M15 — Quality pass and tests

**Prerequisite:** M14.

```text
Read AGENTS.md. Prepare for release.
1. Run flutter analyze and fix every issue.
2. Add or complete tests: request-id idempotency, 409 handling, outcome validation, draft restore, redirect guard, pending recovery on resume. Run flutter test.
3. Review for: logging of tokens or phone numbers (remove), hard-coded URLs (move to env), missing loading/empty/error states, accessibility labels on main actions, large text support.
4. Add a README section "Run, test, build" with the exact commands.
5. Report anything you could not verify without a physical device (background FCM on specific brands, battery optimization) as a manual test list.
```

**Done when:** analyze and tests are clean, and a manual device-test list exists.

---

## M16 — Release build and distribution

**Prerequisite:** M1, M15. **Human:** hosting and any Play Console steps.

```text
Read AGENTS.md. Produce and distribute the release.
1. Set the version (e.g. 1.0.0+1) and build the staging release APK with the live dart-defines. Show how to verify the signature and check the file size.
2. Write INSTALL.md for testers: how to allow installing from the browser or file manager, install steps with screenshots placeholders, how to enable notifications, battery optimization guidance for Xiaomi, Oppo, Vivo and Samsung phones, and who to contact.
3. Give me two distribution options with exact steps: (a) Firebase App Distribution (tester group, email invites), and (b) a team-controlled link (S3 or CloudFront upload with a short page). I will perform the uploads.
4. Build an app bundle (flutter build appbundle) for Google Play internal testing and explain Play App Signing enrollment and the upload key.
5. Remind me of Google's developer-verification registration for the package name and the signing key.
```

**Done when:** a teammate installs the APK from the link on a second phone without your development machine.

---

## Appendix — recovery prompts

**A build error:**
```text
Here is the full output of the failing command (pasted below). Find the root cause, explain it in two sentences, and give the smallest fix. Do not change unrelated files.
```

**A test failure:**
```text
This test fails with the output below. Decide whether the test or the code is wrong, justify it from AGENTS.md and the contract, and fix only the wrong one.
```

**Contract mismatch:**
```text
The backend returned the response below but openapi.yaml says something else. List each difference and propose a contract PR text or a mapping layer. Do not silently adapt the app.
```
