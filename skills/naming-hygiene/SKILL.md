---
name: naming-hygiene
description: Complete names for identifiers built on Of/For (HandlerForRequest, not handlerFor). Use when naming or renaming an identifier, or before finalizing a code diff.
---

# Naming Hygiene

A **complete** name carries both sides of its preposition: the role before `Of`/`For` and the object after it, as in `HandlerForRequest` or `config_for_tenant`. An **orphan** has lost a side, or fills it with a placeholder.

## Complete an orphan

Name the missing side, or name the thing directly:

| Orphan | Missing | Complete |
| --- | --- | --- |
| `handlerFor` | the object | `requestHandler`, `HandlerForRequest` |
| `ownerOf` (a value) | the object | `ownerId` |
| `forRequest` | the role | `requestContext`, `buildRequest` |
| `thingOf`, `item_for` | a real noun | `orderItem`, `webhook_payload` |

Rename the definition and every use together, so only the complete name remains. Renames that drop a type or parameter suffix are where orphans usually appear: `handlerForRequest` cut to `handlerFor`.

## Exceptions

- **Member functions** may end in `Of`/`For`: methods, and class properties whose value is a function. The receiver and argument complete the name at the call, as in `registry.ownerOf(tokenId)`. A member that holds data is still an orphan: `ownerOf: string` becomes `ownerId`.
- **Names someone else defines**, such as a library's API or schema.org's `worksFor`, stay as they are. If the check flags one, add it to `.naming-allowlist` in the repository root: one exact name or regex per line.

## Check the diff

Run the bundled script from inside the repository being checked, where `<skill-dir>` is the folder holding this `SKILL.md`:

```bash
bash <skill-dir>/scripts/check-orphan-prepositions.sh
```

It covers uncommitted changes. For committed work, pass a base ref: `"$(git merge-base HEAD origin/main)"`.

The diff is done when the check exits 0. Exit 1 lists the orphans to complete. Exit 2 means nothing was checked, so fix the cause and run it again. The check reads one line at a time and can flag a member function it doesn't recognize; allowlist that name.
