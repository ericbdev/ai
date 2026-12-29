# Pattern 3: a shared budget

Several callers spend from one daily cap, and a call's cost is known only after it is made. So each caller holds the most the call can cost, makes the call, then settles the hold at the real cost. [SharedBudget.tla](../models/SharedBudget.tla) checks that design with four switches, one per fix. The usual sizes are three callers, a cap of two calls, two days and one lost answer.

| Settings | Switched off | Result | What it shows |
| --- | --- | --- | --- |
| [looks-first](../models/SharedBudget.looks-first.cfg) | HoldsFirst | `WithinCap` fails | Each caller sees room, because calls still in flight aren't counted. Together they pass the cap |
| [held-twice](../models/SharedBudget.held-twice.cfg) | Named | `HeldOnce` fails | The answer to a hold is lost, the caller sends it again, and the price is held twice |
| [sent-twice](../models/SharedBudget.sent-twice.cfg) | Named | `SpendIsSeen` fails | The answer to a settlement is lost, and sending it again takes the hold off twice |
| [wrong-day](../models/SharedBudget.wrong-day.cfg) | SameDay | `SpendIsSeen` fails | A call crosses midnight, and the new day's total goes below zero |
| [wrong-day-overspends](../models/SharedBudget.wrong-day-overspends.cfg) | SameDay | `WithinCap` fails | With a cap of one call, that new day pays for two |
| [no-sweep](../models/SharedBudget.no-sweep.cfg) | Sweeps | `HoldsEnd` fails | A caller dies, and its hold uses up the cap for good |
| [fixed](../models/SharedBudget.fixed.cfg) | None | Every rule passes | 81,166 distinct states |

Two more settings are false on purpose. [can-fill](../models/SharedBudget.can-fill.cfg) shows the model can spend the whole cap, and [can-share](../models/SharedBudget.can-share.cfg) shows two holds can be open at once.

The fixed design was also run once with four callers and a cap of three, for the "never" rules only, and passed.

`wrong-day-overspends`, step by step:

1. Caller 1 holds the price of a call on day 1.
2. Midnight passes. The call costs nothing, because its answer was cached.
3. Caller 1 settles on day 2. That takes a hold off a day that never had it, so day 2's total is one call below zero.
4. Callers 2 and 3 each find room on day 2, and both pay.

## The fixes

- **Hold first.** Check the cap and add the hold in one conditional write. Reading the total and adding to it later is two steps.
- **Name each hold.** Give it its own record, with an id, a day and an amount, written in the same transaction as the total. If the write is sent again, the record is already there and nothing changes. Settling closes the record in the same way.
- **Settle on the hold's day.** Read the day from the record, not from the clock.
- **Sweep old holds.** Charge a hold that has been open too long in full. The sweep can't tell a slow caller from a dead one, so a settlement that arrives after it must change nothing.

The record is what makes the other two possible: it holds the day to settle on, and it is what the sweep looks for.

## Which way it can be wrong

A total that reads too high refuses calls that would fit. A total that reads too low lets the cap be passed. When you can't know the real cost, choose too high: that is why the sweep charges the full price.

If you decide to leave a hold open until the day ends, instead of sweeping it, say so in the rule sheet. That can be a fair choice for a daily cap, and a poor one for a monthly cap.

## Left out

- **More than one cap on a call**, such as one per user and one per project. Holding in two places is two steps unless one transaction covers both.
- **Paying twice.** A caller that restarts may make the call again: see [a paid call](paid-call.md).
- **More than one lost answer**, calls that cost more than their hold, and delayed reads.
