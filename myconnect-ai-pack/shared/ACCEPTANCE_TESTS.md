# Acceptance tests and sync checklists (run by both members together)

Use synthetic CRM data and designated test numbers only. Use two physical phones:
**Phone 1** = employee's registered phone with the app installed. **Phone 2** = test customer / caller.

## Sync 1 (end of week 2): outbound slice

- [ ] Web or Artisan: assign a lead to the employee. The app shows it in My Leads.
- [ ] App is on `API_MODE=live` against staging; profile loads.
- [ ] Tap Call on the lead: Phone 1 rings first; answer it; Phone 2 rings showing the **central outbound number**.
- [ ] App status goes Connecting -> Answered; CRM shows the correct employee, lead and customer-leg result.
- [ ] End the call: the outcome form opens. Save "Callback requested" with a future time: a follow-up appears in the app Follow-ups tab and in the web follow-up queue.

## Sync 2 (end of week 3): inbound, push and recovery

- [ ] Call the central inbound number from Phone 2; enter the extension; Phone 1 rings with the app **open**.
- [ ] Repeat with the app **backgrounded**, then **closed** (swipe away). Note where audio rings and whether the CRM alert (push) arrives each time.
- [ ] Answer a routed call, end it while the app is closed. Reopen the app: the pending outcome banner and form are recovered.
- [ ] Missed inbound: let a routed call time out. Exactly one history entry and one callback task. Replay the dial-result webhook: still one task.
- [ ] Open the callback task, reschedule it, call back from it.

## Sync 3 (week 4): full acceptance

| Test | Steps | Pass condition |
|---|---|---|
| **Real outbound call** | Call from an assigned lead | Employee phone rings first; customer sees the central outbound number; CRM records employee, lead and customer-leg result |
| **Background and closed app** | Inbound call with app open, backgrounded, closed; end a connected call while closed; reopen | Audio rings on the phone each time; CRM alert arrives (note any phone-brand differences); outcome form recovered |
| **Missed inbound** | Let a routed call time out; replay webhook | One history entry and one callback task; reschedule works |
| **Cross-client call block** | Leave an outcome pending. Try to call from web (or the internal web entry point) and from Android | Both return `DISPOSITION_REQUIRED`; saving from Android unlocks web; a lost-response retry returns the same call |
| **Branch isolation** | Sign in as a second-branch employee, open another branch's lead by direct request | Access denied; an authorized web admin can play a recording; employee APIs contain no recording link |
| **Install and demo** | `flutter analyze`, `flutter test`, `flutter build apk --release`; install from the team link on a second phone without the dev machine | All pass; app works end to end |

## Demo order

1. Assign a lead in the web app (or `demo:assign-lead`).
2. Open it on Android and place a real outbound call.
3. Close the app before saving the outcome; show on web that outbound calling is blocked.
4. Reopen Android, submit **Callback requested**, and show the shared follow-up.
5. Call the central inbound number and show the missed-call callback.

## Presentation outline (for the hackathon)

1. Problem and solution (one central telephony account, two numbers, shared by branches).
2. Architecture diagram: Flutter app, Laravel API, MySQL 8, Redis, Reverb, Plivo, FCM, private S3, AWS.
3. Workflows: outbound call, inbound routing, missed-call callback, disposition and the call block.
4. Security: branch isolation, policies, signed webhooks, idempotency, no recordings for employees, secrets handling.
5. Technologies and why.
6. Future scalability: horizontal scaling, Redis-backed Reverb, read replicas, iOS CallKit, embedded softphone, report exports.

## Failure log (fill in during testing)

| Date | Test | What happened | Phone model | Owner | Fixed? |
|---|---|---|---|---|---|
