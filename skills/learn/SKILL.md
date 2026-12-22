---
name: learn
description: This skill should be used when the user points the agent at a subject and asks for a guide about it - "/learn the report", "/learn <filename>", "/learn this codebase and save to guide.html", "turn this into a guide", "explain this as a tour", "make a learning page for X", "write me an explainer for this". It studies the target and produces a single self-contained HTML guide with a scroll-spy nav, citation hover cards, mermaid diagrams and syntax-highlighted code.
version: 1.1.0
---

# Learn

## Overview

The user points at something. The agent studies it properly, designs a guided tour
of it, and writes that tour into one self-contained HTML file.

The subject can be anything: a document, a source file, a directory, a codebase, an
API spec, a PR, a log, a concept, a URL. The output is always the same artefact - an
editorial explainer page that a newcomer can read end to end.

All the look and behaviour is already solved by the assets in this skill. **Spend the
effort on understanding the subject and designing the route through it**, not on
markup or CSS.

## Invocation

```
/learn <target>
/learn <target> and save to <output.html>
/learn <target> --focus <angle>
```

Resolving the arguments:

- **Target.** A path, a glob, a directory, a URL, or a description of something in
  the conversation ("the report", "what we just built", "this PR"). If genuinely
  ambiguous, ask once, then proceed.
- **Output.** If the user names one, use it exactly. Otherwise default to
  `<target-stem>-guide.html` beside the target, and say where it went.
- **Focus.** Optional angle - "for a new starter", "for reviewers", "just the auth
  story". It changes what is emphasised, never what is true.

## Workflow

### 1. Study

Read the whole target, not a sample. For a directory or codebase, read the entry
points, the types, the configuration and the tests before forming a view. Follow the
references the target makes to things outside itself where they matter.

Do not start writing until the following can be answered without guessing:

- What problem does this exist to solve, and what was wrong before it?
- What are its parts, and what does each part own?
- What is the order of things - what depends on what?
- What are the three or four traps: the things that look right and are not?
- What is genuinely unresolved in it?
- **What does it name but not contain?** List the tickets, stories, specs, sibling
  documents and standards the target leans on. Each becomes a citation, so read
  enough of each to write two or three honest sentences about it.

Use a subagent for wide exploration if the target is large. Do not use it for the
writing.

### 2. Design the route

Plan the sections before writing any HTML. Read `references/authoring.md` for how to
structure, title and pitch them. Sketch the section list as a short plan and show it
to the user if the subject is large or the angle is unclear.

### 3. Draft

```bash
cp ~/.claude/skills/learn/assets/template.html <output-stem>.src.html
```

Fill the working copy in. Read `references/components.md` for the component set and
copy the markup from there. Constraints the build depends on:

- Each `<section>` opening tag on one line, carrying `id="..."` and
  `data-nav="Label"`.
- `sec-num` values run `01`, `02`, `03` in document order.
- Leave `<!-- @autonav -->`, `/* @inject styles.css */` and `// @inject scripts.js`
  exactly where they are. The nav is generated, so never hand-write nav links.
- Every reference to something the guide names but does not contain is wrapped as
  `<a class="cite" data-cite="key">` with an entry in the `#citations` block. Fill
  the block in or delete it; do not leave its placeholders.
- Escape `<`, `>` and `&` inside code blocks as `&lt;` `&gt;` `&amp;`.
- Replace every `{{PLACEHOLDER}}`.

### 4. Build

```bash
~/.claude/skills/learn/scripts/build.sh <output-stem>.src.html <output.html>
```

This inlines the stylesheet and the script, generates the nav from the sections, and
validates: unfilled placeholders, nav and section agreement, section numbering,
unescaped markup in code blocks, unbalanced mermaid blocks, citation data and the
references that depend on it, and any local file reference that would break
self-containment.

Fix every error and re-run. Re-run the build after each edit to the `.src.html`;
never hand-edit the built output.

### 5. Verify

- `--check` passes with zero errors.
- Read the built file back and confirm the content is right, not just well-formed.
- Every citation card says something a reader could not get from the reference text
  alone, and every `url` resolves.
- If browser verification is wanted, **ask first** (per the global browser-testing
  rule), then open the file and check that the diagrams rendered, the code is
  highlighted, the nav highlight tracks the scroll, and a citation inside a table
  opens its card without being clipped.

Leave both files in place: the `.src.html` so the guide can be revised, and the
built `.html` as the deliverable. Mention both in the summary.

## What the output is

One HTML file. Opening it needs nothing but a browser and a network connection for
the fonts, highlight.js and mermaid CDNs. No local assets, no build step, no server.
Without a network it still reads: the fonts fall back, code shows unhighlighted, and
diagrams show their source as plain text.

Built in:

- **Scroll-spy nav.** The section in view lights up and a gradient highlight slides
  between nav items as the reader scrolls, with the active item recentred when the
  nav overflows. The highlight doubles as a per-section progress bar, filling
  across the active tab until the next section's header arrives.
- **Citation hover cards.** A reference to a ticket, story, spec or sibling document
  opens a card with its title, status and a short explanation, plus a link to the
  source. Works on hover and on keyboard focus, and cannot be clipped by the table
  or callout it sits in.
- Scroll progress bar, syntax highlighting, themed mermaid diagrams, responsive
  layout, reduced-motion and print handling.

## Files

| Path | What it is |
| --- | --- |
| `assets/template.html` | The skeleton to copy and fill |
| `assets/styles.css` | The whole stylesheet, inlined at build time |
| `assets/scripts.js` | Scroll spy, progress, citation cards, highlight.js and mermaid init |
| `references/components.md` | Copy-paste markup for every component |
| `references/authoring.md` | How to structure, title and pitch the guide |
| `scripts/build.sh` | Inline, generate the nav, validate |

## Rules

1. **Accuracy first.** Everything in the guide must be traceable to the target. No
   invented numbers, paths, names or behaviours. Where the source is uncertain, the
   guide says so.
2. **A tour, not a summary.** Sections build on each other and teach. A reformatted
   table of contents is a failure.
3. **Cite what you point at.** Anything the guide names but does not contain - a
   ticket, story, spec, sibling document or standard - is a citation, on every
   mention, carrying enough context that the reader need not leave the page.
4. **Use the component set.** Do not invent classes or write inline styles - they
   will render unstyled. If something is missing, use the nearest component.
5. **Never hand-edit the built file.** Edit the `.src.html` and rebuild.
6. **Do not touch the user's other files.** The guide is new output; it does not
   modify the subject.
