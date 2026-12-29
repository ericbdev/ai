#!/usr/bin/env bash
# Runs TLC on every <Module>.<case>.cfg in a folder and compares the answer with
# the "\* Expect:" line of that file: "pass", or the one rule that must break.
#
# Usage: check-models.sh [folder]    (default: this skill's models)
# TLA2TOOLS_JAR=path uses your own tla2tools.jar; otherwise 1.7.4 is downloaded once.
set -euo pipefail

VERSION="1.7.4"
# The same value nixpkgs pins for this release.
SHA256="936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88"

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
models="${1:-$script_dir/../models}"

stop() { echo "$1 Nothing was checked." >&2; exit 2; }

[ -d "$models" ] || stop "No folder '$models'."
models="$(cd "$models" && pwd)"
java -version >/dev/null 2>&1 || stop "TLC needs Java."

sha256_of() {
  if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

jar="${TLA2TOOLS_JAR:-}"
if [ -n "$jar" ]; then
  [ -f "$jar" ] || stop "No file '$jar'."
  jar="$(cd "$(dirname "$jar")" && pwd)/$(basename "$jar")"
else
  command -v sha256sum >/dev/null || command -v shasum >/dev/null \
    || stop "Checking the download needs sha256sum or shasum."
  cache="${XDG_CACHE_HOME:-$HOME/.cache}/tla-runbook"
  jar="$cache/tla2tools-$VERSION.jar"
  if [ ! -f "$jar" ] || [ "$(sha256_of "$jar")" != "$SHA256" ]; then
    echo "Downloading tla2tools.jar $VERSION"
    curl -fsSL --retry 3 -o "$work/tla2tools.jar" \
      "https://github.com/tlaplus/tlaplus/releases/download/v$VERSION/tla2tools.jar" \
      || stop "The download failed."
    [ "$(sha256_of "$work/tla2tools.jar")" = "$SHA256" ] || stop "The download has the wrong checksum."
    mkdir -p "$cache"
    mv "$work/tla2tools.jar" "$jar"
  fi
fi

shopt -s nullglob
configs=("$models"/*.cfg)
[ "${#configs[@]}" -gt 0 ] || stop "No .cfg files in '$models'."

# The rules a settings file lists under INVARIANT(S) or PROPERTY / PROPERTIES.
rules_of() {
  local kind="$1" config="$2"
  tr -d '\r' <"$config" | awk -v kind="$kind" '
    { sub(/\\\*.*/, "") }
    $1 ~ /^(SPECIFICATION|INIT|NEXT|CONSTANTS?|INVARIANTS?|PROPERTY|PROPERTIES|CONSTRAINTS?|ACTION_CONSTRAINTS?|SYMMETRY|VIEW|ALIAS|POSTCONDITION|CHECK_DEADLOCK)$/ {
      on = ($1 ~ kind); $1 = ""
    }
    on { for (i = 1; i <= NF; i++) if ($i != "") print $i }'
}

# Prints what is wrong with a case, or nothing when TLC's answer is the expected one.
problem_with() {
  local config="$1" log="$2" code="$3" expected="$4" found
  case "$code" in
    0) found=pass ;;
    12) found="$(sed -n 's/^Error: Invariant \(.*\) is violated.*/\1/p' "$log" | head -n 1)" ;;
    13)
      # TLC names a broken step rule, [][...]_vars, but no other PROPERTY. For those the
      # file must list only the one that breaks.
      found="$(rules_of '^PROPERT' "$config")"
      if grep -q '^Error: Action property .* is violated' "$log"; then
        found="$(sed -n 's/^Error: Action property \(.*\) is violated.*/\1/p' "$log" | head -n 1)"
      elif ! grep -q '^Error: Temporal properties were violated' "$log"; then
        found=""
      elif [ "$(wc -l <<<"$found")" -ne 1 ]; then
        echo "a PROPERTY broke and TLC does not name it: list only one PROPERTY"
        return
      fi
      ;;
    *) found="" ;;
  esac
  if [ -z "$found" ]; then
    echo "TLC could not check it (exit code $code)"
  elif [ "$found" != "$expected" ]; then
    echo "expected $expected, found $found (exit code $code)"
  elif [ "$found" = pass ] && [ -z "$(rules_of '^(INVARIANT|PROPERT)' "$config")" ]; then
    echo "checks no rule, so a pass says nothing"
  fi
}

failures=0
cd "$models"
for config in "${configs[@]}"; do
  case_name="$(basename "$config" .cfg)"
  module="${case_name%%.*}"
  log="$work/$case_name/log"
  mkdir -p "$work/$case_name/tmp"
  : >"$log"
  expected="$(tr -d '\r' <"$config" | sed -n 's/^\\\* Expect:[[:space:]]*\(.*[^[:space:]]\)[[:space:]]*$/\1/p')"
  if [ -z "$expected" ] || [ "$(wc -l <<<"$expected")" -ne 1 ]; then
    problem="needs one '\\* Expect:' line: pass, or the one rule that must break"
  else
    code=0
    # TLC unpacks its standard modules into the temp folder; a shared one breaks parallel runs.
    java -XX:+UseParallelGC -Djava.io.tmpdir="$work/$case_name/tmp" -cp "$jar" tlc2.TLC \
      -metadir "$work/$case_name/states" -config "$config" "$module.tla" >"$log" 2>&1 || code=$?
    problem="$(problem_with "$config" "$log" "$code" "$expected")"
  fi
  if [ -z "$problem" ]; then
    echo "ok   $case_name: $expected"
  else
    echo "FAIL $case_name: $problem"
    sed 's/^/     /' "$log"
    failures=$((failures + 1))
  fi
done

echo "${#configs[@]} checked, $failures failed"
[ "$failures" -eq 0 ]
