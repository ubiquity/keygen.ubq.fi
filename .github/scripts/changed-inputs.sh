#!/usr/bin/env bash
set -euo pipefail

base=$1
head=$2
code=false

if [[ $GITHUB_EVENT_NAME == pull_request ]]; then
  # If there is more than one merge base, verify everything.
  base=$(git merge-base --all "$base" "$head") || base=
fi

paths=$(mktemp)
trap 'rm -f "$paths"' EXIT

# Missing history, a new branch (zero before SHA), or an ambiguous base
# should trigger full verification. Keep both paths of renames.
if [[ -z $base || $base == *$'\n'* ]] ||
  ! git diff --name-only --no-renames -z "$base" "$head" -- > "$paths"; then
  code=true
else
  while IFS= read -r -d '' path; do
    case "$path" in
      README.md|ci-optimization-report.md|.github/pull_request_template.md|docs/*.md) ;;
      *) code=true; break ;;
    esac
  done < "$paths"
fi

printf 'code=%s\n' "$code" >> "$GITHUB_OUTPUT"
