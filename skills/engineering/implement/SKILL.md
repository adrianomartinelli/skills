---
name: implement
description: "Implement a piece of work based on a spec or set of tickets."
disable-model-invocation: true
---

Implement the work described by the user in the spec or tickets.

If the user passes a ticket reference, fetch it from the issue tracker and state its title before starting. If the reference is ambiguous, ask.

Call the Skill tool with "tdd" where possible, at pre-agreed seams.

Run typechecking regularly, single test files regularly, and the full test suite once at the end.

Record the commit you start from. Once done, commit your work to the current branch, then call the Skill tool with "review-loop", with yourself as the implementer and that commit as the base. Then call it with "code-review", then, if `AGENTS.md` or `CODING_STANDARDS.md` has a Policy section, with "policy".
