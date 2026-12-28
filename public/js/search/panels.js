// The ways to search that plugins add: #/search?in=authors.people&q=crnic
import { add, context, viewsOf } from '../components/extensions.js';
import { h, segmented } from '../ui.js';

const TEXT = 'what';
export const panels = () => viewsOf('search_panel');

/** @param more what the view itself puts in the address */
export const panelAddress = (id, q, more = {}) => `#/search?${new URLSearchParams({ in: id, q, ...more })}`;

/** The switch between the ways to search, when there are several. typed() gives the words to take along. */
export function switcher(now, typed) {
  if (!panels().length) return null;
  const ways = { [TEXT]: 'What articles say', ...Object.fromEntries(panels().map(view => [view.id, view.title])) };
  return segmented(ways, now ?? TEXT, to => {
    if (to !== (now ?? TEXT)) location.hash = to === TEXT ? `#/search?${new URLSearchParams({ q: typed() })}` : panelAddress(to, typed());
  }, 'What to search by');
}

/** Shows one of them. Its item is { q, params, address(q, more) }. */
export async function mount(root, ctx) {
  const id = ctx.params.get('in'), q = (ctx.params.get('q') || '').trim(), view = panels().find(one => one.id === id);
  if (!view) throw new Error('This way to search is not installed here.');
  const place = h('div');
  root.append(h('div.page', h('header', h('h1', 'Search')), switcher(id, () => place.querySelector('input')?.value.trim() ?? q), place));
  const leave = add(view, place, { q, params: Object.fromEntries(ctx.params), address: (words, more) => panelAddress(id, words, more) });
  ctx.after(() => leave.then(run => run()));
  await leave;
}

/** What the panels know of a question that was asked as text: their script may export
 *  hint(q, context), which gives a sentence or nothing. @returns [{ href, text }] */
export async function hints(q) {
  const asked = panels().map(async view => {
    const { hint } = await import(view.script), text = await hint?.(q, context({ q }));
    return text && { href: panelAddress(view.id, q), text };
  });
  return (await Promise.allSettled(asked)).map(one => one.value).filter(Boolean);
}
