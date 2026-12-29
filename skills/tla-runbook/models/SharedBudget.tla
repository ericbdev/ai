---- MODULE SharedBudget ----
EXTENDS Integers, FiniteSets
CONSTANTS Callers, Cap,
          HoldsFirst,  \* TRUE: the most a call can cost is held before the call
          Named,       \* TRUE: each hold has its own record, so a write sent again changes nothing
          SameDay,     \* TRUE: a hold is settled on the day it was taken
          Sweeps       \* TRUE: a hold left open too long is charged in full
VARIABLES day, total, charged, spent, step, open, took, lost
vars == <<day, total, charged, spent, step, open, took, lost>>
Days  == 1..2
Price == 1   \* the most a call can cost; a call that fails or is cached costs 0

\* total is the counter the cap reads: holds plus charges. spent is the truth.
\* open and took are a caller's hold: whether it still counts, and its day.
Init == /\ day = 1 /\ lost = 0
        /\ total = [d \in Days |-> 0] /\ charged = total /\ spent = total
        /\ step = [c \in Callers |-> "start"]
        /\ open = [c \in Callers |-> FALSE] /\ took = [c \in Callers |-> 0]

\* An answer that gets lost leaves the caller where it was, so it sends the write again.
Answered(c, next, isLost) ==
  IF isLost THEN lost = 0 /\ lost' = 1 /\ UNCHANGED step
            ELSE step' = [step EXCEPT ![c] = next] /\ UNCHANGED lost

Hold(c, isLost) ==
  /\ step[c] = "start"
  /\ CASE Named /\ open[c] ->            \* sent again: the hold is already there
            Answered(c, "held", isLost) /\ UNCHANGED <<total, open, took>>
       [] ~(Named /\ open[c]) /\ total[day] + Price <= Cap ->
            /\ Answered(c, "held", isLost)
            /\ total' = [total EXCEPT ![day] = @ + (IF HoldsFirst THEN Price ELSE 0)]
            /\ open' = [open EXCEPT ![c] = HoldsFirst] /\ took' = [took EXCEPT ![c] = day]
       [] OTHER ->
            Answered(c, "refused", isLost) /\ UNCHANGED <<total, open, took>>
  /\ UNCHANGED <<day, charged, spent>>

\* The cost is known only once the call is made.
Call(c, cost) ==
  /\ step[c] = "held" /\ step' = [step EXCEPT ![c] = IF cost = 0 THEN "free" ELSE "paid"]
  /\ spent' = [spent EXCEPT ![took[c]] = @ + cost]
  /\ UNCHANGED <<day, total, charged, open, took, lost>>

Settle(c, isLost) ==
  LET cost == IF step[c] = "paid" THEN Price ELSE 0
      on   == IF SameDay THEN took[c] ELSE day
      held == IF HoldsFirst THEN Price ELSE 0
  IN /\ step[c] \in {"free", "paid"} /\ Answered(c, "done", isLost)
     /\ IF Named /\ HoldsFirst /\ ~open[c]   \* settled or swept already
        THEN UNCHANGED <<total, charged, open>>
        ELSE /\ total' = [total EXCEPT ![on] = @ + cost - held]
             /\ charged' = [charged EXCEPT ![on] = @ + cost]
             /\ open' = [open EXCEPT ![c] = FALSE]
     /\ UNCHANGED <<day, spent, took>>

Dies(c) == /\ step[c] \in {"start", "held", "free", "paid"}
           /\ step' = [step EXCEPT ![c] = "dead"]
           /\ UNCHANGED <<day, total, charged, spent, open, took, lost>>
\* The sweep only knows the hold is old. Its caller may be alive, so it can fire at any time.
Sweep(c) == /\ Sweeps /\ open[c] /\ open' = [open EXCEPT ![c] = FALSE]
            /\ charged' = [charged EXCEPT ![took[c]] = @ + Price]
            /\ UNCHANGED <<day, total, spent, step, took, lost>>
Midnight == /\ day = 1 /\ day' = 2
            /\ UNCHANGED <<total, charged, spent, step, open, took, lost>>

Next == \/ Midnight
        \/ \E c \in Callers :
             \/ Dies(c) \/ Sweep(c)
             \/ \E isLost \in BOOLEAN : Hold(c, isLost) \/ Settle(c, isLost)
             \/ \E cost \in 0..Price : Call(c, cost)
Spec == /\ Init /\ [][Next]_vars
        /\ \A c \in Callers : /\ WF_vars(Hold(c, FALSE)) /\ WF_vars(Settle(c, FALSE))
                              /\ WF_vars(\E cost \in 0..Price : Call(c, cost))
                              /\ WF_vars(Sweep(c))

WithinCap   == \A d \in Days : spent[d] <= Cap
SpendIsSeen == \A d \in Days : total[d] >= spent[d]
\* Nothing is held beyond the holds that are open.
HeldOnce    == \A d \in Days :
                 total[d] <= charged[d] + Price * Cardinality({c \in Callers : open[c] /\ took[c] = d})
HoldsEnd    == <>[](total = charged)

\* False on purpose: the model must be able to reach each of these.
NeverFull   == \A d \in Days : spent[d] < Cap
NeverShared == Cardinality({c \in Callers : open[c]}) < 2
====
