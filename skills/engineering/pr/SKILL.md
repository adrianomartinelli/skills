---
name: pr
description: "Use when writing a PR body."
metadata:
  credits:
    skill: show-me
    author: Dex Horthy
    organisation: Humanlayer
    url: "https://github.com/humanlayer/skills/blob/main/plugins/show-me/skills/show-me/SKILL.md"
---

Use this template for writing the PR body:

```markdown
## Summary

<diagram, diff-sketch, or tree>

## Evidence

**E1: <question>**
Setting: <what was run> · Result: <number or observation> · Verdict: <adopted / rejected / superseded by E<k>>
![E1](<link pinned to a commit SHA>)

## Merge Danger

**Door:** <one-way or two-way>

<optional: description>

**Blast Radius:** <one-word description>

<optional: potential ramifications of merge>
```

## Sections

Skip all preambles and keep prose brief. Use the user's domain language from `GLOSSARY.md`.

### Summary

Pick the smallest view that makes the key point clear.

- Show logic or an algorithm as pseudocode:

```text
on(save)
  if content is unchanged
    return cached result
  write new content
  return fresh result
```

- Show runtime control flow as a call tree:

```text
submitForm
  createSession
    persistPrompt
    launchAgent
  navigateToSession
```

- Show UI structure as a component tree, including state and module boundaries that matter:

```text
<SessionPage> (apps/example/src/routes/session.tsx)
  useSessionEvents()
  <SessionToolbar>
    <RunSkillButton> (packages/ui)
```

- Show file responsibility or a broad refactor as a shallow file tree:

```text
src/
├── commands/       # parses user actions
├── sessions/       # owns session state
└── transport/      # sends API requests
```

- Show component interaction, control flow, or data flow with Mermaid:

```mermaid
sequenceDiagram
    participant User
    participant UI
    participant Daemon
    User->>UI: choose command
    UI->>Daemon: send expanded prompt
    Daemon-->>UI: stream result
```

- Use `diff` when the point is what changes and the surrounding shape already exists. Match the diff shape to the topic.

For a component change:

```diff
 <SessionPage>
   useSessionEvents()
   <SessionToolbar>
+    <RunSkillButton />
   <SessionTimeline>
+    <SkillResultCard />
```

For a file-layout change:

```diff
 src/
 ├── commands/
+│   └── show-me.ts       # expands the slash command
 ├── sessions/
-└── transport.ts
+└── transport/
+    ├── client.ts
+    └── stream.ts
```

For a call-tree or call-stack change:

```diff
 submitForm
   createSession
     persistPrompt
+    expandSkillMention
     launchAgent
-  navigateToSession
+  navigateToSession
+    subscribeToEvents
```

For a state or control-flow change:

```diff
 on(save)
-  write content
+  if content is unchanged
+    return cached result
+  write new content
+  invalidate cache
```

- Show the whole block when most of it is new, when omitted context would hide ownership or order, or when the user needs a copyable target shape:

```ts
function expandSkill(command: string): string {
  const skillName = command.slice(1);
  return `use the ${skillName} skill`;
}
```

#### Guidance

Place each visual next to the short text it supports. Keep only the calls, files, props, states, and boundaries needed to answer the user's current question or the options to resolve the current discussion point.

You may use one of these, you may use several, it is unlikely you will use all of them. Use your judgement and don't overwhelm the user.

### Evidence

Concrete evidence that the change works, measured.

Measured experiments are S-tier. When the change alters a quantification (a mask, a segmentation, a feature, a score), run old and new on a few representative samples and report how the output changed: a metric (e.g. Dice/IoU, % area, correlation, Δ score) and a before/after figure.

Execution-based evidence is A-tier. Test results, console output. Show the exact test that now fails and passes, using pseudocode. Use it alone only when the change does not alter any output.

Give each experiment an ID (`E1`, `E2`, ...) with four one-line fields: **Question**, **Setting** (what was run, and how it differs from what is implemented), **Result**, **Verdict** (adopted, rejected, or superseded by `E<k>`). Keep rejected experiments; they show why the winner won. Put the setting in each figure's title so the figure reads without the text around it.

An `E<k>` that answers a research question (which model or baseline is better) instead of deciding this change belongs to a scientific experiment: call the Skill tool with "experiment", and link its record from the PR body.

#### Where evidence lives

Persist it in the repo under `docs/prs/<n>-<slug>/`, one folder per PR, so it is browsable and can be turned into slides or artifacts for collaborators. Measurements taken on the issue before the PR exists go here too, with their scripts, never in a scratch directory outside the repo:

- `README.md`: the experiments in run order, each self-contained (question, figure, result, verdict), plus provenance: script, run id, commit, input samples.
- Figures named `E<k>_<what>.png`.
- The scripts as run, and small result tables (`.csv`). No large data.

Link figures from the PR body pinned to a commit SHA, not a branch.

### Merge Danger

Describe whether it's a one-way or two-way door. You can walk back through two-way doors, but not one-way doors. A PR that is cheap to roll back is lower risk. Changes that involve destructive actions or hard-to-reverse decisions are one-way doors.

The blast radius is the potential impact or scope of the changes introduced by this PR. Consider all possibilities. Examples are layout shift, breakages for consumers, mobile responsiveness, etc.
