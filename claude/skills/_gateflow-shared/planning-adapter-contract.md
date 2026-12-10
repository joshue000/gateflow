# Planning adapter contract

Every op is invoked as `bash _gateflow-shared/adapters/planning-<backend>.sh <op> [args...]`, prints a
single JSON object to stdout on success, exits non-zero with a one-line error on failure.

| Op | Args | Returns | Purpose |
|---|---|---|---|
| `ensure-account` | `<expectedSite>` | `{"ok": true}` | **Mandatory first call in every other op.** Fails closed if the active account isn't the expected one — see below |
| `get-ticket` | `<KEY>` | `{"key","summary","description","statusCategory"}` | Full ticket read |
| `transition-to` | `<KEY> <semanticTarget>` | `{"status": "..."}` or a printed manual fallback | State-machine walk — see below |
| `add-comment` | `<KEY> --body-file F` | `{"ok": true, "id": "..."}` | Leave a trace (branch/PR link), or persist `gateflow-implement`'s plan content — see note below |
| `update-comment` | `<KEY> --id ID --body-file F` | `{"ok": true}` | Edit a comment previously created via `add-comment`'s returned `id` — e.g. a plan revision, so the ticket shows one up-to-date comment instead of an orphaned stale one plus a new one |
| `create-ticket` | `--type Epic\|Story\|Task --summary S --description-file F [--parent KEY]` | `{"key": "..."}` | `Epic`/`Story` from `gateflow-plan`; `Task` from `gateflow-init`'s throwaway status-verification ticket |
| `get-children-status` | `<EPIC-KEY>` | `{"done": N, "total": M, "children": [...]}` | Epic progress rollup, used only by `gateflow-plan status` |

## `ensure-account` — why every op depends on it

A single Claude Code account can have both work and personal ticket-tracker credentials active at
different times, with no per-command way to scope one call to one account. **Fail closed, never
auto-switch**: if the active account isn't the one this project's config expects, refuse with a clear
message rather than risk operating against the wrong tracker. The cost is a manual account switch
before/after a gateflow session — accept it, it's cheaper than cross-contamination.

## The status-transition walk — never hardcode status names

Ticket-tracker workflows are project-configurable; two projects on the same tool can use completely
different status names for "in progress." So:

1. Read the ticket's *category* (trackers that support it standardize a small fixed set — e.g. new /
   in-progress / done — regardless of the project's custom status names). Short-circuit immediately if
   already at or past the target category.
2. Otherwise, walk a **configured** candidate-name list for that semantic target, one attempt at a time,
   letting the tracker's own validation reject an unreachable name.
3. Stop at the first success, or after the candidate list is exhausted.
4. On total failure: print the exact manual command plus a web link, and continue — **never block the
   calling skill** on a transition failure.

## `add-comment` — plan persistence and the returned `id`

Used for two purposes: leaving a lightweight trace (a branch/PR link), or persisting
`gateflow-implement`'s full plan content on the ticket. Plan persistence only — review content is
persisted separately, via the VCS adapter's `comment-pr` (see `vcs-adapter-contract.md`), not this op.

The returned `id` is what a caller holds onto to edit this exact comment later via `update-comment`: a
later revision reuses this stored id rather than re-querying "the last comment" at update time. See the
Jira backend mapping below — for Jira, the id isn't returned by the creation call itself; it's recovered
via a follow-up lookup right after creation.

## Concrete backend: Jira (`adapters/planning-jira.sh`)

Implemented via `acli` (already installed). Auth is `acli`'s own global active-account model —
`ensure-account` parses `acli jira auth status`'s `Site:` line and compares it to config.

| Op | `acli` mapping |
|---|---|
| `ensure-account` | parse `acli jira auth status` |
| `get-ticket` | `acli jira workitem view <KEY> --fields "summary,description,status,statusCategory" --json` |
| `transition-to` | repeated `acli jira workitem transition --key <KEY> --status "<candidate>" --yes`, short-circuited by `statusCategory.key` (Jira's standardized `new`/`indeterminate`/`done`) |
| `add-comment` | `acli jira workitem comment create --key <KEY> --body-file F`, then a follow-up lookup to recover the real comment id — see note below |
| `update-comment` | `acli jira workitem comment update --key <KEY> --id ID --body-file F` |
| `create-ticket` | `acli jira workitem create --project P --type T --summary S --description-file F [--parent KEY]` |
| `get-children-status` | `acli jira workitem search --jql 'parent = <EPIC-KEY>' --fields "summary,status,statusCategory" --json`, rolled up client-side |

## `add-comment` on Jira — id recovery and the duplicate-post safety check

`comment create --json` itself returns the work item key, not the comment id — confirmed live. So
`add-comment` follows up with `acli jira workitem comment list --key <KEY> --order -created --limit 1
--json` to fetch just the newest comment and recover its real `id`.

Before trusting that id, it checks the fetched comment's body against what was just posted. If they
don't match (e.g. a concurrent comment landed in between), `add-comment` fails non-zero even though a
comment was already created — callers should not blindly retry, since a retry could double-post.

## Concrete backend: GitHub Issues (`adapters/planning-github.sh`)

Implemented via `gh`. Keys are **issue numbers**, not `PROJ-N` — the adapter accepts `4` or `#4` and
rejects anything non-numeric before it reaches `gh`, so a stale Jira-style key can't resolve to a
wrong URL. `ensure-account` compares `gh api user --jq .login` against `planning.settings.account` and
fails closed, same no-auto-switch rule as Jira, then checks `planning.settings.repo` is reachable as
that login. The identity comparison is the gate: `gh repo view` alone cannot be one, because without
`--repo` it resolves the checkout's remote rather than the active account, and on a public repo it
succeeds for any authenticated login.

### Synthesizing `statusCategory` from two states

GitHub Issues has only `OPEN`/`CLOSED` — there is no native "in progress". The third category is
carried by a **label** under `planning.settings.statusLabelPrefix` (default `status:`). The first label
under that prefix is read as the issue's status, and `transition-to` removes that one when it adds
another; it does not reconcile an issue that already carries two status-prefixed labels.

Because `activeWork` and `inReview` both synthesize to `indeterminate`, `transition-to` must **not**
short-circuit on the derived category — it compares the current label against the target's own
`githubStatusCandidates` list instead. Short-circuiting on the category made `inReview` unreachable
once `activeWork` had been applied; see `BUGS.md`'s `transition-to` short-circuit entry, which still
applies to `planning-jira.sh`.

| Issue state | `statusCategory` |
|---|---|
| `CLOSED` | `done` |
| `OPEN` + a `status:*` label | `indeterminate` |
| `OPEN`, no `status:*` label | `new` |

This keeps the three standardized values the contract's other ops depend on, so no calling skill has
to branch on which backend is active. A GitHub Project v2 board can be layered on later without
touching the adapter, since a Project can read these labels — the Project v2 `Status` *field* was
deliberately not used, because writing it needs `updateProjectV2ItemFieldValue` GraphQL mutations,
three node IDs resolved per transition, and a `project` token scope.

| Op | `gh` mapping |
|---|---|
| `ensure-account` | `gh auth status`, then `gh api user --jq .login` compared against `planning.settings.account`, then `gh repo view "<planning.settings.repo>" --json nameWithOwner` for reachability. The bare `gh repo view` with no `--repo` is NOT the check: it resolves cwd's remote and succeeds for any authenticated account on a public repo, so it cannot see the wrong login |
| `get-ticket` | `gh issue view <N> --json number,title,body,state,labels`, category synthesized per the table above |
| `transition-to` | `done` → `gh issue close`. Otherwise walk configured `githubStatusCandidates.<target>[]` via `gh issue edit --add-label <candidate> [--remove-label <incumbent>]` |
| `add-comment` | `gh issue comment <N> --body-file F`, id parsed from the returned URL's `#issuecomment-<id>` fragment |
| `update-comment` | `jq -n --rawfile b F '{body:$b}' \| gh api --method PATCH repos/<repo>/issues/comments/<id> --input -` |
| `create-ticket` | `gh issue create --title S --body-file F --label type:<type>`; `--parent` then links via the sub-issues endpoint |
| `get-children-status` | `gh api --paginate repos/<repo>/issues/<N>/sub_issues`, rolled up client-side on `state == "closed"` |

### Where this backend is simpler than Jira — and where it's sharper

`add-comment` needs **no** id-recovery lookup and **no** body round-trip check. `gh issue comment`
prints the created comment's own URL, and its `#issuecomment-<id>` fragment *is* the id, so there is no
"newest comment" heuristic a concurrent comment could invalidate — the race the Jira backend has to
defend against cannot occur here.

Three places that do bite:

- **`transition-to`'s candidate walk rejects on a missing label, not a missing transition.**
  `gh issue edit --add-label` fails when the label doesn't exist in the repo. That is the same
  "let the tracker reject an unreachable name" semantics the contract specifies, but it means the
  repo's labels are now part of the project's configuration surface — a fresh repo transitions
  nothing until `status:*` and `type:*` labels exist.
- **`create-ticket --parent` needs the child's REST *database id*, not its issue number** — and not
  its GraphQL node id either. Numbers and database ids always diverge, so passing the number silently
  links a different issue. The adapter reads it with `gh api repos/<repo>/issues/<N> --jq .id`. If the
  link step fails after the issue was created, it fails loud and tells the caller to link manually
  rather than re-run, because a re-run would duplicate the issue.
- **`update-comment` builds its payload with `jq --rawfile`, not `gh api -F body=@file`.** `-F`
  applies typed parsing, so a comment body that happens to look like a number or a boolean would be
  sent as the wrong JSON type.

## Adding a second backend

New file `adapters/planning-<name>.sh` implementing the same seven ops, then flip
`.gateflow/config.json`'s `planning.backend`. The skills resolve the adapter per invocation as
`_gateflow-shared/adapters/planning-{config.planning.backend}.sh`, so a flip reaches all of them with
no skill edit (#57, #54).

Three things a new backend still has to declare, because they are not derivable from the backend name:

- **Its key shape.** `gateflow-implement/SKILL.md` and `gateflow-ship/SKILL.md` each carry a
  per-backend pattern — jira `^[A-Z]+-\d+$`, github `^#?\d+$`, and a branch-key form (`^([A-Z]+-\d+)`
  vs `^(\d+)-`). Add a branch for the new backend in both.
- **Its `<backend>StatusCandidates` map**, plus a schema entry in `schema/config.schema.json` and a row
  in `config-schema.md`. The schema makes `planning.settings`' required keys conditional on
  `planning.backend`, so a new backend needs its own `if/then`.
- **What its `ensure-account` compares.** The contract requires an *account-identity* check, not a
  workspace check. Jira parses the authenticated `Site:`; GitHub compares `gh api user --jq .login`.
  Getting this wrong fails open, which is the one failure mode this op exists to prevent.
