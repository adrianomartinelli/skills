# The canonical install block

One install story, one wording. `README.md` and `.changeset/*` say **this** and nothing else. Change it here first, then propagate.

The skills install as one Claude Code plugin, `personal-skills`, from this repo's own marketplace, `personal` (`.claude-plugin/marketplace.json`). It is the only install route: a second copy (symlinks, skills.sh, an agent's own repo installer) loads every skill twice. [ADR 0002](./adr/0002-ship-as-a-claude-code-plugin.md) records why.

An installed plugin picks up a change only when the `version` in `plugin.json` changes, so every commit that changes a skill bumps it, together with `package.json`.

## Claude Code

<canonical-block name="claude-code">

```bash
claude plugin marketplace add adrianomartinelli/skills
claude plugin install personal-skills@personal
```

To update, run `claude plugin update personal-skills@personal`, then restart Claude Code.

</canonical-block>
