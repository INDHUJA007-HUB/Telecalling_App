# Backend Change Requests (`myconnect-api`)

> Requested changes for the backend repository (`./myconnect-api`), which is out of scope for mobile edits.

## 1. Reject Inactive Employees in `LoginEmployeeAction` & `ActivateEmployeeAction`
- **File:** `myconnect-api/app/Actions/Auth/LoginEmployeeAction.php` (L27-31) and `ActivateEmployeeAction.php` (L31-35)
- **Issue:** Currently `LoginEmployeeAction::execute` checks password validity without verifying `$user->is_active`. Note `channels.php` (`L7`) already requires `$user->is_active` for Reverb channel auth.
- **Requested change:** Reject `! $user->is_active` during `login` and `activate` (`401 UNAUTHENTICATED` / `403 FORBIDDEN`) so deactivated employees cannot receive new Sanctum tokens.

## 2. Exotel Inbound Routing, Missed-Call Callbacks & Recording Webhooks
- **Files:** `myconnect-api/routes/webhooks.php`, Exotel webhook controllers/services
- **Issue:** `ExotelWebhookController` (`POST /webhooks/exotel/status`) currently handles outbound status callbacks (`answered`, `completed`, `busy`, `no-answer`, `failed`, `canceled`), while inbound IVR (`inbound.alert` + `CreateMissedCallFollowUp`) and recording ingestion (`PlivoRecordingWebhookController`) only exist for Plivo endpoints.
- **Requested change:** Add signed Exotel inbound & recording webhook handlers dispatching `InboundCallReceived`, `CreateMissedCallFollowUp`, and `IngestCallRecordingJob` if Exotel is used for inbound/recording in live demos.

## 3. Private Documents (`S3` Presigned Upload & Download Endpoints)
- **Files:** `myconnect-api/routes/api.php`, OpenAPI contract PR (`openapi.yaml`)
- **Issue:** Currently `myconnect-api/routes/api.php` has zero `/documents*` routes (its only S3 endpoint is admin-only `GET /api/v1/admin/calls/{call}/recording`). Because of this, the mobile app now hides Private Documents in `API_MODE=live` behind `ENABLE_DOCUMENTS` (default `false`).
- **Requested endpoints (all under `auth:sanctum`, isolated by `branch_id`, backed by private S3 with zero public ACLs and zero AWS/bucket credentials returned to clients):**
  1. **List:** `GET /api/v1/documents?lead_id=<id>&customer_id=<id>` -> `{ data: DocumentItem[] }` (`id`, `name`, `mime_type`, `size_bytes`, `uploaded_at`, `lead_id?`, `customer_id?`).
  2. **Upload (pre-signed preferred, or multipart):**
     - `POST /api/v1/documents/presign-upload` with `{ file_name, mime_type, size_bytes, lead_id?, customer_id? }` -> `{ document_id, upload_url, headers }` (short-lived S3 PUT URL, enforcing server-side size & MIME allowlist).
     - `POST /api/v1/documents/{id}/complete` -> marks upload verified and returns `{ data: DocumentItem }`.
     - Or fallback multipart upload: `POST /api/v1/documents` (`multipart/form-data`: `file`, `lead_id?`, `customer_id?`) -> `{ data: DocumentItem }`.
  3. **Download / View:** `GET /api/v1/documents/{id}/signed-url` -> `{ url, expires_at }` (short-lived S3 GET pre-signed URL, e.g., 5-minute TTL, employee policy enforced).
  4. **Contract:** Add schemas and paths to `contract/openapi.yaml` via contract PR before enabling `ENABLE_DOCUMENTS=true` on mobile.

## 4. Distinguish Employee Leg vs Customer Leg on Live Exotel `answered` Callback
- **File:** `myconnect-api/app/Http/Controllers/Webhooks/ExotelWebhookController.php` (`L148-155` vs `L166-171`)
- **Issue:** On terminal `completed` (`L167-171`), `ExotelWebhookController` checks `Legs[1].Status === 'completed'` / `ConversationDuration > 0` before setting `customerAnswered = true`. However, on the mid-call `EventType=answered` / `Status=in-progress` callback (`L148-155`), it sets `CallStatus::Answered` (`answered_at`) immediately without verifying `Legs[1].Status`, so answering the employee leg alone can temporarily surface `"Answered"` on mobile before the customer answers.
- **Requested change:** Verify `Legs[1].Status === 'in-progress'` (or equivalent Exotel customer-leg indicator) before transitioning `CallStatus::Connecting` -> `CallStatus::Answered`, keeping `"Answered"` strictly tied to the customer leg.
