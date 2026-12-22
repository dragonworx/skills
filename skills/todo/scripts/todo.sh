#!/usr/bin/env bash
# /todo orchestration helper: run state, working-tree snapshots, subagent health.
#
# Every command is bounded (it reads file tails and runs local git only), so a
# status check cannot hang. Written for bash 3.2 (macOS) and needs jq and git.
#
# Run dir layout (created by `init`):
#   ledger.md          the plan and every task's state, kept by the orchestrator
#   agents.tsv         one row per dispatch: task, agent id, base tree, epoch, footprint...
#   ended              agent ids the orchestrator has finished with or stopped
#   status/<task>.log  the agent's own progress beacon, one line per stage
set -uo pipefail

QUIET_S=${TODO_QUIET_S:-300}           # no transcript write for 5 min: quiet
STALL_S=${TODO_STALL_S:-600}           # 10 min: stalled
TOOL_STALL_S=${TODO_TOOL_STALL_S:-900} # one tool call running 15 min: hung
LOOP_N=${TODO_LOOP_N:-3}               # same call 3+ times in its last 12: looping
GRACE_S=${TODO_GRACE_S:-120}           # a new agent may have no transcript yet

usage() {
  cat <<'EOF'
usage: todo.sh <command> [args]
  init <parent-dir>                 create a run dir under parent-dir; print its path
  snapshot                          print a tree id of the whole working tree (the index is untouched)
  register <run> <task> <agent> <base> <path>...
                                    record a dispatched agent, its base tree and its footprint
  end <run> <agent>                 mark an agent as finished with (or stopped)
  health <run> [task...]            one line per live agent, or per task named
  watch <run> [interval-s]          for Monitor: print a line when an agent's health turns bad or
                                    recovers; exit when no agent is live
  changed <run> <task>              paths changed since the task was dispatched, in or OUT of its fence
  diff <run> <task> [git-diff-args] the diff since dispatch, limited to the task's footprint
  procs                             test and analyze processes still running, with elapsed time
EOF
}

die() { printf 'todo.sh: %s\n' "$*" >&2; exit 2; }

repo_root() { git rev-parse --show-toplevel 2>/dev/null || die "not inside a git repository"; }

mtime() { stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null || echo 0; }

human() { # seconds -> 45s / 12m / 2h05m
  local s=$1
  if [ "$s" -lt 60 ]; then printf '%ss' "$s"
  elif [ "$s" -lt 3600 ]; then printf '%sm' $((s / 60))
  else printf '%sh%02dm' $((s / 3600)) $(((s % 3600) / 60)); fi
}

need_run() {
  [ -n "${1:-}" ] || die "missing run dir"
  [ -f "$1/agents.tsv" ] || die "$1 is not a run dir (no agents.tsv; run init first)"
}

# The whole working tree (tracked, plus untracked files .gitignore allows) as a
# tree object, built in a throwaway index so the user's staging area is untouched.
snapshot() {
  local root idx tmp tree
  root=$(repo_root)
  idx=$(cd "$root" && git rev-parse --git-path index)
  case "$idx" in /*) ;; *) idx="$root/$idx" ;; esac
  tmp=$(mktemp "${TMPDIR:-/tmp}/todo-index.XXXXXX") || die "mktemp failed"
  cp "$idx" "$tmp" 2>/dev/null || rm -f "$tmp"
  tree=$(cd "$root" && GIT_INDEX_FILE="$tmp" git add -A >/dev/null 2>&1 &&
    GIT_INDEX_FILE="$tmp" git write-tree)
  local rc=$?
  rm -f "$tmp"
  [ $rc -eq 0 ] && [ -n "$tree" ] || die "snapshot failed"
  printf '%s\n' "$tree"
}

transcript() { # agent id -> its transcript path
  local f
  for f in "$HOME"/.claude/projects/*/*/subagents/agent-"$1".jsonl; do
    [ -f "$f" ] && { printf '%s\n' "$f"; return 0; }
  done
  return 1
}

# The latest agents.tsv row for a task, or empty.
row_for_task() { awk -F'\t' -v t="$2" '$1 == t { r = $0 } END { if (r != "") print r }' "$1/agents.tsv"; }

# Task ids of live agents: each task's latest row, unless its agent is in `ended`.
live_tasks() {
  awk -F'\t' 'FILENAME == ARGV[1] { ended[$1] = 1; next }
    { last[$1] = $2; if (!($1 in seen)) { seen[$1] = 1; order[++n] = $1 } }
    END { for (i = 1; i <= n; i++) { t = order[i]; if (!(last[t] in ended)) print t } }' \
    "$1/ended" "$1/agents.tsv"
}

in_fence() { # path, then footprint entries: is path inside one of them?
  local p=$1 f
  shift
  for f in "$@"; do
    f=${f%/}
    case "$p" in "$f" | "$f"/*) return 0 ;; esac
  done
  return 1
}

# One health line for a row. Columns: task, agent, verdict, idle, running for,
# files changed in the fence, tool calls, last tool call, last beacon line.
health_row() {
  local run=$1 row=$2 now=$3 tree_now=$4 root=$5
  local task agent base started
  task=$(printf '%s' "$row" | cut -f1)
  agent=$(printf '%s' "$row" | cut -f2)
  base=$(printf '%s' "$row" | cut -f3)
  started=$(printf '%s' "$row" | cut -f4)
  local fence=()
  IFS=$'\t' read -r -a fence <<<"$(printf '%s' "$row" | cut -f5-)"

  local verdict idle="-" tools="-" last="" edits="-" beacon=""
  local f
  if f=$(transcript "$agent"); then
    local age summary pending handback loop finished
    age=$((now - $(mtime "$f")))
    idle=$(human "$age")
    summary=$(tail -n 120 "$f" | jq -Rrn --arg root "$root" '
      [inputs | fromjson? | select(.type == "assistant" or .type == "user")] as $m
      | [$m[] | .message.content | if type == "array" then .[] else empty end
          | select(.type == "tool_use")] as $tools
      | (($m | last // {}) | .message.content // []) as $lc
      | ($tools | last // null) as $t
      | [
          (if (($m | last // {}).type == "assistant") and
              ([$lc[]? | select(.type == "tool_use")] | length > 0) then 1 else 0 end),
          (if ($t != null and $t.name == "SubagentHandback") then 1 else 0 end),
          ([$tools[-12:][] | .name + (.input | tostring)] | group_by(.) | map(length) | max // 0),
          (if $t == null then "" else
            ($t.name + " " + (($t.input.file_path // $t.input.command // $t.input.pattern
              // $t.input.path // $t.input.description // "") | tostring
              | split($root + "/") | join("") | split($root) | join(".")
              | sub("^cd \\. *(;|&&) *"; "") | gsub("\\s+"; " ") | .[0:80])) end)
        ] | @tsv' 2>/dev/null)
    pending=$(printf '%s' "$summary" | cut -f1)
    handback=$(printf '%s' "$summary" | cut -f2)
    loop=$(printf '%s' "$summary" | cut -f3)
    last=$(printf '%s' "$summary" | cut -f4-)
    tools=$(grep -c '"type":"tool_use"' "$f" 2>/dev/null)
    finished=$(jq -r '.finished // false' "${f%.jsonl}.meta.json" 2>/dev/null || echo false)
    : "${pending:=0}" "${handback:=0}" "${loop:=0}" "${tools:=0}"

    if [ "$finished" = "true" ] || [ "$handback" = "1" ]; then verdict=finished
    elif [ "$pending" = "1" ]; then
      if [ "$age" -gt "$TOOL_STALL_S" ]; then verdict=hung; else verdict=busy; fi
    elif [ "$loop" -ge "$LOOP_N" ]; then verdict=looping
    elif [ "$age" -gt "$STALL_S" ]; then verdict=stalled
    elif [ "$age" -gt "$QUIET_S" ]; then verdict=quiet
    else verdict=active; fi
  else
    if [ $((now - started)) -gt "$GRACE_S" ]; then verdict=missing; else verdict=starting; fi
  fi

  if [ -n "$tree_now" ] && [ "${#fence[@]}" -gt 0 ]; then
    edits=$(cd "$root" && git diff --name-only "$base" "$tree_now" -- "${fence[@]}" 2>/dev/null | wc -l | tr -d ' ')
  fi
  [ -f "$run/status/$task.log" ] && beacon=$(tail -n 1 "$run/status/$task.log")

  printf '%-6s %-8s %-9s idle %-6s up %-6s edits %-3s tools %-4s | %s | %s\n' \
    "$task" "${agent:0:7}" "$verdict" "$idle" "$(human $((now - started)))" \
    "$edits" "$tools" "$last" "$beacon"
}

cmd_health() {
  local run=${1:-}
  need_run "$run"
  shift
  local root now tree_now tasks task row
  root=$(repo_root)
  now=$(date +%s)
  tree_now=$(snapshot 2>/dev/null || true)
  if [ $# -gt 0 ]; then tasks="$*"; else tasks=$(live_tasks "$run"); fi
  [ -n "$tasks" ] || { echo "no live agents"; return 0; }
  for task in $tasks; do
    row=$(row_for_task "$run" "$task")
    if [ -z "$row" ]; then printf '%-6s not dispatched\n' "$task"; continue; fi
    health_row "$run" "$row" "$now" "$tree_now" "$root"
  done
}

cmd_watch() {
  local run=${1:-} interval=${2:-60}
  need_run "$run"
  local state="$run/.watch-state" next="$run/.watch-next"
  : >"$state"
  while :; do
    local lines live=0
    lines=$(cmd_health "$run")
    : >"$next"
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      case "$line" in "no live agents") continue ;; esac
      local task verdict before
      task=$(printf '%s' "$line" | awk '{print $1}')
      verdict=$(printf '%s' "$line" | awk '{print $3}')
      before=$(awk -v t="$task" '$1 == t { print $2 }' "$state")
      printf '%s %s\n' "$task" "$verdict" >>"$next"
      case "$verdict" in finished) ;; *) live=$((live + 1)) ;; esac
      [ "$verdict" = "$before" ] && continue
      case "$verdict" in
        stalled | hung | looping | missing) printf 'ALERT %s\n' "$line" ;;
        active | busy | quiet)
          case "$before" in stalled | hung | looping | missing) printf 'RECOVERED %s\n' "$line" ;; esac ;;
      esac
    done <<<"$lines"
    mv "$next" "$state"
    if [ "$live" -eq 0 ]; then echo "watch: no live agents left"; return 0; fi
    sleep "$interval"
  done
}

cmd_changed() {
  local run=${1:-} task=${2:-}
  need_run "$run"
  [ -n "$task" ] || die "missing task id"
  local row root base tree_now
  row=$(row_for_task "$run" "$task")
  [ -n "$row" ] || die "$task was not dispatched"
  root=$(repo_root)
  base=$(printf '%s' "$row" | cut -f3)
  local fence=()
  IFS=$'\t' read -r -a fence <<<"$(printf '%s' "$row" | cut -f5-)"
  tree_now=$(snapshot)
  (cd "$root" && git diff --name-status "$base" "$tree_now") | while IFS=$'\t' read -r st p p2; do
    [ -n "${p2:-}" ] && p=$p2
    if in_fence "$p" "${fence[@]}"; then printf 'in   %s %s\n' "$st" "$p"; continue; fi
    local owner
    owner=$(awk -F'\t' -v t="$task" -v p="$p" '$1 != t {
        for (i = 5; i <= NF; i++) { f = $i; sub(/\/$/, "", f)
          if (p == f || index(p, f "/") == 1) { print $1; exit } } }' "$run/agents.tsv")
    printf 'OUT  %s %s%s\n' "$st" "$p" "${owner:+  (fence of $owner)}"
  done
}

cmd_diff() {
  local run=${1:-} task=${2:-}
  need_run "$run"
  [ -n "$task" ] || die "missing task id"
  shift 2
  local row root base tree_now
  row=$(row_for_task "$run" "$task")
  [ -n "$row" ] || die "$task was not dispatched"
  root=$(repo_root)
  base=$(printf '%s' "$row" | cut -f3)
  local fence=()
  IFS=$'\t' read -r -a fence <<<"$(printf '%s' "$row" | cut -f5-)"
  tree_now=$(snapshot)
  cd "$root" && git --no-pager diff "$@" "$base" "$tree_now" -- "${fence[@]}"
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case "$cmd" in
  init)
    [ -n "${1:-}" ] || die "missing parent dir"
    run="$1/todo-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$run/status" && : >"$run/agents.tsv" && : >"$run/ended" || die "cannot create $run"
    printf '%s\n' "$run" ;;
  snapshot) snapshot ;;
  register)
    [ $# -ge 5 ] || die "register <run> <task> <agent> <base> <path>..."
    need_run "$1"
    run=$1 task=$2 agent=$3 base=$4
    shift 4
    { printf '%s\t%s\t%s\t%s' "$task" "$agent" "$base" "$(date +%s)"
      printf '\t%s' "$@"
      printf '\n'; } >>"$run/agents.tsv" ;;
  end)
    need_run "${1:-}"
    [ -n "${2:-}" ] || die "missing agent id"
    printf '%s\n' "$2" >>"$1/ended" ;;
  health) cmd_health "$@" ;;
  watch) cmd_watch "$@" ;;
  changed) cmd_changed "$@" ;;
  diff) cmd_diff "$@" ;;
  procs)
    # Test, check and lint runs only (never dev servers or watchers), shown as the
    # command that matters. A shell wrapper (an agent's Bash call) and the tool it runs
    # appear together; PPID ties them up.
    printf '%-7s %-7s %-12s %s\n' PID PPID ELAPSED COMMAND
    ps -Awwo pid=,ppid=,etime=,command= | awk '
      /todo\.sh/ { next }
      {
        pid = $1; ppid = $2; et = $3; $1 = $2 = $3 = ""; cmd = substr($0, 4); what = ""
        # a build tool or package manager running a test/check/lint target
        if (match(cmd, /(^|[ \/])(make|npm|pnpm|yarn|bun|deno|npx|bunx|go|cargo|dotnet|gradle|gradlew|mvn|mix|swift|flutter|dart|uv|poetry|tox|nox|bundle)( (run|exec|x|-m))? [a-z0-9:_.-]*(test|check|lint|analy[sz]e|typecheck|clippy|vet|spec)[^;&|]*/))
          what = substr(cmd, RSTART, RLENGTH)
        # a test runner, typechecker or linter called directly
        else if (match(cmd, /(^|[ \/])(pytest|jest|vitest|mocha|ava|playwright|cypress|rspec|phpunit|tsc|mypy|pyright|ruff|eslint|biome|golangci-lint|flutter_tester)( [^;&|]*|$)/))
          what = substr(cmd, RSTART, RLENGTH)
        # the Flutter CLI, whose process line names its snapshot rather than "flutter"
        else if (match(cmd, /flutter_tools\.snapshot (test|analyze)[^;&|]*/))
          what = "flutter " substr(cmd, RSTART + 23, RLENGTH - 23)
        sub(/^[ \/]/, "", what)
        if (what != "") printf "%-7s %-7s %-12s %s\n", pid, ppid, et, substr(what, 1, 140)
      }' ;;
  -h | --help | help | "") usage ;;
  *) usage >&2; exit 2 ;;
esac
