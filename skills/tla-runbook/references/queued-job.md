# Pattern 1: a queued job

A common design saves a job, puts a message on a queue, and lets workers pick it up. [JobQueue.tla](../models/JobQueue.tla) finds two bugs in it, and shows that one small fix for each is enough at this size: two workers, one job, three attempts.

Two switches, `Sweeps` and `Fenced`, turn each fix on or off, so one file checks the design before and after.

| Settings | Sweeps | Fenced | Result | What it shows |
| --- | --- | --- | --- | --- |
| [no-sweep](../models/JobQueue.no-sweep.cfg) | FALSE | TRUE | `QueuedIsSettled` fails | The job is saved, the API dies before it sends the message, and the job waits forever |
| [unfenced](../models/JobQueue.unfenced.cfg) | TRUE | FALSE | `OneResult` fails | Worker 1 goes quiet, worker 2 takes over, and both save a result |
| [fixed](../models/JobQueue.fixed.cfg) | TRUE | TRUE | Every rule passes | 149 distinct states |
| [can-finish](../models/JobQueue.can-finish.cfg) | TRUE | TRUE | `NeverDone` fails, as meant | The model can reach a finished job |

The second failure, step by step:

1. The API saves the job and sends the message.
2. Worker 1 claims the job as attempt 1.
3. Worker 1 goes quiet. The timeout fires, and worker 2 claims the job as attempt 2.
4. Worker 1 wakes up and saves its result, because nothing checks that the job is still its own.
5. Worker 2 finishes and saves a second result.

## The fixes

- **A sweep** looks for queued jobs with no message and sends one again.
- **A fenced save** succeeds only if the job is still on the attempt that worker claimed. In most databases that is one conditional update.

## Left out

Delayed reads, several jobs at once and cancellation. Add the one your design depends on.
