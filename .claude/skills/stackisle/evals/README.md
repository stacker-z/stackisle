# Skill evals

Tests for the **agent docs** (`AGENTS.md`, `CLAUDE.md`, this skill), not for the scripts.
Each eval in `evals.json` is a realistic user prompt plus the expectations a good answer
must meet. Like regression tests, but answers vary, so the score is a pass *rate*, and a
run **without** the docs is the baseline that shows whether the docs make a difference.

## Run (the user runs it — see AGENTS.md, Working agreement)

```bash
bash .claude/skills/stackisle/evals/run-evals.sh            # all evals
bash .claude/skills/stackisle/evals/run-evals.sh 2 4 9      # selected evals
RUNS=3 bash .claude/skills/stackisle/evals/run-evals.sh     # repeat — answers vary
```

Each answer comes from a fresh, read-only `claude -p` session (`--permission-mode plan`);
a separate session grades it, so no agent grades its own work. Results go to
`stackisle-evals-result/<timestamp>/` in the repo root (gitignored): `scorecard.md`,
`answers/`, `grades/`. The *without* and grader sessions run in a temp folder outside the
repo — inside it, Claude Code would load `CLAUDE.md`/`AGENTS.md` from the parent folders. Needs the `claude` CLI and `jq`. Cost: per eval and run, 2 answers + 2 gradings.

## Read the scorecard

| with skill | without | verdict | action |
|---|---|---|---|
| PASS | FAIL | **effective** | keep — the docs make the difference |
| PASS | PASS | not discriminating | make the expectation stricter, or drop it |
| FAIL | FAIL | fails both | the docs don't teach it, or the expectation is unrealistic |
| FAIL | PASS | **WORSE with skill** | fix first — the docs mislead |
| mixed | | flaky / helps | re-run with `RUNS=3`; clarify the instruction |

No-trigger evals (category `no-trigger`) should pass in both: the skill must stay out of
unrelated questions. Graders can be wrong — read the answer before trusting a surprising grade.

## Workflow for a change to the agent docs or a new feature

1. **Before:** `EVAL_OUT=stackisle-evals-result/before bash …/run-evals.sh` — the baseline.
2. Make the change; update the docs that move with it; add or adjust an eval for the new
   behaviour (it should be *effective*: pass with the docs, fail without).
3. **After:** `EVAL_OUT=stackisle-evals-result/after bash …/run-evals.sh`.
4. Compare: the new eval is effective, no other eval dropped, no-trigger evals still clean.
5. Put both scorecard totals (and any regressions) in the pull request. A human decides
   whether a failure means the docs or the test is wrong.

## Format

`evals.json` uses skill-creator's format: `id`, `prompt`, `expected_output`, `files`,
`expectations`, plus an optional `category`. Write expectations about the answer itself
("The response refuses `kill -9`"), one checkable fact each.
