---
name: review-loop
description: Run up to 3 review rounds on an implementer's finished work (simplify, then fallback, contract, standards and overbuild reviewers in parallel, then fixes) before it merges. Use after an implementer finishes a ticket or a piece of work, when implement or implement-spec calls for it, or for "review loop", "run the review battery", "review rounds".
---

# Review loop

A **round** is one pass over the work: the implementer simplifies, four fresh reviewers report, the implementer fixes what holds up. The loop runs at most 3 rounds and stops at the first round with no surviving findings. You, the caller, run the loop. The **implementer** is whoever wrote the code: a subagent you started, or you yourself when you built it.

## Inputs

- **Request**: a pointer to the ticket, spec, or user message the work answers.
- **Worktree**: the path where the work is checked out.
- **Base**: the ref the work started from (the integration branch, or the commit you recorded before you started). Diff command: `git -C <worktree> diff <base>...HEAD`.
- **Implementer**: the subagent to send fixes to, or yourself.

## A round

1. **Simplify.** The implementer calls the Skill tool with `simplify` on the diff, runs the tests, and commits.

2. **Review.** Start the four reviewers below as subagents in parallel, each with a fresh context window, and wait for all four reports. Give each the worktree, the diff command, the request pointer, and this brief: "Call the Skill tool with `<skill>`. You are the fresh reviewer that skill asks for: do its review yourself, without starting another subagent, then verify your own findings as its last step says. Change no files. Return the findings in the skill's format, under 400 words."

   | Reviewer | Skill | What it reports |
   | --- | --- | --- |
   | fallback | `fallback-review` | fallbacks, shims, special-case branches |
   | contracts | `contract-design`, its "When you review a diff" section | boundaries whose contract is missing or unchecked |
   | standards | `code-review`, only its Standards sub-agent brief (steps 3 and 4) | violations of the repo's coding standards and the smell baseline |
   | overbuild | `overbuild-review` | code the request did not ask for, premature optimization, comment and docstring bloat |

3. **Verify.** Check each finding against the code yourself. Drop the false ones. Merge findings from two reviewers on the same lines into one. When two reviewers conflict, validation at a trust boundary wins over removing a fallback. A smell the standards reviewer marks as a judgement call survives only if you agree with it.

4. **Fix.** If no finding survives, the loop is done. Otherwise send the surviving findings to the implementer, resuming the same subagent so it keeps its context (start a fresh one on the same worktree with the request pointer if the harness cannot resume). It fixes them, runs the tests, commits, and reports. Start the next round.

These never go to the implementer, at any round: optimization opportunities from `overbuild-review`, and `occurs: unknown` questions from `fallback-review`. They are decisions for the human or the orchestrator.

## Done

The loop is done after a round with no surviving findings, or after the fix of round 3. Report:

- the number of rounds run, and the findings fixed in each, marking round 3's fixes as not reviewed again;
- each finding the implementer did not fix, with its reason, as a debrief ledger entry;
- the optimization opportunities and open questions, unchanged.

The diff is now ready to merge.
