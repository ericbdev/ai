---
name: tla-runbook
description: Checks a design for order-of-events bugs with TLA+ before it is built. Use when a change adds a queue, a lease, a lock, a retry, a second writer, a shared budget or a paid or irreversible call, or when the user mentions TLA+, TLC or Quint.
---

# Find the crash before you build it

A TLA+ runbook. Write down what must always be true, then let a checker look for the order of events that breaks it.

## When to use it

Write a model when the order of events can change the outcome.

| The change | Model it? | Why |
| --- | --- | --- |
| Adds a queue, a lease, a lock or a retry | Yes | Messages repeat, and timeouts fire while the work is still going |
| Adds a second writer to a stored record | Yes | Two correct writers can undo each other |
| Calls something that charges money or can't be undone | Yes | A crash between the call and the record of it hides the call |
| Spends from a limit that others share | Yes | Each caller sees room, and together they pass the limit |
| Adds a state to something with a lifecycle | Yes, if more than one process moves it | A new state meets every old step |
| Changes a calculation, a score or a parser | No | Unit and property tests check the real code |
| Changes a screen, wording or a query | No | Order of events is not the risk |

If you can't name two steps that might happen in either order, say so and skip the model.

## Principles

Each one is a claim about the system that a model can test.

1. **A crash can fall between any two writes.** If two writes must both happen, something else has to notice when only the first did.
2. **A timeout is a guess.** It says a worker has been quiet, not that it has stopped. Assume the old worker wakes up later.
3. **Every message can arrive twice.** Make the second delivery harmless. The same goes for a write: if its answer is lost, the caller sends it again.
4. **Ownership is checked at the write.** The save itself must fail if the work is no longer yours.
5. **Intent is stored before an action you can't take back.** After a crash, the record is all you have.
6. **Unknown is a state.** When you can't tell whether a paid call went out, say so, count it as spent, and don't send it again.
7. **Every hold ends.** A lock, a lease or reserved money needs a way out that doesn't depend on whoever took it.
8. **Waiting ends too.** Queued work eventually finishes or fails.

## Procedure

Work through this before writing the feature. Steps 1 to 4 need no TLA+ and are worth doing even if you stop there.

1. **Name the shared things.** List each stored record, queue and outside service, and every process that touches it. Keep the [rule sheet](#rule-sheet) in the feature's spec, and fill it in as you go.
2. **Write the rules in plain English:** what must never happen, and what must eventually happen. Ask someone who knows the product to confirm them, because a wrong rule passes quietly. If nobody can, list each one as assumed and say so in your report.
3. **List the steps.** One step is one write or one outside call. If a process can die between two actions, they are two steps. Writes in one database transaction are one step.
4. **Add the failures as steps:** a crash, a duplicate message, a timeout that fires while the worker is still running, two runs of a scheduled job at once, a write that lands but whose answer is lost, and an outside call with no answer.
5. **Write the smallest model.** Start from the closest pattern: [a queued job](references/queued-job.md), [a paid call](references/paid-call.md) or [a shared budget](references/shared-budget.md). Copy `JobQueue.tla`, `PaidCall.tla` or `SharedBudget.tla`; `PaidCallBroken.tla` is wrong on purpose, and is there only to show that rules can fail. If none is close, write your own and borrow their switches: a TRUE/FALSE constant per fix, so one file checks the design before and after. Use two of whatever competes and one of what they compete for, then add one more of each to the passing design. Leave out data that no rule mentions. To use something other than TLA+, or to check TypeScript or Python code directly, read [choosing a tool](references/choosing-a-tool.md).
6. **Prove the model can fail.** Add a rule you know is false, such as "no job is ever done". If TLC doesn't break it, the model never gets that far. Add one for each risky order too, such as "two workers never hold the job at once": a model that can't reach a race passes without testing it.
7. **Check the design you were going to build.** Where the plan leaves something open, model the reading its author most likely meant, give the other its own case, and report the question. Run it with the [checker](references/checker.md), and retell the failing sequence as a story. Decide whether the design is wrong or the model is.
8. **Fix the design and check again.** Then break the fix on purpose, and confirm the right rule fails, by name. A model TLC can't parse or evaluate has shown nothing: repair it and run it again. TLC stops at the first rule that breaks, so give a rule hidden behind another its own settings file.
9. **Record what you learned.** Put the rules, the failing sequence and the limits you checked in the decision record, and turn each failing sequence into a test of the real code.

The design is ready to build when every rule passes, each rule has been seen to fail at least once (a type check such as `TypeOK` is exempt), and someone else can explain each rule from its English version. Report the sizes you checked with the result: passing with two workers is strong evidence, not proof, for twenty.

## Rule sheet

```markdown
### Order-of-events rules

**Shared things:** records, queues and outside services, and who touches each

**Must never happen**
- Example: two results are saved for one job

**Must eventually happen**
- Example: every queued job is done or failed

**Steps:** one line per write or outside call

**Failures included**
- [ ] Crash between any two steps
- [ ] Message delivered twice
- [ ] Timeout while the worker is still running
- [ ] Two runs of a scheduled job at once
- [ ] Write lands, but its answer is lost
- [ ] Outside call with no answer

**Assumptions:** what must keep running for "eventually" to hold

**Not confirmed:** rules and product decisions nobody has agreed to yet

**Checked with:** number of workers, jobs and attempts, and the TLC version

**Found:** each failing sequence, the fix, and the test that covers it
```
