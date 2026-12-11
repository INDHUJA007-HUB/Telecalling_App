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

# Run against staging/live backend
flutter run --dart-define=API_MODE=live --dart-define=API_BASE=https://staging.example.com/api/v1

# Build signed release APK for staging
flutter build apk --release \
  --dart-define=API_MODE=live \
  --dart-define=API_BASE=https://staging.example.com/api/v1

# Verify APK signature and size
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
ls -lh build/app/outputs/flutter-apk/app-release.apk

# Build Android App Bundle (.aab) for Google Play internal testing
flutter build appbundle --release \
  --dart-define=API_MODE=live \
  --dart-define=API_BASE=https://staging.example.com/api/v1
```

Optional Reverb live flags:

```bash
--dart-define=REVERB_APP_KEY=<key> \
--dart-define=REVERB_HOST=<host> \
--dart-define=REVERB_PORT=443 \
--dart-define=REVERB_TLS=true
```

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
