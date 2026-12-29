---- MODULE JobQueue ----
EXTENDS Naturals
CONSTANTS Workers, MaxAttempts,
          Sweeps,   \* TRUE: a sweep re-enqueues a queued job
          Fenced    \* TRUE: a save checks the job is still yours
VARIABLES api, status, attempts, msg, held, results
vars == <<api, status, attempts, msg, held, results>>

Init == /\ api = "new"  /\ status = "none" /\ attempts = 0
        /\ msg = FALSE  /\ results = 0
        /\ held = [w \in Workers |-> 0]    \* 0: holds nothing

\* The API saves the job, then enqueues it. It can die in between.
Save     == /\ api = "new"   /\ api' = "saved" /\ status' = "queued"
            /\ UNCHANGED <<attempts, msg, held, results>>
Enqueue  == /\ api = "saved" /\ api' = "done"  /\ msg' = TRUE
            /\ UNCHANGED <<status, attempts, held, results>>
ApiDies  == /\ api = "saved" /\ api' = "dead"
            /\ UNCHANGED <<status, attempts, msg, held, results>>
Sweep    == /\ Sweeps /\ status = "queued" /\ ~msg /\ msg' = TRUE
            /\ UNCHANGED <<api, status, attempts, held, results>>

\* A running job may be claimed too: its timeout can fire at any moment.
Claim(w) == /\ msg /\ held[w] = 0 /\ attempts < MaxAttempts
            /\ status \in {"queued", "running"}
            /\ status' = "running" /\ attempts' = attempts + 1
            /\ held' = [held EXCEPT ![w] = attempts + 1]
            /\ UNCHANGED <<api, msg, results>>
Mine(w)  == status = "running" /\ held[w] = attempts
Finish(w) == /\ held[w] # 0
             /\ held' = [held EXCEPT ![w] = 0]
             /\ IF Mine(w) \/ ~Fenced
                THEN status' = "done" /\ msg' = FALSE /\ results' = results + 1
                ELSE UNCHANGED <<status, msg, results>>
             /\ UNCHANGED <<api, attempts>>
Dies(w)  == /\ held[w] # 0 /\ held' = [held EXCEPT ![w] = 0]
            /\ UNCHANGED <<api, status, attempts, msg, results>>
GiveUp   == /\ msg /\ status = "running" /\ attempts = MaxAttempts
            /\ status' = "failed" /\ msg' = FALSE
            /\ UNCHANGED <<api, attempts, held, results>>

Next == \/ Save \/ Enqueue \/ ApiDies \/ Sweep \/ GiveUp
        \/ \E w \in Workers : Claim(w) \/ Finish(w) \/ Dies(w)

\* Useful steps happen eventually. Nothing promises a crash.
Fairness == /\ WF_vars(Enqueue) /\ WF_vars(Sweep) /\ WF_vars(GiveUp)
            /\ \A w \in Workers : WF_vars(Claim(w)) /\ WF_vars(Finish(w))
Spec == Init /\ [][Next]_vars /\ Fairness

TypeOK == /\ api \in {"new", "saved", "done", "dead"}
          /\ status \in {"none", "queued", "running", "done", "failed"}
          /\ attempts \in 0..MaxAttempts /\ msg \in BOOLEAN
          /\ held \in [Workers -> 0..MaxAttempts] /\ results \in Nat
OneResult    == results <= 1
QueuedIsSettled == (status = "queued") ~> (status \in {"done", "failed"})
\* Written to fail: proves the model can reach a finished job.
NeverDone    == status # "done"
====
