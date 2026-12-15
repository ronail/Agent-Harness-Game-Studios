----------------------- MODULE ConfigResolution -------------------------
(***************************************************************************)
(* A TLA+ model of resolve_setting() in .claude/hooks/yaml-helper.sh.       *)
(*                                                                          *)
(* THE PROSE IT REPLACES                                                    *)
(*   yaml-helper.sh:1189 claims "resolve_config computes the same answer     *)
(*   once, deterministically -- and testably, which prose never was", and    *)
(*   :1204 warns that a terminal default on a rigor-fronted knob "would      *)
(*   shadow the expansion and make `rigor` a no-op". Both are asserted in    *)
(*   comments and tested by nothing. This module makes them propositions     *)
(*   TLC can check over every configuration, not just the ones someone       *)
(*   thought to try.                                                         *)
(*                                                                          *)
(* THE CHAIN (resolve_setting, yaml-helper.sh:1374-1417)                    *)
(*                                                                          *)
(*   project.local.yaml  -- only for knobs on the local read whitelist      *)
(*   project.yaml                                                           *)
(*   legacy mirror       -- production/review-mode.txt, stage.txt           *)
(*   rigor expansion     -- only for the six knobs modes.rigor fronts       *)
(*   terminal default    -- get_yaml_default()                              *)
(*                                                                          *)
(*   A value that fails its enum check FALLS THROUGH instead of winning,     *)
(*   at every one of those four call sites. That is what "bogus" models     *)
(*   below, and NoInvalidEscapes is the claim that all four sites honour it. *)
(*                                                                          *)
(* TWO READERS                                                              *)
(*   Resolve() is resolve_setting -- it consults the rigor expansion.        *)
(*   LegacyResolve() is any reader that walks the same explicit sources     *)
(*   and then the default, skipping rigor -- get_yaml_default() called      *)
(*   directly is one. ReadersAgreeWhenExplicit is the back-compat claim:    *)
(*   adding rigor changed no answer for a project that already set the key. *)
(*                                                                          *)
(* SCOPE                                                                    *)
(*   Two knobs are modelled, chosen for what they differ in:                *)
(*     modes.review_mode  fronted, locally readable, has a legacy mirror,   *)
(*                        has NO terminal default.                          *)
(*     qa.level           fronted, NOT locally readable, no mirror, no      *)
(*                        default. A project.local.yaml entry for it must   *)
(*                        be ignored -- LocalIgnoredWhenOutOfScope pins it. *)
(*   Domains are cut to two legal values each to keep the state space small; *)
(*   precedence does not depend on how many values a knob has.              *)
(*                                                                          *)
(*   The REAL tables are checked too, as closed predicates over the module  *)
(*   generated from yaml-helper.sh: NoFrontedKnobHasTerminalDefault and     *)
(*   ExpansionCoversFronted read all six fronted knobs, not the two here.   *)
(***************************************************************************)

EXTENDS Naturals, FiniteSets, TLC, RigorTable

Knobs == {"modes.review_mode", "qa.level"}

Domain(k) ==
  CASE k = "modes.review_mode" -> {"solo", "lean", "full"}
    [] k = "qa.level"          -> {"minimal", "standard", "full"}
    [] OTHER                   -> {}

(* Every value a source may hold: absent, a legal value, or one that fails the
   enum check. "unset" is the shell's empty string, spelled as a TLA+ string. *)
Values(k) == {"unset"} \cup Domain(k) \cup {"bogus"}

LocallyReadable(k) == k = "modes.review_mode"

LegacyMirror(k) ==
  CASE k = "modes.review_mode" -> "production/review-mode.txt"
    [] OTHER                   -> "unset"

VARIABLES loc,          \* project.local.yaml
          proj,         \* project.yaml
          leg,          \* the legacy plain-text mirror
          rigor         \* modes.rigor in effect

vars == <<loc, proj, leg, rigor>>

(* Every configuration is an INITIAL state and the machine then stutters. That
   shape matters: resolving a setting is a function of the configuration, not a
   process, so the thing to check is "for all configurations", and enumerating
   them in Init gives TLC one successor per state instead of re-deriving the
   whole configuration graph from every state. *)
Init ==
  \E l1 \in Values("modes.review_mode") :
  \E l2 \in Values("qa.level") :
  \E p1 \in Values("modes.review_mode") :
  \E p2 \in Values("qa.level") :
  \E g1 \in Values("modes.review_mode") :
  \E g2 \in Values("qa.level") :
  \E r  \in RigorLevels \cup {"unset"} :
    /\ loc   = ("modes.review_mode" :> l1 @@ "qa.level" :> l2)
    /\ proj  = ("modes.review_mode" :> p1 @@ "qa.level" :> p2)
    /\ leg   = ("modes.review_mode" :> g1 @@ "qa.level" :> g2)
    /\ rigor = r

Next == UNCHANGED vars

Spec == Init /\ [][Next]_vars

---------------------------------------------------------------------------
(* The resolution ladder. Each rung validates before it wins, which is the  *)
(* validate_enum_value() call guarding resolve_setting's four sources.      *)
---------------------------------------------------------------------------
Accept(k, v) == IF v \in Domain(k) THEN v ELSE "unset"

LocalValue(k) == IF LocallyReadable(k) THEN Accept(k, loc[k]) ELSE "unset"

RigorValue(k) ==
  IF rigor = "unset" THEN "unset"
  ELSE Accept(k, ExpansionValue(rigor, k))

Resolve(k) ==
  IF LocalValue(k) /= "unset" THEN LocalValue(k)
  ELSE IF Accept(k, proj[k]) /= "unset" THEN Accept(k, proj[k])
  ELSE IF LegacyMirror(k) /= "unset" /\ Accept(k, leg[k]) /= "unset" THEN Accept(k, leg[k])
  ELSE IF RigorValue(k) /= "unset" THEN RigorValue(k)
  ELSE Accept(k, TerminalDefaultValue(k))

(* The same ladder with the rigor step removed -- a reader that predates it. *)
LegacyResolve(k) ==
  IF LocalValue(k) /= "unset" THEN LocalValue(k)
  ELSE IF Accept(k, proj[k]) /= "unset" THEN Accept(k, proj[k])
  ELSE IF LegacyMirror(k) /= "unset" /\ Accept(k, leg[k]) /= "unset" THEN Accept(k, leg[k])
  ELSE Accept(k, TerminalDefaultValue(k))

Explicit(k) == LocalValue(k) /= "unset" \/ Accept(k, proj[k]) /= "unset"
                 \/ (LegacyMirror(k) /= "unset" /\ Accept(k, leg[k]) /= "unset")

---------------------------------------------------------------------------
(* Invariants.                                                             *)
---------------------------------------------------------------------------
TypeOK ==
  /\ \A k \in Knobs : loc[k]  \in Values(k)
  /\ \A k \in Knobs : proj[k] \in Values(k)
  /\ \A k \in Knobs : leg[k]  \in Values(k)
  /\ rigor \in RigorLevels \cup {"unset"}

(* A value failing its enum check never reaches a consumer, whichever rung it
   sat on. Four separate call sites implement this by hand. *)
NoInvalidEscapes ==
  \A k \in Knobs : Resolve(k) = "unset" \/ Resolve(k) \in Domain(k)

(* project.local.yaml wins over everything -- the documented reason the local
   read list and the local write whitelist must agree. *)
LocalBeatsRigor ==
  \A k \in Knobs : LocalValue(k) /= "unset" => Resolve(k) = LocalValue(k)

(* A project.local.yaml entry for a knob outside the read scope is dropped, not
   applied. This is the bug validate_local_scope exists to report. *)
LocalIgnoredWhenOutOfScope ==
  \A k \in Knobs : ~LocallyReadable(k) => LocalValue(k) = "unset"

(* "a project.yaml that already sets docs.density resolves exactly as it did
   before rigor existed" -- yaml-helper.sh:1402-1404.
   NOTE: the antecedent is parenthesised on purpose. A line-initial `=>` after
   a conjunction list attaches to the LAST conjunct only, which silently turns
   `A /\ B /\ C => D` into `A /\ B /\ (C => D)` -- always true when C is false,
   and then the invariant fails on configurations it was not asking about. *)
ExplicitBeatsRigor ==
  \A k \in Knobs :
    ( /\ LocalValue(k) = "unset"
      /\ Accept(k, proj[k]) /= "unset" )
    => Resolve(k) = Accept(k, proj[k])

(* The v1.0 migration path: a project still carrying production/review-mode.txt
   keeps its answer after rigor arrives. *)
LegacyBeatsRigor ==
  \A k \in Knobs :
    ( /\ LocalValue(k) = "unset"
      /\ Accept(k, proj[k]) = "unset"
      /\ LegacyMirror(k) /= "unset"
      /\ Accept(k, leg[k]) /= "unset" )
    => Resolve(k) = Accept(k, leg[k])

(* The headline claim: with rigor set, a fronted knob is never left unset --
   i.e. the expansion is not shadowed and rigor is not a no-op. *)
RigorNeverNoOp ==
  rigor /= "unset" => \A k \in Knobs \cap FrontedKnobs : Resolve(k) /= "unset"

(* Back-compat, as one proposition: where an explicit source answers, the rigor
   step changes nothing. *)
ReadersAgreeWhenExplicit ==
  \A k \in Knobs : Explicit(k) => Resolve(k) = LegacyResolve(k)

---------------------------------------------------------------------------
(* Closed predicates over the GENERATED table -- the real six knobs, not the *)
(* two modelled above. These are what go stale when yaml-helper.sh changes. *)
---------------------------------------------------------------------------
(* yaml-helper.sh:1204 -- a terminal default on a fronted knob would shadow the
   expansion. The table must therefore carry none. *)
NoFrontedKnobHasTerminalDefault ==
  \A k \in FrontedKnobs : TerminalDefaultValue(k) = "unset"

(* Every level must supply every fronted knob, or that knob resolves to nothing
   at that level and the skill reading it falls back to its own default. *)
ExpansionCoversFronted ==
  \A l \in RigorLevels : \A k \in FrontedKnobs : ExpansionValue(l, k) /= "unset"

======================================================================
