# Pattern 2: a paid call

If you call a paid service first and save the result second, a crash in between means you pay twice. Saving the intent first fixes that, at the price of one honest unknown. [PaidCall.tla](../models/PaidCall.tla) checks both designs with its `SavesFirst` switch.

| Settings | SavesFirst | Result | What it shows |
| --- | --- | --- | --- |
| [sends-first](../models/PaidCall.sends-first.cfg) | FALSE | `SentOnce` fails | The order goes out, the process dies before saving it, and the restart sends it again |
| [fixed](../models/PaidCall.fixed.cfg) | TRUE | Every rule passes | 11 distinct states |

**The fix.** Save "ordering" before the call. If a later pass finds an old "ordering" record, it marks the record "unsure", counts the full price as spent, and never sends the order again.

**The cost.** An order that was never sent can be counted as spent. That is the safe direction for a budget, but someone may need to follow up. If the service accepts an idempotency key, use it: you can then retry safely instead of giving up.

## Showing that the other rules work

[PaidCallBroken.tla](../models/PaidCallBroken.tla) breaks the fixed design one part at a time:

| Settings | The break | Rule that fails |
| --- | --- | --- |
| [uncharged](../models/PaidCallBroken.uncharged.cfg) | An "unsure" order is charged nothing | `SpendIsSeen` |
| [never-gives-up](../models/PaidCallBroken.never-gives-up.cfg) | Nothing promises to give up on an old intent | `HoldEnds` |

## Left out

Retries with an idempotency key, several orders at once, and delayed reads. Add the one your design depends on.
