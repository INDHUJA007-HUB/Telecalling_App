# AGENTS.md — MY CONNECT mobile (Flutter, Android first)

> Place this file at the repo root of `myconnect-mobile`. For Claude Code, copy it to `CLAUDE.md`.
> Read it fully before every task. Also read `contract/CONVENTIONS.md` and `contract/openapi.yaml`.

## 1. What we are building

MY CONNECT is a telecaller's daily workspace. An employee activates their account, signs in,
opens a lead assigned from the web app, places a real call, saves the outcome, and manages
callbacks. They also receive calls routed from a central inbound number and get a callback
task if they miss one.

**Calling model (do not change):** audio uses the phone's **native call screen**. The Flutter app
asks the backend to start the call, shows its status, shows CRM context, and opens the outcome
form. The backend asks Plivo to ring the employee's registered phone first, then connect the
customer. **Do not build a softphone, do not use WebRTC or a Plivo client SDK, do not build a
dialer.** iOS calling is out of scope for now.

**Out of scope for the app (web only):** branch setup, bulk lead import, telephony configuration,
recording playback, organization-wide reports. Never show recordings or recording links.

## 2. Tech stack (fixed — do not substitute)

| Concern | Package |
|---|---|
| Language/framework | Dart, Flutter (stable) |
| Navigation | `go_router` |
| State | `flutter_riverpod` (use `riverpod_annotation` only if the team already adopted codegen) |
| HTTP | `dio` |
| API client/models | Generated from `contract/openapi.yaml` (`openapi-generator`, `dart-dio`), kept in `lib/data/api/generated/` |
| Secure storage | `flutter_secure_storage` |
| Push | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Realtime | `pusher_channels_flutter` (Laravel Reverb speaks the Pusher protocol) |
| Local drafts | `shared_preferences` (non-sensitive form drafts only) |
| Tests | `flutter_test`, `mocktail` |
| Misc | `intl`, `uuid`, `freezed` only if already used |

Ask before adding any other dependency.

## 3. Project structure

```
lib/
  main.dart
  app/            router.dart, theme.dart, app.dart
  core/           env.dart, errors.dart, result.dart, formatters.dart, widgets/
  data/
    api/generated/        <- generated, never hand-edit
    api/dio_client.dart   <- base URL, auth interceptor, error mapping
    repositories/         <- interfaces + live + mock implementations
      auth_repository.dart / live_auth_repository.dart / mock_auth_repository.dart
      lead_repository.dart, call_repository.dart, followup_repository.dart, ...
    providers.dart        <- picks mock vs live from API_MODE
  features/
    auth/ today/ leads/ customer/ calls/ followups/ activity/ profile/ notifications/ inbound/
      (each: presentation/ + application/ (providers, controllers))
  services/       push_service.dart, realtime_service.dart, session_store.dart
test/
```

## 4. Architecture rules

1. **UI -> providers -> repository interface -> (live | mock).** Widgets never call Dio directly.
2. `API_MODE` selects the implementation: `--dart-define=API_MODE=mock|live` (default `mock`).
   `API_BASE` sets the base URL for `live`.
3. Mock repositories return realistic **synthetic** data and simulate the same errors as the
   contract (including `409 DISPOSITION_REQUIRED`, `403`, `422`, and slow responses).
4. Map all server errors into one `AppError` type using the contract's error codes.
5. The session token lives only in `flutter_secure_storage`. Never log tokens or phone numbers.
6. Show masked phone numbers exactly as the API returns them. Do not reconstruct numbers.
7. All timestamps arrive in UTC; convert to local (IST) only at the display layer.
8. Every screen handles loading, empty, error, and offline states.
9. Prefer small widgets, `const` constructors, and no business logic inside `build`.

## 5. Non-negotiable behaviors

- **Request ID:** generate a UUID `client_request_id` once per Call tap; reuse it on retry. Never
  create a second id for the same tap.
- **Pending outcome blocks calling.** On `409 DISPOSITION_REQUIRED`, open the outcome form for
  `error.details.pending_call_id`. Check `GET /calls?disposition=pending` on app start, on
  resume (`WidgetsBindingObserver`), and after reconnect.
- **Outcome form:** five dispositions (`interested`, `not_interested`, `converted`,
  `wrong_number`, `callback_requested`). `callback_requested` requires a date and time in the
  future. Save a local draft of the form and restore it after a connection failure or app kill.
  Delete the draft only after the server confirms the save.
- **Status vocabulary in the UI:** Connecting, Answered, Busy, Unanswered, Failed. Keep the
  technical call status separate from the business outcome.
- **Push payloads contain only `type` and `id`.** After any push, re-fetch via REST.
- **Realtime is optional.** The app must work correctly with REST polling plus push alone.
  When the app is closed, rely on FCM, not WebSockets.
- **Availability:** the user can set Available or Unavailable. Show "On a call" as read-only.
- The app never sends employee id, branch id, caller ID, or the calling endpoint. The server
  derives them from the token.

## 6. Commands

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # only if codegen is used
flutter analyze
flutter test
flutter run --dart-define=API_MODE=mock
flutter run --dart-define=API_MODE=live --dart-define=API_BASE=https://staging.example.com/api/v1
flutter build apk --release --dart-define=API_MODE=live --dart-define=API_BASE=https://staging.example.com/api/v1
flutter build appbundle --release --dart-define=API_MODE=live --dart-define=API_BASE=https://staging.example.com/api/v1
```

## 7. Security and secrets

- Never commit: `android/key.properties`, `*.jks`, `*.keystore`, `google-services.json` for
  production, any `.env` with real values. Add them to `.gitignore` in the first task.
- Never paste secrets into an AI chat. Use placeholders.
- Android permissions: `POST_NOTIFICATIONS` (Android 13+), `INTERNET`. Nothing else unless approved.

## 8. Definition of done (every task)

1. `flutter analyze` reports no issues.
2. `flutter test` passes; new logic has at least one test.
3. The feature works in `mock` mode, and in `live` mode once the backend endpoint exists.
4. No hard-coded strings that belong in the contract (enums, error codes).
5. Small, focused commit with a clear message.

## 9. Working agreement for the AI tool

- Work on **one prompt from PROMPTS.md at a time**. Do not implement later prompts early.
- If the contract is missing something, **stop and say so**; do not invent fields.
- Do not modify `contract/` files. Propose changes as text for a contract PR.
- Prefer minimal diffs. Do not reformat unrelated files.
- Explain any command you ask me to run and show how to verify the result.
- When unsure about Android/FCM behavior on a specific phone brand, say so and suggest a test.
