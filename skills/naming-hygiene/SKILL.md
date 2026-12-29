---
name: naming-hygiene
description: Naming conventions for complete Of/For names in any language (HandlerForRequest, not handlerFor), plus Terraform names from AWS and Google best practices. Use when naming or renaming an identifier, resource, variable or module, or before finalizing a diff.
---

# Naming Hygiene

1. **Load the conventions**: the general one for every language, then the one for each language you are naming in.

   | Naming in | Read |
   | --- | --- |
   | Any language | [references/general.md](references/general.md) |
   | Terraform (`.tf`, `.tfvars`) | also [references/terraform.md](references/terraform.md) |

2. **Name to those conventions.** Two kinds of name stay as they are: those someone else defines (a library's API, a provider's arguments, an external schema), and existing names outside the task. Where the repository already follows a different convention, match the repository.
3. **Rename completely.** Change the definition and every use together, so only the new name remains.
4. **Run the check** at the end of each reference you loaded. The diff is done when every one passes.
