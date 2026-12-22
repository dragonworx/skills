# Authoring a guide

The template and stylesheet decide how it looks. This decides whether it is worth
reading.

## The job

Turn a subject into a **tour**: a route through it that someone unfamiliar can walk
end to end, arriving able to reason about it rather than just recite it. Not a
summary, not a reformat of the source, not a table of contents with prose between
the entries.

The test: could a competent person who has never seen the subject read this once and
then hold a sensible conversation about it? If the guide only makes sense to someone
who already knows the material, it has failed.

## Structure

Eight to twelve sections. Fewer than six and the subject was not big enough to need
a tour. More than fourteen and the nav stops being navigable.

Order them so each one is readable with only what came before it:

1. **What this is and why it exists.** The problem, stated before the solution.
2. **The shape of it.** The big picture, usually a diagram plus three or four cards.
   The reader should be able to stop here and still have got something.
3. **Sections 3 to N-2: the substance.** One idea each. Order by dependency, not by
   the order the source file happened to present things.
4. **How you work with it.** Running it, extending it, the common change.
5. **What is settled and what is not.** Honest open questions, risks, sharp edges.

Two things that consistently earn their place:

- A **vocabulary** section, early, if the subject has terms that look alike. Most
  confusion in technical material is four similarly named things.
- A **traps** thread running through: the thing that looks right and is not. These
  are what a reader remembers, and they are what the source usually buries.

## Section titles

A claim, not a noun phrase. The title should survive being read on its own.

- "Three stages, three jobs" over "Architecture"
- "The fan-out, in four waves" over "Data fetching"
- "What is settled, and what is not" over "Open questions"

`data-nav` gets the noun: "Architecture", "Fan-out", "Risks". One or two words.

## Voice

- Plain, direct, confident. Short sentences. Active voice.
- Explain the **why** before the what. "A boolean success flag cannot describe what
  happens out there" earns the type definition that follows it.
- Use concrete numbers and real names from the source. "Four backends, five scopes"
  beats "several systems".
- One analogy per guide, at most, and only where an abstraction genuinely has no
  everyday equivalent. Two analogies is a crutch.
- Australian English. No em dashes, use a hyphen or split the sentence.
- Never open a section with "In this section we will".

## Accuracy is the constraint

The guide is only useful if it is true. Everything in it must be traceable to the
source.

- **Do not invent.** No made-up numbers, file paths, function names, versions or
  behaviours. If the source does not say, the guide does not either.
- **Do not smooth over gaps.** If the source is uncertain, say so in the guide.
  A "what is not settled" section is a feature.
- **Quote code verbatim** where it is short enough. Trim to the interesting lines
  rather than paraphrasing into something that was never written.
- **Check the numbers.** Every stat in the hero should be countable from the source.
- **Flag your own inferences.** If the guide draws a conclusion the source does not
  state, either mark it as an inference or drop it.

## Cite what you point at

A guide that says "blocked by Story 13" and stops there has handed the reader a
dead end. Every named thing the guide refers to but does not contain - a ticket, a
story, an RFC, a spec, a sibling document, a PR - gets a citation, so the context
arrives on hover instead of sending the reader away.

- Wrap it: `<a class="cite" data-cite="story-13">Story 13</a>`, and add the entry to
  the `#citations` block. The full component is in `components.md`.
- **Cite every mention, not just the first.** Readers land mid-page and scan.
- The card answers "what is this and why does it matter here" in two or three
  sentences. It is not an abstract of the source, and it is not a link with
  decoration.
- Go looking for the source before writing the entry. A citation that paraphrases a
  document nobody opened is the same invented content as a made-up number.
- If a reference genuinely has no detail available, say that in the card rather
  than padding it.

## Density

Each section should do at least two of these, and rarely more than four:

- prose that explains
- a diagram that shows structure or sequence
- code that proves it
- a table that enumerates
- a callout that warns

A section of unbroken prose is a wall. A section of six stacked components with two
sentences between them is a slide deck. Aim for a rhythm: claim, evidence, caveat.

## Diagrams

Two or three per guide, not one per section. Each should answer a question prose
answers badly:

- `flowchart` for structure and decision trees
- `sequenceDiagram` for anything with ordering or round trips, especially when the
  point is what waits on what
- `stateDiagram-v2` for lifecycles

Colour the nodes using the palette in `components.md`. An uncoloured mermaid diagram
looks like a placeholder.

## The final pass

Before building, read the whole thing top to bottom as a reader:

- Does every term get defined before it is used?
- Does any section assume something only a later section explains?
- Is there a section that is just the source file reorganised? Cut or rewrite it.
- Would removing any component lose information? If not, remove it.
- Does the footer say something, or is it filler?
