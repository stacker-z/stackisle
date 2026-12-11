# stackisle — Claude Code

The project instructions are shared by every AI agent and live in `AGENTS.md`:

@AGENTS.md

## Claude Code specifics

- **Skill:** use the project skill `stackisle` (`.claude/skills/stackisle/SKILL.md`) for any task
  in this repo. It loads the reference docs from `references/` on demand.
- **Working agreement still applies:** the user runs every command — don't execute setup,
  test or verification commands with the Bash tool; hand them over and wait for the output.
  Editing files and read-only inspection of the repo (reading, `grep`, `git status/log/diff`)
  are fine.
- **Skill evals:** `.claude/skills/stackisle/evals/` — `evals.json` (skill-creator format) and
  `run-evals.sh`. Running them is a test, so **the user runs them**: hand over the command
  (`bash .claude/skills/stackisle/evals/run-evals.sh [ids]`), before and after the change, and
  review the pasted scorecards. Never grade your own answers in this session. Add an eval for
  every new behaviour or rule.
- Keep `AGENTS.md` tool-neutral — put only Claude-specific notes in this file.
