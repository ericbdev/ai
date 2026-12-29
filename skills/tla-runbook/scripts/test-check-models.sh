#!/usr/bin/env bash
# Tests check-models.sh on small models it must accept or refuse. Run it after changing that script.
set -euo pipefail

check="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/check-models.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

# One counter that stops at 2, with a rule of each kind that holds and that breaks.
module='---- MODULE Counter ----
EXTENDS Naturals
VARIABLE n
Init == n = 0
Next == n < 2 /\ n'"'"' = n + 1
Spec == Init /\ [][Next]_n /\ WF_n(Next)
Small == n <= 2
Tiny == n <= 1
Ends == <>(n = 2)
Escapes == <>(n = 3)
Stays == [][n = 0]_n
===='

# expect <name> <exit code> <text the output must hold> <settings file>
expect() {
  local name="$1" want="$2" text="$3" config="$4" folder code=0 output
  folder="$work/${name// /-}"
  mkdir -p "$folder"
  printf '%s\n' "$module" >"$folder/Counter.tla"
  printf '%s\n' "$config" 'SPECIFICATION Spec' 'CHECK_DEADLOCK FALSE' >"$folder/Counter.case.cfg"
  output="$("$check" "$folder" 2>&1)" || code=$?
  if [ "$code" -eq "$want" ] && grep -qF -- "$text" <<<"$output"; then
    echo "ok   $name"
  else
    echo "FAIL $name: exit code $code, expected $want with '$text'"
    grep -E '^(ok|FAIL)' <<<"$output" | sed 's/^/     /' || true
    failures=$((failures + 1))
  fi
}

expect "rules that hold" 0 "ok   Counter.case: pass" '\* Expect: pass
INVARIANT Small
PROPERTY Ends'
expect "the invariant that breaks" 0 "ok   Counter.case: Tiny" '\* Expect: Tiny
INVARIANTS Small Tiny'
expect "the property that breaks" 0 "ok   Counter.case: Escapes" '\* Expect: Escapes
PROPERTY Escapes'
expect "the step rule that breaks, named among others" 0 "ok   Counter.case: Stays" '\* Expect: Stays
PROPERTIES Ends Stays'
expect "another step rule than expected" 1 "expected Ends, found Stays" '\* Expect: Ends
PROPERTIES Ends Stays'
expect "a property on its own line, with a comment" 0 "ok   Counter.case: Escapes" '\* Expect: Escapes
PROPERTY \* never happens
  Escapes'
expect "Windows line endings" 0 "ok   Counter.case: Tiny" $'\\* Expect: Tiny\r\nINVARIANT Tiny\r'
expect "spaces after the expected rule" 0 "ok   Counter.case: Tiny" $'\\* Expect: Tiny  \nINVARIANT Tiny'
expect "another rule than expected" 1 "expected Small, found Tiny" '\* Expect: Small
INVARIANTS Small Tiny'
expect "a rule that should break and holds" 1 "expected Small, found pass" '\* Expect: Small
INVARIANT Small'
expect "several properties, one of them broken" 1 "list only one PROPERTY" '\* Expect: Escapes
PROPERTIES Ends Escapes'
expect "no expected answer" 1 "needs one" 'INVARIANT Small'
expect "two expected answers" 1 "needs one" '\* Expect: pass
\* Expect: Small
INVARIANT Small'
expect "a pass that checks no rule" 1 "checks no rule" '\* Expect: pass'
expect "an error is never expected" 1 "TLC could not check it" '\* Expect: error
INVARIANT Missing'

[ "$failures" -eq 0 ]
