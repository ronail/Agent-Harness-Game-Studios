#!/usr/bin/env bash
#
# generate-rigor-table.sh -- emit verification/tla/RigorTable.tla from the
# tables that actually drive config resolution.
#
# WHY THIS EXISTS
#   A spec that restates a table by hand goes stale the first time someone
#   edits the real one, and nothing notices: the spec keeps passing, so it
#   starts asserting things about a table the framework no longer uses. That is
#   worse than no spec, because it looks rigourous.
#
#   So the TLA+ side does not own these values. It is generated from
#   .claude/hooks/yaml-helper.sh -- the two variables that resolve_setting()
#   actually reads:
#
#     _yaml_helper_defaults          "<key>::<value>" per line
#     _yaml_helper_rigor_expansion   "<level>::<key>=<value>,..." per level
#
#   `--check` regenerates into a temp file and diffs it against the committed
#   RigorTable.tla. run-tlc.sh --check runs that first, so a stale model is a
#   failure rather than a silent divergence.
#
# Usage:
#   bash verification/tla/generate-rigor-table.sh           write RigorTable.tla
#   bash verification/tla/generate-rigor-table.sh --check    diff only, exit 1 on drift
#   bash verification/tla/generate-rigor-table.sh --stdout   print, write nothing
#
# Exit codes: 0 ok; 1 drift (--check) or a missing source table; 2 usage error.

set -u

HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
ROOT=$(cd "$HERE/../.." && pwd) || exit 2
SOURCE="$ROOT/.claude/hooks/yaml-helper.sh"
OUT="$HERE/RigorTable.tla"

MODE="write"
case "${1:-}" in
  "")        ;;
  --check)   MODE=check ;;
  --stdout)  MODE=stdout ;;
  -h|--help) sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *)         echo "generate-rigor-table: unknown argument: $1 (try --help)" >&2; exit 2 ;;
esac

[ -f "$SOURCE" ] || { echo "generate-rigor-table: no $SOURCE" >&2; exit 1; }

# extract_block NAME -- the continuation lines of NAME="...". The opening line
# ends in a backslash and the closing one carries the final quote; both are
# stripped. Blank lines and the bare continuation backslash are skipped.
extract_block() {
  awk -v name="$1" '
    index($0, name "=\"") == 1 {
      rest = substr($0, length(name) + 3)
      sub(/"$/, "", rest)
      if (rest != "" && rest != "\\") print rest
      inb = 1
      next
    }
    inb {
      line = $0
      sub(/"$/, "", line)
      if (line != $0) inb = 0
      if (line != "" && line != "\\") print line
    }
  ' "$SOURCE"
}

DEFAULTS=$(extract_block _yaml_helper_defaults)
EXPANSION=$(extract_block _yaml_helper_rigor_expansion)

if [ -z "$DEFAULTS" ] || [ -z "$EXPANSION" ]; then
  echo "generate-rigor-table: could not read the defaults/expansion tables from $SOURCE" >&2
  exit 1
fi

# Render. Every list is sorted so the output is byte-stable across awk versions
# and the --check diff means something.
render() {
  printf '%s\n' '------------------------------ MODULE RigorTable -------------------------------'
  printf '%s\n' '(* GENERATED FILE -- do not edit.'
  printf '%s\n' ' *'
  printf '%s\n' ' * Produced by generate-rigor-table.sh from the two tables in'
  printf '%s\n' ' * .claude/hooks/yaml-helper.sh that resolve_setting() actually reads.'
  printf '%s\n' ' * Regenerate after editing either table; run-tlc.sh --check fails while'
  printf '%s\n' ' * this module is out of date.'
  printf '%s\n' ' *)'
  printf '\n'

  printf '%s\n' 'RigorLevels == {'
  printf '%s\n' "$EXPANSION" | sed 's/::.*//' | sed '/^$/d' | sort -u \
    | sed 's/.*/"&",/' | sed '$ s/,$//' | sed 's/^/  /'
  printf '%s\n' '}'
  printf '\n'

  printf '%s\n' '(* The knobs modes.rigor supplies a value for. *)'
  printf '%s\n' 'FrontedKnobs == {'
  printf '%s\n' "$EXPANSION" | sed 's/^[^:]*:://' | tr ',' '\n' \
    | sed 's/=.*//' | sed '/^$/d' | sort -u \
    | sed 's/.*/"&",/' | sed '$ s/,$//' | sed 's/^/  /'
  printf '%s\n' '}'
  printf '\n'

  printf '%s\n' '(* <<level, knob, value>> for every pair the expansion table supplies. *)'
  printf '%s\n' 'Expansion == {'
  printf '%s\n' "$EXPANSION" | awk -F'::' 'NF==2 {
      level = $1
      n = split($2, pairs, ",")
      for (i = 1; i <= n; i++) {
        split(pairs[i], kv, "=")
        if (kv[1] != "") printf "<<\"%s\", \"%s\", \"%s\">>,\n", level, kv[1], kv[2]
      }
    }' | sort | sed '$ s/,$//' | sed 's/^/  /'
  printf '%s\n' '}'
  printf '\n'

  printf '%s\n' '(* <<key, value>> for every documented terminal default. *)'
  printf '%s\n' 'Defaults == {'
  printf '%s\n' "$DEFAULTS" | awk -F'::' 'NF==2 && $1 != "" {
      printf "<<\"%s\", \"%s\">>,\n", $1, $2
    }' | sort | sed '$ s/,$//' | sed 's/^/  /'
  printf '%s\n' '}'
  printf '\n'

  cat <<'TLA'
(* The value the expansion table supplies for KNOB at LEVEL, or "unset" when
   that level does not front the knob. "unset" is a TLA+ string on purpose: an
   empty string is the shell's representation of absence, and confuses a
   missing entry with a knob whose legal value is empty. *)
ExpansionValue(level, knob) ==
  LET hits == { p \in Expansion : p[1] = level /\ p[2] = knob }
  IN IF hits = {} THEN "unset" ELSE (CHOOSE p \in hits : TRUE)[3]

(* The documented terminal default for KNOB, or "unset" when it has none. *)
TerminalDefaultValue(knob) ==
  LET hits == { p \in Defaults : p[1] = knob }
  IN IF hits = {} THEN "unset" ELSE (CHOOSE p \in hits : TRUE)[2]

================================================================================
TLA
}

TMPBASE=${TMPDIR:-/tmp}
TMPBASE=${TMPBASE%/}
TMP=$(mktemp "$TMPBASE/rigortable.XXXXXX") || exit 1
trap 'rm -f "$TMP"' EXIT

render > "$TMP"

case "$MODE" in
  stdout)
    cat "$TMP"
    ;;
  write)
    if cmp -s "$TMP" "$OUT"; then
      echo "RigorTable.tla: unchanged"
    else
      cp "$TMP" "$OUT"
      echo "RigorTable.tla: written"
    fi
    ;;
  check)
    if [ ! -f "$OUT" ]; then
      echo "RigorTable.tla is missing; run generate-rigor-table.sh" >&2
      exit 1
    fi
    if cmp -s "$TMP" "$OUT"; then
      echo "RigorTable.tla: up to date"
    else
      echo "RigorTable.tla: STALE against .claude/hooks/yaml-helper.sh" >&2
      diff -u "$OUT" "$TMP" >&2
      exit 1
    fi
    ;;
esac
