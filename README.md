# skills

Claude Code skills, kept here so they can be copied into an install location.

| Skill | What it does |
|---|---|
| `bell` | Plays a bell or beep, for example when a long task finishes |
| `clipboard` | Reads and writes the system clipboard; a bare "copy" copies a report of the conversation |
| `learn` | Turns a subject (a file, a codebase, a report) into a self-contained HTML guide |
| `todo` | Plans a list of issues into phases of tasks, runs them on subagents, monitors them and reports status |

## Install

```sh
./install.sh                          # all skills into ~/.claude/skills (every project)
./install.sh todo bell                # only some
./install.sh --to ~/dev/app/.claude/skills   # one project only
```

Or copy a folder from `skills/` into `~/.claude/skills/` by hand. Start a new Claude Code
session to pick up new or changed skills.

`todo` works in any git repository. It takes each project's rules, checks and definition
of done from the project itself (`CLAUDE.md` or `AGENTS.md`, plus the build files), so it
names no language or build tool. Its helper, `skills/todo/scripts/todo.sh`, needs `git`,
`jq` and bash 3.2 or later.
