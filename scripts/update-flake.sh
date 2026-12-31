#!/usr/bin/env bash
#
# Updates every input of the flake at the top of the current git repository,
# commits flake.lock, and pushes the branch to its upstream. Works in any project
# with a flake.nix at its root, from any directory inside it.
#
# Usage: update-flake [-m MESSAGE] [--no-push]
#
# Nothing is merged by hand:
#   - Uncommitted changes stop the run before anything is touched.
#   - Diverged branches are rebased. A conflict in flake.lock keeps upstream's
#     copy, since the lock is regenerated anyway. A conflict in any other file
#     aborts the rebase, leaving the branch as it was.
#   - A rejected push is retried once after syncing. If it is rejected again,
#     the commit stays local for you to push.

say() { printf 'update-flake: %s\n' "$*"; }
die() { printf 'update-flake: %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage: update-flake [-m MESSAGE] [--no-push]

Updates every input of the flake at the top of the current git repository,
commits flake.lock, and pushes the branch to its upstream.

  -m, --message MESSAGE  commit message (default: "chore: update flake")
      --no-push          commit, but do not push
  -h, --help             show this help
EOF
}

message="chore: update flake"
push=1
while (($# > 0)); do
  case "$1" in
    -m | --message)
      (($# >= 2)) || die "$1 needs a value"
      message="$2"
      shift 2
      ;;
    --message=*)
      message="${1#*=}"
      shift
      ;;
    --no-push)
      push=0
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      die "unknown argument: $1 (see --help)"
      ;;
  esac
done

root="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repository"
cd "$root"
[[ -f flake.nix ]] || die "no flake.nix at the top of $root"

branch="$(git symbolic-ref --quiet --short HEAD)" || die "HEAD is detached; check out a branch first"

if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
  git status --short --untracked-files=no >&2
  die "uncommitted changes (listed above); commit or stash them first"
fi

has_upstream=0
upstream=""
if upstream="$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
  has_upstream=1
fi

rebase_in_progress() {
  [[ -d "$(git rev-parse --git-path rebase-merge)" || -d "$(git rev-parse --git-path rebase-apply)" ]]
}

# Keeps resolving a stopped rebase while its only conflicts are in flake.lock.
# That file is regenerated afterwards, so upstream's copy is taken, and any commit
# this leaves empty is skipped. Returns 1 on a conflict in any other file, or
# on any other stop, and leaves the rebase in place for the caller to abort.
settle_lock_conflicts() {
  rebase_in_progress || return 1
  while rebase_in_progress; do
    [[ "$(git diff --name-only --diff-filter=U)" == flake.lock ]] || return 1
    say "flake.lock conflicts with $upstream; keeping its copy, which is regenerated below"
    # During a rebase, "ours" is the upstream commit being built on.
    if ! { git checkout --ours -- flake.lock && git add -- flake.lock; }; then
      return 1
    fi
    if git diff --cached --quiet; then
      git rebase --skip || true
    else
      GIT_EDITOR=true git rebase --continue || true
    fi
  done
}

# Brings the branch up to its upstream: a fast-forward when possible, otherwise
# the local commits are replayed on top of upstream.
sync() {
  ((has_upstream)) || return 0
  git fetch --quiet || die "git fetch failed"

  local ahead behind
  read -r ahead behind < <(git rev-list --left-right --count 'HEAD...@{u}')

  if ((behind == 0)); then
    return 0
  elif ((ahead == 0)); then
    git merge --ff-only --quiet '@{u}' || die "could not fast-forward $branch to $upstream"
  else
    say "$branch has diverged from $upstream; replaying $ahead local commit(s) on top"
    # git's own conflict report is captured: the script says what happened instead.
    local files rebase_log
    if ! rebase_log="$(git rebase --quiet '@{u}' 2>&1)" && ! settle_lock_conflicts; then
      files="$(git diff --name-only --diff-filter=U | paste -sd' ' -)"
      if rebase_in_progress; then
        git rebase --abort
      fi
      if [[ -n "$files" ]]; then
        die "rebasing onto $upstream conflicts in: $files
$branch is unchanged. Resolve the conflicts by hand (git pull --rebase), then run update-flake again."
      fi
      printf '%s\n' "$rebase_log" >&2
      die "rebasing onto $upstream failed; $branch is unchanged"
    fi
  fi
}

# Re-resolves every input and stages the resulting flake.lock.
update_lock() {
  say "updating flake inputs"
  if ! nix flake update; then
    git checkout --quiet -- flake.lock 2>/dev/null || true
    die "nix flake update failed; flake.lock was restored"
  fi
  if [[ -e flake.lock ]]; then
    git add -- flake.lock || die "git would not stage flake.lock (is it ignored?)"
  fi
}

for attempt in 1 2; do
  sync
  update_lock

  if git diff --cached --quiet; then
    say "flake.lock is already up to date"
  else
    git commit --quiet -m "$message" ||
      die "commit failed (a hook?); flake.lock is staged and nothing was pushed"
    say "committed: $message"
  fi

  if ((push == 0)); then
    say "not pushed (--no-push)"
    exit 0
  fi
  if ((has_upstream == 0)); then
    say "$branch has no upstream, so nothing was pushed; publish it with git push -u"
    exit 0
  fi
  if [[ "$(git rev-list --count '@{u}..HEAD')" == 0 ]]; then
    say "nothing to push"
    exit 0
  fi
  if git push --quiet; then
    say "pushed $branch to $upstream"
    exit 0
  fi
  if ((attempt == 1)); then
    say "push was rejected; syncing with $upstream and retrying once"
  fi
done

die "push was rejected again; the commit stays on $branch. Pull or rebase, then git push"
