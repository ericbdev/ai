#!/usr/bin/env bash
# Runs TLC on every <Module>.<case>.cfg in a folder and compares the answer with
# the "\* Expect:" line of that file: "pass", or the one rule that must break.
#
# Usage: check-models.sh [folder]    (default: this skill's models)
# TLA2TOOLS_JAR=path uses your own tla2tools.jar; otherwise 1.7.4 is downloaded once.
set -euo pipefail

VERSION="1.7.4"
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
  cache="${XDG_CACHE_HOME:-$HOME/.cache}/tla-runbook"
  jar="$cache/tla2tools-$VERSION.jar"
  if [ ! -f "$jar" ]; then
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

# What TLC found: "pass", the broken rule, or "error". TLC does not name a broken
# PROPERTY, so a case that expects one must list only that one.
found_in() {
  local code="$1" log="$2" config="$3"
  case "$code" in
    0) echo pass ;;
    12) sed -n 's/^Error: Invariant \(.*\) is violated.*/\1/p' "$log" | head -n 1 ;;
    13) tr -d '\r' <"$config" | sed -nE 's/^PROPERT(Y|IES)[[:space:]]+//p' ;;
    *) echo "error" ;;
  esac
}

failures=0
cd "$models"
for config in "${configs[@]}"; do
  case_name="$(basename "$config" .cfg)"
  module="${case_name%%.*}"
  expected="$(tr -d '\r' <"$config" | sed -n 's/^\\\* Expect: *//p')"
  if [ -z "$expected" ]; then
    echo "FAIL $case_name: no '\\* Expect:' line"
    failures=$((failures + 1))
    continue
  fi
  code=0
  # TLC unpacks its standard modules into the temp folder; a shared one breaks parallel runs.
  java -XX:+UseParallelGC -Djava.io.tmpdir="$work" -cp "$jar" tlc2.TLC -metadir "$work/$case_name" \
    -config "$config" "$module.tla" >"$work/log" 2>&1 || code=$?
  found="$(found_in "$code" "$work/log" "$config")"
  if [ "$found" = "$expected" ]; then
    echo "ok   $case_name: $expected"
  else
    echo "FAIL $case_name: expected $expected, found ${found:-something else} (TLC exit code $code)"
    sed 's/^/     /' "$work/log"
    failures=$((failures + 1))
  fi
done

echo "${#configs[@]} checked, $failures failed"
[ "$failures" -eq 0 ]
