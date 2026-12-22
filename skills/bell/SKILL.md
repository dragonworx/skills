---
name: bell
description: This skill should be used when the user asks the agent to "ring a bell", "ring a bell when done", "beep when finished", "make a sound when complete", "notify me with a sound", "alert me when you're done", "ping me when done", or otherwise wants an audible bell/beep tone played to get their attention (e.g. after a long-running task finishes or when the agent needs the user to return).
version: 1.0.0
---

# Bell

## Overview

This skill lets the agent play an **audible bell tone** through the system's speakers to
get the user's attention. It is useful for hands-off workflows where the user has stepped
away and wants a sound when the agent needs them — for example when a long-running task
finishes, when input is required, or when the agent has a question.

## When This Skill Applies

Activate this skill when the user wants an audible alert, for example:

- "Ring a bell when you're done."
- "Beep when the build finishes."
- "Make a sound when you need me."
- "Alert me when this is complete."
- "Notify me with a tone when you have a question."
- "Ping me when done."

When a user asks for this, remember the request for the rest of the conversation and ring
the bell at the moment described (e.g. on completion, or whenever input is needed), then
continue with your normal text response.

## The Script

All bell operations go through one script:

```
scripts/bell.sh [count]
```

Resolve its absolute path from this skill's directory before running (it will typically be
`~/.claude/skills/bell/scripts/bell.sh`).

### Arguments

| Argument | Purpose                                                             |
| -------- | ------------------------------------------------------------------- |
| `count`  | Optional. Number of times to ring the bell (default `1`, max `10`). |

### Behaviour

The script tries the most reliable system beep available and falls back gracefully:

- **macOS** — `afplay` on a built-in system sound (e.g. `Glass.aiff`), falling back to
  `osascript -e 'beep'`, then the terminal bell (`\a`).
- **Linux** — `paplay`/`aplay` on a system sound if present, `tput bel`, then the
  terminal bell (`\a`).
- **Any platform** — always emits the terminal bell character as a last resort.

### Exit codes

- `0` a bell was played (or the terminal bell was emitted)
- `1` usage / argument error

## Usage

Run the script when it's time to alert the user:

```bash
~/.claude/skills/bell/scripts/bell.sh        # ring once
~/.claude/skills/bell/scripts/bell.sh 3      # ring three times
```

After ringing, continue with your normal response — briefly mention that you rang the bell
if it helps the user understand the alert.
