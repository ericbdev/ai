---- MODULE PaidCall ----
EXTENDS Naturals
CONSTANT SavesFirst   \* TRUE: the intent is stored before the order is sent
VARIABLES record, sent, step, held, charged
vars == <<record, sent, step, held, charged>>
Price == 1

Init == record = "none" /\ sent = 0 /\ step = "start" /\ held = Price /\ charged = 0

SaveIntent == /\ SavesFirst /\ step = "start" /\ record = "none"
              /\ record' = "ordering" /\ step' = "send"
              /\ UNCHANGED <<sent, held, charged>>
Send       == /\ \/ step = "send"
                 \/ ~SavesFirst /\ step = "start" /\ record = "none"
              /\ sent' = sent + 1 /\ step' = "note"
              /\ UNCHANGED <<record, held, charged>>
Note       == /\ step = "note" /\ step' = "end"
              /\ IF record \in {"none", "ordering"}
                 THEN record' = "ordered" /\ held' = 0 /\ charged' = Price
                 ELSE UNCHANGED <<record, held, charged>>
              /\ UNCHANGED sent
\* The process dies and starts again: it forgets its step, not the record.
Dies       == /\ step \in {"send", "note"} /\ step' = "start"
              /\ UNCHANGED <<record, sent, held, charged>>
\* An old intent is never sent again. It may have been, so charge it in full.
GiveUp     == /\ record = "ordering"
              /\ record' = "unsure" /\ held' = 0 /\ charged' = Price
              /\ UNCHANGED <<sent, step>>

Next == SaveIntent \/ Send \/ Note \/ Dies \/ GiveUp
Spec == Init /\ [][Next]_vars /\ WF_vars(SaveIntent) /\ WF_vars(Send)
             /\ WF_vars(Note) /\ WF_vars(GiveUp)

SentOnce    == sent <= 1
SpendIsSeen == held + charged >= sent * Price
HoldEnds    == <>(held = 0)
====
