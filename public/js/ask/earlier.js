// The questions asked before, each with those that ask more about it
import { get, remove as erase, signedIn } from '../api.js';
import { read } from '../query.js';
import { day, h, plural, toast } from '../ui.js';
import { tipped } from '../tips.js';
import { within } from './asked_of.js';

const ENDED = { unknown: 'no answer in memory', stopped: 'stopped', offline: 'no model' };

/** The newest first, each followed by the pages that ask more about it, in the order they were asked */
export function threads(pages) {
  const ids = new Set(pages.map(page => page.id)), under = Map.groupBy(pages.filter(page => ids.has(page.parent?.id)), page => page.parent.id);
  const follow = page => (under.get(page.id) || []).toReversed().flatMap(next => [{ ...next, follows: true }, ...follow(next)]);
  return pages.filter(page => !ids.has(page.parent?.id)).flatMap(page => [page, ...follow(page)]);
}

/** What is said below a question */
export const about = page => [day(page.at), page.state === 'answered' ? plural(page.articles, 'article') : ENDED[page.state], page.kept && 'kept', within(page.query) && `asked of ${within(page.query)}`].filter(Boolean).join(', ');

/** @param gone(id) a page was removed */
export function earlier({ state, signal, gone, fresh }) {
  const el = h('nav.earlier', { 'aria-label': 'Earlier questions' });
  let chosen = null, wide = false;

  // Beside the page the list is open; above it, where it would push the page down, it is folded
  const measure = new ResizeObserver(([{ contentRect }]) => {
    if (wide === (wide = contentRect.width > 1180)) return;
    const details = el.querySelector('details');
    if (details) details.open = wide;
  });

  function mark(id) {
    chosen = id;
    for (const link of el.querySelectorAll('a[data-page]')) link.toggleAttribute('aria-current', link.dataset.page === id);
  }

  async function list() {
    const pages = await get('/api/ask/pages', { signal }), open = el.querySelector('details')?.open;
    const items = threads(pages).map(page => h('li', { class: page.follows ? 'follows' : null },
      h('a', { href: state.href({ tab: 'ask', query: read(page.query ?? ''), run: page.id }), 'data-page': page.id }, h('span', page.question), h('small', about(page))),
      signedIn && tipped(h('button.btn.bare.icon', { type: 'button', 'aria-label': `Remove “${page.question}”`, onclick: event => remove(page, event.currentTarget) }, '×'), page.kept ? 'Remove this page, and the memory made of it' : 'Remove this page', { standing: true })));
    el.replaceChildren(h('button.btn.new', { type: 'button', onclick: fresh }, 'New question'),
      h('details', { open: open ?? wide }, h('summary', pages.length ? 'Earlier questions' : 'No earlier questions'), h('ul', items)));
    mark(chosen);
  }
  const refresh = () => list().catch(error => { if (error.name !== 'AbortError') toast(error.message, true); });

  // The first press asks, the second does it
  async function remove(page, button) {
    if (!button.dataset.sure) {
      button.dataset.sure = '1'; button.textContent = page.kept ? 'Remove and forget' : 'Remove'; button.classList.remove('icon');
      setTimeout(() => { if (button.isConnected) { delete button.dataset.sure; button.textContent = '×'; button.classList.add('icon'); } }, 3000);
      return;
    }
    try {
      await erase(`/api/ask/pages/${page.id}`);
      gone(page.id);
      await refresh();
    } catch (error) { toast(error.message, true); }
  }

  return { el, mark, refresh, watch(place) { measure.observe(place); }, stop() { measure.disconnect(); } };
}
