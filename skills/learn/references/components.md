# Component reference

Every component below is styled by `assets/styles.css`. Copy the markup as-is and
replace the words. Nothing here needs a class you have to invent, and inventing one
means it will render unstyled.

Colour meaning is consistent across the whole set:

| Accent | Meaning |
| --- | --- |
| violet | neutral, structural, "here is how it works" |
| amber | caution, a trap, something to watch |
| teal | good news, a guarantee, something settled |
| coral | danger, a blocker, something that will bite |
| ink / plum | headings, numbers, chrome |

---

## Section shell

Every section uses this shell. `data-nav` becomes the nav label, so keep it to one
or two words. `sec-num` runs `01`, `02`, `03` in document order.

```html
<section id="fan-out" data-nav="Fan-out">
  <div class="sec-head">
    <span class="sec-num">03</span>
    <div>
      <h2>The fan-out, in four waves</h2>
      <p class="sec-sub">
        One or two sentences on what this section settles. Write it so a reader
        can skip the section if this is not what they came for.
      </p>
    </div>
  </div>

  <p class="lede">The idea in plain language, before any detail.</p>

  <!-- body -->
</section>
```

---

## Hero

```html
<header class="hero">
  <div class="hero-inner">
    <span class="eyebrow">apps / account-summary-credit-cards</span>
    <h1>One page, <span class="grad">four backends</span>, and nothing that falls over.</h1>
    <p class="hero-lede">
      Two or three sentences. What this is, why it exists, and what the reader
      will be able to do once they have read it.
    </p>
    <div class="hero-meta">
      <span class="chip">Next.js RSC</span>
      <span class="chip">TypeScript</span>
      <span class="chip">Mock-first</span>
    </div>
    <div class="stats">
      <div class="stat"><b>4</b><span>Backends joined</span></div>
      <div class="stat"><b>3</b><span>Pure stages</span></div>
      <div class="stat"><b>0</b><span>Credentials needed locally</span></div>
    </div>
  </div>
</header>
```

`.grad` puts the gradient on two or three words in the middle of the headline, not
the whole thing. Stats want three to five entries, each a real number pulled from
the source, never an estimate.

---

## Cards

A grid of peers. `g2` is roomy, `g3` is the default, `g4` is for short entries.

```html
<div class="grid g3">
  <div class="card">
    <span class="badge b-violet">GraphQL</span>
    <h4>ODF</h4>
    <p>What it is, in two sentences at most.</p>
  </div>
  <div class="card tinted">
    <span class="badge b-amber">REST</span>
    <h4>Credit Card Accounts</h4>
    <p>Limits, balances, rates, statements.</p>
  </div>
</div>
```

Badges: `b-violet`, `b-amber`, `b-teal`, `b-coral`, `b-ink`.

---

## Stage cards

A pipeline where each part has one job. The spine colour runs violet, amber, teal,
plum, coral via `s1` to `s5`.

```html
<div class="grid g3">
  <div class="stage s1">
    <span class="n">Stage one</span>
    <h4>Fan-out</h4>
    <p>Talks to the network. <strong>Never throws.</strong></p>
  </div>
  <div class="stage s2">
    <span class="n">Stage two</span>
    <h4>Keyed summary</h4>
    <p>The contract the UI is built against.</p>
  </div>
</div>
```

---

## Wave rail

An ordered sequence where each entry depends on the one before it. The label column
colours itself by position.

```html
<div class="waves">
  <div class="wave">
    <span class="w">Wave 0</span>
    <div>
      <p><strong>The headline for this step.</strong> What it produces.</p>
      <p>The secondary line, which renders muted. Put the caveat here.</p>
    </div>
  </div>
  <div class="wave">
    <span class="w">Wave 1</span>
    <div>
      <p><strong>The next step.</strong> Why it cannot run earlier.</p>
    </div>
  </div>
</div>
```

---

## State tiles

Two to four mutually exclusive outcomes, where confusing them is the whole point of
the section. Variants: `ok` (teal), `absent` (amber), `unavail` (coral).

```html
<div class="fields">
  <div class="field-tile ok">
    <span class="glyph">$4,250</span>
    <b>status: 'ok'</b>
    <span>The source answered and had a value.</span>
  </div>
  <div class="field-tile absent">
    <span class="glyph">&mdash;</span>
    <b>status: 'absent'</b>
    <span>The source answered and there was nothing. A designed state, not an error.</span>
  </div>
  <div class="field-tile unavail">
    <span class="glyph">Unavailable</span>
    <b>status: 'unavailable'</b>
    <span>The source failed.</span>
  </div>
</div>
```

The glyph should be the literal thing the reader will see on screen.

---

## Callouts

Use these sparingly. One per section is plenty, three in a row reads as shouting.

```html
<div class="callout co-note">
  <span class="mark">Migration, not greenfield</span>
  <div>
    <p>Background or framing the reader needs but would not go looking for.</p>
  </div>
</div>

<div class="callout co-warn">
  <span class="mark">Two date traps</span>
  <div>
    <p>Something that will cost time if it is missed.</p>
    <p>A second paragraph is fine, a third is a sign it should be prose.</p>
  </div>
</div>

<div class="callout co-stop">
  <span class="mark">ES256, not PS256</span>
  <div>
    <p>A blocker, a breaking constraint, or a review rule.</p>
  </div>
</div>

<div class="callout co-good">
  <span class="mark">A row is never dropped</span>
  <div>
    <p>A guarantee the reader can rely on.</p>
  </div>
</div>
```

The `.mark` text is a claim, not a category. "Two date traps" beats "Warning".

---

## Vocabulary cards

Define the terms before the guide starts leaning on them. Best placed at the top of
the section that first needs them, not in a glossary at the end.

```html
<div class="vocab">
  <div class="v">
    <span class="letter">SD</span>
    <h4>Service domain</h4>
    <p>What it is, in one or two sentences.</p>
    <span class="eg">Session Dialogue - Consumer Credit Card</span>
  </div>
  <div class="v">
    <span class="letter">SC</span>
    <h4>Scope</h4>
    <p>A permission string naming one capability of one API.</p>
    <span class="eg">credit-card.accounts.details.read</span>
  </div>
</div>
```

The `.eg` is a real example, copied verbatim from the source. It carries most of the
explanatory weight.

---

## Tables

Always wrapped, so they scroll on a phone instead of breaking the layout.

```html
<div class="table-wrap">
  <table>
    <thead><tr><th>Identifier</th><th>Format</th><th>Example</th></tr></thead>
    <tbody>
      <tr>
        <td><code>productId</code></td>
        <td>dashed, 36 characters</td>
        <td><code>5d8fd52d-054e-1500-e100-80000a1f2390</code></td>
      </tr>
    </tbody>
  </table>
</div>
```

Status pills inside a cell:

```html
<span class="pill p-ready">exists</span>   <!-- green  -->
<span class="pill p-add">add</span>        <!-- red    -->
<span class="pill p-todo">unknown</span>   <!-- amber  -->
<span class="pill p-na">&ndash;</span>     <!-- grey   -->
```

---

## Lists

```html
<ul class="clean">          <!-- violet markers; also .amber .teal .coral -->
  <li><strong>Serialisable.</strong> It crosses the boundary without ceremony.</li>
  <li><strong>Carries status.</strong> A failure reads differently from an absence.</li>
</ul>

<ol class="steps">          <!-- auto-numbered cards -->
  <li><strong>ODF mock fixtures.</strong> Add credit-card-shaped arrangements.</li>
  <li><strong>Mocks and config surface.</strong> New route, new data, new env vars.</li>
</ol>
```

Lead each item with a bolded claim, then explain it. A list of bare noun phrases is
a table that has not admitted it yet.

---

## Checklist

Numbered rows with an owner or status on the right.

```html
<div class="check">
  <div class="row">
    <span class="no">01</span>
    <span class="what">IDP client with the four scopes approved
      <small>The long pole. Start it before anything else.</small>
    </span>
    <span class="pill p-add">us + publisher</span>
  </div>
</div>
```

---

## Citations

For every named thing the guide refers to but does not contain: a ticket, a story,
an RFC, a spec, a sibling document, a PR, a standard. The reference reads as part of
the sentence, and hovering it opens a card with enough context that the reader does
not have to go and look.

In the prose, anywhere - a paragraph, a table cell, a pill, a callout heading, a
checklist row:

```html
<a class="cite" data-cite="story-13">Story 13</a>
```

Once per guide, in the `#citations` block the template puts near the bottom of the
file:

```html
<script type="application/json" id="citations">
{
  "story-13": {
    "source": "CONNECTIVITY_BACKLOG.md",
    "title": "13. Subscribe the non-production client to the four scopes",
    "tags": ["Tier 2", "depends on Story 12"],
    "flag": "blocking",
    "body": [
      "IronHide publishes all four, so this is one conversation rather than four: <code>uuids.read</code>, <code>details.read</code>, <code>statement-preference.read</code> and <code>linkages.read</code>.",
      "These gate the Statements tab and the Linked Cards panel only. The ODF scope is already held, so plan 1 does not wait on this."
    ],
    "url": "CONNECTIVITY_BACKLOG.md#13-subscribe-the-non-production-client-to-the-four-scopes",
    "link": "Open the backlog"
  }
}
</script>
```

| Field | Required | What it is |
| --- | --- | --- |
| `title` | yes | The full name of the thing. The reference text in the prose is usually its short form |
| `body` | yes | One or two paragraphs of HTML. `<code>` and `<strong>` work |
| `source` | no | Where it lives, shown as the eyebrow above the title |
| `tags` | no | Two or three short facts: tier, owner, dependency, date |
| `flag` | no | One word of status, rendered in amber: `blocking`, `superseded`, `open` |
| `url` | no | A path or https URL. Adds a `↗` to the reference and a link to the card |
| `link` | no | The call to action on that link. Defaults to "Open the source" |

Rules:

- **Cite on every mention, not just the first.** A reader lands mid-page.
- **One key per thing, reused.** Six mentions of Story 22a share one entry.
- The body is authored HTML, so escape any literal `<`, `>` or `&` inside it. Every
  other field is escaped for you, so write `&` and `<` plainly there.
- `url` may point at a local file next to the guide. That is the one exception to
  self-containment, because it is a document link rather than an asset, and
  `build.sh` checks the path exists.
- Anchor a markdown heading the way the host does: lowercase, punctuation dropped,
  spaces to hyphens. `## 22a. Ask ODF to publish` becomes
  `#22a-ask-odf-to-publish`.
- An entry with no `url` still works. The card becomes the whole answer, which is
  right for a term or a decision with nowhere to send the reader.

`build.sh` fails the build on a reference with no entry, and warns on an entry
nothing references.

---

## Code

`.code-label` is the file path or a one-line description, and it tucks itself onto
the top of the block. The `<pre>` must start at column zero, because leading
whitespace is rendered.

```html
<span class="code-label">domains/credit-cards/summary/field.ts</span>
<pre><code class="language-typescript">export const ok = &lt;T,&gt;(value: T, source: SourceKey): Field&lt;T&gt; =&gt;
  ({ status: 'ok', value, source });</code></pre>
```

**Escape `<`, `>` and `&` inside code blocks** as `&lt;` `&gt;` `&amp;`. An unescaped
`Promise<T>` silently swallows the rest of the line. `build.sh` fails the build on
this, which is the most useful check it runs.

Use `language-diff` to show a change rather than describing it:

```html
<pre><code class="language-diff">  export interface InterestAndFeesFields {
    readonly purchaseInterestRate: Field&lt;Rate&gt;;
+   readonly monthlyFees: Field&lt;Money&gt;;
  }</code></pre>
```

Available without extra downloads: `typescript`, `javascript`, `json`, `bash`,
`python`, `diff`, `xml`/`html`, `css`, `sql`, `yaml`, `markdown`, `go`, `rust`,
`java`, `c`, `cpp`, `csharp`, `php`, `ruby`, `kotlin`, `swift`, `ini`. Plus
`graphql`, loaded explicitly by the template. For anything else add a line next to
the graphql script tag:

```html
<script src="https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/languages/LANG.min.js"></script>
```

---

## Diagrams

```html
<figure class="diagram">
<pre class="mermaid">
flowchart LR
  A["ODF GraphQL"] --> S1["STAGE 1<br/>fetch sources"]
  S1 --> S2["STAGE 2<br/>keyed contract"]

  classDef s1 fill:#7c5cff,stroke:#5b3fd6,color:#fff,stroke-width:1px
  classDef s2 fill:#ffb63d,stroke:#c98600,color:#2b1c00,stroke-width:1px
  class S1 s1
  class S2 s2
</pre>
  <figcaption>The caption says what to notice, not what the diagram is</figcaption>
</figure>
```

Rules that keep mermaid from failing:

- `<pre class="mermaid">` and its content start at column zero.
- Quote every node label: `A["Some text"]`, never `A[Some text]`.
- No parentheses, commas, colons or `#` inside an unquoted label.
- `<br/>` and `<i>` work inside quoted labels. Nothing else does.
- Sequence diagram participants need short aliases: `participant F as fetchSources`.
- A diagram that fails to parse still renders as readable text, so it degrades
  rather than disappearing.

Palette to paste into `classDef`:

| Role | fill | stroke | color |
| --- | --- | --- | --- |
| violet | `#7c5cff` | `#5b3fd6` | `#fff` |
| amber | `#ffb63d` | `#c98600` | `#2b1c00` |
| teal | `#2ed3b7` | `#0f7a68` | `#032f27` |
| coral | `#ff6b6b` | `#b93232` | `#fff` |
| ink | `#282048` | `#100e1c` | `#fff` |
| muted | `#f2efe8` | `#d6cec0` | `#2c2745` |

Sequence diagram phase shading, which is the clearest way to show waves:

```
rect rgba(124,92,255,0.10)
  Note over F,O: Wave 0 - the prerequisite
  F->>O: the call
  O-->>F: the answer
end
```

---

## Footer

```html
<footer>
  <div class="foot-inner">
    <div>
      <h5>One seam, held steady.</h5>
      <p>Two or three sentences that land the point of the whole guide.</p>
    </div>
    <div class="links">
      <span>source</span>
      .ali/DATA_LAYER_PLAN.md
      <span>app</span>
      apps/account-summary-credit-cards
    </div>
  </div>
</footer>
```

The `<span>` elements are muted labels, the bare text between them is the value.

---

## What you get for free

Wired up by `assets/scripts.js`, nothing to add in the markup:

- **Scroll progress bar** across the top.
- **Scroll spy**: the nav item for the section in view lights up, and a gradient
  highlight slides between items as you scroll. It follows clicks immediately,
  recentres itself in the nav on a narrow screen, and recomputes after mermaid
  changes the page height.
- **Section progress**: the highlight under the active nav item is also a mini
  progress bar. It fills across the tab as the reader moves through that
  section, and is full just as the next section's header arrives.
- **Citation hover cards** on every `<a class="cite" data-cite="...">`, opened by
  hover or keyboard focus, closed by Escape, and positioned so a table or callout
  cannot clip them.
- **Syntax highlighting** on every `<code class="language-...">`.
- **Mermaid rendering**, with the guide's palette applied and a plain-text fallback.
- **Reduced motion** and **print** handling.
