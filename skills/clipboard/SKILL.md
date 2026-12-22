---
name: clipboard
description: This skill should be used when the user asks to "read the clipboard", "get clipboard contents", "what's on my clipboard", "copy this to clipboard", "write to clipboard", "paste an image from the clipboard", "grab the image I copied", says just "copy" with no other instructions (produce a markdown report of the current conversation and copy it), or otherwise wants the agent to exchange real text or image data with the system clipboard.
version: 1.1.0
---

# Clipboard

## Overview

This skill lets the agent read from and write to the **real system clipboard** using a
bundled script. It enables two directions of data exchange:

- **Clipboard → Agent**: a user copies text or an image, then asks the agent to use it.
- **Agent → Clipboard**: the agent places text or an image onto the clipboard for the
  user to paste elsewhere.

Both **text** and **image** data are supported.

## When This Skill Applies

Activate this skill when the user wants to:

- Read text they've copied ("use what's on my clipboard", "read the clipboard").
- Read an image they've copied ("grab the screenshot I just copied", "the image is on my
  clipboard").
- Put text onto the clipboard ("copy this to my clipboard").
- Put an image file onto the clipboard ("copy this image so I can paste it").
- Check what's currently on the clipboard.
- Say just **"copy"** with no other instructions — generate a markdown report of the
  current conversation thread and copy the raw markdown to the clipboard (see
  [Bare "copy": Conversation Report](#bare-copy-conversation-report)).

## The Script

All operations go through one script:

```
scripts/clipboard.sh <command> [args]
```

Resolve its absolute path from this skill's directory before running (it may be under
`~/.claude/skills/clipboard/scripts/clipboard.sh`).

### Commands

| Command               | Purpose                                                                   |
| --------------------- | ------------------------------------------------------------------------- |
| `read-text`           | Print clipboard text to stdout.                                           |
| `write-text [TEXT]`   | Write `TEXT` (or stdin if omitted) to the clipboard.                      |
| `read-image OUT_FILE` | Save the clipboard image to `OUT_FILE` (always PNG).                      |
| `write-image IN_FILE` | Put the image file `IN_FILE` onto the clipboard.                          |
| `info`                | Report clipboard content type: `text`, `image`, `image+text`, or `empty`. |

### Exit codes

- `0` success
- `1` usage / argument error
- `2` no matching content on clipboard (e.g. `read-image` when no image is present)
- `3` unsupported platform or missing dependency

## Usage Patterns

### Read text the user copied

```bash
scripts/clipboard.sh read-text
```

Capture stdout and use it as the provided content.

### Write text to the clipboard

Prefer stdin for multi-line or special-character content to avoid shell quoting issues:

```bash
scripts/clipboard.sh write-text <<'EOF'
multi-line
content here
EOF
```

Or pass inline for short strings:

```bash
scripts/clipboard.sh write-text "hello world"
```

### Read an image the user copied

Always check first, then save to a temp file and view it:

```bash
scripts/clipboard.sh info                       # confirm an image is present
scripts/clipboard.sh read-image /tmp/clip.png   # exits 2 if no image
```

Then view `/tmp/clip.png` with the image-viewing tool to analyse it.

### Write an image file to the clipboard

```bash
scripts/clipboard.sh write-image /path/to/image.png
```

Any format the OS understands (PNG, JPEG, GIF, etc.) is accepted; on macOS it is
normalised so downstream apps can paste it.

## Bare "copy": Conversation Report

When the user says just **"copy"** (or "copy that", "copy this") with **no other
instructions and no explicit content to copy**, treat it as a request to capture the
current conversation as a report:

1. Compose a **markdown report** summarising the current conversation thread. Include the
   following sections (omit any that genuinely do not apply):
   - `# <Concise title>` — a short title describing the topic.
   - `## Findings` — the key discoveries or outcomes.
   - `## Evidence` — supporting facts, file references, command output, or code snippets
     that back up the findings.
   - `## Details` — relevant context, decisions made, and how things work.
   - `## Conclusions` — the overall takeaway.
   - `## Suggested Next Steps` — actionable follow-ups.
2. Write the **raw markdown text** to the clipboard using stdin to avoid quoting issues:

   ```bash
   scripts/clipboard.sh write-text <<'EOF'
   # <report title>

   ## Findings
   ...
   EOF
   ```

3. Confirm success from the script's exit code and briefly tell the user the report was
   copied. Do not paste the full report back into the chat unless asked — a short summary
   of what was copied is enough.

Notes:

- Copy the **raw markdown** (the literal `#`, `##`, `-`, backticks, etc.), not rendered
  text.
- This behaviour only applies when "copy" stands alone. If the user says "copy this to
  the clipboard" while pointing at specific content, or gives any other instruction, use
  the normal `write-text` / `write-image` patterns instead.
- Do not include secrets or sensitive data surfaced during the conversation in the
  report.

## Recommended Workflow

1. Run `info` when unsure what's on the clipboard.
2. For images: `read-image` to a temp path, then view the file.
3. For text: `read-text` and use stdout directly.
4. When writing, confirm success via the script's exit code and printed message.

## Implementation Notes

- **macOS** (primary, zero dependencies): text via `pbpaste`/`pbcopy`; images via the
  native AppKit `NSPasteboard` bridge through `osascript` (JavaScript for Automation).
  Clipboard images are exported as PNG even when stored internally as TIFF.
- **Linux**: requires `wl-clipboard` (Wayland) or `xclip` (X11). The script auto-detects
  which is available.
- Windows is not supported by the script; text can be handled manually via PowerShell
  `Get-Clipboard` / `Set-Clipboard` if needed.

## Troubleshooting

- **`no image on clipboard` (exit 2)**: the clipboard holds text or is empty. Run `info`
  to confirm, and ask the user to re-copy the image.
- **`no clipboard tool found` (exit 3, Linux)**: install `wl-clipboard` or `xclip`.
- **`unsupported platform` (exit 3)**: the OS is neither macOS nor Linux.
- **Permission prompt on macOS**: the first `osascript` run may request Automation
  permission; the user should approve it.
- Do not log or print clipboard contents that may contain sensitive data unless the user
  asked to see it.
