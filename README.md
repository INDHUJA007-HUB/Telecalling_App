# MY CONNECT Mobile

Flutter mobile client for the MY CONNECT telecaller workspace.

## Run, test, build

```bash
# Install packages
flutter pub get

# Regenerate API client only when contract/openapi.yaml changes
dart run build_runner build --delete-conflicting-outputs

# Static analysis and unit/widget tests
flutter analyze
flutter test

# Run in mock mode (default)
flutter run --dart-define=API_MODE=mock

# Recommended: copy env/dev.example.json -> env/dev.json (gitignored) and run live
flutter run -d <id> --dart-define-from-file=env/dev.json

# Or pass flags inline against live backend (API_BASE MUST end with /api/v1)
flutter run --dart-define=API_MODE=live --dart-define=API_BASE=https://your-api-host/api/v1

# Copy env/prod.example.json -> env/prod.json (gitignored) with real HTTPS/WSS values, then build signed release APK
flutter build apk --release \
  --dart-define-from-file=env/prod.json

# Verify APK signature and size
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
ls -lh build/app/outputs/flutter-apk/app-release.apk

# Build Android App Bundle (.aab) for Google Play internal testing
flutter build appbundle --release \
  --dart-define-from-file=env/prod.json
```

### Base URL & Environment Rule (`API_BASE`)

- Single config source: [`AppConfig`](lib/core/config/app_config.dart) reads these compile-time keys (names only):
  - `API_MODE` (`mock` or `live`)
  - `API_BASE`
  - `REVERB_HOST`
  - `REVERB_PORT`
  - `REVERB_APP_KEY`
  - `REVERB_TLS` (`true` or `false`)
  - `ENABLE_DOCUMENTS` (`false` default in `live` mode; always enabled in `mock` mode)
- **`API_BASE` path rule:** Laravel mounts `routes/api.php` at `/api` and prefixes every route with `v1` (`Route::prefix('v1')`), so **`API_BASE` must end with `/api/v1`** (for example `http://10.0.2.2:8088/api/v1` on the Android emulator, `http://<LAN_IP>:8088/api/v1` on a physical phone, or `https://<host>/api/v1` in production).
- Reverb channel auth (`/broadcasting/auth`) automatically derives the origin root from `API_BASE`.
- **Fail-fast in `API_MODE=live`:** If `API_BASE` is empty, still contains a placeholder, or does not end with `/api/v1`, the app halts at startup with an explicit configuration error screen instead of silently falling back to a default host or mock data.

### FCM Push Notification Payload & Routing

- **Android notification channel:** `myconnect_calls` (`Calls & Follow-ups`, `Importance.max`).
- **Expected backend FCM payload (data-only, high priority):**
  ```json
  {
    "type": "lead_assigned | follow_up_due | missed_call | pending_outcome | inbound_call",
    "id": "<string record id>"
  }
  ```
  If a `notification` block (`title` / `body`) is also present alongside `data`, the app displays the notification text while still reading `data.type` and `data.id` on tap across foreground, background, and terminated launches.
- **Tap routes (always invalidate/refetch REST data):**
  - `lead_assigned` -> `/leads/{id}`
  - `follow_up_due` -> `/follow-ups/{id}`
  - `missed_call` -> `/follow-ups/{id}`
  - `pending_outcome` -> `/calls/{id}/outcome`
  - `inbound_call` -> `/inbound/{id}`
- **Token lifecycle & hygiene:** Tokens register via `POST /me/devices` (`{ fcm_token, platform }`), re-register on `onTokenRefresh`, and remove via `DELETE /me/devices?fcm_token=...` **before** clearing the session on logout (or best-effort on `401`). Debug logs print only token length and first 6 characters.

## Manual device-test checklist (physical Android phone)

Items that cannot be verified in unit/widget tests without a physical device and live Firebase/Plivo backend:

1. **FCM Push in all 3 app states** (`android/app/google-services.json` required):
   - Foreground, background, and killed/terminated delivery of data-only messages (`lead_assigned`, `follow_up_due`, `missed_call`, `pending_outcome`, `inbound_call`).
   - Verify notification tap opens the target screen and re-fetches via REST.
2. **Android 13+ notification permission & OEM battery optimization**:
   - Confirm `POST_NOTIFICATIONS` prompt appears once after sign-in.
   - Verify background notifications on Xiaomi/MIUI, Oppo/ColorOS, Vivo/FuntouchOS, and Samsung One UI with unrestricted battery settings.
3. **Native phone screen audio & resume recovery**:
   - Place an outbound call on a real SIM/device, answer the Plivo leg in the native phone app, return to MY CONNECT, and verify `CallStatusScreen` transitions to `OutcomeFormScreen`.
   - Force-kill mid-outcome-form, reopen, and verify draft restoration and `GET /calls?disposition=pending` banner.
4. **Live staging E2E (`API_MODE=live`) & Reverb**:
   - Verify `lead -> call -> outcome -> follow-up` and `inbound_call -> outcome` against the staging server.
   - Verify `private-employee.{userId}` Reverb updates and reconnect recovery.
