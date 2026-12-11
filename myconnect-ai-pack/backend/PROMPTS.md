# Member B — Laravel + Plivo prompts (B0 to B15)

How to use: open a **fresh AI session** for each prompt, with `AGENTS.md` loaded. Paste the prompt
text from the box. Check "Done when" before moving on. Commit after each prompt.

Legend: **Human** = something you must do yourself (accounts, console steps, secrets).

---

## B0 — Project scaffold with Docker

**Prerequisite:** Docker installed.

```text
Read AGENTS.md. Create the Laravel project in this repo with Docker Compose.
1. Services: app (php-fpm 8.3), nginx, mysql:8, redis, queue worker (php artisan queue:work redis), reverb (php artisan reverb:start). Named volumes for MySQL data.
2. Install Laravel Sanctum, Reverb, Pest, hotmeteor/spectator, and plivo/plivo-php. Ask before adding others.
3. .env.example with placeholders for: APP_URL, DB_*, REDIS_*, QUEUE_CONNECTION=redis, CACHE_STORE=redis, BROADCAST_CONNECTION=reverb and REVERB_*, PLIVO_AUTH_ID, PLIVO_AUTH_TOKEN, PLIVO_INBOUND_NUMBER, PLIVO_OUTBOUND_NUMBER, FIREBASE_CREDENTIALS path, AWS_* and a private bucket name, RECORDINGS_DISK=s3.
4. A /api/v1/health route returning {"status":"ok"} (no auth).
5. Add the contract folder (git submodule at contract/ or a copy) and configure Spectator to use contract/openapi.yaml.
6. Document commands in README (see AGENTS.md section 9).
```

**Done when:** `docker compose up -d` works and `/api/v1/health` returns ok.

---

## B1 — Schema, models and seeders

**Prerequisite:** B0.

```text
Read AGENTS.md and contract/CONVENTIONS.md. Create migrations, models, enums and factories.
Tables: branches; teams; users (role enum, branch_id, team_id, name, email/employee_code, password, unique extension, registered_phone E.164, availability enum default unavailable); activation_codes (user_id, code_hash, expires_at, used_at); customers (branch_id, name, phone E.164, email, city, tags json); leads (branch_id, customer_id, assigned_to, status enum, next_action, next_action_at, source, notes, last_contacted_at); calls (branch_id, employee_id, lead_id nullable, customer_id nullable, follow_up_id nullable, direction, status, client_request_id, employee_leg_uuid, customer_leg_uuid, counterparty_phone, started_at, answered_at, ended_at, duration_seconds, disposition_required bool, disposition nullable, notes, disposition_saved_at); follow_ups (branch_id, assigned_to nullable, queue enum branch|organization nullable, lead_id, customer_id, callback_phone, due_at, status, reason, notes, source_call_id); interactions (branch_id, customer_id, type, call_id nullable, follow_up_id nullable, employee_id, summary, occurred_at); recordings (branch_id, call_id, storage_key, duration, created_at); webhook_events (provider, unique_key UNIQUE, payload json, processed_at); device_tokens (user_id, fcm_token UNIQUE, platform).
Constraints: UNIQUE(users.extension); UNIQUE(calls.employee_id, calls.client_request_id); UNIQUE follow_ups.source_call_id (missed-call dedup); indexes on foreign keys and (employee_id, disposition_required), (assigned_to, due_at), (assigned_to, status).
Create PHP backed enums mirroring CONVENTIONS section 3. Create factories and a DemoSeeder: 1 super admin, 2 branches, each with a branch admin, a team leader, 2 employees (unique extensions like 101, 102, 201, 202; registered_phone from env test numbers), 20 synthetic Indian customers and leads per branch with mixed statuses, and a printed activation code per employee.
```

**Done when:** `php artisan migrate:fresh --seed` succeeds and prints demo activation codes.

---

## B2 — Authentication, activation, profile, availability

**Prerequisite:** B1.

```text
Read AGENTS.md and the Account section of openapi.yaml. Implement:
POST /auth/activate, POST /auth/login, POST /auth/logout, GET /me, PATCH /me/availability, plus POST and DELETE /me/devices (store/remove FCM tokens, upsert by token).
Rules: activation codes are one-time, hashed, expire in 72 hours; activation sets the password and issues a Sanctum token named after device_name; login throttled (5/min per IP + identifier) with 429 RATE_LIMITED; logout revokes the current token and removes the device token if provided.
GET /me returns the Profile schema including branch, team, extension, registered_phone, availability and pending_call_id. PATCH accepts only available|unavailable; on_a_call is computed (set when the employee has an active call) and cannot be set by the client.
Implement the contract error envelope with a single exception handler (UNAUTHENTICATED, VALIDATION_FAILED with details.fields, RATE_LIMITED, FORBIDDEN, NOT_FOUND, SERVER_ERROR).
Write Pest + Spectator tests for every response shape, plus: wrong code, expired code, reused code, throttling.
```

**Done when:** all Account endpoints pass contract tests.

---

## B3 — Branch isolation, policies, CRM read endpoints

**Prerequisite:** B2.

```text
Read AGENTS.md section 4. Implement branch scoping and the CRM endpoints.
1. A BelongsToBranch trait with a global scope (bypassed only for super_admin) on Lead, Customer, Call, FollowUp, Interaction, Recording.
2. Policies: employees see only leads assigned to them, their own calls and follow-ups; team leaders see their team; branch admins their branch.
3. GET /leads (search q on name/phone, status filter, cursor pagination, sort by next_action_at asc then id; phone masked like "+91 98••• ••210"), GET /leads/{id}, GET /customers/{id}, GET /customers/{id}/interactions (cursor, newest first).
4. API Resources match the openapi schemas exactly. Customer full phone is returned only when permitted by policy.
5. Tests: a second-branch employee gets 403/404 on direct URLs of the first branch's lead, customer and interactions; list endpoints never leak other branches; no N+1 queries (assert query count).
```

**Done when:** the isolation tests pass and Spectator contract tests pass.

---

## B4 — Today, follow-ups and activity read endpoints

**Prerequisite:** B3.

```text
Read AGENTS.md and the Tasks/CRM sections of openapi.yaml. Implement:
GET /me/today (pending_outcome call or null; assigned leads; callbacks due today; overdue follow-ups), GET /follow-ups (status filter; sort due_at asc; cursor), PATCH /follow-ups/{id} (action=complete or reschedule with due_at; policy-checked; writes an Interaction and broadcasts follow_up.changed later), GET /me/activity?range=today|week|month with counts outbound_calls, answered_calls, completed_follow_ups, conversions and recent_calls.
Put the activity count definitions in ONE service class (App\Services\ActivityMetrics) with doc comments, so the web reports can reuse the exact same definitions. Answered = customer leg answered. Conversion = disposition converted.
`overdue` is computed server-side (due_at < now and not completed).
Tests with seeded data for each count and for policy isolation.
```

**Done when:** contract tests pass and metrics have unit tests.

---

## B5 — Call reservation and disposition (the critical piece)

**Prerequisite:** B4. **Human:** review this code line by line.

```text
Read AGENTS.md section 5 carefully. Implement POST /calls, GET /calls, GET /calls/{id}, PUT /calls/{id}/disposition.
1. Create App\Services\StartOutboundCall used by ALL outbound entry points (mobile now, web later). Inside one DB transaction: lock the employee row; return the existing call for a repeated (employee_id, client_request_id) with HTTP 200; throw DispositionRequired(pending_call_id) if a call has disposition_required=true and disposition_saved_at is null; throw EmployeeBusy if there is an active call (reserved/connecting/answered); otherwise create the call with status reserved and resolve the target from exactly one of lead_id, follow_up_id or phone (policy-checked; for follow_up_id resolve the customer/callback number server-side). Return 201.
2. After commit, dispatch a queued job StartPlivoCall (implemented in B6; for now a fake PlivoClient interface bound in tests that records the request).
3. DispositionRequired and EmployeeBusy map to the contract 409 envelopes.
4. PUT /calls/{id}/disposition: only the owner; call must have disposition_required and no saved disposition; validate callback_at required (future) iff callback_requested. In ONE transaction: save disposition and notes, set disposition_saved_at, create the Interaction, create the follow-up when a callback is requested (and set lead status callback_pending), update lead status where relevant (converted, wrong_number, not_interested, interested), clear the block. Dispatch call.updated event later (B10).
5. GET /calls?disposition=pending returns the employee's calls needing an outcome.
Tests (Pest): same request id twice -> one call; 50 concurrent POST /calls with different ids for one employee -> exactly one created, the rest 409 (use parallel requests or a lock test); pending outcome blocks a call from "web" and "mobile" entry points; saving the disposition unlocks; callback_at validation; another employee cannot read or save this call.
```

**Done when:** all concurrency and idempotency tests pass.

---

## B6 — Plivo outbound, answer_url and webhooks

**Prerequisite:** B5. **Human:** create the Plivo account, buy/verify the inbound and outbound numbers, complete KYC for Indian numbers, add test phones (trial accounts may only reach verified numbers), set environment secrets. Expose staging over HTTPS (ngrok until B13).

```text
Read AGENTS.md sections 5 and 6. Implement the live outbound flow with the Plivo PHP SDK.
1. PlivoClient service wrapping the SDK, bound behind an interface (so tests use a fake).
2. StartPlivoCall job: make the Plivo Voice API call to the EMPLOYEE's registered phone first, from the central outbound number, with answer_url, ring_url and hangup_url pointing to /webhooks/plivo/... on APP_URL. Store the employee-leg provider UUID; set status connecting. If the API call fails, mark failed and broadcast.
3. GET/POST /webhooks/plivo/outbound/answer: when the employee answers, return Plivo XML with a <Dial> to the customer's number using the central outbound number as caller ID, with a callbackUrl so customer-leg events reach us. Verify exact attribute names in the current Plivo Dial XML docs, and tell me if anything is uncertain.
4. Event handlers update status: employee leg no answer/busy/failed -> failed or unanswered; customer leg ringing -> connecting; customer leg answered -> answered (set answered_at); customer leg busy/no-answer/failed -> busy/unanswered/failed; hangup -> ended with ended_at and duration, and set disposition_required = true ONLY when the customer leg was answered.
5. Webhook middleware validating the Plivo V3 signature; reject invalid with 403. Store every event in webhook_events with a unique_key and ignore duplicates (return 200). Process in queued jobs; be idempotent and order-tolerant (never move a call backwards from ended).
6. Never log the auth token or full phone numbers.
Tests with a fake PlivoClient and recorded sample payloads: signature valid/invalid, duplicate event, out-of-order events, answered only on the customer leg, disposition_required set only for answered calls.
```

**Done when:** a real call from the API rings your phone first, connects the test customer phone, and the CRM records the customer-leg result. Review the signature validation code by hand.

---

## B7 — Cross-client blocking proof

**Prerequisite:** B6.

```text
Read AGENTS.md section 5. Add an internal-only way to start a call as "web" (a second controller or Artisan command that uses the same StartOutboundCall service) so we can test cross-client behavior. Write integration tests proving: while a call has a pending outcome, both the mobile endpoint and the web entry point return 409 DISPOSITION_REQUIRED with the pending_call_id; saving from the mobile endpoint unlocks the web entry point; a retried request with a lost response returns the existing call; simultaneous requests from both entry points result in one reservation. Report any gap you find in the service rather than patching tests to pass.
```

**Done when:** tests pass and you can demonstrate the block with Postman.

---

## B8 — Inbound IVR, routing and missed-call callbacks

**Prerequisite:** B6. **Human:** attach a Plivo Voice application to the inbound number with `answer_url` pointing at staging.

```text
Read AGENTS.md sections 5 and 6. Implement inbound calling.
1. /webhooks/plivo/inbound/answer: create an inbound Call record (direction inbound) and return XML that asks the caller to enter an extension (GetDigits or the current Plivo equivalent; verify in the docs).
2. /webhooks/plivo/inbound/extension: look up the user by extension. If the employee is available and has no active call, return <Dial> to their registered phone with a timeout and an action URL. If unavailable or busy, go to the fallback (step 4).
3. Match the caller number to a customer the employee can access; store customer_id when matched. Do NOT disclose anything to unauthorized users. Send an inbound_call push (B9) and an inbound.alert event (B10) alongside the call.
4. /webhooks/plivo/inbound/dial-result (the Dial action): if the call was answered, mark it answered and later ended with disposition_required = true; if not answered (timeout, busy, no-answer, failed), mark it missed and create EXACTLY ONE callback follow-up (unique on source_call_id): assigned to the employee when known; else the branch callback queue; else the organization intake queue when the branch cannot be determined. For an unmatched caller store callback_phone and no customer; allow linking to a customer later. Send a missed_call push.
5. Everything idempotent through webhook_events and the unique source_call_id.
Tests: duplicated dial-result webhook -> one task; unavailable employee -> branch queue; unknown branch -> organization queue; unmatched caller -> task with callback_phone only.
```

**Done when:** a real inbound call to the central number reaches your phone; letting it time out creates one callback task even if you replay the webhook.

---

## B9 — Push notifications (FCM)

**Prerequisite:** B2. **Human:** put the Firebase service-account JSON on the server (path in .env), never in git.

```text
Read AGENTS.md section 8 and CONVENTIONS section 5. Implement FCM.
1. Install and configure a Laravel Firebase package (ask which one if unsure).
2. A PushNotifier service with sendToUser(User, type, id) producing a data-only, high-priority Android message with ONLY type and id. Run it from queued jobs. Delete tokens that FCM reports as unregistered.
3. Dispatch pushes for: lead assigned (type lead_assigned), follow-up due or created (follow_up_due), missed call (missed_call), pending outcome after a connected call ends (pending_outcome, id = call id), inbound call (inbound_call).
4. An Artisan command `push:test {userId} {type} {id}` for manual checks.
5. A scheduled job that sends follow_up_due notifications for tasks due in the next 5 minutes (once per task) and an hourly reminder for unsaved pending outcomes older than 15 minutes (max 3 per call).
6. Tests with a fake notifier verifying payload content (no personal data) and dispatch points.
```

**Done when:** `push:test` produces a notification on the phone.

---

## B10 — Reverb private channels and events

**Prerequisite:** B2.

```text
Read AGENTS.md section 8 and CONVENTIONS section 6. Implement realtime.
1. Configure Reverb and routes/channels.php: private-employee.{id} authorizes only when auth()->id() equals {id}. Ensure POST /broadcasting/auth works with Sanctum bearer tokens.
2. Broadcast events (ShouldBroadcast, queued) call.updated, call.disposition_required, follow_up.changed, lead.assigned, inbound.alert with payload {"id": "..."} only. Fire them from the same places that send pushes and from status changes in the webhook handlers.
3. Tests: channel authorization (own vs other user), event payload has only id, events dispatched on status changes.
4. Document the Reverb host/port/scheme the mobile app should use and how to proxy WebSocket through nginx with TLS.
```

**Done when:** a status change broadcasts to the employee's private channel (test with a small client).

---

## B11 — Recordings to private S3 with admin-only access

**Prerequisite:** B6. **Human:** create a private S3 bucket (Block Public Access ON) and an IAM user limited to it.

```text
Read AGENTS.md section 7.
1. Start recording on eligible connected customer calls using the current Plivo mechanism (confirm Record API vs Record XML in the Plivo docs and tell me which you chose and why), with a recording-ready callback to /webhooks/plivo/recording (signature-validated, idempotent through webhook_events).
2. A job downloads the file and stores it on the private S3 disk at recordings/{branch_id}/{call_id}.mp3 (or the provided format); save only the key in recordings.
3. Admin-only endpoint GET /admin/calls/{id}/recording-url (roles super_admin and branch_admin of that branch) returning a presigned URL valid 5 minutes. This endpoint is NOT in the employee contract and must not be listed in openapi.yaml for employees.
4. Tests: employee tokens get 403 on the admin endpoint; Call resources never include recording fields; cross-branch admin gets 403; presigned URLs expire.
```

**Done when:** an admin can play a recording; employee responses contain no recording information.

---

## B12 — Minimal admin tools for the demo

**Prerequisite:** B3. Skip any part the web team already provides.

```text
Read AGENTS.md. The web team's admin panel may not be ready, so add the smallest tools to run the demo (Artisan commands only, no UI):
- `demo:assign-lead {leadId} {userId}` (assigns and sends the lead_assigned push + event)
- `demo:create-employee {branchId} {name} {phone}` (creates the user with a unique auto-generated extension and prints an activation code)
- `demo:reset-calls {userId}` (clears pending outcomes for a clean demo)
Each command must respect the same rules as the API (unique extension, branch). Add tests for extension uniqueness.
```

**Done when:** you can assign a lead and see the push on the phone.

---

## B13 — AWS staging with HTTPS (start in week 1)

**Prerequisite:** B0. **Human:** AWS account, domain, security groups.

```text
Read AGENTS.md. Prepare a prototype deployment on AWS (region ap-south-1).
1. A production docker-compose.prod.yml: nginx (TLS), php-fpm, queue worker (supervised), reverb, scheduler (cron running schedule:run every minute), with MySQL 8 and Redis either as containers with named volumes (cheapest) or noted as RDS/ElastiCache options.
2. Step-by-step instructions to: launch an EC2 or Lightsail instance, open ports 80/443 only (plus SSH from my IP), point a domain, get Let's Encrypt certificates (certbot or Caddy), set the .env, run migrations, and verify /api/v1/health over HTTPS.
3. WebSocket proxy configuration for Reverb over wss.
4. Backups: nightly mysqldump to a private S3 bucket.
5. A deploy script (pull, build, migrate --force, restart workers).
6. Confirm the Plivo webhook URLs I need to enter in the Plivo console.
```

**Done when:** `https://<your-domain>/api/v1/health` returns ok and Plivo can reach the webhook URLs.

---

## B14 — Hardening and observability

**Prerequisite:** B8, B10, B11.

```text
Read AGENTS.md. Harden the backend.
1. Rate limits for auth routes and call creation (e.g. 10 POST /calls per minute per user).
2. Structured logging with a request id; make sure no tokens or full phone numbers appear in logs. Log provider call UUIDs and webhook event keys for traceability.
3. A failed-jobs strategy (retries, backoff, alert via log) for Plivo, FCM and recording jobs.
4. Run the full test suite; add missing tests for: policies on every endpoint, webhook replay, signature failure, rate limits.
5. Run a query-count check on the busiest endpoints (/me/today, /leads, /follow-ups).
6. Produce a SECURITY_CHECKLIST.md mapping the 10 business rules to the code that enforces them.
```

**Done when:** all tests pass and the checklist maps every business rule to code.

---

## B15 — Support for acceptance and demo

**Prerequisite:** Sync 2. **Human:** work with Member A.

```text
Read AGENTS.md and shared/ACCEPTANCE_TESTS.md. Prepare the demo and verification:
1. A script or checklist to reset demo data (seed, clear calls and tasks) in under a minute.
2. A DEMO_RUNBOOK.md listing: test phone numbers, extensions, expected Plivo console settings, which logs to tail, and how to replay a webhook for the duplicate test.
3. Review all acceptance tests that involve the backend, run them, and list any failures with logs and a proposed fix.
4. Write a short architecture explanation (components, call flows for outbound and inbound, security, scalability) that the team can present.
```

**Done when:** every backend-related acceptance test passes twice in a row.

---

## Appendix — recovery prompts

**A failing test or error:**
```text
Here is the full output below. Find the root cause, explain it briefly, and propose the smallest fix. Do not weaken tests or skip security checks to make them pass.
```

**Unexpected Plivo behavior:**
```text
Plivo returned the response/callback below. Compare it with the Plivo documentation for this endpoint (tell me which page to check if you are unsure) and propose the code change. Do not guess parameter names.
```

**Security review request:**
```text
Review the diff of this task for: authorization gaps (missing policy or branch scope), non-idempotent webhook handling, secrets or phone numbers in logs, race conditions in call reservation, and recording exposure. List findings by severity with file and line.
```
