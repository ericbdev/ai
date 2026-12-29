---- MODULE PaidCallBroken ----
\* PaidCall with one part broken at a time, to show that its other rules can fail.
EXTENDS PaidCall

GiveUpUncharged == /\ record = "ordering"
                   /\ record' = "unsure" /\ held' = 0 /\ charged' = 0
                   /\ UNCHANGED <<sent, step>>

SpecNeverGivesUp == Init /\ [][Next]_vars /\ WF_vars(SaveIntent) /\ WF_vars(Send)
                         /\ WF_vars(Note)
====
