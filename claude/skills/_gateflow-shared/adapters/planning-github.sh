#!/usr/bin/env bash
# Planning adapter — GitHub Issues backend. Contract: ../planning-adapter-contract.md
# Every op prints one JSON object to stdout on success, exits non-zero with a
# one-line error on stderr on failure. ensure-account is fail-closed: gh has ONE
# global active account, so every other op calls it first.
set -euo pipefail

die() { echo "planning-github: $1" >&2; exit 1; }

command -v gh >/dev/null 2>&1 || die "gh not found — install the GitHub CLI"
command -v jq >/dev/null 2>&1 || die "jq not found — brew install jq"

CONFIG=".gateflow/config.json"
[ -f "$CONFIG" ] || die "no $CONFIG in the current project — see config-schema.md"

expected_repo=$(jq -r '.planning.settings.repo' "$CONFIG")
[ -n "$expected_repo" ] && [ "$expected_repo" != "null" ] \
  || die "planning.settings.repo missing from $CONFIG — expected \"owner/name\", see config-schema.md"

# GitHub Issues has only OPEN/CLOSED, so "in progress" is carried by a label.
# The FIRST label under this prefix is read as the status, and transition-to
# removes that one when it adds another; two status-prefixed labels on one issue
# are not reconciled.
status_prefix=$(jq -r '.planning.settings.statusLabelPrefix // "status:"' "$CONFIG")
# jq's `//` defaults only null/false, so an explicit "" survives it — and then
# startswith("") matches EVERY label, so the first label of any kind is read as
# the status and transition-to strips it. Fail closed instead.
[ -n "$status_prefix" ] \
  || die "planning.settings.statusLabelPrefix is empty in $CONFIG — every label would be read as a status marker, see config-schema.md"

expected_account=$(jq -r '.planning.settings.account' "$CONFIG")
[ -n "$expected_account" ] && [ "$expected_account" != "null" ] \
  || die "planning.settings.account missing from $CONFIG — expected the gh login that must be active, see config-schema.md"

# This is an ACCOUNT-identity gate, per the contract's ensure-account section: the
# risk is a work/personal gh login being active, not the wrong checkout. `gh repo
# view` alone cannot see that — without --repo it resolves cwd's remote, and on a
# PUBLIC repo it succeeds for any authenticated account. So compare the login.
ensure_account() {
  local active_login active_repo
  gh auth status >/dev/null 2>&1 || die "gh is not authenticated — run 'gh auth login'"
  active_login=$(gh api user --jq .login 2>/dev/null) \
    || die "gh api user failed — cannot identify the active account, refusing to proceed"
  case "$active_login" in
    ''|null) die "gh api user returned no login — refusing to proceed" ;;
  esac
  [ "$active_login" = "$expected_account" ] \
    || die "gh is authenticated as '$active_login', this project needs '$expected_account' — run 'gh auth switch' first (never auto-switched, see planning-adapter-contract.md)"
  # Reachability of the CONFIGURED repo, not of cwd's remote — every other op
  # passes --repo "$expected_repo", so that is the thing that must be reachable.
  active_repo=$(gh repo view "$expected_repo" --json nameWithOwner --jq .nameWithOwner 2>/dev/null) \
    || die "gh repo view $expected_repo failed — '$active_login' has no access to it"
  [ "$active_repo" = "$expected_repo" ] \
    || die "gh resolved '$expected_repo' to '$active_repo' — refusing to proceed"
}

# Issue numbers are the keys. Accept "#4" and "4" alike; reject anything else
# before it reaches gh, so a Jira-style key can't silently create a bad URL.
normalize_key() {
  local k="${1#\#}"
  case "$k" in
    ''|*[!0-9]*) die "'$1' is not a GitHub issue number — this backend keys on issue numbers, not PROJ-N" ;;
  esac
  printf '%s' "$k"
}

# closed -> done; open with a status label -> indeterminate; open without -> new.
# Mirrors Jira's standardized statusCategory so no calling skill has to branch.
derive_category() {
  local state="$1" status_label="$2"
  if [ "$state" = "CLOSED" ] || [ "$state" = "closed" ]; then
    printf 'done'
  elif [ -n "$status_label" ]; then
    printf 'indeterminate'
  else
    printf 'new'
  fi
}

# First label matching the status prefix, or empty.
first_status_label() {
  printf '%s' "$1" | jq -r --arg p "$status_prefix" \
    '[.[] | .name | select(startswith($p))] | (.[0] // "")'
}

op="${1:-}"; shift || true
[ "$op" = "ensure-account" ] || ensure_account

case "$op" in
  ensure-account)
    ensure_account
    echo '{"ok":true}'
    ;;

  get-ticket)
    key=$(normalize_key "${1:-}")
    issue=$(gh issue view "$key" --repo "$expected_repo" --json number,title,body,state,labels) \
      || die "gh issue view $key failed — not found, or wrong account (run ensure-account)"
    labels=$(printf '%s' "$issue" | jq -c '.labels')
    status_label=$(first_status_label "$labels")
    state=$(printf '%s' "$issue" | jq -r '.state')
    category=$(derive_category "$state" "$status_label")
    printf '%s' "$issue" | jq --arg cat "$category" --arg st "${status_label:-$state}" \
      '{key: (.number|tostring), summary: .title, description: .body, statusCategory: $cat, status: $st}'
    ;;

  transition-to)
    key=$(normalize_key "${1:-}"); target="${2:-}"
    [ -n "$target" ] || die "transition-to requires <KEY> <semanticTarget>"

    # Validate the target only. It is deliberately NOT mapped to a statusCategory:
    # activeWork and inReview both collapse to "indeterminate", so a category is
    # not enough to tell them apart. $target indexes githubStatusCandidates below,
    # and this case is what confines it to a known key.
    case "$target" in
      activeWork|inReview|done) ;;
      *) die "transition-to: unknown semantic target '$target' — expected activeWork|inReview|done" ;;
    esac

    issue=$(gh issue view "$key" --repo "$expected_repo" --json state,labels) \
      || die "gh issue view $key failed before transition"
    labels=$(printf '%s' "$issue" | jq -c '.labels')
    state=$(printf '%s' "$issue" | jq -r '.state')
    current_label=$(first_status_label "$labels")
    category=$(derive_category "$state" "$current_label")

    # A closed issue is past every indeterminate target, and `done` is terminal.
    if [ "$category" = "done" ]; then
      echo '{"status":"already-there"}'
      exit 0
    fi

    if [ "$target" = "done" ]; then
      gh issue close "$key" --repo "$expected_repo" >/dev/null 2>&1 \
        || die "gh issue close $key failed"
      echo '{"status":"closed"}'
      exit 0
    fi

    # Portable read loop, not `mapfile` — macOS ships bash 3.2 by default (GPLv3
    # licensing means Apple never updates it), and `mapfile` is bash-4+ only.
    candidates=()
    while IFS= read -r line; do
      candidates+=("$line")
    done < <(jq -r ".githubStatusCandidates.${target}[]?" "$CONFIG")
    [ "${#candidates[@]}" -gt 0 ] || die "no githubStatusCandidates.$target configured in $CONFIG"

    # Short-circuit on membership in THIS target's candidate list, never on the
    # derived category. derive_category collapses every status-prefixed label to
    # "indeterminate", and both activeWork and inReview want that category — so a
    # category comparison here reported "already-there" for inReview on an issue
    # labelled status:in-progress and never applied status:in-review at all. The
    # Jira backend's equivalent comparison has the same defect (see BUGS.md).
    for name in "${candidates[@]}"; do
      if [ -n "$current_label" ] && [ "$current_label" = "$name" ]; then
        echo '{"status":"already-there"}'
        exit 0
      fi
    done

    for name in "${candidates[@]}"; do
      args=(issue edit "$key" --repo "$expected_repo" --add-label "$name")
      # A status label is mutually exclusive — drop whichever one is on the issue now.
      if [ -n "$current_label" ] && [ "$current_label" != "$name" ]; then
        args+=(--remove-label "$current_label")
      fi
      # `--add-label` fails when the label doesn't exist in the repo, which is the
      # same "let the tracker reject an unreachable name" walk the contract specifies.
      if gh "${args[@]}" >/dev/null 2>&1; then
        printf '{"status":"%s"}\n' "$name"
        exit 0
      fi
    done

    echo "planning-github: could not transition $key to '$target' — none of [${candidates[*]}] exist as labels in $expected_repo." >&2
    echo "  Manual fallback: gh label create \"${candidates[0]}\" --repo $expected_repo && gh issue edit $key --repo $expected_repo --add-label \"${candidates[0]}\"" >&2
    echo '{"status":"manual-fallback-required"}'
    ;;

  add-comment)
    key=$(normalize_key "${1:-}"); shift || true
    body_file=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --body-file) [ $# -ge 2 ] || die "add-comment: --body-file requires a value"; body_file="$2"; shift 2 ;;
        *) shift ;;
      esac
    done
    [ -n "$body_file" ] || die "add-comment requires <KEY> --body-file"
    [ -f "$body_file" ] || die "add-comment: no such file $body_file"
    # Unlike the Jira backend, no id-recovery lookup and no body round-trip check
    # are needed: `gh issue comment` prints the created comment's own URL, whose
    # #issuecomment-<id> fragment IS the id. There is no "newest comment"
    # heuristic, so a concurrent comment cannot hand back the wrong id.
    url=$(gh issue comment "$key" --repo "$expected_repo" --body-file "$body_file") \
      || die "gh issue comment failed"
    comment_id="${url##*#issuecomment-}"
    case "$comment_id" in
      ''|*[!0-9]*) die "add-comment: posted a comment but could not parse an id out of '$url' — do not retry, that would double-post" ;;
    esac
    printf '{"ok":true,"id":"%s"}\n' "$comment_id"
    ;;

  update-comment)
    key=$(normalize_key "${1:-}"); shift || true
    id="" body_file=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --id) [ $# -ge 2 ] || die "update-comment: --id requires a value"; id="$2"; shift 2 ;;
        --body-file) [ $# -ge 2 ] || die "update-comment: --body-file requires a value"; body_file="$2"; shift 2 ;;
        *) shift ;;
      esac
    done
    [ -n "$id" ] && [ -n "$body_file" ] || die "update-comment requires <KEY> --id <ID> --body-file"
    [ -f "$body_file" ] || die "update-comment: no such file $body_file"
    # Build the payload with jq --rawfile rather than `gh api -F body=@file`:
    # -F applies typed parsing, so a body that happens to look like a number or
    # boolean would be sent as the wrong JSON type.
    jq -n --rawfile b "$body_file" '{body: $b}' \
      | gh api --method PATCH "repos/$expected_repo/issues/comments/$id" --input - >/dev/null \
      || die "gh api PATCH issues/comments/$id failed"
    echo '{"ok":true}'
    ;;

  create-ticket)
    type="" summary="" desc_file="" parent=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --type) [ $# -ge 2 ] || die "create-ticket: --type requires a value"; type="$2"; shift 2 ;;
        --summary) [ $# -ge 2 ] || die "create-ticket: --summary requires a value"; summary="$2"; shift 2 ;;
        --description-file) [ $# -ge 2 ] || die "create-ticket: --description-file requires a value"; desc_file="$2"; shift 2 ;;
        --parent) [ $# -ge 2 ] || die "create-ticket: --parent requires a value"; parent="$2"; shift 2 ;;
        *) die "create-ticket: unknown arg $1" ;;
      esac
    done
    [ -n "$type" ] && [ -n "$summary" ] && [ -n "$desc_file" ] \
      || die "create-ticket requires --type --summary --description-file"
    [ -f "$desc_file" ] || die "create-ticket: no such file $desc_file"
    [ -s "$desc_file" ] || die "create-ticket: $desc_file is empty — give it at least one line of real text"

    # `tr`, not ${type,,} — that expansion is bash-4+ only (see the mapfile note above).
    type_label="type:$(printf '%s' "$type" | tr '[:upper:]' '[:lower:]')"
    url=$(gh issue create --repo "$expected_repo" --title "$summary" \
            --body-file "$desc_file" --label "$type_label") \
      || die "gh issue create failed — does the label '$type_label' exist in $expected_repo?"
    key="${url##*/}"
    case "$key" in
      ''|*[!0-9]*) die "create-ticket: created an issue but could not parse its number out of '$url'" ;;
    esac

    if [ -n "$parent" ]; then
      parent_key=$(normalize_key "$parent")
      # The sub-issues endpoint wants the child's REST database id, NOT its issue
      # number, and not the GraphQL node id either — passing the number silently
      # links the wrong issue when numbers and ids diverge, which they always do.
      child_id=$(gh api "repos/$expected_repo/issues/$key" --jq .id) \
        || die "created issue #$key but could not read its database id to link it under #$parent_key"
      gh api --method POST "repos/$expected_repo/issues/$parent_key/sub_issues" \
        -F "sub_issue_id=$child_id" >/dev/null \
        || die "created issue #$key but failed to link it as a sub-issue of #$parent_key — link it manually, do not re-run create-ticket (that would duplicate the issue)"
    fi

    printf '{"key":"%s"}\n' "$key"
    ;;

  get-children-status)
    epic=$(normalize_key "${1:-}")
    rows=$(gh api --paginate "repos/$expected_repo/issues/$epic/sub_issues") \
      || die "gh api sub_issues failed for #$epic"
    printf '%s' "$rows" | jq -s 'add // [] | {
      total: length,
      done: [.[] | select(.state == "closed")] | length,
      children: [.[] | {key: (.number|tostring), summary: .title, status: .state}]
    }'
    ;;

  *)
    die "unknown op '$op' — see planning-adapter-contract.md"
    ;;
esac
