---
name: snapshot
description: Freeze one commit of a repository (its files, its own pixi environment, its `.env`) in `<repo>/.snapshots/<commit>/` with the plugin's `create-snapshot` command, and run Slurm jobs (`submit`) and pinned agent sessions from it instead of the live checkout. Covers when a job needs a snapshot and when it runs from the checkout, why (parallel work, queued jobs, no installs at run time), the layout and logs, and how to start a job or a session in a snapshot. Use before submitting a Slurm job, before launching an agent session that must stay on one commit, or when several agents or humans work in one repository at once. Triggers - "snapshot", "create-snapshot", "submit a job", "freeze the code", "run from a snapshot", "launch an agent in a snapshot".
---

# snapshot

A snapshot is one commit of the repository with its own environment, at
`<repo>/.snapshots/<commit>/`. Slurm jobs whose results you keep, and pinned sessions, run from it,
never from the live checkout. `slurm-submit` (jobs) and `agentic-system-design` (agent sessions)
build on this skill.

> [!CAUTION]
> **Never point a kept job or a pinned session at the live checkout.** The code under it changes
> with every commit that lands there, and nothing reports it.

## The commands

The plugin puts two commands on the PATH of Claude Code's Bash tool: `create-snapshot` and
`submit`. Call them by name, also from a project's own scripts and in an allowlist
(`Bash(submit:*)`). Never copy them into a project: a copy is a fork that misses every later fix.
When a project needs something they cannot do, change them here, in the plugin. A project script
keeps only what is its own (job classes, an account read from its settings) and calls `submit`.

The PATH entry exists only in Claude Code. A shell outside Claude Code does not find the commands.

## When to snapshot

Ask: does anything of the job outlive it, other than its log? A model, a metric you report, or
files in `OUTPUTS_DIR`.

- **Yes: snapshot.** Its result must trace to one commit, and it can start or run while the
  checkout changes. Submit it with `submit`.
- **No: run it from the checkout, without a snapshot.** A test suite, a smoke run or debugging
  produces output that you read once. Run it blocking with `srun`, so you see the result at once:
  `srun <sbatch flags> pixi run --frozen --no-install pytest`. It can include uncommitted changes,
  which a snapshot cannot. If a commit lands while it runs, a test can fail for no reason: run it
  again. Run `pixi install` in the checkout first, on the login node: the job must not install,
  because two test jobs would install into the checkout's `.pixi/` at the same time.

## Why snapshots exist

1. **Parallel work.** Agents and humans keep committing to the checkout while others work. A
   session that runs from the snapshot of its commit keeps that code to the end, and everyone else
   keeps working on the codebase. A workflow agent always runs in the snapshot of the commit it was
   set up at.
2. **Queued jobs.** A Slurm job reads the code when it *starts*, not when it is submitted, and it
   can start hours later. From a snapshot, it runs the code it was submitted against.
3. **No installs at run time.** Every `pixi run` in a snapshot is
   `pixi run --frozen --no-install`, with both flags written out. `--frozen` stops pixi from
   resolving the lock again, and `--no-install` stops it from touching the environment. Without
   them, jobs that start together in one snapshot install into the same environment at the same
   time (a race), and a compute node without network fails the install.

## Submit a job

```
submit --name <name> [--environment <env>] [--commit <sha>] [sbatch flags...] -- <command...>
```

- `--name`: the job name and the log folder `.logs/<commit>/<name>/`. One segment.
- `--environment`: the pixi environment the job runs in, and the only one its snapshot installs.
  Without it, the snapshot installs every environment and the job runs in the default one.
- `--commit`: the commit to run, default `HEAD`. Uncommitted changes are not in the job, and
  `submit` says so.
- Every other flag before `--` goes to `sbatch` as given: account, partition, QOS, gres, CPUs,
  memory, time. `submit` refuses the flags it sets itself (`--chdir`, `--job-name`, `--output`,
  `--error`, `--export`, `--parsable`, `--wrap`). After `--` comes the command.
- It prints the job ID.

Example:

```
submit --name train --environment gpu \
  --account=<acct> --partition=a100 --qos=gpu1day --gres=gpu:1 \
  --cpus-per-task=8 --mem=64G --time=12:00:00 \
  -- python scripts/train.py --fold 0
```

What it runs:

```
create-snapshot --commit <sha> --log train --environment gpu       # prints <snapshot>

sbatch --parsable --export=NONE --chdir=<snapshot> --job-name=train \
  --output=<repo>/.logs/<sha>/train/%j-%x.out --error=<repo>/.logs/<sha>/train/%j-%x.err \
  <sbatch flags> <<'EOF'
#!/bin/bash
export PIXI_FROZEN=true PIXI_NO_INSTALL=true
exec pixi run --frozen --no-install -e gpu python scripts/train.py --fold 0
EOF
```

- `--export=NONE`: the submitting shell's variables would override the snapshot's `.env` in a
  settings class. Slurm then loads the user's login environment on the node, which puts `pixi` on
  PATH. A variable the job needs goes into the command: `-- env VAR=x python ...`.
- `PIXI_FROZEN` and `PIXI_NO_INSTALL` also stop a `pixi run` inside the command from installing.
- `exec`: a signal that Slurm sends to the batch shell only (`--signal=B:USR1@60`) reaches pixi,
  and pixi passes it on to the command (tested with pixi 0.80). Without `exec`, bash gets it and
  does not pass it on.

**Inside a finished snapshot** (`snapshot.yaml` in the working directory, a pinned session's own
job), `submit` runs the job in that snapshot and creates no new one. It refuses an environment that
the snapshot does not have: submit from the live checkout, which installs it.

## Create one without submitting

For a pinned session, or a project script that runs `sbatch` itself:

```
create-snapshot [--commit <sha>] [--log <name>]... [--environment <name>]
```

First check that you are not in one already: if `snapshot.yaml` is at the root of your working
directory, you run in a finished snapshot. Make no new one (see "Run from one"). Check for the
file, not with git: git inside a snapshot reports the live checkout.

Run it from the live checkout. The last line of stdout is the snapshot's path. Paste that path
literally into the next command.

- `--commit <sha>`: the commit to freeze. The default is `HEAD`, and then the command refuses
  uncommitted changes to tracked files: they would look included and are not. Untracked files do
  not count.
- `--log <name>`, repeatable: makes `.logs/<commit>/<name>/` for job output. `<name>` is a relative
  path (`ingest`, `hoch/a1`; no leading `/`, no `.` or `..`): the script, skill or agent that
  submits.
- `--environment <name>`: installs only that pixi environment instead of all of them, also into a
  finished snapshot that lacks it.

Call it before every submission: a finished snapshot is reused, and only the log folders and a
missing environment are added. One snapshot per commit, shared by every session and job of that
commit.

What the command does. Each step prevents a failure seen in practice:

1. **One call per commit builds.** Calls for the same commit that run at the same time (a fold
   loop) would extract and install into one folder at once. The first call takes the lock
   `.snapshots/.lock-<commit>/` (a `mkdir`, which is atomic also on a cluster's shared filesystem,
   where `flock` is not reliable). The others wait, then reuse the finished snapshot. The lock is
   removed on exit, also on Ctrl-C. A lock left by a killed call is reported with its host and
   process, never taken over: remove it by hand when that process is dead.
2. **`git archive` of the commit, not `git worktree`.** The snapshot is a plain folder without
   `.git`, so no git command can switch its code, and nothing breaks when the checkout moves.
3. **One environment per snapshot**, installed from the commit's own lock with
   `pixi install --all --locked`, or `-e <name>` with `--environment`. Nothing outside the snapshot
   can change it. `--all` installs every environment, because a job can run `pixi run -e <env>`
   and a compute node cannot install one. pixi hardlinks packages from its cache, so each
   environment costs little disk as long as the cache is on the same filesystem as the repository.
   The environment is not shared between snapshots: a project installed editable (`-e .`) points
   at the source of the snapshot that installed it. A killed install is repaired by the next
   `pixi install`.
4. **`.env` is copied, not linked.** A later edit must not change the settings of a running job.
   A relative path in it (a `*_DIR`, `*_PATH` or `*_ROOT` key) is refused: from a snapshot it
   resolves inside the snapshot, and fails as "no data", not as an error. The command sees only the
   keys written in `.env`, not a relative default that `.env` never sets. A project with a settings
   class makes every path setting required and absolute in that class, so loading the settings
   refuses what the command cannot see.
5. **`snapshot.yaml` is written last** (commit, lock hash, time). A snapshot without it is not
   finished, and the next call finishes it. The snapshot is built in place, not in a temporary
   folder renamed at the end: an environment holds absolute paths and breaks when its folder moves.

**An editable dependency outside the repository** (`path = "../sibling"`) resolves against the
snapshot's folder, where it does not exist. The command links it to its real place. pixi's lock
check rejects that link, so such a project installs with `--frozen` instead of `--locked`. Keep the
lock current in the checkout (`pixi install --locked` there), because nothing checks it in the
snapshot.

`selftest.sh` next to this file tests both commands with fake `pixi` and `sbatch`.

## Layout and logs

```
<repo>/
  .snapshots/<commit>/                      # files, .pixi/, .env, snapshot.yaml
    .logs -> <repo>/.logs/<commit>/
  .snapshots/.lock-<commit>/                # only while a call builds
  .logs/<commit>/
    snapshot.log                            # what create-snapshot did
    <name>/<job-id>-<job-name>.{out,err}    # one pair per Slurm job, for inspection
```

Add `.snapshots/` and `.logs/` to `.gitignore`.

- **Snapshots stay inside the repository.** Claude Code runs a session's hooks only in a trusted
  folder, and a folder inside a trusted one counts. A snapshot elsewhere runs its sessions with
  their hooks skipped, with no error.
- **Logs stay in the checkout, not in the snapshot.** A snapshot can be deleted once its jobs end
  (check with `squeue`), and that must not delete the record of what its jobs did.

## Run from one

**A Slurm job.** Use `submit`. A job submitted from inside a snapshot (a pinned session's own job)
runs in that snapshot. It does not need a new one.

**A session (an agent).** Start it as its own process with the snapshot as its working directory.
Claude Code sets `CLAUDE_PROJECT_DIR` to that folder at start-up, and hooks run from
`CLAUDE_PROJECT_DIR`. So the session's hooks run the snapshot's code too. Never start a pinned
role as a subagent of the Agent tool: a subagent runs in the working directory of its parent, the
live checkout, so it runs unpinned code under the parent's hooks.

**Git inside a snapshot.** A snapshot has no `.git`, so git walks up to the live checkout:
`git rev-parse HEAD` there reports the checkout's commit, not the snapshot's, and `git checkout`
changes the checkout. For the same reason, run `create-snapshot` from the checkout; it refuses to
run inside a snapshot.

**The commit comes from `snapshot.yaml`.** Code that needs its own commit reads the `commit` key of
`snapshot.yaml` in its working directory, never a variable in `.env`. A project with a settings
class loads it there as a `commit` setting. Only when there is no `snapshot.yaml` (the main
checkout or a git worktree) does it fall back to `git rev-parse HEAD`, which in a worktree reports
that worktree's commit. A working directory under `.snapshots/` without
`snapshot.yaml` is an unfinished snapshot: refuse it, because git there reports the checkout's
commit.
