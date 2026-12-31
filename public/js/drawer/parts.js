// What the kinds of things in the drawer have in common.
import { manifest } from '../api.js';
import { select } from '../bus.js';
import { filter, href, now } from '../state.js';
import { Query } from '../query.js';
import { h, s, mark, thing, count, plural, typeName, ENTITY_TYPES } from '../ui.js';
import { tipped } from '../tips.js';

export const typeColor = type => ENTITY_TYPES[type] || 'var(--ink-2)';
export const upper = text => text ? text[0].toUpperCase() + text.slice(1) : '';
export const entityThing = entity => thing('entity', entity.id, entity.name, typeColor(entity.type));

/** A part with a heading; nothing when there is nothing in it. */
export function section(title, note, ...content) {
  const kept = content.flat(Infinity).filter(Boolean);
  return kept.length ? h('section.part', h('h3', title, note != null && h('span.note', note)), kept) : null;
}

/** The first few of a long list, and a button for the others. make(item) gives a list item's content. */
export function list(items, make, { first = 6, className = 'plain', what = '' } = {}) {
  if (!items.length) return null;
  const ul = h(`ul.${className}`, items.slice(0, first).map(item => h('li', make(item))));
  if (items.length <= first + 1) { ul.append(...items.slice(first).map(item => h('li', make(item)))); return ul; }
  const all = h('button.btn.bare.all', { type: 'button', onclick: () => {
    const rest = items.slice(first).map(item => h('li', make(item)));
    ul.append(...rest);
    all.remove();
    rest[0].querySelector('button')?.focus({ preventScroll: true });
  } }, `Show all ${count(items.length)}${what && ` ${what}`}`);
  return [ul, all];
}

export const articleList = (articles, first = 6) => list(articles, article =>
  [thing('article', article.id, article.name), h('small', [article.venue, article.year].filter(Boolean).join(', '))], { first, className: 'things', what: 'articles' });

/** Text whose entity names the server found: [[text], [text, entity id], …].
 *  live makes the names buttons; inside a button they are only coloured. */
export function marked(pieces, types, live = true) {
  return pieces.map(([text, id]) => {
    if (id == null) return text;
    const type = types.get(id);
    // inside a button the Tab key stops at the button, not at its names
    return live ? name(id, text, type) : tipped(h('span.name', { style: { '--of': typeColor(type) } }, text), typeName(type), { reach: false });
  });
}
/** An entity's name in running text. A real button would not break over two lines. */
export function name(id, text, type) {
  const open = () => select('entity', id);
  return tipped(h('span.name.live', { role: 'button', tabIndex: 0, style: { '--of': typeColor(type) }, onclick: open,
    onkeydown: event => { if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); open(); } } }, text), typeName(type));
}
export const typesOf = entities => new Map(entities.map(entity => [entity.id, entity.type]));

/** A text in paragraphs. Its headings ("RESULTS:") become plain ones. */
export function paragraphs(pieces, types) {
  const made = [[]];
  for (const [text, id] of pieces) {
    if (id != null) { made.at(-1).push([text, id]); continue; }
    text.split(/\n\s*\n/).forEach((part, i) => { if (i) made.push([]); if (part) made.at(-1).push([part]); });
  }
  return made.filter(parts => parts.length).map(parts => {
    const heading = parts[0].length === 1 && parts[0][0].match(/^\s*([A-Z][A-Z ,/&-]{3,60}):\s*/);
    if (!heading) return h('p', marked(parts, types));
    return h('p', h('strong', upper(heading[1].toLowerCase()), ' '), marked([[parts[0][0].slice(heading[0].length)], ...parts.slice(1)], types));
  });
}

/** Articles over the years, one bar a year. The line below says what the pointer is on. */
export function years(pairs, color = 'var(--document)') {
  const total = pairs.reduce((sum, [, n]) => sum + n, 0);
  if (!total) return null;
  const most = Math.max(...pairs.map(([, n]) => n)), W = 372, H = 44, step = W / pairs.length;
  const rest = `${pairs[0][0]} to ${pairs.at(-1)[0]}, at most ${most} a year`;
  const says = h('small', rest);
  const chart = s('svg', { viewBox: `0 0 ${W} ${H + 1}`, role: 'img', 'aria-label': `Articles by year: ${pairs.map(pair => pair.join(': ')).join(', ')}` },
    pairs.map(([year, n], i) => {
      const height = n ? Math.max(3, n / most * H) : 1;
      return s('g', { onpointerenter: () => { says.textContent = `${year}: ${plural(n, 'article')}`; }, onpointerleave: () => { says.textContent = rest; } },
        s('rect', { x: i * step, y: 0, width: step, height: H + 1, fill: 'transparent' }),
        s('rect', { class: 'bar', x: i * step + 1, y: H + 1 - height, width: step - 2, height, rx: n ? 1.5 : 0, fill: n ? color : 'var(--line-strong)' }));
    }));
  return h('figure.years', chart, h('figcaption', says));
}

/** Term and value pairs. A value that is missing is left out. */
export const facts = pairs => h('dl.facts', pairs.filter(([, value]) => value != null && value !== '').map(([term, value]) => h('div', h('dt', term), h('dd', value))));

const MOST = 100; // documents that an address can name

/** The filter for some documents, of which an address can name the first hundred */
export const only = ids => filter('only', '', ids.slice(0, MOST).join('-'));

/** A search for these documents and nothing else; nothing when they are too many for an address. */
export const onlyThese = (ids, words = ids.length === 1 ? 'Only this' : `Only these ${count(ids.length)}`) =>
  ids.length > 0 && ids.length <= MOST && h('a.btn', { href: href({ tab: 'results', query: new Query().with(only(ids)) }) }, mark('article'), words);
/** The present search with one more filter, or that filter alone when there is no search.
 *  @param text  such as 'name.plant.fern'; null when no address can say it */
export const narrowTo = (text, words = 'Narrow to it', kind = 'a.btn.primary') =>
  text && !now().query.has(text) && h(kind, { href: href({ tab: now().tab ?? 'results', query: now().query.with(text) }) }, words);

/** The documents of a name or a term: the first of them are listed, and a search finds them all */
export const found = ({ total, articles }) => section('Articles', plural(total, 'article'), articleList(articles), total > articles.length && h('p.quiet.small', `The first ${count(articles.length)} are listed. Narrow to it to see all of them.`));

/** A way to the graph of these documents.
 *  @param text  the filter that finds them; null when no address can say it */
export const inGraph = (text, { open = null, words = 'Show in graph' } = {}) => text ? go(href({ tab: 'graph', query: new Query().with(text), open }), words) : null;

// More than this the graph does not draw, or an address cannot name
const DRAWN = Math.min(manifest.graph_limit ?? MOST, MOST);

/** The same for documents by their numbers. A single one is opened there too */
export const documentsInGraph = ids => inGraph(only(ids.slice(0, DRAWN)), { open: ids.length === 1 ? ids[0] : null, words: ids.length > DRAWN ? `Show the first ${count(DRAWN)} in graph` : undefined });

export const go = (address, text) => h('a.btn', { href: address }, text);

/** How HTM knows a memory and what it did with it. */
export function memoryPart(memory, day) {
  if (!memory?.id) return null;
  const known = { stated: 'Stated by its source', extracted: 'Extracted from the article', inferred: 'Inferred', hypothesis: 'A hypothesis' }[memory.known] || memory.known;
  return section('In HTM', null, facts([
    ['How it is known', known],
    ['Confidence', memory.confidence == null ? 'Not rated' : `${Math.round(memory.confidence * 100)}%`],
    ['State', upper(memory.status)],
    ['Recalled', memory.access_count ? plural(memory.access_count, 'time') : 'Never'],
    ['Stored', memory.restated_count > 1 ? `${day(memory.created_at)}, stated ${memory.restated_count} times` : day(memory.created_at)],
    ['Length', plural(memory.token_count, 'token')],
    ['Embedding', memory.model ? h('span', h('span.mono', memory.model.replace(/^text-embedding-/, '')), memory.embedding_dimension && `, ${memory.embedding_dimension} numbers`) : 'None'],
    ['Memory', h('span.mono', `#${memory.id}`)]
  ]));
}
