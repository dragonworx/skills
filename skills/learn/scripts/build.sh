#!/usr/bin/env bash
#
# learn skill - build a self-contained guide.
#
#   build.sh <source.html> [output.html]
#   build.sh --check <file.html>
#
# Takes a filled-in copy of assets/template.html and produces a single
# HTML file with the stylesheet and script inlined and the nav generated
# from the sections, then validates the result.
#
# Output defaults:
#   foo.src.html  ->  foo.html
#   foo.html      ->  foo.built.html
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ASSETS="$SCRIPT_DIR/../assets"
CSS="$ASSETS/styles.css"
JS="$ASSETS/scripts.js"

STYLE_MARKER='/* @inject styles.css */'
SCRIPT_MARKER='// @inject scripts.js'
NAV_MARKER='<!-- @autonav -->'

bold=$'\033[1m'; dim=$'\033[2m'; red=$'\033[31m'; yellow=$'\033[33m'; green=$'\033[32m'; off=$'\033[0m'
warnings=0
errors=0

say()  { printf '%s\n' "$*"; }
ok()   { printf '  %s+%s %s\n' "$green" "$off" "$*"; }
warn() { printf '  %s!%s %s\n' "$yellow" "$off" "$*"; warnings=$((warnings + 1)); }
err()  { printf '  %sx%s %s\n' "$red" "$off" "$*"; errors=$((errors + 1)); }
die()  { printf '%serror:%s %s\n' "$red" "$off" "$*" >&2; exit 1; }

CHECK_ONLY=0
if [[ "${1:-}" == "--check" || "${1:-}" == "-c" ]]; then
  CHECK_ONLY=1
  shift
fi

SRC="${1:-}"
[[ -n "$SRC" ]] || die "usage: build.sh <source.html> [output.html]   |   build.sh --check <file.html>"
[[ -f "$SRC" ]] || die "no such file: $SRC"
[[ -f "$CSS" ]] || die "missing stylesheet: $CSS"
[[ -f "$JS" ]]  || die "missing script: $JS"

if [[ "$CHECK_ONLY" -eq 1 ]]; then
  OUT="$SRC"
else
  OUT="${2:-}"
  if [[ -z "$OUT" ]]; then
    case "$SRC" in
      *.src.html) OUT="${SRC%.src.html}.html" ;;
      *.html)     OUT="${SRC%.html}.built.html" ;;
      *)          OUT="${SRC}.html" ;;
    esac
  fi
  [[ "$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")" != "$(cd "$(dirname "$SRC")" && pwd)/$(basename "$SRC")" ]] \
    || die "output would overwrite the source; pass a different output path"
fi

# ------------------------------------------------------------------
# Build
# ------------------------------------------------------------------
inject() { # inject <literal-marker> <file-to-splice>
  awk -v marker="$1" -v src="$2" '
    index($0, marker) { while ((getline line < src) > 0) print line; close(src); next }
    { print }
  '
}

if [[ "$CHECK_ONLY" -eq 0 ]]; then
  say "${bold}learn${off} ${dim}build${off}  $SRC ${dim}->${off} $OUT"

  tmp="$(mktemp -t learn-build)"
  nav="$(mktemp -t learn-nav)"
  trap 'rm -f "$tmp" "$nav"' EXIT

  # Nav links, generated from the sections so the two can never drift.
  grep -oE '<section[^>]*id="[^"]+"[^>]*>' "$SRC" | while IFS= read -r tag; do
    id="$(printf '%s' "$tag" | sed -n 's/.*[^-]id="\([^"]*\)".*/\1/p')"
    [[ -n "$id" ]] || id="$(printf '%s' "$tag" | sed -n 's/.*id="\([^"]*\)".*/\1/p')"
    label="$(printf '%s' "$tag" | sed -n 's/.*data-nav="\([^"]*\)".*/\1/p')"
    [[ -n "$label" ]] || label="$id"
    printf '    <a href="#%s">%s</a>\n' "$id" "$label"
  done > "$nav"

  if [[ ! -s "$nav" ]]; then
    warn "no <section id=\"...\"> tags found, the nav will be empty"
  fi

  < "$SRC" \
    inject "$NAV_MARKER" "$nav" \
    | inject "$STYLE_MARKER" "$CSS" \
    | inject "$SCRIPT_MARKER" "$JS" \
    > "$tmp"

  for marker in "$STYLE_MARKER" "$SCRIPT_MARKER"; do
    if grep -qF -- "$marker" "$tmp"; then
      die "marker not replaced: $marker  (is it still on its own line?)"
    fi
  done

  mv "$tmp" "$OUT"
  trap - EXIT
  rm -f "$nav"
fi

# ------------------------------------------------------------------
# Validate
# ------------------------------------------------------------------
say ""
say "${bold}checks${off}"

# The inlined stylesheet and module script are not authored markup, so
# the attribute-level checks read a copy with both stripped out. Without
# this, a template literal in the script reads as a local asset.
MARKUP="$(mktemp -t learn-markup)"
trap 'rm -f "$MARKUP"' EXIT
awk '
  /<style>/                { skip = 1 }
  /<script type="module">/ { skip = 1 }
  !skip
  /<\/style>/              { skip = 0 }
  /<\/script>/             { skip = 0 }
' "$OUT" > "$MARKUP"

# Unfilled placeholders.
placeholders="$(grep -c '{{' "$OUT" || true)"
if [[ "$placeholders" -gt 0 ]]; then
  err "$placeholders line(s) still contain {{placeholders}}"
  grep -n '{{' "$OUT" | head -8 | sed 's/^/      /'
else
  ok "no unfilled placeholders"
fi

# Nav and sections agree.
sections="$(grep -cE '<section[^>]*id="' "$OUT" || true)"
navlinks="$(awk '/<nav[ >]/,/<\/nav>/' "$OUT" | grep -c 'href="#' || true)"
if [[ "$sections" -eq 0 ]]; then
  err "no sections"
elif [[ "$sections" -ne "$navlinks" ]]; then
  err "$sections section(s) but $navlinks nav link(s)"
else
  ok "$sections sections, each with a nav link"
fi

# Every nav target exists.
awk '/<nav[ >]/,/<\/nav>/' "$OUT" | grep -oE 'href="#[^"]+"' | sed 's/href="#//;s/"//' | while IFS= read -r id; do
  grep -qE "id=\"$id\"" "$OUT" || printf '  \033[31mx\033[0m nav link #%s has no matching section\n' "$id"
done

# Section numbers run in order.
nums="$(grep -oE 'class="sec-num">[^<]*<' "$OUT" | sed 's/class="sec-num">//;s/<//' || true)"
if [[ -n "$nums" ]]; then
  expected=1
  bad=0
  while IFS= read -r n; do
    printf -v want '%02d' "$expected"
    [[ "$n" == "$want" ]] || bad=1
    expected=$((expected + 1))
  done <<< "$nums"
  if [[ "$bad" -eq 1 ]]; then
    warn "section numbers are not 01, 02, 03 ... in document order"
  else
    ok "section numbers are sequential"
  fi
fi

# Unescaped markup inside highlighted code blocks. This is the single
# most common authoring bug: Promise<T> silently eats the rest of the line.
awk '
  /<code class="language-/ { incode = 1 }
  incode {
    line = $0
    sub(/^.*<code class="language-[^"]*">/, "", line)
    sub(/<\/code>.*$/, "", line)
    if (line ~ /</) { print NR ": " $0; bad++ }
    tmp = line
    gsub(/&(amp|lt|gt|quot|apos|nbsp|mdash|ndash|hellip|middot|#[0-9]+);/, "", tmp)
    if (tmp ~ /&/) { print NR ": " $0; bad++ }
  }
  /<\/code>/ { incode = 0 }
  END { exit (bad > 0 ? 1 : 0) }
' "$OUT" > /tmp/learn-escape.$$ 2>/dev/null && escape_ok=1 || escape_ok=0
if [[ "$escape_ok" -eq 1 ]]; then
  ok "code blocks escape < and &"
else
  err "unescaped < or & inside a code block (use &lt; &gt; &amp;)"
  head -6 /tmp/learn-escape.$$ | sed 's/^/      /'
fi
rm -f /tmp/learn-escape.$$

# Diagrams.
diagrams="$(grep -c '<pre class="mermaid">' "$OUT" || true)"
closes="$(awk '/<pre class="mermaid">/{n++} /<\/pre>/{c++} END{print c+0}' "$OUT")"
if [[ "$diagrams" -gt 0 && "$closes" -lt "$diagrams" ]]; then
  err "$diagrams mermaid block(s) but only $closes </pre>"
elif [[ "$diagrams" -eq 0 ]]; then
  warn "no mermaid diagrams, a tour usually wants at least one"
else
  ok "$diagrams mermaid diagram(s)"
fi

# Citations: the JSON parses, and every reference resolves to an entry.
cite_refs="$(grep -oE 'data-cite="[^"]+"' "$MARKUP" | sed 's/data-cite="//;s/"$//' | sort -u || true)"
cite_block="$(awk '/<script[^>]*id="citations"/ { inside = 1; next } inside && /<\/script>/ { inside = 0 } inside' "$OUT")"

if [[ -z "$cite_block" && -z "$cite_refs" ]]; then
  : # Nothing cited, which is fine for a self-contained subject.
elif [[ -z "$cite_block" ]]; then
  err "$(printf '%s\n' "$cite_refs" | wc -l | tr -d ' ') citation reference(s) but no #citations block"
elif ! command -v python3 >/dev/null 2>&1; then
  warn "python3 not found, citation JSON not validated"
else
  cite_err="$(mktemp -t learn-cite)"
  if ! cite_keys="$(printf '%s\n' "$cite_block" | python3 -c '
import json, sys

try:
    data = json.load(sys.stdin)
except Exception as exc:
    sys.exit("invalid JSON: %s" % exc)

if not isinstance(data, dict):
    sys.exit("the #citations block must be a JSON object keyed by cite id")

for key, entry in data.items():
    if not isinstance(entry, dict):
        sys.exit("%s is not an object" % key)
    missing = [field for field in ("title", "body") if not entry.get(field)]
    if missing:
        sys.exit("%s is missing: %s" % (key, ", ".join(missing)))
    print(key)
' 2>"$cite_err")"; then
    err "citation data is not usable"
    sed 's/^/      /' "$cite_err"
  else
    cite_keys="$(printf '%s\n' "$cite_keys" | sort -u)"
    orphan_refs="$(comm -23 <(printf '%s\n' "$cite_refs") <(printf '%s\n' "$cite_keys") || true)"
    unused_keys="$(comm -13 <(printf '%s\n' "$cite_refs") <(printf '%s\n' "$cite_keys") || true)"

    if [[ -n "$orphan_refs" ]]; then
      err "citation reference(s) with no entry, they will render as plain text:"
      printf '%s\n' "$orphan_refs" | head -6 | sed 's/^/      /'
    elif [[ -n "$cite_refs" ]]; then
      ok "$(printf '%s\n' "$cite_refs" | wc -l | tr -d ' ') citation(s), each with an entry"
    fi

    if [[ -n "$unused_keys" ]]; then
      warn "citation entr(ies) never referenced in the prose:"
      printf '%s\n' "$unused_keys" | head -6 | sed 's/^/      /'
    fi

    # Local citation targets are outbound document links rather than assets,
    # so they are allowed - but a path that does not exist is a typo.
    cite_urls="$(printf '%s\n' "$cite_block" | grep -oE '"url"[[:space:]]*:[[:space:]]*"[^"]+"' \
      | sed 's/.*:[[:space:]]*"//;s/"$//' || true)"
    while IFS= read -r url; do
      [[ -n "$url" ]] || continue
      case "$url" in
        http://*|https://*|mailto:*|'#'*) continue ;;
      esac
      [[ -e "$(cd "$(dirname "$OUT")" && pwd)/${url%%#*}" ]] \
        || warn "citation target does not exist: ${url%%#*}"
    done <<< "$cite_urls"
  fi
  rm -f "$cite_err"
fi

# Self-containment: no local assets.
locals="$(grep -oE '(src|href)="[^"#]+"' "$MARKUP" \
  | grep -vE '(src|href)="(https?:|data:|//|mailto:)' || true)"
if [[ -n "$locals" ]]; then
  err "references a local file, so the output is not self-contained:"
  printf '%s\n' "$locals" | sort -u | head -6 | sed 's/^/      /'
else
  ok "self-contained, every external reference is https"
fi

# ------------------------------------------------------------------
say ""
bytes="$(wc -c < "$OUT" | tr -d ' ')"
codeblocks="$(grep -c '<code class="language-' "$OUT" || true)"
tables="$(grep -c '<table>' "$OUT" || true)"
callouts="$(grep -c 'class="callout' "$OUT" || true)"
cites="$(grep -o 'data-cite="' "$MARKUP" | wc -l | tr -d ' ' || true)"
printf '%ssummary%s  %s sections  %s diagrams  %s code blocks  %s tables  %s callouts  %s citations  %s KB\n' \
  "$bold" "$off" "$sections" "$diagrams" "$codeblocks" "$tables" "$callouts" "$cites" "$((bytes / 1024))"

if [[ "$errors" -gt 0 ]]; then
  printf '%s%d error(s)%s, %d warning(s). Output written to %s\n' "$red" "$errors" "$off" "$warnings" "$OUT"
  exit 1
fi
printf '%sok%s  %d warning(s). %s\n' "$green" "$off" "$warnings" "$OUT"
