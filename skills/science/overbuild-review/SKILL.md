---
name: overbuild-review
description: Review a diff for overbuild, which is code the request did not ask for (extra features, options, code paths, abstractions, drive-by refactors), premature optimization that costs readability, and comments or docstrings that justify, narrate or record experiments instead of describing. Reports each with the deletion or plain version that removes it, and lists optimization opportunities separately for a human or orchestrator to decide. Use for "overbuild review", "did it build more than asked", "scope creep", "premature optimization", "comment bloat", "docstring review", or after implementing a ticket, before code-review.
---

# Overbuild review

**Overbuild** is code that the change did not need. Each hunk of a diff must **trace** to a line of the request, or be a direct consequence of one: a caller updated for a changed signature, a test for requested behaviour, a fixture, an export. Code that traces to nothing is overbuild, however well it is written. It costs review time now and maintenance forever, and it hides the code that was asked for. The same holds for prose: a comment or docstring that says more than the code cannot is overbuild, even on code the request asked for. Report only; change no files.

## 1. Scope

- Target: the diff against the merge-base with `main` (`git diff $(git merge-base HEAD main)...HEAD`), unless the user or the calling skill names a base, commit, branch, PR, or path.
- The request: read the ticket, spec, or user message the change answers. Overbuild is judged against this text. If there is none, say so in the report, and judge against the callers alone: code that no caller reaches is overbuild.
- Standards: if the repo has `CODING_STANDARDS.md` or `AGENTS.md` rules on scope or performance, cite their IDs in findings.

## 2. Review

Start one subagent with a fresh context window. Give it the diff, the request text, the three categories below, and the output format. A fresh reviewer is not anchored on the reasons the author gave for each addition.

1. **Unrequested scope.** A feature, option, flag, mode, config key, endpoint, function, file, or code path that no request line asks for. Also: an abstraction, interface, or parameter for a need the request does not have (a base class with one subclass, a registry with one entry, a hook nobody calls); a refactor, rename, or reformat of code the request did not touch; tests for behaviour nobody asked for.
2. **Premature optimization.** Code shaped for speed or memory that the request did not ask for and no measurement justifies: caching or memoization, parallelism or async, batching, precomputed tables, custom data structures, lazy loading, pooling, hand-unrolled or bit-level tricks, a fast path beside the plain path. The baseline is the plain version: the one a reader understands at a glance. An optimization is a finding when it makes the logic harder to read, test, or change.
3. **Comment bloat.** The code is the documentation. A docstring describes the class or function in a line or two: what it does, and the arguments and return value where the signature does not show them. A comment states the one *why* that the code cannot show, such as why it departs from the expected way, in one line. Every other comment or docstring text the diff adds or changes is a finding: a justification of a pattern or a deviation, experiment results or numbers, history ("previously", "we tried"), alternatives considered, or a restatement of what the code says.

For each candidate the subagent finds the request line it could trace to, and greps the callers. It returns, per finding:

```
<file>:<line>  scope | optimization | comment
what:     <the code and what it does>
traces:   <the request line it traces to, or "none">, with the callers that reach it
remedy:   delete | revert to <the code before the change> | replace with <the plain version>
          | shorten to <the one-line text> | rename or restructure so the code says it
          | move the record to the project's findings or decisions
```

Separately from the findings, it lists **optimization opportunities**: places where the plain code may be too slow or too large under real load. One line each: `<file>:<line>  <what may be slow>, <when it matters>, <the measurement that would decide>`. These are notes for the human or orchestrator, not work for the implementer.

## 3. Verify and report

Check each finding yourself before you report it. Drop it if:

- a scope finding traces to a request line, or is a direct consequence of one.
- it is validation at a trust boundary, error handling that prevents data loss, or security.
- the comment is one line that states a why the code cannot show.
- the optimization is asked for in the request, required by a documented standard, or justified by a measurement in the request, the repo, or the commit message.

Report the surviving findings ranked by how much code their remedy removes, then one line per dropped finding with the reason, then the optimization opportunities. The review is complete when every hunk of the diff either traces to the request or is a finding, and every comment and docstring the diff adds or changes describes or is a finding.
