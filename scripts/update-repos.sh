#!/usr/bin/env bash
#
# Updates every git repository beneath the current directory, however deep, from
# its upstream.
#
# A repo is touched only if it has no changes (tracked or untracked) and at least
# one remote. Each one gets `git fetch`, then `git pull --ff-only`, so a diverged
# branch is reported and left alone instead of getting a merge commit. Credential
# prompts are disabled, so a repo that needs them fails instead of stalling the
# run. node_modules, .venv and .devenv are not searched.
#
# Usage: update-repos
#
# Exits 1 if any repo failed, 0 otherwise.

(($# == 0)) || {
  echo "usage: update-repos (no arguments; run it where the repositories are)" >&2
  exit 2
}

export GIT_TERMINAL_PROMPT=0

echo "updating repositories under $PWD"
echo

updated=0 current=0 dirty=0 no_remote=0 no_upstream=0 skipped=0 failed=0

# Repos are found by their .git entry: a directory for a normal clone, a file for
# worktrees and submodules. The search does not descend into .git itself, nor
# into dependency and tool-state directories.
while IFS= read -r -d '' git_entry; do
  repo="${git_entry%/.git}"
  name="${repo#./}"

  # A broken .git makes git act on an enclosing repo, so only continue when this
  # directory is the repo's own top level.
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || top=""
  if [[ -z "$top" || "$(cd "$top" && pwd -P)" != "$(cd "$repo" && pwd -P)" ]]; then
    echo "SKIP      $name (not a working tree)"
    skipped=$((skipped + 1))
    continue
  fi

  if ! status="$(git -C "$repo" status --porcelain 2>/dev/null)"; then
    echo "FAIL      $name (git status failed)"
    failed=$((failed + 1))
    continue
  fi
  if [[ -n "$status" ]]; then
    echo "DIRTY     $name"
    dirty=$((dirty + 1))
    continue
  fi
  if [[ -z "$(git -C "$repo" remote)" ]]; then
    echo "NO REMOTE $name"
    no_remote=$((no_remote + 1))
    continue
  fi
  if ! git -C "$repo" rev-parse --verify --quiet '@{u}' >/dev/null; then
    echo "NO UPSTREAM $name"
    no_upstream=$((no_upstream + 1))
    continue
  fi

  if ! git -C "$repo" fetch --quiet; then
    echo "FAIL      $name (fetch)"
    failed=$((failed + 1))
    continue
  fi

  before="$(git -C "$repo" rev-parse HEAD 2>/dev/null)" || before=""
  if ! git -C "$repo" pull --ff-only --quiet; then
    echo "FAIL      $name (pull --ff-only)"
    failed=$((failed + 1))
    continue
  fi

  if [[ "$(git -C "$repo" rev-parse HEAD 2>/dev/null)" == "$before" ]]; then
    echo "CURRENT   $name"
    current=$((current + 1))
  else
    echo "UPDATED   $name"
    updated=$((updated + 1))
  fi
done < <(find . \( -name node_modules -o -name .venv -o -name .devenv \) -prune \
              -o -name .git -print0 -prune)

echo
echo "updated $updated, current $current, dirty $dirty, no remote $no_remote, no upstream $no_upstream, skipped $skipped, failed $failed"
[[ "$failed" -eq 0 ]]
