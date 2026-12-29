# Running the checker

TLC, the TLA+ checker, tries every order of the steps in a small version of the system. It needs Java on the machine that runs the check, never in the product.

## Run it

[check-models.sh](../scripts/check-models.sh) runs every settings file in a folder and compares each answer with the one the file expects. Run it on this skill's models, or pass the folder that holds yours:

```bash
scripts/check-models.sh                   # from this skill's folder
scripts/check-models.sh path/to/models
```

The first run downloads TLA+ tools 1.7.4 and checks the file's checksum. Set `TLA2TOOLS_JAR` to use your own copy.

TLC runs from the folder you pass, so keep each module beside its settings. Name each settings file `<Module>.<case>.cfg`, and say what it expects on a line of its own:

```text
\* Expect: pass
\* Expect: OneResult
```

Give a case that should break a "must eventually happen" rule only that one `PROPERTY`, because TLC doesn't say which one broke.

A settings file sets each constant with `=`, and swaps a definition for another with `<-`, as [uncharged](../models/PaidCallBroken.uncharged.cfg) does. `CHECK_DEADLOCK FALSE` tells TLC that having no step left is a normal ending.

A case fails when TLC can't parse or evaluate it, when a different rule breaks, or when it passes without checking any rule.

To read a full failing sequence, run one case by hand from the folder that holds it. TLC writes its working files to `-metadir`:

```bash
java -cp ~/.cache/tla-runbook/tla2tools-1.7.4.jar tlc2.TLC -metadir "$(mktemp -d)" \
  -config JobQueue.unfenced.cfg JobQueue.tla
```

## Read the answer

A failure is a story: read the states in order and say what each process did. Follow the variables the broken rule mentions. An "eventually" sequence isn't always the shortest, so skip steps that don't touch them.

| Exit code | What TLC found | What to do |
| --- | --- | --- |
| 0 | No rule broke | Check that the rules can fail before you believe it |
| 11 | A state with no next step | If that is a normal ending, set `CHECK_DEADLOCK FALSE`; if not, something is stuck |
| 12 | A "must never happen" rule broke | Read the last step first: that is the write to protect |
| 13 | A `PROPERTY` broke | For an "eventually" rule, look for "Stuttering" at the end, where the system stopped for good, or "Back to state", where it goes round forever. A rule about steps, `[][...]_vars`, is named in the message: read the last step |
| 75 | TLC could not evaluate a step | Often a step that forgets to say what happens to one variable |
| 150 | The file does not parse | Fix the syntax at the line it names |

Any other code means TLC itself failed, often because it ran out of memory: read the end of its output.

If a check runs too long or out of memory, use fewer workers and attempts, then remove detail that no rule mentions. If only the "eventually" rules are slow, read the next section first.

## Check that work finishes

A process that may crash without limit can crash forever, so no "eventually" rule passes. Put a limit on it, as the models do: `JobQueue` caps attempts, `PaidCall` only moves its record forward, and `SharedBudget` never restarts a caller and loses one answer.

- Promise weak fairness (`WF_vars`) for each step that must happen, and nothing for crashes or duplicates. Strong fairness (`SF_vars`) is far slower to check, so reach for a limit first.
- When a limit would hide a "never" bug, use two passing cases: one with no limit and only the "never" rules, and one with a small limit on crashes and duplicates and every rule.

## Remember what happened

Some rules are about the past, such as "a job never gets two results". Add a variable that only counts or records, like `results` in `JobQueue` and `sent` in `PaidCall`, and write the rule over it. The real system doesn't need to store it.

## Keep the model true

A model checks the design, not the code, so the two need something to hold them together.

- **Tests:** replay each failing sequence against the real code with in-memory fakes, and name the test after the rule it protects.
- **Continuous integration:** copy [tla-models.yml](../assets/tla-models.yml) into the project that holds your models, so the script runs when a model changes, or when the code it describes does.
- **Expected failures:** keep the settings that should fail, so the check notices when a rule stops working.
- **Decision record:** link the model from the decision it supports, and list the limits you checked.
- **Code review:** when a change adds a write, a retry or a state to a modelled feature, the model changes in the same pull request.

Delete a model when its feature goes. An outdated model is worse than none, because people trust it.

## Know the limits

- **It covers only what you wrote down.** A crash you left out is a crash the checker never tries.
- **It covers small sizes.** Passing with two workers is strong evidence, not proof, for twenty.
- **It ignores real time and cost.** A model says that a timeout can fire, not how long it should be.
- **"Eventually" depends on fairness.** The queued job finishes only if the sweep and the workers keep running. That is an assumption for operations to uphold.

## Sources

The models ran with TLC 2.19, from the TLA+ tools release 1.7.4. The principles and the procedure are engineering judgement, not quoted from these sources.

- [The TLA+ home page](https://lamport.azurewebsites.net/tla/tla.html), by Leslie Lamport, who created the language
- [Learn TLA+](https://learntla.com/), a practical introduction
- [TLA+ tools 1.7.4](https://github.com/tlaplus/tlaplus/releases/tag/v1.7.4)
