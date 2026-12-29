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

# Lines added since the base ref (leading '+' stripped), plus every line of new
# files that git doesn't track yet. Takes the file patterns to look in.
collect_added_lines() {
  git diff --no-ext-diff --no-color --unified=0 "$BASE_REF" -- "$@" \
    | grep -E '^\+[^+]' \
    | sed 's/^+//' || true
  git ls-files -z --others --exclude-standard -- "$@" \
    | xargs -0 grep -h -- '' /dev/null || true
}

# Terraform: only the lines that name a block. Arguments such as for_each or
# wait_for belong to Terraform and its providers.
collect_terraform_labels() {
  collect_added_lines '*.tf' \
    | grep -E '^\s*(resource|data|module|variable|output)\s+"' || true
}

# Collect added code lines only (skip whole-line comments)
added_lines="$({ collect_added_lines "${CODE_FILES[@]}"; collect_terraform_labels; } \
  | grep -vE '^\s*(#|//|/\*|\*|--)' || true)"

if [[ -z "$added_lines" ]]; then
  exit 0
fi

# Trailing Of / For (camel/Pascal or snake_case)
TRAILING='\b[A-Za-z][a-zA-Z0-9]*(Of|For)\b|\b[a-z][a-z0-9_]*_(of|for)\b'
# Leading of / for + Upper or underscore, or a generic placeholder + Of/For
LEADING_OR_GENERIC='\b(of|for)[A-Z][A-Za-z0-9]*\b|\b(of|for)_[a-z0-9_]+\b|\b(thing|item|data|obj|val|foo|bar)(Of|For|_of|_for)\b'

# Member functions may end in Of / For: their receiver and argument complete the
# name, as in registry.ownerOf(tokenId). This drops those names line by line.
# A bare call that starts a line looks like a method, so it is dropped too; the
# function's own definition is still checked.
drop_member_functions() {
  local s='[[:space:]]*'
  local name='([A-Za-z][A-Za-z0-9]*(Of|For)|[a-z][a-z0-9_]*_(of|for))'
  local start="^(${s}((public|private|protected|static|abstract|override|readonly|declare|async)[[:space:]]+)*[*#]?)"
  local function_value="(async[[:space:]]+)?(function|<|\\(${s}\$|\\(.*=>|[A-Za-z_\$][A-Za-z0-9_\$]*${s}=>)"
  sed -E \
    -e "s/\\.${name}(<[^()]*>)?\\(/.(/g" \
    -e "s/${start}${name}([?]?(<[^()]*>)?\\()/\\1\\7/" \
    -e "s/${start}${name}([?!]?${s}(:[^=]*)?=${s}${function_value})/\\1\\7/" \
    -e "s/${start}${name}([?!]?${s}:${s}${function_value})/\\1\\7/" \
    -e "s/^([[:space:]]+(async[[:space:]]+)?def[[:space:]]+)${name}\\(/\\1(/" \
    -e "s/^([[:space:]]+)${name}(${s}:${s}Callable)/\\1\\5/"
}

# Built-in exemptions (e.g., JSX htmlFor, JS/TS operators & stdlib)
DEFAULT_ALLOW='^(htmlFor|forEach|indexOf|lastIndexOf|valueOf|keyof|typeof|instanceof|isPrototypeOf|hasOwnProperty)$'

matches="$({
  grep -oE "$LEADING_OR_GENERIC" <<< "$added_lines" || true
  drop_member_functions <<< "$added_lines" | grep -oE "$TRAILING" || true
} | sort -u)"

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
