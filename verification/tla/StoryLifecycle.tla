------------------------- MODULE StoryLifecycle -------------------------
(***************************************************************************)
(* A TLA+ model of the story lifecycle the studio skills describe in prose. *)
(*                                                                          *)
(* The skills that drive a story (/story-readiness, /dev-story,             *)
(* /story-done) state their guards as English: "verify each acceptance      *)
(* criterion", "checks for design or ADR deviations", "evidence retained".  *)
(* Nothing executes those sentences. This model writes the same lifecycle   *)
(* down as a state machine so the guards can be checked exhaustively        *)
(* instead of read hopefully.                                               *)
(*                                                                          *)
(* STATES: Draft -> Ready -> InProgress -> InReview -> Done, with Rework    *)
(* (InReview -> InProgress) and Blocked/Unblocked from any non-Done state.  *)
(*                                                                          *)
(* WHAT IS CHECKED                                                          *)
(*   TypeOK              every variable stays in its declared domain.       *)
(*   NoDoneWithoutGate   Done implies every AC verified, an evidence        *)
(*                       bundle attached, and a review receipt recorded.    *)
(*   NoDoneWhileBlocked  a blocked story is never Done.                     *)
(*                                                                          *)
(* WHAT IS NOT CHECKED                                                      *)
(*   Whether a language model actually performs the verification. This      *)
(*   models the harness's guards, not the driver. A passing model is not    *)
(*   evidence that an agent obeys a skill.                                  *)
(*                                                                          *)
(* SCOPE                                                                    *)
(*   AcsPerStory is a constant, so every story shares one AC count. The     *)
(*   guards do not depend on the count, only on "all of them are done".     *)
(***************************************************************************)

EXTENDS Naturals, FiniteSets, TLC

CONSTANTS Stories,      \* e.g. {"story-a", "story-b"}
          AcsPerStory   \* e.g. 2

(* State names are the ones the skills use in prose. The on-disk values in
   production/sprint-status.yaml and the story files are:
     Draft      <-> backlog
     Ready      <-> ready-for-dev
     InProgress <-> in-progress
     InReview   <-> IN_REVIEW / "In Review"
     Done       <-> done
     Blocked    <-> blocked
   "In Review" is a real label (story-done, next-step and team-qa all rank it),
   it just has no single spelling in the files. *)
States == {"Draft", "Ready", "InProgress", "InReview", "Done", "Blocked"}

VARIABLES status,       \* the lifecycle state of each story
          acs,          \* how many of its acceptance criteria are verified
          evidence,     \* stories with an evidence bundle attached
          receipt,      \* stories with a passing review receipt
          readiness,    \* stories whose readiness checklist passed
          blocked,      \* stories currently blocked
          resume        \* the state a blocked story returns to

vars == <<status, acs, evidence, receipt, readiness, blocked, resume>>

-----------------------------------------------------------------------------
(* Initial state: every story is an unread Draft with nothing attached.     *)
-----------------------------------------------------------------------------
Init ==
  /\ status     = [s \in Stories |-> "Draft"]
  /\ acs        = [s \in Stories |-> 0]
  /\ evidence   = {}
  /\ receipt    = {}
  /\ readiness  = {}
  /\ blocked    = [s \in Stories |-> FALSE]
  /\ resume     = [s \in Stories |-> "Draft"]

-----------------------------------------------------------------------------
(* Readiness: /story-readiness clears a story to be picked up.              *)
-----------------------------------------------------------------------------
PassReadinessCheck(s) ==
  /\ s \in Stories
  /\ s \notin readiness
  /\ readiness' = readiness \cup {s}
  /\ UNCHANGED <<status, acs, evidence, receipt, blocked, resume>>

DraftToReady ==
  \E s \in Stories :
    /\ status[s] = "Draft"
    /\ s \in readiness
    /\ status' = [status EXCEPT ![s] = "Ready"]
    /\ UNCHANGED <<acs, evidence, receipt, readiness, blocked, resume>>

-----------------------------------------------------------------------------
(* Implementation: /dev-story moves Ready -> InProgress and ticks ACs.      *)
-----------------------------------------------------------------------------
ReadyToInProgress ==
  \E s \in Stories :
    /\ status[s] = "Ready"
    /\ status' = [status EXCEPT ![s] = "InProgress"]
    /\ UNCHANGED <<acs, evidence, receipt, readiness, blocked, resume>>

VerifyAC(s, i) ==
  /\ s \in Stories
  /\ i \in 1..AcsPerStory
  /\ status[s] = "InProgress"
  /\ acs[s] = i - 1
  /\ acs' = [acs EXCEPT ![s] = i]
  /\ UNCHANGED <<status, evidence, receipt, readiness, blocked, resume>>

InProgressToInReview ==
  \E s \in Stories :
    /\ status[s] = "InProgress"
    /\ acs[s] = AcsPerStory
    /\ status' = [status EXCEPT ![s] = "InReview"]
    /\ UNCHANGED <<acs, evidence, receipt, readiness, blocked, resume>>

AttachEvidence(s) ==
  /\ s \in Stories
  /\ s \notin evidence
  /\ evidence' = evidence \cup {s}
  /\ UNCHANGED <<status, acs, receipt, readiness, blocked, resume>>

RecordReceipt(s) ==
  /\ s \in Stories
  /\ status[s] = "InReview"
  /\ s \notin receipt
  /\ receipt' = receipt \cup {s}
  /\ UNCHANGED <<status, acs, evidence, readiness, blocked, resume>>

-----------------------------------------------------------------------------
(* The guarded transition. Everything /story-done claims to check before it  *)
(* writes `status: done` is a conjunct here. Delete one and TLC returns a    *)
(* trace of a story closing without it -- see run-tlc.sh --selftest.         *)
-----------------------------------------------------------------------------
InReviewToDone ==
  \E s \in Stories :
    /\ status[s] = "InReview"
    /\ acs[s] = AcsPerStory
    /\ s \in evidence
    /\ s \in receipt
    /\ status' = [status EXCEPT ![s] = "Done"]
    /\ UNCHANGED <<acs, evidence, receipt, readiness, blocked, resume>>

-----------------------------------------------------------------------------
(* Rework: a failed review sends the story back and clears its receipt.     *)
-----------------------------------------------------------------------------
Rework ==
  \E s \in Stories :
    /\ status[s] = "InReview"
    /\ status' = [status EXCEPT ![s] = "InProgress"]
    /\ acs' = [acs EXCEPT ![s] = 0]
    /\ receipt' = receipt \ {s}
    /\ UNCHANGED <<evidence, readiness, blocked, resume>>

-----------------------------------------------------------------------------
(* Blocking. A Done story is terminal, so it cannot be blocked.             *)
-----------------------------------------------------------------------------
Blockable == {"Draft", "Ready", "InProgress", "InReview"}

Block ==
  \E s \in Stories :
    /\ status[s] \in Blockable
    /\ resume' = [resume EXCEPT ![s] = status[s]]
    /\ blocked' = [blocked EXCEPT ![s] = TRUE]
    /\ status' = [status EXCEPT ![s] = "Blocked"]
    /\ UNCHANGED <<acs, evidence, receipt, readiness>>

Unblock ==
  \E s \in Stories :
    /\ status[s] = "Blocked"
    /\ status' = [status EXCEPT ![s] = resume[s]]
    /\ blocked' = [blocked EXCEPT ![s] = FALSE]
    /\ UNCHANGED <<acs, evidence, receipt, readiness, resume>>

Next ==
  \/ \E s \in Stories : PassReadinessCheck(s)
  \/ DraftToReady
  \/ ReadyToInProgress
  \/ \E s \in Stories : \E i \in 1..AcsPerStory : VerifyAC(s, i)
  \/ InProgressToInReview
  \/ \E s \in Stories : AttachEvidence(s)
  \/ \E s \in Stories : RecordReceipt(s)
  \/ InReviewToDone
  \/ Rework
  \/ Block
  \/ Unblock
  \/ UNCHANGED vars        \* every story Done: nothing to do but stutter

Spec == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
(* The invariants.                                                          *)
-----------------------------------------------------------------------------
TypeOK ==
  /\ \A s \in Stories : status[s] \in States
  /\ \A s \in Stories : acs[s] \in 0..AcsPerStory
  /\ \A s \in Stories : resume[s] \in States
  /\ evidence  \subseteq Stories
  /\ receipt   \subseteq Stories
  /\ readiness \subseteq Stories
  /\ \A s \in Stories : blocked[s] \in BOOLEAN

NoDoneWithoutGate ==
  \A s \in Stories :
    status[s] = "Done" =>
      /\ acs[s] = AcsPerStory
      /\ s \in evidence
      /\ s \in receipt

NoDoneWhileBlocked ==
  \A s \in Stories : status[s] = "Done" => blocked[s] = FALSE

======================================================================
