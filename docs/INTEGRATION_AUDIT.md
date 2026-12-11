# MY CONNECT — Mobile ↔ Laravel Integration Audit

> **Audit Scope:** Read-only inspection of the Flutter Android app (`lib/`, `test/`, `android/`, `pubspec.yaml`), shared API contract (`myconnect-ai-pack/contract/`), and Laravel backend (`myconnect-api/`). No `.env`, `google-services.json`, `key.properties`, or keystore values were inspected or printed.

---

## (a) Summary Table by Area

| Area | Status | Notes |
|---|---|---|
| **Auth** | **MISMATCH** *(minor URL/default gap; contract logic matches)* | `/auth/activate`, `/auth/login`, `/auth/logout`, Sanctum Bearer PAT, and `ProfileResource` match OpenAPI when `--dart-define=API_BASE=.../api/v1` is passed. **Gap:** Without `API_BASE`, `dio_client.dart` falls back to `https://staging.example.com/api/v1` instead of a real host, and backend `LoginEmployeeAction` does not check `$user->is_active`. |
| **Core Data** (`/me`, Leads, Customers, Follow-ups, Activity) | **DONE** *(when `API_BASE` includes `/api/v1`)* | All endpoints, request/query parameters, cursor pagination (`data`, `next_cursor`), and `JsonResource` fields match between `Live*Repository` (`myconnect_api`) and `myconnect-api`. |
| **Telephony** | **PARTIAL** | Outbound (`POST /calls`), polling (`GET /calls/{id}`), history (`GET /calls`), disposition (`PUT /calls/{id}/disposition`), `409` guards, and `CallStatus` enum (`reserved`, `connecting`, `answered`, `busy`, `unanswered`, `failed`, `ended`) match. **Gap:** Exotel backend implements outbound `Calls/connect.json` + `/webhooks/exotel/status` only; inbound IVR, missed-call callbacks, and recording webhooks are still Plivo-only (`routes/webhooks.php`). |
| **Realtime (Reverb)** | **DONE** *(live handshake unverified against running server)* | `RealtimeService` (`lib/core/services/realtime_service.dart`) connects via Pusher v7 (`wss`/`ws`), posts Sanctum Bearer token to root `/broadcasting/auth`, subscribes to `private-employee.{id}`, and handles all 5 domain event names with `{ "id": "..." }` payloads. Minor gaps: `call.updated` does not invalidate `activityControllerProvider`, and `lib/services/realtime_service.dart` is a 1-line dead re-export shim. |
| **FCM (Push)** | **DONE** *(live Firebase Console delivery unverified)* | Backend `FirebasePushNotifier` sends data-only high-priority `{ "type", "id" }` payloads for all 5 `PushNotificationType` values. Flutter `NotificationService` registers/deletes via `POST`/`DELETE /me/devices`, registers `@pragma('vm:entry-point')` background handler, and routes all 5 push types identically. `lib/services/push_service.dart` is a 1-line re-export shim only imported by 1 test. |
| **Documents & S3** | **MISSING** *(backend & contract missing)* | App `lib/features/documents/` expects `/documents`, `/documents/presign-upload`, `/documents/{id}/complete`, and `/documents/{id}/signed-url` on `AppConfig.apiBaseUrl` (`.../api`, missing `/v1` default). **Zero** document endpoints exist in `myconnect-api/routes/api.php` or `myconnect-ai-pack/contract/openapi.yaml` (backend S3 only handles admin call recordings at `/api/v1/admin/calls/{call}/recording`). |

---

## (b) Detailed Findings

### 1. Routes Comparison (App vs Laravel Backend vs Contract)

Laravel mounts `routes/api.php` under `/api` (`myconnect-api/bootstrap/app.php:14`) and wraps every API route in `Route::prefix('v1')` (`myconnect-api/routes/api.php:16`), making all REST endpoints **`/api/v1/*`**. `withBroadcasting(..., ['middleware' => ['auth:sanctum']])` (`bootstrap/app.php:22-25`) mounts WebSocket auth at root **`/broadcasting/auth`**.

**Base URL Discrepancy:**
- `AppConfig.defaultRenderBaseUrl` (`lib/core/config/app_config.dart:10-11`): `https://my-connect-api.onrender.com/api` (**missing `/v1`**).
- `MyconnectApi.basePath` (`lib/data/api/generated/lib/src/api.dart:17` & `myconnect-ai-pack/contract/openapi.yaml:9`): `https://staging.example.com/api/v1` (placeholder host, **has `/api/v1`**).
- `createDio` (`lib/data/api/dio_client.dart:17-19`) uses `Env.apiBase` if set, otherwise `MyconnectApi.basePath`.
- `documentApiDioProvider` (`lib/features/documents/data/document_repository.dart:66-72`) uses `AppConfig.apiBaseUrl`.

| App Target (Method + Relative Path) | Source in App | Effective Backend Path (`bootstrap/app.php` + `routes/api.php`) | Request Fields (App vs Backend) | Response Shape (App vs Backend) | Status |
|---|---|---|---|---|---|
| `POST /auth/activate` | `AccountApi.authActivatePost` (`account_api.dart:48`) via `LiveAuthRepository` (`live_auth_repository.dart:28`) | `POST /api/v1/auth/activate` (`api.php:24`, `AuthController@activate`, `throttle:auth`) | Both: `employee_identifier`, `activation_code`, `password` (min 8), optional `device_name` (`ActivateRequest.php:19-24`) | Both: `{ token, profile: Profile }` (`AuthController.php:29-32`) | **MATCH** |
| `POST /auth/login` | `AccountApi.authLoginPost` (`account_api.dart:139`) via `LiveAuthRepository` (`live_auth_repository.dart:61`) | `POST /api/v1/auth/login` (`api.php:26`, `AuthController@login`, `throttle:auth`) | Both: `employee_identifier`, `password`, optional `device_name` (`LoginRequest.php:19-23`) | Both: `{ token, profile: Profile }` (`AuthController.php:45-48`) | **MATCH** |
| `POST /auth/logout` | `AccountApi.authLogoutPost` (`account_api.dart:228`) via `LiveAuthRepository` (`live_auth_repository.dart:88`) | `POST /api/v1/auth/logout` (`api.php:28`, `AuthController@logout`) | App sends empty body; Backend accepts optional `fcm_token` (`LogoutRequest.php:19-21`) | Both: HTTP `204` No Content (`AuthController.php:69`) | **MATCH** *(app removes FCM via `DELETE /me/devices` beforehand)* |
| `GET /me` | `AccountApi.meGet` (`account_api.dart:376`) via `LiveProfileRepository` (`profile_repository.dart:33`) | `GET /api/v1/me` (`api.php:33`, `ProfileController@show`) | No body | Both: `Profile` (`id`, `name`, `role`, `branch`, `team`, `extension`, `availability`, `pending_call_id`, optional `registered_phone`; `ProfileResource.php:46-70`) | **MATCH** |
| `PATCH /me/availability` | `AccountApi.meAvailabilityPatch` (`account_api.dart:281`) via `LiveProfileRepository` (`profile_repository.dart:73`) | `PATCH /api/v1/me/availability` (`api.php:34`, `ProfileController@updateAvailability`) | Both: `{ availability: "available" \| "unavailable" }` | Both: `Profile` (`ProfileController.php:26`) | **MATCH** |
| `GET /me/today` | `CRMApi.meTodayGet` (`crm_api.dart:383`) via `LiveProfileRepository` (`profile_repository.dart:90`) | `GET /api/v1/me/today` (`api.php:35`, `TodayController@show`) | No body | Both: `{ pending_outcome, assigned_leads, callbacks_due_today, overdue_follow_ups }` (`TodayController.php:19-26`) | **MATCH** |
| `GET /me/activity` | `TasksApi.meActivityGet` (`tasks_api.dart:236`) via `LiveActivityRepository` (`activity_repository.dart:23`) | `GET /api/v1/me/activity` (`api.php:36`, `ActivityController@show`) | Query: `range` (`today` \| `week` \| `month`; `ActivityMetrics.php:26-30`) | Both: `{ range, counts: { outbound_calls, answered_calls, completed_follow_ups, conversions }, recent_calls }` (`ActivityController.php:19-23`) | **MATCH** |
| `POST /me/devices` | `DevicesApi.meDevicesPost` (`devices_api.dart:43`) via `LiveDeviceRepository` (`device_repository.dart:31`) & `ApiEndpoints.fcmTokenRegister` | `POST /api/v1/me/devices` (`api.php:38`, `DeviceTokenController@store`) | Both: `{ fcm_token, platform: "android" \| "ios" }` (`RegisterDeviceRequest.php:21-24`) | Both: HTTP `204` (`DeviceTokenController.php:26`) | **MATCH** |
| `DELETE /me/devices` | `DevicesApi.meDevicesDelete` (`devices_api.dart:101`) via `LiveDeviceRepository` (`device_repository.dart:43`) & `ApiEndpoints.fcmTokenRemove` | `DELETE /api/v1/me/devices` (`api.php:39`, `DeviceTokenController@destroy`) | Query param: `fcm_token` (`DeleteDeviceRequest.php:19-21`) | Both: HTTP `204` (`DeviceTokenController.php:36`) | **MATCH** |
| `GET /leads` | `CRMApi.leadsGet` (`crm_api.dart:221`) via `LiveLeadRepository` (`lead_repository.dart:36`) | `GET /api/v1/leads` (`api.php:41`, `LeadController@index`) | Query: `q`, `status`, `limit`, `cursor` | Both: `{ data: Lead[], next_cursor }` (`LeadController.php:33-36`) | **MATCH** |
| `GET /leads/{id}` | `CRMApi.leadsIdGet` (`crm_api.dart:307`) via `LiveLeadRepository` (`lead_repository.dart:57`) | `GET /api/v1/leads/{lead}` (`api.php:42`, `LeadController@show`) | Path: numeric `{lead}` | Both: `LeadDetail` (`LeadDetailResource.php:20-27`) | **MATCH** |
| `GET /customers/{id}` | `CRMApi.customersIdGet` (`crm_api.dart:49`) via `LiveCustomerRepository` (`customer_repository.dart:29`) | `GET /api/v1/customers/{customer}` (`api.php:44`, `CustomerController@show`) | Path: numeric `{customer}` | Both: `Customer` (`CustomerResource.php:17-29`; `phone` conditional on `viewPhone` policy) | **MATCH** |
| `GET /customers/{id}/interactions` | `CRMApi.customersIdInteractionsGet` (`crm_api.dart:131`) via `LiveCustomerRepository` (`customer_repository.dart:48`) | `GET /api/v1/customers/{customer}/interactions` (`api.php:45`, `CustomerInteractionController@index`) | Query: `limit`, `cursor` | Both: `{ data: Interaction[], next_cursor }` (`CustomerInteractionController.php:32-35`) | **MATCH** |
| `GET /follow-ups` | `TasksApi.followUpsGet` (`tasks_api.dart:52`) via `LiveFollowUpRepository` (`followup_repository.dart:41`) | `GET /api/v1/follow-ups` (`api.php:47`, `FollowUpController@index`) | Query: `status`, `limit`, `cursor` | Both: `{ data: FollowUp[], next_cursor }` (`FollowUpController.php:33-36`) | **MATCH** |
| `PATCH /follow-ups/{id}` | `TasksApi.followUpsIdPatch` (`tasks_api.dart:139`) via `LiveFollowUpRepository` (`followup_repository.dart:62,90`) | `PATCH /api/v1/follow-ups/{followUp}` (`api.php:48`, `FollowUpController@update`) | Both: `{ action: "complete" \| "reschedule", due_at?, notes? }` (`UpdateFollowUpRequest.php:20-24`) | Both: `FollowUp` (`FollowUpController.php:56`) | **MATCH** |
| `POST /calls` | `CallsApi.callsPost` (`calls_api.dart:313`) via `LiveCallRepository` (`call_repository.dart:82`) & `ApiEndpoints.callsStart` | `POST /api/v1/calls` (`api.php:50`, `CallController@store`, `throttle:calls`) | Both: `{ client_request_id (uuid), lead_id \| follow_up_id \| phone }` (`StartCallRequest.php:20-45`) | Both: `201` (new) or `200` (idempotent) `Call`; `409` `DISPOSITION_REQUIRED` / `EMPLOYEE_BUSY` (`CallController.php:53-55`) | **MATCH** |
| `GET /calls` | `CallsApi.callsGet` (`calls_api.dart:51`) via `LiveCallRepository` (`call_repository.dart:111`) & `ApiEndpoints.callsLogs` | `GET /api/v1/calls` (`api.php:52`, `CallController@index`) | Query: `disposition` (`pending`), `limit`, `cursor` | Both: `{ data: Call[], next_cursor }` (`CallController.php:35-38`) | **MATCH** |
| `GET /calls/{id}` | `CallsApi.callsIdGet` (`calls_api.dart:235`) via `LiveCallRepository` (`call_repository.dart:131`) & `ApiEndpoints.callDetail` | `GET /api/v1/calls/{call}` (`api.php:53`, `CallController@show`) | Path: numeric `{call}` | Both: `Call` (`CallResource.php:26-41`) | **MATCH** |
| `PUT /calls/{id}/disposition` | `CallsApi.callsIdDispositionPut` (`calls_api.dart:138`) via `LiveCallRepository` (`call_repository.dart:159`) & `ApiEndpoints.callDisposition` | `PUT /api/v1/calls/{call}/disposition` (`api.php:54`, `CallController@saveDisposition`) | Both: `{ disposition, notes?, callback_at? }` (`SaveDispositionRequest.php:23-29`) | Both: `Call` (`CallController.php:82`) | **MATCH** |
| `POST /broadcasting/auth` | `RealtimeService.broadcastingAuthUrl` (`realtime_service.dart:59-68, 524`) & `ApiEndpoints.broadcastingAuth` | `POST /broadcasting/auth` (`bootstrap/app.php:22-25`, `auth:sanctum`) | App sends `{ socket_id, channel_name }` with `Bearer` token (`realtime_service.dart:538-550`) | Pusher channel auth JSON `{ auth, channel_data? }` (`realtime_service.dart:425-444`) | **MATCH** *(strips `/api/v1` to origin root)* |
| `GET /admin/calls/{id}/recording` | Constant only in `ApiEndpoints.recordingSignedUrl` (`api_endpoints.dart:30-31`); **not called** anywhere in `lib/` | `GET /api/v1/admin/calls/{call}/recording` (`api.php:56`, `Admin\RecordingController@show`) | Admin policy required | `{ recording: { ..., playback_url, expires_at } }` | **MATCH** *(not used by telecaller app)* |
| `GET /documents` | `LiveDocumentRepository.listDocuments` (`document_repository.dart:123`) & `ApiEndpoints.documentsList` | *None* | `lead_id?`, `customer_id?` (sent to `AppConfig.apiBaseUrl` which defaults to `/api` missing `/v1`) | `DocumentItem[]` | **MISSING** *(+ `/api` vs `/api/v1` mismatch)* |
| `POST /documents/presign-upload` | `LiveDocumentRepository.presignUpload` (`document_repository.dart:146`) & `ApiEndpoints.documentsPresignUpload` | *None* | `file_name`, `mime_type`, `size_bytes`, `lead_id?`, `customer_id?` | `PresignedUploadTicket` | **MISSING** |
| `POST /documents` (multipart fallback) | `LiveDocumentRepository.uploadMultipart` (`document_repository.dart:206`) & `ApiEndpoints.documentsUploadMultipart` | *None* | `MultipartFile` (`file`), `lead_id?`, `customer_id?` | `DocumentItem` | **MISSING** |
| `POST /documents/{id}/complete` | `LiveDocumentRepository.completeUpload` (`document_repository.dart:186`) & `ApiEndpoints.documentCompleteUpload` | *None* | Empty body | `DocumentItem` | **MISSING** |
| `GET /documents/{id}/signed-url` | `LiveDocumentRepository.getSignedViewUrl` (`document_repository.dart:231`) & `ApiEndpoints.documentSignedUrl` | *None* | No body | `{ url, expires_at }` | **MISSING** |

*(Note: Backend `routes/internal.php:7-13` exposes `POST /internal/web/calls` gated by `EnsureWebDemoEnabled`; unused by mobile.)*

---

### 2. Auth Audit

- **Flow & Token Type:**
  - Activation (`POST /api/v1/auth/activate`): `ActivateEmployeeAction.php:24-71` locks the employee row, verifies one-time hashed `ActivationCode` via `Hash::check` inside a transaction (`L37-L56`), marks all unused codes used, hashes & saves password, sets `email_verified_at`, and issues a **Laravel Sanctum personal access token** (`$user->createToken($tokenName)->plainTextToken`, `expiration => null` in `config/sanctum.php:53`, no MFA step). Both `/auth/activate` and `/auth/login` are throttled at `5/min` per identifier+IP (`AppServiceProvider.php:76-80`).
  - Login (`POST /api/v1/auth/login`): `LoginEmployeeAction.php:22-40` looks up case-insensitive `email` or `employee_code` (`FindUserByIdentifier.php:13-33`), checks `Hash::check($password, $user->password)`, and returns `{ "token": string, "profile": ProfileResource }` (`AuthController.php:45-48`).
  - **Inactivity Gap Found:** `LoginEmployeeAction::execute` (`L29`) checks `$user === null || $user->password === null || ! Hash::check(...)` **without checking `$user->is_active`**, whereas `User::booted` (`User.php:108`) revokes tokens when `is_active` changes to `false`. An inactive user with an existing password could obtain a token unless blocked elsewhere.
  - Logout (`POST /api/v1/auth/logout`): `AuthController.php:51-70` deletes `currentAccessToken()`, optionally deletes `deviceTokens` if `fcm_token` is supplied in the request body, and calls `TerminateReverbConnections::forUser($user->id)` when `$user->tokens()->doesntExist()`.
- **App Comparison:**
  - `LiveAuthRepository` (`lib/data/repositories/live_auth_repository.dart:20-92`) expects `AuthActivatePost200Response` (`token` + `profile`) and stores `{ token, profile.id }` in `FlutterSecureStorage` (`lib/services/session_store.dart:22-52`, keys `myconnect_auth_token` and `myconnect_profile_id`).
  - `createDio` (`lib/data/api/dio_client.dart:38`) attaches `Authorization: Bearer <token>` via `_BearerTokenInterceptor` and triggers `AuthController.handleSessionExpired()` on `401`.
  - `AuthController.logout()` (`lib/features/auth/application/auth_controller.dart:160-166`) disconnects Reverb, calls `NotificationService.unregisterOnLogout()` (`DELETE /me/devices`), and then calls `LiveAuthRepository.logout()` (`POST /auth/logout` + clears `SessionStore`).

---

### 3. Realtime (Laravel Reverb / WebSockets)

- **Backend Configuration & Channels:**
  - Broadcaster (`myconnect-api/config/broadcasting.php:18, 33-47`): `BROADCAST_CONNECTION` defaults to `'null'`; `'reverb'` uses `REVERB_APP_KEY`, `REVERB_APP_SECRET`, `REVERB_APP_ID`, `REVERB_HOST`, `REVERB_PORT`, `REVERB_SCHEME`.
  - Reverb Server (`myconnect-api/config/reverb.php:31-103`): default server port `8080`, app ping interval `60s`, activity timeout `30s`.
  - Channel Auth (`myconnect-api/bootstrap/app.php:22-25` + `routes/channels.php:6-8`): `/broadcasting/auth` requires `auth:sanctum`. Channel `'employee.{id}'` (wire name: `private-employee.{id}`) authorizes iff `$user->is_active && (string) $user->id === (string) $id`.
- **Backend Broadcast Events (`myconnect-api/app/Events/`):**
  All 5 `ShouldBroadcast` events use `BroadcastsToEmployeeChannel` (`Events/Concerns/BroadcastsToEmployeeChannel.php:8-48`, `afterCommit = true`, payload strictly `['id' => (string) $id]`):
  1. `CallUpdated` (`CallUpdated.php:15-40`): event `call.updated`, channel `private-employee.{call.employee_id}`, payload `{"id": "..."}`
  2. `CallDispositionRequired` (`CallDispositionRequired.php:15-43`): event `call.disposition_required`, channel `private-employee.{call.employee_id}`, payload `{"id": "..."}`
  3. `FollowUpChanged` (`FollowUpChanged.php:15-46`): event `follow_up.changed`, channel `private-employee.{followUp.assigned_to}` (only when `queue === null`), payload `{"id": "..."}`
  4. `LeadAssigned` (`LeadAssigned.php:15-43`): event `lead.assigned`, channel `private-employee.{assignedToUserId}`, payload `{"id": "..."}`
  5. `InboundCallReceived` (`InboundCallReceived.php:15-40`): event `inbound.alert`, channel `private-employee.{call.employee_id}`, payload `{"id": "..."}`
  *(Non-broadcast internal domain events also exist: `FollowUpDue.php`, `MissedCallCreated.php` — used only by Push listeners.)*
- **App Comparison & Duplicate Check:**
  - **Active implementation:** `lib/core/services/realtime_service.dart` (`RealtimeService` + `realtimeServiceProvider`, `L118-L562`). Uses raw `dart:io` `WebSocket` (`Pusher` protocol v7 `/app/{key}?protocol=7&client=dart...`), posts Sanctum Bearer token to `broadcastingAuthUrl(AppConfig.apiBaseUrl)` (`/broadcasting/auth` at `L59-L68, L519-L558`), subscribes to `private-employee.{userId}` (`L195`), and handles all 5 event names (`L303-L325`):
    - `call.updated`: invalidates `todayControllerProvider`, triggers `CallController.pollOnce()` (`call_controller.dart:161-188`), and reloads `CallHistoryController` (`telephony_service.dart:124-126`). **Note:** `activityControllerProvider` is not invalidated.
    - `call.disposition_required`: invalidates `todayControllerProvider` + `pendingOutcomeControllerProvider.notifier.checkPending()`.
    - `follow_up.changed`: invalidates `todayControllerProvider`, `followUpsControllerProvider`, `followUpDetailProvider(id)`.
    - `lead.assigned`: invalidates `todayControllerProvider`, `leadsControllerProvider`, `leadDetailProvider(id)`.
    - `inbound.alert`: invalidates `todayControllerProvider`, `inboundAlertControllerProvider(id)`.
  - **Unused dead shim:** `lib/services/realtime_service.dart` (`L1: export '../core/services/realtime_service.dart';`) is **never imported anywhere** in `lib/` or `test/`.

---

### 4. Telephony (Exotel Adapter + Plivo Legacy Routes)

- **How Outbound Calls Start (Backend):**
  1. `CallController::store` (`CallController.php:41-56`) calls `StartOutboundCall::execute` (`StartOutboundCall.php:49-151`).
  2. Inside a DB transaction (`L69-L142`): locks employee row (`lockForUpdate`), returns existing call (`200`) on `(employee_id, client_request_id)` match, throws `DispositionRequired` (`409`) if a pending outcome exists, throws `EmployeeBusy` (`409`) if an active call or unresolved telephony state exists, validates `registered_phone` + target authorization, and inserts `Call` with `status = 'reserved'` (`CallStatus::Reserved`).
  3. After commit (`L145-L148`), dispatches `StartPlivoCall::dispatch($call->id)` (`tries = 1` in `StartPlivoCall.php:34`) and `CallUpdated`.
  4. `AppServiceProvider::register` (`AppServiceProvider.php:38-51`) binds `PlivoClient` to **`LiveExotelClient`** when `services.telephony.provider === 'exotel'` and `services.exotel.live_enabled === true`.
  5. `LiveExotelClient::initiateOutboundCall` (`LiveExotelClient.php:27-140`) `POST`s to `https://{subdomain}/v1/Accounts/{account_sid}/Calls/connect.json` with `From=$employeePhone`, `To=$customerPhone`, `CallerId=$callerId`, `CallType=trans`, `CustomField=$call->id`, `Record=true|false`, and signed `StatusCallback` (`/webhooks/exotel/status?call_id=...&token=...`). On success returning `Call.Sid`, `StartPlivoCall` (`L184-L193`) sets `provider_request_uuid = Call.Sid` and transitions `status` from `reserved` -> `connecting`.
- **Exotel Status Mapping & `disposition_required` (`ExotelWebhookController.php:133-198`):**
  - Middleware `VerifyExotelSignature` (`VerifyExotelSignature.php:19-41`) validates HMAC `token` query parameter or `X-Exotel-Webhook-Secret` header (`403` otherwise). Deduplicates via `webhook_events.unique_key`.
  - `EventType=answered` or `Status=in-progress` (`L148-L155`) -> `CallStatus::Answered`, sets `answered_at`.
  - Terminal statuses (`L158-L195`): `customerAnswered` is true if `ConversationDuration > 0` (or `Duration > 0`), `answered_at != null`, or `Legs[1].Status == 'completed'` (`L166-L171`):
    - `completed` + `customerAnswered` -> **`ended`**, sets `duration_seconds`, and sets **`disposition_required = true`** (unless `disposition_saved_at != null`).
    - `completed` without `customerAnswered` -> **`unanswered`**, `disposition_required = false`.
    - `busy` -> **`busy`**, `disposition_required = false`.
    - `failed` -> **`failed`**, `disposition_required = false`.
    - `no-answer` / `canceled` -> **`unanswered`**, `disposition_required = false`.
  - Clearing `disposition_required`: `SaveCallDisposition` (`SaveCallDisposition.php:33-120`) writes `disposition` + `disposition_saved_at = now()` + `Interaction` + optional `FollowUp` inside one transaction (`CallResource.php:38` computes `disposition_required` as `$this->disposition_required && $this->disposition_saved_at === null`).
- **Inbound Calls & Missed-Call Callbacks (Critical Finding):**
  - **Exotel inbound/missed-call/recording webhooks DO NOT EXIST** in `myconnect-api/routes/webhooks.php` (only `POST /webhooks/exotel/status` is routed at `L15-L17`).
  - Inbound IVR extension routing, `InboundCallReceived` (`inbound.alert`), and atomic missed-call `FollowUp` creation (`CreateMissedCallFollowUp.php:29-120`, enforcing unique `source_call_id`) exist **only on Plivo endpoints** (`/webhooks/plivo/inbound/*` in `PlivoInboundWebhookController.php:45-448` and `/webhooks/plivo/recording` in `routes/webhooks.php:11-47`).
- **App Comparison:**
  - App `CallController` (`lib/features/calls/application/call_controller.dart:190-335`) & `CallRepository` (`lib/data/repositories/call_repository.dart:59-177`) use `CallStatus` enum matching all 7 backend string values (`reserved`, `connecting`, `answered`, `busy`, `unanswered`, `failed`, `ended`), reserve via `POST /calls` with UUID `client_request_id`, handle `409 DISPOSITION_REQUIRED` / `EMPLOYEE_BUSY`, poll `GET /calls/{id}` every `2s` (and immediately on `call.updated`), list logs via `GET /calls`, and save outcomes via `PUT /calls/{id}/disposition`.

---

### 5. FCM Push Notifications

- **Backend Sender & Exact Payload (`FirebasePushNotifier.php:33-157`, `SendPushNotificationJob.php:51-120`):**
  - Sends via `Kreait\Firebase\Contract\Messaging::sendMulticast` when `services.firebase.live_enabled === true` (`AppServiceProvider.php:53-59`).
  - **Exact payload (`FirebasePushNotifier.php:131-141`):** **Data-only** (`no` `notification` block), Android `priority: 'high'`, keys strictly:
    ```json
    {
      "type": "<PushNotificationType>",
      "id": "<string record id>"
    }
    ```
  - Valid `type` values (`app/Enums/PushNotificationType.php:5-12`):
    1. `lead_assigned`
    2. `follow_up_due`
    3. `missed_call`
    4. `pending_outcome`
    5. `inbound_call`
  - Invalid/unregistered tokens (`NotFound`, `SenderIdMismatch`, `messageWasSentToUnknownToken`, `messageTargetWasInvalid`) are deleted from `device_tokens` (`FirebasePushNotifier.php:73-109`).
- **App Comparison & Duplicate Check:**
  - **Primary implementation:** `lib/core/services/notification_service.dart` (`NotificationService`, `notificationServiceProvider` at `L473`, aliased as `pushServiceProvider` at `L480` and `typedef PushService = NotificationService` at `L108`).
  - Registers token via `DeviceRepository.registerDevice` (`POST /me/devices`) on login/activation/session restore (`AuthController:99, 126, 151`) and `onTokenRefresh` (`notification_service.dart:294-296`), removes token via `DELETE /me/devices` on logout (`AuthController:163`), binds top-level `@pragma('vm:entry-point') firebaseMessagingBackgroundHandler` (`notification_service.dart:111`, `main.dart:19`), shows local notification on channel `myconnect_calls` for foreground/background `{type, id}` messages, and routes all 5 types identically (`notification_service.dart:94-105`).
  - **Re-export shim:** `lib/services/push_service.dart` (`L1: export '../core/services/notification_service.dart';`) is only imported by `test/services/push_service_test.dart:7` (all app files import `core/services/notification_service.dart`).

---

### 6. Documents & S3

- **Backend Disks (`myconnect-api/config/filesystems.php:16-61`, names only):**
  - Default disk env: `FILESYSTEM_DISK` (default `'local'`).
  - Configured disks: `local` (`driver: local`), `public` (`driver: local`, public visibility), `s3` (`driver: s3`, configured via AWS env vars).
  - Recording disk (`config/myconnect.php:35-47`): `RECORDINGS_DISK` defaults to `'s3'`, TTL defaults to `5` minutes.
- **Backend Document Routes & Contract Check:**
  - Backend routes in `myconnect-api/routes/api.php` contain **zero document upload or download routes**. Only admin recording playback exists at `GET /api/v1/admin/calls/{call}/recording` (`Admin\RecordingController@show`, using `Storage::disk($diskName)->temporaryUrl(...)`).
  - Shared contract search across `myconnect-ai-pack/contract/openapi.yaml` and `CONVENTIONS.md` confirms **zero document schemas or `/documents*` endpoints exist in the contract**.
- **App `lib/features/documents/`:**
  - `LiveDocumentRepository` (`lib/features/documents/data/document_repository.dart:100-275`) + `DocumentService` (`lib/features/documents/application/document_service.dart`) call `/documents`, `/documents/presign-upload`, `/documents/{id}/complete`, and `/documents/{id}/signed-url`. **No backend routes exist to serve these requests** in live mode (`404` on `myconnect-api`), and `documentApiDioProvider` uses `AppConfig.apiBaseUrl` whose Render fallback lacks `/v1`.

---

### 7. Cross-Cutting Findings

1. **Duplicate Services & Dual Config:**
   - `lib/services/realtime_service.dart` (`L1`): dead 1-line re-export of `../core/services/realtime_service.dart` with **0 callers**.
   - `lib/services/push_service.dart` (`L1`): 1-line re-export of `../core/services/notification_service.dart` used only by `test/services/push_service_test.dart:7` (plus `PushService` / `pushServiceProvider` aliases in `notification_service.dart:108, 480`).
   - `Env` (`lib/core/env.dart`) vs `AppConfig` (`lib/core/config/app_config.dart`): `AppConfig` wraps `Env`, except `dio_client.dart:19`, `providers.dart:36-109`, `app.dart:28-52`, and `login_screen.dart:189` still reference `Env` directly.
2. **Hard-Coded URLs:**
   - `lib/data/api/generated/lib/src/api.dart:17`: `basePath = r'https://staging.example.com/api/v1'` (used if `API_BASE` is omitted with `API_MODE=live`).
   - `lib/core/config/app_config.dart:10-11`: `defaultRenderBaseUrl = 'https://my-connect-api.onrender.com/api'` (used by `RealtimeService` and `LiveDocumentRepository` when `API_BASE` is omitted; missing `/v1`).
   - `lib/features/documents/data/document_repository.dart:351, 417`: mock S3 URL strings inside `MockDocumentRepository` only (`API_MODE=mock`).
3. **Mock Fallbacks in Live Mode:**
   - Verified **none**. Every provider in `lib/data/providers.dart:34-115` and `lib/features/documents/data/document_repository.dart:88-96` instantiates `Mock*` strictly when `Env.isMock` (`API_MODE=mock`). No `Live*Repository` catches errors to return mock data.
4. **Provider Credentials Check:**
   - Recursive scan across `lib/` and `android/` (`.dart`, `.kt`, `.kts`, `.xml`, `.yaml`) confirmed **zero** Plivo, Exotel, Twilio, AWS/S3, DB, or FCM server credentials exist in the mobile codebase or Android config. All secrets live exclusively in `myconnect-api`.

---

## (c) Prioritized Fix List

1. **[APP] [S]** Unify `AppConfig` & `Env` and fix default `/v1` base URL mismatch: update `AppConfig.defaultRenderBaseUrl` (`https://my-connect-api.onrender.com/api/v1`) and make `dio_client.dart` fall back to `AppConfig.apiBaseUrl` (removing silent fallback to `https://staging.example.com/api/v1`).
2. **[BACKEND] [L]** Add Exotel inbound routing, missed-call follow-up creation, and call-recording webhooks (or confirm if Plivo handles inbound/recordings while Exotel is outbound-only) in `myconnect-api/routes/webhooks.php` + webhook controllers/jobs.
3. **[BACKEND] [M]** Either implement `/api/v1/documents*` (private S3 presigned upload/download + DB table + `openapi.yaml` contract PR) in `myconnect-api`, OR scope the Documents UI in the mobile app behind a feature flag until the contract/backend supports it.
4. **[BACKEND] [S]** Enforce `$user->is_active` inside `LoginEmployeeAction::execute` (`myconnect-api/app/Actions/Auth/LoginEmployeeAction.php:29`) so deactivated accounts cannot log in and obtain fresh Sanctum tokens.
5. **[APP] [S]** Remove unused shims (`lib/services/realtime_service.dart`, and migrate `test/services/push_service_test.dart` off `lib/services/push_service.dart` before deleting it), and invalidate `activityControllerProvider` on `call.updated` / `follow_up.changed` in `RealtimeService.handleEvent`.
6. **[APP] [M]** Remove temporary `[REALTIME]` and `[PUSH]` debug `debugPrint` statements added during prior diagnostics once phone verification is complete, and add unit tests asserting provider invalidation for `follow_up.changed`, `lead.assigned`, and `inbound.alert`.

---

## (d) Questions for the Web / Backend Team

1. **Live Production/Staging Base URL:** Is the canonical live host `https://my-connect-api.onrender.com`, and are all routes mounted under `/api/v1` there (`https://my-connect-api.onrender.com/api/v1`)?
2. **Telephony Provider Cutover (Exotel vs Plivo):** For the demo and production, is Exotel replacing Plivo completely? If yes, will the backend add Exotel webhooks for **inbound IVR**, **missed-call callback creation**, and **recording ingestion**, or is Exotel outbound-only?
3. **Private Documents Feature:** Are S3 document endpoints (`/api/v1/documents`, `/presign-upload`, `/{id}/signed-url`) planned on the backend + `contract/openapi.yaml`, or are S3 private files exclusively backend call recordings (`/admin/calls/{call}/recording`)?
4. **Inactive Employee Login:** Should `LoginEmployeeAction` reject `is_active = false` users with `401`/`403` during `POST /api/v1/auth/login`?
5. **Reverb TLS & Port in Deployment:** On the Render/AWS deployment, will Reverb run over `wss` on port `443` (`/app/{key}`) on the same domain or a separate subdomain/port?
