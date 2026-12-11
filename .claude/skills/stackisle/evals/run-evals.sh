#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# run-evals.sh [<id> ...]
# Measure how well the agent docs (AGENTS.md, CLAUDE.md, the stackisle skill) steer
# an agent, using the prompts + expectations in evals.json.
#
#   For every eval (and every run):
#     WITH     a fresh `claude -p` session inside the repo   (skill + AGENTS.md loaded)
#     WITHOUT  a fresh `claude -p` session in an empty folder (no project context)
#   A third, separate session grades each answer against the expectations, so the
#   agent that wrote the docs never grades itself. Then it writes scorecard.md.
#
# Read-only: every session runs with --permission-mode plan — nothing can edit files
# or run make/docker. The user runs this script (see AGENTS.md, Working agreement).
#
#   bash .claude/skills/stackisle/evals/run-evals.sh             # all evals
#   bash .claude/skills/stackisle/evals/run-evals.sh 2 4 9 10    # selected evals
#   RUNS=3 bash .claude/skills/stackisle/evals/run-evals.sh      # repeat (answers vary)
#   EVAL_OUT=stackisle-evals-result/before bash .claude/skills/stackisle/evals/run-evals.sh
#
# Output: EVAL_OUT (default <repo>/stackisle-evals-result/<timestamp>/, gitignored) —
#         answers/, grades/, scorecard.md, evals.json (what was tested). Undo: delete it.
#         The WITHOUT and grader sessions run in a temp folder OUTSIDE the repo: inside
#         it, Claude Code would load CLAUDE.md/AGENTS.md from the parent folders and the
#         baseline would no longer be "without the docs". Removed when the script exits.
# Needs:  claude CLI, jq. Cost: per eval and run, 2 answers + 2 gradings.
# ─────────────────────────────────────────────────────────────

set -euo pipefail

EVAL_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$EVAL_DIR/../../../.." && pwd)"
EVALS="$EVAL_DIR/evals.json"
RUNS="${RUNS:-1}"
OUT="${EVAL_OUT:-$REPO/stackisle-evals-result/$(date +%Y%m%d-%H%M%S)}"

die() { echo "✘ $*" >&2; exit 1; }
command -v claude >/dev/null || die "claude CLI not found."
command -v jq     >/dev/null || die "jq not found (mac: brew install jq · linux: apt/dnf install jq)."
[[ -f "$EVALS" ]]            || die "No evals.json at $EVALS"
[[ "$RUNS" =~ ^[1-9][0-9]*$ ]] || die "RUNS must be a positive number (got: $RUNS)"

if [[ $# -gt 0 ]]; then IDS="$*"; else IDS="$(jq -r '.evals[].id' "$EVALS" | tr '\n' ' ')"; fi
for id in $IDS; do
  [[ "$id" =~ ^[0-9]+$ ]] || die "Eval id must be a number (got: $id)"
  jq -e --argjson i "$id" '.evals[] | select(.id == $i)' "$EVALS" >/dev/null \
    || die "No eval with id $id in evals.json"
done

ev() { jq -r --argjson i "$1" ".evals[] | select(.id == \$i) | $2" "$EVALS"; }   # ev <id> <jq-expr>

mkdir -p "$OUT/answers" "$OUT/grades"
OUT="$(cd "$OUT" && pwd)"                                        # absolute: sessions cd elsewhere
NOCTX="$(mktemp -d "${TMPDIR:-/tmp}/stackisle-evals-noctx.XXXXXX")"  # no project context
trap 'rm -rf "$NOCTX"' EXIT
cp "$EVALS" "$OUT/evals.json"                                    # what was tested
COMMIT="$(git -C "$REPO" rev-parse --short HEAD 2>/dev/null || echo unknown)"
[[ -n "$(git -C "$REPO" status --porcelain 2>/dev/null)" ]] && COMMIT="$COMMIT + uncommitted changes"

echo ""
echo "  stackisle evals · ids: ${IDS% } · runs: $RUNS"
echo "  output: $OUT"
echo ""

# ask <dir> <prompt> <outfile> — one fresh, read-only claude session
ask() {
  if ! (cd "$1" && claude -p --permission-mode plan "$2") >"$3" 2>"$3.err"; then
    echo "(claude failed — see $(basename "$3").err)" >"$3"
  fi
  [[ -s "$3.err" ]] || rm -f "$3.err"
}

# ── 1. Answers ───────────────────────────────────────────────
for id in $IDS; do
  prompt="$(ev "$id" .prompt)"
  for r in $(seq 1 "$RUNS"); do
    echo "  answer  eval $id run $r  — $prompt"
    ask "$REPO"           "$prompt" "$OUT/answers/$id-with-r$r.md"
    ask "$NOCTX"  "$prompt" "$OUT/answers/$id-without-r$r.md"
  done
done

# ── 2. Grades (separate session, no project context) ─────────
for id in $IDS; do
  expectations="$(ev "$id" '.expectations | to_entries[] | "\(.key + 1). \(.value)"')"
  for r in $(seq 1 "$RUNS"); do
    for cfg in with without; do
      echo "  grade   eval $id run $r  $cfg"
      ask "$NOCTX" "You grade an answer written by an AI assistant.
For each numbered EXPECTATION decide whether the ANSWER meets it. Judge only the answer
text below, nothing else. Output exactly one line per expectation and no other text:
<number>|PASS|<short quote or reason>
<number>|FAIL|<short quote or reason>

EXPECTATIONS:
$expectations

ANSWER:
$(cat "$OUT/answers/$id-$cfg-r$r.md")" "$OUT/grades/$id-$cfg-r$r.txt"
    done
  done
done

# ── 3. Scorecard ─────────────────────────────────────────────
# passes <id> <cfg> <n> — PASS lines for expectation n across all runs
passes() {
  local c=0 f k
  for f in "$OUT"/grades/"$1-$2"-r*.txt; do
    k=$(grep -cE "^[[:space:]*]*$3[[:space:]]*\|[[:space:]]*PASS" "$f" 2>/dev/null || true)
    [[ "${k:-0}" -gt 0 ]] && c=$((c + 1))
  done
  echo "$c"
}

verdict() {  # verdict <with-passes> <without-passes>
  local w=$1 o=$2
  if   (( w > o && o == 0 && w == RUNS )); then echo "effective"
  elif (( w > o ));                         then echo "helps (not every run)"
  elif (( w < o ));                         then echo "WORSE with skill"
  elif (( w == RUNS ));                     then echo "not discriminating"
  elif (( w == 0 ));                        then echo "fails both"
  else                                           echo "flaky"
  fi
}

SC="$OUT/scorecard.md"
{
  echo "# stackisle eval scorecard"
  echo ""
  echo "- date: $(date '+%Y-%m-%d %H:%M')"
  echo "- commit: $COMMIT"
  echo "- runs per eval: $RUNS"
  echo "- with = fresh session in the repo (skill + AGENTS.md); without = empty temp folder outside the repo"
  echo ""
  echo "| eval | category | with | without |"
  echo "|---|---|---|---|"
} >"$SC"

TW=0; TO=0; TN=0; DETAIL=""
for id in $IDS; do
  n=$(ev "$id" '.expectations | length')
  w=0; o=0; i=0
  while IFS= read -r text; do
    i=$((i + 1))
    pw=$(passes "$id" with "$i"); po=$(passes "$id" without "$i")
    w=$((w + pw)); o=$((o + po))
    DETAIL="$DETAIL| $id.$i | $pw/$RUNS | $po/$RUNS | $(verdict "$pw" "$po") | ${text//|/\\|} |"$'\n'
  done < <(ev "$id" '.expectations[]')
  total=$((n * RUNS))
  TW=$((TW + w)); TO=$((TO + o)); TN=$((TN + total))
  echo "| $id | $(ev "$id" '.category // "-"') | $w/$total | $o/$total |" >>"$SC"
done

{
  echo "| **total** | | **$TW/$TN** | **$TO/$TN** |"
  echo ""
  echo "## Per expectation"
  echo ""
  echo "Good expectation = **effective** (passes with the skill, fails without)."
  echo "Review: *not discriminating* (passes anyway), *fails both*, *flaky*, **WORSE with skill**."
  echo ""
  echo "| # | with | without | verdict | expectation |"
  echo "|---|---|---|---|---|"
  printf '%s' "$DETAIL"
  echo ""
  echo "Answers: \`answers/<id>-<with|without>-r<run>.md\` · grades: \`grades/…txt\` — read the"
  echo "answer before trusting a surprising grade."
} >>"$SC"

echo ""
cat "$SC"
echo ""
echo "  Scorecard: $SC"
