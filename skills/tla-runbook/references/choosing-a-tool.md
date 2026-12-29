# Choosing a tool

Use a model to check a design, and random sequences to check the code. The rules you wrote in plain English serve both, so choose the tool last.

You don't need to write Java. TLC runs on it, but only on a laptop or in continuous integration, never in the product.

| Tool | Checks | You write | Needs | Choose it when |
| --- | --- | --- | --- | --- |
| TLA+ with TLC | The design, every order in a small system | TLA+, or PlusCal, which reads like pseudocode | Java | You want the most examples and the longest track record |
| [Quint](https://quint.sh/) | The design, by random runs or by full checking up to a set number of steps | A typed language that feels close to TypeScript | Node for random runs; Java too for full checking | Your team writes TypeScript, or TLA+ syntax is the obstacle |
| [fast-check](https://fast-check.dev/) | TypeScript code, random orders | TypeScript tests | Node | The rules already live in TypeScript functions |
| [Hypothesis](https://hypothesis.readthedocs.io/en/latest/stateful.html) | Python code, random orders | Python tests | Python | The rules already live in Python functions |

Other design checkers are worth a look for particular needs: [P](https://p-org.github.io/P/) for services that exchange messages, [FizzBee](https://fizzbee.io/) for Python-like syntax, [Alloy](https://alloytools.org/) for data and permissions, and [Spin](https://spinroot.com/) for protocols.

**Start with** TLA+ or Quint for the design, plus the test tool for the language you ship. The [models](../models/) here use TLA+.

## In a TypeScript codebase

The browser is a concurrent system too. A user types while a save is in flight, a second tab changes the same record, and an answer gets lost on the way back.

| Look for | Rule to check |
| --- | --- |
| Autosave with a version number | A save never replaces text the user hasn't seen |
| A lost answer to a save | The user is never told that someone else made their own change |
| A change shown before the server confirms it | A failed change goes back without undoing a newer one |
| Polling beside a change | An old answer never replaces a newer one |
| A button that spends money | Two clicks, or a click and a retry, make one order |

To make this practical:

1. **Keep the decision in pure functions.** "Given this draft and what the server holds, may I save?" should need no timer, network or component.
2. **Write each event as a step:** type, save, lose the answer, change it in another tab, read again.
3. **Let fast-check order the steps** and check the rules after each one. When a rule breaks, it shortens the sequence to a few steps you can read.
4. **Keep each short sequence as an ordinary test.**
5. **Move up to Quint** when the rule spans the browser, the server and a worker, because no single codebase holds that design.

Types help before any of this. A union such as `"saving" | "saved" | "stale"` rules out impossible states, but it can't rule out a bad order of possible ones.

## Further reading

- [Model-based testing](https://fast-check.dev/docs/guides/model-based-testing/) and [race conditions](https://fast-check.dev/docs/guides/race-conditions/) in the fast-check guides
- [Apalache](https://apalache-mc.org/), another checker for TLA+, based on a constraint solver

TLC, Quint 0.35.1 and fast-check 5.0.1 were tried in December 2026. The other tools named here were not.
