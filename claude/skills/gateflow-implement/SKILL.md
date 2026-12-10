---
name: gateflow-implement
description: >-
  Takes a Jira ticket (created by gateflow-plan, or any existing ticket) from read through working,
  tested, committed code on a branch. Scout-verified single-pass plan with a hard approval gate, then
  TDD implementation with conventional commits. Stops after commit — does not review or ship (that's
  gateflow-review / gateflow-ship). Invoked as "/gateflow-implement <TICKET-KEY>".
---

# gateflow-implement

Initial input: `$ARGUMENTS`

## Phase 1 — Resolve the ticket

```
config = read .gateflow/config.json
adapter = _gateflow-shared/adapters/planning-{config.planning.backend}.sh
key_pattern = jira: /^[A-Z]+-\d+$/ | github: /^#?\d+$/   # keyed on config.planning.backend
key = match($ARGUMENTS, key_pattern)
if key is null: ask user for the ticket key; retry

bash $adapter ensure-account
ticket = $adapter get-ticket key
if ticket is null: stop — "{key} not found, or wrong {config.planning.backend} account"

present a 3-line summary (summary, status, description excerpt); confirm with user before continuing
```

## Phase 2 — Branch

```
if `git status --porcelain` is non-empty:
  ask: commit first (exit) | stash with a named ref (restore at End) | abort
  never stash/discard without this explicit choice

base = config.vcs.settings.defaultBaseBranch, else $adapter default-branch result
git checkout base && git pull --ff-only origin base
slug = lowercase(ticket.summary) -> [a-z0-9]+ joined by '-', capped at 8 words
branch = "{key}-{slug}"
git checkout -b branch

bash $adapter transition-to key activeWork
```

## Phase 3 — Scout + plan (hard approval gate)

```
scout: Read/Grep/Glob only, no edits. Every file/module claim MUST be something you actually verified
this way. Anything the ticket implies but you couldn't confirm in the working tree is labeled
UNCONFIRMED — never stated as fact.

write a single consolidated plan to docs/gateflow/plans/{key}-plan.md:
  - affected files (scout-verified)
  - approach
  - AC -> behavior map (one line per ticket AC: which file/behavior satisfies it)
  - unconfirmed areas, if any

present the plan. HARD STOP:
  do NOT write any implementation code until the user replies with one of:
    approved | approve | go | lgtm | proceed | ship it
  a revision request loops back into this phase (uncapped) — never silently reinterpret feedback

once approved, before Phase 4 starts:
  result = $adapter add-comment key --body-file docs/gateflow/plans/{key}-plan.md
  if add-comment fails: stop — Phase 4 must not begin without add-comment having succeeded
    (gateflow-ship's later plan-file deletion trusts the plan's content is already safely persisted
    in Jira; it never reads plan_comment_id itself — that id is only used within this same run, by
    update-comment)
  plan_comment_id = result.id   # held for the rest of this run — never persisted to disk, never
                                 # re-derived from "the last comment" (a teammate could comment later)
  the local plan file stays on disk, uncommitted (docs/gateflow/plans/ is gitignored, assuming
  gateflow-init's Phase 9 has run — or the .gitignore lines were added by hand; a project that adopted
  gateflow before this change and hasn't rerun /gateflow-init won't have the exclusion yet) — it's the
  working copy for the rest of this ticket's implementation, not just a one-time artifact
```

## Phase 4 — TDD implementation

```
for each behavior in the plan:
  red:   write a failing test first — never write implementation before this exists and fails
  green: minimum code to pass
  blue:  refactor for clarity, no behavior change
  verify: run the project's actual test command after each cycle

commit each logical unit separately:
  message = "<type>: {key} <description>"   # feat|fix|chore|docs|refactor|test
  exactly one line — subject only, no body, no footers, ever. If the change needs more explanation
  than one line can hold, that explanation belongs in the PR description (gateflow-ship), not the
  commit message.
  never batch unrelated behaviors into one commit

before EVERY commit: run build + lint + test for the touched packages.
  NEW warnings (introduced by this branch, vs. the branch's starting point) must be zero.
  pre-existing warnings on touched files: ask once — fix-in-scope | accept-for-branch — don't re-ask
  per commit once answered.

if work grows beyond the approved plan's scope:
  STOP — surface the growth to the user (what the plan covered vs. what's now needed).
  options: approve the expansion (re-plan) | defer to a follow-up ticket | abort
  never silently expand scope
  if re-planned: update the local plan file, then
    if plan_comment_id is unset (a resumed session — post-/clear or lossy auto-compaction dropped the
      in-memory value from Phase 3): search the ticket's comments for one authored this run whose body
      matches the prior plan file's content, and use its id in place of plan_comment_id
      if none found: fall back to a fresh add-comment key --body-file docs/gateflow/plans/{key}-plan.md
        if add-comment fails: stop — surface it; the re-plan can't proceed without some Jira record
          of the current plan content
        (accepting a possible duplicate comment as the least-bad outcome), use its returned id as
        plan_comment_id, and warn the user a duplicate plan comment may now exist on the ticket
        — that comment already holds the current plan content, so skip the update-comment call below
    if plan_comment_id was already set, or was just recovered via the search above (i.e. not the
      fresh-add-comment fallback): $adapter update-comment key --id plan_comment_id
      --body-file docs/gateflow/plans/{key}-plan.md
      (same comment stays current — never a second, orphaning-the-first comment)
      if update-comment fails: stop — surface it, don't silently continue with a stale remote copy of the plan
```

## End

```
print:
  - Ticket: {key} {ticket.summary}
  - Branch: {branch}
  - Commits: {count}
  - AC coverage: {covered}/{total} from the plan's AC -> behavior map
next steps: "/gateflow-review to check this branch, then /gateflow-ship when ready"
```

## Failure handling

| Situation | Action |
|---|---|
| Ticket not found / wrong account | Stop, exact adapter error, no guessing |
| Dirty working tree | Stop, ask (commit/stash/abort) — never act automatically |
| Base branch diverged (`pull --ff-only` fails) | Stop, do not force-reset, ask the user |
| User rejects the plan | Loop back into Phase 3 with their feedback — never loop back to Phase 2 |
| Scope expansion mid-Phase-4 | Stop, surface it, never silently proceed |
| New build/lint warnings | Fix before committing — this is a hard gate, not advisory |
| `add-comment` fails (Phase 3) | Stop, Phase 4 must not begin without a real plan_comment_id, and don't blindly retry: a comment may already exist on the ticket from the failed attempt, so check Jira before re-invoking add-comment — a retry could double-post |
| `add-comment` fails (Phase 4 re-plan fresh-fallback) | Stop, surface it — the re-plan can't proceed without some Jira record of the current plan content |
| `update-comment` fails (Phase 4 re-plan) | Stop, surface it, don't silently continue with a stale Jira copy of the plan |
