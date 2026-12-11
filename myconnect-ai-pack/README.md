# MY CONNECT — AI Build Pack

Repo-ready instructions for building the MY CONNECT Android app with AI coding tools
(Claude Code, Cursor, GitHub Copilot, Windsurf, Codex, etc.) by a two-person team
whose work never blocks each other.

## What is in this pack

```
myconnect-ai-pack/
├── README.md                  <- you are here
├── contract/
│   ├── CONVENTIONS.md         <- shared rules: errors, enums, pagination, push, realtime
│   ├── openapi.yaml           <- the API contract (source of truth for BOTH members)
│   └── CHANGELOG.md           <- one line per contract change
├── mobile/                    <- Member A (Flutter)
│   ├── AGENTS.md              <- context file for the AI tool (put at repo root)
│   └── PROMPTS.md             <- ordered prompts M0..M16
├── backend/                   <- Member B (Laravel + Plivo)
│   ├── AGENTS.md
│   └── PROMPTS.md             <- ordered prompts B0..B15
└── shared/
    └── ACCEPTANCE_TESTS.md    <- end-to-end checks both members run together
```

## Setup (30 minutes, together)

1. Create three Git repos: `myconnect-contract`, `myconnect-mobile`, `myconnect-api`.
2. Put `contract/*` in `myconnect-contract`. Both members treat it as read-only.
   A change needs a pull request approved by the other member.
3. Member A copies `mobile/AGENTS.md` to the root of `myconnect-mobile`.
   Member B copies `backend/AGENTS.md` to the root of `myconnect-api`.
4. Add the contract repo to each repo as a Git submodule at `contract/`
   (or copy the files in and re-sync at each sync point).
5. If your tool does not read `AGENTS.md`, copy it to the file your tool expects:
   - Claude Code: `CLAUDE.md`
   - Cursor: `.cursor/rules/myconnect.mdc` (or keep `AGENTS.md`)
   - GitHub Copilot: `.github/copilot-instructions.md`
   - Windsurf: `.windsurf/rules/myconnect.md`

## How to work with the AI tool (important)

- **One prompt = one session = one branch = one commit (or PR).** Start a fresh chat for
  each prompt so context stays small. The `AGENTS.md` file supplies the long-term context.
- **Run prompts in order.** Each prompt lists its prerequisites and a "Done when" check.
  Do not move on until the check passes.
- **Paste real errors back** (full stack trace, command output). Do not paraphrase them.
- **Never paste secrets** (Plivo auth token, Firebase service account, keystore passwords)
  into an AI chat. Use `.env` files and placeholders.
- **Review these by hand, even if the AI wrote them** (they are where bugs cost most):
  1. The atomic call reservation transaction (backend B5)
  2. Plivo webhook signature validation and deduplication (backend B6, B8)
  3. Authorization policies and branch scoping (backend B3)
  4. Recording access rules (backend B11)
  5. Signing config and keystore handling (mobile M1)
- **Contract first.** If a prompt seems to need a field the contract lacks, stop and open a
  contract PR. Do not let the AI invent fields on one side only.

## Suggested 4-week order

| Week | Member A (mobile) | Member B (backend) | Sync |
|---|---|---|---|
| 1 | M0–M6 | B0–B4 and start B13 (HTTPS staging) | — |
| 2 | M7–M9 | B5–B7 | Sync 1: switch app to `live`, run outbound slice |
| 3 | M10–M13 | B8–B12 | Sync 2: inbound, push, closed-app recovery |
| 4 | M14–M16 | B14–B15 | Sync 3: `shared/ACCEPTANCE_TESTS.md`, demo rehearsal |

If you only have 2 weeks, skip M11 (realtime: use polling), M12 Activity statistics,
and the Play Store track. Ship the signed APK.

## Scope reminders

- Audio uses the phone's native call screen. Flutter only starts and tracks the call.
- First deliverable is a signed Android APK. iOS and an embedded softphone come later.
- Branch setup, bulk import, telephony configuration, recording playback, and org-wide
  reports belong to the web app, not this mobile app.
- Use synthetic CRM data and designated test phone numbers.
