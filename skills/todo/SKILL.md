---
name: todo
description: This skill should be used when the user invokes "/todo" or gives the agent a list of issues, bugs, fixes or tasks to work through ("here's a list of issues", "fix these", "work through this list", "todo list"). It plans the list into fixed phases of tasks, shows the plan, dispatches each task to a subagent on a model matched to its complexity, monitors every agent's health, verifies the results and reports back per item. While a /todo run is in progress it also answers "status", "progress?" or "how's it going" with a table of phases, tasks and their state.
version: 3.1.0
---

# TODO

Take the user's list and get every item done with subagents. You are the orchestrator:
you plan, brief, dispatch, monitor, talk to the agents, verify and report. Subagents do
the work.

The work runs in **phases**. A phase is a set of tasks that can run at the same time.
Phases run in order, and each one starts only when the previous phase is finished and its
gate is clean. The plan is decided once, up front, by the rules in step 2, so the same
list always gives the same plan. It changes only through an announced re-plan (step 5).

This skill names no language, framework or build tool. Every rule and command it needs
comes from the project itself (step 1).

**The helper.** `scripts/todo.sh` in this skill's directory keeps the run's state, takes
working-tree snapshots and reports agent health. It needs `git`, `jq` and bash 3.2 or
later. Every command is bounded (file tails and local git only), so a check cannot hang.
Don't rely on `timeout`, because macOS doesn't ship it. Below, `$T` stands for the
helper's absolute path and `$run` for the run directory that `$T init` prints. `$T help`
lists the commands.

## 1. Read the project, then the list

**The project.** Read how this project wants work done: its agent instructions
(`CLAUDE.md` or `AGENTS.md` at the root, nested ones in the areas the items touch,
`CONTRIBUTING.md`), the user's own instructions, and its build files (`Makefile`,
`package.json` scripts, `pyproject.toml`, `Cargo.toml`, `go.mod`, CI config) for the
commands. Collect these, in about a dozen lines, for the ledger's **Project** section
(step 3):

- **Rules**: what every agent must follow. Quote the hard rules verbatim: places never
  to touch, things never to run, type and style rules, and UI or design-system rules
  (such as reusing existing components before building new ones).
- **Narrow checks**: how to check one change. The analyzer, typechecker or linter on
  given paths, and how to run a single test file.
- **Phase gate**: the fastest check of the whole project that doesn't run the test suite
  (analyze, typecheck or lint).
- **Final gates**: the project's definition of done, per area ("work is done when X and
  Y pass; when Z is touched, W too"). If the project doesn't state one, use its lint,
  typecheck and test commands.
- **Hotspots**: files that many changes pass through. Manifests and lockfiles, barrel or
  index files, routers, shared types and models, schemas and migrations, string tables,
  dependency wiring, CI config, plus any the project names.
- **Hands off**: processes the user runs (dev servers, watchers, databases), which
  agents must never start or stop.

**The list.**
- Split the input into discrete items, whatever its form (numbered, bullets, prose,
  pasted logs, screenshots). Give each item an id in the user's order: `T1`, `T2`, ...
  Keep the user's wording. Never merge items.
- Classify each item: **fix** (bug), **change** (feature or behaviour), **docs**,
  **investigate** (a question: the answer is a report, not a code change), **chore**.
- For each item, take a quick look (grep, glob, read the likely files; a few tool calls,
  no deep dives) to estimate its **footprint**: the repo-relative files and directories
  it will touch.
- If an item is too ambiguous to do safely, collect the questions and ask them all
  **once**, up front, with `AskUserQuestion`. For anything with a sensible default, pick
  the default, record the assumption in the plan and move on. Don't ask about the plan
  itself.

## 2. Plan the phases and tasks

Apply these rules in order.

**A. Items become tasks.** A task is one agent's job: one coherent change that the agent
can make and verify on its own, normally in one area (server, client data and models,
UI, shared components, docs). Most items are one task with the item's id. Split an item
into lettered tasks (`T1a`, `T1b`, `T1c`) when it spans areas that build on each other
(server schema, then client model, then UI), or when it is too big for one agent to
finish and verify. Split only along what the item itself contains, and say why you split
it.

Record for each task: id, a short title (at most six words, in the user's terms), kind,
model (rule E), footprint, and **needs**: the tasks whose result it uses.

**B. Dependencies.** Task B needs task A when B uses something A creates or changes: a
field, a type, a route, a migration, a shared component. Lettered tasks of one item
usually chain this way. A change that many files build on (a schema, a shared type, a
shared UI component) is its own task, never bundled into a feature task that uses it.

**C. Phases.**
1. **Green base.** A task that fixes a broken build or failing tests goes in phase 1, on
   its own, because every other task needs a green base. Without one, the next rule
   starts at phase 1.
2. Every other task goes in the phase after the latest phase among the tasks it needs. A
   task that needs nothing goes in the first phase available to it.
3. **Collisions inside a phase.** Two tasks in the same phase whose footprints overlap
   cannot run at the same time. That includes the project's hotspots (step 1). The later
   task in the user's order gets `after: <earlier id>`: it stays in the phase and starts
   when the earlier task is done. If you are unsure whether two footprints overlap, treat
   them as overlapping. A wrong parallel split costs more than a slower run.
4. Name each phase in a few words for what it delivers ("Attachments foundations").

**D. Order.** Inside each phase, keep the user's order. Rules C1 and C2 are the only
reasons to move a task. Note each move and its reason.

**E. Model.** Go one tier up whenever you are unsure.
- **opus**: complex or open-ended work. Design decisions, cross-cutting changes, subtle
  bugs with unknown causes, anything touching data sync, auth, permissions or migrations,
  rendering or performance, and `investigate` tasks.
- **sonnet**: work with a clear scope. A known bug in a known place, a feature that
  follows an existing pattern, tests for existing code.
- **haiku**: routine mechanical work. Typos, copy and label changes, docs edits, renames
  with no logic change, config value tweaks.

At most **4 agents run at once**. A phase with more ready tasks queues the rest in plan
order.

## 3. Start the run and show the plan

1. `run=$($T init <this session's scratchpad or temp directory>)`.
2. Write `$run/ledger.md`. The ledger is the run's source of truth. Update it on every
   state change (dispatch, finish, check, retry, re-plan, question). After a context
   compaction, read it before doing anything else.

   ```markdown
   # /todo run · <date time>
   Run dir: <run>
   ## Project
   Rules: <verbatim, hard rules first>
   Narrow checks: <commands> · Phase gate: <command> · Final gates: <per area>
   Hotspots: <files> · Hands off: <processes>
   ## Items (verbatim)
   - T1: <the user's words>
   ## Plan
   | Phase | Id | Title | Kind | Model | Needs / after | Footprint | State | Agent | Tries |
   ## Log
   - 14:05 plan shown
   - 14:06 ▶ T1a a582f00
   ```
3. **Send the plan as a message of its own before the first `Agent` call**, in this shape.
   Then dispatch phase 1 straight away. Don't wait for approval unless step 1 asked
   questions.

   ```
   Plan: 4 items → 6 tasks in 3 phases

   Phase 1 · Attachments foundations
     T1a  Attachments: API and schema   change · opus    server/db/, server/routes/files.ts
     T1b  Attachments: client model     change · opus    app/src/models/
   Phase 2 · Views and editor
     T2   Attachment list view          change · sonnet  app/src/views/attachments/
     T1c  Upload button in editor       change · opus    app/src/editor/
     T3   Image previews                change · sonnet  after T1c: both touch editor/toolbar.tsx
     T4   Drag files onto notes         change · opus    app/src/notes/drop/
   Phase 3 · Docs
     T5   Attachments docs              docs · haiku     docs/attachments.md

   Split: T1 → T1a server, T1b client model, T1c editor (each builds on the one before)
   Assumptions: T4: "notes" means the notes list, not the note editor
   Moved: none
   ```

## 4. Brief each subagent

A subagent knows only its prompt. Every brief is self-contained and includes:

1. **The task**: the user's wording verbatim, your reading of it, any assumption, and, for
   a lettered task, what its sibling tasks do and which of them are already done.
2. **Where to start**: the files and functions your quick look found, and what you ruled
   out.
3. **Scope fence**: "Only change files inside: <footprint>. Do not edit <footprints of
   agents running at the same time>. If the work needs files outside this list, stop and
   report BLOCKED instead of editing them."
4. **Rules**, stated explicitly:
   - Read <the project's instruction files from step 1> before you start.
   - The project's rules from the ledger, verbatim, with the hard "never" rules first.
     For UI work, put the project's design-system rule near the top of the brief.
   - Do not commit, push, stash, reset or check out other branches. Do not start or stop
     dev servers, watchers or databases, and do no browser testing unless the brief asks
     for it.
   - Verify narrowly, with the project's narrow checks on the changed paths and only the
     tests related to the change. Don't run the full suites, because other agents share
     this working tree. The orchestrator runs the gates.
5. **Progress beacon**: "At each change of stage, append one line to
   `<run>/status/<id>.log`:
   `echo "$(date +%H:%M:%S) <stage> <what>" >> <run>/status/<id>.log`. Stages: `reading`,
   `editing`, `testing`, `fixing`, `blocked`, `done`. Keep `<what>` to a few plain words,
   for example `editing the upload button and its test`."
6. **Messages**: "The orchestrator may message you. Do what it asks. When it asks for
   your status, append a beacon line, then carry on."
7. **Report format**. The first line is exactly one of `DONE`, `PARTIAL: <what is
   missing>`, `BLOCKED: <why>` or `FAILED: <why>`. Then: what changed (files, and a
   one-line reason for each), how it was verified (commands and results), anything left
   undone or uncertain, and any follow-up it noticed outside its scope. For `investigate`
   tasks: the findings, the evidence (`file:line`) and a recommended fix.

Use `subagent_type: general-purpose` for tasks that change files, and `Explore` for
`investigate` tasks that only need reading. Pass the model with the `model` parameter.
Start the `description` with the task id, for example `T1c Upload button in editor`. It
labels the agent's transcript.

**Worktrees.** Run every agent in the shared working tree, with no isolation, by
default. A `worktree` branches from HEAD, so it would leave out the user's uncommitted
changes. Use `isolation: "worktree"` only when `git status` is clean, and then merge each
result back yourself.

## 5. Run the phases

**Dispatching a task.**
1. `base=$($T snapshot)`: the working tree right now, so the task's own changes can be
   told apart later, even in a tree full of uncommitted work.
2. Call `Agent` (step 4). Agents run in the background, and the result gives the agent
   id.
3. `$T register "$run" <id> <agent id> "$base" <footprint paths...>`.
4. Update the ledger and print the task's start line.

**The phase loop.**
- Print the phase's start line. Start every task in the phase whose `after` is
  satisfied, up to 4 running at once. Start the rest in plan order as slots free up.
- When an agent finishes: `$T end "$run" <agent id>`, check the task (step 8), print its
  end line, update the ledger, and start whatever is now unblocked.
- The phase is finished when each of its tasks is ✅, ❌ or ⏭. Then run the **phase
  gate** from step 1, with no agent running. Fix errors in files that the phase changed
  before the next phase starts, through a subagent if the fix is not trivial. Errors only
  in files that no task touched were there before the run: note them for the report and
  carry on. Skip the gate for a phase that changed only docs.

**Progress output.** Print only these lines, as they happen:

```
▶ Phase 1 · Attachments foundations (2 tasks)
  ▶ T1a Attachments: API and schema · opus
  ▶ T1b Attachments: client model · opus
  ✅ T1a Attachments: API and schema · 5 files, 12 tests pass
  ✅ T1b Attachments: client model · 4 files, typecheck clean
✔ Phase 1 done · gate clean
▶ Phase 2 · Views and editor (4 tasks)
  ▶ T2 Attachment list view · sonnet
  🔁 T4 Drag files onto notes · retry on opus: drop tests broke
  ❌ T4 Drag files onto notes · failed twice: <reason>
  ⏭ T6 Drop previews · blocked by T4
```

Add a line only for something the user should know about now: a stall you acted on, a
re-plan, or a question.

**Failures.** A task that fails or comes back `PARTIAL` is retried once, with what was
learned, one model tier up (🔁). If it fails again, mark it ❌ and carry on. Tasks that
need it are ⏭ blocked, and the other tasks still run.

**Re-plans.** The plan changes only when:
- an agent reports that it needs files outside its fence,
- a failure blocks other tasks, or
- the user adds an item mid-run.

Apply the step 2 rules to the changed part, print one line (`Re-plan: T4 moves to phase
3 after T2: it needs views/attachments/list.tsx`), and record it in the ledger.

## 6. Monitor and talk to the agents

Know every running agent's health at all times. Never just wait for completion notices.

**Health.** `$T health "$run"` prints one line per live agent:

```
T1c    a3cfaa2  busy      idle 40s    up 14m    edits 3   tools 185  | Bash npm test -- editor/upload | 14:02:11 testing the upload button
```

The line gives the verdict; how long since the transcript was written (`idle`); how
long since dispatch (`up`); files changed inside the fence since dispatch (`edits`); the
tool calls so far; the latest tool call; and the latest beacon line. It takes under a
second.

| Verdict | Meaning | Action |
|---|---|---|
| `active` | wrote to its transcript in the last 5 min | none |
| `busy` | inside one tool call (tests, a check, a build) for under 15 min | none |
| `quiet` | 5 to 10 min with no transcript write, not in a tool | none yet: long outputs take minutes |
| `stalled` | over 10 min with no transcript write | probe |
| `hung` | one tool call running over 15 min | check `$T procs`, then probe |
| `looping` | the same call 3+ times in its last 12 | message it with the loop you see |
| `missing` | no transcript 2 min after dispatch | check the spawn result, re-dispatch |
| `starting` | dispatched under 2 min ago, no transcript yet | none |
| `finished` | handed back its report | wait for the completion notice, then check |

**Watch.** After dispatching, if no watch is armed, start `Monitor` with the command
`$T watch "$run" 60`, the description `/todo agent health`, and `timeout_ms: 1800000`.
It prints `ALERT <health line>` when an agent turns `stalled`, `hung`, `looping` or
`missing`, and `RECOVERED <health line>` when it comes back. It exits by itself when no
agent is live. Re-arm it on expiry while agents still run. Also run `$T health "$run"` on
every completion notice and every user message during the run.

**Escalation**, in order:
1. **Probe.** `SendMessage` to the agent id: "Orchestrator check-in: your transcript has
   been quiet for <n> min. Append a status line to <beacon path> saying what you are
   doing and whether you are blocked, then carry on. If you are repeating a step that
   isn't working, change approach or end with BLOCKED." An agent reads messages at its
   next tool round, so an agent inside a hung command sees the probe only when the
   command returns.
2. **Hung command.** `$T procs` lists running test, check and lint processes with their
   elapsed time and parent pid. Kill one, by pid, only when its command matches the
   agent's pending call (the latest-tool column of its health line). That hands control
   back to the agent with an error it can act on. Never kill anything on the hands-off
   list (step 1): dev servers, watchers, databases or other processes the user runs. A
   process with parent pid 1 that is hours or days old is an orphan from an earlier run:
   mention it in the report, don't kill it.
3. **Stop and re-dispatch.** If nothing changes within 5 min of the probe (the idle time
   keeps growing and there is no new beacon line), `TaskStop` the agent and run
   `$T end "$run" <agent id>`. Run `$T changed "$run" <id>` to see what it already did,
   then re-dispatch with a sharper brief that says what the transcript showed and what is
   already in the tree. That counts as an attempt.

**Talking to agents.**
- From you to an agent: `SendMessage` with its agent id, for probes, review feedback and
  answers to `BLOCKED` reports. A finished agent resumes from its transcript when
  messaged, with its context intact. Prefer that to a fresh agent for follow-ups on the
  same task.
- From an agent to you: its beacon file (read on every health check) and the first line
  of its report.
- On `BLOCKED`: answer from the plan or the codebase if you can, and send the answer back
  to the same agent. If it needs the user, mark the task 🙋, ask the user once, and keep
  the other tasks going in the meantime.

Report health from what the files show, never from guesses.

## 7. Status on request

During a run, a message such as "status", "progress?", "how's it going", "where are we"
or "update?" is a request for status, not a new list. Answer it like this, and don't
pause the run:

1. Run `$T health "$run"` first. Answer from fresh facts, not from memory.
2. One line: which phase is underway, and the health of the running agents as the check
   shows it. For example: "Phase 2 of 3 is underway. All three agents wrote to their
   transcripts within the last minute, so none has stalled." Or: "T4 has been quiet for
   11 min, so I've asked it for a status line."
3. The table, with every task in plan order:

   | Phase | Id | Item | State |
   |---|---|---|---|
   | 1 · Attachments foundations | T1a | Attachments: API and schema | ✅ done and checked |
   | | T1b | Attachments: client model | ✅ done and checked |
   | 2 · Views and editor | T2 | Attachment list view | 🔄 Editing the list view and its tests |
   | | T1c | Upload button in editor | 🔄 Reading the code, no edits yet |
   | | T3 | Image previews | ⏳ Starts after T1c |
   | 3 · Docs | T5 | Attachments docs | ⏳ Waits for phase 2 |

   State vocabulary:
   - ✅ done and checked
   - 🔎 checking its diff
   - 🔄 what it is doing now, in plain words built from the beacon, the latest tool call
     and the edit count: "Reading the code, no edits yet", "Editing the upload button and
     its test (3 files so far)", "Running its tests". No tool names or long paths.
   - ⚠️ what is wrong and what you did: "quiet 12 min, asked for status", "stuck in a
     test run, stopped it"
   - 🔁 retrying on opus (attempt 2)
   - 🙋 needs your answer: <the question>
   - ⏳ Starts after T1c / Waits for phase 2 / Queued: 4 agents running
   - ❌ failed: <the reason in a few words>
   - ⏭ blocked by T4
4. After the table, add only questions waiting for the user, or a re-plan made since the
   last update. Nothing else.

For a question about one task ("what's T4 doing?"), answer from its health line in plain
words, with its last three beacon lines.

## 8. Check each task before marking it done

Before you mark a task ✅:
- `$T changed "$run" <id>` lists every path changed since the task was dispatched, `in`
  or `OUT` of its fence. An `OUT` path must belong to a task that ran at the same time
  (the helper names whose fence it is in). Edits from outside the run (the user, or
  another session in the same tree) also show as `OUT`. Search the agent's transcript
  for the path to tell them apart. An `OUT` path that the agent edited is a fence
  breach: review it, and send it back if it is wrong.
- `$T diff "$run" <id>` (add `--stat` for a summary) shows only this task's changes.
  Confirm that they do what the task asked and keep to the project's rules.
- Confirm that the agent's reported verification actually ran and passed.
- If the diff is wrong or incomplete, send it back with specific feedback to the same
  agent through `SendMessage` (state 🔎 back to 🔄), or to a fresh agent if its context
  no longer helps.

## 9. Final gates

When every phase is done and nothing is running, run the project's final gates (step 1)
once, for the areas that were touched. Fix any failures, through a subagent if the fix is
not trivial, and run the gates again until they are clean. Record any failure you could
not fix in the report, with its output. Never say it passed.

## 10. Report

```
| Phase | Id | Item | Result | Model | Summary |
|-------|----|------|--------|-------|---------|
| 1     | T1a | ... | ✅ | opus   | Added X in `file:line`; test Y |
| 2     | T4  | ... | ❌ | opus   | Failed twice: <reason> |
| 2     | T6  | ... | ⏭ | -      | Blocked by T4 |
```

Then:
- **Gates**: each command and its result, including failures that were there before the
  run.
- **Issues reported by subagents**: problems, uncertainties and out-of-scope follow-ups.
  Offer the follow-ups as separate tasks; don't do them now.
- **QA for the user**: for user-visible changes, acceptance steps the user can run
  themselves (where to go, what to do, what to expect), following any QA steps the
  project's instructions describe. Don't run browser or end-to-end tests yourself unless
  the user asked for that.
- The ledger's path, and any orphaned processes `procs` found.
- Follow the user's own end-of-task instructions, such as offering to restart a dev
  server.
- Don't commit unless the user's instructions say when to.
