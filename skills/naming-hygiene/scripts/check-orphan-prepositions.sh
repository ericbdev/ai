#!/usr/bin/env bash
set -euo pipefail

BASE_REF="${1:-HEAD}"
ALLOWLIST_FILE=".naming-allowlist"

# Collect added code lines only (strip leading '+')
diff_lines="$(git diff --unified=0 "$BASE_REF" -- \
  '*.py' '*.ts' '*.tsx' '*.js' '*.jsx' '*.mjs' '*.cjs' '*.sql' \
  | grep -E '^\+[^+]' \
  | sed 's/^+//' \
  | grep -vE '^\s*(#|//|/\*|\*|--)' || true)"

if [[ -z "$diff_lines" ]]; then
  exit 0
fi

# Orphaned / generic-head patterns:
# 1. Trailing Of / For (camel/Pascal or snake_case)
# 2. Leading of / for + Upper or underscore
# 3. Generic placeholder + Of/For
PATTERN='(\b[a-z][a-zA-Z0-9]*(Of|For)\b|\b[a-z][a-z0-9_]*_(of|for)\b|\b(of|for)[A-Z][A-Za-z0-9]*\b|\b(of|for)_[a-z0-9_]+\b|\b(thing|item|data|obj|val|foo|bar)(Of|For|_of|_for)\b)'

# Built-in exemptions (e.g., JSX htmlFor, JS/TS operators & stdlib)
DEFAULT_ALLOW='^(htmlFor|indexOf|lastIndexOf|valueOf|keyof|typeof|instanceof|isPrototypeOf|hasOwnProperty)$'

matches="$(echo "$diff_lines" | grep -oE "$PATTERN" | sort -u || true)"

violations=""
while IFS= read -r token; do
  [[ -z "$token" ]] && continue
  if [[ "$token" =~ $DEFAULT_ALLOW ]]; then
    continue
  fi
  if [[ -f "$ALLOWLIST_FILE" ]] && grep -qxF "$token" "$ALLOWLIST_FILE"; then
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
