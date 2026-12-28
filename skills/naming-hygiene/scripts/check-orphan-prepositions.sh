#!/usr/bin/env bash
set -euo pipefail

BASE_REF="${1:-HEAD}"
ALLOWLIST_FILE=".naming-allowlist"
CODE_FILES=('*.py' '*.ts' '*.tsx' '*.js' '*.jsx' '*.mjs' '*.cjs' '*.sql')

# Check the whole repository, whichever folder this runs from
if ! repo_root="$(git rev-parse --show-toplevel 2>/dev/null)"; then
  echo "Not inside a git repository; nothing was checked." >&2
  exit 2
fi
cd "$repo_root"

if ! git rev-parse --quiet --verify "$BASE_REF^{tree}" >/dev/null; then
  echo "Unknown base ref '$BASE_REF'; nothing was checked." >&2
  exit 2
fi

# Lines added since the base ref (leading '+' stripped)
changed_lines() {
  git diff --no-ext-diff --no-color --unified=0 "$BASE_REF" -- "${CODE_FILES[@]}" \
    | grep -E '^\+[^+]' \
    | sed 's/^+//' || true
}

# Every line of new files that git doesn't track yet
untracked_lines() {
  git ls-files -z --others --exclude-standard -- "${CODE_FILES[@]}" \
    | xargs -0 grep -h -- '' /dev/null || true
}

# Collect added code lines only (skip whole-line comments)
added_lines="$({ changed_lines; untracked_lines; } | grep -vE '^\s*(#|//|/\*|\*|--)' || true)"

if [[ -z "$added_lines" ]]; then
  exit 0
fi

# Orphaned / generic-head patterns:
# 1. Trailing Of / For (camel/Pascal or snake_case)
# 2. Leading of / for + Upper or underscore
# 3. Generic placeholder + Of/For
PATTERN='(\b[A-Za-z][a-zA-Z0-9]*(Of|For)\b|\b[a-z][a-z0-9_]*_(of|for)\b|\b(of|for)[A-Z][A-Za-z0-9]*\b|\b(of|for)_[a-z0-9_]+\b|\b(thing|item|data|obj|val|foo|bar)(Of|For|_of|_for)\b)'

# Built-in exemptions (e.g., JSX htmlFor, JS/TS operators & stdlib)
DEFAULT_ALLOW='^(htmlFor|forEach|indexOf|lastIndexOf|valueOf|keyof|typeof|instanceof|isPrototypeOf|hasOwnProperty)$'

matches="$(echo "$added_lines" | grep -oE "$PATTERN" | sort -u || true)"

violations=""
while IFS= read -r token; do
  [[ -z "$token" ]] && continue
  if [[ "$token" =~ $DEFAULT_ALLOW ]]; then
    continue
  fi
  # Each allowlist line is an exact name or a regex for the whole name
  if [[ -f "$ALLOWLIST_FILE" ]] && grep -qxE -f "$ALLOWLIST_FILE" <<< "$token"; then
    continue
  fi
  violations+="${token}"$'\n'
done <<< "$matches"

if [[ -n "$violations" ]]; then
  echo "Orphaned Of/For identifier(s) found in added lines:" >&2
  printf '  - %s\n' $violations >&2
  echo "Allow complete names like HandlerForRequest, or add intentional exceptions to $ALLOWLIST_FILE." >&2
  exit 1
fi

exit 0
