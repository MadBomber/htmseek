// The documents that were taken out of the memory, each with a way back
import { get, signedIn } from '../api.js';
import { restore, told } from '../drawer/versions.js';
import { count, day, h, loading, plural } from '../ui.js';

export const title = 'Forgotten documents';

const address = page => `#/forgotten${page > 1 ? `?page=${page}` : ''}`;

export async function mount(root, ctx) {
  const place = h('div');
  root.append(h('div.page', h('header', h('div', h('h1', title), h('p', 'A document that was forgotten is in no search and in no count, and its source does not bring it back. Restored, it is as it was.'))), place));
  if (!signedIn) { place.append(h('div.empty', h('p', 'Only who is signed in sees what was forgotten.'), h('a.btn.primary', { href: '/session/new' }, 'Sign in'))); return; }
  const page = Number(ctx.params.get('page')) || 1;
  const { count: all, pages, documents } = await loading(place, get(`/api/documents/forgotten?${new URLSearchParams({ page })}`, { signal: ctx.signal }));
  if (ctx.signal.aborted) return;
  place.append(...(all ? list(documents) : [h('p.empty', 'None. A document that you forget is listed here.')]), ...turns(page, pages));
  if (all) place.prepend(h('p.quiet', `${plural(all, 'document')}, the last one first.`));
}

const list = documents => [documents.length ? h('ul.forgotten', documents.map(one => h('li',
  h('span', one.title), h('small', [one.date && `of ${day(one.date)}`, `forgotten ${day(one.forgotten_at)} by ${one.by}`].filter(Boolean).join(', ')),
  h('button.btn', { type: 'button', 'aria-label': `Restore ${one.title}`, onclick: told(() => restore(one)) }, 'Restore')))) : h('p.empty', 'There is no such page.')];

function turns(page, pages) {
  if (pages < 2) return [];
  const to = (number, text) => number >= 1 && number <= pages && h('a.btn', { href: address(number) }, text);
  return [h('nav.pages', { 'aria-label': 'Pages' }, to(page - 1, 'Before'), h('span', `Page ${count(page)} of ${count(pages)}`), to(page + 1, 'Next'))];
}
