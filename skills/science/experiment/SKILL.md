---
name: experiment
description: Run a scientific experiment as a GitHub issue labelled `experiment`, and record its results in `docs/experiments/<issue>-<slug>/` with a long-format `results.csv`, so results stay searchable and paper tables are queries over them. Use when a research question needs runs (which model or baseline is best, an ablation, a benchmark), when writing up, closing or querying experiments, and for experiment issues whose runs finished, failed or were abandoned without a write-up.
---

# experiment

An **experiment** answers a research question: which model, baseline, loss or setting is better,
and by how much. Its results can go into a paper. A measurement that decides a code change
(throughput, GPU utilization, memory, a refactor that must keep its outputs) is not an experiment:
it stays on its `enhancement` issue, and its evidence goes into the PR as the `pr` skill says.

The issue holds the intent and the state. The record folder holds the result. Cite by ID (issue
number, `F<n>`, ADR number) rather than restating.

Each time you use this skill, also do step 5.

## 1. Open the issue before the first run

Search first: `gh issue list --label experiment --state all --search "<terms>"`. A question that
already has an issue gets a comment there.

One issue per decision gate, not per run: a sweep over x, y, z is one issue. Split only when one
result decides whether the next runs start, and link those with blocked-by
(`docs/agents/issue-tracker.md`). Make the issue a sub-issue of the research question or paper
claim it decides, if one exists, and let it block that parent.

```
gh issue create --label experiment [--parent <n>] --title "Experiment: <question>" --body ...
```

The body, written before any run:

- **Question:** one sentence.
- **Hypothesis and gate:** the result that decides, with its threshold (e.g. "`L_corr` is adopted if
  test R² rises by more than one fold sd on both datasets").
- **Protocol:** data and splits, folds and seeds, metrics, every baseline and comparator, and what
  stays held out until the final run.
- **Configs:** the config paths.
- **Commit:** the commit or snapshot the runs use.

The protocol is preregistered. A change after results are in is a comment that says what changed
and why, and the record lists it under **Deviations**.

Done when the body has all five fields, and the protocol names every baseline a reviewer of the
paper would ask for.

## 2. Comment while it runs

One comment per submission or incident: job IDs, W&B run IDs, the commit or snapshot, canary
sizing, and what went wrong as mechanism-level prose (`failed: OOM at step 4200, batch_size 64
exceeded 40 GB`, `blocked by: job 12345 still reading these outputs`).

## 3. Write the record

One folder per experiment, `docs/experiments/<issue>-<slug>/`, small files only. Checkpoints,
predictions and other large outputs stay under `OUTPUTS_DIR`, and the record names their paths.

- **`results.csv`**: long format, one row per measured value. Fixed columns
  `run,dataset,model,split,fold,seed,metric,value`, then one column per axis of this experiment
  (e.g. `corr_alpha`). `run` is the W&B run ID or the run's directory under `OUTPUTS_DIR`. Leave a
  cell empty where it does not apply.
- **The scripts as run**, including the one that builds `results.csv` from the outputs.
- **Figures**, `<what>.png`, with the setting in each title so the figure reads alone.
- **`README.md`**:

  ```
  ---
  issue: 258
  status: running | done | abandoned
  verdict: <one line; empty while running>
  commit: <sha the runs used>
  configs: [configs/...]
  findings: [F7]
  paper: <figure, table or section it feeds; none>
  ---
  ```

  Then the question, the protocol (link the issue), **Deviations**, the results (tables built from
  `results.csv`, the figures), the discussion, and provenance: jobs, W&B runs, output paths.

Done when every number in the README and in the issue comments is a row of `results.csv`, and the
script rebuilds `results.csv` from the outputs.

## 4. Close

1. If the result is a claim later work relies on, add it to `docs/findings.md` as the next free
   `F<n>`, in the shape that file's header gives. A null or negative result is a finding too.
2. Set `status` and `verdict` in the README, and commit the record.
3. Comment the verdict, the record path pinned to the commit, and the `F<n>`. Then close the issue.
   An abandoned experiment closes as not planned, with the reason.
4. When the parent's last experiment closes, the parent closes with the decision. Write an ADR in
   `docs/adr/` when the decision is hard to reverse, surprising without context, and the result of
   a real trade-off.

## 5. Write up dangling experiments

List the open `experiment` issues. For each, check whether its jobs finished, failed or were
abandoned since its last comment (`sacct -j <id> -X -n -o State,End`, the run's outputs). Write each
one up: a comment (step 2), or the record and the close (steps 3 and 4).

Done when the last comment of every open `experiment` issue matches the real state of its jobs.

## Query

- Questions and verdicts: `gh issue list --label experiment --state all --search "<terms>"`, and
  `grep -H '^verdict:\|^paper:' docs/experiments/*/README.md`.
- Numbers across experiments, one query over every record (the duckdb CLI, or the same SQL in
  `duckdb.sql(...)` from Python):

  ```
  duckdb -c "select model, dataset, avg(value) as macro_f1
             from read_csv('docs/experiments/*/results.csv', union_by_name=true, filename=true)
             where metric = 'macro_f1' and split = 'test' group by all order by all"
  ```

A paper table or figure is a script that reads these `results.csv` files. It never copies numbers
from an issue or a README.
