---
name: naming-hygiene
description: Naming conventions by language, covering Terraform (AWS and Google best practices) and Of/For names in code (HandlerForRequest, not handlerFor). Use when naming or renaming an identifier, resource, variable or module, or before finalizing a diff.
---

# Naming Hygiene

1. **Load the convention** for each language you are naming in, and only those:

   | Files | Read |
   | --- | --- |
   | `.tf`, `.tfvars` | [references/terraform.md](references/terraform.md) |
   | `.ts`, `.tsx`, `.js`, `.jsx`, `.mjs`, `.cjs`, `.py`, `.sql` | [references/programming.md](references/programming.md) |

2. **Name to that convention.** Two kinds of name stay as they are: those someone else defines (a library's API, a provider's arguments, an external schema), and existing names outside the task. Where the repository already follows a different convention, match the repository.
3. **Rename completely.** Change the definition and every use together, so only the new name remains.
4. **Run the check** at the end of each reference you loaded. The diff is done when every one passes.
