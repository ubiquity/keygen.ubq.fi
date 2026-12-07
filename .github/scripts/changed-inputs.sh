#!/usr/bin/env bash
set -euo pipefail

base=$1
head=$2
code=false
spellcheck=false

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
  spellcheck=true
else
  # Confirm the CSS exclusion still exists before skipping spelling work.
  css_ignored=false
  if jq -e '.ignorePaths | index("**/*.css") != null' .cspell.json >/dev/null 2>&1; then
    css_ignored=true
  fi

  while IFS= read -r -d '' path; do
    case "$path" in
      README.md|ci-optimization-report.md|.github/pull_request_template.md|docs/*.md) ;;
      *) code=true ;;
    esac

    if [[ $path != *.css || $css_ignored == false ]]; then
      spellcheck=true
    fi
  done < "$paths"
fi

printf 'code=%s\nspellcheck=%s\n' "$code" "$spellcheck" >> "$GITHUB_OUTPUT"
