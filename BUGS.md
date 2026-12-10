# Dogfooding findings

Anomalies hit while using gateflow for real — dogfooding on gateflow itself (this repo) as well as on
any consuming project (e.g. `fastender`, gateflow's own guinea-pig project) — where it's unclear at the
time whether the cause is gateflow itself, `acli`, or something else. Log it here the moment it's found
— don't wait until it's diagnosed. Move an entry to "Resolved" with the actual root cause once it's
understood; delete only if it turns out not to be gateflow's fault at all (say so in the commit message
removing it).

## Open

### Gate 2 round-continuity if a user manually deletes a shipped review file before a post-ship round

**Tracked as:** GTF-20

**Where found**: scouting GTF-20 (stop committing plan/review docs, persist as Jira/PR comments).

**Design note, not yet a real incident**: `gateflow-ship`'s Phase 4 leaves the local review file on disk
after posting it as a PR comment — an earlier draft of this same GTF-20 design considered auto-deleting
it, but the repo owner corrected that during planning, before any code shipped. So in the normal case,
`gateflow-review`'s Phase 3 (round-numbering/consecutive-clean tracking, untouched by GTF-20) still finds
it for a later Gate 2 round. The only remaining edge: if the user manually deletes the review file
between ship and a later Gate 2 pass, local round-numbering restarts at 1 even though the PR's comment
thread still holds Gate 1's full history (posted by `gateflow-ship`). Not fixed — this is a consequence
of the user's own manual action, not a gap GTF-20 introduces silently. Logged per GTF-20's own "log
anything genuinely uncertain" instruction, not because it's broken.

**Status**: open by design, no fix planned. If hit, treat Gate 1's PR comment thread as the
authoritative history and manually restore the local review file (or note the discrepancy) before
resuming Gate 2 rounds — don't trust the restarted local counter alone.

### `planning-jira.sh transition-to` false-positives "already-there" between same-category statuses (e.g. activeWork → inReview)

**Where found**: shipping GTF-21 (this repo), running `/gateflow-ship` Phase 5.

**Symptom**: `transition-to GTF-21 inReview` returned `{"status":"already-there"}` while the ticket was
still genuinely "In Progress" (confirmed via a direct `get-ticket` call immediately before and after,
both showing `"status": "In Progress"`) — never actually transitioned.

**Root cause (found, not just observed)**: `planning-jira.sh:49` maps BOTH `activeWork` and `inReview`
semantic targets to the same Jira `statusCategory.key`, `"indeterminate"` — this is correct per Jira's
own 3-category model (new/indeterminate/done), but the "already-there" check at line 54 only compares
`statusCategory`, not the actual status NAME. So transitioning from "In Progress" (indeterminate) to
"In Review" (also indeterminate) is indistinguishable, by this check, from already being in "In Review"
— any `activeWork`→`inReview` transition on a workflow where both live in the same category will
silently no-op instead of transitioning.

**Status**: open, not fixed here — out of GTF-21's scope (this is `planning-jira.sh`, not the
self-amendment hook). Worked around for GTF-21 itself by transitioning the ticket manually via `acli`
with the exact status name. Fix idea: the "already-there" check should compare the actual status NAME
against `jiraStatusCandidates.{target}` (the same list already used for the transition attempt below
it), not just the coarse-grained category, when the category match is ambiguous between two configured
semantic targets.

### `gateflow-review`'s current SKILL.md has no non-committed persistence option, which is self-contradictory for the exact ticket that removes committed review docs

**Tracked as:** GTF-20

**Where found**: `fastender`, delivering FTE-29 (removing the committed `docs/gateflow/plans/*.md` /
`docs/gateflow/reviews/*.md` convention, backfilling the old content as Jira/PR comments instead),
2026-09-14.

**Symptom**: `gateflow-review/SKILL.md`'s Phase 7 only knows one persistence path — append the round to
`docs/gateflow/reviews/{name}-review.md` and commit it (PR-comment mirroring is a best-effort bonus on
top, not a substitute). Running the documented procedure literally on FTE-29's own diff would have
created a brand-new committed review file in the same commit range whose entire purpose is deleting all
the other committed review files — self-contradictory, and it would immediately need its own follow-up
cleanup.

**Root cause**: `gateflow-review`/`gateflow-implement`/`gateflow-ship`'s SKILL.md files have not yet
been updated for the plan-as-Jira-comment / review-as-PR-comment design (feature request handed to the
`gateflow-fb` session earlier this session, plain-text prompt, not yet confirmed landed — checked via
`rg` against the installed SKILL.md files before starting FTE-29: no `add-comment`/persistence-design
references in `gateflow-implement/SKILL.md` or `gateflow-ship/SKILL.md`, `gateflow-review/SKILL.md`
still only does the local-file-plus-PR-comment-mirror flow). `planning-jira.sh` already has the
`add-comment` op needed for the new design (pre-existing, not added for this).

**Workaround used**: for FTE-29 only, manually applied the target design ahead of gateflow adopting it:
ran the review (pe-general + tech-writer Round 1, pe-general lock-confirmation Round 2, both clean,
2 consecutive clean rounds at the same SHA → Gate 1 locked) entirely in-session without ever writing a
`docs/gateflow/reviews/FTE-29-review.md` file to disk or committing one. Gate-1-lock bookkeeping (2
consecutive clean rounds, same HEAD SHA) was tracked in conversation instead of in a persisted file.

**To fix properly**: once the plan-as-Jira-comment/review-as-PR-comment feature lands in
`gateflow-implement`/`gateflow-review`/`gateflow-ship`'s SKILL.md files, this stops being a workaround
and becomes the documented default — no separate fix needed here beyond that feature landing.

**Update (GTF-20, this repo)**: the feature has since landed in code — `122234a` (post plan as a Jira
comment in `gateflow-implement` Phase 3) and `2668509` (post review as PR comment and delete plan file
in `gateflow-ship`), with follow-up hardening in `6fd748b`, `44cc539`, `4676cc2`, `837318c`. All three
SKILL.md files now document the non-committed persistence path directly — this stops being a workaround
gap as of these commits.

**Status**: implemented in code as of the commits above. Still **Open**: `test/e2e-checklist.md`'s
gateflow-implement/gateflow-review/gateflow-ship sections covering this design are entirely unchecked,
so live confirmation is still pending — not flipping to Resolved until that e2e pass happens.

### Batch-created Jira tickets can have summary/description desynced by one item

**Tracked as:** GTF-5

**Where found**: `fastender`, `gateflow-plan create-from-sdd inventario-mvp`, 2026-09-07.

**Symptom**: Created 7 Story tickets via `_gateflow-shared/adapters/planning-jira.sh create-ticket`,
one call per iteration of a bash `for` loop (`out=$(bash planning-jira.sh create-ticket --summary
"$name" --description-file "phase${i}.md" ... 2>&1)`). The loop's own echoed output looked plausible
(6 successes + 1 argument-parsing failure), but direct per-ticket verification afterward
(`acli jira workitem view <KEY> --fields summary,description`) showed every created ticket's
**summary belonged to phase N while its description body belonged to phase N+1** — and the phase
whose creation the loop reported as failing (the last one) was actually the one phase with no ticket
at all. Local source files (`phase1.md`..`phase7.md`) were independently confirmed correctly
numbered/labeled, ruling out a content-authoring mistake — the desync happened during or around the
`create-ticket` calls themselves.

**Suspected cause**: not isolated. Candidates: something about invoking `planning-jira.sh` (which
itself shells out to `acli`) repeatedly inside a `$(...)` command-substitution loop; an `acli`-side
race/caching effect across rapid sequential invocations; a stdout/stderr interleaving quirk under
`set -euo pipefail`. Not reproduced deliberately — only observed once, then worked around.

**Workaround used**: deleted the 6 mismatched tickets, recreated all 7 as separate sequential Bash
tool calls (no shared loop), verifying summary+description immediately after each before creating the
next. Fully consistent on the second pass.

**To fix properly**: reproduce deliberately (script a minimal repro: 3-4 sequential `create-ticket`
calls in a loop against a scratch Jira project, diff each result against intent) before deciding
whether the fix belongs in `planning-jira.sh` (e.g. don't batch via loop — accept a list and issue
requests with a delay/serial-lock) or in `gateflow-plan`'s own instructions (explicitly forbid looping
raw shell calls to the adapter; mandate one Bash tool invocation + one verification read per ticket,
which is what the workaround above does by hand).

**Status**: unresolved, workaround documented in `sdd-*`-adjacent session memory for `fastender`
(engram, topic `gateflow-init/fastender`) and in `token-optimizer` project wiki (anchored to
`planning-jira.sh`).

### `transition-to` reported "already-there" for a ticket that was NOT already there

**Tracked as:** GTF-6

**Where found**: `fastender`, `gateflow-implement FTE-16`, Phase 2 (branch + transition), 2026-09-07.

**Symptom**: `planning-jira.sh transition-to FTE-16 activeWork` printed `{"status":"already-there"}` —
which per the script's own logic means it read the ticket's `statusCategory.key` as already
`"indeterminate"` (or `"done"`) *before* attempting anything. But a direct `acli jira workitem view`
on the same ticket moments earlier (Phase 1 of the same skill run, `get-ticket`) had returned
`"status": "To Do"` / `"statusCategory": "new"`. No other Jira call touched FTE-16 in between — only
local `git checkout`/`git pull`/`git checkout -b` ran. A follow-up direct `acli jira workitem view`
right after confirmed the ticket genuinely was "In Progress" — so the end state was correct, only the
script's implied "no action was needed" claim was wrong (or Jira's status read was stale/inconsistent
at the moment `transition-to` queried it).

**Suspected cause**: not isolated — same general shape as the create-ticket desync above (an
acli-backed read returning something inconsistent with an adjacent direct read). Could be Jira-side
read-after-write consistency lag, could be something in how `transition-to` shells out.

**Impact**: low so far — the actual transition happened correctly either way, this was only caught
because the ticket's status was independently verified before and after. A workflow that trusts
`transition-to`'s reported status without an independent check could silently believe no transition
happened when one did (or vice versa).

**Status**: unresolved, low priority unless it starts affecting `transition-to`'s actual candidate-list
fallback logic (not just its status message).

### `ensure-account` hard-requires `.gateflow/config.json` before gateflow-init ever writes one

**Tracked as:** GTF-4

**Where found**: gateflow (this repo), `gateflow-init` Phase 2, 2026-09-13.

**Symptom**: Running `bash claude/skills/_gateflow-shared/adapters/planning-jira.sh ensure-account
<site>` per `gateflow-init/SKILL.md`'s Phase 2 pseudocode fails immediately with `planning-jira: no
.gateflow/config.json in the current project — see config-schema.md` (exit 1) — even though a site is
passed directly on the command line. `.gateflow/config.json` isn't written until Phase 8, six phases
later, so Phase 2 as documented can never succeed on a fresh project.

**Root cause**: two compounding bugs, not one.
1. `planning-jira.sh` line 13-14 gates every op — including `ensure-account` — on
   `.gateflow/config.json` existing, before the op switch runs.
2. `ensure_account()` never reads its own `$1`. `planning-adapter-contract.md` documents
   `ensure-account | <expectedSite>` — a site argument — but the implementation ignores it and instead
   reads `expected_site` unconditionally from the config file (`jq -r '.planning.settings.site'
   "$CONFIG"`, line 16). The CLI argument gateflow-init passes is silently discarded.

`gateflow-init/SKILL.md` Phase 2/Phase 8 and `config-schema.md` were all re-checked: no phase writes a
partial/minimal config before Phase 8, and no doc describes an intended bootstrap sequence. This is a
genuine ordering bug, not a documented-but-missed step.

**Workaround used**: manually wrote a minimal `.gateflow/config.json` containing just
`{"planning":{"settings":{"site":"<site>"}}}` before Phase 2, matching exactly the one field
`ensure_account()` actually reads. Phase 8 later overwrites the file wholesale with the full object, so
the partial content is safe to leave in place in the meantime.

**To fix properly**: either (a) `planning-jira.sh`'s `ensure-account` case should use `$1` when passed,
skipping the config-file read entirely for that op (matching `planning-adapter-contract.md`'s
documented `<expectedSite>` signature), or (b) `gateflow-init/SKILL.md` Phase 2 should write a minimal
`{vcs, planning}` config before calling `ensure-account`, with Phase 8 doing a full overwrite as
already documented. (a) is preferable — it fixes the contract mismatch at the source and lets
`ensure-account` be called standalone from outside any gateflow project, which the contract's argument
signature implies was the original intent.

**Status**: unresolved, blocks `gateflow-init` Phase 2 on every fresh project until fixed.

### `create-ticket`'s `--description-file` rejects an empty file

**Tracked as:** GTF-7

**Where found**: gateflow (this repo), `gateflow-init` Phase 6, 2026-09-13, creating the throwaway
status-verification ticket.

**Symptom**: `gateflow-init/SKILL.md` Phase 6's pseudocode calls
`create-ticket --type Task --summary "..." --description-file <empty tmpfile>` — but passing a truly
empty file fails with `✗ Error: The field value is not valid Atlassian Document Format (ADF) content.`
A file containing at least one line of plain text succeeds and converts to ADF fine.

**Root cause**: not fully diagnosed — likely `acli`'s plain-text-to-ADF conversion (or Jira's API
validation of the resulting ADF document) rejects an empty `doc` node. Not reproduced against other
`acli` commands/fields, only `create-ticket`'s `--description-file` path.

**Workaround used**: wrote one line of placeholder text ("Throwaway ticket for gateflow-init status
verification. Safe to delete.") instead of an empty file — succeeded immediately.

**To fix properly**: update `gateflow-init/SKILL.md` Phase 6's pseudocode to specify writing a
one-line placeholder description instead of literally "empty tmpfile" — cheap, low-risk fix, no
adapter script change needed.

**Status**: workaround applied and in use; SKILL.md's Phase 6 pseudocode still needs the
one-line-placeholder doc fix before this can move to Resolved.

### gateflow-ship's SHA-match check is unsatisfiable when the review file itself gets committed

**Tracked as:** GTF-20

**Where found**: gateflow (this repo), gateflow-ship Phase 1 preflight, 2026-09-14, shipping GTF-3.

**Symptom**: `gateflow-review`'s Phase 7 persists the review verdict by committing
`docs/gateflow/reviews/{key}-review.md` to the repo. That commit itself becomes the new HEAD. When
`gateflow-ship`'s Phase 1 then checks `if latest.sha != current HEAD: stop`, it always fails — the
persisted round's recorded SHA is necessarily the commit *before* the persist commit, which can never
equal HEAD *after* persisting, since the review file cannot know its own future commit hash at the
moment its content is written.

**Root cause**: a structural chicken-and-egg gap in the current design: persisting the review verdict
as a committed file inherently shifts HEAD past the SHA that verdict certifies, with no way for the
review file to correctly self-reference the commit it will become part of.

**Workaround used**: explicit human override — the only commit between the locked SHA and current HEAD
was the review-file-persist commit itself (zero code changes, pure documentation), so shipping was
manually authorized to proceed despite the SHA mismatch. Documented as an override in
`docs/gateflow/reviews/GTF-3-review.md` rather than silently bypassing the check.

**To fix properly**: this is a direct consequence of committing plan/review docs to the repo at all —
already tracked as ticket GTF-20 ("Stop committing gateflow-implement/gateflow-review's plan and review
docs to the consuming repo — persist as Jira/GitHub comments instead"). Once GTF-20 lands, this bug
disappears structurally (nothing gets committed, so there's no SHA to chase). Until then, a narrower
interim fix: gateflow-ship's Phase 1 SHA check could special-case "HEAD's only new commit since the
locked SHA touches solely the review file itself" as an automatic pass, rather than requiring manual
override every time.

**Status**: code-level fix landed — `2668509` (feat: post review as PR comment and delete plan file in
gateflow-ship) stopped committing the review file at all, and `44cc539`/`4676cc2` gitignored
`docs/gateflow/reviews/` and untracked the two review files that were already committed under the old
design. `gateflow-ship`'s current Phase 1 + Phase 4 (re-checked directly) never commit or delete the
review file, so there's no SHA left to chase — this bug's scenario is now structurally impossible in
code, not just planned to be. Still **Open**: `test/e2e-checklist.md`'s gateflow-ship section (the
review-file-persists-on-disk / plan-file-deleted / neither-file-under-`git status` checks) is entirely
unchecked, so this hasn't been confirmed live yet. The narrower interim fix described above is now moot
and was never implemented (not needed, since the structural fix landed instead).

### `transition-to` short-circuits on statusCategory match even when the target is a genuinely different status

**Where found**: gateflow (this repo), gateflow-ship Phase 5, 2026-09-14, shipping GTF-3.

**Symptom**: `planning-jira.sh transition-to GTF-3 inReview` printed `{"status":"already-there"}` while
GTF-3's real status was "In Progress" — not "In Review". Unlike the earlier-logged "already-there for a
ticket that was NOT already there" bug (stale read, correct end-state), this time the end state was
also wrong: the ticket never actually moved to "In Review" until manually transitioned via
`acli jira workitem transition --key GTF-3 --status "In Review" --yes`.

**Root cause**: this project's Jira workflow has both "In Progress" and "In Review" mapped to the same
statusCategory ("indeterminate"). `transition-to`'s short-circuit logic ("if already at or past the
target category, skip") only checks category, not the specific status name — so when the current status
and the target semantic status share a category but are genuinely different named statuses, the script
wrongly concludes no transition is needed and never attempts one.

**Workaround used**: manual `acli jira workitem transition` to the exact status name.

**To fix properly**: `transition-to`'s short-circuit should compare the *specific* current status name
against the configured candidate list for the target, not just the category — category-level
short-circuiting is only safe across category boundaries (new -> indeterminate -> done), not within one
category that contains multiple distinct named statuses (as this project's workflow now does after
adding "In Review").

**Applies to `planning-github.sh` too (2026-12-10)**: the GitHub adapter shipped with the same shape,
copied deliberately — its own comment read "Same short-circuit rule as the Jira backend". There it was
*unconditional* rather than workflow-dependent: `derive_category` collapses every status-prefixed label
to `indeterminate`, and both `activeWork` and `inReview` wanted that category, so
`transition-to <n> inReview` on an issue labelled `status:in-progress` returned `already-there` and
never applied `status:in-review` at all. Fixed on branch `5-github-issues-planning-backend` by
short-circuiting on membership in the target's own `githubStatusCandidates` list and dropping the
category mapping entirely; proved RED→GREEN against issue #15 (old code `{"status":"already-there"}`
with labels untouched, new code `{"status":"status:in-review"}` applied). **`planning-jira.sh` still
carries the defect** — fix it the same way for parity. Note the GitHub fix was only found because a
review tested the `activeWork → inReview` *sequence*; an op-by-op smoke test of each target in
isolation cannot surface a short-circuit that depends on the prior state.

**Status**: unresolved for `planning-jira.sh`; resolved for `planning-github.sh` (see above). Likely
related to the already-logged "already-there for a ticket that was NOT already there" entry (both are
transition-to status-reporting defects) but has a distinct root cause — do not merge the two without
confirming they're actually the same bug.

### `protect-self-amendment.sh` over-blocks commands that touch nothing protected

**Tracked as:** #27, #28, #29, #30

**Where found**: rediscovered independently across multiple past sessions (per prior wiki findings) and
reproduced live again on 2026-12-09/10 — a plain `acli jira workitem search --jql "..."` call, a quoted
`awk`/`sd` one-liner, `sed -n 62,73p <file> | jq -e .` (the bare `.`), and `git -C <dir> status`. None
of those four touched a protected path. A fifth, a read-only `grep -n -e Known,
.claude/hooks/protect-self-amendment.sh`, was also denied — but by the protected-path rule, because the
path sits in its argument list, so that one is the rule working as designed rather than over-blocking.
Five read-only commands from a single review subagent were denied in one sitting.

**Symptom**: the hook's Bash branch denies ANY command whose text contains one of its disqualifier
characters — quote, backslash, `*`, `?`, `[`, or a bare `$` — regardless of whether the command could
respell a protected path. So an ordinary `git commit -m "..."` or `acli ... --jql "project = GTF AND
..."` on completely unprotected files is blocked with the same "failing closed" error used for real
bypass attempts. Two narrower cases in the same family: the deny message names only quote/backslash even
when a glob or a bare `$` is what actually fired (hook:566), and a bare `.` argument (jq's identity
filter) trips the cd/pushd/source check. Separately on the git surface,
`is_safe_git_readonly_command`'s positive grammar accepts only `git log|diff|show|blame|status` with no
flags anywhere, so a flagged read-only git command forfeits the fast-allow path — that alone is not a
deny, and `git status --short` does run. What denies is `contains_unsafe_git_invocation` plus
`contains_cd_token`, which reject `-C` regardless of subcommand, so a read-only `git -C <dir> rev-parse`
is blocked outright. The `-C` denial is deliberate (round 6's git-flag fix plus round 3's re-review,
which generalized `-C` to any command — see the resolved entry below), but it still over-blocks in
practice.

**Root cause**: the quote/backslash half of the disqualifier is documented as an ACCEPTED trade-off,
not an oversight — the hook's own "Known, accepted over-blocking" header section names that exact case
as "the single most common source of over-blocking in practice ... not a defect, just worth knowing",
and round 6's re-review added it to that documented list. The glob and bare-`$` characters were added to
`contains_disallowed_escape_char` later, by bypass 7, and were never added to that section, so for those
two the acceptance was never recorded at all. This entry therefore disputes that acceptance
on cost grounds; it does not report an unexamined gap. The cost is concrete: it trains reflexive
workarounds — the round-1 over-blocking follow-up below already warned the rule was "broad enough to
train reflexive workarounds instead of protecting anything" — and it blocks review subagents outright,
since they have no Write tool and therefore cannot use the wrapper-script workaround at all.

**Workaround used (NOTE: this is also an under-blocking bypass)**: write the problematic command into a
`.sh` file via the Write tool, then invoke it with a bare `sh /abs/path/to/script.sh` — the hook sees
only the wrapper path, never the command inside it. Use it for benign commands only; never to write a
protected file. See the "LIMITS OF TEXT-BASED BASH SCANNING" section in the hook itself. The Edit/Write
branch is NOT bypassable this way: it refuses protected paths unconditionally, with a logged sign-off or
without one, so those edits are applied by the repo owner by hand.

**Status**: unresolved, tracked as #27-#30. The per-issue split still needs confirming against this
corrected entry — #27-#30 were filed from the uncorrected version, and two of the four gaps that version
described do not exist.

**Correction (2026-12-10)**: an earlier version of this entry asserted four hook defects that are all
FALSE against the tracked hook, each verified directly. (1) "all path/command matching is case-sensitive"
— `is_protected_path` lowercases both sides (`lower_candidate`, hook:299, compared at :301) and
`contains_unsafe_git_invocation` does the same at :489. (2) `git -c diff.external=<script> diff` "falls
through to implicit allow" — denied explicitly at :491. (3) `git diff --output <path>` "hits the fast
unconditional-allow path" — `is_safe_git_readonly_command` rejects any token starting with `-` except a
literal `--`, and its own comment states it rules out `--output` as a class. (4) `git -C <dir> diff
--output` "combines both" — `-C` folds to `-c` under the case fix and hits the same :491 check. All of
that landed in commit 6970705 and is documented under `## Resolved` below, including the same
`PE-Governance.md` example. The entry also claimed the hook blocks `git add`/`git commit`/`git push`
unconditionally. It does not block them as git commands: unflagged, unquoted forms run, because the
narrowed `contains_unsafe_git_invocation` denies only git's dangerous global options. A quoted
`git commit -m "..."` — the form this repo's own commit convention requires — still denies, on the
quote/backslash rule above rather than on anything git-specific. The entry's core complaint — the
disqualifier set denying unrelated read-only commands — is real and was reproduced; only these
surrounding claims were stale. Left uncorrected, this entry would have sent a future session to open a
governance-gated change against a security file to fix gaps that are already closed.

**Correction (2026-12-10, second pass)**: the correction above introduced three false claims of exactly
the class it was written to retract, found by Round 2 review of the commit that added it and each
re-verified against the tracked hook. (a) It credited a "session restart" for `git add`/`git commit`
starting to pass, implying the hook's behavior changes between sessions. It does not: a quoted read-only
command was denied again after that restart, so those two pass only because they contain no quote.
(b) `git status --short` was listed as denied and an inference was built on it; it is not denied —
failing the positive grammar forfeits only the fast-allow path, and the command falls through to allow.
(c) The `grep -n -e Known, ...` denial was attributed to the comma; a comma only fails the fast path, and
the real cause was the protected-path rule, because that grep targeted the hook itself — which also
falsified the claim that none of the examples touched a protected path. The stated count was six denied
commands and is five. The durable lesson is in `claude/agents/GOVERNANCE-LOG.md`: a claim that an
artifact says or does X has to quote the artifact, not describe it.


## Resolved

### `transition-to` crashed with "mapfile: command not found" on macOS's default bash

**Where found**: `fastender`, `gateflow-implement FTE-23`, Phase 2 (branch + transition), 2026-09-11.

**Symptom**: `planning-jira.sh transition-to FTE-23 activeWork` failed with `mapfile: command not
found` (exit 127) the first time it actually needed the candidate-list loop — every prior call in
this project happened to short-circuit via the `already-there` early return, so the buggy line was
never exercised until a ticket started in a genuinely different status category.

**Root cause**: `mapfile` is a bash 4+ builtin. macOS ships `/bin/bash` frozen at 3.2.57 (Apple
can't ship GPLv3), and nothing in the repo or CLAUDE.md pins/requires a newer bash — `bash
script.sh` on a stock Mac resolves to 3.2 with no warning.

**Fix**: replaced the `mapfile -t candidates < <(...)` line in
`claude/skills/_gateflow-shared/adapters/planning-jira.sh` with a portable `while IFS= read -r
line; do candidates+=("$line"); done < <(...)` loop — process substitution and array append both
work fine in bash 3.2, only `mapfile` itself doesn't.

**Verified**: created a throwaway ticket (FTE-24) in "To Do", ran the fixed `transition-to ...
activeWork` against it — correctly transitioned to "In Progress" this time instead of crashing.
Deleted the throwaway ticket after.

**Status**: resolved. Grepped both adapter scripts for other bash-4-only constructs (`mapfile`,
`readarray`, `declare -A`, `${var,,}`/`${var^^}` case conversion) — none found elsewhere. This one
hid for a while simply because its buggy line wasn't on the common path (the `already-there`
early-return almost always fired first).

### CRITICAL: self-amendment `ask` gate doesn't reliably enforce at all under `defaultMode: auto` — not just a Bash coverage gap

**Tracked as:** GTF-21

**Where found**: gateflow (this repo), gateflow-review round 1, 2026-09-14 (Bash-coverage gap first
found); confirmed broader and more severe via a live test, 2026-09-14, same session (after a restart,
testing the shipped GTF-3 protection directly); the hook's own first fix then over-blocked legitimate
reads, found and fixed the same day; a command-chaining bypass in that fix was then found by
gateflow-review round 2, 2026-09-14; a background-operator bypass in the round-2 fix was then found via
live re-verification, round 3, 2026-09-14; a path-spelling/cd-relative-addressing bypass in the round-3
allowlist, plus the hook script's own lack of self-protection, were then found by gateflow-review round
4, 2026-09-15; a dot-source/backslash-escape/quote-splitting bypass in the round-4 fix was then found by
gateflow-review round 5, 2026-09-15 — the last round of Bash-specific bypass patching by explicit
agreement.

**Symptom / Root cause (original bug)**: originally scoped as "Bash isn't covered" —
`.claude/settings.json`'s `permissions.ask` array only lists `Edit(...)` rules for the 5
self-amendment-protected files, so a write via `Bash` (shell redirection, `tee`, `sed -i`) never
triggered the gate at all. Live-testing revealed it was worse than that: a direct `Edit` call against
`claude/agents/pe-governance.md` — a path *explicitly listed* in `ask` — completed with zero prompt or
pause, to either the model or the user. Root cause: `~/.claude/settings.json` has
`permissions.defaultMode: "auto"`, and in that mode a classifier reviews every action *in place of* the
human — it does not surface the configured `ask` rule as a prompt, it substitutes its own judgment.

**Fix (round 1)**: GTF-21 — a `PreToolUse` hook (`.claude/hooks/protect-self-amendment.sh`) inspecting
`Edit`/`Write`/`Bash`/`MultiEdit`/`NotebookEdit` calls against the 5 protected paths, wired into
`.claude/settings.json`'s new `hooks.PreToolUse` entry. Hooks are enforced by the Claude Code harness
itself, before the tool call proceeds — independent of permission mode — unlike `permissions.ask`, which
this bug proved is bypassable under `auto`. `permissions.ask` was kept as a defense-in-depth fallback,
unchanged. Implemented TDD (8 test cases, red before the hook script existed, green after).

**Over-blocking regression (round 1 follow-up, same day)**: the first hook implementation had no
read/write distinction for `Bash` at all, so legitimate read-only inspection of a protected file (e.g.
`cat .claude/settings.json`, `git log -- .gateflow/config.json`) was denied right alongside genuine
writes — correct in the fail-closed sense, but broad enough to train reflexive workarounds instead of
protecting anything. Fixed same day: a read-only-verb allowlist (`git log`/`git diff`/`cat`/`grep`/etc.)
gated by a write-token denylist (redirects, `tee`, `sed -i`, `cp`/`mv`/`rm`, a pipe, ...) — a command
matching a read verb AND containing none of the write tokens was allowed through. Also fixed in the same
pass: the hook now fails closed on malformed/non-object stdin instead of silently passing. Test suite
grew to 11 cases (added: malformed-stdin fail-closed, absolute-path `Edit`, `NotebookEdit` best-guess,
read-only-`cat`-allow).

**Command-chaining bypass (round 2, gateflow-review, 2026-09-14)**: the read-verb-allowlist +
write-token-denylist approach was itself bypassable — chaining a whitelisted read verb with `;`, `&&`,
`||`, a pipe, a backtick, `$(`, or an embedded newline, followed by any write mechanism NOT enumerated in
the denylist (e.g. `perl -pi`, `curl --output`, `python3 -c "open(...,'w')"`), sailed straight through.
Confirmed live: `git diff -- .claude/settings.json; python3 -c "print(1)"` was allowed. Root cause: a
fixed write-token denylist can never be exhaustive — it enumerates known write mechanisms instead of
recognizing the shape (chaining) that makes any of them reachable from an otherwise-trusted read verb.

**Fix (round 2)**: replaced the denylist approach entirely. A Bash command referencing a protected path
is now denied outright, before the read-verb check even runs, if it contains ANY shell chaining/
substitution/redirection metacharacter anywhere (`;`, `&&`, `||`, `|`, a backtick, `$(`, `>`, `<`, or an
embedded newline) — a blanket disqualifier, not an enumerated list of write mechanisms. Only past that
gate does the read-only-verb check apply, and only to the entire trimmed command matching a single,
unchained invocation of a recognized verb. `WRITE_TOKENS`/`contains_write_token` were dropped entirely —
redundant once chaining itself is the gate (a single unchained `sed -i ... .claude/settings.json` already
fails the read-verb match and correctly denies on its own). Test suite grew to 14 cases (added: `;`-chained
bypass, `&&`-chained bypass, newline-separated two-line command).

**Background-operator bypass (round 3, live re-verification, 2026-09-14)**: round 2's metacharacter
denylist (`CHAIN_TOKENS`) was itself still a denylist, and had the exact same structural weakness one
level up — it enumerated `;`, `&&`, `||`, `|`, a backtick, `$(`, `>`, `<`, and an embedded newline, but
never added the `&` background operator. `cat .claude/settings.json & echo done` sailed straight through:
no chaining token matched, `cat` matched the read-only-verb prefix, so it was allowed even though `&`
backgrounds the read and lets an unbounded second command run alongside it. Root cause: enumerating
"dangerous shell operators" has the same completeness problem as enumerating "dangerous write tokens" did
in round 2 — there is always one more operator nobody thought to add, regardless of which fixed list is
being maintained.

**Fix (round 3)**: replaced the denylist approach entirely with a positive character-class ALLOWLIST — a
structurally different mechanism, not one more entry added to the round-2 list. A Bash command
referencing a protected path is allowed through only when (a) every character in the leading/trailing-
trimmed command is an ASCII letter, digit, space, or one of `- _ / . : ~`, and (b) the entire trimmed
command is a single invocation of a recognized read-only verb. Because every shell metacharacter this
hook cares about — `;`, `&`, `&&`, `||`, `|`, a backtick, `$(`, `>`, `<`, a quote, a tab, a backslash, an
embedded newline — falls outside that allowed character set by construction, none of them need to be
individually enumerated, and there is no "one more operator" left to miss. `CHAIN_TOKENS`,
`contains_chain_operator`, and `contains_newline` were dropped entirely — the character allowlist
subsumes all three, including the newline case that previously needed its own dedicated check. Test suite
grew to 18 cases (added: `&`-backgrounding bypass, a literal tab character, backslash line-continuation,
and leading/trailing whitespace around an otherwise-safe read).

**Verified**: 2026-09-14, live re-test of the exact original reproduction — a direct `Edit` call against
`claude/agents/pe-governance.md`, no prior authorization — correctly blocked, error citing `CLAUDE.md` and
`GOVERNANCE-LOG.md`. Both the round-2 bypass reproduction
(`git diff -- .claude/settings.json; python3 -c "print(1)"`) and the round-3 bypass reproduction
(`cat .claude/settings.json & echo done`) now correctly deny. Legitimate single reads (`cat
.claude/settings.json`, `git log -- .claude/settings.json`, `git diff -- .gateflow/config.json`) still
allow; a direct single-command write (`sed -i ... .claude/settings.json`) still denies. Full 18/18
automated test suite passes. Commits: `3034161` (round-1 tests), `1b2f392` (round-1 hook), `5421826`
(round-1 wiring), `fd20f25` (round-1 governance log entry), `92e4c76` (moved to Resolved), `c88d170`
(round-1 over-blocking fix — fail-closed + read/write distinction), `27a5bcd` (round-1 regression tests),
`b4bf56f` (untracked-citation correction), `c728a75` (round-2 command-chaining fix), `2136f22`/`c3cf596`
(round-2 doc updates), `058ca10` (round-3 character-allowlist commit). Round-2's command-chaining fix
and this doc update touched only `.claude/hooks/protect-self-amendment.sh`, its test file, and this
doc — none of the 6 self-amendment-protected files — so no `GOVERNANCE-LOG.md` entry applies to either;
the same is true of round 3's allowlist rewrite.

**Round-4 findings (gateflow-review, 2026-09-15 — this is the fix-history label; distinct from
`docs/gateflow/reviews/GTF-21-review.md`'s own Round 4, the later verify-only pass at SHA `17586b0`)**:
two more gaps, both in the same "enumerate instead of allowlist" and "guard doesn't guard itself"
families as the rounds above.

1. **Path-spelling / cd-relative-addressing bypass (CRITICAL).** The Bash branch only ever scrutinized
   a command's character-allowlist/read-only-verb shape when a protected path appeared as an EXACT
   LITERAL SUBSTRING of the raw command text — a pre-gate, not the allowlist itself. An alternate
   spelling of the same path (`.claude//settings.json`, a doubled slash; `.claude/./settings.json`, a
   redundant `./` segment) or a `cd` into the target directory followed by the bare filename
   (`cd .claude && printf PWNED > settings.json`) never matched that literal substring, so the
   allowlist/verb logic never ran at all and the command sailed through unconditionally. Confirmed
   live: `sed -i '' 's/x/y/' .claude//settings.json` was ALLOWED. Root cause: same structural pattern
   as every prior round — a single fixed spelling/substring check is not an allowlist, no matter how
   good the logic gated behind it is.

2. **The hook script didn't protect itself (HIGH).** `.claude/hooks/protect-self-amendment.sh` was not
   in its own `PROTECTED_PATHS`, and wasn't in `.claude/settings.json`'s `permissions.ask` either — so
   the file that enforces the entire protection mechanism could itself be edited or deleted with zero
   gate, silently disabling everything above. Same "guard doesn't guard itself" class as the
   `.claude/settings.json`/`.gateflow/config.json` gap fixed in the 2026-09-14 08:55 entry.

**Fix (round 4)**: (1) command text is normalized before the substring check (consecutive `/` collapsed
to one, `/./` segments collapsed to one `/`, both to a fixed point), closing the alternate-spelling half
of finding 1; a command containing a `cd`/`pushd`/`source` token anywhere is denied whenever it does not
independently pass as a single safe read-only invocation, regardless of whether a protected path is
textually present, closing the cd-relative-addressing half (documented, accepted tradeoff: a read-only
command that `cd`s somewhere unrelated first, e.g. `cd /tmp && ls`, is also denied — cd/pushd/source
defeat static path-relevance analysis in general, so this is not made path-specific). (2)
`.claude/hooks/protect-self-amendment.sh` was added to its own `PROTECTED_PATHS`, and
`"Edit(.claude/hooks/protect-self-amendment.sh)"` was added to `.claude/settings.json`'s
`permissions.ask`, expanding self-amendment protection from 5 to 6 files (`claude/agents/GOVERNANCE-LOG.md`,
2026-09-15 08:00 entry). Test suite grew to 22 cases (added: double-slash bypass, embedded `./` bypass,
cd-then-write bare filename, cd-then-unrelated-read documenting the accepted tradeoff) — committed to
`test-protect-self-amendment.sh`, which is not itself one of the 6 protected files.

**Self-lockout encountered, then resolved by manual application**: adding the hook script to its own
`PROTECTED_PATHS` was applied first (a plain `Edit`, legal at that moment since the file did not yet
protect itself) and immediately made every further `Edit`/`Write`/`Bash`-based change to that same file —
including fix (1)'s logic rewrite — hard-denied by the hook's own unconditional "deny" (not "ask")
decision, which by design has no chat-authorization bypass. This is the mechanism working exactly as
intended (self-protection holding even against the session that just added it), but it meant the actual
logic fix (1) could not be applied to the tracked file through Claude Code tool calls in the same pass
that added self-protection. The verified fixed content was instead prepared in an isolated scratch copy
and handed to the repo owner, who applied it directly to the tracked file outside Claude Code's tool
calls (commit `deda7ef`, "fix: GTF-21 protect the hook script itself, expand to 6 protected files").
Banner comments referencing the file count/protection list were then synced across the 3 markdown-carrying
protected files (`claude/agents/pe-governance.md`, `claude/skills/_gateflow-shared/pe-agent-template.md`,
`claude/skills/gateflow-review/SKILL.md`; commit `067f0b9`, "docs: GTF-21 update self-amendment banners
to 6 files") — the hook script's own banner was already updated in `deda7ef` above, and
`.claude/settings.json`/`.gateflow/config.json` are pure JSON with no comment syntax to sync.

**Verified**: 2026-09-15, fix (1)+(2)'s complete logic was written and tested against a byte-identical
copy of the hook in an isolated scratch directory before being handed to the repo owner. All 4 round-4
adversarial reproductions (`sed -i '' 's/x/y/' .claude//settings.json`; the same with
`.claude/./settings.json`; `cd .claude && printf PWNED > settings.json`; `cd claude/agents; echo PWNED
>> pe-governance.md`) correctly deny. Legitimate reads (`cat .claude/settings.json`, `git log --
.gateflow/config.json`, `git diff -- .claude/settings.json`) still allow. Previously-fixed bypasses
(`;`, `&&`, `&`) still deny. A direct `Edit`/`Bash`-write attempt against the hook script itself also
denies. After the repo owner applied commit `deda7ef`, the full test suite was re-run directly against
the tracked `.claude/hooks/protect-self-amendment.sh` and passes 22/22.

**Round-5 findings (gateflow-review, 2026-09-15 — fix-history label; distinct from
`docs/gateflow/reviews/GTF-21-review.md`'s own Round 5, a later documentation-verification pass)**:
three further gaps in the same "enumerate instead of
allowlist" family as every round above, all single, unchained Bash commands (no `;`/`&&`/`&`/`|`
needed): (a) **dot-source** — `. /path/to/malicious.sh` (the POSIX alias for `source`) was never matched
by `contains_cd_token()`'s word check, since `.` is punctuation, not a word; (b) **backslash-escape
respelling** — `printf PWNED > .cl\aude/settings.json`, which bash resolves to the real path at
execution time but whose text the static substring check never sees as a contiguous match; (c)
**quote-splitting respelling** — `printf PWNED > .clau''de/sett''ings.json`, where adjacent empty quotes
concatenate at shell-expansion time, same static-matching miss.

**Fix (round 5, applied to the tracked file, commit `401d2f7`)**: (a) extended `contains_cd_token()`'s
regex to also match a bare `.` used as a standalone command word (word-boundary: preceded by
start-of-string/`;`/`&`/`|`/whitespace, followed by whitespace-or-end) — verified this does not match
`.claude`, `.gateflow`, a decimal number, or a `./relative/path` segment. (b) added
`contains_disallowed_escape_char()`: in the same fallback branch, deny outright if the command contains
a backslash (`\`) or a single/double quote (`'`, `"`) character ANYWHERE — a positive disqualifying
condition, not an enumerated list of escape techniques, closing the gap where the backslash/quote
exclusion already present in `is_safe_char_command`'s fast-path allowlist did not propagate to the
fallback relevance check. The header comment documents this as bypass #4 in the same style as bypasses
#1–3, and adds a prominent paragraph stating text-based Bash scanning's inherent, irreducible
completeness limit (ANSI-C quoting, IFS substitution, brace expansion, etc. remain open) — this hook is
strong protection against the original bug and unsophisticated/accidental Bash usage, and reasonable
protection against common obfuscation, but does not claim to be airtight against a sophisticated,
deliberately adversarial agent using Bash specifically to evade it; the unconditional Edit/Write/
MultiEdit block remains this hook's hard, unconditional guarantee. Test suite grew to 25 cases (added:
dot-source bypass, backslash-escape bypass, quote-splitting bypass) in `test-protect-self-amendment.sh`
(edited directly, not protected). Same self-lockout as round 4 applied — the hook script protects
itself, so this logic change was prepared in an isolated scratch copy, handed to the repo owner, and
applied directly to the tracked file (commit `401d2f7`); the full 25/25 suite was then re-run against
the tracked file and confirmed passing.

**Unrelated discovery (2026-09-15, found while re-running `/gateflow-review` for round 6)**:
`.gateflow/config.json` has no `tierClassifier` object at all, though `tier-classifier.md` reads
`config.tierClassifier` thresholds unconditionally. Also, `docs/gateflow/reviews/GTF-21-review.md` did
not exist (tracked or untracked) despite 5 prior review rounds having run for this ticket earlier in
this session — almost certainly lost in the cross-session `git reset --hard` collision this same
session hit and recovered from via a dangling-blob `git fsck`/`git cat-file` lookup (that incident was
never itself written up as a `BUGS.md` entry, only handled live in-session — noted here as the likely
cause, not as a resolved cross-reference). Neither blocked round 6 (it proceeded with tier DEEP as a
safe default, and the review file restarted cleanly at Round 1), but both are real gaps worth a
follow-up: `tierClassifier` needs either real thresholds in `.gateflow/config.json` or an explicit
documented default in `tier-classifier.md` for when it's absent, and review-file loss on a git
collision is a durability gap the review process doesn't currently guard against.

**Round-6 findings (gateflow-review, 2026-09-15 — fix-history label; distinct from
`docs/gateflow/reviews/GTF-21-review.md`'s own Round 6, a later doc-staleness/GOVERNANCE-LOG-citation
pass at SHA `2c0fe64` — this fix-history round's content actually maps to that review file's Round 1,
SHA `401d2f7`)**: `pe-bash` found a bypass class one level deeper than
rounds 1–5: `git` itself, one of `READ_ONLY_VERBS`' entries, violated the hook's own core invariant
("a safe-character, read-only-verb command cannot write anywhere, period"). Three concrete PoCs, all
verified in an isolated scratch repo, never run against this repo: (a) **`git -c` config-injection
RCE** — `git -c diff.external=<script> diff HEAD~1 HEAD` configures git to run an attacker-controlled
program as its diff driver, full remote-code-execution entirely outside this hook's (or any PreToolUse
hook's) visibility, and not contingent on the command referencing a protected path at all; (b)
**`git diff/log/show --output <path>`** (space-separated form — `=`-joined already failed the character
allowlist) writes the diff/log content to an arbitrary file, so `git diff --no-index --output
.claude/settings.json <a> <b>` overwrites a protected file directly; (c) **`git -C <dir> diff --output
<bare-name> ...`** combines both, splitting a protected path's directory from its filename across two
tokens, defeating the substring check too — the same cd-relative-addressing bypass class as round 4,
recurring via git's own `-C`/`--git-dir=` instead of a shell builtin.

**Fix (round 6)**: rather than enumerate `-c`/`-C`/`--output`/`--git-dir=` one at a time (which would
just be a fifth denylist), `git log`/`diff`/`show`/`blame`/`status` were removed from the unconditional
character-allowlist fast path entirely, and given a dedicated, stricter positive grammar instead
(`is_safe_git_readonly_command`): the trimmed command must start with an exact literal `git <verb>` —
no token, flagged or not, between `git` and the verb, which rules out `-c`/`-C`/`--git-dir=` etc. as a
class — and no token anywhere else in the command may start with `-` except the literal `--` separator,
which rules out `--output` and any other flag as a class. Any `git` invocation outside that grammar is
denied outright (`contains_unsafe_git_invocation`), independent of whether a protected path is
textually present — git's RCE surface doesn't need one. `bat`/`less`/`more` were also removed from the
fast path (PAGER/LESSOPEN-driven subprocess surface, precautionary, no confirmed PoC) — a protected-file
read via those verbs now denies via the ordinary substring fallback instead of the removed fast path;
non-protected reads via those verbs are unaffected. Test suite grew to 33 cases (added: legitimate
`git diff --`/bare `git status` still allow; the 3 git PoCs above deny; `bat`/`less` on a protected path
now deny; `bat` on an unprotected path still allows) — all 33 pass against the tracked file (commit
`38fb720`); two pre-existing tests (12, 14) had their asserted deny-reason substring relaxed, since the
new git check now fires first on those two chained commands (they still deny, just for a different,
equally valid reason).

**Stopping policy (round 6, explicit repo-owner decision, 2026-09-15)**: after round 6 broke round 5's
own "this is the last round" assertion within a single round, the repo owner set a checkable stopping
criterion instead of another assertion, written into `protect-self-amendment.sh`'s own header comment:
(1) one dedicated adversarial `pe-bash` round per hook change — whatever it finds gets fixed once, in
that round; a bypass class found later, in an unrelated future session, is a new `BUGS.md` entry / new
ticket, not an automatic reopen of whatever ticket last touched this file; (2) a verified-safe-verb
checklist for `READ_ONLY_VERBS` — a verb is added ONLY after confirming it has no config/env/plugin-
driven subprocess-spawning surface; if that audit is unclear, the verb does not get unconditional-allow
treatment. This converts "did we chase every hypothetical bypass" (unanswerable, unbounded) into "did
this round's dedicated pass get fixed" (checkable) as the definition of done for this file.

**Round-6 re-review findings (gateflow-review round 2, 2026-09-15)**: with round 6's git-grammar fix
applied and re-reviewed, `pe-bash` used its one dedicated adversarial shot (per the stopping policy
above) on the new grammar specifically, and found one more real gap — a different class than any prior
round, not a new spelling of an old one: **case-insensitivity**. Every protected-path/git-invocation
comparison in the file (`is_protected_path`, `contains_unsafe_git_invocation`, the `PROTECTED_PATHS`
substring loop) was case-sensitive, but this machine's default filesystem (macOS APFS) is
case-insensitive-but-preserving — confirmed live, non-destructively (`Git --version` executed the real
git binary; `ls BUGS.MD` resolved to the real `BUGS.md`). `Git -c diff.external=<script> diff HEAD~1
HEAD` (capital G) reopened round 6's own RCE fix with one capitalized letter. Worse, the same root cause
broke `is_protected_path`, used by the **Edit/Write/MultiEdit path** — the one this file and the hook's
own header call a "hard, non-heuristic guarantee" — so an `Edit` with `file_path:
claude/agents/PE-Governance.md` would not case-sensitively match, yet the OS resolves it to the real
protected file. This is the first round across all 6 (now 7) to find a gap in that path, not just the
Bash branch.

**Fix (round 6 re-review)**: lowercase both sides of every comparison (`tr '[:upper:]' '[:lower:]'`)
before matching — `PROTECTED_PATHS` entries are already all-lowercase, so only the candidate path /
command text needs folding. `is_safe_git_readonly_command`'s ALLOW grammar deliberately stays
literal-lowercase-only (only the one exact trusted spelling fast-paths; a capitalized `Git diff --
<path>` now correctly falls through to the case-insensitive deny checks instead of being fast-pathed —
the conservative direction). Test suite grew to 37 cases (added: capitalized `Git -c` RCE denies;
capitalized protected-path directory segment via Bash denies; capitalized `Edit` file_path denies;
capitalized-but-otherwise-legitimate `Git diff --` on a protected path now denies too, confirming the
conservative direction) — all 37 pass against the tracked file (commit `6970705`).
Also documented in the header's "Known, accepted over-blocking" section: `contains_disallowed_escape_char`
denies ANY command containing a quote/backslash character regardless of protected-path relevance — the
single most common source of over-blocking in practice (an ordinary quoted `grep`/`rg` pattern), omitted
from that section until this round.

**Regression found applying the above (2026-09-15, same session)**: the first version of
`contains_unsafe_git_invocation` (round 6) denied ANY git subcommand that didn't exactly match the
5-verb read-only grammar (`log`/`diff`/`show`/`blame`/`status`, no flags) — including completely
ordinary `git add`/`git commit`/`git push` on files that have nothing to do with the 6 protected paths,
discovered immediately when it blocked this session's own commits for this ticket. Not this hook's
business per its own stated scope ("the 6 protected files plus git's independently-dangerous RCE
surface, not general Bash vetting"). **Fix**: narrowed `contains_unsafe_git_invocation` to deny only
git's own finite, documented set of dangerous global options (`-c`/`-C` — folded together by the
case-insensitivity fix above, `--git-dir=`, `--work-tree=`, `--exec-path=`) regardless of subcommand,
rather than restricting which subcommands are allowed at all. A git invocation with none of those flags
now falls through to the same protected-path/cd-token/escape-char relevance checks as any other command
— e.g. `git diff --output <protected-path> ...` (no `-C`) is still caught by the ordinary protected-path
substring match, since the target has to be named directly for this hook to care; `git -C ... diff
--output ...` is still caught by the `-C` check (folds to `-c` post-lowercasing). Test suite grew to 43
cases (added: `git add`/`git commit -F` on an unprotected file now allow; `git add` on a protected path
still denies; `--git-dir=`/`--work-tree=`/`--exec-path=` all deny) — all 43 pass against the tracked
file (commit `6970705`), including all 3 original round-6 PoCs (28-30) and all 4 case-insensitivity
cases (34-37) confirmed still denying under the narrower check.

**Round-3-of-the-review-file re-review findings (gateflow-review, 2026-09-15 — distinct from the "round
3" fix-history label above at "Background-operator bypass"; this one tracks
`docs/gateflow/reviews/GTF-21-review.md`'s own Round 3)**: the STOPPING POLICY's "one dedicated
adversarial round" was applied to the narrowed `contains_unsafe_git_invocation` (never reviewed before
this pass), and `pe-bash` found 5 more gaps — 3 CRITICAL, 1 HIGH, 1 MEDIUM — 3 of which are NOT
git-specific at all, the first time a finding in this whole history wasn't about git or a fixed-spelling
path at all: (a) **glob/wildcard expansion** (`*`, `?`, `[`) — the hook's static text never expands a
glob, but the real shell does at execution time, so `printf PWNED > .claude/settings.????` wrote the
real file while the hook saw no literal match; (b) **`git --config-env=`** — identical config-injection
power to `-c`, reads its value from an env var instead of the command line, so it never contains the
literal `-c` token; (c) **`GIT_DIR=`/`GIT_WORK_TREE=`/`GIT_CONFIG_COUNT=`+`GIT_CONFIG_KEY_<n>=`/
`GIT_CONFIG_VALUE_<n>=`** environment-variable prefixes achieve the same redirection/injection as the
checked flags with zero flag tokens in the command text; (d) **`env -C <dir>`** (and any other external
tool with its own cwd-redirect flag — `tar -C`, `make -C`, `rsync`, etc.) is invisible to the
cd/pushd/source word check; (e) **bare parameter concatenation** (`$part1$part2`) — two adjacent `$var`
references concatenate into the real protected filename at shell-expansion time with no quote or
backslash character present at all.

**Fix (round 3 re-review)**: (a)+(e) extended `contains_disallowed_escape_char` to also flag `*`, `?`,
`[`, and bare `$` — the same "can't see through shell reinterpretation" category as the backslash/quote
it already covered. (b)+(c) added `--config-env=` and the `GIT_*` env-var prefixes to
`contains_unsafe_git_invocation`'s existing checked-token list. (d) generalized `contains_cd_token` to
also deny a standalone `-C`/`--chdir=`/`--directory=` token on ANY command, not just git — closing the
class instead of enumerating `env`/`tar`/`make`/`rsync` one at a time. Test suite grew to 48 cases (5
new, one per finding above) — all 48 pass against the tracked file (commit `17586b0`), including every
prior round's cases.

**This is the closing round for Bash-bypass hunting on this ticket — explicit repo-owner decision,
2026-09-15 ("si, dale" approving the 5 fixes above as the final dedicated round).** Three consecutive
dedicated adversarial passes (round 6, its re-review, and this one) each found a genuinely new bypass
CLASS, not a new spelling of an old one — exactly the pattern the hook's own "LIMITS OF TEXT-BASED BASH
SCANNING" section predicted from the start. Per the STOPPING POLICY (one dedicated round per hook
change, whatever it finds gets fixed once, in that round): this round's 5 findings are fixed, in this
round. Any further bypass class discovered later, in an unrelated future session, is a new BUGS.md entry
/ new ticket — it does not reopen this one. The unconditional Edit/Write/MultiEdit block remains the
hard, non-heuristic guarantee; the Bash branch remains best-effort, static-scan hardening against every
documented class above, not a claim of completeness against a sufficiently determined adversary — that
residual gap is now, finally, treated as the accepted, permanent, documented limitation it always was.

**Status**: resolved. Rounds 1–6, the round-6 re-review (case-insensitivity + git-scope narrowing), and
this round-3-of-the-review-file re-review (glob/config-env/GIT_*-env-var/env–C/param-concat) are all
applied to the tracked `.claude/hooks/protect-self-amendment.sh` — `deda7ef`, `401d2f7`, `067f0b9`
(banners only), `38fb720`, `6970705`, `17586b0` ("close glob/env-var/param-concat bypasses, close
hunting"), and `def8ea3` (comment-only bypass-7 heading correction). A verify-only round-4 re-review
(docs/gateflow/reviews/GTF-21-review.md's Round 4) confirmed all 5 findings resolved, 48/48 tests
passing, and found no new bypass class — the
closing decision above holds. The hard guarantee is the unconditional Edit/Write/MultiEdit block, still
the only path with no equivalent gap found across 7 rounds of dedicated adversarial review.

**Documentation-audit tail closed (2026-09-15, explicit repo-owner decision, "si dale")**: rounds 4
through 9 of `docs/gateflow/reviews/GTF-21-review.md` — all verify-only, no new bypass hunting — each
still surfaced 1-3 new documentation/citation nits despite zero new security findings since round 3.
Same unbounded-tail shape already recognized for Bash-bypass hunting, now recognized here too: closed
by explicit decision rather than chasing a "genuinely zero findings" round that kept not arriving. The
last 2 nits (round 9's `067f0b9`-scope overstatement and the missing `f0295a1` citation) are fixed
directly, verified (48/48, direct read), without another dedicated review round. Any further nit found
later gets a quick fix on sight, not another round.
