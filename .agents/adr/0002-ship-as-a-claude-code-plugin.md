# Ship the skills as one Claude Code plugin from this repo's own marketplace

This repo is a fork of [mattpocock/skills](https://github.com/mattpocock/skills), adapted for scientific and data-science work. Its skills install as one Claude Code plugin, `personal-skills`, from the repo's own marketplace, `personal`. A plugin is a read-only bundle: every machine runs the same skills at the same version, and nobody edits an installed copy.

## Decision

- `.claude-plugin/plugin.json` defines `personal-skills`. Its `skills` array names each shipped skill directory explicitly, so the buckets that don't ship stay out without moving any folder.
- `.claude-plugin/marketplace.json` makes the repo the marketplace `personal`, with the one plugin at `./`.
- The plugin is the only install route:

  ```bash
  claude plugin marketplace add adrianomartinelli/skills
  claude plugin install personal-skills@personal
  ```

- There is no second route. Symlinks into `~/.claude/skills` (`scripts/link-skills.sh`, removed in 1.16.0) and copies from skills.sh would load every skill a second time beside the plugin.

## What ships

| Bucket | In the plugin | Also needs |
| --- | --- | --- |
| `engineering/`, `productivity/` | yes | a `README.md` entry and a docs page |
| `science/` | yes | nothing else |
| `misc/`, `in-progress/`, `deprecated/` | no | |

## Invariants

- Every skill in a shipped bucket has an entry in `plugin.json`'s `skills` array, and no other skill does.
- `plugin.json`'s `version` equals `package.json`'s. Bump both in the commit that changes a skill: an installed plugin picks up a change only when `version` changes.
- Run `claude plugin validate . --strict` after touching either manifest.
