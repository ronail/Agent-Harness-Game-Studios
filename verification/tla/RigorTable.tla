------------------------------ MODULE RigorTable -------------------------------
(* GENERATED FILE -- do not edit.
 *
 * Produced by generate-rigor-table.sh from the two tables in
 * .claude/hooks/yaml-helper.sh that resolve_setting() actually reads.
 * Regenerate after editing either table; run-tlc.sh --check fails while
 * this module is out of date.
 *)

RigorLevels == {
  "full",
  "minimal",
  "standard"
}

(* The knobs modes.rigor supplies a value for. *)
FrontedKnobs == {
  "docs.density",
  "modes.review_mode",
  "modes.story_granularity",
  "modes.workflow",
  "qa.level",
  "team.size"
}

(* <<level, knob, value>> for every pair the expansion table supplies. *)
Expansion == {
  <<"full", "docs.density", "thorough">>,
  <<"full", "modes.review_mode", "full">>,
  <<"full", "modes.story_granularity", "fine">>,
  <<"full", "modes.workflow", "full">>,
  <<"full", "qa.level", "full">>,
  <<"full", "team.size", "studio">>,
  <<"minimal", "docs.density", "terse">>,
  <<"minimal", "modes.review_mode", "solo">>,
  <<"minimal", "modes.story_granularity", "coarse">>,
  <<"minimal", "modes.workflow", "minimal">>,
  <<"minimal", "qa.level", "minimal">>,
  <<"minimal", "team.size", "individual">>,
  <<"standard", "docs.density", "balanced">>,
  <<"standard", "modes.review_mode", "lean">>,
  <<"standard", "modes.story_granularity", "balanced">>,
  <<"standard", "modes.workflow", "standard">>,
  <<"standard", "qa.level", "standard">>,
  <<"standard", "team.size", "individual">>
}

(* <<key, value>> for every documented terminal default. *)
Defaults == {
  <<"modes.automation", "collaborative">>,
  <<"modes.rigor", "minimal">>,
  <<"performance.enforce", "warn">>
}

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
