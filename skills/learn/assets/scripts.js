/* ============================================================
   learn skill - guide behaviour

   Runs as a single ES module, so it is deferred until after the
   document parses and can use top level await. Everything is
   ordered so a CDN failure degrades rather than breaks: the
   progress bar and scroll spy are wired up before the mermaid
   import is attempted.
   ============================================================ */

/* ---------- syntax highlighting ---------- */
if (window.hljs) {
  window.hljs.highlightAll();
}

/* ---------- citations ----------
   Every <a class="cite"> in the prose names an entry in the #citations
   JSON block through its data-cite attribute, and shows it as a hover
   card. The guide stays readable without any of this: a reference with
   no entry simply renders as plain text. */
const citations = (() => {
  const node = document.getElementById('citations');
  if (!node) return {};
  try {
    return JSON.parse(node.textContent) || {};
  } catch (error) {
    console.warn('Citation data did not parse, references will render as plain text.', error);
    return {};
  }
})();

const citeRefs = Array.from(document.querySelectorAll('.cite'));

if (citeRefs.length > 0) {
  const esc = (value) => String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');

  const card = document.createElement('div');
  card.id = 'cite-card';
  card.setAttribute('role', 'tooltip');
  document.body.append(card);

  let active = null;
  let closeTimer = 0;

  /* Authored fields are escaped as text. Only `body` is treated as
     markup, because it is written as HTML in the source file. */
  const render = (entry) => {
    const tags = (entry.tags || []).map((tag) => `<span>${esc(tag)}</span>`).join('')
      + (entry.flag ? `<span class="flag">${esc(entry.flag)}</span>` : '');
    const body = (Array.isArray(entry.body) ? entry.body : [entry.body])
      .filter(Boolean)
      .map((para) => `<p>${para}</p>`)
      .join('');

    card.innerHTML = (entry.source ? `<span class="cite-source">${esc(entry.source)}</span>` : '')
      + `<h6>${esc(entry.title || '')}</h6>`
      + (tags ? `<div class="cite-tags">${tags}</div>` : '')
      + body;

    if (entry.url) {
      const go = document.createElement('a');
      go.className = 'cite-go';
      go.href = entry.url;
      go.target = '_blank';
      go.rel = 'noopener';
      go.textContent = `${entry.link || 'Open the source'} \u2192`;
      card.append(go);
    }
  };

  /* Fixed positioning, clamped to the viewport, flipping above the
     reference when there is no room below it. */
  const place = (ref) => {
    const anchor = ref.getBoundingClientRect();
    const box = card.getBoundingClientRect();
    const gap = 10;
    const edge = 12;

    const left = Math.min(
      Math.max(edge, anchor.left + anchor.width / 2 - box.width / 2),
      Math.max(edge, window.innerWidth - box.width - edge),
    );

    let top = anchor.bottom + gap;
    if (top + box.height > window.innerHeight - edge) {
      const above = anchor.top - gap - box.height;
      top = above >= edge ? above : Math.max(edge, window.innerHeight - box.height - edge);
    }

    card.style.left = `${Math.round(left)}px`;
    card.style.top = `${Math.round(top)}px`;
  };

  const open = (ref) => {
    const entry = citations[ref.dataset.cite];
    if (!entry) return;
    window.clearTimeout(closeTimer);
    if (active !== ref) {
      active = ref;
      render(entry);
      ref.setAttribute('aria-describedby', 'cite-card');
    }
    place(ref);
    card.classList.add('on');
  };

  /* A short delay so the pointer can travel from the reference into the
     card to reach its link. */
  const close = () => {
    window.clearTimeout(closeTimer);
    closeTimer = window.setTimeout(() => {
      card.classList.remove('on');
      if (active) active.removeAttribute('aria-describedby');
      active = null;
    }, 160);
  };

  citeRefs.forEach((ref) => {
    const entry = citations[ref.dataset.cite];
    if (!entry) {
      /* No entry, so drop the affordance rather than promising one. */
      ref.classList.remove('cite', 'linked');
      return;
    }

    if (entry.url) {
      ref.href = entry.url;
      ref.target = '_blank';
      ref.rel = 'noopener';
      ref.classList.add('linked');
    } else {
      ref.tabIndex = 0;
      /* Without an href it is not a link, so tapping it opens the card. */
      ref.addEventListener('click', (event) => {
        event.preventDefault();
        if (active === ref && card.classList.contains('on')) close();
        else open(ref);
      });
    }

    ref.addEventListener('mouseenter', () => open(ref));
    ref.addEventListener('mouseleave', close);
    ref.addEventListener('focus', () => open(ref));
    ref.addEventListener('blur', close);
  });

  card.addEventListener('mouseenter', () => window.clearTimeout(closeTimer));
  card.addEventListener('mouseleave', close);

  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && active) {
      active.blur();
      close();
    }
  });

  /* The card is fixed and the reference is not, so follow it while
     scrolling and drop it once the reference has left the viewport. */
  const follow = () => {
    if (!active) return;
    const anchor = active.getBoundingClientRect();
    if (anchor.bottom < 0 || anchor.top > window.innerHeight) close();
    else place(active);
  };

  document.addEventListener('scroll', follow, { passive: true });
  window.addEventListener('resize', follow, { passive: true });
}

/* ---------- scroll progress + nav scroll spy ---------- */
const bar = document.getElementById('progress');
const navEl = document.querySelector('nav');
const navInner = document.querySelector('.nav-inner');
const links = Array.from(document.querySelectorAll('nav a[href^="#"]'));

const targets = links
  .map((link) => ({ link, section: document.getElementById(decodeURIComponent(link.hash.slice(1))) }))
  .filter((entry) => entry.section !== null);

/* The highlight that slides between nav items. */
let indicator = null;
if (navInner && targets.length > 0) {
  indicator = document.createElement('span');
  indicator.className = 'nav-indicator';
  indicator.setAttribute('aria-hidden', 'true');
  const fill = document.createElement('span');
  fill.className = 'nav-indicator-fill';
  indicator.append(fill);
  navInner.append(indicator);
}
const indicatorFill = indicator?.querySelector('.nav-indicator-fill') ?? null;

let activeIndex = -1;
let userScrolledNav = false;
if (navInner) {
  navInner.addEventListener('pointerdown', () => { userScrolledNav = true; }, { passive: true });
}

const moveIndicator = (link) => {
  if (!indicator) return;
  indicator.style.top = `${link.offsetTop + link.offsetHeight}px`;
  indicator.style.width = `${link.offsetWidth}px`;
  indicator.style.transform = `translate3d(${link.offsetLeft}px, 0, 0)`;
  indicator.classList.add('on');
};

const setActive = (index) => {
  if (index === activeIndex) return;
  activeIndex = index;

  targets.forEach((entry, i) => {
    const isActive = i === index;
    entry.link.classList.toggle('active', isActive);
    if (isActive) {
      entry.link.setAttribute('aria-current', 'true');
    } else {
      entry.link.removeAttribute('aria-current');
    }
  });

  if (index < 0) {
    indicator?.classList.remove('on');
    return;
  }

  const link = targets[index].link;
  moveIndicator(link);

  /* Keep the active item visible when the nav itself overflows,
     unless the reader has taken hold of the nav by hand. */
  if (navInner && !userScrolledNav && navInner.scrollWidth > navInner.clientWidth + 4) {
    const wanted = link.offsetLeft - navInner.clientWidth / 2 + link.offsetWidth / 2;
    navInner.scrollTo({ left: Math.max(0, wanted), behavior: 'smooth' });
  }
};

/* A section counts as current once its top passes just below the
   sticky nav. */
const spyLine = () => (navEl ? navEl.offsetHeight : 0) + 28;

const currentIndex = () => {
  const doc = document.documentElement;
  const atBottom = window.scrollY + window.innerHeight >= doc.scrollHeight - 2;
  if (atBottom) return targets.length - 1;

  /* Read live rects so mermaid reflow cannot stale this. */
  const line = spyLine();
  let index = -1;
  for (let i = 0; i < targets.length; i += 1) {
    if (targets[i].section.getBoundingClientRect().top <= line) index = i;
  }
  return index;
};

/* How far the reader is through the active section, from 0 when its
   header reaches the spy line to 1 when the next header does. The last
   section, and any section the page cannot scroll past, ends where the
   page stops scrolling, so its bar can always fill. */
const sectionProgress = (index) => {
  if (index < 0) return 0;
  const doc = document.documentElement;
  const maxScroll = doc.scrollHeight - doc.clientHeight;
  const line = spyLine();
  const startOf = (i) => targets[i].section.getBoundingClientRect().top + window.scrollY - line;

  const start = startOf(index);
  const end = Math.min(index + 1 < targets.length ? startOf(index + 1) : maxScroll, maxScroll);
  if (end <= start) return window.scrollY >= end ? 1 : 0;
  return Math.min(1, Math.max(0, (window.scrollY - start) / (end - start)));
};

const update = () => {
  if (bar) {
    const doc = document.documentElement;
    const max = doc.scrollHeight - doc.clientHeight;
    bar.style.width = max > 0 ? `${(doc.scrollTop / max) * 100}%` : '0%';
  }
  const index = currentIndex();
  setActive(index);
  if (indicatorFill) indicatorFill.style.transform = `scaleX(${sectionProgress(index)})`;
};

let frame = 0;
const schedule = () => {
  if (frame) return;
  frame = requestAnimationFrame(() => {
    frame = 0;
    update();
  });
};

document.addEventListener('scroll', schedule, { passive: true });

window.addEventListener('resize', () => {
  const index = activeIndex;
  activeIndex = -1;
  setActive(index);
  schedule();
}, { passive: true });

/* Clicking a link should light it up immediately rather than
   waiting for the smooth scroll to arrive. */
targets.forEach((entry, index) => {
  entry.link.addEventListener('click', () => {
    userScrolledNav = false;
    setActive(index);
  });
});

/* Web fonts change link widths, so reposition once they land. */
if (document.fonts?.ready) {
  document.fonts.ready.then(() => {
    if (activeIndex >= 0) moveIndicator(targets[activeIndex].link);
  });
}

update();

/* ---------- mermaid ---------- */
try {
  const { default: mermaid } = await import(
    'https://cdn.jsdelivr.net/npm/mermaid@11.4.1/dist/mermaid.esm.min.mjs'
  );
  mermaid.initialize({
    startOnLoad: false,
    theme: 'base',
    fontFamily: "'Inter', ui-sans-serif, system-ui, sans-serif",
    themeVariables: {
      primaryColor: '#f3f0ea',
      primaryTextColor: '#1c1930',
      primaryBorderColor: '#d6cec0',
      lineColor: '#6b657f',
      secondaryColor: '#efece4',
      tertiaryColor: '#faf8f4',
      actorBkg: '#282048',
      actorTextColor: '#ffffff',
      actorBorder: '#100e1c',
      signalColor: '#3d3760',
      signalTextColor: '#1c1930',
      labelBoxBkgColor: '#7c5cff',
      labelTextColor: '#ffffff',
      noteBkgColor: '#fff3d6',
      noteTextColor: '#2b1c00',
      noteBorderColor: '#ffb63d',
      clusterBkg: '#faf8f4',
      clusterBorder: '#d6cec0',
    },
    flowchart: { curve: 'basis', padding: 14, useMaxWidth: true },
    sequence: { useMaxWidth: true, wrap: true, actorMargin: 34 },
  });
  await mermaid.run({ querySelector: 'pre.mermaid' });
} catch (error) {
  // Diagrams stay readable as plain text if the CDN is unreachable.
  console.warn('Mermaid unavailable, showing diagram source instead.', error);
}

/* Rendered diagrams change the page height, so recompute once. */
update();
