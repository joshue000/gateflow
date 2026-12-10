# Governance change log

Log of changes applied to the self-amendment-protected files:
`claude/agents/pe-governance.md`, `claude/skills/gateflow-review/SKILL.md`,
`claude/skills/_gateflow-shared/pe-agent-template.md`, `.claude/settings.json`,
`.gateflow/config.json`, and `.claude/hooks/protect-self-amendment.sh`.

Corrections to this log's own prior entries (never edits — see the rule below) also use
this format for consistency, even though this file isn't itself one of the 6 protected
files above.

**Entries are append-only — a past entry is never edited or deleted.** Git history
is the tamper-proof evidence; this file is the readable index, not the integrity
mechanism.

## Format

```
<!-- GOVERNANCE-CHANGE
Authorized by: [name] — explicit, [reference: chat message / commit / PR]
Date: YYYY-MM-DD HH:MM
Files: [explicit list of affected files, or * if it affects all 6]
Reason: ...
-->
```

## History

```
<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Acabo de revisarlo, me parece bien")
Date: 2026-09-12 22:39
Files: *
Reason: Initial creation of pe-governance and the self-amendment protection on the 3 files
        that govern the review process, so that no future change to the review rules is
        applied without explicit human oversight.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat (live gateflow-review Phase 1 dry-run, "Lo arreglo antes de seguir")
Date: 2026-09-13 (see commit c9c4b65)
Files: .gateflow/config.json
Reason: Backfilled for completeness. This commit added a peRoster.pathRules entry routing
        pe-agent-template.md to pe-governance. At the time, .gateflow/config.json was NOT YET one of
        the self-amendment-protected files (that expansion happened in the 2026-09-14 08:55 entry
        below) — so this was not a gate bypass, just a change made before this file's protection
        began. Logged here retroactively so the history is reconstructable.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat (live gateflow-review TDD implementation of GTF-21's
               self-amendment hook)
Date: 2026-09-14 (see commits 1b2f392, c88d170, c728a75, 058ca10)
Files: .claude/hooks/protect-self-amendment.sh
Reason: Backfilled for completeness, same pattern as the c9c4b65 entry above. These 4 commits
        (initial PreToolUse-hook implementation; fail-closed-on-malformed-input fix; command-chaining
        bypass fix; chain-token-denylist-to-character-allowlist rewrite) all predate commit `deda7ef`
        (2026-09-15 09:24), the commit that first added this file to its own PROTECTED_PATHS list — so
        none of them is a gate bypass, just ordinary TDD iteration on the hook before it protected
        itself. Logged here retroactively, found by gateflow-review round 8 (of the review file), so
        the citation trail is complete rather than merely "complete for every commit after protection
        began."
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue -- explicit, confirmed in chat ("remediar todo, BUGS.md debe poder rastrear o contener bugs de distintos proyectos")
Date: 2026-09-14 08:55
Files: *
Reason: Round 1 of the first real gateflow-review run surfaced 9 findings, remediated in full. Key
        governance-relevant changes: expanded self-amendment protection from 3 to 5 files (added
        .claude/settings.json and .gateflow/config.json, which enforce/route the protection but
        weren't themselves protected -- a "guard doesn't guard itself" gap); fixed pe-governance.md's
        persona line and its inaccurate team-rules/*.md ownership claim.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("remediar todo, BUGS.md debe poder rastrear o
               contener bugs de distintos proyectos") — same authorization as the entry above, which
               this backfills
Date: 2026-09-14 (see commit f0295a1)
Files: .claude/settings.json, .gateflow/config.json, claude/agents/GOVERNANCE-LOG.md,
       claude/agents/pe-governance.md, claude/skills/_gateflow-shared/pe-agent-template.md,
       claude/skills/gateflow-review/SKILL.md
Reason: Correction/backfill. The entry above describes this change ("expanded self-amendment
        protection from 3 to 5 files... fixed pe-governance.md's persona line...") but never cites the
        commit that applied it — that commit is f0295a1 ("fix: GTF-3 remediate gateflow-review round-1
        findings"), confirmed via its touched-file list matching exactly. Recorded here per the
        append-only rule (the entry above is left unchanged), found by gateflow-review round 9 (of the
        review file) as the last remaining gap in the citation trail.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("remediar todo") in response to gateflow-review
               round 2 finding #1 (vague/commingled citation) and finding #5 (dash-style
               inconsistency) found in the entry above
Date: 2026-09-14 13:45
Files: claude/agents/GOVERNANCE-LOG.md
Reason: Correction to the 2026-09-14 08:55 entry above. Its original "Authorized by" line vaguely
        cited an unrelated BUGS.md scope decision instead of the governance changes it actually
        authorized, and used inconsistent dash style. Correct citation: authorized via "remediar
        todo" in direct response to the 9 gateflow-review round-1 findings presented, specifically
        finding #1 (self-amendment scope expansion to 5 files) and findings #8-9 (pe-governance.md
        persona/ownership fixes). Per this file's own append-only rule, the entry above is left
        unchanged rather than rewritten — this entry documents the correction instead of rewriting
        history. (Round 2's remediation mistakenly edited that entry in place; this restores the
        original and corrects properly via append, per gateflow-review round 3's finding.)
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("remediar y ronda 6") in response to
               gateflow-review round 5 finding #1
Date: 2026-09-14 14:08
Files: claude/agents/pe-governance.md
Reason: Removed a stray leftover "</content>" wrapper-tag artifact from the end of the file
        (a generation-process leftover, also present in pe-bash.md though that file isn't one
        of the 5 protected files so doesn't need its own entry here). The artifact was being
        fed verbatim into the dispatched agent's own prompt on every review — a real, if minor,
        functional bug, not just cosmetic.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Si, dale adelante") approving the GTF-21 plan
               (docs/gateflow/plans/GTF-21-plan.md), which explicitly detailed this exact
               .claude/settings.json change before approval was given
Date: 2026-09-14 18:46 -05
Files: .claude/settings.json
Reason: Implements GTF-21 — adds a PreToolUse hook (.claude/hooks/protect-self-amendment.sh) that
        blocks Edit/Write/Bash/MultiEdit/NotebookEdit calls against the 5 self-amendment-protected
        files regardless of permissions.defaultMode, fixing the CRITICAL finding that the prior
        permissions.ask-only protection was silently bypassed under defaultMode:auto. permissions.ask
        is kept unchanged as a defense-in-depth fallback.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Si, dale adelante") — same authorization as the
               entry above, which this backfills
Date: 2026-09-14 (see commit 5421826)
Files: .claude/settings.json
Reason: Correction/backfill. The entry above authorizes this exact change ("adds a PreToolUse hook...")
        but never cites the commit that applied it — that commit is 5421826 ("feat: GTF-21 wire
        protection hook into settings.json"). Recorded here per the append-only rule (the entry above
        is left unchanged), found by gateflow-review round 7 (of the review file) as the one gap in an
        otherwise-complete hash-citation trail across every protected-file-touching commit on this
        branch.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Si, remedia todo") in response to gateflow-review
               GTF-21 round 1 finding #1
Date: 2026-09-14 19:20
Files: claude/agents/GOVERNANCE-LOG.md
Reason: Correction to the entry above (2026-09-14 18:46). Its citation of
        docs/gateflow/plans/GTF-21-plan.md as evidentiary support was flagged by gateflow-review as
        citing an untracked, never-committed file -- contradicting this log's own stated principle
        that "git history is the tamper-proof evidence." The entry above is left unchanged per the
        append-only rule; the correct, durable citation for that authorization is the chat quote
        alone ("Si, dale adelante" approving the GTF-21 plan as presented at the gateflow-implement
        Phase 3 approval gate), which remains valid and sufficient on its own -- consistent with
        every other entry in this file's History, none of which cite an uncommitted file.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("si, remediar") in response to gateflow-review
               GTF-21 round 2 finding #5
Date: 2026-09-14 19:40
Files: claude/agents/GOVERNANCE-LOG.md
Reason: Cosmetic correction. The 2026-09-14 19:20 entry above used plain double-hyphens instead of
        this file's consistent em-dash style in two places. Per the append-only rule, that entry is
        left unchanged; noting the drift here so it isn't repeated in future entries.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Si, arreglamos los dos") in response to
               gateflow-review GTF-21 round 4 finding #2
Date: 2026-09-15 08:00
Files: .claude/settings.json, claude/agents/pe-governance.md, claude/skills/gateflow-review/SKILL.md,
       claude/skills/_gateflow-shared/pe-agent-template.md
Reason: Expanded self-amendment protection from 5 to 6 files, adding
        .claude/hooks/protect-self-amendment.sh itself -- the hook script enforces the protection but
        was not itself protected, the same "guard doesn't guard itself" gap already fixed once before
        for .claude/settings.json/.gateflow/config.json (see the 2026-09-14 08:55 entry above).
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Si adelante con eso") in response to
               gateflow-review GTF-21 round 5 findings
Date: 2026-09-15 09:38
Files: .claude/hooks/protect-self-amendment.sh
Reason: The 2026-09-15 08:00 entry's Files: list omitted this file, even though it received the
        actual protection-logic rewrite (154 lines, commit deda7ef) that entry's Reason text
        describes. Recorded here per the append-only rule rather than editing that entry. This
        commit's follow-up (round-5 remediation) also closes 3 further Bash bypasses (dot-source,
        backslash-escape, quote-splitting) in the same file -- see BUGS.md for detail.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Si adelante con eso") approving the round-5 fix
               plan described in this session's gateflow-review round-5 remediation
Date: 2026-09-15 16:30 (see commit 401d2f7)
Files: .claude/hooks/protect-self-amendment.sh
Reason: Correction/backfill. The entry above (2026-09-15 09:38) forward-referenced "this commit's
        follow-up" without ever citing the commit that actually applied it — that commit is 401d2f7
        ("fix: GTF-21 close dot-sourcing/backslash/quote-splitting Bash bypasses"), authored at
        16:30:15, over 3 hours after the entry above was committed. Recorded here per the append-only
        rule (the entry above is left unchanged) with the actual commit hash, closing the gap
        gateflow-review round 6 flagged: BUGS.md's own narrative said round 5 was "not yet applied" at
        a point in time when it already had been.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat, style-drift note only (no content authorization
               needed — this is a correction of this log's own formatting, not a change to a
               protected file)
Date: 2026-09-15 16:35
Files: claude/agents/GOVERNANCE-LOG.md
Reason: The 2026-09-14 19:40 entry flagged that the 19:20 entry used plain double-hyphens ("--")
        instead of this file's em-dash ("—") convention, and asked that the drift not repeat. The
        2026-09-15 08:00 and 09:38 entries both repeated it anyway. Noting the recurrence per the same
        pattern — not editing those entries, which stay as written.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, standalone answer to a direct question ("Auditoria estructural ahora
               (recomendado)") on how to close gateflow-review round 6's 3 CRITICAL findings, plus
               ("Una ronda adversarial por cambio" + "Checklist de verbos verificados") on where the
               resulting stopping policy should live and what it says
Date: 2026-09-15 (round 6 remediation, commit hash to follow once applied)
Files: .claude/hooks/protect-self-amendment.sh, claude/agents/pe-governance.md
Reason: Closes gateflow-review GTF-21 round 6's 3 CRITICAL findings (git -c config-injection RCE; git
        diff/log/show --output arbitrary-file-write; git -C combined bypass) by removing git's
        log/diff/show/blame/status verbs from protect-self-amendment.sh's unconditional character-
        allowlist fast path and giving git its own stricter positive grammar
        (is_safe_git_readonly_command / contains_unsafe_git_invocation), plus removing bat/less/more
        from that same fast path as a precaution (PAGER/LESSOPEN-driven subprocess surface, no
        confirmed PoC). Also writes a REVIEW SCOPE / STOPPING POLICY section into the hook's own header
        comment (one dedicated adversarial round per hook change, plus a verified-safe-verb checklist
        for any future addition to READ_ONLY_VERBS), per the repo owner's explicit decision on how to
        stop re-litigating this hook's review scope every round. Separately corrects
        claude/agents/pe-governance.md's citation of "the 2026-09-15 08:00 entry" (which never mentions
        the hook script in its own Files: list) to also cite its 09:38 correction — a doc-accuracy fix
        raised by the same round-6 review, not a change to review-scope logic.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("Auditoria estructural ahora (recomendado)") for
               the plan this commit implements
Date: 2026-09-15 (see commit 38fb720)
Files: .claude/hooks/protect-self-amendment.sh, claude/agents/pe-governance.md
Reason: Correction/backfill. The entry above authorized round 6's change before it landed and promised
        "commit hash to follow once applied" — that commit is 38fb720 ("fix: GTF-21 close
        git-invocation RCE bypasses, add stopping policy"). Recorded here per the append-only rule (the
        entry above is left unchanged) with the actual commit hash, same pattern as the earlier 401d2f7
        backfill for round 5.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("si, dale, resolvamos") in response to
               gateflow-review GTF-21 round 2 (of the review file; 7th real review pass this session)
               finding #1 (case-insensitivity bypass, CRITICAL) and findings #2-6
Date: 2026-09-15 (round 6 re-review remediation, commit hash to follow once applied)
Files: .claude/hooks/protect-self-amendment.sh
Reason: Closes gateflow-review round 2's CRITICAL finding: every protected-path/git-invocation
        comparison in protect-self-amendment.sh (is_protected_path, contains_unsafe_git_invocation, the
        PROTECTED_PATHS substring loop) was case-sensitive, but this machine's default filesystem
        (macOS APFS) is case-insensitive-but-preserving, reopening round 6's RCE fix via one
        capitalized letter and also breaking the Edit/Write/MultiEdit path's claimed
        non-heuristic guarantee. Fixed by lowercasing both sides of every comparison before matching,
        without loosening is_safe_git_readonly_command's ALLOW grammar. Also documents the
        quote/backslash path-independent over-blocking case in the header (finding #5) and defines
        "round" in the STOPPING POLICY section (finding #6) — both doc-accuracy fixes from the same
        review round. Additionally narrows contains_unsafe_git_invocation itself, applied and
        authorized in the same pass ("haz el cambio"): the first version denied ANY git subcommand
        outside a 5-verb read-only grammar, which blocked ordinary git add/commit on unprotected files
        -- not a governance-scope change (still the same 6 protected files, same authority model), a
        correctness fix to an unintended over-block discovered live in this session. See BUGS.md's
        round-6 re-review entry for detail.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("si, dale, resolvamos") for the plan this commit
               implements
Date: 2026-09-15 (see commit 6970705)
Files: .claude/hooks/protect-self-amendment.sh
Reason: Correction/backfill. The entry above authorized this change before it landed and promised
        "commit hash to follow once applied" — that commit is 6970705 ("fix: GTF-21 case-insensitive
        matching, narrow git-invocation scope"). Recorded here per the append-only rule (the entry above
        is left unchanged) with the actual commit hash — same pattern as the deda7ef and 38fb720
        backfills above. Process note: this is the 3rd time this exact placeholder has been left
        unfilled at commit time; gateflow-review's round-closing step should check for "commit hash to
        follow" text referencing the round just closed before considering a round done.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("si, dale") in response to gateflow-review GTF-21
               round 3 (of the review file) findings — the first dedicated adversarial pass on the
               narrowed contains_unsafe_git_invocation from commit 6970705
Date: 2026-09-15 (round 3 re-review remediation, commit hash to follow once applied)
Files: .claude/hooks/protect-self-amendment.sh
Reason: Closes gateflow-review round 3's 5 findings (3 CRITICAL, 1 HIGH, 1 MEDIUM), the first in this
        entire history not exclusively about git or a fixed-spelling path: glob/wildcard expansion
        (*, ?, [) never expanded by static text but expanded by the real shell at execution time;
        git --config-env= (same power as -c, reads from an env var instead); GIT_DIR=/GIT_WORK_TREE=/
        GIT_CONFIG_* env-var prefixes achieving the same redirection with zero flag tokens; env -C
        (and other external tools' own cwd-redirect flags) invisible to the cd-token check; bare
        parameter concatenation ($part1$part2) respelling a protected path with no quote/backslash.
        Fixed by extending contains_disallowed_escape_char (glob chars, bare $), extending
        contains_unsafe_git_invocation (--config-env=, GIT_* prefixes), and generalizing
        contains_cd_token to catch a standalone -C/--chdir=/--directory= token on any command. Per the
        explicit repo-owner decision recorded in BUGS.md's round-3 re-review closing paragraph, this is
        the final dedicated round of Bash-bypass hunting for this ticket — any further bypass class
        found later is a new BUGS.md entry / new ticket, not a reopening of this one.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("si, dale") for the plan this commit implements
Date: 2026-09-15 (see commit 17586b0)
Files: .claude/hooks/protect-self-amendment.sh
Reason: Correction/backfill. The entry above authorized this change before it landed and promised
        "commit hash to follow once applied" — that commit is 17586b0 ("fix: GTF-21 close
        glob/env-var/param-concat bypasses, close hunting"). Recorded here per the append-only rule
        (the entry above is left unchanged) with the actual commit hash — same pattern as the deda7ef,
        38fb720, and 6970705 backfills above. This is the 4th time this exact placeholder has been left
        unfilled at commit time despite the process note in the 6970705 backfill entry above explicitly
        flagging the 3rd occurrence — the gateflow-review Phase 7 enforcement change that note
        recommended was never implemented. Per gateflow-review round 4's finding, deferred to TODO.md
        as a process improvement rather than fixed inline here (this file is not the place to change
        gateflow-review/SKILL.md's own logic, and that change is out of GTF-21's scope).
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, standalone answer ("Auditoria estructural ahora (recomendado)") to
               the same question authorizing the 2026-09-15 08:00 entry above
Date: 2026-09-15 (see commit 067f0b9)
Files: claude/agents/pe-governance.md, claude/skills/_gateflow-shared/pe-agent-template.md,
       claude/skills/gateflow-review/SKILL.md
Reason: Correction/backfill. The 2026-09-15 08:00 entry's Files: list happens to be the union of what
        deda7ef and 067f0b9 together touched, but its Reason text only describes the concept of
        expanding protection to 6 files — it never names 067f0b9 by hash, unlike deda7ef (backfilled by
        the 09:38 entry). 067f0b9 ("docs: GTF-21 update self-amendment banners to 6 files") is the
        commit that actually applied the banner-comment sync across these 3 files, matching the 08:00
        entry's stated intent. Recorded here per the append-only rule (the 08:00 entry is left
        unchanged) — same gap class as the deda7ef/401d2f7/38fb720/6970705/17586b0 backfills above,
        found by gateflow-review round 6 (of the review file).
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, confirmed in chat ("opcion 1, aplica el typo, commit y corremos ronda
               5") in response to gateflow-review GTF-21 round 4 (of the review file) finding #1
Date: 2026-09-15 (see commit def8ea3)
Files: .claude/hooks/protect-self-amendment.sh
Reason: Comment-only fix — bypass 7's own heading said "round 6's dedicated adversarial re-review"
        where every other reference to this fix (the CLOSED paragraph in the same header, BUGS.md,
        this log) correctly says "round 3's." No logic changed; test suite unaffected (48/48, confirmed
        unchanged). Logged per this file's own stated rule that every applied change to a protected
        file is recorded here regardless of size or content type — precedent already set by the
        2026-09-14 14:08 entry (a comment-only artifact removal).
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, standalone sign-off in chat ("dale, aprobado, 10 horas por semana,
               firmo el flip del config"), naming this config change specifically after the exact
               before/after was presented. Not inferred from a broader approval.
Date: 2026-12-09
Files: .gateflow/config.json
Reason: Migrates this repo's own planning backend from Jira to GitHub Issues. The Jira work-item data
        for both josue-am95.atlassian.net projects (GTF and FTE) was deleted and is unrecoverable —
        the project shells still list via `acli jira project list`, but every `workitem view` returns
        "Issue does not exist or you do not have permission to see it" (verified against GTF-1, GTF-4,
        FTE-1/2/3). gateflow dogfoods its own SDLC, so with no readable tracker this repo could not run
        gateflow-plan/implement/ship against its own work at all.

        Applied change, exactly: planning.backend "jira" -> "github"; planning.settings replaced from
        {site, projectKey} to {repo: "joshue000/gateflow", statusLabelPrefix: "status:"}; new top-level
        githubStatusCandidates {activeWork: ["status:in-progress"], inReview: ["status:in-review"]}.
        The retired Jira values are preserved here for the record: site "josue-am95.atlassian.net",
        projectKey "GTF". jiraStatusCandidates is deliberately LEFT IN PLACE — removing it is a cleanup
        outside the scope of what was signed off, and it is inert while planning.backend is "github".

        No-weakening analysis (required by CLAUDE.md's rule that no change to a protected file may
        bypass or weaken another rule in the set): this change touches only the planning-backend
        selection. It does not alter peRoster.fallback or any peRoster.pathRules entry — notably the
        rules routing .claude/settings.json, .gateflow/config.json, CLAUDE.md, **/SKILL.md,
        **/agents/*.md and **/pe-agent-template.md to pe-governance are untouched, so every protected
        file keeps its governance reviewer. It does not touch .claude/settings.json's ask rules, the
        protect-self-amendment.sh hook, or the set of six protected files. The replacement backend is
        additive, not a loosening: adapters/planning-github.sh implements the same seven ops under the
        same contract, including the same fail-closed ensure-account discipline (it compares
        `gh repo view --json nameWithOwner` against planning.settings.repo and refuses on mismatch,
        never auto-switching — the same rule planning-jira.sh applies to acli's active site).

        Application note: protect-self-amendment.sh correctly REFUSED the agent's Edit call against
        this file ("requires explicit human sign-off, logged in claude/agents/GOVERNANCE-LOG.md"), so
        the repo owner applies the edit directly. That refusal is the hook working as designed, not a
        defect. No "commit hash to follow" placeholder is used here on purpose: that placeholder was
        left unfilled four separate times in this log's history (see the 6970705 and 17586b0 backfill
        entries, which flag the 3rd and 4th occurrence), so this entry is instead committed together
        with the config change it describes, making git history the citation directly.
-->

<!-- GOVERNANCE-CHANGE
Authorized by: Josue — explicit, standalone sign-off in chat ("dale, autorizo ambas entradas"), given in
               answer to a question that named exactly these two entries and nothing else. Not inferred
               from any broader approval: the same session's authorization to close #57 and #54 "aqui
               mismo" was treated as NOT covering this file.
Date: 2026-12-10
Files: .gateflow/config.json
Reason: Two additions, both hardening, applied by the repo owner by hand (see the application note
        below). (1) planning.settings.account — the gh login that must be active. The GitHub
        ensure-account previously compared `gh repo view --json nameWithOwner` against
        planning.settings.repo, which is a fact about the CHECKOUT, not about who is authenticated;
        `gh auth status` only asserts that someone is. gateflow is a public repo, so `gh repo view`
        succeeds for any authenticated login, and a wrong `gh auth switch` active in the right checkout
        passed the gate while add-comment/create-ticket then wrote under the wrong identity. The
        adapter now compares `gh api user --jq .login` against this key and refuses on mismatch, never
        auto-switching, and checks reachability of the CONFIGURED repo rather than cwd's remote.
        (2) A peRoster.pathRules entry routing .claude/hooks/protect-self-amendment.sh to
        pe-governance, inserted as pathRules[0]. Ordering is load-bearing: pathRules is
        first-match-wins and the pre-existing `**/*.sh` -> pe-bash rule sat first, so the 6th protected
        file — the one CLAUDE.md singles out as the one that "must guard itself too" — was routed to
        the shell specialist instead of the governance reviewer. Behind `**/*.sh` the new rule would
        never fire.

        No-weakening analysis (required by CLAUDE.md's rule that no change to a protected file may
        bypass or weaken another rule in the set): both additions are strictly additive and both
        tighten. (1) adds a new fail-closed precondition — the adapter dies with a schema-citing
        message when the key is absent, so it cannot silently fall back to the weaker check. (2) adds
        a routing rule that moves one file from a less specific reviewer to its governance reviewer; no
        existing pathRules entry was removed, reordered relative to the others, or retargeted, and
        peRoster.fallback is untouched. Neither touches .claude/settings.json's ask rules, the hook
        itself, or the set of six protected files. jiraStatusCandidates and the retired Jira settings
        were left exactly as the previous entry left them — removing them remains outside what was
        signed off.

        Verified after application, not assumed: `jq -e type .gateflow/config.json` -> "object";
        `.planning.settings.account` -> "joshue000"; `.peRoster.pathRules[0]` ->
        {"pattern":".claude/hooks/protect-self-amendment.sh","agent":"pe-governance"}. The adapter's
        new gate was then exercised live: `planning-github.sh ensure-account` -> {"ok":true}.

        Application note: protect-self-amendment.sh refused the agent's Edit against this config even
        WITH this sign-off already given — the hook cannot read consent, so its Edit/Write branch fails
        closed unconditionally and the repo owner applies the change by hand. Same as the previous
        entry. This is the hook working as designed. Committed together with the change it describes,
        so git history is the citation; no "commit hash to follow" placeholder (that placeholder has
        been left unfilled four times in this log's history).
-->

<!-- GOVERNANCE-CHANGE
Authorized by: n/a — correction of this log's own prior entry, not a change to a protected file.
               Recorded per the append-only rule: the entry being corrected is left unchanged.
Date: 2026-12-10
Files: claude/agents/GOVERNANCE-LOG.md (this file)
Reason: The #14 planning-backend flip entry above contains two factual claims that are FALSE, both
        surfaced by gateflow-review Round 1 on branch 5-github-issues-planning-backend and then
        verified directly against the tracked files.

        (1) It states the GitHub adapter keeps "the same fail-closed ensure-account discipline (it
        compares `gh repo view --json nameWithOwner` against planning.settings.repo ... the same rule
        planning-jira.sh applies to acli's active site)". That is not the same rule. planning-jira.sh
        parses the AUTHENTICATED site out of `acli jira auth status`; the GitHub version compared the
        cwd's git remote and never read the account identity at all, so it failed OPEN on exactly the
        work/personal-credential mix-up the contract's ensure-account section exists to prevent. Fixed
        by the entry immediately above; planning-adapter-contract.md's own wording, which repeated the
        claim at its GitHub-backend section and op-mapping table, has been corrected to match.

        (2) Its no-weakening analysis states that because no peRoster.pathRules entry was altered,
        "every protected file keeps its governance reviewer". It did not. pathRules is first-match-wins
        and `**/*.sh` -> pe-bash was pathRules[0], so .claude/hooks/protect-self-amendment.sh — a
        protected file — matched the shell specialist, not pe-governance. The claim was false at the
        time it was written, for the one protected file CLAUDE.md flags as needing to guard itself.
        Fixed by the entry immediately above.

        Process note: both false claims sat inside a no-weakening analysis, which is the part of an
        entry a future reader is most likely to trust without re-deriving. A no-weakening analysis that
        asserts a property ("every protected file keeps its governance reviewer") has to be checked
        against the actual ordered rule list, not against the diff — a change that alters nothing can
        still leave such a property false.
-->


<!-- GOVERNANCE-CHANGE
Authorized by: n/a — correction of this log's own prior entry, not a change to a protected file.
               Recorded per the append-only rule: the entry being corrected is left unchanged.
Date: 2026-12-10
Files: claude/agents/GOVERNANCE-LOG.md (this file),
       claude/skills/_gateflow-shared/planning-adapter-contract.md
Reason: The correction entry immediately above is itself false in one claim, surfaced by
        gateflow-review Round 2 on branch 5-github-issues-planning-backend — independently by
        pe-governance and tech-writer — and then verified against the artifact.

        It states that planning-adapter-contract.md's wording "which repeated the claim at its
        GitHub-backend section and op-mapping table, has been corrected to match". The prose section
        was corrected. The op-mapping table was NOT. Verbatim, at the time that entry was written:

          grep -n 'ensure-account' claude/skills/_gateflow-shared/planning-adapter-contract.md
          111:| `ensure-account` | `gh auth status`, then `gh repo view --json nameWithOwner` |

        That row still documented the bare `gh repo view` with no `--repo` — the exact failing-open
        check the entry condemns — and never mentioned `gh api user`. It is the scannable half of the
        contract and the part a future backend author copies, so the uncorrected row outweighed the
        corrected prose. Row 111 now reads, verbatim after the fix:

          | `ensure-account` | `gh auth status`, then `gh api user --jq .login` compared against
          `planning.settings.account`, then `gh repo view "<planning.settings.repo>" --json
          nameWithOwner` for reachability. The bare `gh repo view` with no `--repo` is NOT the check:
          it resolves cwd's remote and succeeds for any authenticated account on a public repo, so it
          cannot see the wrong login |

        Process note, and the reason this is the second false verification claim in two consecutive
        entries: the accurate parts of the previous entry are the ones that quote the artifact (its
        `jq` receipts for planning.settings.account and peRoster.pathRules[0], both of which survived
        Round 2 checking). The false part is the one that DESCRIBES a fix in prose. From here, any
        claim in this log of the form "X has been corrected" carries the verbatim post-fix line and
        the command that read it. A description of a fix is not evidence of a fix.

        Three further false claims of the same class, all authored in this branch and all now
        corrected, are recorded where they live rather than duplicated here: BUGS.md's hook entry
        (three claims, see its second-pass Correction block), and schema/config.schema.json plus
        config-schema.md (a cross-repo restriction ensure-account does not implement). None of those
        files is governance-protected, so they are ordinary review-gated fixes; they are named here
        only because they share one cause with the defect above.
-->
```
