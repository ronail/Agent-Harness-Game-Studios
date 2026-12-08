#!/usr/bin/env bash
#
# run-tlc.sh -- model-check the TLA+ specs in this directory.
#
# WHAT THIS IS FOR
#   verification/tla/*.tla are machine-checked statements about the harness:
#   the story lifecycle cannot reach Done without its gates, and config
#   resolution honours its documented precedence in every configuration. This
#   script is the only way to run them, and it is deliberately boring: no hook
#   calls it, no skill calls it, and nothing in .claude/ depends on it.
#
# JAVA IS OPTIONAL
#   The specs are plain text and the framework reads none of them, so Java is a
#   contributor tool here, not a framework dependency -- exactly like a linter.
#   If java is missing or too old, this script prints one line and
#   exits 0. Nothing else in the repo changes behaviour.
#
#   The jar is pinned by URL AND sha256 rather than tracking `latest`:
#   tla2tools.jar releases after v1.7.1 need Java 11, and an unpinned download
#   would silently turn "the specs pass" into "the specs do not run".
#
# THE JAR IS NOT COMMITTED
#   It is ~2 MB of third-party bytecode. It is fetched into
#   verification/.cache/ on first use and that directory is gitignored.
#
# Usage:
#   bash verification/tla/run-tlc.sh             check both specs
#   bash verification/tla/run-tlc.sh --check     also fail if RigorTable.tla is stale
#   bash verification/tla/run-tlc.sh --selftest  prove the checker can fail
#   bash verification/tla/run-tlc.sh --verbose   keep TLC's full output
#
# Exit codes:
#   0  specs hold (or were skipped because Java is unavailable)
#   1  an invariant was violated, the table is stale, or the self-test failed
#   2  usage error / a spec or config file is missing

set -u

HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
ROOT=$(cd "$HERE/../.." && pwd) || exit 2
CACHE="$ROOT/verification/.cache"
JAR="$CACHE/tla2tools.jar"

# TMPDIR often ends in a slash, and mktemp then yields ".../T//x". TLC has
# thrown on that doubled separator, so it is normalised once here.
TMPBASE=${TMPDIR:-/tmp}
TMPBASE=${TMPBASE%/}

JAR_URL="https://github.com/tlaplus/tlaplus/releases/download/v1.7.1/tla2tools.jar"
JAR_SHA256="d532ba31aafe17afba1130f92410d9257454ff7393d1eb2fe032f0c07f352da5"

DO_CHECK=0
VERBOSE=0
SELFTEST=0

for arg in "$@"; do
  case "$arg" in
    --check)    DO_CHECK=1 ;;
    --selftest) SELFTEST=1 ;;
    --verbose)  VERBOSE=1 ;;
    -h|--help)  sed -n '2,34p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "run-tlc: unknown argument: $arg (try --help)" >&2; exit 2 ;;
  esac
done

say() { printf '%s\n' "$*"; }

# --- Java, or a graceful stop ------------------------------------------------
need_java() {
  command -v java >/dev/null 2>&1 || return 1
  # Probe by output, not exit status: `tlc2.TLC -help` prints its usage and
  # exits 1, so treating the status as the signal reports a working JRE as
  # broken. The phrase, not the class name -- the JVM's own "could not find or
  # load main class tlc2.TLC" error also contains "TLC" and would pass a looser
  # match while nothing is actually loadable.
  java -cp "$JAR" tlc2.TLC -help 2>&1 | grep -q 'provides model checking' || return 1
  return 0
}

# --- Fetch the pinned jar ----------------------------------------------------
sha_of() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  else echo ""; fi
}

fetch_jar() {
  mkdir -p "$CACHE" || return 1
  say "run-tlc: fetching tla2tools.jar (v1.7.1) into verification/.cache/"
  # curl on an older macOS ships a TLS stack github.com refuses; python3 is the
  # more reliable of the two, so it is tried first.
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$JAR_URL" "$JAR" <<'PY' || return 1
import sys, urllib.request
urllib.request.urlretrieve(sys.argv[1], sys.argv[2])
PY
  elif command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$JAR" "$JAR_URL" || return 1
  else
    say "run-tlc: no python3 and no curl, cannot fetch the jar" >&2
    return 1
  fi
  [ -s "$JAR" ] || return 1
  return 0
}

if [ -n "${TLA2TOOLS_JAR:-}" ]; then
  JAR="$TLA2TOOLS_JAR"
elif ! command -v java >/dev/null 2>&1; then
  # Checked before the download: fetching 2 MB for a JRE that is not there is
  # pure waste, and the absence of Java is not an error.
  say "run-tlc: skipped (no java on PATH)"
  say "          install a JRE (8 or newer) to model-check; nothing else needs it"
  exit 0
elif [ ! -f "$JAR" ]; then
  fetch_jar || { say "run-tlc: skipped (could not fetch $JAR_URL)"; exit 0; }
fi

if [ "$JAR" != "${TLA2TOOLS_JAR:-}" ]; then
  GOT=$(sha_of "$JAR")
  if [ -n "$GOT" ] && [ "$GOT" != "$JAR_SHA256" ]; then
    say "run-tlc: $JAR does not match the pinned sha256" >&2
    say "  expected $JAR_SHA256" >&2
    say "  got      $GOT" >&2
    say "  rm it and re-run to fetch a clean copy" >&2
    exit 1
  fi
fi

if ! need_java; then
  say "run-tlc: skipped (java not available, or it cannot load the pinned jar)"
  say "          install a JRE (8 or newer) to model-check; nothing else needs it"
  exit 0
fi

# --- Optional staleness gate -------------------------------------------------
if [ "$DO_CHECK" = 1 ]; then
  bash "$HERE/generate-rigor-table.sh" --check || exit 1
fi

# --- Run one spec ------------------------------------------------------------
# run_spec NAME -- returns TLC's exit status. 0 means every invariant held.
run_spec() {
  local name="$1" cfg="$1.cfg" tla="$1.tla" log
  [ -f "$HERE/$cfg" ] || { say "run-tlc: missing $cfg" >&2; return 2; }
  [ -f "$HERE/$tla" ] || { say "run-tlc: missing $tla" >&2; return 2; }

  log=$(mktemp "$TMPBASE/tlc-$name.XXXXXX") || return 2
  # -metadir keeps TLC's state dump out of the repo: by default it writes a
  # states/ directory beside the spec, which would appear as untracked files.
  java -cp "$JAR" tlc2.TLC -metadir "$CACHE/tlc-$name" \
    -config "$HERE/$cfg" -workers 2 "$HERE/$tla" > "$log" 2>&1
  local rc=$?

  if [ "$rc" -eq 0 ]; then
    say "$name: OK  $(grep -o '[0-9]* distinct states found' "$log" | head -1)"
  else
    say "$name: FAILED (TLC exit $rc)"
    grep -E 'Invariant .* is violated|Deadlock|Error:' "$log" | head -5 >&2
    if [ "$VERBOSE" = 1 ]; then sed -n '/The behavior up to this point is:/,/^$/p' "$log" >&2
    else say "  re-run with --verbose for the counterexample trace" >&2; fi
  fi
  if [ "$VERBOSE" = 1 ]; then cat "$log"; fi
  rm -f "$log"
  return "$rc"
}

# --- Self-test: a check that cannot fail is not a check ----------------------
# Drops one guard from the guarded transition and requires TLC to notice. If
# the mutant PASSES, the model has stopped constraining the thing it claims to,
# and every green run above is meaningless.
selftest() {
  local dir rc guard
  dir=$(mktemp -d "$TMPBASE/tlc-selftest.XXXXXX") || return 2
  cp "$HERE/StoryLifecycle.tla" "$HERE/StoryLifecycle.cfg" "$dir/" || { rm -rf "$dir"; return 2; }

  guard='^    /\\ s \\in receipt$'
  if [ "$(grep -c -E "$guard" "$dir/StoryLifecycle.tla")" != "1" ]; then
    say "selftest: could not find exactly one receipt guard in the transition" >&2
    say "          (the model was edited; update selftest in run-tlc.sh)" >&2
    rm -rf "$dir"
    return 1
  fi
  # grep -v, not sed: the guard is a TLA+ conjunction, so it contains the `/`
  # that sed would read as its own delimiter.
  if ! grep -v -E "$guard" "$dir/StoryLifecycle.tla" > "$dir/mutant.tla"; then
    say "selftest: could not write the mutant" >&2
    rm -rf "$dir"
    return 1
  fi
  mv "$dir/mutant.tla" "$dir/StoryLifecycle.tla" || {
    say "selftest: could not replace the spec with the mutant" >&2
    rm -rf "$dir"
    return 1
  }

  java -cp "$JAR" tlc2.TLC -metadir "$CACHE/tlc-selftest" \
    -config "$dir/StoryLifecycle.cfg" -workers 1 \
    "$dir/StoryLifecycle.tla" > "$dir/log" 2>&1
  rc=$?

  if [ "$rc" -eq 0 ]; then
    say "selftest: FAILED -- the mutated model still passes, so the checks are vacuous" >&2
    rm -rf "$dir"
    return 1
  fi
  if grep -q 'Invariant NoDoneWithoutGate is violated' "$dir/log"; then
    say "selftest: OK  removing one guard is caught by NoDoneWithoutGate"
    rm -rf "$dir"
    return 0
  fi
  say "selftest: FAILED -- the mutant was rejected, but not by NoDoneWithoutGate" >&2
  grep -E 'Error|violated' "$dir/log" | head -3 >&2
  rm -rf "$dir"
  return 1
}

status=0
if [ "$SELFTEST" = 1 ]; then
  selftest || status=1
fi

run_spec StoryLifecycle || status=1
run_spec ConfigResolution || status=1

if [ "$status" -eq 0 ]; then
  say "run-tlc: all specs hold"
else
  say "run-tlc: FAILED" >&2
fi
exit "$status"
