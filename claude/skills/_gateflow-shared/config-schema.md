# `.gateflow/config.json` — field reference

Lives at the **consumer project's** repo root (not in the gateflow tool repo). Every gateflow skill
reads it first and fails with a specific missing-field error — never guesses a backend.

| Field | Required | Meaning |
|---|---|---|
| `version` | yes | Schema version, currently `1` |
| `vcs.backend` | yes | `"github"` (MVP — only backend implemented) |
| `vcs.settings.owner` / `.repo` | yes | GitHub owner/repo |
| `vcs.settings.defaultBaseBranch` | no | Default `"main"` |
| `planning.backend` | yes | `"jira"` or `"github"` |
| `planning.settings.site` | jira only | e.g. `yoursite.atlassian.net` |
| `planning.settings.projectKey` | jira only | Jira project key tickets are created under |
| `planning.settings.repo` | github only | `"owner/name"` the issues live in. Checked by `ensure-account` against `gh repo view`; fails closed on a mismatch, never auto-switches |
| `planning.settings.statusLabelPrefix` | no | github only, default `"status:"`. GitHub Issues has no "in progress" state, so the third `statusCategory` is carried by a label under this prefix — every label under it is treated as a mutually exclusive status marker. See `planning-adapter-contract.md` |
| `planning.settings.testPlanSource` | no | Where scenario text lives on a ticket. Default assumes a `## Test Plan` heading in the Description — confirm once against your real Jira Free tier and adjust if it's actually a custom field |
| `sddPersistence` | yes if using `gateflow-plan` | `engram \| openspec \| hybrid` — must match what `/sdd-init` chose for this project. Start with `openspec` (real files, git-tracked, cheap to re-read) — `hybrid`'s cross-session recall costs double reads/writes per SDD op and isn't worth it until you actually feel the pain of re-reading files. Nothing is lost switching later |
| `contentLanguage` | no | Default `"en"`. Language for END-USER-facing content only: Jira ticket text, `proposal.md`/`spec.md`/`tasks.md` (verbatim into tickets, no translation step), `gateflow-docs` product docs. Does NOT affect code/comments/commits/config keys/`design.md` — those are always English, every project, no exception. Set this explicitly the moment a project's audience doesn't read English |
| `peRoster.fallback` | yes | Agent used when no `pathRules` entry matches a changed file (`"pe-general"`) |
| `peRoster.pathRules` | yes | Ordered `{pattern, agent}` list — first match wins |
| `reviewers` | no | Plain GitHub usernames, default `[]`. Non-empty → `gateflow-ship` passes them to `open-pr` automatically; empty → no-op, nothing to configure separately |
| `jiraStatusCandidates.activeWork` / `.inReview` / `.done` | jira only | Ordered candidate status names per semantic target — see `planning-adapter-contract.md`'s status walk. **Never assume a language** — verify against a real ticket on your actual site (`acli jira workitem create` a throwaway one and check `status.name`). A renamed/recreated project can silently flip this; don't trust an old check |
| `githubStatusCandidates.activeWork` / `.inReview` | github only | Ordered candidate **label names** per semantic target. `done` has no entry — it maps to closing the issue, not to a label. The walk rejects a candidate when the label doesn't exist in the repo, so these labels are part of the project's setup: a fresh repo transitions nothing until they're created (`gh label create "status:in-progress"`). Same for the `type:*` labels `create-ticket` applies |
| `tierClassifier.*` | no | Thresholds for `tier-classifier.md`'s deterministic floor; sane defaults apply if omitted |

## Example

```jsonc
{
  "version": 1,
  "vcs": { "backend": "github", "settings": { "owner": "you", "repo": "my-app" } },
  "planning": {
    "backend": "jira",
    "settings": { "site": "you.atlassian.net", "projectKey": "GATE" }
  },
  "sddPersistence": "openspec",
  "contentLanguage": "es",
  "peRoster": {
    "fallback": "pe-general",
    "pathRules": [
      { "pattern": "apps/api/**", "agent": "pe-typescript" },
      { "pattern": "apps/*-ui/**", "agent": "pe-react" },
      { "pattern": "**/*.ts", "agent": "pe-typescript" },
      { "pattern": "**/*.tsx", "agent": "pe-react" }
    ]
  },
  "reviewers": [],
  "jiraStatusCandidates": {
    "activeWork": ["In Progress"],
    "inReview": ["In Review"],
    "done": ["Done"]
  }
}
```

## Example — GitHub Issues as the planning backend

Only the `planning` block and the status-candidate map differ; everything else is identical.

```jsonc
{
  "version": 1,
  "vcs": { "backend": "github", "settings": { "owner": "you", "repo": "my-app" } },
  "planning": {
    "backend": "github",
    "settings": { "repo": "you/my-app", "statusLabelPrefix": "status:" }
  },
  "githubStatusCandidates": {
    "activeWork": ["status:in-progress"],
    "inReview": ["status:in-review"]
  }
}
```

Labels this backend expects to exist in the repo before it can transition or create anything:

```sh
gh label create "status:in-progress" --repo you/my-app
gh label create "status:in-review"   --repo you/my-app
gh label create "type:epic"          --repo you/my-app
gh label create "type:story"         --repo you/my-app
gh label create "type:task"          --repo you/my-app
gh label create "type:bug"           --repo you/my-app
```

Note `planning.settings.repo` and `vcs.settings.owner`/`.repo` are configured separately even when
they point at the same repository — the planning and VCS adapter contracts are independent seams, and
keeping issues in a different repo from the code is a valid setup.
